"""Run real M67 A/C/D model/qualification jobs. Fresh four isolated directories per Godot process. No concurrent engines."""
from __future__ import annotations
import argparse, hashlib, json, os, time, shutil
from pathlib import Path
from m67_effective import ROOT,FROZEN,load,write_packet
from m45_contract import canonical,digest
from check_assets import engine_errors
from m67_qa_build import model_build
import run_s5_runtime as rt
import play_m3
import play_m3_batch2 as batch

BASE=ROOT/"tmp/checks/m67-qa"
FLAGS=batch.FLAGSET+["--m67","--m45-v5","--m32-opt","--m32-timing","--m3-wave-floor","--scenery=B2","--seed=13402"]
def read(p):return json.loads(Path(p).read_bytes())
def write(p,v):Path(p).write_text(json.dumps(v,ensure_ascii=False,indent=1),encoding="utf8")
def stamp(gid,profile,c,e):
    g=e["m67"];plan=g.get("growth_plan",{})
    return {"level":gid,"growth_profile":profile,"growth_id":plan.get("growth_id",g["growth_hash"]),"growth_hash":g["growth_hash"],
      "candidate_id":c["candidate_id"],"effective_id":e["effective_id"],
      "rules_sha":digest({"base":e["rules_sha256"],"v4":e["v4_rules_sha256"],"v5":e["trial_v5"]["source_sha256"],"m67":g["runtime_rules_sha256"]}),
      "waves_sha":digest(e["native"]["wave_spawns"])}
def good_reports():
    for p in sorted(BASE.glob("batch-*/m67_qa_runner.json"),key=lambda f:f.stat().st_mtime):
        try:
            d=read(p);log=p.with_suffix(".engine.log")
            if not d.get("complete") or d.get("failures") or not log.is_file() or engine_errors(log.read_text("utf8"))[0]:continue
            if d["jobs_done"]!=d["jobs_total"]:continue
            yield p,d
        except (OSError,KeyError,ValueError):continue
def receipt_index():
    records={}
    build=model_build()
    for f,d in good_reports():
        side=f.parent/"model-build.json"
        if not side.is_file():continue
        proof=read(side)
        if proof.get("start")!=build or proof.get("finish")!=build:continue
        for e in d["results"]:
            from m67_sluice_qa import valid_projection
            e=valid_projection(f.parent,e)
            if not e.get("technical_pass") or not e.get("loaded"):continue
            k=(e["level"],e["growth_profile"],e["effective_id"])
            records.setdefault(k,[]).append((f,e))
    return records

