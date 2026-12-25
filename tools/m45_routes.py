"""Bounded route production for the Q trial. It consumes the reviewed A4.1 generator, never a Q coordinate list."""
from __future__ import annotations
import functools
import json
import random
import subprocess
from collections import Counter
from pathlib import Path
from m45_route_geometry import (W,H,DIRECTIONS,Rejected,xy,cell,add,sub,adj,man,expand,bends,
                                 choose_home,components,fixtures,fingerprint,inside)

@functools.lru_cache(maxsize=4)
def _bank(seed):
    p=Path(__file__).with_name("m45_m3a_routes.cjs")
    try:
        x=subprocess.run(["node",str(p),str(seed&0xffffffff)],check=True,capture_output=True,
                         text=True,encoding="utf-8",timeout=24)
    except (OSError,subprocess.SubprocessError) as exc:
        raise RuntimeError("Cannot run the reviewed original A4.1 generator; no synthetic fallback") from exc
    return json.loads(x.stdout)

def _elbow(m,t,swap):
    p=(m[0],t[1]) if swap else (t[0],m[1])
    return [m]+([p] if p not in (m,t) else [])+[t]

def _tributary(lanes,rng,kind):
    # Attach one fresh directed tributary to a *walked* cell. It then shares that lane's
    # actual suffix; touching roads or a similar screen coordinate do not create a join.
    roads=set().union(*map(set,lanes));mouths=[l[0] for l in lanes]
    gates=[(x,y) for y in range(H) for x in range(W) if x in (0,W-1) or y in (0,H-1)]
    rng.shuffle(gates)
    pairs=[(l,i) for l in lanes for i in range(4,len(l)-3)]
    rng.shuffle(pairs)
    options=[]
    for l,i in pairs[:22]:
        t=l[i]
        for m in gates[:28]:
            if m in roads or min(man(m,p) for p in mouths)<3 or not 3<=man(m,t)<=16:continue
            for swap in (False,True):
                corners=_elbow(m,t,swap)
                if man(m,corners[1])<2:continue
                head=expand(corners)
                if set(head[:-1])&roads:continue
                tail=l[i+1:];out=head+tail
                if len(out)<11 or len(out)>64:continue
                first=sub(head[1],m)
                # At a border the runway enters the map, rather than running along the frame.
                if not ((m[0]==0 and first==(1,0)) or (m[0]==W-1 and first==(-1,0)) or
                        (m[1]==0 and first==(0,1)) or (m[1]==H-1 and first==(0,-1))):continue
                # A lane separated by a wall of only one cell can be nice tactically,
                # unlike adjacent unrelated parallel road centers the entire way.
                touch=sum(1 for a in head[1:-2] for p in adj(a) if p in roads)
                if touch>max(3,len(head)//2):continue
                spread=max([len(out)]+list(map(len,lanes)))-min([len(out)]+list(map(len,lanes)))
                score=min(spread,15)*.23 +min(8,len(head)-1)*.25 - touch*.85 + rng.uniform(0,3)
                options.append((score,out))
        if len(options)>=26:break
    if not options:raise Rejected("GEOM_NO_DISTINCT_TRIBUTARY",list(lanes[0][-1]))
    return max(options,key=lambda p:p[0])[1]

def _suffix(a,b):
    n=0
    for p,q in zip(reversed(a),reversed(b)):
        if p!=q:break
        n+=1
    return n-1

def _candidate(brief, family,row,src,target,rng,seed):
    kind=brief["goal_kind"];central=kind=="multilane"
    raw=[expand(p) for p in row["p"]]
    if len(raw)>target:
        raw=rng.sample(raw,target)
    # Retain a nontrivial primary trunk. Traversals with two separate warehouse
    # approaches are legal, but only those with a real confluence qualify for Q03.
    initial=len(raw)
    while len(raw)<target:raw.append(_tributary(raw,rng,kind))
    components(raw)
    lanes,h,spur,junc,face=choose_home(raw,central)
    roads,prev,nxt=components(lanes)
    if len(roads)>69:raise Rejected("GEOM_INSUFFICIENT_LAND",list(h),len(roads))
    if any(man(bends(l)[0],bends(l)[1])<2 for l in lanes):
        raise Rejected("GEOM_SHORT_MOUTH_RUNWAY",list(next(l[0] for l in lanes if man(bends(l)[0],bends(l)[1])<2)))
    lengths=[len(l)-1 for l in lanes];primary=max(lanes,key=len)
    width=max(x for x,y in primary)-min(x for x,y in primary)
    turns=len(bends(primary))-2
    if kind=="warehouse" and (width<8 or max(lengths)<21 or turns<3 or
            len(set(man(a,b) for a,b in zip(bends(primary),bends(primary)[1:])))<3):
        raise Rejected("BRIEF_NEEDS_ASYMMETRIC_FOLD",detail={"width":width,"turns":turns})
    if kind=="outpost" and (turns<2 or max(lengths)<19):raise Rejected("BRIEF_NEEDS_STRONG_BEND")
    merges=[(p,v) for p,v in prev.items() if len(v)>=2]
    common=max((_suffix(a,b) for i,a in enumerate(lanes) for b in lanes[i+1:]),default=0)
    if central and (not merges or common<2 or max(lengths)-min(lengths)<5 or
                    max(lengths)/min(lengths)<1.22 or not 2<=h[0]<=12):
        raise Rejected("BRIEF_NO_MEANINGFUL_SHORT_LONG_MERGE",list(h),{"lengths":lengths,"common_tail":common})
    out,fac=fixtures(lanes,roads,h,kind)
    feet=sorted({cell(v) for p in roads for v in adj(p) if v not in roads and v!=h})
    if len(feet)<8 or max(man(xy(a),xy(b)) for a in feet for b in feet)<6:
        raise Rejected("GEOM_NO_DISTINCT_MELEE_SECTORS",detail=len(feet))
    fp=fingerprint(lanes)
    ext=[[[x,y] for x,y in l] for l in lanes]
    res={"id":brief["id"]+"-"+fp[:12],"family":family["family"],"family_label":family["name"],"fingerprint":fp,
         "paths":[[list(p) for p in bends(l)] for l in lanes],"expanded":ext,"road_cells":sorted(map(cell,roads)),
         "edges":sorted([cell(p),cell(q)] for p,v in nxt.items() for q in v),
         "mouths":[{"cell":cell(l[0]),"lanes":[i],"entry":DIRECTIONS[sub(l[1],l[0])],"initial_straight":man(*bends(l)[:2])} for i,l in enumerate(lanes)],
         "junctions":[{"cell":cell(p),"parents":sorted(map(cell,v)),"children":sorted(map(cell,nxt.get(p,())))} for p,v in sorted(merges)],
         "terminal_cell":cell(lanes[0][-1]),"home_cell":cell(h),"home_facing":face,"home_spur":spur,"home_junction":cell(junc) if spur else None,
         "reserved_cells":[cell(h)],"facility_cells":fac,"lengths":lengths,"melee_contact_cells":feet,"common_tail_steps":common,
         "lineage":{"source":"M3A A4.1","seed":seed,"source_variant_index":row['j'],"source_core_sha256":src,
                    "added_tributaries":target-initial}}
    if out:res["outpost"]=out
    return res

def generate(brief:dict,seed:int,budget:int=24):
    """At most 432 candidate operations, 24 accepted; no weakening or infinite retry."""
    if brief.get("id","") in ("Q%02d" % i for i in range(9,31)):
        from m45_production_roads import generate as production_generate
        return production_generate(brief,seed,budget)
    if brief.get("goal_kind") not in {"warehouse","outpost","multilane"}:raise ValueError("unsupported Q goal")
    if not 1<=budget<=24:raise ValueError("route budget must be 1..24")
    rng=random.Random(int(seed));bank=_bank(int(seed))
    families=bank["bank"].copy();rng.shuffle(families)
    # All 27 families undergo original A4.1 screening. Score by actual result, rather
    # than assuming that a named decorative silhouette meets each brief.
    schedules=[]
    for f in families:
        rs=f["rows"].copy();rng.shuffle(rs);schedules.append((f,rs))
    low,high=brief["mouth_range"]
    targets=[low] if low==high else [high,low] # reserve enough 2/3-mouth alternatives for real dense-wave probes
    seen=set();success=[];reject=[];attempts=0
    ceiling=budget*18
    for idx in range(max((len(rs) for f,rs in schedules),default=0)):
        if len(success)>=budget or attempts>=ceiling:break
        for f,rs in schedules:
            if idx>=len(rs):continue
            if len(success)>=budget or attempts>=ceiling:break
            target=targets[len(success)%len(targets)];r=rs[idx];attempts+=1
            try:
                q=_candidate(brief,f,r,bank["source_sha256"],target,rng,seed)
                if q["fingerprint"] in seen:raise Rejected("GEOM_MIRROR_TRANSLATION_OR_LANE_RENAME")
            except Rejected as e:
                d=e.row();d.update(family=f['family'],source_variant_index=r['j'],target_mouths=target,seed=seed);reject.append(d)
                continue
            seen.add(q["fingerprint"]);success.append(q)
    return {"routes":success,"rejections":reject,"attempts":attempts,"attempt_limit":ceiling,
        "shortfall":budget-len(success),"source_audit":{"version":bank["version"],"source_sha256":bank["source_sha256"],
        "variants_per_family":{f['family']:len(f['rows']) for f in families},
        "original_rejections":{f['family']:f['fail'] for f in families}}}

