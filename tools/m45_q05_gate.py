"""Q05 directed two-inlet sluice. Variant lineage uses the approved A4.1 E family.
No shipped campaign writes; no Godot, no player-count-dependent monster schedule.
"""
from __future__ import annotations
from collections import defaultdict
from itertools import combinations
from statistics import median
import copy, math, random

from m45_route_geometry import (Rejected,W,H,DIRECTIONS,cell,xy,add,sub,man,adj,inside,bends,expand,
                                 fingerprint,choose_home)
from m45_routes import _bank
from m45_wave_capacity import compile_waves as compile_capacity,paths,TILE,common_merge
from m45_capacity import intervals
from m45_contract import site_info,box_cells

LABELS=["北堤长弯","南渠湿地"]

def _parametric(source,rng):
    """
    Refit the E bank's real merger/fork/two outlet skeleton, not an unrelated
    ordinary route masquerading as a gate. Co-ordinate changes affect every
    shared segment once. Outlet height and bend positions are independent.
    """
    a,b,c,d=source
    old_merge=a[2];old_fork=a[3]
    join=max(2,min(5,old_merge[0]+rng.randint(-1,1)))
    fx=max(join+2,min(8,old_fork[0]+rng.randint(-2,2)))
    fy=rng.choice([3,4]);y0=rng.choice([0,1,2]);y1=rng.choice([6,7])
    north=rng.choice([0,1]);south=rng.choice([6,7]);ey=rng.choice([4,5])
    sx=max(fx+3,min(11,c[5][0]+rng.randint(-2,2)))
    nx=max(sx+1,min(13,a[5][0]+rng.randint(-1,1)))
    if nx>13:raise Rejected("GATE_NARROW_OUTLET")
    pivot=(fx,fy);j=(join,fy)
    prefix=[[(0,y), (join,y),j,pivot] for y in (y0,y1)]
    upper=[pivot,(fx,north),(nx,north),(nx,ey),(14,ey)]
    # Optional inherited horizontal outlet extends with an independent
    # northern step, preserving the bank's north-going departure.
    if north==1 and nx-fx>=5 and rng.randrange(4)==0:
        k=rng.randint(fx+2,nx-2)
        upper=[pivot,(fx,north),(k,north),(k,0),(nx,0),(nx,ey),(14,ey)]
    lower=[pivot,(fx,south),(sx,south),(sx,ey),(nx,ey),(14,ey)]
    return [q[:-1]+tail for tail in (upper,lower) for q in prefix],pivot

