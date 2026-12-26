"""Repair only boss/ordinary spacing when the boss-specific speed changes the first
84 px. Keep every spawn slot and normal/ranged warning; if fixed ranged slots make the problem infeasible, explicitly register any ranged timing change without shortening its cast preview.
physical mouth, lane, roster, wave tail and encounter phase unchanged."""
from copy import deepcopy
from m45_effective import _fixed_entrance_capacity
from m45_wave_capacity import paths,shape,idx_data,near,cell

def effective_native_boss_config(gid,boss):
    """Mirror only the actual level-keyed birth override from Mechanics.boss_spec.
    The original authored hp remains available for history; don't rewrite formal data.
    """
    if gid!="G100" or boss["id"]!="furrow_ram":return boss
    from pathlib import Path
    import re
    from hashlib import sha256
    path=Path(__file__).resolve().parents[1]/"game/scripts/garden_guard/s7_2_mechanics.gd"
    text=path.read_text(encoding="utf8")
    source=re.search(r'const G100_BREAKTHROUGH := \{([\s\S]*?)\n\}',text)
    if not source or 'if level_id == "G100" and block_mode == "breakthrough" and id == "furrow_ram":' not in text:
        raise ValueError("M67_G100_NATIVE_BIRTH_OVERRIDE_CHANGED")
    hp=re.search(r'"hp":\s*(\d+)',source[1])
    if not hp:raise ValueError("M67_G100_OVERRIDE_MISSING_HP")
    value=deepcopy(boss);value["hp"]=int(hp[1])
    value["birth_hp_source"]="s7_2_mechanics.gd::G100_BREAKTHROUGH"
    value["birth_hp_source_sha256"]=sha256(source[0].encode("utf8")).hexdigest()
    return value

def witness(w,sp,ref,pp):
    row=deepcopy(w)
    b=next(s for s in row["spawns"] if s.get("boss"))
    ref=dict(ref,enemies=dict(ref["enemies"]))
    tag="m67_boss_"+b["enemy"];src=ref["enemies"][b["enemy"]];ref["enemies"][tag]=dict(src,speed=src["speed"]*sp["boss"]["speed_multiplier"])
    actor=b["enemy"];b["enemy"]=tag
    cap=_fixed_entrance_capacity(row,pp,ref)
    for note in cap["fixed_warning_ticks"]:
        if note["actor"]==tag:note["actor"]=actor
    return cap

def fix_if_required(c,ref):
    sp=c["goal"]["special"]
    w=c["wave"]["waves"][sp["boss_wave"]-1];pp=paths(c["route"]);before=witness(w,sp,ref,pp)
    if before["accepted"]:return False
    base=w["spawns"];bs=next(r for r in base if r.get("boss"))
    bidx=base.index(bs);mouth=cell(pp[bs["lane"]][0])
    ids=[i for i,r in enumerate(base) if cell(pp[r["lane"]][0])==mouth]
    fixed={i for i in ids if base[i]["lane"]!=bs["lane"] or base[i]["enemy"] in ("shell_thrower","chestnut_slinger") or any(k in base[i] for k in ("throw_damage","ambush_progress","counterraid_group","cart_hunter"))}
    movable=[i for i in ids if i not in fixed]
    ss=[shape(v) for v in pp];keys={i:idx_data(ref,base[i]["lane"],base[i],ss) for i in ids}
    sh,speed,width=keys[bidx];keys[bidx]=(sh,speed*sp["boss"]["speed_multiplier"],width)
    used=set();prev=[]; visits=0
    def place(j):
        nonlocal visits
        visits+=1
        if visits>180000:return False
        if j==len(ids):return True
        slot=ids[j];t=base[slot]["at_tick"];choices=[slot] if slot in fixed else sorted((i for i in movable if i not in used),key=lambda i:(abs(i-slot),i))
        seen=set()
        for i in choices:
            key=keys[i]
            # Equal kinematics are equivalent for this search; prefer the nearest authored actor of that type.
            if key in seen:continue
            seen.add(key)
            if any(near(k,key,t-old)[0] for _,old,k in prev):continue
            used.add(i);prev.append((i,t,key))
            if place(j+1):return True
            used.remove(i);prev.pop()
        return False
    if not place(0):
        # Only if every fixed-ranged assignment is proven infeasible, let one ranged
        # actor use a different *existing* slot on its own lane. Native casting
        # telegraphs are attached to the actor; no warning/damage setting is removed.
        anchored=fixed.copy()
        alternatives=sorted((i for i in anchored if base[i]["enemy"] in ("shell_thrower","chestnut_slinger") and base[i]["lane"]==bs["lane"]),reverse=True)
        for i in alternatives:
            fixed=anchored-{i};movable=[j for j in ids if j not in fixed];used.clear();prev.clear();visits=0
            if place(0):break
        else:raise ValueError("M67_BOSS_STABLE_SLOT_SEARCH_INFEASIBLE "+c["id"])
    assignment={slot:i for slot,(i,at,k) in zip(ids,prev)}
    result=[dict(base[assignment.get(i,i)],at_tick=s["at_tick"]) for i,s in enumerate(base)]
    assert [r["at_tick"] for r in result]==[r["at_tick"] for r in base]
    w["spawns"]=result
    cap=witness(w,sp,ref,pp);assert cap["accepted"] and not cap["severe_ticks"] and not cap["same_tick_pairs"]
    old=bs["at_tick"];new=next(s["at_tick"] for s in result if s.get("boss"))
    for e in sp["events"]:
        if e.get("type")=="boss_entry":e["tick"]=new
    w["capacity"]=cap
    w["boss_spacing_revision"]={"schema":"m67.boss-spacing/1","old_at_tick":old,"new_at_tick":new,"unscaled_capacity_accepted":True,"original_actual_speed_severe_frames":before["severe_ticks"],"actual_speed_severe_frames":0,"slot_changes":sum(i!=j for i,j in assignment.items()),"max_states":180000,"states":visits,"scope":"isolated opening-spacing; not battle outcome"}
    shifted=[{"actor":base[j]["enemy"],"old_at_tick":base[j]["at_tick"],"new_at_tick":base[i]["at_tick"]} for i,j in assignment.items() if i!=j and base[j]["enemy"] in ("shell_thrower","chestnut_slinger")]
    if shifted:w["boss_spacing_revision"]["ranged_slots_moved"]=shifted
    return True
