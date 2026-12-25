"""Serial M3 batch-two evidence runner; no test result is inferred from an older folder."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time
import play_m3
import play_m3_batch2 as entry
import run_s5_runtime as rt

def main():
    p=argparse.ArgumentParser(description="第二批串行复验；单项失败即停，不自动重试")
    p.add_argument("suite",choices=("build","natural","input","gallery","full","geometry","mechanics","seals","legacy","legacy-range","legacy-m2","legacy-known","formal","formal-trace","scenery","look"))
    p.add_argument("samples",nargs="*",type=entry.parse_id)
    p.add_argument("--scenery",choices=("B1","B2"),default="B2",help="默认当前B2；历史布景使用 --scenery B1")
    p.add_argument("--size",choices=("1280x720","1600x900","1920x1080"),default="1280x720")
    p.add_argument("--legacy-waves",action="store_true",help="Explicitly keep historical monster counts")
    p.add_argument("--old-art",action="store_true")
    p.add_argument("--old-timing",action="store_true")
    a=p.parse_args();cases=a.samples or list(entry.ROWS)
    out=rt.ROOT/"tmp"/"checks"/("M32-run-"+a.suite+"-"+str(time.time_ns()))
    out.mkdir(parents=True,exist_ok=False)
    env=dict(os.environ)
    engine=next((str(x) for x in [rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe"] if Path(x).is_file()),None)
    if not engine:p.error("missing Godot 4.7.2")
    env["GODOT_BIN"]=os.environ["GODOT_BIN"]=rt.GODOT=engine
    env["PYTHONIOENCODING"]="utf-8"
    done=[];index=out/"index.json"
    def save():index.write_text(json.dumps({"suite":a.suite,"scenery":a.scenery,"legacy_waves":a.legacy_waves or a.scenery=="B1","old_art":a.old_art,"old_timing":a.old_timing,"runs":done},indent=2,ensure_ascii=False),encoding="utf8")
    print(out,flush=True)
    if a.suite in ("geometry","mechanics","seals","formal-trace","scenery"):
        if not play_m3.idle():return 32
        script={"formal-trace":"treasure_baseline","scenery":"m32_scenery_mechanics"}.get(a.suite,"m32_"+a.suite+"_test")
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(out)
        flags=[] if a.suite=="formal-trace" else ["--preview","--rework","--scenery="+a.scenery]+(["--m3-wave-floor"] if a.scenery=="B2" and not a.legacy_waves else [])
        try:rt.run(script,False,flags,105)
        finally:
            if not play_m3.idle():raise RuntimeError("Godot has not exited; stop.")
        return 0
    jobs=[]
    if a.suite in ("build","natural","input","gallery","full","look"):
        flags={"look":["--look"],"build":["--build"],"natural":["--battle"],"input":["--probe"],"gallery":["--gallery"],"full":["--stress","--gallery"]}[a.suite]
        switches=(["--legacy-waves"] if a.legacy_waves else [])+(["--old-art"] if a.old_art else [])+(["--old-timing"] if a.old_timing else [])
        jobs=[["play_m3_batch2.py",code,"--size",a.size,"--scenery",a.scenery]+switches+flags for code in cases]
    elif a.suite=="legacy":
        jobs=[["check_m3_batch.py","old"],["check_m3_batch.py","models"],["check_m3_batch.py","probes"]]
    elif a.suite=="legacy-range":jobs=[["play_m3.py","S0","--range-check"]]
    elif a.suite=="legacy-m2":jobs=[["play_m1_g134.py","C","--gallery"]]
    elif a.suite=="legacy-known":jobs=[["play_m1_g134.py","C","--probe"]]
    elif a.suite=="formal":jobs=[["play_rework.py",s,"--original","--probe","--seed","13402"] for s in ["G001","G134","G278","G201","G200"]]
    for idx,job in enumerate(jobs):
        if not play_m3.idle():raise RuntimeError("another Godot is running; no test started")
        cmd=[sys.executable,"-B","-X","utf8",str(rt.ROOT/"tools"/job[0]),*job[1:]]
        log=out/f"{idx+1:02d}-{job[1]}.txt"
        print(" ".join(job),flush=True)
        with log.open("wb") as f:
            rc=subprocess.run(cmd,cwd=rt.ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,check=False).returncode
        idle=play_m3.idle()
        txt=log.read_text("utf-8",errors="replace")
        data=[s.split("：")[-1].strip() for s in txt.splitlines() if "tmp" in s and "checks" in s and "Traceback" not in s]
        done.append({"args":job,"log":str(log.relative_to(rt.ROOT)),"exit":rc,"idle":idle,"outputs":data})
        save()
        print(txt[-650:],flush=True)
        if not idle:raise RuntimeError("Godot has not exited; stop.")
        if rc:return rc
    return 0
if __name__=="__main__":raise SystemExit(main())
