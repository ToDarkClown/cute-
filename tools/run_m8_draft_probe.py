"""Signed M8 native draft/transaction fixture: one headless process; all prep staging is labelled."""
import hashlib, json, os, shutil, time
from pathlib import Path
from m45_contract import canonical
from m8_effective import FROZEN,prepare,write_packet
from run_m67_qa import FLAGS
import run_s5_runtime as rt
import play_m3
from studio_guard import desktop_lock

def main():
    if not play_m3.idle():raise RuntimeError("Godot active; no concurrent run")
    d=rt.ROOT/"tmp/checks"/("m67-m8-draft-"+str(time.time_ns()));d.mkdir(parents=True)
    _,_,cs,es=write_packet("G227",d)
    ids=["G001","G002","G003","G017","G021","G134","G200","G201","G278","G300","G095","G143"]
    cases=[]
    for gid in ids:
        c,p=prepare(json.loads((FROZEN/(gid+".json")).read_bytes()))
        cases.append({"candidate":c,"effective":p})
    content=canonical(cases)
    with (d/"schedule-suite.json").open("xb") as f:f.write(content)
    digest=hashlib.sha256(content).hexdigest()
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    rt.GODOT=next((str(x) for x in (rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not rt.GODOT:raise RuntimeError("Godot unavailable")
    with desktop_lock():
        if not play_m3.idle():raise RuntimeError("Godot active; no concurrent run")
        try:rt.run("m8_draft_probe",extra=FLAGS+["--m8","--candidate-sha="+cs,"--effective-sha="+es,"--suite-sha="+digest],timeout=150)
        finally:
            if not play_m3.idle():raise RuntimeError("Godot did not exit; no retry")
    print(d/"m8_draft_probe.json",flush=True)
if __name__=="__main__":main()
