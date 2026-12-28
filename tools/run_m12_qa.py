"""Signed M12 native QA; each engine isolated/serial, no strategic-win gate."""
import argparse,json,os,time,shutil
from pathlib import Path
import run_m67_qa as qa
from m67_qa_build import model_build
import m12_effective
from check_assets import engine_errors

def run(jobs, chunk, index, spacing_probe=False):
    if not qa.play_m3.idle(): raise RuntimeError("Godot already active")
    folders=[];gate_failures=[]
    source=m12_effective.model_signature()
    for off in range(0,len(jobs),chunk):
        if not qa.play_m3.idle(): raise RuntimeError("Godot already active")
        if source!=m12_effective.model_signature():raise RuntimeError("source changed; new receipt required")
        d=qa.BASE/("m12-batch-"+str(time.time_ns()));d.mkdir(parents=True)
        specs=[]
        for i,j in enumerate(jobs[off:off+chunk]):
            dest=d/(f"{i:02d}-{j['level']}-{j['policy']}");dest.mkdir()
            c,e,cs,es=m12_effective.write_packet(j["level"],dest,j["profile"],early_dual=j["early_dual"],no_perf=j["no_perf"])
            stamp=qa.stamp(j["level"],j["profile"],c,e)
            specs.append({**stamp,**j,"tag":f"{j['level']}-{j['profile']}-{j['policy']}-dual{j['early_dual']}",
                "candidate_path":(dest/"candidate.json").as_posix(),"effective_path":(dest/"effective.json").as_posix(),
                "candidate_sha":cs,"effective_sha":es})
        m=d/"manifest.json";qa.write(m,{"schema":"m12.qa-manifest/1","jobs":specs,"model_build":source})
        side=d/"model-build.json";qa.write(side,{"start":source,"finish":None})
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
        qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
        if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
        print("START",d,[j["tag"] for j in specs],flush=True)
        try:qa.rt.run("m12_qa_runner",extra=qa.FLAGS+["--m8","--m9","--m10","--m11","--m12","--manifest="+m.as_posix()]+(["--m10-metrics"] if not any(specs[0].get(k,False) for k in ("qualify","load_only","intentional","order_retry")) else [])+(["--m12-no-perf"] if specs[0]["no_perf"] else [])+(["--m10-spacing-probe"] if spacing_probe else []),timeout=420)
        finally:
            finish=m12_effective.model_signature();qa.write(side,{"start":source,"finish":finish})
            if not qa.play_m3.idle():raise RuntimeError("Godot did not exit")
            if source!=finish:raise RuntimeError("Model changed during run; reject receipt")
        r=qa.read(d/"m12_qa_runner.json")
        if not r["complete"] or r["jobs_done"]!=len(specs):raise RuntimeError("incomplete receipt")
        errorlog=d/"m12_qa_runner.engine.log"
        if engine_errors(errorlog.read_text("utf8",errors="replace"))[0]:raise RuntimeError("engine errors")
        for j,e in zip(specs,r["results"],strict=True):
            if any(j[k]!=e[k] for k in ("candidate_id","effective_id","growth_id","waves_sha","profile","policy","early_dual","old_spacing","no_perf")):
                raise RuntimeError("mismatched receipt identity")
            if not e.get("technical_pass") or e.get("gate_failures"):gate_failures.append({"tag":j["tag"],"errors":e.get("gate_failures",[])})
            print("RESULT",j["tag"],"gate_failures",e["gate_failures"],"outcome",e.get("result",{}).get("outcome"),"hp",e.get("result",{}).get("hp"),"E2",e.get("result",{}).get("e2_first_wave"),flush=True)
        folders.append(d.as_posix())
        qa.write(index,{"schema":"m12.qa-index/1","source":source,"folders":folders,
                        "completed_jobs":min(len(jobs),off+chunk),"total_jobs":len(jobs),"gate_failures":gate_failures})
    if gate_failures:raise RuntimeError(f"{len(gate_failures)} technical cases failed; original receipts and index retained")
    return folders

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--ids",nargs="+",default=["G003","G041","G143","G260","G291"]);p.add_argument("--all-levels",action="store_true")
    p.add_argument("--profiles",nargs="+",choices=["A","C","D"],default=["C"])
    p.add_argument("--policies",nargs="+",choices=["hybrid","early","army","reserve"],default=["early"])
    p.add_argument("--roster",choices=["reference","fire_rain","support","sniper","with_longneck","without_longneck","one_medic","two_medic","pierce","leaf","rain_chase","pool","ember"],default="reference")
    p.add_argument("--early-dual",action="store_true")
    p.add_argument("--spacing-probe",action="store_true",help="真实身体间距、拥堵/到达的专项记录；不用于稳定P95性能样本")
    p.add_argument("--no-perf",action="store_true")
    p.add_argument("--chunk",type=int,choices=range(1,13),default=3)
    p.add_argument("--suite",choices=["load","battle","qualify","intentional","order-retry"],default="load")
    p.add_argument("--index",type=Path)
    a=p.parse_args()
    gids=["G%03d"%i for i in range(1,301)] if a.all_levels else a.ids
    jobs=[dict(level=g,profile=f,rules="full",policy=k,roster=a.roster,early_dual=a.early_dual,old_spacing=False,no_perf=a.no_perf,m10_waves=False,
        qualify=a.suite=="qualify",intentional=a.suite=="intentional",order_retry=a.suite=="order-retry",load_only=a.suite=="load") for g in gids for f in a.profiles for k in a.policies]
    index=a.index or qa.ROOT/"tmp/checks"/("m12-"+a.suite+"-"+str(time.time_ns()))/"index.json"
    index.parent.mkdir(parents=True,exist_ok=True)
    print("INDEX",index,flush=True)
    print("FOLDERS",json.dumps(run(jobs,a.chunk,index,a.spacing_probe),ensure_ascii=False),flush=True)
if __name__=="__main__":main()

