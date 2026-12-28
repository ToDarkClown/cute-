"""Signed per-map legal normal-C tactical draft. No frozen production tables modified."""
import argparse, hashlib, os, re, shutil, time
from pathlib import Path
import run_m67_qa as qa
from m67_qa_build import model_build

ACTORS={"bigmouth","healer","mushroom","longneck","deepseek","claude","fog","bell"}
TOOLS={"store_bolt","radish_aid","whistle_focus","bean_bomb","quiet_whistle","grass_hedge","radish_decoy"}
POLICIES={"protected_anchor","lane_clusters","evolution_bank","guard_screen"}
def validate(plan,gid,c,e):
    assert plan["schema"]=="m67.tactical-plan/1" and plan["level"]==gid
    assert plan["candidate_id"]==c["candidate_id"] and plan["effective_id"]==e["effective_id"],"plan has stale G identity, do not replay"
    assert 2<=len(plan["variants"])<=4 and len({v["name"] for v in plan["variants"]})==len(plan["variants"])
    cells=set(c["scene"]["free_cells"])
    for v in plan["variants"]:
        assert v["fallback"] in POLICIES and set(v.get("tools",[]))<=TOOLS
        for phase,rows in list(v.get("waves",{}).items())+[("later",v.get("later",[]))]:
            assert phase=="later" or (str(phase).isdigit() and 1<=int(phase)<=len(c["wave"]["waves"]))
            for a in rows:
                if a.get("kind","recruit")=="facility":
                    assert a["facility_id"] in {"pod_trap","root_trap"} and type(a["slot"]) is int and 0<=a["slot"]<len(c["goal"]["facility_cells"])
                    assert a["cell"]==c["goal"]["facility_cells"][a["slot"]]
                else:
                    assert a["actor"] in ACTORS and type(a["cell"]) is int and a["cell"] in cells
                assert set(a.get("alive_all",[]))<=cells and set(a.get("dead_any",[]))<=cells

def main():
    p=argparse.ArgumentParser();p.add_argument("level");p.add_argument("--version",type=int,default=1);p.add_argument("--m8-baseline",action="store_true",help="G041 only: signed original-combat M8 comparison plan");a=p.parse_args()
    if not qa.play_m3.idle():raise RuntimeError("Godot already active")
    gid=a.level.upper()
    if not re.fullmatch(r"G\d{3}",gid) or not 1<=int(gid[1:])<=300 or a.version<1:raise ValueError("G001...G300 version")
    if a.m8_baseline and (gid!="G041" or a.version!=1):raise ValueError("M8 baseline plan only accepts G041, without a version override")
    name="G041-m8-baseline-plan.json" if a.m8_baseline else f"{gid}-v{a.version}.json"
    src=qa.ROOT/"tools/m67_tactical_plans"/name
    if src.is_symlink() or not src.is_file():raise ValueError("missing locally approved versioned tactical draft")
    d=qa.ROOT/"tmp/checks"/("m67-specialized-"+gid+"-"+str(time.time_ns()));d.mkdir()
    c,e,cs,es=qa.write_packet(gid,d,"C")
    plan=qa.read(src);validate(plan,gid,c,e);shutil.copyfile(src,d/"strategy.json")
    plan_sha=hashlib.sha256((d/"strategy.json").read_bytes()).hexdigest()
    identity=qa.stamp(gid,"C",c,e);identity.update({"candidate_sha":cs,"effective_sha":es,"tag":gid+"-C","group":"fixed_tactical_plan","plan_sha":plan_sha,"plan_file":src.name})
    qa.write(d/"identity.json",identity)
    initial=model_build();qa.write(d/"model-build.json",{"start":initial,"finish":None})
    files=[qa.ROOT/"game/tests/m67_fixed_counterstrategy.gd",qa.ROOT/"game/tests/m67_generic_counterstrategy.gd",qa.ROOT/"game/tests/m67_counterstrategy.gd",Path(__file__),src]
    def supplement_hash():return [hashlib.sha256(f.read_bytes()).hexdigest() for f in files]
    own=supplement_hash()
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    try:qa.rt.run("m67_fixed_counterstrategy",extra=qa.FLAGS+["--candidate-sha="+cs,"--effective-sha="+es,"--strategy-sha="+plan_sha],timeout=180)
    finally:
        final=model_build()
        qa.write(d/"model-build.json",{"start":initial,"finish":final,"supplement_start":own,"supplement_finish":supplement_hash(),"plan_sha":plan_sha})
        if not qa.play_m3.idle():raise RuntimeError("Godot still present")
        if initial!=final or own!=supplement_hash():raise RuntimeError("Source changed during attempt, historic receipt only")
    receipt=qa.read(d/"m67_fixed_counterstrategy.json")
    assert receipt["complete"] and receipt["technical_pass"] and all(receipt[k]==v for k,v in identity.items())
    assert not qa.engine_errors((d/"m67_fixed_counterstrategy.engine.log").read_text("utf8"))[0]
    for r in receipt["runs"]:
        print(r["profile"],r["outcome"],r["special_goal"],[(w["wave"],w.get("hp_after"),w.get("closing")) for w in r["waves"]],flush=True)
    print(d,flush=True)
if __name__=="__main__":main()
