"""Evidence for a lossless versioned serialization change. Never rewrites resources.
Run --before on the base64 revision and --after after normal generators create v2.
References are the already-authoritative maps, catalogue and approved PNGs, not the new
opaque fields. No changes to the license registry or policies are made here."""
from pathlib import Path
import argparse,base64,gzip,hashlib,io,json,re,struct,zlib
from m45_contract import canonical
from license_registry import FORBIDDEN_RUNTIME_MARKERS
G=Path(__file__).resolve().parents[1]/'game';OUT=G/'data/m13'
DEST=G.parent/'design/garden-guard/m13/evidence/payload-v2-serialization.json'
def sha(b):return hashlib.sha256(b).hexdigest()
def json_file(p):return json.loads(p.read_bytes())
def markers(b):return [s for s in FORBIDDEN_RUNTIME_MARKERS if s.encode() in b]
def meta_png(png):
    assert png[:8]==b'\x89PNG\r\n\x1a\n'
    pos=8;chunks=set();texts=[];count=0
    while pos<len(png):
        n,kind=struct.unpack('>I4s',png[pos:pos+8])
        end=pos+8+n;data=png[pos+8:end]
        if end+4>len(png) or zlib.crc32(kind+data)&0xffffffff!=struct.unpack('>I',png[end:end+4])[0]:raise ValueError('PNG CRC')
        pos=end+4;chunks.add(kind.decode());count+=1
        if kind==b'tEXt':texts.append(data)
        elif kind==b'zTXt':
            k,rest=data.split(b'\x00',1);assert rest[0]==0;texts.append(k+b' '+zlib.decompress(rest[1:]))
        elif kind==b'iTXt':
            k,rest=data.split(b'\x00',1);assert rest[1]==0
            lang,tr,words=rest[2:].split(b'\x00',2);texts.append(k+b' '+lang+b' '+tr+b' '+(zlib.decompress(words) if rest[0] else words))
        elif kind==b'IEND':assert pos==len(png);break
    assert {'IHDR','IDAT','IEND'}<=chunks and pos==len(png)
    return {'chunk_types':sorted(chunks),'crc_verified_chunks':count,'textual_chunk_count':len(texts),'metadata_marker_hits':sorted(set(k for t in texts for k in markers(t)))}
def field(s,name,quoted=True):
    pat=rb'^'+name.encode()+rb' = '+(rb'"([^"\r\n]*)"' if quoted else rb'([0-9]+)')+rb'$'
    hits=re.findall(pat,s,re.M)
    if len(hits)!=1:raise ValueError(name)
    return hits[0]
