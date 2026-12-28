"""Serial-only isolated M8/M9 controlled actual payment comparison."""
import json,os,time,shutil
from pathlib import Path
from m67_effective import ROOT
import run_s5_runtime as rt
import play_m3
import play_m3_batch2 as batch
import m8_effective,m9_effective

if __name__=="__main__":
    rows=[]
    for nine in (False,True):
        if not play_m3.idle():raise RuntimeError("Godot still running")
        rt.GODOT=next((str(x) for x in [rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")] if x and Path(x).is_file()),None)
        if not rt.GODOT:raise RuntimeError("Godot unavailable")
        out=ROOT/"tmp/checks"/("m67-m9-economy-"+("M9" if nine else "M8")+"-"+str(time.time_ns()))
        out.mkdir(parents=True)
        c,p,cs,es=(m9_effective if nine else m8_effective).write_packet("G134",out,"C")
        flags=batch.FLAGSET+["--m67","--m45-v5","--m32-opt","--m32-timing","--m3-wave-floor","--scenery=B2","--m8","--candidate-sha="+cs,"--effective-sha="+es]+(["--m9"] if nine else [])
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(out)
        try:rt.run("m9_economy_probe",extra=flags,timeout=120)
        finally:
            if not play_m3.idle():raise RuntimeError("Godot did not exit")
        report=json.loads((out/"m9_economy_probe.json").read_bytes())
        print(out,report["record"],flush=True)
        rows.append(report["record"])
    assert rows[0]["harvests"]==rows[1]["harvests"],"Single-harvest comparison differs; retain both receipts"
