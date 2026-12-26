"""Run finite independent no-window suites sequentially. No retries on engine, timeout or process errors.
Each Godot job uses four new directories and exits; --resume reuses only matching valid proof."""
from pathlib import Path
import os,argparse,json,sys,subprocess,time
from m67_effective import ROOT,FROZEN
from play_m3 import idle
def main():
    p=argparse.ArgumentParser();p.add_argument("--phase",choices=["priority","qualify","normal","growth","failures","all"],default="all");p.add_argument("--native-after",type=Path,help="Optional legacy Python unittest log; wait until this run has finished before wall-time native comparisons.");a=p.parse_args()
    qa=ROOT/"tmp/checks/m67-qa";qa.mkdir(parents=True,exist_ok=True)
    d=qa/("cycle-"+str(time.time_ns()));d.mkdir()
    ordered=sorted(FROZEN.glob("G[0-9][0-9][0-9].json"))
    if len(ordered)!=300:raise RuntimeError("Do not start a full campaign on incomplete frozen inputs.")
    groups={}
    for f in ordered:
        x=json.loads(f.read_bytes());groups.setdefault(x["goal"]["kind"],[]).append(f.stem)
    bosses=groups["boss"]
    reps=list(dict.fromkeys(["G001","G002","G003","G004","G007","G009","G010","G017","G020","G025","G028","G037","G045","G051","G101","G143","G201","G270","G278","G292","G300",*bosses]))
    cmds=[]
    phases=("priority","qualify","normal","growth","failures") if a.phase=="all" else [a.phase]
    for profile in phases:
        if profile=="priority":
            for start in range(0,len(reps),3):cmds.append(("normal-priority-%02d"%start,["--ids",*reps[start:start+3],"--profiles","C","--suite","all","--chunk","3"]))
            if a.phase=="priority":cmds.append(("growth-priority",["--ids","G001","G007","G025","G075","G125","G201","G278","G292","G300","--profiles","A","D","--suite","combat","--chunk","3"]))
        elif profile in ("qualify","normal","growth"):
            for lo in range(1,301,30):
                args=["--range",str(lo),str(min(lo+29,300))]
                args+=["--profiles","A","D","--suite","combat","--chunk","3"] if profile=="growth" else ["--profiles","C","--suite","qualify" if profile=="qualify" else "combat","--chunk","4" if profile=="qualify" else "3"]
                cmds.append((profile+"-%03d"%lo,args))
        else:
            kinds=["outpost","counterraid","dual","escort","harvest","sluice","boss"]
            levels=[groups[k][0] for k in kinds]
            cmds.append(("intentional-and-retry",["--ids",*levels,"--profiles","C","--suite","mechanic","--chunk","3"]))
    info={"schema":"m67.qa-cycle/1","phase":a.phase,"planned":[[n,x] for n,x in cmds],"finished":[],"status":"started"}
    file=d/"cycle.json"
    def store():file.write_text(json.dumps(info,ensure_ascii=False,indent=1),"utf8")
    store()
    special_done=set()
    def native(tag,args):
        if not idle():raise RuntimeError("engine already running at evidence boundary")
        info["in_progress"]=tag;store()
        print("NATIVE/GATE",tag,flush=True)
        with (d/(tag+".log")).open("wb") as f:rc=subprocess.call([sys.executable,"-B","-X","utf8",*args],cwd=ROOT,stdout=f,stderr=subprocess.STDOUT)
        if not idle():raise RuntimeError("engine remained after "+tag)
        info.setdefault("independent",[]).append({"suite":tag,"exit":rc,"log":tag+".log"});store()
        raw=(d/(tag+".log")).read_text("utf8",errors="ignore")
        if "TimeoutExpired" in raw or "Godot did not quit" in raw or "Godot still" in raw or "did not exit" in raw:
            info["status"]="safety stop after "+tag;store();raise RuntimeError(info["status"])
        special_done.add(tag)
    for name,args in cmds:
        if a.native_after and info["finished"] and not (qa/"pause-after-batch.flag").exists():
            if "third-wave" not in special_done:native("third-wave",["tools/test_m67_third_wave.py"])
            if "old-and-engine" not in special_done:native("old-and-engine",["tools/check_m45_v5_engine_gate.py"])
            if "sluice-AB" not in special_done and a.native_after.is_file():
                log=a.native_after.read_text("utf8",errors="ignore")
                if any(v.startswith("Ran ") and " tests in " in v for v in log.splitlines()) and ("FAILED (" in log or log.rstrip().endswith("OK")):
                    native("sluice-AB",["tools/run_m67_sluice_ab.py","--only","all"])

        if (qa/"pause-after-batch.flag").is_file():info["status"]="paused at user-safe boundary";store();return
        if not idle():info["status"]="external Godot present";store();raise RuntimeError(info["status"])
        info["in_progress"]=name;store();print("SUITE",name,flush=True)
        with (d/(name+".log")).open("wb") as log:
            rc=subprocess.call([sys.executable,"-B","-X","utf8","tools/run_m67_qa.py",*args,"--resume"],cwd=ROOT,stdout=log,stderr=subprocess.STDOUT)
        if rc or not idle():info["status"]="blocked";info["code"]=rc;store();raise RuntimeError(f"{name} stopped. See {d}")
        if (qa/"pause-after-batch.flag").is_file():info["status"]="paused after current independent engine";store();return
        info["finished"].append(name);store()
    info["status"]="complete";info["in_progress"]=None;store();print("CYCLE",d,flush=True)
if __name__=="__main__":main()
