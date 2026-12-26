"""Versioned read-only projection of a signed candidate into the rules the isolated player uses.
Do not replace the candidate or use this view to edit, re-sign, or pay rewards.
"""
from __future__ import annotations
import copy
import hashlib
import json
import math
from pathlib import Path
from m45_contract import ROOT, REFERENCE, box_cells, canonical, digest

POLICY_PATH = ROOT / "game/tests/m45_effective_rules.json"
POLICY = json.loads(POLICY_PATH.read_bytes())
SCHEMA = POLICY["schema"]
ACTORS = tuple(POLICY["actors"])
TILE = POLICY["tile"]

def half_up(n):
    return math.floor(n + 0.5)

def effective_base(raw_reference, brief=None, original_range=False):
    """Always start from recorded base range, not the last display profile (idempotent)."""
    ref = copy.deepcopy(raw_reference)
    p, q = POLICY["radius_scale"]
    for key in ACTORS:
        a = ref["actors"][key]
        base = a.setdefault("original_radius", a["radius"])
        original_high = a.setdefault("original_high_radius", a["high_radius"])
        a["radius"] = base if original_range else half_up(base * p / q)
        a["high_radius"] = a["radius"] + original_high - base
        if "stats" in a: a["stats"]["radius"] = a["radius"]
    ref["effective_range_profile"] = "original" if original_range else SCHEMA
    b = brief or {}
    if b.get("id") == "Q22" or b.get("id") == "Q04" and b.get("runtime_rules") == "effective-v3":
        targets = ref["mechanic_spec"]["counterraid"]["targets"]
        if any(t["id"] == "south" and t["enemy"] == "wind_hare" for t in targets):
            from m45_q04 import entrance_reference
            ref = entrance_reference(ref)
    return ref

def read_reference(candidate):
    key = candidate["brief"].get("reference", candidate["qid"])
    if not (isinstance(key,str) and key.startswith("Q") and key[1:].isascii() and key[1:].isdigit()):
        raise ValueError("Unexpected reference id")
    ref = json.loads((REFERENCE / (key + ".json")).read_bytes())
    if candidate["brief"]["source"] != ref["source"]:
        raise ValueError("Native reference level mismatch")
    return ref

def _cell(p): return p[1]*15+p[0]
def _point(p): return [POLICY["origin"][0]+TILE*p[0], POLICY["origin"][1]+TILE*p[1]]
def _along(tiles,distance):
    t=distance/TILE;i=min(math.floor(t),len(tiles)-2)
    return _point([a+(b-a)*(t-i) for a,b in zip(tiles[i],tiles[i+1])])

def escort_events(route, special, waves, speed=58, step=.05):
    """Project ordered events from actual station travel, not from frozen quarter-tile art.
    A source occurrence, not a rounded position or shared tick, identifies a hunter.
    """
    cfg=POLICY["escort"];lane=special["lane"];tiles=route["expanded"][lane]
    length=(len(tiles)-1)*TILE;st=special["stations"];expected=special["ambushes"]
    result=[];resolved=set()
    for wi, wave in enumerate(waves):
        prior=[]; start=st[wi-1]["progress"]*length if wi else 0
        stop=st[wi]["progress"]*length
        for ri,row in enumerate(wave["spawns"]):
            if "ambush_progress" not in row: continue
            matches=[(i,v) for i,v in enumerate(expected) if i not in resolved and
                     v["wave"]==wi+1 and v["at_tick"]==row["at_tick"] and v["enemy"]==row["enemy"] and
                     math.isclose(v["progress"],row["ambush_progress"],abs_tol=1e-8)]
            if len(matches)!=1:raise ValueError(f"ESCORT_PROJECTION: missing or ambiguous occurrence W{wi+1}/{ri}")
            idx,source=matches[0]; resolved.add(idx)
            tick=row["at_tick"];car=min(stop,start+tick*speed*step)
            anchor=_along(tiles,car); w0,w1=cfg["progress_window"]
            for gap in cfg["next_lane_offsets" if prior else "first_lane_offsets"]:
                d=car+gap
                if not length*w0 <= d <= length*w1: continue
                pt=_along(tiles,d)
                if math.dist(anchor,pt)<cfg["min_cart_world_px"]:continue
                if any(math.dist(old,pt)<cfg["min_adjacent_spawn_world_px"] for old in prior):continue
                break
            else:raise ValueError(f"ESCORT_NO_SAFE_NEAR_LANDING: W{wi+1} tick {tick} cell {_cell(tiles[half_up(car/TILE)])}")
            if source["warning_tick"]!=tick-cfg["warning_ticks"]:raise ValueError("ESCORT_WARNING_TICKS")
            prior.append(pt)
            result.append({**source,"spawn_index":ri,"id":f"ambush-{wi+1}-{source['source_index']}",
                "point":[round(x,6) for x in pt],"cell":_cell(tiles[half_up(d/TILE)]),"distance_px":d,
                "car_distance_px":car,"clearance_px":abs(d-car),"world_clearance_px":round(math.dist(anchor,pt),6),
                "progress":d/length,"authored_progress":source["progress"]})
    if len(resolved)!=len(expected):raise ValueError("ESCORT_PROJECTION: orphan signed event")
    return result

