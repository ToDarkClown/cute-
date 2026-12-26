"""Independent real-window G035 resource stall/restart probe; no source changes."""
import os,shutil,time
from pathlib import Path
import run_m67_qa as qa
from m67_qa_build import model_build

def main():
    if not qa.play_m3.idle():raise RuntimeError("Godot already active")
    d=qa.ROOT/"tmp/checks"/("m67-G035-order-stall-"+str(time.time_ns()));d.mkdir()
    c,e,cs,es=qa.write_packet("G035",d,"C")
    start=model_build("tests/m67_order_stall_window.gd")
    qa.write(d/"ui-model-build.json",{"start":start,"finish":None})
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    try:qa.rt.run("m67_order_stall_window",visible=True,extra=qa.FLAGS+["--qa-size","1280x720","--candidate-sha="+cs,"--effective-sha="+es],timeout=120)
    finally:
        end=model_build("tests/m67_order_stall_window.gd");qa.write(d/"ui-model-build.json",{"start":start,"finish":end})
        if not qa.play_m3.idle():raise RuntimeError("Godot still present")
        if start!=end:raise RuntimeError("UI source changed during real window")
    result=qa.read(d/"m67_order_stall_window.json");assert result["complete"] and not result["failures"]
    assert not qa.engine_errors((d/"m67_order_stall_window.engine.log").read_text("utf8"))[0]
    print(d)
if __name__=="__main__":main()