def _geometry(brief,basis,bank,rng,seed,shape=None):
    raw,pivot=_parametric(basis["p"],rng) if shape is None else shape
    lanes=[expand(p) for p in raw]
    if any(len(set(p))!=len(p) or any(not inside(q) for q in p) for p in lanes):
        raise Rejected("GATE_SELF_CROSS")
    if any(man(*bends(l)[:2])<2 for l in lanes):
        raise Rejected("GATE_SHORT_MOUTH")
    lanes,home,spur,old_end,facing=choose_home(lanes,False)
    forks=[p.index(pivot) for p in lanes]
    prefixes=[l[:i+1] for l,i in zip(lanes,forks)]
    suffixes=[l[i:] for l,i in zip(lanes,forks)]
    if not (prefixes[0]==prefixes[2] and prefixes[1]==prefixes[3] and prefixes[0][0]!=prefixes[1][0]
            and suffixes[0]==suffixes[1] and suffixes[2]==suffixes[3]):
        raise Rejected("GATE_PAIR_TOPOLOGY")
    long,short=suffixes[0],suffixes[2]
    if (len(long)-len(short)<3 or long[1]!=(pivot[0],pivot[1]-1)
          or short[1]!=(pivot[0],pivot[1]+1)):
        raise Rejected("GATE_LENGTH_OR_BANK")
    road=set().union(*map(set,lanes))
    prev=defaultdict(set);nxt=defaultdict(set)
    for l in lanes:
        for a,b in zip(l,l[1:]):nxt[a].add(b);prev[b].add(a)
    if any(len(v)>1 for k,v in nxt.items() if k!=pivot):
        raise Rejected("GATE_FALSE_FORK")
    all_prefix=set(prefixes[0])|set(prefixes[1]);front=all_prefix-{pivot}
    if front & (set(long)|set(short)):raise Rejected("GATE_PATH_BACKTRACK")
    i,j=common_merge((tuple(long),tuple(short)))
    if set(long[:i]) & set(short[:j])!={pivot}:raise Rejected("GATE_FALSE_MERGE")
    if len(road)>69:raise Rejected("GEOM_INSUFFICIENT_LAND")
    # Two consecutive wet road feet inside the SOUTH-only bank, clear of fork,
    # outlets and warehouse sill. Original slow is triggered by the exact cells.
    wet_pairs=[(a,b) for a,b in zip(short[2:j-1],short[3:j]) if a[1]==b[1] and a not in long and b not in long]
    if not wet_pairs:raise Rejected("GATE_NO_WETLAND")
    wet=list(max(wet_pairs,key=lambda q:(min(man(p,pivot) for p in q),-min(man(p,home) for p in q))))
    # Reserved fixture pads: forward/common approaches and useful positions on
    # both banks stay unoccupied by large props in the terrain stage; only actual
    # road cells carry dam, arrows and wet markers.
    facilities=[]
    for k,l in enumerate(lanes):
        pool=[q for q in l[2:-2] if q!=pivot and q not in wet and all(man(q,old)>=3 for old in facilities)]
        if not pool:raise Rejected("GATE_FACILITY_SPACING")
        best=min(pool,key=lambda p:(sum(p in u for u in lanes),abs(l.index(p)-len(l)*.50),cell(p)))
        facilities.append(best)
    fp=fingerprint(lanes)
    ext=[[[x,y] for x,y in l] for l in lanes]
    centers={cell(pivot),*map(cell,wet)}
    marker=lambda id,typ,k,label,**kw:{"id":id,"type":typ,"cell":k,"label":label,**kw}
    special={"kind":"sluice","policy":"two-inlet-four-lane-v1","fork_cell":cell(pivot),
             "wetland_cells":list(map(cell,wet)),"labels":LABELS,"reserved_cells":[],
             "markers":[marker("sluice-fork","sluice_gate",cell(pivot),"自动闸口"),
                        *[marker("wetland-"+str(z),"wetland",cell(p),"浅水减速") for z,p in enumerate(wet)],
                        marker("gate-north","branch",cell(long[1]),"北堤长弯"),
                        marker("gate-south","branch",cell(short[1]),"南渠湿地")],
             "paths":[{"id":"north-bank","type":"branch","label":LABELS[0],"lane_ids":[0,1],
                       "cells":list(map(cell,long)),"exclusive_cells":list(map(cell,long[1:i])),"length_steps":len(long)-1},
                      {"id":"south-bank","type":"branch","label":LABELS[1],"lane_ids":[2,3],
                       "cells":list(map(cell,short)),"exclusive_cells":list(map(cell,short[1:j])),"length_steps":len(short)-1}],
             "prime_inlet_lengths":[forks[0],forks[1]],"events":[]}
    return {"id":brief["id"]+"-"+fp[:12],"family":"E","family_label":"鱼腹分水","fingerprint":fp,
            "paths":[[list(p) for p in bends(l)] for l in lanes],"expanded":ext,"road_cells":sorted(map(cell,road)),
            "edges":sorted([cell(p),cell(q)] for p,v in nxt.items() for q in v),
            "mouths":[{"cell":cell(lanes[k][0]),"lanes":[k,k+2],"entry":DIRECTIONS[sub(lanes[k][1],lanes[k][0])],
                       "initial_straight":man(*bends(lanes[k])[:2])} for k in range(2)],
            "junctions":[{"cell":cell(p),"parents":sorted(map(cell,v)),"children":sorted(map(cell,nxt.get(p,())))} for p,v in sorted(prev.items()) if len(v)>=2 or p==pivot],
            "terminal_cell":cell(lanes[0][-1]),"home_cell":cell(home),"home_facing":facing,"home_spur":spur,
            "home_junction":cell(old_end) if spur else None,"reserved_cells":[cell(home)],
            "facility_cells":list(map(cell,facilities)),"lengths":[len(l)-1 for l in lanes],
            "melee_contact_cells":sorted({cell(v) for p in road for v in adj(p) if v not in road and v!=home}),
            "common_tail_steps":len(short)-1-j,"special":special,
            "lineage":{"source":"M3A A4.1 E / coordinated two-bank refit","seed":seed,
                       "source_variant_index":basis["j"],"source_core_sha256":bank["source_sha256"]}}

