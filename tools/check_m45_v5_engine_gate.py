"""Final isolated V5 gates, preserving the user tree and the previous reports."""
from __future__ import annotations
import os,sys,json,time,subprocess,shutil
from pathlib import Path
from run_m45_v5_qa import ROOT,BASE,rt,play_m3,save
def main():
    d=BASE/("gate-"+str(time.time_ns()));d.mkdir(parents=True)
    engine=Path("D:/godot/Godot_v4.7.2-stable_win64_console.exe")
    if not engine.is_file(): raise RuntimeError("Missing Godot 4.7.2")
    rt.GODOT=str(engine); traces=[]
    def run(name,cmd,timeout):
        if not play_m3.idle():raise RuntimeError("Existing Godot before "+name)
        env=dict(os.environ,GODOT_BIN=str(engine),GARDEN_GUARD_REPORT_DIR=str(d),PYTHONDONTWRITEBYTECODE="1",PYTHONIOENCODING="utf-8")
        for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
            p=d/(name+"-user")/k;p.mkdir(parents=True);env[k]=str(p)
        with (d/(name+".log")).open("wb") as f:
            try: proc=subprocess.run(cmd,cwd=ROOT,env=env,timeout=timeout,stdout=f,stderr=subprocess.STDOUT)
            finally:
                if not play_m3.idle():raise RuntimeError("Godot did not exit after "+name)
        traces.append(dict(name=name,exit=proc.returncode,evidence=(d/(name+".log")).relative_to(ROOT).as_posix()))
        save(d/"gates.json",traces);print(name,proc.returncode,d,flush=True)
        # Continue independent checks after a cleanly-exited assertion failure; a timeout or surviving process always stops.
    py=[sys.executable,"-B","-X","utf8"]
    run("formal-entry",py+["tools/run_s5_runtime.py","m45_v5_original_entry_probe","--timeout","65"],95)
    run("v4-back",py+["tools/play_m45.py","Q18-A","--v4","--build","--qualify"],180)
    run("v4-boss",py+["tools/play_m45.py","Q08-A","--v4","--build"],80)
    run("godot-fixture",py+["tools/test_godot_checker.py","--godot",str(engine),"--headless-only"],400)
    run("project",["powershell","-NoProfile","-File","tools/check.ps1","-RequireGame","-Godot",str(engine),"-Python",sys.executable,"-Report",str(d/"asset_check.json")],360)
    run("document",py+["design/garden-guard/validate_plan.py"],90)
    return int(any(r["exit"]!=0 for r in traces))
if __name__=="__main__":raise SystemExit(main())
