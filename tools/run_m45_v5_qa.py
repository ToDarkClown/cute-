"""Serial DOT V5 QA sessions. Each process gets its own test user, fresh directories and explicit exit check."""
from __future__ import annotations
import argparse, json, os, pathlib, shutil, sys, time
from m45_contract import FROZEN, ROOT, frozen_index
import play_m3, play_m3_batch2 as batch, run_s5_runtime as rt

BASE=ROOT/"tmp/checks/m45-v5-qa"
REPS=["Q09-A","Q13-A","Q18-A","Q25-C","Q08-A","Q30-A","Q20-A","Q21-A"]
CHALLENGE=["Q20-A","Q20-B","Q20-C","Q17-C","Q30-A"]
EXP=["Q09-A","Q12-A","Q14-C","Q21-A"]
PERF=[(s,f"pressure{n}") for s in ["Q13-A","Q18-A","Q30-A"] for n in [18,24]]
COMMON=["--m32-opt","--m32-timing","--m3-wave-floor","--scenery=B2","--seed=13402"]
def save(p,d):p.write_text(json.dumps(d,ensure_ascii=False,indent=1),encoding="utf-8")
def read(p):return json.loads(p.read_bytes())
def recipe(suite,ids):
    if suite=="growth_edges":return [(c,"growth_edges","orig",[]) for c in (ids or ["Q09-A"])]
    if suite in ("normal","qualification"):
        return [(c,"natural90" if suite=="normal" else "qualification","orig",[]) for c in ids]
    if suite=="budget":
        return [(c,"budget","orig",[]) for c in (ids or ["Q02-A","Q09-A","Q13-A","Q14-C","Q18-A","Q20-A","Q30-A"])]
    if suite=="wave":
        return [(c,"roster_full",v,[]) for c in (ids or EXP) for v in ["orig","exp"]]
    if suite=="roster":
        return [(c,"roster_full","orig",[]) for c in (ids or ["Q03-A","Q04-A","Q06-A","Q13-A","Q22-A","Q27-A","Q18-A","Q08-A"])]
    if suite=="challenge":
        return [(c,"challenge","orig",[]) for c in (ids or CHALLENGE)]
    if suite=="mechanic":
        return [(c,"outpost_audit" if c.startswith("Q25") else "q13_audit" if c.startswith("Q13") else "escort_retry" if c.startswith(("Q07","Q18")) else "roster_full","orig",["classic_dps_a","deepseek_bounce_a","claude_trap_b","boss_lane_focus"]) for c in (ids or ["Q25-C","Q13-A",*[q+"-"+a for q in ("Q07","Q18","Q08","Q30") for a in "ABC"]])]
    raise ValueError(suite)
def batch_run(spec,version,suite,extra):
    if not play_m3.idle():raise RuntimeError("Godot already running; no process started")
    basedir=BASE/(version+"-"+suite+"-"+str(time.time_ns()));basedir.mkdir(parents=True,exist_ok=False)
    idx=frozen_index(FROZEN)
    jobs=[]
    for i,(cid,mode,w,profiles) in enumerate(spec):
        dest=basedir/(str(i)+"-"+cid+"-"+w);dest.mkdir()
        src=FROZEN/idx["files"][cid];raw=read(src)
        if version=="v5":
            from m45_live_v5 import write_play_packet
            cand,eff,sha,es=write_play_packet(raw,dest,wave_variant=w)
        else:
            import hashlib
            from m45_trial_v4 import write_trial_snapshot
            cand=raw; (dest/"candidate.json").write_bytes(src.read_bytes());sha=hashlib.sha256(src.read_bytes()).hexdigest()
            es=write_trial_snapshot(raw,dest,profile="trial_v4",wave_variant=w);eff=read(dest/"effective.json")
        jobs.append(dict(tag=cid+"-"+mode+"-"+w,id=cid,qid=raw["qid"],mode=mode,profile="trial_"+version,range_mode=eff["range_mode"],wave_variant=w,with_unattended=cid==idx["briefs"][raw["qid"]]["recommended"],candidate_path=(dest/"candidate.json").as_posix(),effective_path=(dest/"effective.json").as_posix(),candidate_sha=sha,effective_sha=es,profiles=profiles))
    manifest=basedir/"manifest.json";save(manifest,{"jobs":jobs,"version":version,"suite":suite,"extra":extra})
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(basedir)
    rt.GODOT=next((str(x) for x in [rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")] if x and pathlib.Path(x).is_file()),None)
    if not rt.GODOT:raise RuntimeError("No Godot binary")
    flags=batch.FLAGSET+COMMON+(["--m45-v5"] if version=="v5" else [])+extra+["--manifest="+manifest.as_posix()]
    print("START",basedir,flush=True)
    try:rt.run("m45_batch_v4_runner",extra=flags,timeout=360)
    finally:
        if not play_m3.idle():raise RuntimeError("Engine did not exit; no further run permitted")
    d=read(basedir/"m45_batch_v4_runner.json")
    if not d["complete"] or d["failures"] or d["jobs_done"]!=len(jobs):raise RuntimeError("Incomplete batch! "+str(basedir))
    print("PASS",basedir,len(jobs),flush=True)
def main():
    a=argparse.ArgumentParser();a.add_argument("suite",choices=["growth_edges","normal","qualification","budget","wave","roster","challenge","mechanic","focus"]);a.add_argument("--version",choices=["v5","v4"],default="v5");a.add_argument("--ids",nargs="+");a.add_argument("--range",type=int,nargs=2,default=[1,30]);a.add_argument("--chunk",type=int,default=4);a.add_argument("--only-variant",choices=["orig","exp"]);a.add_argument("--branch",nargs="+",help="Natural focus profiles, e.g. healer_leaf:forward fog_runner:spread; legal card pass only");a.add_argument("--subset",choices=["food","credit","evo","full"],default="full")
    o=a.parse_args();idx=frozen_index(FROZEN)
    # Optional desktop reservation by the single QA operator between suites.
    # This only waits: never launches an engine or retries a resource error.
    control=BASE/"desktop-reservations"
    for request in sorted(control.glob("*.request.json")):
        claim=read(request)
        if claim.get("before_suite")!=o.suite or claim.get("expires",0)<time.time():continue
        base=request.name.split(".")[0];release=control/(base+".release");ready=control/(base+".ready")
        if release.exists():continue
        ready.write_text("Program waiting BEFORE opening any engine",encoding="utf8")
        while not release.exists():
            if time.time()>claim["expires"]:raise RuntimeError("Operator reservation timed out without release; no new engine")
            time.sleep(1)
        if not play_m3.idle():raise RuntimeError("Godot still active after operator released desktop")

    ids=o.ids or ([k for k in sorted(idx["files"]) if o.range[0]<=int(k[1:3])<=o.range[1]] if o.suite in ("normal","qualification") else [])
    specs=([(c,"focus_branch","orig",o.branch) for c in ids] if o.suite=="focus" and ids and o.branch else recipe(o.suite,ids));extra={"credit":["--v5-fullrate-harvest-credit"],"food":["--v5-food-only"],"evo":["--v5-food-evolution"],"full":[]}[o.subset]
    if o.only_variant:specs=[z for z in specs if z[2]==o.only_variant]
    for i in range(0,len(specs),o.chunk):batch_run(specs[i:i+o.chunk],o.version,o.suite,extra)
if __name__=="__main__":main()
