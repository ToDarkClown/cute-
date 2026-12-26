"""Canonical production bridge for isolated V5. Runtime, review and QA share this packet."""
from __future__ import annotations
import copy, hashlib, json
from pathlib import Path
from m45_contract import ROOT, FROZEN, canonical, digest
from m45_trial_v4 import project_trial_v4, view_as_candidate_v4, SCHEMA_V4, effective_base_v4
from m45_effective import read_reference
from m45_wave_capacity import paths
from m45_waves_v4 import _ensure_ref_enemies
from m45_waves_v5 import space_burners
from m45_capacity import tactics

BASE=ROOT/"game/tests"
SOURCES={"policy":"m45_trial_v5_rules.json","growth":"m45_v5_growth_rules.json",
         "rewards":"m45_v5_reward_rules.json","appearance":"m45_v5_guard_scale.json"}
SCHEMA="m45.trial-v5/5.0"

def prepare_v5(raw:dict,*,wave_variant="orig",legacy_labels=False):
    from m45_maps_v5 import resolve_v5_map
    rules={}; hashes={}
    for key,name in SOURCES.items():
        buf=(BASE/name).read_bytes();rules[key]=json.loads(buf);hashes[name]=hashlib.sha256(buf).hexdigest()
    if raw["id"].upper()=="Q18-A-LONG":
        raw=json.loads((FROZEN/"Q18-A.json").read_bytes())
    playable,geo=resolve_v5_map(copy.deepcopy(raw))
    overlay=copy.deepcopy(playable)
    overlay["goal"]["seals"]=list(geo["seals"])
    p=project_trial_v4(overlay,wave_variant=wave_variant,legacy_labels=legacy_labels)
    p["source_candidate_digest"]=digest(playable)
    if sorted(p["native"]["seals"])!=sorted(geo["seals"]): raise ValueError("Seal overlay drift")
    p.pop("effective_id")
    v=p["trial_v4"] # Back-compatible field consumed by shared Q adapter; contains effective live values.
    policy=rules["policy"]
    if policy["schema"]!=SCHEMA: raise ValueError("Unsupported M45 V5 rule version")
    meta={"source_id":raw["id"],"source_candidate_id":raw["candidate_id"],"source_digest":digest(raw),
          "map":geo,"growth":rules["growth"],"rewards":rules["rewards"],"appearance":rules["appearance"],
          "challenge":raw["id"] in policy["challenge"],"wave_variant":wave_variant,"source_sha256":hashes}
    boss=v.get("boss")
    if boss:
        br=policy["boss"]; hp=(boss["original_hp"]*br["hp_numerator"]+br["hp_denominator"]//2)//br["hp_denominator"]
        speed=br["speed_numerator"]/br["speed_denominator"]
        boss.update(effective_hp=hp,hp_multiplier=br["hp_numerator"]/br["hp_denominator"],
                    speed_multiplier=speed,effective_speed=round(boss["original_speed"]*speed,3))
        p["goal"]["special"]["boss"].update(hp=hp,speed_multiplier=speed)
        meta["boss"]=copy.deepcopy(boss)
    if v.get("outpost"):
        v["outpost"]["reward_coins"]=rules["rewards"]["outpost"]["survive_and_win"]
        v["outpost"]["currency_scope"]="isolated_simulation"
    if wave_variant=="exp" and raw["id"]=="Q14-C":
        ws=p["wave"]["waves"];ref=read_reference(playable)
        meta["burn_stagger"]=space_burners(playable,ws,ref)
        p["native"]["wave_spawns"]=[copy.deepcopy(w["spawns"]) for w in ws]
        p["report"]=tactics(playable["brief"],paths(playable["route"]),dict(playable["scene"],free_cells=p["native"]["pad_cells"]),
                            dict(playable["goal"],seals=p["native"]["seals"]),
                            _ensure_ref_enemies(effective_base_v4(ref,playable["brief"])),ws)
        v["wave_variant"]["intent"]="保持远程数量和整波起止时刻；两只烤栗鼠改为不同入口，分开出现。"
    stages={}
    gr=rules["growth"]
    for k,a in p["native"]["actors"].items():
        base=a["radius"];bonus=a["high_radius"]-base
        span=[base+d for d in gr["melee_range_delta"]] if k=="bigmouth" else [(base*m+50)//100 for m in gr["range_pct"]]
        stages[k]={"range":span,"high_range":[r+bonus for r in span]}
    meta["actor_stages"]=stages
    meta["wave_counts"]=[len(w) for w in p["native"]["wave_spawns"]]
    # Include effective map geometry and code provenance, without overwriting historical candidate signatures.
    meta["producer_sha256"]={name:hashlib.sha256((Path(__file__).parent/name).read_bytes()).hexdigest() for name in ("m45_trial_v5.py","m45_waves_v5.py","m45_maps_v5.py")}
    p.update(schema=SCHEMA,base_schema=SCHEMA_V4,profile="trial_v5",trial_v5=meta,
             scope="V5 isolated runtime projection; model, native and pressure receipts are separate.")
    p["effective_id"]=digest(p)
    return playable,p

def write_play_packet(raw:dict,evidence:Path,*,wave_variant="orig"):
    c,p=prepare_v5(raw,wave_variant=wave_variant)
    cb=canonical(c);eb=canonical(p)
    for name,blob in (("candidate.json",cb),("effective.json",eb)):
        with (Path(evidence)/name).open("xb") as f:f.write(blob)
    return c,p,hashlib.sha256(cb).hexdigest(),hashlib.sha256(eb).hexdigest()

def view_v5(c,p):
    v=view_as_candidate_v4(c,{**p,"schema":SCHEMA_V4})
    v.update(rules_schema=SCHEMA,trial_v5=p["trial_v5"])
    return v