def _raid(candidate,s,waves):
    released={k for k in s.get('reserved_cells',[]) if k not in candidate['route']['road_cells']}
    ids=set()
    source=candidate["route"]["expanded"];target_rows=[]
    for m in s["markers"]:
        if m["type"]!="counterraid_nest": continue
        gate=source[m["lane"]][0];k=_cell(gate);px,py=_point(gate)
        enemy=m["enemy"]
        if candidate["qid"]=="Q04" and m["id"]=="south" and enemy=="wind_hare":
            enemy=POLICY["raid_legacy_south"];m["label"]="中窝 · 掘地小鼹鼠×2"
        if enemy not in POLICY["raid_threats"] or enemy in ids:raise ValueError("RAID_EFFECTIVE_TARGET")
        ids.add(enemy)
        m.update(cell=k,approach_cell=k,approach_steps=0,point=[px,py],footprint=[k],locality=0,
                 ink=[px-40,py-42,px+44,py+50],enemy=enemy)
        for dispatch in s["paths"]:
            if dispatch.get("lane")==m["lane"]:
                dispatch.update(approach_cell=k,cells=[k],end=[px,py],
                                traversal_cells=[_cell(pt) for pt in reversed(source[m["lane"]])])
        full=waves[m["wave"]-1]["spawns"]
        tagged=[r for r in full if r.get("counterraid_group")==m["id"]]
        if not tagged or any(r["lane"]!=m["lane"] for r in tagged):raise ValueError("RAID_SQUAD_LOST")
        for row in tagged:row["enemy"]=enemy
        target_rows.append(dict(id=m["id"],enemy=enemy,cell=k,lane=m["lane"],count=len(tagged),wave=m["wave"],label=m["label"]))
    if len(ids)!=2:raise ValueError("RAID_TWO_DIFFERENT_TARGETS_REQUIRED")
    for t in target_rows:
        w=waves[t["wave"]-1];w.setdefault("branches",{})[t["id"]]=[copy.deepcopy(r) for r in w["spawns"] if r.get("counterraid_group")!=t["id"]]
        if len(w["branches"][t["id"]])<15:raise ValueError("RAID_AFTER_CHOICE_BELOW_15")
    s['reserved_cells']=[]
    return released,target_rows