def audit(is_v2):
    catalogue=(OUT/'catalog.json').read_bytes();buf=io.BytesIO()
    with gzip.GzipFile(fileobj=buf,mode='wb',mtime=0,compresslevel=6) as f:f.write(catalogue)
    def pending():
        yield OUT/'catalog.tres','gzip',buf.getvalue(),catalogue,'catalog.json'
        for gid,row in sorted(json.loads(catalogue)['maps'].items()):
            z=(OUT/'maps'/(gid+'.map.gz')).read_bytes();raw=gzip.decompress(z)
            if sha(z)!=row['compressed_sha256'] or sha(raw)!=row['map_sha256']:raise ValueError(gid)
            yield OUT/'maps'/(gid+'.tres'),'gzip',z,raw,'maps/'+gid+'.map.gz'
        for name,row in sorted(json_file(OUT/'homes/index.json')['inputs'].items()):
            px=(G/row['source']).read_bytes()
            if sha(px)!=row['sha256']:raise ValueError(name)
            yield OUT/'homes'/name,'png',px,px,row['source']
    rows={};common={}
    for path,type_,encoded_source,raw,source in pending():
        s=path.read_bytes();key=path.relative_to(OUT).as_posix();prop=type_+('_hex' if is_v2 else '_b64')
        v=field(s,prop)
        if is_v2:
            if field(s,'payload_format',False)!=b'2' or not re.fullmatch(rb'[0-9a-f]+',v) or len(v)%2:raise ValueError('invalid canonical hexadecimal '+key)
            payload=bytes.fromhex(v.decode())
            if int(field(s,type_+'_length',False))!=len(payload):raise ValueError(key)
        else:payload=base64.b64decode(v,validate=True)
        if payload!=encoded_source:raise ValueError('binary bytes changed '+key)
        if sha(raw).encode()!=field(s,'payload_sha256' if type_=='gzip' else 'art_sha256'):raise ValueError(key)
        if type_=='gzip':
            if gzip.decompress(payload)!=raw or len(raw)!=int(field(s,'length',False)):raise ValueError(key)
            if is_v2 and sha(payload).encode()!=field(s,'gzip_sha256'):raise ValueError(key)
            json.loads(raw)
        else:
            info=meta_png(payload)
            line=re.search(rb'^anchor_info = (.+)$',s,re.M)
            source_anchor=json_file((G/source).with_name('anchors.json'))[Path(source).stem]
            if not line or json.loads(json.loads(line[1]))!=source_anchor:raise ValueError('anchor changed '+key)
            m=re.search(rb'^accepted_size = Vector2\(([^,]+), ([^)]+)\)$',s,re.M)
            index=json_file(OUT/'homes/index.json')['inputs'][path.relative_to(OUT/'homes').as_posix()]
            if not m or list(map(float,m.groups()))!=index['accepted_size'] or sha(canonical(source_anchor))!=index['anchor_sha256']:raise ValueError('size/anchor index '+key)
            info.update(anchors_sha256=sha(canonical(source_anchor)),accepted_size=index['accepted_size'])
        common[key]={'kind':type_,'source':source,'payload_sha256':sha(payload),'raw_sha256':sha(raw),'payload_length':len(payload),'raw_length':len(raw),'literal_markers_in_binary':markers(payload),'literal_markers_after_decode':markers(raw)}
        common[key]['original_png_structure']=info if type_=='png' else None
        # Only record actual findings. A word in a binary data stream is not a license claim.
        off=s.index(v);outside=s[:off]+s[off+len(v):]
        rows[key]={'serialization_sha256':sha(s),'literal_text_markers':markers(s),'outside_payload_markers':markers(outside),'word_offsets_within_payload':{token:[m.start() for m in re.finditer(re.escape(token.encode()),v)] for token in markers(v)}}
    if len(rows)!=425:raise ValueError('candidate count changed')
    return {'schema':'m13.opaque-payload-serialization/2','version':2 if is_v2 else 1,'resources':rows,'identical_authoritative_payloads':common}
def main():
    q=argparse.ArgumentParser();m=q.add_mutually_exclusive_group(required=True);m.add_argument('--before',action='store_true');m.add_argument('--after',action='store_true');m.add_argument('--verify',action='store_true');a=q.parse_args()
    result=audit(not a.before)
    if a.before:
        if DEST.exists():raise ValueError('historical evidence exists; do not overwrite')
        saved={'before':result,'after':None,'scope':'exact binary correspondence, not an intellectual property ownership ruling'}
    else:
        saved=json_file(DEST)
        if saved['before']['identical_authoritative_payloads']!=result['identical_authoritative_payloads']:raise ValueError('authoritative data changed across serialization')
        if a.verify:
            if saved['after']!=result:raise ValueError('post-v2 evidence differs')
            print('425 exact resource payloads and stored before/after evidence verified');return
        if saved['after'] is not None:raise ValueError('refusing to overwrite historical post-v2 receipt')
        saved['after']=result
    DEST.parent.mkdir(parents=True,exist_ok=True);DEST.write_bytes(canonical(saved))
    hits={k:v for k,v in result['resources'].items() if v['literal_text_markers']}
    print('payload revision',result['version'],'count',len(result['resources']),'raw text hits',len(hits),sorted(hits))
if __name__=='__main__':main()
