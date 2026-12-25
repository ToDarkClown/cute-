"""Current isolated V5 producer. Source bridge V5.0 remains an immutable replay.
V5.2 changes ONE optional wave set. Every other candidate/projection/hash is returned unchanged.
"""
from copy import deepcopy
from collections import Counter
from hashlib import sha256
from pathlib import Path

from m45_contract import FROZEN, canonical, digest
from m45_trial_v5 import prepare_v5 as parent_v5, view_v5, effective_base_v4
from m45_effective import _fixed_entrance_capacity, read_reference
from m45_wave_capacity import paths
from m45_waves_v4 import _ensure_ref_enemies
from m45_capacity import tactics

HOT="chestnut_slinger"
THROW="shell_thrower"
EXTRA={5:[THROW],6:[HOT]}

def prepare_v5(raw,*,wave_variant="orig",legacy_labels=False):
    c,p=parent_v5(raw,wave_variant=wave_variant,legacy_labels=legacy_labels)
    if raw["id"]!="Q14-C" or wave_variant!="exp":return c,p
    _,base=parent_v5(raw,legacy_labels=legacy_labels)
    parent_id=p.pop("effective_id")
    from m45_q14_wave_r2 import prepare_v5 as replay_r2
    _,second=replay_r2(raw,wave_variant="exp",legacy_labels=legacy_labels)
    second_id=second["effective_id"]
    notes=[]; routes=paths(c["route"]); ref=read_reference(c); capacity_ref=_ensure_ref_enemies(ref)
    revised=[]
    for default,old in zip(base["wave"]["waves"],p["wave"]["waves"],strict=True):
        w=deepcopy(default); n=w["wave"]; slots=w["spawns"]; swaps=[]
        original_slot=[(r["lane"],r["at_tick"]) for r in slots]
        for role in EXTRA.get(n,[]):
            same=[r for r in slots if r["enemy"]==role]
            shot=next(r for r in old["spawns"] if r["enemy"]==role)
            def slot_score(i):
                s=slots[i]; sep=min(abs(s["at_tick"]-a["at_tick"]) for a in same)
                # Longer routes give the player a second firing window. Do not compare against current roster.
                lane=s["lane"]; lng=len(c["route"]["expanded"][lane]); first=slots[0]["at_tick"]; tail=slots[-1]["at_tick"]
                return (int(s["enemy"] in ("armadillo","shell_slime","brass_beetle")), int(lng>=20),int(s["at_tick"]>=first+.15*(tail-first)),int(sep>=17),
                    int(all(r["lane"]!=lane for r in same)),sep,lng)
            choices=sorted((i for i,r in enumerate(slots) if r["enemy"] in ("slime","shell_slime","armadillo","brass_beetle")),key=slot_score,reverse=True)
            placed=False
            for i in choices:
                displaced=slots[i];slot={"lane":displaced["lane"],"at_tick":displaced["at_tick"]}
                slots[i]={**deepcopy(shot),**slot}
                capacity=_fixed_entrance_capacity(w,routes,capacity_ref)
                if capacity["accepted"] and not capacity["same_tick_pairs"] and not capacity["severe_ticks"]:
                    swaps.append({**slot,"from_enemy":displaced["enemy"],"to_enemy":role});placed=True;break
                slots[i]=displaced
            if not placed:raise ValueError(f"Q14-C V5.1 W{n}: cannot find safe slot for {role}")
        if swaps:
            w["capacity"]=_fixed_entrance_capacity(w,routes,capacity_ref)
        if original_slot!=[(r["lane"],r["at_tick"]) for r in slots] or len(slots)!=len(old["spawns"]):raise ValueError("wave clock, lane or count drift")
        if Counter(r["enemy"] for r in slots if r["enemy"] in (HOT,THROW))!=Counter(r["enemy"] for r in default["spawns"] if r["enemy"] in (HOT,THROW))+Counter(EXTRA.get(n,[])):raise ValueError("ranged count drift")
        notes.append({"wave":n,"orig_template":True,"changes":swaps,"direct":len(slots),
            "ranged":[[r["enemy"],r["lane"],r["at_tick"]] for r in slots if r["enemy"] in (HOT,THROW)]})
        revised.append(w)
    p["wave"]["waves"]=revised
    p["native"]["wave_spawns"]=[deepcopy(w["spawns"]) for w in revised]
    p["report"]=tactics(c["brief"],routes,dict(c["scene"],free_cells=p["native"]["pad_cells"]),dict(c["goal"],seals=p["native"]["seals"]),_ensure_ref_enemies(effective_base_v4(ref,c["brief"])),revised)
    v=p["trial_v5"];v.pop("burn_stagger");v["wave_experiment"]={"revision":"Q14-C/3","first_experiment_id":parent_id,"previous_effective_id":second_id,"basis":base["effective_id"],"waves":notes,"rule_sha256":sha256(Path(__file__).read_bytes()).hexdigest()}
    p["trial_v4"]["wave_variant"]["intent"]="前四波留出进化时间；第五波果壳从第二个入口增援，第六波烤栗错峰加入长侧；原8只远程保留，共10只。"
    p["effective_id"]=digest(p)
    return c,p

def write_play_packet(raw,evidence,*,wave_variant="orig"):
    c,p=prepare_v5(raw,wave_variant=wave_variant)
    cb,eb=canonical(c),canonical(p)
    for name,b in [("candidate.json",cb),("effective.json",eb)]:
        with (Path(evidence)/name).open("xb") as f:f.write(b)
    return c,p,sha256(cb).hexdigest(),sha256(eb).hexdigest()
