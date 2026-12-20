"""Independent topology and scope verification of formal or candidate S7 automatic gates."""
import hashlib,json
from pathlib import Path
from audit_s7_gate_coverage import load,unit_edges,TILE
def trace(path):return [tuple(v[0]) for v in unit_edges(path)]+[tuple(x*TILE for x in path[-1])]
def cells(path):return [tuple(int(k/TILE) for k in v)for v in trace(path)]
def expect(x,key,errors):
    if not x:errors.append(key)
def compare(old,new):
    a,b=old['recipe'],new['recipe']; o=a['variants'][0]['paths']; n=b['variants'][0]['paths']
    src=[cells(p) for p in n]; before=[cells(p) for p in o]
    F=tuple(b['sluice_fork']); raw=src[0][src[0].index(F):]; raw2=src[2][src[2].index(F):]
    ct=0
    for x,y in zip(reversed(raw),reversed(raw2)):
        if x!=y:break
        ct+=1
    sole0=raw[:-ct] if ct else raw;sole1=raw2[:-ct] if ct else raw2
    unintentional=sorted((set(sole0)&set(sole1))-{F}) # includes crossing/split-again, not true tail
    errors=[]
    expect(not unintentional,'exclusive branches intersect away from fork or final merge',errors)
    expect(len(n)==4 and all(len(p)==len(set(p))for p in src),'self-intersection',errors)
    expect(all(0<=x<=14 and 0<=y<=7 for p in src for x,y in p),'outside 15x8',errors)
    expect(all(p[:p.index(F)+1]==z[:z.index(F)+1] and p[-1]==z[-1] for p,z in zip(src,before)),'entry/fork/exit changed',errors)
    expect(src[0][:src[0].index(F)+1]==src[2][:src[2].index(F)+1] and src[1][:src[1].index(F)+1]==src[3][:src[3].index(F)+1],'port changes fixed approach',errors)
    expect(len(raw)-len(raw2)>=3,'long route too similar in length',errors)
    traces=set.union(*(set(p)for p in src))
    pads=list(map(tuple,b['pad_cells']));wet=list(map(tuple,b['wetland_cells']));fac=list(map(tuple,b['facility_cells']))
    expect(len(pads)==len(set(pads)) and not traces.intersection(pads),'pad overlaps road or another pad',errors)
    expect(len(pads)>=new['team_cap'] and max(len(pads),new['team_cap'])<=16,'bad pad count',errors)
    expect(all(0<=x<=14 and 0<=y<=7 for x,y in pads),'pad out of bounds',errors)
    expect(len(wet)>=2 and all(p in sole1 and p not in raw for p in wet) and all(abs(x-u)+abs(y-v)==1 and y==v for (x,y),(u,v) in zip(wet,wet[1:])),'wetland off short independent path; not horizontal adjacent',errors)
    expect(len(fac)==len(set(fac)) and len(fac)==len(src) and all(p in lane for p,lane in zip(fac,src)), 'facility does not touch its assigned lane',errors)
    expect(len(set(fac).intersection(wet))==0,'facility overlaps wetland',errors)
    sp=lambda p,q:abs(p[0]-q[0])+abs(p[1]-q[1])
    expect(min(sp(u,v)for i,u in enumerate(fac)for v in fac[i+1:])>=3,'facilities crowded',errors)
    expect(all(p not in (src[i][0],src[i][-1],F) for i,p in enumerate(fac)),'facility occupies port/fork',errors)
    expect(a.get('highground_pad')==b.get('highground_pad'),'highground pad slot changed',errors)
    expect(all(old.get(k)==new.get(k) for k in ['waves','initial_food','team_cap','goal','stat_revision','hp_multiplier','granary_hp','enabled_terrain','threat_budget']),'waves/difficulty tuple/guardian range changed',errors)
    oldL=[len(x)-1 for x in before];newL=[len(x)-1 for x in src]
    return {'issues':errors,'additional_intersections':unintentional,'entry_lengths_cells_unchanged':all(p[:p.index(F)+1]==q[:q.index(F)+1]for p,q in zip(src,before)),
            'routes_cells':newL,'delta_cells':[x-y for x,y in zip(newL,oldL)],'common_exit_cells':ct-1,'wetland':wet,'facilities':fac,'moved_pads':sum(x!=y for x,y in zip(a['pad_cells'],b['pad_cells'])),
            'map_template':new.get('map_template'),'changed_top_keys':[key for key in old if old[key]!=new.get(key)],
            'changed_recipe_keys':[key for key in a if a[key]!=b.get(key)]}

def main():
    import argparse
    parser=argparse.ArgumentParser();parser.add_argument('--before',type=Path,required=True)
    parser.add_argument('--override',action='append',default=[],type=Path);parser.add_argument('--json',type=Path)
    ns=parser.parse_args();root=Path(__file__).resolve().parents[1]; f=root/'game/data/campaign_s7'
    base=load(ns.before)['levels']; world=load(f/'world.json')
    ents={x['id']:x for r in world['regions']for c in r['chapters']for x in c['levels']}
    cand={};report={}
    for path in ns.override:
        d=load(path);cand[d['id']]=d
    for k,it in base.items():
        idx=ents[k];path=root/'game'/idx['path'].removeprefix('res://'); curr=load(path)
        resolved=[path]+[root/'game'/h['path'].removeprefix('res://') for h in idx['history']]
        sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
        orig=next(p for p in resolved if p.exists() and sha(p)==it['formal_input_sha256'])
        doc=cand.get(k,curr);out=compare(load(orig),doc);out.update({'override':k in cand,'baseline_sha256':sha(orig),'current_source_sha256':sha(path),'candidate_or_current_revision':doc['content_revision']});report[k]=out
        print(k,out['issues'],out['delta_cells'],out['common_exit_cells'],out['moved_pads'])
    if ns.json:ns.json.write_text(json.dumps(report,indent=1)+'\n',encoding='utf8')
    if any(row['issues'] for row in report.values()):raise SystemExit(1)
if __name__=='__main__':main()
