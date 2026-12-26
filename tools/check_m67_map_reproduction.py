"""Repeat isolated map generation in memory, comparing immutable map drafts; never overwrite the current maps.
The journal is explicit: this production resumed once after G052 to repair the early seal qid bug.
The older rejected IDs were not in the catalogue for intervening maps. Never pretend strict G ordering reproduces history."""
import argparse,collections,hashlib,json,os,time
from m45_contract import canonical
from m67_maps import ROOT,MAPS,REJECTIONS,PLAN,read,build_map,GlobalRoadCatalogue
EX=[15,25,35,45]
JOBS=[list(range(1,11)),[i for i in range(11,53) if i not in EX],EX+list(range(53,301))]
OUT=ROOT/'tmp/checks/m67-production/map-audit'
def equal(a,b):return canonical(a)==canonical(b)
def run(only=None):
    plan=read(PLAN)['maps'];accepted={};rows=[]
    for stage in JOBS:
        ctx=GlobalRoadCatalogue()
        for key in sorted(accepted):
            c=accepted[key];ctx.add(key,c['route'],c['report'])
        for n in stage:
            gid=f'G{n:03}';src=MAPS/(gid+'.json');old=read(src)
            if not only or n in only:
                cause=[]
                try:
                    fresh,rejs=build_map(plan[gid],ctx,old['seeds']['revision'])
                    keys=sorted(set(old)|set(fresh));cause=[k for k in keys if not equal(old.get(k),fresh.get(k))]
                    trace_ok=equal(rejs,read(REJECTIONS/(gid+'.json')))
                    row={'id':gid,'original_sha':hashlib.sha256(src.read_bytes()).hexdigest(),'rerun_sha':hashlib.sha256(canonical(fresh)).hexdigest(),'changed_fields':cause,'same_rejections':trace_ok}
                    if cause:row['field_notes']={k:{kk:True for kk in sorted(set(fresh[k])|set(old[k])) if not equal(fresh[k].get(kk),old[k].get(kk))} for k in cause if isinstance(fresh[k],dict) and isinstance(old[k],dict)}
                    if cause or not trace_ok:print('DIFF',gid,row.get('field_notes',{}),trace_ok,flush=True)
                except Exception as e:row={'id':gid,'error':str(e)}
                rows.append(row)
            ctx.add(gid,old['route'],old['report']);accepted[gid]=old
            if n%25==0:print('completed',gid,'tested',len(rows),flush=True)
    OUT.mkdir(parents=True,exist_ok=True)
    failures=[r for r in rows if r.get('error') or r['changed_fields'] or not r['same_rejections']]
    rec={'scope':'Fresh offline generation from plan using original acceptance order; compare route, scene, goal, report, all metadata and rejection ledger; no register/frozen edit/Godot. Each independent replay uses the actual, recorded prior accepted-map catalogue.','journal':JOBS,'compared':len(rows),'failures':failures,'rows':rows}
    name='map-reproduction'+('-'+str(min(only))+'-'+str(max(only)) if only else '')+'.json'
    (OUT/name).write_bytes(canonical(rec));print('COMPARED',len(rows),'FAIL',len(failures),flush=True)
    return int(bool(failures))
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--ids',type=int,nargs='+');args=p.parse_args();raise SystemExit(run(args.ids))

