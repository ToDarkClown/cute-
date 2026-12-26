"""Serial native G025 warning fixture; the actual normal win plan is signed."""
import json,os,hashlib,shutil,time
from pathlib import Path
import run_m67_qa as qa
from m67_qa_build import model_build

def main():
    if not qa.play_m3.idle():raise RuntimeError("Godot already active")
    level="G025"
    d=qa.ROOT/"tmp/checks"/("m67-"+level+"-boss-notice-"+str(time.time_ns()));d.mkdir()
    c,e,cs,es=qa.write_packet(level,d,"C")
    # Use a genuine prior strategy witness; reject a stale candidate or recipe.
    selected=None
    for p,doc in qa.good_reports():
        for r in doc["results"]:
            if r.get("level")!=level or r.get("candidate_id")!=c["candidate_id"] or r.get("effective_id")!=e["effective_id"] or r.get("growth_profile")!="C":continue
            for attempt in r.get("runs",[]):
                if attempt.get("outcome")=="victory" and attempt.get("profile")=="normal_reference_boss_lane_focus":
                    selected={"origin":str(p.relative_to(qa.ROOT)),"candidate_id":c["candidate_id"],"effective_id":e["effective_id"],"placements":attempt["placements"],"waves":attempt["waves"]}
    if not selected:raise RuntimeError("no matching real ordinary-C winning G025 plan; do not fake W5")
    qa.write(d/"strategy.json",selected)
    ssha=hashlib.sha256((d/"strategy.json").read_bytes()).hexdigest()
    before=model_build("tests/m67_boss_notice.gd")
    qa.write(d/"ui-model-build.json",{"start":before,"finish":None})
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    try:qa.rt.run("m67_boss_notice",visible=True,extra=qa.FLAGS+["--qa-size","1280x720","--candidate-sha="+cs,"--effective-sha="+es,"--strategy-sha="+ssha],timeout=150)
    finally:
        after=model_build("tests/m67_boss_notice.gd")
        qa.write(d/"ui-model-build.json",{"start":before,"finish":after,"strategy_sha":ssha})
        if not qa.play_m3.idle():raise RuntimeError("Godot still present")
        if before!=after:raise RuntimeError("UI source changed during actual native proof")
    result=qa.read(d/"m67_boss_notice.json");assert result["complete"] and not result["failures"]
    assert not qa.engine_errors((d/"m67_boss_notice.engine.log").read_text("utf8"))[0]
    print(d,flush=True)
if __name__=="__main__":main()
