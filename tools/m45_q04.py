"""Q04 / G051 winter counterraid — bounded, generated roads and real P04 tagged squads.
Builds only isolated data. Never populates the post-choice queue from a floor.
"""
from __future__ import annotations
from collections import Counter
import copy
from pathlib import Path
import random

from m45_route_geometry import W,H,DIRECTIONS,Rejected,xy,cell,sub,man,bends,inside,fixtures
import m45_routes as roads
from m45_wave_capacity import WINDOW,TILE,paths,common_merge,idx_data,shape,near,schedule_wave

SIDES=("north","south")
KIND="counterraid"
BOARD=(960,540)
# Same original house (63x57), flag, M3-C glyph and 82x21 badge.
# Actual visual foot center drawn 15px below the dispatch's center.
INK=(-40,-42,44,50)
CHOICE_PANEL=(302,12,678,149)

def rect_overlap(a,b):
    return a[0]<b[2] and b[0]<a[2] and a[1]<b[3] and b[1]<a[3]

def world(p):
    return (60+56*p[0],88+56*p[1])

def rect4(x,y,w,h):return (x,y,x+w,y+h)

def square(k):return [k,k+1,k+15,k+16]

def _nest_options(lane,other,board,home):
    # Locate a real 2x2 grass bay, adjacent to the lane's approach
    # but not directly on the first road tile or on another walked edge.
    shared=set(other)
    head=[(i,p) for i,p in enumerate(lane[1:9],1) if p not in shared]
    wanted=[]
    for y in range(H-1):
        for x in range(W-1):
            k=cell((x,y));foot=square(k)
            if any(p in board or p==home for p in foot):continue
            p=(x+.5,y+.5)
            q=world(p)
            ink=(q[0]+INK[0],q[1]+INK[1],q[0]+INK[2],q[1]+INK[3])
            if min(ink[0],ink[1])<4 or ink[2]>BOARD[0]-4 or ink[3]>BOARD[1]-4:continue
            if rect_overlap(ink,CHOICE_PANEL):continue
            if not head:continue
            i,approach=min(head,key=lambda t:(man(p,t[1]),t[0]))
            # Real walkers move backwards along their lane before crossing
            # one short bay. Other entry and shared lane are not the dispatch target.
            if man(p,approach)!=2.0:continue
            if min(man(p,s) for s in other[:9])<2.0:continue
            if man(p,xy(home))<3.5:continue
            wanted.append(dict(cell=k,footprint=foot,point=list(q),ink=list(ink),
                               approach_cell=cell(approach),approach_steps=i,
                               locality=round(man(p,lane[0]),2)))
    return wanted

