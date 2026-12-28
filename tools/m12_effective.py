"""M12 reversible display / evidence / performance overlay over the exact M11 map and wave."""
import json,re
from hashlib import sha256
from pathlib import Path
from m45_contract import canonical,digest
from m67_effective import BASE,FROZEN
import m11_effective as m11
def _h(p):return sha256(p.read_bytes()).hexdigest()
def profile_tag(early_dual=False,no_perf=False):
    if not all(type(x) is bool for x in (early_dual,no_perf)):raise ValueError("Invalid M12 arm")
    return "m12"+("-early-dual" if early_dual else "")+("-no-perf" if no_perf else "")
def _modules():
    game=BASE.parent
    out=dict(m11._modules())
    seeds={p for p in BASE.glob("m12*.gd") if p.is_file() and not any(k in p.stem for k in ("probe","_qa","_test","_runner"))}
    shared=("m45_catalog","m8_form_view","m8_support","m8_ranged_routes","m8_fire_rain","m67_evolution_evidence","m10_enemy_hud","m32_region_scene","m32_map_view","m45_map_view","m67_map_view","m67_session","rework_campaign_model","rework_route_combat","rework_t10_fx","m67_app","m9_guard_card","m9_guard_card_data","rework_ui_menu")
    seeds.update(BASE/(k+".gd") for k in shared)
    seeds.update((game/"scripts/garden_guard/actor_view.gd",game/"scripts/garden_guard/s5_shop_view.gd",BASE/"campaign_codex/book.gd",BASE/"campaign_codex/catalog.gd"))
    seeds.update(p for p in BASE.glob("m12*.json") if p.is_file())
    for folder in BASE.glob("m12*"):
        if folder.is_dir():
            seeds.update(p for p in folder.rglob("*") if p.is_file() and p.suffix.lower() in (".gd",".gdshader",".tscn",".json",".png",".svg",".webp",".wav",".ogg"))
    return dict(sorted({**out,**{p.relative_to(game).as_posix():_h(p) for p in seeds if p.is_file()}}.items()))
def prepare(candidate,profile="C",progress=None,*,early_dual=False,no_perf=False):
    tag=profile_tag(early_dual,no_perf)
    if progress is not None and (profile!="live" or progress.get("experiment")!=tag):raise ValueError("Not an isolated M12 checkpoint")
    bridge=dict(progress,experiment=m11.profile_tag(early_dual)) if progress is not None else None
    c,p=m11.prepare(candidate,profile,bridge,early_dual=early_dual)
    base_id=p.pop("effective_id")
    prior=p["m67"];prior["progress"]=progress
    prior["growth_hash"]=digest({"profile":profile,"progress":progress,"reference":prior.get("growth_plan",{}),"prior":prior["prior_count"]})
    p["m12"]={"schema":"m12.runtime/1","id":c["id"],"base_m11_effective_id":base_id,"profile_tag":tag,"early_dual":early_dual,"no_perf":no_perf,"producer_sha256":_h(Path(__file__)),"scripts":_modules()}
    p["effective_id"]=digest(p)
    return c,p
def write_packet(gid,evidence,profile="C",progress=None,*,candidate=None,early_dual=False,no_perf=False):
    if not re.fullmatch(r"G[0-9]{3}",gid):raise ValueError("Invalid M12 identity")
    c,p=prepare(candidate if candidate is not None else json.loads((FROZEN/(gid+".json")).read_bytes()),profile,progress,early_dual=early_dual,no_perf=no_perf)
    if c["id"]!=gid:raise ValueError("M12 G identity mismatch")
    cb,eb=canonical(c),canonical(p)
    for n,b in (("candidate.json",cb),("effective.json",eb)):
        with (Path(evidence)/n).open("xb") as f:f.write(b)
    return c,p,sha256(cb).hexdigest(),sha256(eb).hexdigest()
def model_signature():
    from m67_qa_build import model_build
    native=model_build("tests/m12_qa_runner.gd")
    edits=_modules()
    data={"native":native,"runtime_modules":edits,"wave_index":_h(BASE/"m11_waves/index.json"),"producer":_h(Path(__file__))}
    return {"schema":"m12.model-build/1","files":native["files"],"runtime_files":len(edits),"native_sha256":native["sha256"],"sha256":digest(data)}
