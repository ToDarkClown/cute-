"""M9 isolated packet producer: frozen map/M8 growth and art, separately signed wave chronology."""
from functools import lru_cache
import json, re
from copy import deepcopy
from hashlib import sha256
from pathlib import Path
from m45_contract import canonical, digest
from m67_effective import FROZEN, BASE
from m8_effective import prepare as m8_prepare

WAVES=BASE/"m9_waves"
def stage_slots(gid,total,early_dual=False):
    n=int(gid[1:])
    cap=3 if n>=200 else 2 if n>=100 or (early_dual and n>=31) else 1
    if n<=2: return cap,[]
    # Earliest eligible completed-wave boundaries, not promises of a legal candidate.
    if cap==1 or total<=3:return cap,[1]
    if cap==2: return cap,[1,min(total-2,max(2,(total+1)//3+int(total in (6,7))))]
    d2=max(2,(total+1)//3); d3=min(total-2,max(d2+1,(total+3)//2))
    return cap,sorted(set([1,d2,d3]))

def _h(p):return sha256(p.read_bytes()).hexdigest()
def _modules():
    folders=[BASE, BASE.parent/"scripts"/"garden_guard"]
    seeds={p for d in folders for p in d.glob("m9_*") if p.suffix in (".gd",".gdshader") and not any(k in p.stem for k in ("probe","_qa","_test","_runner","_witness","_smoke","_native","qualification"))}
    shared=("m3_session","m45_catalog","m45_q07","m45_effective","m67_special","m67_app","m67_guide","m67_session","m67_input","m67_play","m67_map_view","rework_campaign_model","rework_trial_session","rework_ui_menu","rework_t10_fx","m8_fire_field","m8_field_ink","m8_contact_ink","m8_fire_rain")
    seeds.update(BASE/(n+".gd") for n in shared if (BASE/(n+".gd")).is_file())
    return {p.relative_to(BASE.parent).as_posix():_h(p) for p in sorted(seeds)}
def load_overlay(gid):
    frozen=FROZEN/(gid+".json"); path=WAVES/(gid+".json")
    registry=json.loads((WAVES/"index.json").read_bytes())
    overlay=json.loads(path.read_bytes())
    ref=registry["levels"][gid]
    if registry["schema"]!="m9.wave-index/1" or overlay["schema"]!="m9.wave-overlay/1" or overlay["id"]!=gid or overlay["source_sha256"]!=_h(frozen) or ref["source_sha256"]!=overlay["source_sha256"] or ref["sha256"]!=_h(path) or ref["waves"]!=len(overlay["wave"]["waves"]) or registry["revision"]!=overlay["revision"]:
        raise ValueError("M9 derivation/source mismatch "+gid)
    return overlay
def prepare(candidate,profile="C",progress=None,*,early_dual=False):
    gid=candidate["id"]
    if type(early_dual) is not bool or not re.fullmatch(r"G(?:00[1-9]|0[1-9][0-9]|[12][0-9]{2}|300)",gid):raise ValueError("Invalid M9 stage or arm")
    frozen=FROZEN/(gid+".json");path=WAVES/(gid+".json")
    original=json.loads(frozen.read_bytes())
    if candidate!=original:raise ValueError("M9 only accepts the frozen M67 map for this derivation")
    overlay=load_overlay(gid)
    tag="m9-early-dual" if early_dual else "m9"
    if progress is not None and (profile!="live" or progress.get("experiment")!=tag):raise ValueError("Not a checkpoint from this M9 arm")
    c=deepcopy(candidate)
    c["wave"]=overlay["wave"]
    if overlay.get("special"):c["goal"]["special"]=overlay["special"]
    # Reuse the M8 producer but re-sign the actual, separately validated M9 domain.
    bridge=dict(progress,experiment="m8") if progress is not None else None
    c,p=m8_prepare(c,profile,bridge)
    p["m67"]["progress"]=progress
    prior=p["m67"]
    prior["growth_hash"]=digest({"profile":profile,"progress":progress,"reference":prior.get("growth_plan",{}),"prior":prior["prior_count"]})
    p["native"]["actors"]["claude"]["cost"]=5
    cap,offers=stage_slots(gid,len(c["wave"]["waves"]),early_dual)
    p["m9"]={"schema":"m9.runtime/1","id":gid,"revision":overlay["revision"],"source_sha256":overlay["source_sha256"],"wave_sha256":_h(path),"wave_index_sha256":_h(WAVES/"index.json"),"producer_sha256":_h(Path(__file__)),"scripts":_modules(),"early_dual":early_dual,"profile_tag":tag,"route_capacity":cap,"offer_waves":offers,"economy":{"cat_cost":5,"e1":4,"e2":4,"harvest":"unchanged-m8-per-harvest"},"old_to_new":overlay["old_to_new"],"rhythm":overlay["rhythm"]}
    p.pop("effective_id")
    p["effective_id"]=digest(p)
    return c,p
def write_packet(gid,evidence,profile="C",progress=None,*,candidate=None,early_dual=False):
    if not re.fullmatch(r"G[0-9]{3}",gid):raise ValueError("Invalid M9 identity")
    c,p=prepare(candidate if candidate is not None else json.loads((FROZEN/(gid+".json")).read_bytes()),profile,progress,early_dual=early_dual)
    if c["id"]!=gid:raise ValueError("M9 G identity mismatch")
    cb,eb=canonical(c),canonical(p)
    for n,b in (("candidate.json",cb),("effective.json",eb)):
        with (Path(evidence)/n).open("xb") as f:f.write(b)
    return c,p,sha256(cb).hexdigest(),sha256(eb).hexdigest()
