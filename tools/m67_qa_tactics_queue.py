"""Optional, owned, fixed-command tactics at the next real engine boundary (not routine scores)."""
from pathlib import Path
import sys,subprocess,json,time,re,os
from m67_qa_build import ROOT
from play_m3 import idle
def run_ready(generic_limit=4):
    if type(generic_limit) is not int or not 0<=generic_limit<=300:raise ValueError("Unbounded candidate dispatch not allowed")
    q=ROOT/"tmp/checks/m67-qa"
    todo=q/"request-native-smoke.json"
    if todo.is_file() and not todo.with_suffix(".result.json").is_file():
        requests=json.loads(todo.read_bytes());out=todo.with_suffix(".result.json");data={"state":"started","receipts":[]}
        def record():out.write_text(json.dumps(data,ensure_ascii=False,indent=1),"utf8")
        record()
        for g,check in requests["items"]:
            if (g,check) not in [("G143","pressure18"),("G001","tour")]:raise ValueError("unrecognized specific safe smoke")
            if not idle():raise RuntimeError("Another Godot is present at smoke boundary")
            env=dict(os.environ)
            for k in ("M67_FLOWER_BATCH","M67_FLOWER_COMPARE","M67_FLOWER_EXTRA_SIZE","M67_LAYER_DIAG","M45_PRESSURE_PROFILE","M45_CACHE_ROAD"):env.pop(k,None)
            before=set(q.parent.glob("m67-"+g+"-*"));log=q/("native-current-"+g+"-"+check+".log")
            with log.open("wb") as fp:r=subprocess.run([sys.executable,"-B","-X","utf8","tools/run_m67_window_qa.py",g,check],env=env,cwd=ROOT,stdout=fp,stderr=subprocess.STDOUT,timeout=240)
            if not idle():raise RuntimeError("Godot stayed after native current smoke")
            after=set(q.parent.glob("m67-"+g+"-*"))-before;d,=after;
            v=json.loads((d/"m67_play.json").read_bytes()) if (d/"m67_play.json").is_file() else {};pres=v.get("ready",{}).get("pressure",{})
            accepted=not r.returncode and v.get("complete") and not v.get("failures") and (check!="pressure18" or (pres.get("flower_batch_active") and pres.get("both_gate_states_with_live_enemies") and pres.get("measure_evolution_telemetry")==False))
            data["receipts"].append({"level":g,"check":check,"pass":bool(accepted),"failures":v.get("failures"),"requested":pres.get("flower_batch_requested"),"active":pres.get("flower_batch_active"),"proof":d.relative_to(ROOT).as_posix()});record()
            txt=log.read_text("utf8",errors="ignore")
            if "TimeoutExpired" in txt or "Godot still present" in txt:raise RuntimeError("Safety stop in native current")
        data["state"]="complete";record()
    # Separate real-engine examples from different visually important zones.
    # One short native window per boundary; no concurrent Godot.
    region_plan=q/"request-region-windows.json"
    if region_plan.exists():
        for stage,view in json.loads(region_plan.read_bytes())["items"]:
            allowed={("G020","world"),("G025","world"),("G037","world"),("G201","tour")}
            if (stage,view) not in allowed:raise ValueError("not a configured short native sample")
            revision="-r2" if stage=="G025" and (q/"request-g025-avoid-toast.confirmed").is_file() else ""
            mark=q/(f"region-{stage}-{view}"+revision+".json");log=mark.with_suffix(".log")
            if mark.exists():continue
            if not idle():raise RuntimeError("another Godot at regional screen boundary")
            mark.write_text(json.dumps({"state":"started"}),"utf8")
            before=set(q.parent.glob("m67-"+stage+"-*"))
            with log.open("wb") as f:rc=subprocess.call([sys.executable,"-B","-X","utf8","tools/run_m67_window_qa.py",stage,view,"--profile","C"],cwd=ROOT,stdout=f,stderr=subprocess.STDOUT)
            txt=log.read_text("utf8",errors="ignore")
            dirs=sorted(set(q.parent.glob("m67-"+stage+"-*"))-before)
            stamp={};evidence=None
            if len(dirs)==1:
                evidence=dirs[0].relative_to(ROOT).as_posix();proof=dirs[0]/"native-build.json"
                if proof.exists():stamp=json.loads(proof.read_bytes())
            if not idle() or "TimeoutExpired" in txt or "Godot still" in txt or "did not exit" in txt:raise RuntimeError("native region safety stop")
            mark.write_text(json.dumps({"state":"complete" if rc==0 and stamp.get("complete") and stamp.get("model_source_same") else "failed retained","level":stage,"check":view,"code":rc,"dir":evidence,"screens":stamp.get("screens",[])},indent=1),"utf8")
            break
    # Only run terminal-order reconstruction for a real already-observed
    # failed_harvest cursor. Do not re-test all profiles indiscriminately.
    from m67_order_witness import dispatch_pending
    dispatch_pending(q)
    sentinel=q/"request-threeband-samples.json";runmark=q/"threeband-samples.started"
    if sentinel.is_file() and not runmark.is_file():
        runmark.write_text("subsample only; remaining 300-A/D after whole C campaign","utf8")
        levels=json.loads(sentinel.read_bytes())["stages"]
        if any(not re.fullmatch("G[0-9]{3}",item) for item in levels) or len(levels)>4:raise ValueError("Invalid small growth sample")
        if not idle():raise RuntimeError("Godot active before growth example")
        fn=q/"threeband-samples.log"
        with fn.open("wb") as fw:rc=subprocess.run([sys.executable,"-B","-X","utf8","tools/run_m67_qa.py","--ids",*levels,"--profiles","A","D","--suite","combat","--chunk","2"],cwd=ROOT,stdout=fw,stderr=subprocess.STDOUT).returncode
        if rc or not idle():raise RuntimeError("Growth example stopped; inspect "+str(fn))
        (q/"threeband-samples.finished").write_text("Completed separate real growth sample","utf8")
    for reward_name,cmd in [('request-reward-follow','run_m67_reward_follow.py'),('request-order-follow','run_m67_order_follow.py'),('request-order-follow-r2','run_m67_order_follow.py'),('request-order-follow-r3','run_m67_order_follow.py'),('request-boss-notice-window','test_m67_boss_notice.py'),('request-boss-notice-window-r2','test_m67_boss_notice.py'),('request-g035-order-resource','run_m67_order_counterstrategy.py'),('request-g035-stall-window','test_m67_order_stall_window.py'),('request-g035-stall-window-r2','test_m67_order_stall_window.py')]:
        bonus=q/(reward_name+".json");result=bonus.with_suffix(".result.json")
        if bonus.is_file() and not result.exists():
            if not idle():raise RuntimeError("Another Godot is active at reward proof boundary")
            result.write_text(json.dumps({"state":"started"}),"utf8")
            log=bonus.with_suffix(".log")
            with log.open("wb") as f:code=subprocess.call([sys.executable,"-B","-X","utf8","tools/"+cmd],cwd=ROOT,stdout=f,stderr=subprocess.STDOUT)
            txt=log.read_text("utf8",errors="ignore")
            if not idle() or "TimeoutExpired" in txt or "Godot still" in txt:raise RuntimeError("Safety stop after reward proof")
            result.write_text(json.dumps({"state":"completed" if not code else "retained failed proof","exit":code,"log":log.relative_to(ROOT).as_posix()}),"utf8")
    # Bounded natural support companion experiments. One requested map per
    # boundary, independent of ordinary C and of controlled trigger checks.
    for gid in ("G227","G291"):
        marker=q/("request-natural-support-"+gid+".json")
        receipt=marker.with_suffix(".result.json")
        if not marker.is_file() or receipt.exists():continue
        if not idle():raise RuntimeError("Another Godot running before natural support")
        receipt.write_text(json.dumps({"state":"started","gid":gid}),"utf8")
        log=marker.with_suffix(".log")
        with log.open("wb") as f:
            code=subprocess.call([sys.executable,"-B","-X","utf8","tools/run_m67_support_counterstrategy.py",gid],cwd=ROOT,stdout=f,stderr=subprocess.STDOUT)
        txt=log.read_text("utf8",errors="ignore")
        if not idle() or "TimeoutExpired" in txt or "Godot still present" in txt or "did not exit" in txt:raise RuntimeError("Safety stop at natural support sample")
        receipt.write_text(json.dumps({"state":"completed" if not code else "failed retained","exit":code,"gid":gid,"scope":"natural-C-targeted-support","log":log.relative_to(ROOT).as_posix()}),"utf8")
        break
    # Signed C-only counterraid counterexample: capture normal-grain outcomes and true raid-branch spawn deltas.
    # Restricted to the two levels previously missing a verified win; never synthesize results.
    for g in ("G086","G104"):
        mark=q/f"request-raid-proof-{g}.json";result=mark.with_suffix(".result.json")
        if not mark.is_file() or result.exists():continue
        if not idle():raise RuntimeError("another Godot before counterraid independent probe")
        from m67_effective import load as load_raid
        cp,ep=load_raid(g,"C");spec=json.loads(mark.read_bytes())
        if spec.get("candidate_id")!=cp["candidate_id"] or spec.get("effective_id")!=ep["effective_id"]:continue
        result.write_text(json.dumps({"state":"started","gid":g}),"utf8");log=mark.with_suffix(".log")
        with log.open("wb") as out:
            rc=subprocess.call([sys.executable,"-B","-X","utf8","tools/run_m67_raid_counterstrategy.py",g],cwd=ROOT,stdout=out,stderr=subprocess.STDOUT)
        txt=log.read_text("utf8",errors="replace")
        if not idle() or any(s in txt for s in ("TimeoutExpired","did not exit","still present")):raise RuntimeError("Godot safety stop after actual raid")
        result.write_text(json.dumps({"state":"completed" if not rc else "failed retained","gid":g,"exit":rc,"log":log.relative_to(ROOT).as_posix()}),"utf8")
        break
    # Explicit versions made from a real failed map; only run once per named
    # immutable plan. Replays never touch the normal-C reference scores.
    fixed_done=0
    focused=("G044","G048","G082")
    def fixed_order(path):
        g=path.name[14:18]
        return (focused.index(g) if g in focused else len(focused),path.name)
    for req in sorted(q.glob("request-fixed-G[0-9][0-9][0-9]-v[1-9]*.json"),key=fixed_order):
        m=re.fullmatch(r"request-fixed-(G[0-9]{3})-v([1-9][0-9]*)\.json",req.name)
        if not m:continue
        gid,ver=m.groups();rec=req.with_suffix(".result.json")
        if rec.exists():continue
        src=ROOT/"tools/m67_tactical_plans"/(gid+"-v"+ver+".json")
        if not src.is_file():continue
        import hashlib
        meta=json.loads(req.read_bytes())
        if meta["sha"]!=hashlib.sha256(src.read_bytes()).hexdigest():continue
        if meta.get("skip_if_signed_win") is True:
            from m67_review_receipts import specialized_current
            previous=[r for r in specialized_current(gid)["challenge"] if r.get("outcome")=="victory" and not r.get("gate_failures")]
            if previous:
                rec.write_text(json.dumps({"state":"not run: existing same-profile signed normal-budget win","gid":gid,"version":ver,"strategy":previous[0].get("profile")}),"utf8")
                continue
        if not idle():raise RuntimeError("Another Godot at fixed tactical boundary")
        rec.write_text(json.dumps({"state":"started","gid":gid,"version":ver}),"utf8")
        log=req.with_suffix(".log")
        with log.open("wb") as f:code=subprocess.call([sys.executable,"-B","-X","utf8","tools/run_m67_fixed_counterstrategy.py",gid,"--version",ver],cwd=ROOT,stdout=f,stderr=subprocess.STDOUT)
        txt=log.read_text("utf8",errors="ignore")
        if not idle() or "TimeoutExpired" in txt or "Godot still present" in txt or "did not exit" in txt:raise RuntimeError("Safety stop in fixed C")
        rec.write_text(json.dumps({"state":"complete" if not code else "failed retained","gid":gid,"version":ver,"exit":code,"log":log.relative_to(ROOT).as_posix()}),"utf8")
        fixed_done+=1
        if fixed_done>=3:break
    for item in sorted(q.glob("request-refrozen-G[0-9][0-9][0-9].json")):
        plan=json.loads(item.read_bytes());g=plan["gid"];marker=item.with_suffix(".done")
        if marker.exists():continue
        from m67_effective import load
        c,_=load(g,"C")
        if not re.fullmatch(r"G[0-9]{3}",g) or c["candidate_id"]!=plan["candidate_id"]:continue
        if not idle():raise RuntimeError("Godot active before re-frozen stage check")
        marker.write_text("started","utf8")
        with item.with_suffix(".log").open("wb") as fw:rc=subprocess.run([sys.executable,"-B","-X","utf8","tools/run_m67_qa.py","--ids",g,"--profiles","C","A","D","--suite","all","--chunk","2"],cwd=ROOT,stdout=fw,stderr=subprocess.STDOUT).returncode
        if rc or not idle():raise RuntimeError("Re-frozen qualification or natural battle stopped")
        marker.write_text("complete","utf8")
    generic_count=0
    for req in sorted(q.glob("request-tactical-G[0-9][0-9][0-9]-*.json")):
        j=json.loads(req.read_bytes());g=j["gid"]
        if not re.fullmatch(r"G\d{3}",g) or not 1<=int(g[1:])<=300:raise ValueError("Unknown local map")
        marker=req.with_suffix(".result.json")
        if marker.exists() or not j.get("authorized") or req.name.endswith(".result.json"):continue
        group=j.get("group","initial");opts=[] if group in ("initial","boss","generic") else ["--group","protected"] if group=="protected" else None
        if opts is None:raise ValueError("Unknown specialist group")
        if group=="generic":
            from m67_effective import load as load_generic
            from m67_review_receipts import specialized_current
            c,e=load_generic(g,"C")
            if j.get('candidate_id')!=c['candidate_id'] or j.get('effective_id')!=e['effective_id']:continue
            if any(z.get('outcome')=='victory' and not z.get('gate_failures') for z in specialized_current(g)['challenge']):continue
            # Backfill a finite set of ordinary hard cases at this boundary. Whole
            # map survey remains ahead of indefinite attempts on one difficult map.
            if generic_count>=generic_limit:continue
            generic_count+=1
        if not idle():raise RuntimeError("A Godot instance is active")
        log=req.with_suffix(".log")
        def emit(s):marker.write_text(json.dumps(s,ensure_ascii=False,indent=1),"utf8")
        emit({"gid":g,"state":"started"})
        with log.open("wb") as f:r=subprocess.run([sys.executable,"-B","-X","utf8",("tools/run_m67_boss_counterstrategy.py" if group=="boss" else "tools/run_m67_generic_counterstrategy.py" if group=="generic" else "tools/run_m67_counterstrategy.py"),g,*opts],cwd=ROOT,stdout=f,stderr=subprocess.STDOUT,timeout=225)
        if not idle():raise RuntimeError("Godot remained after real C attempt")
        txt=log.read_text("utf8",errors="ignore");emit({"gid":g,"state":"completed" if not r.returncode else "failed fixture/retained","code":r.returncode,"log":log.relative_to(ROOT).as_posix()})
        if "TimeoutExpired" in txt or "Godot still present" in txt:raise RuntimeError("Safety stop in supplementary C")