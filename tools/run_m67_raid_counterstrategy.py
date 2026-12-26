"""Independent ordinary-C counterraid follow-up. Retain historical generic failures."""
import argparse, hashlib, os, shutil, time
from pathlib import Path
import run_m67_qa as qa
from m67_qa_build import model_build

def main():
    p=argparse.ArgumentParser();p.add_argument("level",type=str.upper,choices=["G086","G104"]);a=p.parse_args()
    if not qa.play_m3.idle():raise RuntimeError("Godot already active")
    gid=a.level
    d=qa.ROOT/"tmp/checks"/("m67-specialized-"+gid+"-"+str(time.time_ns()));d.mkdir()
    c,e,cs,es=qa.write_packet(gid,d,"C")
    assert c["goal"]["kind"]=="counterraid"
    identity=qa.stamp(gid,"C",c,e);identity.update({"candidate_sha":cs,"effective_sha":es,"tag":gid+"-C","group":"raid_fixed_timing"})
    qa.write(d/"identity.json",identity)
    initial=model_build();qa.write(d/"model-build.json",{"start":initial,"finish":None})
    files=[qa.ROOT/"game/tests/m67_raid_counterstrategy.gd",qa.ROOT/"game/tests/m67_generic_counterstrategy.gd",qa.ROOT/"game/tests/m67_counterstrategy.gd",Path(__file__)]
    def supplement_hash():return [hashlib.sha256(f.read_bytes()).hexdigest() for f in files]
    own=supplement_hash()
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    try:qa.rt.run("m67_raid_counterstrategy",extra=qa.FLAGS+["--candidate-sha="+cs,"--effective-sha="+es],timeout=180)
    finally:
        final=model_build();qa.write(d/"model-build.json",{"start":initial,"finish":final,"supplement_start":own,"supplement_finish":supplement_hash()})
        if not qa.play_m3.idle():raise RuntimeError("Godot still present")
        if initial!=final or own!=supplement_hash():raise RuntimeError("Source changed during attempt, retain historical evidence only")
    receipt=qa.read(d/"m67_raid_counterstrategy.json")
    assert receipt["complete"] and receipt["technical_pass"] and all(receipt[k]==v for k,v in identity.items())
    assert not qa.engine_errors((d/"m67_raid_counterstrategy.engine.log").read_text("utf8"))[0]
    for r in receipt["runs"]:
        print(r["profile"],r["outcome"],r["special_goal"],[(w["wave"],w.get("hp_after"),w.get("closing"),w["ticks"]) for w in r["waves"]],flush=True)
    print(d,flush=True)
if __name__=="__main__":main()
