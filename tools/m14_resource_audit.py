"""Read-only offline semantic/negative & format checks; separate from the producer and native QA.
--evidence writes only the named engineering receipts, never changes production bytes.
"""
from pathlib import Path
import argparse,collections,gzip,hashlib,json,re,statistics,struct,time,tracemalloc,zlib
from m14_resources import GAME,OUT,DOC,ROOT,M13,OLD,h,read,canon
def ensure(cond,msg):
    if not cond:raise ValueError(msg)
def check_data(b,meta):
    ensure(type(meta['bytes']) is int and 0<meta['bytes']<=16*1024**2 and meta['bytes']==len(b),'invalid length')
    ensure(h(b)==meta['sha256'],'invalid digest')
def unpack(b,meta,id,candidate):
    check_data(b,meta)
    ensure(0<meta['expanded']<=16*1024**2,'expand bound')
    r=zlib.decompressobj(31);d=r.decompress(b,meta['expanded']+1)
    ensure(r.eof and not r.unused_data and len(d)==meta['expanded'],'invalid gzip item')
    o=json.loads(d);ensure(o['id']==id and o['candidate_id']==candidate,'wrong level');return o
def walk(o):
    if isinstance(o,str):yield o
    elif isinstance(o,list):
        for v in o:yield from walk(v)
    elif isinstance(o,dict):
        for v in o.values():yield from walk(v)
def decoded_index(b,tag,size):
    check_data(b,{'sha256':tag,'bytes':size});r=json.loads(b)
    ensure(r['schema']=='garden-guard.player-resources/1','wrong version')
    ensure(set(r['maps'])=={f'G{i:03}' for i in range(1,301)} and len(r['homes'])==31,'wrong cardinality');return r
def bad(label,f,log):
    try:f()
    except (ValueError,FileNotFoundError,zlib.error,KeyError,UnicodeError):log.append(label);return
    raise ValueError('incorrectly accepted '+label)
