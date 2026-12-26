"""Fit art-direction road library fragments into strict native four-lane and dual-goal graphs.

The catalogue's single shared warehouse is not the two-basket or automatic gate
graph. Record exactly which edges were used; never re-label a normal map a special.
"""
from __future__ import annotations
from functools import lru_cache
from collections import Counter
import math, random
from m45_route_geometry import W,H,Rejected,expand,bends,man,inside,sub,cell
from m45_production_roads import library

def lineage(src,sha,seed,edits):
    return dict(source="Gemini production road + real special geometry",
        source_candidate_id=src["candidate_id"], prototype_id=src["prototype_id"],
        similarity_family=src["similarity_family"], repetition_weight=src["repetition_weight"],
        source_sha256=sha, source_path="design/garden-guard/m45-gemini/production_roads_input.json",
        seed=seed,morph=edits,affinity=0.88)

def _output(valid,bad,limit,sha):
    return dict(routes=valid,rejections=bad,attempts=len(valid)+len(bad),
        attempt_limit=limit,source_audit={"version":"m45-native-special-library/1","production_sha256":sha})

@lru_cache(maxsize=6)
def _shore_profiles(path_tuple):
    # Find real rectangular bays/ripple steps along a whole (not shuffled)
    # continuous source edge run, returning to the same horizontal bank.
    pool=set()
    for cp in path_tuple:
        l=expand(cp)
        for i,p in enumerate(l):
            for j in range(i+4,len(l)):
                q=l[j];w=abs(q[0]-p[0])
                if not 2<=w<=10 or q[1]!=p[1]:continue
                dx=(q[0]-p[0])//w
                points=tuple(((x-p[0])*dx, y-p[1]) for x,y in l[i:j+1])
                ys=[y for _,y in points]
                if (min(ys)<0 and max(ys)>0) or max(map(abs,ys)) not in (1,2,3):continue
                if any(b[0]<a[0] for a,b in zip(points,points[1:])):continue
                # Keep both ends straight; a transferred edge may not turn
                # back onto the fork riser or its exit.
                if points[1]!=(1,0) or points[-2]!=(w-1,0):continue
                pool.add((i,j,tuple((x,abs(y)) for x,y in points)))
    return sorted(pool)

def summer_banks(brief,seed,budget):
    import m45_q05_gate as gate
    rows,sha=library()
    sources=[s for s in rows if s["prototype_id"] in ("FC-05","M3A-V","M3B-Z08","FC-17")]
    sources=[(s,_shore_profiles(tuple(tuple(map(tuple,l)) for l in s["paths"]))) for s in sources]
    sources=[(s,v) for s,v in sources if v]
    if not sources:raise ValueError("GATE_NO_PRODUCTION_SHORE")
    rng=random.Random(seed);bank=gate._bank(int(seed));anc=next(f["rows"] for f in bank["bank"] if f["family"]=="E")
    ok=[];reject=[];seen=set();limit=budget*100
    for i in range(limit):
        if len(ok)==budget:break
        src,profile=rng.choice(sources);basis=rng.choice(anc)
        try:
            raw,pivot=gate._parametric(basis["p"],rng)
            # The north long branch is shared by both genuine inlets. Transfer
            # the same source edge run into both traces, never two water drawings.
            i0=raw[0].index(pivot)+1;a=raw[0][i0];b=raw[0][i0+1]
            if a[1]!=b[1] or b[0]-a[0]<2:raise Rejected("GATE_NO_BANK_ROOM")
            choices=[h for h in profile if h[2][-1][0]<=b[0]-a[0] and max(p[1] for p in h[2])<=pivot[1]-a[1]-1]
            if not choices:raise Rejected("GATE_LIBRARY_BAY_FIT")
            lo,hi,source=rng.choice(choices);off=rng.randrange(b[0]-a[0]-source[-1][0]+1)
            shape=[(a[0]+off+x,a[1]+y) for x,y in source]
            for u in (0,1):
                n=raw[u].index(pivot)+1
                run=[a]+list(bends(shape))+[b];run=[v for k,v in enumerate(run) if not k or v!=run[k-1]]
                raw[u]=raw[u][:n]+run+raw[u][n+2:]
            route=gate._geometry(brief,basis,bank,rng,seed,(raw,pivot))
            if route["fingerprint"] in seen:raise Rejected("GATE_DUPLICATE")
            route["lineage"].update(lineage(src,sha,seed,dict(bank="north",source_arc=[lo,hi],transferred_cells=list(map(cell,shape)),paired_inlets=True)))
            route["family"]="E+"+src["prototype_id"];route["family_label"]="双河交闸 · "+src["name"]
        except Rejected as exc:
            reject.append(dict(exc.row(),source_candidate_id=src["candidate_id"]));continue
        seen.add(route["fingerprint"]);ok.append(route)
    result=_output(ok,reject,limit,sha);result["shortfall"]=budget-len(ok)
    return result