def project_candidate(candidate, original_range=False, reference=None):
    """Derived, reproducible read model; the immutable signed source is always independently available."""
    from m45_capacity import tactics
    from m45_wave_capacity import paths
    raw_ref = reference or read_reference(candidate)
    ref = effective_base(raw_ref, candidate['brief'],original_range)
    r,sc,g=candidate["route"],candidate["scene"],candidate["goal"]
    ws=copy.deepcopy(candidate["wave"]["waves"])
    s=copy.deepcopy(g.get("special") or {"kind":g["kind"],"markers":[],"paths":[],"events":[]})
    kind=s["kind"];released=set();raids=[];amb=[]
    if kind=="counterraid":released,raids=_raid(candidate,s,ws)
    if kind=="escort":
        amb=escort_events(r,s,ws,s["speed"],ref["step"])
        for a in amb:
            ws[a["wave"]-1]["spawns"][a["spawn_index"]]["ambush_progress"]=a["progress"]
            for m in s["markers"]:
                if m["id"]==a["id"]:m.update(cell=a["cell"],point=a["point"],progress=a["progress"])
        pending=list(amb)
        for e in s["events"]:
            if e.get("kind")!="ambush":continue
            a=next((v for v in pending if v["wave"]==e["wave"] and v["at_tick"]==e["tick"]
              and ("source_index" not in e or v["source_index"]==e["source_index"])
              and math.isclose(e["progress"],v["authored_progress"],abs_tol=1e-8)),None)
            if a is None:raise ValueError("ESCORT_ORPHAN_CUE")
            pending.remove(a)
            e.update(cell=a["cell"],point=a["point"],progress=a["progress"],source_index=a["source_index"],enemy=a["enemy"])
        if pending:raise ValueError("ESCORT_MISSING_CUE")
        s["ambushes"]=amb
    homes=set(s.get("home_cells",[g["home_cell"]]))
    road=set(r["road_cells"]);solid=set(sc["solid"])
    reserved=(set(r["reserved_cells"]) | set(s.get("reserved_cells",[]))) - released
    pads=set(range(120))-homes-road-solid-reserved
    locked=set(g["seals"]);loot=box_cells(g)
    if not (locked|loot)<=pads or locked&loot:raise ValueError("EFFECTIVE_PAD_CONFLICT")
    free=pads-locked-loot
    hidden=set(sc.get("hidden_cells",[]))|set(sc.get("blocked_click_cells",[]))
    high=g["high_cell"]
    actors={name:{k:v for k,v in ref["actors"][name].items() if k in ('radius','high_radius','original_radius','original_high_radius','unlocked','cost')} for name in ACTORS}
    pp=paths(r)
    for w in ws:
        if raids:
            w["capacity"]=_fixed_entrance_capacity(w,pp,ref)
            if 'branches' in w:
                for side,branch in w['branches'].items():
                    order=[idx for idx,row in zip(w['source_order'],w['spawns']) if row.get('counterraid_group')!=side]
                    cap=_fixed_entrance_capacity({'spawns':branch,'source_order':order},pp,ref)
                    w['branch_receipts'][side]=dict(direct=len(branch),ports={str(p['cell']):p['counts'] for p in cap['ports']},
                        same_mouth_tick_pairs=cap['same_tick_pairs'],unforced_serious_frames=cap['severe_ticks'])
    # Same exact segment/circle solver used for the producer; review the active profile, not the frozen report.
    analysis=tactics(candidate['brief'],pp,dict(sc,free_cells=sorted(pads)),g,ref,ws)
    if kind in ('escort','sluice'):
        # Mechanism-specific coverage helpers use the same effective reference and real foot set.
        if kind=='escort': from m45_q07 import validate as validate_effective
        else: from m45_q05_gate import validate as validate_effective
        try:
            analysis['special']=validate_effective(candidate['brief'],dict(r,special=s),dict(sc,free_cells=sorted(pads)),
                dict(g,special=s),dict(candidate['wave'],waves=ws),ref) or {}
        except ValueError as exc:
            # Archived candidates stay playable even when today's screening would reject them.
            analysis['special']={'current_screen_rejection':str(exc)}
    elif kind=='counterraid':
        from m45_wave_capacity import common_merge
        from m45_capacity import intervals
        split=common_merge(pp)
        unit=next((u for u in ('longneck','bigmouth') if actors[u]['unlocked'] and actors[u]['cost']<=ref['food']),None)
        choices=[]
        for i,lane in enumerate(pp):
            hits=[]
            for k in sorted(free-hidden):
                if not unit:continue
                radius=actors[unit]['high_radius' if k==high else 'radius']
                cover=[sum(max(0.,min(b,split[j]*TILE)-a) for a,b in intervals(p,k,radius)) for j,p in enumerate(pp)]
                if cover[i]>=56 and cover[i]>=cover[1-i]+40:hits.append(dict(cell=k,own_reach_px=round(cover[i],1),other_reach_px=round(cover[1-i],1)))
            choices.append(hits)
        decision=ws[raids[0]['wave']-1]
        analysis['special']=dict(kind=kind,archetype=s['archetype'],exclusive_strategy=s['strategy'],distinct_premerge_feet=choices,
             source_decision_wave=raids[0]['wave'],source_actor_ids=[x['enemy'] for x in raids],branch_receipts=decision['branch_receipts'])
    entrances=[]
    for m in r["mouths"]:
        ids=[i for i,p in enumerate(r["expanded"]) if _cell(p[0])==m["cell"]]
        if set(ids)!=set(m["lanes"]):raise ValueError("ENTRANCE_LANE_ID_MISMATCH")
        entrances.append({**m,"lanes":ids,"point":_point(r["expanded"][ids[0]][0])})
    native={"actors":actors,"high_cell":high,"free_cells":sorted(free),"pad_cells":sorted(pads),
        "unobscured_free_cells":sorted(free-hidden),"seals":sorted(locked),"treasure_cells":sorted(loot),
        "entrances":entrances,"counterraid":raids,"ambushes":amb,"wave_spawns":[w["spawns"] for w in ws]}
    policy_hash=hashlib.sha256(POLICY_PATH.read_bytes()).hexdigest()
    result={"schema":SCHEMA,"candidate_id":candidate["candidate_id"],"qid":candidate["qid"],"id":candidate['id'],
        "source_candidate_digest":digest(candidate),"rules_sha256":policy_hash,
        "projection_code_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "reference_digest":digest(raw_ref),"original_range":bool(original_range),
        "native":native,"goal":{"special":s},"wave":{"waves":ws},"report":analysis,
        "scene":{"free_cells":sorted(pads),"released_legacy_footprints":sorted(released-road-homes-solid)},
        "hints":POLICY["preparation_hint"],"scope":"runtime-rule projection, not a combat outcome"}
    result["effective_id"]=digest(result)
    return result