def stats(seq):return {'p50':round(statistics.median(seq),3),'p95':round(sorted(seq)[int(.95*(len(seq)-1))],3),'n':len(seq)}
def main():
    ap=argparse.ArgumentParser();ap.add_argument('--evidence',action='store_true');ap.add_argument('--formal',action='store_true',help='verify formal M15 evidence without reading/writing historical C registers');ap.add_argument('--m16',action='store_true');ap.add_argument('--m16r',action='store_true');args=ap.parse_args()
    if sum((args.m16,args.formal,args.m16r))>1:ap.error('Choose one receipt revision')
    dest=ROOT/'design/garden-guard/m16/revision/evidence/resources' if args.m16r else ROOT/'design/garden-guard/m16/evidence/resources' if args.m16 else ROOT/'design/garden-guard/m15/evidence/resources' if args.formal else DOC
    rev='M16R' if args.m16r else 'M16' if args.m16 else 'M15' if args.formal else 'M14'
    index_bytes=(OUT/'index.json').read_bytes(); stamp=(GAME/'scripts/garden_guard/m14/resource_stamp.gd').read_text('utf8')
    tag=re.search(r'const SHA := "([a-f0-9]{64})"',stamp).group(1);size=int(re.search(r'const SIZE := (\d+)',stamp).group(1))
    idx=decoded_index(index_bytes,tag,size); entries=read(dest/(rev+'-resource-allowlist.json'));witness=read(dest/(rev+'-resource-provenance.json'))
    for m in entries['files']+entries.get('import_inputs',[]):
        check_data((GAME/m['path'][6:]).read_bytes(),m)
    bads=[];bad('missing data',lambda:(OUT/'levels/__missing__.bin').read_bytes(),bads)
    bad('index digest',lambda:decoded_index(index_bytes,('1' if tag[0]!='1' else '0')+tag[1:],size),bads)
    wrong={**idx,'schema':'obsolete'};bad('wrong schema even with corresponding hash',lambda:decoded_index(canon(wrong),h(canon(wrong)),len(canon(wrong))),bads)
    gid='G001';m=idx['maps'][gid]['map'];b=(GAME/m['path'][6:]).read_bytes();candidate=idx['maps'][gid]['candidate_id']
    bad('truncated map',lambda:unpack(b[:-1],m,gid,candidate),bads);bad('flipped map bit',lambda:unpack(bytes([b[0]^1])+b[1:],m,gid,candidate),bads)
    bad('mismatched ID',lambda:unpack(b,m,'G002',candidate),bads);bad('mismatched candidate',lambda:unpack(b,m,gid,'impostor'),bads)
    bad('wrong uncompressed bound',lambda:unpack(b,{**m,'expanded':m['expanded']-1},gid,candidate),bads);bad('oversized expansion',lambda:unpack(b,{**m,'expanded':32*1024**2},gid,candidate),bads)
    cmeta=idx['runtime']['m12_forms_v2/manifest.json'];b=(GAME/cmeta['path'][6:]).read_bytes()
    bad('form manifest changed',lambda:check_data(b+b'x',cmeta),bads)
    waves=0;direct=0;themes=collections.Counter();kinds=collections.Counter(); old_t=[];new_t=[];old_sum=0;new_sum=0;old_b=[];new_b=[]
    for gid,row in sorted(idx['maps'].items()):
        rec={}
        for role in ('map','packet'):
            m=row[role];bb=(GAME/m['path'][6:]).read_bytes();rec[role]=unpack(bb,m,gid,row['candidate_id'])
        mo=rec['map'];packet=rec['packet']
        ensure(packet['m67']['growth_profile']=='live' and packet['m67']['progress'] is None,'preloaded save')
        ensure(all('scripts' not in packet[name] for name in ['m8','m9','m10','m11','m12']),'workspace checks in packet')
        for x in walk([mo,packet]):
            ensure(not any(y in x for y in ('res://tests/','res://tools/','design/garden-guard/')),'development path leaked')
            if x.startswith('res://'):ensure((GAME/x[6:]).is_file(),'dangling '+x)
        M=read(M13/'catalog.json')['maps'][gid] if gid=='G001' else catalog[gid]
        if gid=='G001':catalog=read(M13/'catalog.json')['maps']
        oldmap=json.loads(gzip.decompress((M13/'maps'/(gid+'.map.gz')).read_bytes()))
        ensure(mo['goal']==oldmap['goal'],'changed encounter goal')
        if args.m16r and gid=='G003':
            original=oldmap['wave']['waves'];current=mo['wave']['waves']
            ensure([len(w['spawns']) for w in original]==[8,10,9,13,11] and [len(w['spawns']) for w in current]==[5,5,5,7],'G003 predecessor')
            for a,b in zip(original,current):
                rows=b['spawns'];ensure(len(set(x['lane'] for x in rows))==2,'G003 two-lane volume')
                seq=iter(a['spawns']);ensure(all(any(x==r for x in seq) for r in rows),'G003 events are not retained source slots')
                ensure(b['capacity']['accepted'] and b['capacity']['same_tick_pairs']==b['capacity']['severe_ticks']==0,'G003 capacity')
            ensure(packet['wave']['waves']==current and packet['native']['wave_spawns']==[x['spawns'] for x in current],'G003 actual queues')
            ensure(packet['m11']['waves']['waves']==len(packet['m9']['rhythm'])==len(current),'G003 wave metadata')
            ensure(row['direct_before_choices']==packet['m11']['waves']['direct']==22,'G003 report')
        else:ensure(mo['wave']==oldmap['wave'],'changed encounter outside approved G003 exception')
        ensure(mo['report']=={'advantages':oldmap['report']['advantages']},'recommended deployment cells')
        ensure(mo['route']['paths']==oldmap['route']['paths'] if 'paths' in mo['route'] else mo['route']['road_cells']==oldmap['route']['road_cells'],'geometry')
        ws=mo['wave']['waves'];ensure(len(ws)==row['waves'],'wave count')
        ensure([len(w['spawns']) for w in ws]==packet['trial_v5']['wave_counts'],'wave mismatch in packet')
        ensure(min(len(w['spawns']) for w in ws)>=15 or int(gid[1:])<=3,'wave floor')
        waves+=len(ws);direct+=sum(len(w['spawns']) for w in ws);themes[row['region']]+=1;kinds[row['kind']]+=1
        # Identical hot-cache Python parse of M13 actual serialized HEX and M14 binary.
        # Timings include reading/decode, not Godot rendering, scheduling or PCK decompression.
        Mfile=M13/'maps'/(gid+'.tres');Nfile=GAME/row['map']['path'][6:]
        def pre():
            txt=Mfile.read_text('utf8');matches=re.search(r'(?m)^\w*hex\w* = "([0-9a-f]+)"$',txt)
            if not matches:raise ValueError('unknown M13 encoding')
            return json.loads(gzip.decompress(bytes.fromhex(matches.group(1))))
        ensure(pre()==oldmap,'historical HEX map differs from compiled source '+gid)
        def post():return unpack(Nfile.read_bytes(),row['map'],gid,row['candidate_id'])
        for fn,times,peaks in [(pre,old_t,old_b),(post,new_t,new_b)]:
            t=time.perf_counter();fn();times.append((time.perf_counter()-t)*1000)
            if gid in ('G001','G041','G143','G200','G291','G300'):
                tracemalloc.start();fn();peaks.append(tracemalloc.get_traced_memory()[1]);tracemalloc.stop()
        old_sum+=Mfile.stat().st_size;new_sum+=Nfile.stat().st_size
    homesizes=[0,0];faces=0
    for owner, directions in idx['homes'].items():
        ensure(set(directions)=={'north','south','west','east'},'missing facing')
        for face,r in directions.items():
            path=GAME/r['path'][6:];b=path.read_bytes();check_data(b,r)
            oldfile=M13/'homes'/r['area']/r['skin']/(face+'.tres')
            t=oldfile.read_text('utf8');src=bytes.fromhex(re.search(r'(?m)^png_hex = "([0-9a-f]+)"$',t).group(1))
            measure=json.loads(json.loads(re.search(r'(?m)^anchor_info = (".*")$',t).group(1)))
            ensure(src==b and measure==r['measure'],'warehouse changed')
            homesizes[0]+=oldfile.stat().st_size;homesizes[1]+=len(b);faces+=1
    assert waves==(2651 if args.m16r else 2652) and faces==124 and direct==(52413 if args.m16r else 52442)
    out={'schema':'m14.resource-offline-evidence/1','candidate_index':tag,'frozen_maps':len(idx['maps']),'waves':waves,'direct_before_choice':direct,'regions':dict(themes),'kinds':dict(kinds),'warehouse_faces':faces,'failure_cases_rejected':bads,'release_paths_verified':len(entries['files']),'input_import_options':len(entries['import_inputs']),'counts_only_resource_scope':True,'format':{'comparison':'same machine sequential, warm local Python decoder; NOT Godot or GPU samples. Actual PCK not measured here.','M13_map_HEX_tres_bytes':old_sum,'M14_map_bin_bytes':new_sum,'M13_home_HEX_tres_bytes':homesizes[0],'M14_home_PNG_bin_bytes':homesizes[1],'M13_map_ms':stats(old_t),'M14_map_ms':stats(new_t),'M13_selected_map_peak_python_bytes':max(old_b),'M14_selected_map_peak_python_bytes':max(new_b),'M14_live_packet_total_bytes':sum(r['packet']['bytes'] for r in idx['maps'].values())}}
    if args.evidence:(dest/(rev+'-resource-offline-audit.json')).write_bytes(canon(out))
    print(json.dumps(out,ensure_ascii=False))
if __name__=='__main__':main()