def wing_options(cp):
    opts=set()
    line=expand(cp)
    for trace in (line,line[::-1]):
        for i,p in enumerate(trace[:-10]):
            for k in (0,1,2,3):
                start=trace[i+k];up=sub(trace[i+k+1],start)
                # Extend the existing tangent out to the boundary; the first
                # legal runway is a road, not a falsely occupied nest or altar.
                px,py=start;dx,dy=up
                while inside((px-dx,py-dy)):px-=dx;py-=dy
                edge=(px,py)
                prefix=[] if edge==start else expand([edge,start])[:-1]
                if len(prefix)>4:continue
                for j in range(i+k+9,min(len(trace),i+k+31)):
                    candidate=prefix+trace[i+k:j+1]
                    if len(set(candidate))!=len(candidate) or len(candidate)>36 or len(bends(candidate))<4:continue
                    if man(*bends(candidate)[:2])<2:continue
                    end=candidate[-1]
                    if end[1] in (0,7) or end[0] in (0,14):continue
                    kept=j-(i+k)
                    if kept<len(trace)*.46:continue
                    opts.add((tuple(candidate),kept))
    return sorted(opts)

@lru_cache(maxsize=12)
def wing_pairs(cp):
    # Evaluate the original library halves independently. Both goals must be
    # inside the play surface and beyond the original longest high-ground diameter.
    a,b=map(wing_options,cp);out=[]
    for l,li in a:
        ls=set(l);buffer={q for x,y in l for q in ((x,y),(x-1,y),(x+1,y),(x,y-1),(x,y+1))}
        for r,ri in b:
            if math.dist(l[-1],r[-1])<9.5 or buffer.intersection(r):continue
            if len(l)+len(r)>65:continue
            out.append((li+ri,l,r))
    out.sort(reverse=True)
    # Prefer a substantial uninterrupted portion of both wings; vary the
    # first-contact district and length asymmetry, not just whole-board flips.
    return out[:1800]

def forest_wings(brief,seed,budget):
    import m45_q06 as dual
    rows,sha=library();spec=[]
    for s in rows:
        if s["prototype_id"] not in ("M3A-W","M3B-Z07","FC-14","M3A-T","FC-08","M3A-I","FC-17") or len(s["paths"])!=2:continue
        candidates=wing_pairs(tuple(tuple(map(tuple,l)) for l in s["paths"]))
        if candidates:spec.append((s,candidates))
    if not spec:raise ValueError("DUAL_NO_LIBRARY_WING")
    rng=random.Random(seed);ok=[];reject=[];seen=set();limit=budget*70
    favorites=[v for v in spec if v[0]["prototype_id"]=="M3A-W"]
    for i in range(limit):
        if len(ok)==budget:break
        src,pairs=rng.choice(favorites if favorites and i%3!=2 else spec)
        try:
            kept,l,r=rng.choice(pairs)
            ls=sorted([list(l),list(r)],key=lambda lane:(lane[-1][1],lane[-1][0]))
            route=dual._layout(brief,seed,ls,"wing-"+src["prototype_id"],"opp-wing",i)
            if route["fingerprint"] in seen:raise Rejected("DUAL_DUPLICATE")
            route["lineage"].update(lineage(src,sha,seed,dict(retained_arc_steps=kept,branch_endpoints=[cell(a[-1]) for a in ls],source_lanes=2)))
            route["family_label"]=src["name"]+" · 双翼分筐"
        except Rejected as exc:
            reject.append(dict(exc.row(),source_candidate_id=src["candidate_id"]));continue
        seen.add(route["fingerprint"]);ok.append(route)
    result=_output(ok,reject,limit,sha);result["shortfall"]=budget-len(ok);return result
