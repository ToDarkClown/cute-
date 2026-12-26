"""Supplementary ordinary-C tactical experiment. Never modifies frozen files or routine receipts.
Always one Godot, freshly isolated, complete signed result including failed variants."""
import argparse, hashlib, os, shutil, time
from pathlib import Path
import run_m67_qa as qa
from m67_qa_build import model_build

def main():
    p=argparse.ArgumentParser();p.add_argument("level",nargs="?",default="G035");a=p.parse_args()
    if not qa.play_m3.idle():raise RuntimeError("Godot already active")
    gid=a.level.upper()
    if not (len(gid)==4 and gid.startswith("G") and gid[1:].isdigit() and 1<=int(gid[1:])<=300):
        raise ValueError("G001...G300")
    d=qa.ROOT/"tmp/checks"/("m67-specialized-"+gid+"-"+str(time.time_ns()));d.mkdir()
    c,e,cs,es=qa.write_packet(gid,d,"C")
    identity=qa.stamp(gid,"C",c,e);identity.update({"candidate_sha":cs,"effective_sha":es,"tag":gid+"-C","group":"orders_and_resource_recovery"})
    qa.write(d/"identity.json",identity)
    initial=model_build();qa.write(d/"model-build.json",{"start":initial,"finish":None})
    files=[qa.ROOT/"game/tests/m67_order_counterstrategy.gd",qa.ROOT/"game/tests/m67_generic_counterstrategy.gd",qa.ROOT/"game/tests/m67_counterstrategy.gd",Path(__file__)]
    def supplement_hash():return [hashlib.sha256(f.read_bytes()).hexdigest() for f in files]
    own=supplement_hash()
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    try:qa.rt.run("m67_order_counterstrategy",extra=qa.FLAGS+["--candidate-sha="+cs,"--effective-sha="+es],timeout=180)
    finally:
        final=model_build()
        qa.write(d/"model-build.json",{"start":initial,"finish":final,"supplement_start":own,"supplement_finish":supplement_hash()})
        if not qa.play_m3.idle():raise RuntimeError("Godot still present")
        if initial!=final or own!=supplement_hash():raise RuntimeError("Source changed during attempt, retain historical evidence only")
    receipt=qa.read(d/"m67_order_counterstrategy.json")
    assert receipt["complete"] and receipt["technical_pass"] and all(receipt[k]==v for k,v in identity.items())
    assert not qa.engine_errors((d/"m67_order_counterstrategy.engine.log").read_text("utf8"))[0]
    for r in receipt["runs"]:
        print(r["profile"],r["outcome"],r["special_goal"],[(w["wave"],w.get("hp_after"),w.get("closing")) for w in r["waves"]],flush=True)
    for x in receipt.get("recovery",[]):print("RESOURCE_RECOVERY",x.get("recovery"),flush=True)
    print(d,flush=True)

if __name__=="__main__":main()