def generate(brief,seed,budget=24):
    if not 1<=budget<=24:raise ValueError("Q05 route budget must be 1..24")
    if brief["id"]!="Q05":
        from m45_special_roads import summer_banks
        return summer_banks(brief,seed,budget)
    bank=_bank(int(seed));E=next(f for f in bank["bank"] if f["family"]=="E")
    if not E["rows"]:raise ValueError("GATE_SOURCE: no accepted E-family ancestor")
    rng=random.Random(seed);seen=set();ok=[];fail=[];limit=budget*18
    for n in range(limit):
        basis=E["rows"][rng.randrange(len(E["rows"]))]
        try:
            route=_geometry(brief,basis,bank,rng,seed)
            if route["fingerprint"] in seen:raise Rejected("GEOM_MIRROR_TRANSLATION_OR_LANE_RENAME")
        except Rejected as e:
            fail.append(dict(e.row(),family="E",source_variant_index=basis["j"],target_mouths=2,seed=seed))
            continue
        seen.add(route["fingerprint"]);ok.append(route)
        if len(ok)>=budget:break
    return {"routes":ok,"rejections":fail,"attempts":len(ok)+len(fail),"attempt_limit":limit,"shortfall":budget-len(ok),
            "source_audit":{"version":bank["version"],"source_sha256":bank["source_sha256"],
                            "variants_per_family":{"E":len(E["rows"])},"original_rejections":{"E":E["fail"]}}}

