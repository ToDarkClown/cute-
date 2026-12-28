"""Versioned M8 derivation: same frozen G map, M6/M7 base id and a separate runtime identity."""
from functools import lru_cache
from hashlib import sha256
import json
from pathlib import Path
from m45_contract import canonical,digest
from m67_effective import BASE,FROZEN,prepare as prepare_m67
MODES=("full","cards-only","skills-only","legacy")
def _native_sources():
    # Resolve the actual semantic modules, not the window probes or historical art fixtures.
    roots=[BASE/n for n in ("rework_campaign_model.gd","rework_trial_session.gd","rework_route_catalog.gd","rework_route_combat.gd","rework_route_combat_base.gd","rework_route_support.gd","rework_ui_menu.gd","rework_t10_fx.gd","m67_map_view.gd","m67_combat.gd","m67_session.gd","m67_input.gd","m67_play.gd","m67_regalia.gd")]
    roots+=list(BASE.glob("m8_*.gd"))+list(BASE.glob("m8_*rules*.json"))
    roots=[p for p in sorted(set(roots)) if not any(x in p.stem for x in ("_probe","_runner","_qa","_test","_audit"))]
    return {"tests/"+p.name:sha256(p.read_bytes()).hexdigest() for p in roots}
def prepare(candidate,profile="C",progress=None,*,rules="full",fx=True,mat_limit=2):
    if rules not in MODES or type(fx) is not bool or type(mat_limit) is not int or mat_limit not in (1,2):
        raise ValueError("Invalid isolated M8 arm")
    if progress is not None and progress.get("experiment")!="m8":raise ValueError("Not an M8 isolated checkpoint")
    c,p=prepare_m67(candidate,profile,progress)
    m8={"schema":"m8.rules/1","mode":rules,"fx":fx and rules in ("full","skills-only"),"mat_limit":mat_limit,
        "base_effective_id":p.pop("effective_id"),"scripts":_native_sources(),"producer_sha256":sha256(Path(__file__).read_bytes()).hexdigest()}
    p["m8"]=m8;p["effective_id"]=digest(p)
    return c,p
def write_packet(gid,evidence,profile="C",progress=None,candidate=None,*,rules="full",fx=True,mat_limit=2):
    c,p=prepare(candidate if candidate is not None else json.loads((FROZEN/(gid+".json")).read_bytes()),profile,progress,rules=rules,fx=fx,mat_limit=mat_limit)
    if c["id"]!=gid:raise ValueError("M8 G identity mismatch")
    cb,eb=canonical(c),canonical(p)
    for name,b in (("candidate.json",cb),("effective.json",eb)):
        with (Path(evidence)/name).open("xb") as f:f.write(b)
    return c,p,sha256(cb).hexdigest(),sha256(eb).hexdigest()
