"""Reproduce a bounded M3 suite. No parallel Godot and never retry an abnormal run."""
import argparse
from pathlib import Path
import os
import subprocess
import sys
import time

import play_m3
import run_s5_runtime as rt

def execute(argv=None):
    p=argparse.ArgumentParser()
    p.add_argument("suite",choices=("models","geometry","roster","directions","matrix","probes","windows","mixed","same","late-mixed","late-same","ranged","technical","central","old"))
    a=p.parse_args(argv)
    bin_path=next((Path(x) for x in (rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe") if Path(x).is_file()),None)
    if not bin_path:p.error("GODOT_BIN not found")
    rt.GODOT=os.environ["GODOT_BIN"]=str(bin_path)
    # Never send prefixes into a shell, and never borrow the user's profile.
    model_scripts={"geometry":"m3_geometry_test","roster":"m3_roster_rules","directions":"m3_direction_test","matrix":"m3_battle_matrix","central":"m3_battle_matrix"}
    if a.suite=="models" or a.suite in model_scripts:
        if not play_m3.idle():return 2
        root=rt.ROOT/"tmp/checks"/("m3-"+a.suite+"-"+str(time.time_ns()))
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(root)
        print(root,flush=True)
        scripts=list(model_scripts.values())[:3] if a.suite=="models" else [model_scripts[a.suite]]
        for name in scripts:
            if not play_m3.idle():return 2
            try:
                rt.run(name,visible=False, extra=["--preview","--rework"]+(["--central-defense"] if a.suite=="central" else []),timeout=540 if name=="m3_battle_matrix" else 100)
            finally:
                if not play_m3.idle():raise RuntimeError("A Godot process has not exited")
        return 0
    if a.suite in ("probes","windows"):
        calls=[["play_m3.py",s,"--probe" if a.suite=="probes" else "--gallery"] for s in play_m3.ROWS]
    elif a.suite=="technical":
        calls=[["play_m3.py","--band","L","--technical",k,"--gallery"] for k in play_m3.TECH]
    elif a.suite=="ranged":
        calls=[["play_m3.py","S1","--mix","mixed","--gallery"]]
    elif a.suite in ("late-mixed","late-same"):
        calls=[["play_m3.py","S3","--band","H","--late-pressure",a.suite[5:]]]
    elif a.suite in ("mixed","same"):
        calls=[["play_m3.py","S3","--band","H","--stress",a.suite]]
    else:
        calls=[["play_m1_g134.py","A","--probe"],["play_m1_g134.py","B","--model-test"],["play_m1_g134.py","C","--model-test"],["play_m1_g134.py","C","--m2-off","--model-test"]]
    for script,*args in calls:
        if not play_m3.idle():return 2
        result=subprocess.run([sys.executable,"-B","-X","utf8",str(rt.ROOT/"tools"/script),*args],cwd=rt.ROOT)
        if not play_m3.idle():raise RuntimeError("A Godot process has not exited")
        if result.returncode:return result.returncode
    return 0
if __name__=="__main__":
    raise SystemExit(execute())
