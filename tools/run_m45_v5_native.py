"""Run the same playable entry used by the owner. Short, serial and exit-checked. Native captures are NOT human victories."""
import argparse,json,os,subprocess,sys,time
from pathlib import Path
from run_m45_v5_qa import ROOT,BASE,PERF,REPS,read,save
import play_m3
CASES={"Q09-A":"batch3","Q13-A":"batch3","Q18-A":"special","Q25-C":"batch3","Q08-A":"special","Q30-A":"special","Q20-A":"batch3","Q21-A":"batch3"}
def one(cid,check,*,instrumented=False,v4=False):
    if not play_m3.idle():raise RuntimeError("Existing Godot; did not start")
    dest=BASE/(("diagnostic-" if instrumented or v4 else "native-")+cid+"-"+check+"-"+str(time.time_ns()));dest.mkdir(parents=True)
    cmd=[sys.executable,"-B","-X","utf8","tools/play_m45.py",cid,"--check",check]+(["--v4"] if v4 else [])
    env=dict(os.environ,M45_PRESSURE_PROFILE="1" if instrumented else "0")
    start=time.time_ns();before=set((ROOT/"tmp/checks").glob("m45-Q*"))
    with (dest/"launcher.log").open("wb") as f:
        try:p=subprocess.run(cmd,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=255)
        finally:
            if not play_m3.idle():raise RuntimeError("Engine did not exit; no retry")
    new=[g for g in set((ROOT/"tmp/checks").glob("m45-Q*"))-before if (g/"effective.json").is_file() and read(g/"effective.json").get("candidate_id")]
    if len(new)!=1:raise ValueError("Cannot uniquely find launch packet: "+str(new))
    ev=new[0];j=read(ev/"m45_play.json") if (ev/"m45_play.json").is_file() else {};eff=read(ev/"effective.json")
    r={"id":cid,"effective_id":eff["effective_id"],"candidate_id":eff["candidate_id"],"check":check,"instrumented":instrumented,"runtime_flags":{k:env[k] for k in ("M45_CACHE_ROAD","M45_LEGACY_CAST","M45_PRESSURE_PROFILE") if k in env},"runtime_version":"v4" if v4 else "v5","elapsed_s":(time.time_ns()-start)/1e9,"complete":bool(j.get("complete")) and p.returncode==0,"failures":j.get("failures",[]),"rc":p.returncode,"effective_path":(ev/"effective.json").relative_to(ROOT).as_posix(),"evidence":ev.relative_to(ROOT).as_posix(),"screenshots":[x.name for x in sorted(ev.glob("*.png"))]}
    if check.startswith("pressure"):
        pr=j.get("ready",{}).get("pressure",{})
        fields=["fixture","guards","alive_min","p95_ms","advancing_p95_ms","peak_enemies","threshold_ms","within_threshold","live_frames","advancing_frames","renderer","actual_opening_food","wave","spawns","captures_during_measurement"]
        r["pressure"]={k:pr.get(k) for k in fields};r.update(guards=int(check[8:]),p95_ms=pr.get("p95_ms"),advance_p95_ms=pr.get("advancing_p95_ms"),peak_enemies=pr.get("peak_enemies"))
    save(dest/"run.json",r);print(cid,check,r["complete"],"errors",r["failures"],ev.name,flush=True)
    if not r["complete"] or r["failures"]:raise RuntimeError("Native failure; See "+str(dest))
def main():
    p=argparse.ArgumentParser();p.add_argument("part",choices=["window","perf","art"]);p.add_argument("--ids",nargs="+");p.add_argument("--guards",type=int,choices=[18,24]);p.add_argument("--profile",action="store_true");p.add_argument("--v4",action="store_true");a=p.parse_args()
    seq=list(CASES.items()) if a.part=="window" else PERF if a.part=="perf" else [("Q01-A","large-treasure"),("Q09-A","guard-size")]
    for cid,c in seq:
        if a.guards and c!="pressure"+str(a.guards):continue
        if not a.ids or cid in a.ids:one(cid,c,instrumented=a.profile,v4=a.v4)
if __name__=="__main__":main()
