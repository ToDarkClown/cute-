"""Balanced same-device Q13 frame comparison and G reuse; fixed queue, size, live counts, purchases, no GPU polling."""
import argparse,json,os,sys,subprocess,time
from pathlib import Path
from play_m3 import idle
from m67_qa_build import ROOT,model_build
from check_assets import engine_errors
def read(p):return json.loads(p.read_bytes())
def write(p,d):p.write_text(json.dumps(d,ensure_ascii=False,indent=1),"utf8")
def main():
    a=argparse.ArgumentParser();a.add_argument("--only",choices=("q","g18","g24","all"),default="all");o=a.parse_args()
    checks=ROOT/"tmp/checks";out=checks/("m67-sluice-ab-"+str(time.time_ns()));out.mkdir();print(out.name,flush=True)
    data={"schema":"m67.sluice-paired-wall/1","scope":"native window, artificial 1000 grain; not an ordinary victory; threshold requires wall and advancing p95, no guarantee for other machines","runs":[],"pairs":[]}
    tests=[]
    if o.only in ("all","q"):tests += [("Q13-A",18,False),("Q13-A",18,True),("Q13-A",24,True),("Q13-A",24,False)]
    if o.only in ("all","g18"):tests += [("G143",18,True)]
    if o.only in ("all","g24"):tests += [("G143",24,True)]
    for g,n,on in tests:
        if not idle():raise RuntimeError("Another Godot is running")
        env=dict(os.environ,PYTHONDONTWRITEBYTECODE="1")
        for k in ("M67_FLOWER_COMPARE","M67_FLOWER_BATCH","M67_LAYER_DIAG","M45_PRESSURE_PROFILE","M45_CACHE_ROAD"):env.pop(k,None)
        env["M67_FLOWER_BATCH"]="1" if on else "0"
        if g.startswith("Q"):
            target="m45-Q13-*";tag="m45_play"
            cmd=[sys.executable,"-B","-X","utf8","tools/play_m45.py",g,"--check","pressure"+str(n)]
        else:
            target="m67-"+g+"-*";tag="m67_play"
            cmd=[sys.executable,"-B","-X","utf8","tools/run_m67_window_qa.py",g,"pressure"+str(n)]
        before=set(checks.glob(target))
        file=out/(g+"-"+str(n)+("-on" if on else "-off")+".log")
        with file.open("wb") as fp:
            try:proc=subprocess.run(cmd,stdout=fp,stderr=subprocess.STDOUT,env=env,cwd=ROOT,timeout=270)
            finally:
                if not idle():raise RuntimeError("Godot did not exit; stop")
        after=set(checks.glob(target))-before
        if len(after)!=1:raise RuntimeError("Ambiguous native receipt")
        d,=after
        r=read(d/(tag+".json"));b=r["ready"]["pressure"];expected=33.3 if n==18 else 41.7
        if proc.returncode or not r.get("complete") or r.get("failures") or engine_errors((d/(tag+".engine.log")).read_text("utf8"))[0]:
            raise RuntimeError("Invalid native execution retained: "+str(d))
        assert b["guards"]==n and b["alive_min"]==n and b["threshold_ms"]==expected and b.get("flower_batch_requested")==on and b.get("flower_batch_active")==on
        assert b.get("measure_evolution_telemetry")==False and b["captures_during_measurement"]==0 and b["spawns"]>=15
        assert b["p95_ms"]>=0 and b["advancing_p95_ms"]>=0 and b["live_frames"]>0 and b["advancing_frames"]>0
        if not all(int(b.get("outlet_live_frames",{}).get(v,0))>0 for v in ("0","1")):raise RuntimeError("Only one gate state seen; not a paired two-state pressure test -- retain raw run.")
        assert bool(b["within_threshold"])==(max(b["p95_ms"],b["advancing_p95_ms"])<=expected)
        row={k:b.get(k) for k in ("guards","wave","spawns","renderer","viewport","candidate_id","queue","threshold_ms","peak_enemies","alive_min","outlet_live_frames","transactions","p95_ms","advancing_p95_ms","flower_batch_requested","flower_batch_active","measure_evolution_telemetry","live_frames")}
        row.update(gid=g,enabled=on,pass_target=max(b["p95_ms"],b["advancing_p95_ms"])<=expected,evidence=d.relative_to(ROOT).as_posix());data["runs"].append(row)
        for v in data["runs"][:-1]:
            if v["gid"]==g and v["guards"]==n and v["enabled"]!=on:
                matched=all(v[k]==row[k] for k in ("wave","spawns","queue","viewport","renderer","transactions","candidate_id","alive_min"))
                data["pairs"].append(dict(gid=g,guards=n,matched=matched))
                if not matched:write(out/"results.json",data);raise RuntimeError("Not the same battle, cannot compare")
        write(out/"results.json",data);print("NATIVE",g,n,on,row["p95_ms"],row["advancing_p95_ms"],row["pass_target"],flush=True)
if __name__=="__main__":main()
