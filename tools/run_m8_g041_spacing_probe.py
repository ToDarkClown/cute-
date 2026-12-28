"""G041 field-2 movement counterfactual, not a production/unmodified win receipt."""
import argparse
import hashlib
import os
import shutil
import time
from pathlib import Path
import run_m67_qa as qa
from m67_qa_build import model_build

def main():
    parser=argparse.ArgumentParser();group=parser.add_mutually_exclusive_group();group.add_argument("--factors",action="store_true");group.add_argument("--contexts",action="store_true");arg=parser.parse_args()
    if not qa.play_m3.idle():
        raise RuntimeError("Godot already active")
    d=qa.ROOT/"tmp/checks"/("m67-g041-spacing-ab-"+str(time.time_ns()))
    d.mkdir()
    c,e,cs,es=qa.write_packet("G041",d,"C")
    src=qa.ROOT/"tools/m67_tactical_plans/G041-v4.json"
    assert qa.read(src)["candidate_id"]==c["candidate_id"] and c["goal"]["kind"]=="outpost"
    # V4 file is preserved deliberately: use the exact same operations in both arms.
    shutil.copyfile(src,d/"strategy.json")
    plan_sha=hashlib.sha256(src.read_bytes()).hexdigest()
    name="m8_g041_spacing_probe"
    start=model_build("tests/"+name+".gd")
    qa.write(d/"model-build.json",{"start":start,"finish":None,"plan_sha":plan_sha})
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    try:
        qa.rt.run(name,extra=qa.FLAGS+["--candidate-sha="+cs,"--effective-sha="+es,"--strategy-sha="+plan_sha]+(["--spacing-factors"] if arg.factors else (["--spacing-contexts"] if arg.contexts else [])),timeout=240)
    finally:
        finish=model_build("tests/"+name+".gd")
        qa.write(d/"model-build.json",{"start":start,"finish":finish,"plan_sha":plan_sha})
        if not qa.play_m3.idle():raise RuntimeError("Godot did not exit")
        if finish!=start:raise RuntimeError("Source changed; retain superseded receipt, do not qualify")
    r=qa.read(d/(name+".json"))
    assert r["complete"] and not r["failures"] and r["effective_id"]==e["effective_id"] and r["historical_plan_sha"]==plan_sha
    for run in r["runs"]:
        print(run["arm"],run["outcome"],[(w["wave"],w["hp_after"],w["ticks"]) for w in run["waves"]],flush=True)
    print(d,flush=True)
if __name__=="__main__":main()