def make_batch(spec,*,qualify,combat,intentional):
    if not play_m3.idle():raise RuntimeError("Godot already active; do not retry or start another")
    d=BASE/("batch-"+str(time.time_ns()));d.mkdir(parents=True)
    jobs=[]
    for i,task in enumerate(spec):
        gid,p=task[:2]
        qflag,bflag,iflag=task[2:] if len(task)>2 else (qualify and p=='C',combat,intentional and p=='C')
        dest=d/("%02d-%s-%s"%(i,gid,p));dest.mkdir()
        c,e,cs,es=write_packet(gid,dest,p)
        ident=stamp(gid,p,c,e)
        jobs.append({**ident,"tag":gid+"-"+p,"candidate_path":str(dest/"candidate.json").replace(chr(92),"/"),"effective_path":str(dest/"effective.json").replace(chr(92),"/"),"candidate_sha":cs,"effective_sha":es,
                    "qualify":qflag,"combat":bflag,"intentional":iflag})
    initial=model_build();side=d/"model-build.json"
    write(side,{"start":initial,"finish":None})
    manifest=d/"manifest.json";write(manifest,{"schema":"m67.qa-manifest/1","jobs":jobs,"flags":FLAGS,"model_build":initial})
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    rt.GODOT=next((str(x) for x in (rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not rt.GODOT:raise RuntimeError("Godot unavailable")
    print("START",d.name,[(j["level"],j["growth_profile"]) for j in jobs],flush=True)
    try:rt.run("m67_qa_runner",extra=FLAGS+["--manifest="+manifest.as_posix()],timeout=420)
    finally:
        final=model_build();write(side,{"start":initial,"finish":final})
        if not play_m3.idle():raise RuntimeError("Godot still present; no more jobs")
        if initial!=final:raise RuntimeError("Model/test source changed while the engine was active; receipt is historical, explicit rerun required.")
    result=read(d/"m67_qa_runner.json")
    if not result["complete"] or result["failures"] or result["jobs_done"]!=len(jobs):
        raise RuntimeError("Unfinished batch, original evidence retained: "+d.as_posix())
    for job,e in zip(jobs,result["results"],strict=True):
        for k in ("level","candidate_id","effective_id","growth_id","rules_sha","waves_sha"):
            if job[k]!=e[k]:raise RuntimeError("receipt identity disagreement "+job["tag"])
        runs=e.get("runs",[])
        print("RESULT",e["tag"],"load",e.get("loaded",False),"gate fails",e.get("gate_failures",[]),"outcomes",[(r.get("profile"),r.get("outcome"),r.get("hp")) for r in runs],flush=True)
    return d
def main():
    p=argparse.ArgumentParser();p.add_argument("--range",type=int,nargs=2,default=[1,300]);p.add_argument("--ids",nargs="+")
    p.add_argument("--profiles",nargs="+",default=["C","A","D"],choices=["A","C","D"])
    p.add_argument("--suite",choices=["all","combat","qualify","load","mechanic"],default="all")
    p.add_argument("--chunk",type=int,default=6);p.add_argument("--resume",action="store_true")
    a=p.parse_args();BASE.mkdir(parents=True,exist_ok=True)
    target=a.ids or ["G%03d"%i for i in range(a.range[0],a.range[1]+1)]
    if not 1<=a.chunk<=12:raise ValueError("bounded batches: choose 1..12")
    if any(not x.startswith("G") or len(x)!=4 or not x[1:].isdigit() or not 1<=int(x[1:])<=300 for x in target):raise ValueError("invalid G number")
    qual=a.suite in ("all","qualify");combat=a.suite in ("all","combat");intent=a.suite=="mechanic"
    if (qual or intent) and "C" not in a.profiles:raise ValueError("qualify/mechanic use normal growth C")
    if a.resume:
        from m67_sluice_qa import backfill
        backfill()
    prior=receipt_index() if a.resume else {}
    todo=[]
    for gid in target:
        for profile in a.profiles:
            if (a.suite in ("qualify","mechanic")) and profile!="C":continue
            c,e=load(gid,profile);si=stamp(gid,profile,c,e)
            ref=prior.get((gid,profile,si["effective_id"]))
            valid=[r for _,r in (ref or []) if all(r.get(k)==si[k] for k in ("level","growth_profile","growth_id","candidate_id","effective_id","rules_sha","waves_sha"))]
            qflag=qual and profile=="C" and not any("qualification" in r for r in valid)
            bflag=combat and not any("runs" in r for r in valid)
            iflag=intent and profile=="C" and not any("intentional" in r for r in valid)
            if valid and not any((qflag,bflag,iflag)):continue
            todo.append((gid,profile,qflag,bflag,iflag))
    for i in range(0,len(todo),a.chunk):
        if (BASE/"pause-after-batch.flag").is_file():
            print("PAUSED before next Godot launch; all existing receipts preserved.",flush=True);return
        folder=make_batch(todo[i:i+a.chunk],qualify=qual,combat=combat,intentional=intent)
        if a.resume and combat and "C" in a.profiles:
            from m67_qa_recovery import from_batch
            from_batch(folder)
    if a.resume:
        checkpoint_name=None
        if not a.ids and a.range[-1]==300:checkpoint_name=a.suite+"-"+"/".join(a.profiles)+" whole sweep"
        elif not a.ids and a.suite=="combat" and a.range[-1] in (90,150,210,270):
            checkpoint_name=a.suite+"-"+"/".join(a.profiles)+" through G%03d"%a.range[-1]
        if a.suite=="mechanic" and a.profiles==["C"] and a.ids and len(a.ids)>=7:
            # Last safe boundary: finish previously requested but not yet run
            # independent C attempts, never rerun completed or failed fixtures.
            from m67_qa_tactics_queue import run_ready
            run_ready(generic_limit=300)
            checkpoint_name="full campaign and intentional-failure sweeps"
        if checkpoint_name:
            from m67_qa_checkpoint import checkpoint
            checkpoint(checkpoint_name)
    print("DONE",len(todo),flush=True)
if __name__=="__main__":main()
