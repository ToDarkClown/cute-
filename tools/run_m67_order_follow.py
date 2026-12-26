"""Execute only the native G015 stage and its normal C economy; two policies."""
from pathlib import Path
import os,shutil,time
import run_m67_qa as qa
from m67_qa_build import model_build
def main():
    if not qa.play_m3.idle():raise RuntimeError("Another Godot instance is running")
    d=qa.BASE.parent/f"m67-order-G015-{time.time_ns()}";d.mkdir()
    c,e,cs,es=qa.write_packet("G015",d,"C")
    b=model_build("tests/m67_order_follow.gd")
    qa.write(d/"model-build.json",{"start":b,"finish":None})
    qa.rt.GODOT=next((str(x) for x in [qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")] if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    try:qa.rt.run("m67_order_follow",extra=qa.FLAGS+["--candidate-sha="+cs,"--effective-sha="+es],timeout=130)
    finally:
        final=model_build("tests/m67_order_follow.gd");qa.write(d/"model-build.json",{"start":b,"finish":final,"identity":qa.stamp("G015","C",c,e)})
        if not qa.play_m3.idle():raise RuntimeError("Godot still running after order probe")
        if b!=final:raise RuntimeError("Frozen input model changed")
    r=qa.read(d/"m67_order_follow.json")
    assert r.get("complete") and not r.get("failures") and r["candidate_id"]==c["candidate_id"] and r["effective_id"]==e["effective_id"]
    print(d,[(x["deliver_orders"],x["resolved"],x["warehouse_hp"],x["missing"],x["retry"]) for x in r["records"]],flush=True)
if __name__=="__main__":main()