def _assign(route,rng):
    # "north" is the upper arrival district, not the old P04 coordinates.
    lanes0=[[tuple(v) for v in lane] for lane in route["expanded"]]
    # Respect both the original labelled squad identities and actual new entrance ordering.
    lanes=sorted(lanes0,key=lambda l:(l[0][1],l[0][0]))
    if lanes!=lanes0:
        for key in ("paths","expanded","lengths","facility_cells"):
            route[key].reverse()
        route["mouths"].reverse()
        for i,m in enumerate(route["mouths"]):m["lanes"]=[i]
    board=set(route["road_cells"]);home=route["home_cell"]
    if board==set():raise Rejected("RAID_EMPTY_ROAD")
    if man(lanes[0][0],lanes[1][0])<5:raise Rejected("RAID_ENTRIES_NOT_DISTINCT")
    op=[_nest_options(lanes[i],lanes[1-i],board,home) for i in range(2)]
    elig=[]
    for a in op[0]:
        for b in op[1]:
            if set(a["footprint"])&set(b["footprint"]):continue
            if man(xy(a["cell"]),xy(b["cell"]))<4:continue
            if b["point"][1]<a["point"][1]-12:continue
            # Prefer both nest houses visibly close to their own entrances
            # with the north target actually above the second if possible.
            d=man(xy(a["cell"]),xy(b["cell"]))
            score=10-.40*(a["locality"]+b["locality"])+min(7,d)*.27+min(4,abs(a["point"][1]-b["point"][1])/56)*.33+rng.random()*.6
            elig.append((score,a,b))
    if not elig:raise Rejected("RAID_NO_TWO_READABLE_NEST_BAYS",detail=[len(op[0]),len(op[1])])
    _,a,b=max(elig,key=lambda row:row[0])
    reserves=sorted(set(a["footprint"]+b["footprint"]))
    if 120-len(board|{home}|set(reserves))<24:raise Rejected("RAID_NEST_LAND_SHORTAGE")
    tail=route["common_tail_steps"];lens=route["lengths"];spread=max(lens)-min(lens)
    # Classify by actual premerge marching cost; reviewer need not mistake a
    # mirrored asset or lane-id change for a distinct tactic.
    archetype="convergence" if tail>=14 and tail>=.45*min(lens) else ("long-side" if spread>=8 else "pinch")
    markers=[];path_refs=[]
    for i,(side,site) in enumerate(zip(SIDES,(a,b))):
        marker={"id":side,"type":"counterraid_nest","role":"nest","label":("北窝 · 果壳投手×2" if i==0 else "中窝 · 顺风哨兔×2"),"lane":i,"wave":2,
                "state":"selectable_after_wave_1","enemy":("shell_thrower" if i==0 else "wind_hare"),**site}
        markers.append(marker)
        path_refs.append({"id":"dispatch_"+side,"type":"counterraid_dispatch","lane":i,"from":"warehouse","along":"reverse_lane","approach_cell":site["approach_cell"],"cells":[site["approach_cell"],site["cell"]],"end":site["point"]})
    route["special"]={"kind":KIND,"archetype":archetype,"reserved_cells":reserves,"markers":markers,"paths":path_refs,
                      "events":[{"id":"counterraid_decision","type":"choose_one_nest","wave":2,"before":"start_wave","targets":list(SIDES),"direct_before":17,"direct_after":15,"removed":2}],
                      "strategy":{"exclusive_steps":[lens[0]-tail,lens[1]-tail],"shared_steps":tail,"length_spread":spread}}
    route["reserved_cells"]=sorted(set(route["reserved_cells"])|set(reserves))
    return route

def entrance_reference(base):
    """Derived G051 encounter. Leave original export and old 24 candidates immutable.
    Rename only tagged southern reinforcements; the capacity pass must measure
    the mole's actual width and speed rather than old hare timing.
    """
    ref=copy.deepcopy(base)
    cfg=ref['mechanic_spec']['counterraid']
    if ref['source']!='G051' or ref['sample']!='P04' or cfg['wave']!=2:
        raise ValueError('RAID_SOURCE_INVALID')
    for t in cfg['targets']:
        if t['id']=='south':
            if t['enemy'] not in ('wind_hare','burrow_mole') or t['lane']!=1:raise ValueError('RAID_SOURCE_GROUP')
            t.update(enemy='burrow_mole',threat='遁地绕过前排')
    w=ref['waves'][cfg['wave']-1]
    for rs in [w['spawns'],*w['branches'].values()]:
        for ev in rs:
            if ev.get('counterraid_group')=='south':
                if ev['enemy'] not in ('wind_hare','burrow_mole') or ev['lane']!=1:raise ValueError('RAID_SOURCE_TAG')
                ev['enemy']='burrow_mole'
    for side in SIDES:
        if w['branches'][side]!=[r for r in w['spawns'] if r.get('counterraid_group')!=side]:raise ValueError('RAID_SOURCE_BRANCH')
    return ref