def write_snapshot(doc,evidence,original_range=False):
    """Write a new per-run native witness only; never writes the original frozen file."""
    e=project_candidate(doc,original_range)
    target=Path(evidence)/'effective.json';data=canonical(e)
    with target.open("xb") as f:f.write(data)
    return hashlib.sha256(data).hexdigest()

def _fixed_entrance_capacity(w,pp,ref):
    """Observe the actual frozen order; never invoke a scheduler on a historic candidate."""
    from collections import Counter,defaultdict
    from itertools import combinations
    from m45_wave_capacity import shape,idx_data,near,locked,WINDOW,percentile,common_merge
    rows=w['spawns'];order=w['source_order'];ss=[shape(p) for p in pp];ports=defaultdict(list)
    arrivals=defaultdict(list);merge_at=defaultdict(list);merges=common_merge(pp)
    keys={};warnings=[]
    for i,row in enumerate(rows):
        lane,tick=row["lane"],row["at_tick"]
        if locked(row):warnings.append({"source_index":order[i],"actor":row["enemy"],"tick":tick,"lane":lane})
        if 'ambush_progress' in row:continue
        ports[_cell(pp[lane][0])].append(i);keys[i]=idx_data(ref,lane,row,ss)
        v=keys[i][1];arrivals[lane].append(tick+(len(pp[lane])-1)*TILE/v)
        merge_at[lane].append(tick+merges[lane]*TILE/v)
    loads=[];gaps=[];dist=[];bad=[];same=count=severe=0
    for k in sorted({_cell(p[0]) for p in pp}):
        ii=ports[k];ts=[rows[i]["at_tick"] for i in ii]
        loads.append(dict(cell=k,counts=len(ii),start_tick=min(ts,default=None),tail_tick=max(ts,default=None),enemies=dict(Counter(rows[i]["enemy"] for i in ii))))
        for a,b in zip(ii,ii[1:]):
            x,y=keys[a],keys[b];ta,tb=rows[a]["at_tick"],rows[b]["at_tick"]
            safe=next(g for g in range(1,math.ceil(WINDOW/x[1])+2) if not near(x,y,g)[0])
            gaps.append(dict(cell=k,**{'from':ta},to=tb,gap=tb-ta,minimum_safe_this_order=safe,margin_ticks=tb-ta-safe,
                faster_follower=y[1]>x[1],stride_px=[x[1],y[1]],visual_feet_width_px=[x[2],y[2]],actors=[rows[a]['enemy'],rows[b]['enemy']]))
        for a,b in combinations(ii,2):
            ta,tb=rows[a]["at_tick"],rows[b]["at_tick"];fr,d=near(keys[a],keys[b],tb-ta);same+=ta==tb
            if d is not None:dist.append(d)
            if fr:
                count+=1;severe+=fr
                if len(bad)<5:bad.append(dict(cell=k,ids=[order[a],order[b]],ticks=[ta,tb],near_px=d,frames=fr))
    return dict(accepted=not(count or same),scope="audit of fixed effective rows, nominal 20Hz/84px, not combat",
        ports=loads,start_tick=rows[0]['at_tick'],tail_tick=rows[-1]['at_tick'],same_tick_pairs=same,severe_pairs=count,severe_ticks=severe,
        tightest=sorted(gaps,key=lambda x:(x['margin_ticks'],x['gap']))[:3],nearest_px={"min":min(dist,default=None),"p10":percentile(dist,.1)},
        merge_cell=_cell(pp[0][merges[0]]),merge_eta=[percentile(merge_at[i],.5) for i in range(len(pp))],
        merge_eta_range=[[percentile(merge_at[i],0),percentile(merge_at[i],1)] for i in range(len(pp))],
        home_eta=[[percentile(arrivals[i],p) for p in (0,.5,1)] for i in range(len(pp))],
        fixed_warning_ticks=sorted(warnings,key=lambda x:x['source_index']),attempts=0,witness=bad[0] if bad else None,overlap_witnesses=bad,lower_bound_proof=None)

