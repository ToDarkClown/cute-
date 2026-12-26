"""Offline constrained derivatives. Never writes V3/V4 maps. All positions are traversed tile centres."""
from __future__ import annotations
import copy, json, itertools, math, random
from collections import Counter
from pathlib import Path
from m45_contract import FROZEN, ROOT, canonical, digest, goal_for, validate_goal, seal, verify, frozen_index
from m45_generate import base_for, seedmap
from m45_route_geometry import *
from m45_routes import _suffix
from m45_capacity import evaluate
from m45_road_similarity import _describe, _paths
from m45_escort_v4 import build_escort_v4_special
import m45_scene, m45_q07, m45_q08

DEST=ROOT/'game/tests/m45_v5_maps'
LONG=ROOT/'game/tests/m45_derived/Q18-A-long.json'
LONG_ID='Q18-A'
SPECIALS=[f'Q{q:02d}-{i}' for q in (7,8,18,30) for i in 'ABC']
def read(p):return json.loads(p.read_bytes())
def active_lane(c):
    g=c['goal']['special']
    if g['kind']=='boss':
        rows=[(i+1,s) for i,w in enumerate(c['wave']['waves']) for s in w['spawns'] if s.get('boss')]
        if len(rows)!=1 or rows[0][0]!=g['boss_wave'] or rows[0][1]['lane']!=g['boss_lane']:raise ValueError('BOSS_LANE_UNBOUND')
        return int(rows[0][1]['lane'])
    return g['lane']