def entrance_nests(route,brief,rng):
    """The same physical mouth is a spawn and a nest. No fake building land."""
    if len(route['expanded'])!=2 or len(route['mouths'])!=2:raise Rejected('RAID_REQUIRES_TWO_MOUTHS')
    lanes=[[tuple(v) for v in l] for l in route['expanded']]
    if lanes[1][0][::-1]<lanes[0][0][::-1]:
        lanes.reverse()
        for key in ('paths','expanded','lengths','mouths','facility_cells'):route[key].reverse()
    if man(lanes[0][0],lanes[1][0])<5:raise Rejected('RAID_ENTRIES_NOT_DISTINCT')
    markers=[];refs=[]
    for i,(lane,side,enemy,label) in enumerate(zip(lanes,SIDES,('shell_thrower','burrow_mole'),('果壳投手','掘地小鼹鼠'))):
        pos=lane[0];k=cell(pos);pt=world(pos);ink=[pt[0]+INK[0],pt[1]+INK[1],pt[0]+INK[2],pt[1]+INK[3]]
        if rect_overlap(ink,CHOICE_PANEL):raise Rejected('RAID_ENTRY_UNDER_CHOICE_PANEL')
        route['mouths'][i]['lanes']=[i]
        markers.append(dict(id=side,type='counterraid_nest',role='nest',label=('北窝' if i==0 else '中窝')+' · '+label+'×2',
                        lane=i,wave=2,state='selectable_after_wave_1',enemy=enemy,cell=k,footprint=[k],point=list(pt),
                        ink=ink,approach_cell=k,approach_steps=0,locality=0))
        refs.append(dict(id='dispatch_'+side,type='counterraid_dispatch',lane=i,along='reverse_lane',approach_cell=k,cells=[k],end=list(pt),**{'from':'warehouse'}))
    lens=route['lengths'];tail=route['common_tail_steps'];spread=max(lens)-min(lens)
    archetype='convergence' if tail>=14 and tail>=.45*min(lens) else ('long-side' if spread>=8 else 'pinch')
    route['special']=dict(kind=KIND,policy='entrance-nests-v2',region_look=brief['region'],markers=markers,paths=refs,reserved_cells=[],archetype=archetype,
        events=[dict(id='counterraid_decision',type='choose_one_nest',wave=2,before='start_wave',targets=list(SIDES),direct_before=17,direct_after=15,removed=2)],
        strategy=dict(exclusive_steps=[n-tail for n in lens],shared_steps=tail,length_spread=spread))
    return route