def view_as_candidate(candidate,projection):
    """Display-only candidate-shaped data. No resealing, no authority to save or play this view."""
    if projection['candidate_id']!=candidate['candidate_id']:raise ValueError("Different projection/source")
    v=copy.deepcopy(candidate)
    n=projection['native']
    if v['goal'].get('special'):
        v['goal']['special']=copy.deepcopy(projection['goal']['special'])
        v['route']['special']=copy.deepcopy(v['goal']['special'])
    if n['counterraid']:
        released=set(projection['scene']['released_legacy_footprints'])
        v['route']['reserved_cells']=[k for k in v['route']['reserved_cells'] if k not in released]
        v['scene']['technical_reserved']=[k for k in v['scene']['technical_reserved'] if k not in released]
        for target in v['wave'].get('special',{}).get('source_target_spec',[]):
            current=next(x for x in n['counterraid'] if x['id']==target['id'])
            target['enemy']=current['enemy']
            if current['enemy']=='burrow_mole':target['threat']='遁地绕过前排'
    if n['ambushes']:v['wave']['ambush_mapping']=copy.deepcopy(n['ambushes'])
    v['wave']['waves']=copy.deepcopy(projection['wave']['waves'])
    v['scene']['free_cells']=n['pad_cells'].copy()
    v['report']=copy.deepcopy(projection['report'])
    # Hashes/signature describe the RAW object, not this non-editable display.
    v.pop('hashes',None);v['view_only']=True
    v['effective_id']=projection['effective_id'];v['source_candidate_id']=candidate['candidate_id'];v['rules_schema']=SCHEMA
    return v