def measures(c):
    l=active_lane(c); r=c['route']; line=list(map(tuple,r['expanded'][l])); d=sum(man(a,b)*56 for a,b in zip(line,line[1:]))
    if cell(line[0]) not in {m['cell'] for m in r['mouths']} or cell(line[-1])!=r['terminal_cell'] or d!=(len(line)-1)*56:raise ValueError('TRAVERSED_PATH_MISMATCH')
    return dict(lane=l,steps=d//56,distance_px=d,mouth=cell(line[0]),terminal=cell(line[-1]),home_cell=r['home_cell'],home_spur=bool(r['home_spur']))
def variations(old):
    """Retain inbound direction and warehouse approach; replace an interior walked arc only."""
    lane_i=active_lane(old); r=old['route']; lanes=[[tuple(p) for p in l] for l in r['expanded']]
    L=lanes[lane_i]; base=len(L)-1; boss=old['goal']['kind']=='boss'; lo,hi,target=(33,37,35) if boss else (32,36,36)
    seen=set(); picks=[]
    # Reroute a continuous section through a single viable bypass. Reconnecting lines
    # must never split previously shared traffic or turn back to accumulate fake length.
    for a in range(2,len(L)-4):
        for b in range(a+2,len(L)-2):
            p,q=L[a],L[b]; vectors=[(p,(p[0],q[1]),q),(p,(q[0],p[1]),q)]
            if p[0]!=q[0]:
                vectors.extend((p,(p[0],y),(q[0],y),q) for y in range(8))
            if p[1]!=q[1]:
                vectors.extend((p,(x,p[1]),(x,q[1]),q) for x in range(15))
            for vs in vectors:
                vs=[pt for n,pt in enumerate(vs) if n==0 or vs[n-1]!=pt]
                alt=expand(vs); n=base+len(alt)-(b-a+1)
                if not lo<=n<=hi or min((man(x,y) for x,y in zip(vs,vs[1:])),default=0)<2:continue
                slab=L[a:b+1];out=[]
                for ln in lanes:
                    if p in ln and tuple(ln[ln.index(p):ln.index(p)+len(slab)])==tuple(slab):
                        i=ln.index(p);out.append(ln[:i]+alt+ln[i+len(slab):])
                    else:out.append(ln)
                key=tuple(map(tuple,out))
                if key in seen:continue
                seen.add(key)
                try:road,prev,nxt=components(out)
                except Rejected:continue
                oldset={pt for ln in lanes for pt in ln}; diff=len(oldset ^ road)
                if xy(r['home_cell']) in road and r['terminal_cell']!=r['home_cell']:continue
                # Penalize adjacent but disconnected road runs (muddy two-tile-wide corridor).
                near=lambda rr,nn:sum(1 for u in rr for v in adj(u) if v in rr and v>u and v not in nn.get(u,()) and u not in nn.get(v,()))
                oldnext={u:{l[i+1] for l in lanes for i,v in enumerate(l[:-1]) if u==v} for u in oldset}
                touch=near(road,nxt)
                if touch>near(oldset,oldnext)+2 or len(road)>69:continue
                rank=(abs(n-target),touch,diff,abs(a/base-.4),key)
                picks.append((rank,out))
    for rank,out in sorted(picks,key=lambda x:x[0]):
        try:
            rr=copy.deepcopy(r); road,prev,nxt=components(out)
            home=xy(r['home_cell']);_,fac=fixtures(out,road,home,old['goal']['kind']);fp=fingerprint(out)
            rr.update(id=old['qid']+'-'+fp[:12], fingerprint=fp,paths=[[list(v) for v in bends(l)] for l in out],expanded=[[list(v) for v in l] for l in out],
                      edges=sorted([cell(p),cell(q)] for p,children in nxt.items() for q in children), road_cells=sorted(map(cell,road)),lengths=[len(l)-1 for l in out],
                      facility_cells=fac,junctions=[dict(cell=cell(p),parents=sorted(map(cell,parents)),children=sorted(map(cell,nxt.get(p,())))) for p,parents in sorted(prev.items()) if len(parents)>1],
                      melee_contact_cells=sorted({cell(q) for p in road for q in adj(p) if q not in road and q!=home}),
                      common_tail_steps=max(_suffix(l,m) for i,l in enumerate(out) for m in out[i+1:]))
            for i,l in enumerate(out):rr['mouths'][i]['initial_straight']=man(*bends(l)[:2])
            rr['global_geometry_id']=_describe(_paths(rr))[0]
            rr['lineage']['v5_derivative']={'method':'interior_arc_replace','parent_candidate':old['candidate_id'],'priority_steps':target,'change_cells':rank[2]}
            if boss:rr['special']=m45_q08.special_for(rr,base_for(old['qid'],True))
            else:rr=m45_q07.annotate(rr,old['brief'])
            yield rr
        except Rejected:continue
def fallback(old):
    """Family generator fallback if no legal local edit; all general gates still apply."""
    mod=m45_q08 if old['goal']['kind']=='boss' else m45_q07
    b=old['brief']
    for j in range(6):
        seed=b['seed']+1709*(j+1)+53*(ord(old['id'][-1])-64)
        out=mod.generate(b,seed,24)
        for r in sorted(out['routes'],key=lambda r:abs(r['lengths'][0]-(35 if mod is m45_q08 else 36))):
            l=r['special'].get('boss_lane',r['special'].get('lane',0)); lo,hi=(33,37) if mod is m45_q08 else (32,40)
            if lo<=r['lengths'][l]<=hi:yield r
def create(old,occupied):
    b=old['brief'];kind=old['goal']['kind'];mod=m45_q08 if kind=='boss' else m45_q07
    base=base_for(old['qid']);raw=base_for(old['qid'],True);reject=Counter()
    for k,r in enumerate(itertools.chain(variations(old),fallback(old))):
        if k>=220:break
        ident=_describe(_paths(r))[0]
        if ident in occupied:reject['REPEATED_CANONICAL_SHAPE']+=1;continue
        try:w=mod.compile_waves(b,r,base)
        except (ValueError,Rejected) as e:reject[str(e).split(':')[0][:100]]+=1;continue
        for j in range(6):
            try:
                sd=seedmap(b,r,j,b['seed']); sc=m45_scene.compose(b,r,sd)
                g=goal_for(b,r,sc,sd);validate_goal(g,r,sc);rep=evaluate(b,r,sc,w,base,g)
                if rep['rejects']:raise ValueError(rep['rejects'][0]['code'])
                rv=mod.validate(b,r,sc,g,w,base)
                if rv is not None:rep['special']=rv
                c=seal(dict(schema=old['schema'],qid=old['qid'],id=old['id'],brief=b,route=r,scene=sc,goal=g,wave=w,report=rep,seeds=sd,
                            versions=dict(old['versions'],v5_derivative='local-arc/1'),parents=[old['candidate_id']]))
                verify(c)
                if kind=='escort':
                    _,_,amb=build_escort_v4_special(c,raw)
                    if not all(a['tier']==0 and a['unintervened_hit_seconds']>=2 for a in amb):raise ValueError('AMBUSH_STRICT_4_6')
                return c,dict(searched_routes=k+1,scene_slot=j,rejections=dict(reject))
            except (ValueError,Rejected) as exc:reject[str(exc).split(':')[0][:100]]+=1
    raise ValueError(f"Failed route {old['id']} {dict(reject)}")
def produce(only=None):
    DEST.mkdir(exist_ok=True)
    occupied={_describe(_paths(read(p)['route']))[0] for p in FROZEN.glob('Q*.json')}
    occupied.add(_describe(_paths(read(LONG)['route']))[0])
    for p in DEST.glob('Q*.json'):
        if p.stem!=only:occupied.add(_describe(_paths(read(p)['route']))[0])
    for cid in SPECIALS:
        if only and cid!=only:continue
        src=read(FROZEN/(cid+'.json'));verify(src);m=measures(src)
        if cid==LONG_ID or (src['goal']['kind']=='escort' and 32<=m['steps']<=40):continue
        target=DEST/(cid+'.json'); log=DEST/(cid+'.search-log')
        if target.is_file():verify(read(target));continue
        result,info=create(src,occupied); occupied.add(_describe(_paths(result['route']))[0])
        target.write_bytes(canonical(result));log.write_bytes(canonical(info))
        print(cid,m['steps'],'->',measures(result)['steps'],info,flush=True)
if __name__=='__main__':
    import sys
    produce(sys.argv[1] if len(sys.argv)>1 else None)