def generate(brief,seed,budget=24):
    if not 1<=budget<=24 or brief.get("goal_kind")!=KIND:raise ValueError("RAID_BRIEF")
    if brief.get('id')!='Q04':
        from m45_production_roads import generate as production
        return production(brief,seed,budget,adapt=entrance_nests)
    # Same reviewed M3A source generation and hard geometry as Q01–Q03:
    # search a balanced set of 2-entry ordinary directed lane graphs and add
    # special geometry constraints. No authored full Q road or old P04 route.
    b=dict(brief,goal_kind="warehouse",mouth_range=[2,2]);rng=random.Random(seed)
    all_ok=[];seen=set();rejects=[];attempts=0;source_audit=[]
    ceiling=budget*30
    counts=Counter()
    for round_ in range(4):
        bank=roads._bank((seed+round_*104729)&0xffffffff)
        families=bank["bank"].copy();rng.shuffle(families)
        sched=[]
        for f in families:
            rr=f["rows"].copy();rng.shuffle(rr);sched.append((f,rr))
        source_audit.append({"seed":(seed+round_*104729)&0xffffffff,"version":bank["version"],"source_sha256":bank["source_sha256"]})
        for pos in range(max((len(rr) for f,rr in sched),default=0)):
            for f,rr in sched:
                if pos>=len(rr) or attempts>=ceiling:continue
                r=rr[pos];attempts+=1
                try:
                    q=roads._candidate(b,f,r,bank["source_sha256"],2,rng,seed)
                    if q["fingerprint"] in seen:raise Rejected("GEOM_MIRROR_TRANSLATION_OR_LANE_RENAME")
                    q=entrance_nests(q,brief,rng) if brief.get("runtime_rules")=="effective-v3" else _assign(q,rng)
                except Rejected as exc:
                    d=exc.row();d.update(family=f["family"],source_variant_index=r["j"],round=round_);rejects.append(d);continue
                seen.add(q["fingerprint"]);all_ok.append(q);counts[q["special"]["archetype"]]+=1
                if all(counts[k]>=max(1,budget//3) for k in ("long-side","pinch","convergence")):break
            if attempts>=ceiling or all(counts[k]>=max(1,budget//3) for k in ("long-side","pinch","convergence")):break
        if attempts>=ceiling or all(counts[k]>=max(1,budget//3) for k in ("long-side","pinch","convergence")):break
    buckets={k:[r for r in all_ok if r["special"]["archetype"]==k] for k in ("long-side","pinch","convergence")}
    final=[]
    while len(final)<budget and any(buckets.values()):
        for k in buckets:
            if len(final)<budget and buckets[k]:final.append(buckets[k].pop(0))
    return {"routes":final,"rejections":rejects,"attempts":attempts,"attempt_limit":ceiling,"shortfall":budget-len(final),
            "source_audit":{"version":"counterraid-bays-v1","sources":source_audit,"legal_archetypes":dict(counts)}}

def _receipt(base,pp,rows):
    # Removal is an exact subset of a passing queue. Still independently
    # verify every pair; there is no second reschedule nor dynamic refill.
    ss=list(map(shape,pp));same=serious=0;ports=Counter()
    for row in rows:ports[cell(pp[row["lane"]][0])]+=1
    for i,a in enumerate(rows):
        for b in rows[i+1:]:
            if a["lane"]!=b["lane"]:continue
            gap=int(b["at_tick"])-int(a["at_tick"])
            same+=gap==0
            if gap>=0:serious+=near(idx_data(base,a["lane"],a,ss),idx_data(base,b["lane"],b,ss),gap)[0]
    return {"direct":len(rows),"same_mouth_tick_pairs":same,"unforced_serious_frames":serious,"ports":{str(k):n for k,n in sorted(ports.items())}}

def compile_waves(brief,route,base):
    if base["sample"]!="P04" or base["source"]!="G051":raise ValueError("RAID_SOURCE_INVALID")
    from m45_wave_capacity import digest
    pp=paths(route);spec=base["mechanic_spec"]["counterraid"];ws=[]
    for src in base["waves"]:
        data=schedule_wave(base,pp,src)
        if not data["capacity"]["accepted"]:raise ValueError("RAID_WINDOW: no legal rearrangement in retained original time window W"+str(src["wave"]))
        if src["wave"]==spec["wave"]:
            full=data["spawns"];branches={};receipt={}
            for side in SIDES:
                label=next(t for t in spec["targets"] if t["id"]==side)
                actual=[r for r in full if r.get("counterraid_group")==side]
                if len(actual)!=2 or any(r["lane"]!=label["lane"] or r["enemy"]!=label["enemy"] for r in actual):
                    raise ValueError("RAID_TAG_LANE: tagged true reinforcements moved or changed")
                later=[copy.deepcopy(r) for r in full if r.get("counterraid_group")!=side]
                original=src["branches"][side]
                fmt=lambda w:Counter(tuple(sorted((k,v) for k,v in r.items() if k not in {"at_tick","lane"})) for r in w)
                if fmt(later)!=fmt(original):raise ValueError("RAID_BRANCH_INVENTORY")
                r=_receipt(base,pp,later)
                if r["direct"]<15 or r["direct"]!=len(full)-2 or r["same_mouth_tick_pairs"] or r["unforced_serious_frames"]:
                    raise ValueError("RAID_BRANCH_CLEARANCE")
                branches[side]=later;receipt[side]=r
            data["branches"]=branches
            data["branch_receipts"]=receipt
        ws.append(data)
    return {"source":base["source"],"sample":base["sample"],"source_digest":digest(base),"waves":ws,"accepted":True,"roster_scaled":False,
            "special":{"kind":"counterraid","wave":spec["wave"],"source_target_spec":spec["targets"],"removal":"only exact selected group; no timing rewrite nor refill"}}

def validate(brief,route,scene,goal,wave,base):
    # Reject candidate if the nest silhouette or label overlaps a real
    # scenic alpha rect, another home skin or treasure occupancy.
    s=route["special"];g=goal.get("special",s)
    if g!=s or len(s.get("markers",[]))!=2:raise ValueError("RAID_PROJECTION")
    if set(s["reserved_cells"]) & (set(scene["free_cells"])|set(scene["solid"])|set(route["road_cells"])):raise ValueError("RAID_RESERVE")
    from m45_contract import box_cells
    if set(s["reserved_cells"]) & (box_cells(goal)|set(goal["seals"])|{goal["high_cell"],goal["home_cell"]}):raise ValueError("RAID_BOX_OR_FOOT")
    forbidden=[]
    for o in scene.get("objects",[]):
        p=o.get("alpha_rect",o.get("world_rect"))
        if p:forbidden.append(rect4(*p))
    for a in scene.get("accents",[])+scene.get("edges",[]):
        if len(a)>=5:forbidden.append(rect4(*a[1:5]))
    for hk,homefit in scene.get("home",{}).get("skin_fits",{}).items():
        p=homefit.get("world_rect")
        if p:forbidden.append(rect4(*p))
    for marker in s["markers"]:
        if any(rect_overlap(marker["ink"],p) for p in forbidden):raise ValueError("RAID_NEST_VISUAL_OVERLAP")
    src=base["waves"][int(base["mechanic_spec"]["counterraid"]["wave"])-1]
    this=wave["waves"][src["wave"]-1]
    for side in SIDES:
        if this["branches"][side]!=[r for r in this["spawns"] if r.get("counterraid_group")!=side]:raise ValueError("RAID_NONEXACT_REMOVAL")
    from m45_capacity import intervals
    lanes=paths(route);merge=common_merge(lanes);free=set(scene["free_cells"])-box_cells(goal)-set(goal["seals"])-set(scene.get("blocked_click_cells",[]))
    # Each branch owns a genuinely distinct affordable ranged or melee opportunity
    # before convergence. Do not admit a design where the best single central tile
    # covers both arrival districts before the player has made a decision.
    longneck=base["actors"]["longneck"];rad=float(longneck["radius"])
    if not longneck["unlocked"] or longneck["cost"]>base["food"]:rad=float(base["actors"]["bigmouth"]["radius"])
    choices=[]
    for i in range(2):
        candidates=[]
        for k in free:
            here=intervals(lanes[i],k,rad);other=intervals(lanes[1-i],k,rad)
            reach=lambda iv,j:sum(max(0.,min(b,TILE*merge[j])-a) for a,b in iv)
            own,opp=reach(here,i),reach(other,1-i)
            if own>=56 and own>=opp+40:candidates.append((k,own,opp))
        if not candidates:raise ValueError("RAID_NO_DISTINCT_PREMERGE_DEFENSE:"+str(i))
        choices.append(candidates)
    if not any(man(xy(a[0]),xy(b[0]))>=3 for a in choices[0] for b in choices[1]):raise ValueError("RAID_DEFENSES_TOO_CLOSE")
    return {"kind":KIND,"archetype":s["archetype"],"exclusive_strategy":s["strategy"],
            "distinct_premerge_feet":[[{"cell":x[0],"own_reach_px":round(x[1],1),"other_reach_px":round(x[2],1)} for x in sorted(a)] for a in choices],
            "source_decision_wave":src["wave"],"source_actor_ids":[m["enemy"] for m in s["markers"]],
            "branch_receipts":this["branch_receipts"],"scope":"actual source rows and geometric affordable range; no battle win prediction"}
