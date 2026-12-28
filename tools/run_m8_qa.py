"""M8 signed serial native comparison. No formal data/save or historical receipt writes."""
import argparse, os, time, shutil, json
from pathlib import Path
import run_m67_qa as qa
import m8_effective
from m67_qa_build import model_build

ROOT=qa.ROOT
def run(jobs, chunk=3):
    if not qa.play_m3.idle(): raise RuntimeError("Godot already active; do not start another")
    folders=[]
    for off in range(0,len(jobs),chunk):
        if not qa.play_m3.idle(): raise RuntimeError("Godot already active; do not start another")
        d=qa.BASE/("m8-batch-"+str(time.time_ns()));d.mkdir(parents=True)
        specs=[]
        for i,j in enumerate(jobs[off:off+chunk]):
            dest=d/("%02d-%s-%s"%(i,j["level"],j["rules"]));dest.mkdir()
            c,e,cs,es=m8_effective.write_packet(j["level"],dest,j["profile"],rules=j["rules"],fx=False,mat_limit=j["mat_limit"])
            stamp=qa.stamp(j["level"],j["profile"],c,e)
            specs.append({**stamp,**j,"tag":"%s-%s-%s-%s"%(j["level"],j["profile"],j["rules"],j["policy"]),
                "candidate_path":(dest/"candidate.json").as_posix(),"effective_path":(dest/"effective.json").as_posix(),"candidate_sha":cs,"effective_sha":es})
        start=model_build("tests/m8_qa_runner.gd")
        m=d/"manifest.json";qa.write(m,{"schema":"m8.qa-manifest/1","jobs":specs,"model_build":start})
        side=d/"model-build.json";qa.write(side,{"start":start,"finish":None})
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
        qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
        if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
        print("START",d,[j["tag"] for j in specs],flush=True)
        try: qa.rt.run("m8_qa_runner",extra=qa.FLAGS+["--m8","--manifest="+m.as_posix()],timeout=420)
        finally:
            finish=model_build("tests/m8_qa_runner.gd");qa.write(side,{"start":start,"finish":finish})
            if not qa.play_m3.idle():raise RuntimeError("Godot did not exit")
            if start!=finish:raise RuntimeError("Model changed during run; retain as historical evidence, do not count")
        r=qa.read(d/"m8_qa_runner.json")
        if not r["complete"] or r["jobs_done"]!=len(specs):raise RuntimeError("Incomplete receipt")
        for j,e in zip(specs,r["results"],strict=True):
            if any(j[k]!=e[k] for k in ("candidate_id","effective_id","growth_id","waves_sha","rules","profile","policy")):
                raise RuntimeError("mismatched receipt identity")
            print("RESULT",j["tag"],"gate_failures",e["gate_failures"],"outcome",e.get("result",{}).get("outcome"),"hp",e.get("result",{}).get("hp"),"E2",e.get("result",{}).get("e2_first_wave"),flush=True)
        folders.append(d.as_posix())
    return folders

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--ids",nargs="+",default=["G143","G260","G291"]);p.add_argument("--all-levels",action="store_true")
    p.add_argument("--profiles",nargs="+",choices=["A","C","D"],default=["C"])
    p.add_argument("--rules",nargs="+",choices=["legacy","cards-only","skills-only","full"],default=["legacy","cards-only","skills-only","full"])
    p.add_argument("--policies",nargs="+",choices=["hybrid","early","army","reserve"],default=["early"])
    p.add_argument("--roster",choices=["reference","fire_rain","support","sniper"],default="reference")
    p.add_argument("--mat-limit",type=int,choices=[1,2],default=2)
    p.add_argument("--chunk",type=int,choices=range(1,13),default=2)
    p.add_argument("--qualify",action="store_true");p.add_argument("--load-only",action="store_true")
    p.add_argument("--intentional",action="store_true")
    a=p.parse_args()
    gids=["G%03d"%i for i in range(1,301)] if a.all_levels else a.ids
    jobs=[dict(level=g,profile=f,rules=r,policy=k,roster=a.roster,mat_limit=a.mat_limit,qualify=a.qualify,intentional=a.intentional,load_only=a.load_only) for g in gids for f in a.profiles for r in a.rules for k in a.policies]
    print("FOLDERS",json.dumps(run(jobs,a.chunk),ensure_ascii=False),flush=True)
if __name__=="__main__":main()