def compile_waves(brief,route,base):
    # Only the original 2 physical inlet lanes go into the scheduler.
    # The runtime's native advance_auto chooses the outlet once at the fork.
    ref=copy.deepcopy(base);source=copy.deepcopy(route);source["expanded"]=route["expanded"][:2]
    if any(int(r["lane"]) not in (0,1) or r["enemy"]=="burrow_mole" for w in ref["waves"] for r in w["spawns"]):
        raise ValueError("GATE_SOURCE: native auto gate cannot start on outlet-only lane or use burrow_mole")
    if len(ref["waves"])!=4:raise ValueError("GATE_SOURCE: expected 4 native waves")
    schedule=compile_capacity(brief,source,ref)
    original=base.get("mechanic_spec",{}).get("sluice_waves",base.get("sluice_waves"))
    if original is None:
        raise ValueError("GATE_SOURCE: native source lacks automatic gate schedule")
    if len(original)!=4 or sum("switch_tick" in row for row in original)!=1:
        raise ValueError("GATE_SOURCE: missing single switching wave")
    cfg=copy.deepcopy(original);switch_audit=[];fork_lengths=route["special"]["prime_inlet_lengths"]
    for index,row in enumerate(cfg):
        if not any(int(ev["lane"])==0 for ev in schedule["waves"][index]["spawns"]) or not any(int(ev["lane"])==1 for ev in schedule["waves"][index]["spawns"]):
            raise ValueError("GATE_INLET: a wave lost a real physical inlet")
        if "switch_tick" not in row:continue
        crossing=[]
        for r in schedule["waves"][index]["spawns"]:
            stride=float(ref["enemies"][r["enemy"]]["speed"])*float(ref["step"])
            crossing.append(int(r["at_tick"])+math.ceil(fork_lengths[int(r["lane"])]*TILE/stride))
        before=int(row["switch_tick"]);vals=sorted(crossing)
        viable=[k for k in range(max(100,vals[2]+1),min(1601,vals[-3]+1)) if sum(v<k for v in vals)>=3 and sum(v>=k for v in vals)>=3]
        if not viable:raise ValueError("GATE_SWITCH_NO_WINDOW: cannot fit both outlet states at original source composition")
        tick=min(viable,key=lambda k:(abs(k-before) if before in viable else abs(k-median(vals)),abs(k-before),k))
        row["switch_tick"]=tick
        switch_audit.append({"wave":index+1,"original_switch_tick":before,"switch_tick":tick,
                             "nominal_crossings_before":sum(v<tick for v in vals),"nominal_crossings_after":sum(v>=tick for v in vals),
                             "scope":"free movement ETA; actual combat and immutability checked in native probe"})
    route["special"]["schedule"]=cfg
    route["special"]["events"]=[{"id":"gate-wave-"+str(i+1),"type":"auto_sluice","label":"第%d波 自动闸"% (i+1),
                                  "wave":i+1,"tick":0,"open":r["open"],**({"switch_tick":r["switch_tick"],"then":r["then"]} if "switch_tick" in r else {})}
                                 for i,r in enumerate(cfg)]
    route["special"]["switch_audit"]=switch_audit
    return schedule

def _branch_cells(r,role):
    return [tuple(xy(v)) for v in r["special"]["paths"][role]["cells"]]

def validate(brief,route,scene,goal,wave,base):
    # Actual range on the two outlet-only segments (exclude common prefix and
    # shared tail) must create different useful investments. Overlap at a short
    # stretch is okay, comprehensive all-state coverage is not.
    s=goal["special"];r=route["special"]
    if s!=r:raise ValueError("GATE_SCHEMA: goal special differs from route")
    if not wave.get("accepted") or any(len(w["spawns"])<15 for w in wave["waves"]):
        raise ValueError("GATE_CAPACITY: entrance wave rejected")
    free,_=site_info(route,scene);free-=box_cells(goal)|set(goal["seals"])|set(s["reserved_cells"])
    branch=[_branch_cells(route,k)[:len(s["paths"][k]["exclusive_cells"])+2] for k in (0,1)]
    actors={k:v for k,v in base["actors"].items() if k in ("bigmouth","longneck","mushroom","deepseek","claude") and v["unlocked"] and v["cost"]<=base["food"]}
    exclusive=[[],[]];worst=0.
    for k in free:
        for a,actor in actors.items():
            radius=float(actor["high_radius"] if k==goal["high_cell"] else actor["radius"])
            covers=[sum(y-x for x,y in intervals(tuple(p),k,radius))/max(1.,(len(p)-1)*TILE) for p in branch]
            worst=max(worst,min(covers))
            for side in (0,1):
                if covers[side]>=.35 and covers[side]-covers[1-side]>=.20:
                    exclusive[side].append((k,a,round(covers[side],3),round(covers[1-side],3)))
    if worst>=.80:raise ValueError("GATE_SINGLE_SEAT: one free legal seat covers 80% of both exclusive banks")
    if not all(exclusive):raise ValueError("GATE_NO_DISTINCT_BANK_SEATS: missing affordable distinctive investment on at least one bank")
    return {"max_shared_bank_coverage":round(worst,4),"exclusive_bank_seats":[len(set(row[0] for row in p)) for p in exclusive],
            "examples":[sorted(p,key=lambda x:(-(x[2]-x[3]),x[0],x[1]))[:4] for p in exclusive],
            "scope":"true native range / outlet-only arc length; no single-seat victory claim"}
