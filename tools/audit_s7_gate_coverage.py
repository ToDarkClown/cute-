"""Measure exactly how much of both divergent automatic-gate branches one guard can reach.

Usage from project root: python -B tools/audit_s7_gate_coverage.py [--override level.json ...]
Read-only unless --json is specified; no engine, player save, or package involved.
All lengths are measured in Godot's 56 px per orthogonal cell. Genuine directed shared
steps and approaches are NOT scored as branch length. AOE metrics describe opportunity,
not damage guarantees: they require a target in ordinary range and another enemy nearby.
"""
import argparse, hashlib, json, math
from itertools import pairwise
from pathlib import Path

TILE = 56.0
EPS = 1e-8
GUARDS = ("longneck", "mushroom", "deepseek", "claude")
def load(p): return json.loads(Path(p).read_bytes())
def digest(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()

def unit_edges(points):
    out = []
    for p, q in pairwise(points):
        x,y = p
        a,b = q
        assert (x==a) != (y==b), (p,q)
        dx,dy = (a>x)-(a<x), (b>y)-(b<y)
        for _ in range(abs(a-x)+abs(b-y)):
            n=(x+dx,y+dy)
            out.append(((x*TILE,y*TILE),(n[0]*TILE,n[1]*TILE)))
            x,y=n
    return out

def split(doc):
    r=doc["recipe"]
    vs=r["variants"]
    assert len(vs)==1, "A new path variant needs a separate census"
    paths=vs[0]["paths"]; fork=r["sluice_fork"]
    assert len(paths)==4
    # Port meaning follows s7_sluice.gd: lanes 0/1 use long; 2/3 use short.
    before=[unit_edges(p[:p.index(fork)+1]) for p in paths]
    after=[unit_edges(p[p.index(fork):]) for p in paths]
    assert before[0]==before[2] and before[1]==before[3]
    assert after[0]==after[1] and after[2]==after[3]
    assert all(len(x)==len(set(x)) for x in after)
    common=set(after[0]) & set(after[2])  # reversed edge is NOT a real directed shared segment
    lines=[[(i,e) for i,e in enumerate(x) if e not in common] for x in (after[0],after[2])]
    assert all(lines)
    return lines, sorted(common|set(before[0])|set(before[1])),len(common)

def band(t,r):
    disc=r*r-t*t
    return math.sqrt(max(0,disc)) if disc>=-EPS else None

def axis(e):
    (x,y),(u,v)=e
    assert (x==u)!=(y==v)
    return (0,y,x,u) if y==v else (1,x,y,v)

def clip(a,b,lo,hi,point_ok=False):
    a,b=max(a,lo),min(b,hi)
    if b-a>EPS: return (a,b)
    return (a,a) if point_ok and b>=a-EPS else None

def in_disk(p,r,e,point_ok=False):
    i,base,a,b=axis(e)
    reach=band(base-p[1-i],r)
    if reach is None: return None
    return clip(p[i]-reach,p[i]+reach,min(a,b),max(a,b),point_ok)

def portion(e,interval):
    i,base,_,_=axis(e);a,b=interval
    return ((a,base),(b,base)) if i==0 else ((base,a),(base,b))

def capsule(e,source,r):
    # Project a segment inflated with a disk onto the target segment. Both axes are exact.
    if source[0]==source[1]:return in_disk(source[0],r,e)
    i,base,a,b=axis(e)
    j,base2,c,d=axis(source);low,hi=sorted((c,d))
    if i==j:
        gap=abs(base-base2);lo,up=low,hi
    else:
        gap=max(low-base,0,base-hi);lo=up=base2
    reach=band(gap,r)
    if reach is None: return None
    return clip(lo-reach,up+reach,min(a,b),max(a,b))

def union(rows):
    out=[]
    for a,b in sorted(x for x in rows if x):
        if out and a<=out[-1][1]+EPS: out[-1]=(out[-1][0],max(out[-1][1],b))
        else: out.append((a,b))
    return out

def covered(line,p,r,sources=(),splash=0):
    active=[]
    for idx,e in line:
        _,_,a,b=axis(e)
        hits=union([in_disk(p,r,e)]+[capsule(e,s,splash) for s in sources])
        for q,z in hits:
            near,far=(q-a,z-a) if b>a else (a-z,a-q)
            active.append((idx*TILE+near,idx*TILE+far))
    ordered=union(active)
    lengths=[b-a for a,b in ordered]
    return (100*sum(lengths)/(TILE*len(line)),max(lengths,default=0))

def arch_data(root,doc):
    d=root/'game/data'
    balance=load(d/'s5_balance_v2.json'); tuning=load(d/'s5_battle_tuning.json')
    content=load(d/'content.json')
    source=(root/'game/scripts/garden_guard/s5_balance.gd').read_text('utf-8-sig')
    assert doc['stat_revision']=='campaign_s7_1b' and 'guardian.radius = 184' in source
    base={g['id']:{**g,**tuning['guardian_overrides'].get(g['id'],{})}for g in balance['guardians']}
    base['longneck']['radius']=184
    mapping=balance['talent_mapping']
    stats={}
    for name in GUARDS:
        config=base[name]
        radii=[config['radius']]
        radii.append(radii[0]+sum(n.get('radius',0)+n.get('ranged_radius',0)+n.get(name+'_radius',0) for n in mapping.values()))
        radii.append(radii[1]+sum(v['amount'] for v in content['upgrades'] if v.get('target')==name and v.get('stat')=='radius'))
        splash0=config.get('splash_radius',0) if name=='mushroom' else 0
        splash2=splash0+sum(v['amount'] for v in content['upgrades'] if v.get('target')==name and v.get('stat')=='splash_radius')
        stats[name]=list(zip(radii,[splash0,splash0,splash2]))
    return stats

def measure(doc,stats):
    lines,other,common=split(doc)
    r=doc['recipe'];pads=r['pad_cells']
    bypad=[]
    for pi,(x,y) in enumerate(pads):
        pos=(TILE*x,TILE*y)
        high=('highground' in doc['enabled_terrain'] and pi==r['highground_pad'])
        allrows=[]
        for guard,specs in stats.items():
            for growth,(rad,sp) in zip(('base','talents','talents+local'),specs):
                reach=rad+32*high
                buckets={name:[] for name in ('direct','opposite_splash','all_conditional_splash')}
                chosen=[[portion(e,hit) for _,e in line if (hit:=in_disk(pos,reach,e,point_ok=True))]for line in lines] if sp else [[],[]]
                any_src=sum(chosen,[])+[portion(e,hit) for e in other if (hit:=in_disk(pos,reach,e,point_ok=True))] if sp else []
                for j,line in enumerate(lines):
                    d=covered(line,pos,reach)
                    buckets['direct'].append(d)
                    buckets['opposite_splash'].append(covered(line,pos,reach,chosen[1-j],sp) if sp else d)
                    buckets['all_conditional_splash'].append(covered(line,pos,reach,any_src,sp) if sp else d)
                allrows.append({'actor':guard,'build':growth,'radius':reach,'splash':sp,
                                **{k:{'coverage_pct':[round(z[0],3) for z in rows],
                                      'longest_run_px':[round(z[1],2) for z in rows]}for k,rows in buckets.items()}})
        bypad.append({'pad':pi,'cell':[x,y],'high':high,'rows':allrows})
    def best(cat,builds,actor=None):
        results=[(min(row[cat]['coverage_pct']),-row['splash'],pad,row)for pad in bypad for row in pad['rows'] if row['build'] in builds and (not actor or row['actor']==actor)]
        score,_,pad,row=max(results,key=lambda z:z[:2])
        return {'weak_pct':score,'pad':pad['pad'],'cell':pad['cell'],'actor':row['actor'],'build':row['build'],**row[cat]}
    def stations(side):
        # Distinct single-side ordinary positions; does not assume high-ground or a local card.
        out=[]
        for pad in bypad:
            sel=[row for row in pad['rows'] if row['build']=='talents']
            for row in sel:
                a,b=row['direct']['coverage_pct'][::1 if side==0 else -1]
                if a>=35 and a>=b+15:
                    out.append(pad['pad']);break
        return out
    builds=('base','talents','talents+local')
    return {'id':doc['id'],'revision':doc['content_revision'],'exclusive_px':[int(TILE*len(line))for line in lines],
            'common_postfork_px':int(TILE*common),
            'base_direct':best('direct',['base']),'talent_direct':best('direct',['talents']),
            'max_direct':best('direct',builds),'cross_splash':best('opposite_splash',builds),
            'opportunistic_all_including_same_branch_and_approach':best('all_conditional_splash',builds),
            'stations_north':stations(0),'stations_south':stations(1),'pads':bypad}

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1])
    ap.add_argument('--override',type=Path,action='append',default=[])
    ap.add_argument('--json',type=Path)
    args=ap.parse_args()
    base=args.root/'game/data/campaign_s7'; world=load(base/'world.json'); rollout=load(base/'auto_sluice_rollout.json')
    official=rollout['official_revisions']; src={}; overrides={}
    for region in world['regions']:
        for chapter in region['chapters']:
            for lvl in chapter['levels']:
                if lvl['id'] in official:
                    assert lvl['revision']==official[lvl['id']]
                    src[lvl['id']]=args.root/'game'/lvl['path'].removeprefix('res://')
    assert set(src)==set(official)
    for path in args.override:
        obj=load(path)
        if isinstance(obj,dict) and 'id' in obj: obj=[obj]
        if isinstance(obj,dict):obj=list(obj.values())
        for d in obj:
            assert d['id'] in src and d['id'] not in overrides
            overrides[d['id']]=d
    report={'world_sha256':digest(base/'world.json'),'receipt_type':'analytic geometry on current formal S7 levels, not a gameplay outcome',
            'measure':'exclusive arc coverage; shared approach/tail intentionally excluded; conditional splash is an opportunity only',
            'levels':{}}
    stats=None
    for name,p in src.items():
        doc=overrides.get(name) or load(p)
        if stats is None:stats=arch_data(args.root,doc);report['range_profiles']=stats
        assert doc['stat_revision']=='campaign_s7_1b'
        item=measure(doc,stats);item['override']=name in overrides;item['formal_input_sha256']=digest(p)
        report['levels'][name]=item
        print(name,'direct (base/talent/max)',*[item[k]['weak_pct'] for k in ('base_direct','talent_direct','max_direct')],
              'cross splash / all-nearby',*[item[k]['weak_pct'] for k in ('cross_splash','opportunistic_all_including_same_branch_and_approach')],
              'favoured pads N/S',len(item['stations_north']),len(item['stations_south']))
    if args.json:args.json.write_text(json.dumps(report,ensure_ascii=False,indent=1)+'\n',encoding='utf8')
if __name__=='__main__':main()
