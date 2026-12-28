"""M11 reversible packet: original M10 domain plus signed independent distant-enemy overlay."""
import json,re
from hashlib import sha256
from pathlib import Path
from m45_contract import canonical,digest
from m67_effective import BASE,FROZEN
from m10_effective import prepare as m10_prepare, profile_tag as m10_tag
from m11_wave_production import apply_packet

def _h(p):return sha256(p.read_bytes()).hexdigest()
def profile_tag(early_dual=False,m10_waves=False,no_fx=False):
    if not all(type(x) is bool for x in (early_dual,m10_waves,no_fx)):raise ValueError("Invalid M11 arm")
    return "m11"+("-early-dual" if early_dual else "")+("-m10-waves" if m10_waves else "")+("-no-fx" if no_fx else "")
def _modules():
    game=BASE.parent
    shared=("m67_session","m67_combat","m67_map_view","m67_app","m67_play","m67_input","m67_guide","rework_campaign_model","rework_route_combat","rework_route_combat_base","m8_ranged_routes","m8_draft_rules","rework_t10_fx","rework_ui_menu","m9_guide","m45_map_view","m3_map_view","m1_g134_view","rework_ui","m9_guard_card_data","m45_boss_alert","m9_guard_card","m9_evolution_fx","m67_boss_counterstrategy","m67_generic_counterstrategy","m67_counterstrategy","m45_roster_trial")
    seeds={BASE/(n+".gd") for n in shared}
    scripts=game/"scripts/garden_guard"
    seeds.update(scripts/(n+".gd") for n in ("s5_model","s5_app","s5_menus","s5_main_view","s5_combat_v2","s5_campaign_skills","s5_field_guide","s5_talent_tree","s7_campaign_result"))
    seeds.update(p for p in BASE.glob("m11_*.gd") if not any(k in p.stem for k in ("probe","_qa","_test","_runner")))
    for folder in BASE.glob("m11_*"):
        if folder.is_dir() and folder.name!="m11_waves":
            seeds.update(x for x in folder.rglob("*") if x.is_file() and x.suffix.lower() in (".svg",".png",".webp",".wav",".ogg",".json",".gd",".gdshader",".tscn"))
    book=BASE/"campaign_codex"
    if book.is_dir():seeds.update(x for x in book.rglob("*") if x.is_file() and x.suffix.lower() in (".gd",".tscn",".json",".svg",".png",".webp"))
    return {x.relative_to(game).as_posix():_h(x) for x in sorted(seeds) if x.exists()}
def prepare(candidate,profile="C",progress=None,*,early_dual=False,m10_waves=False,no_fx=False):
    tag=profile_tag(early_dual,m10_waves,no_fx)
    if progress is not None and (profile!="live" or progress.get("experiment")!=tag):raise ValueError("Not an isolated M11 checkpoint")
    bridge=dict(progress,experiment=m10_tag(early_dual,False)) if progress is not None else None
    c,p=m10_prepare(candidate,profile,bridge,early_dual=early_dual)
    base_id=p.pop("effective_id")
    prior=p["m67"];prior["progress"]=progress
    prior["growth_hash"]=digest({"profile":profile,"progress":progress,"reference":prior.get("growth_plan",{}),"prior":prior["prior_count"]})
    if m10_waves:
        meta={"mode":"m10-control","wave_sha256":p["m10"]["wave_sha256"],"wave_index_sha256":p["m10"]["wave_index_sha256"]}
    else:
        meta=apply_packet(c,p)
        meta["mode"]="m11-ranged"
    p["source_candidate_digest"]=digest(c)
    p["trial_v5"]["source_digest"]=digest(c)
    p["trial_v5"]["wave_counts"]=[len(w["spawns"]) for w in c["wave"]["waves"]]
    p["native"]["actors"]["longneck"]["cost"]=4
    p["m11"]={"schema":"m11.runtime/1","id":c["id"],"base_m10_effective_id":base_id,"profile_tag":tag,"early_dual":early_dual,"m10_waves":m10_waves,"no_fx":no_fx,"waves":meta,"economy":{"longneck_cost":4,"cat_cost":5,"evolution":[4,4],"active_cost":2,"commands_first_cost":1},"producer_sha256":_h(Path(__file__)),"scripts":_modules()}
    p["effective_id"]=digest(p)
    return c,p
def write_packet(gid,evidence,profile="C",progress=None,*,candidate=None,early_dual=False,m10_waves=False,no_fx=False):
    if not re.fullmatch(r"G[0-9]{3}",gid):raise ValueError("Invalid M11 identity")
    c,p=prepare(candidate if candidate is not None else json.loads((FROZEN/(gid+".json")).read_bytes()),profile,progress,early_dual=early_dual,m10_waves=m10_waves,no_fx=no_fx)
    if c["id"]!=gid:raise ValueError("M11 G identity mismatch")
    cb,eb=canonical(c),canonical(p)
    for n,b in (("candidate.json",cb),("effective.json",eb)):
        with (Path(evidence)/n).open("xb") as f:f.write(b)
    return c,p,sha256(cb).hexdigest(),sha256(eb).hexdigest()

def model_signature():
    from m67_qa_build import model_build
    native=model_build("tests/m11_qa_runner.gd")
    edits=_modules()
    data={"native":native,"runtime_modules":edits,"wave_index":_h(BASE/"m11_waves/index.json"),"producer":_h(Path(__file__))}
    return {"schema":"m11.model-build/1","files":native["files"],"runtime_files":len(edits),"native_sha256":native["sha256"],"sha256":digest(data)}
