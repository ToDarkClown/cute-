"""Compile actual final map (M67 layout + M9 special + M11 final wave) to release-candidate data.
Writes only game/data/m13. All approved/authored original data and both earlier art versions untouched."""
from pathlib import Path
import argparse,gzip,hashlib,json
from m45_contract import canonical
R=Path(__file__).resolve().parents[1];SRC=R/'game/tests';OUT=R/'game/data/m13'
def h(x):return hashlib.sha256(x).hexdigest()
def doc(n):return json.loads((SRC/n).read_bytes())
def verify_or_write(path, data, write):
    if path.exists() and path.read_bytes()==data:return
    if not write:raise ValueError("M13 projection differs: "+str(path))
    path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(data)
def build(write=False):
    rows={}; themes=doc('m12_theme_index.json')['levels']
    for n in range(1,301):
        gid=f'G{n:03}';fn=gid+'.json'
        sources=[f'{folder}/{fn}' for folder in ('m67_frozen','m9_waves','m11_waves')]
        raw=[(SRC/x).read_bytes() for x in sources];c,w9,w11=(json.loads(b) for b in raw)
        if not all(o['id']==gid for o in (c,w9,w11)) or c['candidate_id']!=themes[gid]['candidate_id']:raise ValueError(gid)
        if w9.get('special'):c['goal']['special']=w9['special']
        c['wave']=w11['wave']; cb=canonical(c); target='maps/'+gid+'.map.gz'
        import io
        dest=io.BytesIO()
        with gzip.GzipFile(fileobj=dest,mode='wb',mtime=0,compresslevel=6) as gz:gz.write(cb)
        gz=dest.getvalue();verify_or_write(OUT/target,gz,write)
        rows[gid]={'candidate_id':c['candidate_id'],'name':themes[gid]['name'],'kind':c['goal']['kind'],'region':c['brief']['region'],'bgm':c['brief']['bgm'],'resource':'res://data/m13/'+target,'map_sha256':h(cb),'compressed_sha256':h(gz),'bytes':len(cb),'source_sha256':dict(zip(sources,map(h,raw))),'waves':len(c['wave']['waves']),'direct_before_choices':sum(len(w['spawns']) for w in c['wave']['waves'])}
    cat={'schema':'m13.map-catalog/1','maps':rows}
    verify_or_write(OUT/'catalog.json',canonical(cat),write)
    return {'maps':len(rows),'catalog_sha256':h(canonical(cat)),'waves':sum(x['waves'] for x in rows.values()),'direct_before_choices':sum(x['direct_before_choices'] for x in rows.values())}
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--write',action='store_true');print(build(p.parse_args().write))
