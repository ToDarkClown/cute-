"""M10 isolated runtime projection. No new waves, economy, enemy or map data."""
import json,re
from hashlib import sha256
from pathlib import Path
from m45_contract import canonical,digest
from m67_effective import BASE,FROZEN
from m9_effective import prepare as m9_prepare

def _h(p):return sha256(p.read_bytes()).hexdigest()
def profile_tag(early_dual=False,old_spacing=False):
    if type(early_dual) is not bool or type(old_spacing) is not bool:raise ValueError("Unknown M10 arm")
    return "m10"+("-early-dual" if early_dual else "")+("-old-spacing" if old_spacing else "")

def _modules():
    # Sign M10-specific implementation plus all shared mission, visual and
    # combat roots modified by the experiment. Preserve old packet APIs.
    game=BASE.parent
    shared=("m67_session","m67_combat","m67_map_view","m67_app","m67_play","m67_input","m67_guide","rework_campaign_model","rework_evolution_vignette","rework_ui_marks","m2_g134_hud","m9_guard_card","m9_guard_card_data","m9_guide","m9_fire_ink","m8_fire_field","m8_field_ink","m8_contact_ink","m9_campaign_rules")
    seeds={BASE/(n+".gd") for n in shared if (BASE/(n+".gd")).is_file()}
    for folder in (BASE,game/"scripts"/"garden_guard"):
        seeds.update(p for p in folder.glob("m10_*") if p.suffix in (".gd",".gdshader") and not any(k in p.stem for k in ("probe","_qa","_test","_runner","_witness","_native","qualification")))
    for d in BASE.glob("m10_*"):
        if d.is_dir():
            seeds.update(p for p in d.rglob("*") if p.is_file() and p.suffix.lower() in (".svg",".png",".webp",".json",".gd",".gdshader"))
    return {p.relative_to(game).as_posix():_h(p) for p in sorted(seeds)}

def prepare(candidate,profile="C",progress=None,*,early_dual=False,old_spacing=False):
    tag=profile_tag(early_dual,old_spacing)
    if progress is not None and (profile!="live" or progress.get("experiment")!=tag):raise ValueError("Not an isolated checkpoint for this M10 arm")
    bridge=dict(progress,experiment="m9-early-dual" if early_dual else "m9") if progress is not None else None
    c,p=m9_prepare(candidate,profile,bridge,early_dual=early_dual)
    base_id=p.pop("effective_id")
    prior=p["m67"];prior["progress"]=progress
    prior["growth_hash"]=digest({"profile":profile,"progress":progress,"reference":prior.get("growth_plan",{}),"prior":prior["prior_count"]})
    p["m10"]={"schema":"m10.runtime/1","id":c["id"],"base_m9_effective_id":base_id,"profile_tag":tag,"old_spacing":old_spacing,"early_dual":early_dual,"wave_sha256":p["m9"]["wave_sha256"],"wave_index_sha256":p["m9"]["wave_index_sha256"],"producer_sha256":_h(Path(__file__)),"scripts":_modules()}
    p["effective_id"]=digest(p)
    return c,p

def write_packet(gid,evidence,profile="C",progress=None,*,candidate=None,early_dual=False,old_spacing=False):
    if not re.fullmatch(r"G[0-9]{3}",gid):raise ValueError("Invalid M10 identity")
    c,p=prepare(candidate if candidate is not None else json.loads((FROZEN/(gid+".json")).read_bytes()),profile,progress,early_dual=early_dual,old_spacing=old_spacing)
    if c["id"]!=gid:raise ValueError("M10 G identity mismatch")
    cb,eb=canonical(c),canonical(p)
    for n,b in (("candidate.json",cb),("effective.json",eb)):
        with (Path(evidence)/n).open("xb") as f:f.write(b)
    return c,p,sha256(cb).hexdigest(),sha256(eb).hexdigest()
