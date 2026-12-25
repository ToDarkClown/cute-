"""Stage the five second-batch sets; exact replay; publish index only after native evidence.
The nine approved first-batch maps stay byte-identical and keep their original provenance.
"""
from pathlib import Path
import argparse, hashlib, os, shutil, time, json
import m45_contract as c
import m45_generate as g

IDS=tuple(c.SPECIAL_MODULES)
def snapshot(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def stage():
    real=c.FROZEN
    out=c.ROOT/'tmp/checks'/('m45-batch2-release-'+str(time.time_ns()))
    dst=out/'staged';dst.mkdir(parents=True)
    index=json.loads((real/'index.json').read_bytes())
    old={name:snapshot(real/name) for name in index['files'].values() if name[:3] in ('Q01','Q02','Q03')}
    if len(old)!=9:raise ValueError("nine first-batch frozen maps required")
    for name in old:shutil.copyfile(real/name,dst/name)
    # Do not inherit a previous partial attempt at the new sets.
    index['files']={key:value for key,value in index['files'].items() if value in old}
    index['briefs']={key:value for key,value in index['briefs'].items() if key in ('Q01','Q02','Q03')}
    g.atomic(dst/'index.json',index)
    c.FROZEN=g.FROZEN=dst
    try:
        stats={}
        for qid in IDS:
            a=g.generate_set(qid)
            # Flush cached source geometry and bitmap fit, restart the approved B2 worker.
            import m45_routes,m45_scene,m45_wave_capacity
            m45_routes._bank.cache_clear();m45_scene._home.cache_clear();m45_scene.close();m45_wave_capacity._WAVES.clear()
            b=g.generate_set(qid)
            if c.canonical(a)!=c.canonical(b):raise ValueError("two full productions differ: "+qid)
            g.freeze_result(a);stats[qid]=a['statistics']
            g.atomic(out/qid/'selection.json',{k:v for k,v in a.items() if k!='top'})
            print(qid,a['statistics']['valid'],a['statistics']['shortage'],[r['candidate_id'] for r in a['top']],flush=True)
        hashes={p.name:snapshot(p) for p in dst.glob('Q*.json')}
        if len(hashes)!=24 or any(hashes.get(name)!=h for name,h in old.items()):raise ValueError("stage did not preserve the original nine")
        g.atomic(out/'result.json',{'state':'stage','original':old,'maps':hashes,'versions':{q:g.versions(q) for q in IDS},'replays':5,'scope':'Q04-Q08 only; exact input, candidate, rejection replay'})
        print(out,flush=True)
        return out
    finally:c.FROZEN=g.FROZEN=real
def promote(out,receipt):
    out=Path(out).resolve();receipt=Path(receipt).resolve()
    if out.parent!=c.ROOT/'tmp/checks' or not out.name.startswith('m45-batch2-release-'):raise ValueError("bad staging directory")
    m=json.loads((out/'result.json').read_bytes());dst=out/'staged'
    ev=json.loads(receipt.read_bytes());rows={r['id']:r for r in ev['runs']}
    if ev.get('suite')!='models' or len(rows)!=15 or not all(r.get('verified') and r.get('natural_victory') for r in rows.values()):raise ValueError("cannot publish without all 15 actual model/normal-grain gates")
    for name,h in m['maps'].items():
        if snapshot(dst/name)!=h:raise ValueError("changed staged candidate "+name)
        if name in m['original']:
            if snapshot(c.FROZEN/name)!=h:raise ValueError("old frozen data changed")
            continue
        d=json.loads((dst/name).read_bytes());c.verify(d)
        if d['versions']!=g.versions(d['qid']) or rows[d['id']]['sha256']!=h:raise ValueError("source or tested hash drift "+name)
    keep=out/'previous';keep.mkdir(exist_ok=True)
    for p in c.FROZEN.glob('*.json'):shutil.copyfile(p,keep/p.name)
    for name in m['maps']:
        if name in m['original']:continue
        g.atomic(c.FROZEN/name,json.loads((dst/name).read_bytes()))
    g.atomic(c.FROZEN/'index.json',json.loads((dst/'index.json').read_bytes()))
    for name,h in m['maps'].items():
        if snapshot(c.FROZEN/name)!=h:raise ValueError("promoted hash mismatch "+name)
    g.atomic(out/'published.json',{'state':'published','models':str(receipt),'maps':m['maps'],'existing_first_batch_preserved':True})
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--promote');p.add_argument('--receipt')
    a=p.parse_args()
    if a.promote:
        if not a.receipt:p.error("--receipt actual model index required")
        promote(a.promote,a.receipt)
    else:stage()
