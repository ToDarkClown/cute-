"""Compact index of completed, engine-error-free, manifest-linked M67 test runs.
No engine execution. Read only: every displayed entry carries its original proof."""
from collections import defaultdict
from functools import lru_cache
import json,re
from hashlib import sha256
from pathlib import Path
from m45_contract import ROOT,digest
from check_assets import engine_errors
from m67_sluice_qa import valid_projection,PROBE
from m67_qa_build import model_build
BASE=ROOT/"tmp/checks/m67-qa"
KEYS=("level","candidate_id","effective_id","growth_id","growth_profile","rules_sha","waves_sha")
def load(path):return json.loads(Path(path).read_bytes())
@lru_cache(maxsize=1000)
def read_batch(p,times):
    p=Path(p); log=p.with_suffix(".engine.log"); manifest=p.parent/"manifest.json"
    try:
        if not manifest.is_file() or not log.is_file() or engine_errors(log.read_text("utf8"))[0]:return {}
        data=load(p); man=load(manifest)
        if not data.get("complete") or data.get("failures") or len(data["results"])!=data["jobs_done"] or data["jobs_done"]!=len(man["jobs"]) or data["jobs_total"]!=data["jobs_done"]:return {}
        side=p.parent/"model-build.json"
        flag=load(side) if side.exists() else {}
        build=flag.get("start",{})
        whole=bool(build and build==flag.get("finish") and build==man.get("model_build"))
        out={}
        for e,j in zip(data["results"],man["jobs"],strict=True):
            if not e.get("loaded") or any(e.get(k)!=j.get(k) or not j.get(k) for k in KEYS) or not j.get("growth_hash"):continue
            stamp={k:e[k] for k in KEYS}; stamp.update(proof=p.relative_to(ROOT).as_posix(),growth_hash=j["growth_hash"],build_closed=whole,build_sha=build.get("sha256") if build else None)
            row=out.setdefault(e["level"],defaultdict(list))
            row["engine_load"].append({**stamp,"technical_pass":e.get("technical_pass",False),"failures":e.get("gate_failures",[]),"wave_count":e.get("native_wave_count"),"source_level":e.get("source_level"),"layout_id":e.get("layout_id")})
            # Projection only resolves the precise native qualification error.
            # It cannot turn a genuine defeat into a victory, even when replay
            # proved the final wave recoverable.
            try:q=valid_projection(p.parent,e)
            except (KeyError,ValueError,TypeError,OSError):q=e
            originals=e.get("runs",[]);effective_runs=q.get("runs",originals)
            if len(originals)!=len(effective_runs) or any((a.get("profile"),a.get("outcome"))!=(b.get("profile"),b.get("outcome")) for a,b in zip(originals,effective_runs)):q=e;effective_runs=originals
            if "qualification" in e or "order_retry_resolution" in q:
                receipt={**stamp,"assertions":e["assertion_count"],"technical_pass":q["technical_pass"],"failures":q["gate_failures"],"native_wave_count":e["native_wave_count"]}
                if "qualification_resolution" in q or "order_retry_resolution" in q:
                    receipt["original_technical_pass"]=e["technical_pass"]
                    receipt["original_gate_failures"]=e["gate_failures"]
                    receipt["qualification_resolution"]={**q.get("qualification_resolution",{}),**({"order_retry_resolution":q["order_retry_resolution"]} if "order_retry_resolution" in q else {})}
                row["qualification"].append(receipt)
            for run,original in zip(effective_runs,originals,strict=True):
                role=run.get("category")
                result={"outcome":run.get("outcome"),"strategy":run.get("profile"),"category":"routine" if role=="normal-grain-model" and e["growth_profile"]=="C" else "growth" if role=="normal-grain-model" else "challenge" if role=="challenge-grain-model" else "unclassified",
                        "source_category":role,"gate_failures":run.get("gate_failures"),"hp":run.get("hp"),"waves_cleared":run.get("waves_cleared"),"opening":run.get("opening"),"food_end":run.get("food_end"),"leaks":run.get("leaks_total"),"objective":run.get("special_goal"),"failure_reason":run.get("reason",run.get("failure_reason")),"last_wave":run.get("waves",[])[-1:] if run.get("outcome")=="defeat" else [],"e1_count":run.get("e1_count"),"e2_count":run.get("e2_count")}
                if run.get("gate_failures")!=original.get("gate_failures"):
                    result["original_gate_failures"]=original.get("gate_failures")
                    result["order_retry_resolution"]=q.get("order_retry_resolution")
                if run.get("evolution_contributions"):
                    ec=run["evolution_contributions"]
                    result["evolution"]={"schema":ec.get("schema"),"scope":ec.get("scope"),"effects":ec.get("effects"),"witnesses":len(ec.get("witnesses",[])),"by_wave_count":len(ec.get("by_wave",{}))}
                row["model"].append({**stamp,**result})
            if e.get("intentional"):
                vals=e["intentional"] if isinstance(e["intentional"],list) else [e["intentional"]]
                for v in vals:row["intentional"].append({**stamp,**v} if isinstance(v,dict) else {**stamp,"summary":v})
        return out
    except (KeyError,ValueError,OSError,TypeError):return {}
@lru_cache(maxsize=128)
def read_native(p,times):
    p=Path(p); folder=p.parent
    try:
        d=load(p);rd=d["ready"];eff=load(folder/"effective.json");c=load(folder/"candidate.json");meta=eff["m67"]
        if not d.get("complete") or rd["candidate_id"]!=c["candidate_id"] or rd["effective_id"]!=eff["effective_id"] or rd["growth_hash"]!=meta["growth_hash"]:return {}
        if digest(c)!=eff["source_candidate_digest"] or digest({k:v for k,v in eff.items() if k!="effective_id"})!=eff["effective_id"]:return {}
        # A model-only --build writes the same JSON, but cannot count as native window.
        shots=sorted(f.relative_to(ROOT).as_posix() for f in folder.glob("*.png") if f.is_file() and f.stat().st_size>64)
        if not shots:return {}
        side=folder/"model-build.json";b=load(side) if side.is_file() else {}
        start=b.get("start");build=bool(start and start==b.get("finish"))
        pressure=rd.get("pressure");kind="pressure" if pressure else "native"
        stamp={"level":rd["id"],"candidate_id":c["candidate_id"],"effective_id":eff["effective_id"],"growth_profile":meta["growth_profile"],"growth_hash":meta["growth_hash"],
               "rules_sha":digest({"base":eff["rules_sha256"],"v4":eff["v4_rules_sha256"],"v5":eff["trial_v5"]["source_sha256"],"m67":meta["runtime_rules_sha256"]}),
               "waves_sha":digest(eff["native"]["wave_spawns"]),"build_closed":build,"build_sha":start.get("sha256") if start else None,
               "proof":p.relative_to(ROOT).as_posix(),"screenshots":shots,"failures":d["failures"],"step_count":len(d["steps"]),"acceptance_pass":not bool(d["failures"])}
        probe_table={"world":"m3c_world_probe","guard-size":"m45_v5_guard_size_probe","tour":"m67_ui_tour","pressure18":"m45_pressure_probe","pressure24":"m45_pressure_probe","teaching":"m67_guide_probe"}
        nb=folder/"native-build.json";n=load(nb) if nb.is_file() else {};typ=n.get("check");extra=["tests/m67_play.gd","tests/"+probe_table[typ]+".gd"] if typ in probe_table else []
        core=all(stamp.get(k)==n.get(k) for k in ("level","candidate_id","effective_id","growth_hash","growth_profile","rules_sha","waves_sha"))
        stamp.update(probe_match=bool(core and extra and n.get("probes")==extra and n.get("start") and n.get("start")==n.get("finish") and n.get("model_source_same")),probe_sha=(n.get("start") or {}).get("sha256"),probe_paths=extra,check=typ,return_code=n.get("code"),runner_complete=n.get("complete"))
        if pressure:stamp["performance"]={k:pressure[k] for k in ("guards","alive_min","p95_ms","advancing_p95_ms","threshold_ms","within_threshold","renderer","wave","spawns") if k in pressure}
        return {kind:[stamp]}
    except (KeyError,ValueError,TypeError,OSError):return {}
# Supplemental strategies have their own independent source files. Never
# combine an earlier fixture's results with a newer strategy or routine runs.
SPECIALIZED_SOURCES={
    "m67_counterstrategy":("game/tests/m67_counterstrategy.gd","tools/run_m67_counterstrategy.py"),
    "m67_boss_counterstrategy":("game/tests/m67_boss_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_boss_counterstrategy.py"),
    "m67_generic_counterstrategy":("game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_generic_counterstrategy.py"),
    "m67_support_counterstrategy":("game/tests/m67_support_counterstrategy.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_support_counterstrategy.py"),
    "m67_order_counterstrategy":("game/tests/m67_order_counterstrategy.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_order_counterstrategy.py"),
    "m67_authored_order_recovery":("game/tests/m67_authored_order_recovery.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_authored_order_recovery.py"),
    "m67_raid_counterstrategy":("game/tests/m67_raid_counterstrategy.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_raid_counterstrategy.py"),
    "m67_fixed_counterstrategy":("game/tests/m67_fixed_counterstrategy.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_fixed_counterstrategy.py"),
}
def supplement_hashes(paths):
    fixed=SPECIALIZED_SOURCES["m67_fixed_counterstrategy"]
    paths=tuple(paths)
    if paths[:4]==fixed:
        if len(paths)!=5 or not re.fullmatch(r"tools/m67_tactical_plans/G(?:00[1-9]|0[1-9]\d|[12]\d\d|300)-v[1-9]\d*\.json",paths[4]):return []
        p=ROOT/paths[4]
        if p.is_symlink() or p.resolve().parent!=(ROOT/"tools/m67_tactical_plans").resolve():return []
    elif paths not in (v for k,v in SPECIALIZED_SOURCES.items() if k!="m67_fixed_counterstrategy"):return []
    try:return [sha256((ROOT/p).read_bytes()).hexdigest() for p in paths]
    except OSError:return []
@lru_cache(maxsize=128)
def read_specialized(p,times):
    p=Path(p);folder=p.parent
    try:
        d=load(p);ident=load(folder/"identity.json");build=load(folder/"model-build.json")
        files=SPECIALIZED_SOURCES[p.stem]
        log=p.with_suffix(".engine.log")
        authored=p.stem=="m67_authored_order_recovery"
        if not log.is_file():return []
        engine_issues=engine_errors(log.read_text("utf8"))[0]
        # A completed, identifiable technical/non-terminal failure is
        # historical evidence, never a valid strategy result. Do not hide it.
        if not d.get("complete") or not d.get("loaded"):return []
        if any(d.get(k)!=v for k,v in ident.items()) or any(not ident.get(k) for k in KEYS+("growth_hash","candidate_sha","effective_sha")):return []
        cb=(folder/"candidate.json").read_bytes();eb=(folder/"effective.json").read_bytes()
        if sha256(cb).hexdigest()!=ident["candidate_sha"] or sha256(eb).hexdigest()!=ident["effective_sha"]:return []
        c=json.loads(cb);e=json.loads(eb);m=e["m67"];g=c["id"]
        if c["qid"]!=g or c["brief"]["source"]!=g or e["qid"]!=g or e["id"]!=g or m["identity"]!=g or not folder.name.startswith("m67-specialized-"+g+"-"):return []
        if digest(c)!=e["source_candidate_digest"] or c["candidate_id"]!=e["candidate_id"] or digest({k:v for k,v in e.items() if k!="effective_id"})!=e["effective_id"]:return []
        sig={"level":g,"candidate_id":c["candidate_id"],"effective_id":e["effective_id"],"growth_profile":m["growth_profile"],"growth_hash":m["growth_hash"],
             "growth_id":m["growth_plan"].get("growth_id",m["growth_hash"]),
             "rules_sha":digest({"base":e["rules_sha256"],"v4":e["v4_rules_sha256"],"v5":e["trial_v5"]["source_sha256"],"m67":m["runtime_rules_sha256"]}),"waves_sha":digest(e["native"]["wave_spawns"])}
        if m["growth_profile"] not in (("A","C","D") if authored else ("C",)) or any(ident.get(k)!=v for k,v in sig.items()):return []
        plan_stamp={}
        if authored:
            rf=folder/"order_reference.json"
            if rf.is_symlink() or not rf.is_file():return []
            rb=rf.read_bytes();ref=json.loads(rb);rh=sha256(rb).hexdigest()
            if not (rh==ident.get("reference_sha")==build.get("reference_sha") and ref["candidate_id"]==c["candidate_id"] and ref["effective_id"]==e["effective_id"] and isinstance(ref.get("opening"),list)):return []
            plan_stamp={"reference_sha":rh,"archived_reference":rf.relative_to(ROOT).as_posix(),"reference":ref}
        if p.stem=="m67_fixed_counterstrategy":
            plan_file=ident.get("plan_file")
            if not isinstance(plan_file,str) or not re.fullmatch(re.escape(g)+r"-v[1-9]\d*\.json",plan_file):return []
            fp=folder/"strategy.json"
            if fp.is_symlink() or not fp.is_file():return []
            pb=fp.read_bytes();plan=json.loads(pb);ph=sha256(pb).hexdigest()
            if not (ph==ident.get("plan_sha")==build.get("plan_sha") and plan.get("schema")=="m67.tactical-plan/1" and plan.get("level")==g and plan.get("candidate_id")==c["candidate_id"] and plan.get("effective_id")==e["effective_id"]):return []
            if ["supplement_"+v["name"] for v in plan["variants"]]!=[x.get("profile") for x in d["runs"]]:return []
            files=tuple(files)+("tools/m67_tactical_plans/"+plan_file,)
            plan_stamp={"plan_file":plan_file,"plan_sha":ph,"archived_plan":fp.relative_to(ROOT).as_posix()}
        start=build.get("start");closed=bool(start and start==build.get("finish"))
        sub=build.get("supplement_start");subclosed=bool(isinstance(sub,list) and len(sub)==len(files) and all(isinstance(x,str) and len(x)==64 for x in sub) and sub==build.get("supplement_finish"))
        if "plan_sha" in plan_stamp and not (subclosed and sub[-1]==plan_stamp["plan_sha"]):return []
        stamp={**sig,**plan_stamp,"proof":p.relative_to(ROOT).as_posix(),"build_closed":closed,"build_sha":start.get("sha256") if start else None,
               "supplement_closed":subclosed,"supplement_hashes":sub,"supplement_paths":list(files),"fixture":p.stem,"group":ident.get("group","legacy-ungrouped"),"scope":d.get("scope"),"assertions":d.get("assertion_count")}
        stamp.update(technical_pass=bool(d.get("technical_pass") and not engine_issues),fixture_gate_failures=d.get("gate_failures",[]),engine_log=log.relative_to(ROOT).as_posix(),engine_issues=engine_issues)
        rows=[]
        good_runs=[x for x in d["runs"] if x.get("growth_id")==sig["growth_id"] and x.get("growth_profile")==sig["growth_profile"]]
        for run in good_runs:
            outcome=run.get("outcome")
            if authored and outcome=="victory" and not (run.get("phase")=="victory" and run.get("goal",{}).get("result")=="success" and run.get("orders_fulfilled") is True and not run.get("gate_failures")):
                outcome="unverified_victory"
            category="order_budget" if authored and sig["growth_profile"]!="C" else "challenge"
            rows.append({**stamp,"category":category,"source_category":run.get("category"),"strategy":run.get("profile"),"outcome":outcome,"phase":run.get("phase"),"resource_stall":run.get("resource_stall",run.get("resource_stalled")),"hp":run.get("hp"),"objective":run.get("special_goal"),"gate_failures":run.get("gate_failures"),"opening":run.get("opening"),"waves":run.get("waves"),"retry":run.get("retry"),"evolution":run.get("evolution_contributions")})
        if authored:
            for row,run in zip(rows,good_runs,strict=True):
                row["reported_outcome"]=run.get("outcome")
                row["orders_fulfilled"]=run.get("orders_fulfilled")
                row["actual_order_goal"]=run.get("goal")
                row["required_orders"]=d.get("required_orders")
            rows.append({**stamp,"category":"resource_recovery","source_category":"authored-order-omission-retry","recovery_kind":"final-wave missing-order retry witness","source_omission_runs":d.get("omission_runs",[]),"recovery":d.get("missing_order_retry",{}),"retry_witness_pass":d.get("missing_order_retry_pass",False),"omitted_crop":d.get("omitted_crop"),"scope":"deliberate omission and retry witness; never a normal victory"})
        if p.stem=="m67_support_counterstrategy":
            for row,run in zip(rows,[x for x in d["runs"] if x.get("growth_id")==sig["growth_id"] and x.get("growth_profile")=="C"],strict=True):
                row["experiment_scope"]="targeted ordinary-C tactical exploration; random real choices, no artificial grain; neither routine campaign rate nor controlled trigger fixture"
                # Retain all support-specific observed fields, including whether
                # the desired route was actually offered/selected/triggered.
                row["support_observation"]={k:v for k,v in run.items() if k not in ("waves","evolution_contributions","opening")}
                row["support_identity"]={k:v for k,v in ident.items() if k not in sig}
        if p.stem=="m67_raid_counterstrategy":
            for row,run in zip(rows,good_runs,strict=True):
                waves=run.get("waves",[]);facts=[];issues=[]
                for w in waves:
                    i=w.get("wave",0);count=w.get("direct_queue_count",0);cursor=w.get("direct_cursor_max",-1);di=w.get("dispatch");birth=w.get("first_birth") or {}
                    if not (type(i)==int and 1<=i<=len(e["native"]["wave_spawns"]) and type(count)==int and count>=15 and w.get("ticks",0)>0 and type(cursor)==int and 1<=cursor<=count and birth.get("actor") and (w.get("phase")=="defeat" or cursor==count)):issues.append("wave progression/direct arrival proof incomplete W"+str(i))
                    if di is not None:
                        if not (di.get("passed") is True and di.get("selected")==di.get("actual_choice") and di.get("removed")==2 and di.get("raw",-1)-di.get("direct_after",0)==2 and di.get("direct_after")==count and di.get("cancelled_remaining")==0 and di.get("other_remaining")==2):issues.append("counterraid dispatch proof invalid W"+str(i))
                    facts.append({"wave":i,"direct_queue_count":count,"ticks":w.get("ticks"),"first_birth":birth,"direct_cursor_max":cursor,"dispatch":di})
                if not waves or (row["outcome"]=="victory" and not any(x["dispatch"] for x in facts)):issues.append("normal victory lacks actual counterraid dispatch proof")
                if run.get("gate_failures"):issues.extend(run["gate_failures"])
                row["raid_observation"]={"actual_wave_progress":facts,"dispatch_observed":any(x["dispatch"] for x in facts),"technical_issues":issues}
                if issues:
                    row["technical_pass"]=False
                    row["fixture_gate_failures"]=[*row.get("fixture_gate_failures",[]),*issues]
        if p.stem=="m67_order_counterstrategy":
            for rec in d.get("recovery",[]):
                rows.append({**stamp,"category":"resource_recovery","source_category":"resource-recovery-boundary","recovery_kind":rec.get("recovery",{}).get("kind"),"recovery":rec,"scope":"paid watering/restart boundary only; not a normal grain win"})
        return rows
    except (KeyError,ValueError,TypeError,OSError):return []
ORDER_REPLAY_SOURCES=("game/tests/m67_order_retry_replay.gd","game/tests/m67_authored_order_recovery.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_order_retry_replay.py")
def order_replay_hashes():
    try:return [sha256((ROOT/x).read_bytes()).hexdigest() for x in ORDER_REPLAY_SOURCES]
    except OSError:return []
def combine_authored_replay(folder,rows):
    """Join valid ordinary authored runs with separately reproduced original
    missing-order retry ONLY after the specific early-death omission misfit.
    Keep the prior failed omission receipt and the original ordinary outcomes.
    The independently replayed retry has no outcome field and cannot add a win."""
    if not rows or rows[0].get("technical_pass") is not False:return rows
    try:
        from m67_order_witness import project
        label="deliberate missing-order real terminal failure; warehouse alive and expected native last wave"
        old=load(folder/"m67_authored_order_recovery.json")
        if old.get("gate_failures")!=[label] or old.get("missing_order_retry_pass") is not False or old.get("normal_success") is not True:return rows
        s=rows[0];gid=s["level"];profile=s["growth_profile"]
        if s.get("engine_issues") or not s["build_closed"] or s["build_sha"]!=model_build()["sha256"] or not s["supplement_closed"] or s["supplement_hashes"]!=supplement_hashes(s["supplement_paths"]):return rows
        omission=old.get("missing_order_retry",{});omitted=old.get("omission_runs",[])
        if not (omission.get("terminal_phase")=="defeat" and omission.get("warehouse")==0 and omission.get("terminal_cursor")==0 and omission.get("terminal_display_number")==1 and omission.get("expected_retry_wave")==1 and omission.get("native_wave_count",0)>1 and omitted):return rows
        last=omitted[-1]
        if last.get("outcome")!="defeat" or last.get("hp")!=0 or len(last.get("waves",[]))!=1:return rows
        normal=old["runs"];normal_rows=[r for r in rows if r["category"] in ("challenge","order_budget")]
        if not normal or len(normal_rows)!=len(normal) or not all(t.get("gate_failures")==[] for t in normal):return rows
        for t,v in zip(normal,normal_rows,strict=True):
            outcome=t.get("outcome")
            if outcome not in ("victory","defeat","resource_stalled") or v.get("outcome")!=outcome:return rows
            if outcome in ("victory","defeat") and t.get("phase")!=outcome:return rows
            if outcome=="resource_stalled" and t.get("phase")!="prep":return rows
        won=[t for t in normal if t["outcome"]=="victory"]
        required=old["required_orders"]
        if not won or not required or not all(t.get("orders_fulfilled") is True and t.get("goal",{}).get("result")=="success" and all(t["goal"].get("shipped",{}).get(k,0)>=v for k,v in required.items()) for t in won):return rows
        suffix=gid+"-"+profile+"-"+s["effective_id"][:12]+".json"
        a=load(BASE/("authored-order-"+suffix));b=load(BASE/("authored-order-replay-"+suffix))
        if a.get("state")!="failed retained" or a.get("exit")==0 or (ROOT/a["folder"]).resolve()!=folder.resolve() or b.get("state")!="completed" or b.get("exit")!=0 or a.get("original")!=b.get("original"):return rows
        source=(ROOT/a["original"]).resolve()
        if source.parent.parent!=BASE.resolve() or not source.parent.name.startswith("batch-") or source.name!="m67_qa_runner.json":return rows
        log=source.with_suffix(".engine.log")
        if not log.is_file() or engine_errors(log.read_text("utf8"))[0]:return rows
        doc=load(source);man=load(source.parent/"manifest.json")
        if not doc.get("complete") or doc.get("failures") or doc["jobs_done"]!=doc["jobs_total"] or len(doc["results"])!=len(man["jobs"]):return rows
        pairs=[(r,j) for r,j in zip(doc["results"],man["jobs"],strict=True) if r.get("level")==gid and r.get("growth_profile")==profile and r.get("effective_id")==s["effective_id"]]
        if len(pairs)!=1:return rows
        original,job=pairs[0]
        if any(original.get(k)!=s[k] or job.get(k)!=s[k] for k in KEYS) or job.get("growth_hash")!=s["growth_hash"]:return rows
        merged=project(source.parent,original)
        res=merged.get("order_retry_resolution")
        if not res or merged.get("technical_pass") is not True or not res.get("ordinary_defeats_still_defeats") or not merged.get("original_gate_failures"):return rows
        if [(t.get("profile"),t.get("outcome")) for t in merged["runs"]]!=[(t.get("profile"),t.get("outcome")) for t in original["runs"]]:return rows
        replay=(ROOT/b["folder"]).resolve()
        if replay.parent!=BASE.parent.resolve() or not replay.name.startswith("m67-specialized-"+gid+"-"):return rows
        native=load(replay/"m67_order_retry_replay.json");side=load(replay/"model-build.json");ident=load(replay/"identity.json")
        if res["independent_proof"]!=(replay/"m67_order_retry_replay.json").relative_to(ROOT).as_posix() or native.get("normal_attempts_not_run") is not True or native.get("runs")!=[] or native.get("missing_order_retry",{}).get("required")!=required:return rows
        if any(ident.get(k)!=s[k] for k in KEYS+("growth_hash",)) or order_replay_hashes()!=side.get("supplement_start") or side.get("supplement_start")!=side.get("supplement_finish"):return rows
        resolution={"original_failed_fixture":s["proof"],"original_fixture_gate_failures":old["gate_failures"],"original_omission_terminal":omission,"independent_native_replay":res,"normal_outcomes_unchanged":True,"retry_has_no_normal_runs":True}
        stamp={"technical_pass":True,"original_technical_pass":False,"authored_order_resolution":resolution,"replay_source_hashes":side["supplement_start"],"experiment_scope":"normal legal authored order result, original early-death omission closed by independent exact replay; no retry victory added"}
        result=[{**r,**stamp} if r["category"] in ("challenge","order_budget") else r for r in rows]
        # Add only a non-scoring boundary receipt. The failed omission row in
        # result remains exactly as recorded, classified as historical.
        rr=next(r for r in rows if r["category"]=="resource_recovery")
        result.append({**rr,**stamp,"proof":res["independent_proof"],"recovery_kind":"exact original terminal missing-order replay witness","recovery":native["missing_order_retry"],"retry_witness_pass":True,"source_omission_runs":native.get("omission_runs",[]),"scope":"independent exact replay, not a new normal attempt"})
        return result
    except (KeyError,ValueError,OSError,TypeError,IndexError):return rows
def specialized_records(g):
    out=[]
    for folder in sorted(BASE.parent.glob("m67-specialized-"+g+"-*")):
        for name in SPECIALIZED_SOURCES:
            p=folder/(name+".json")
            try:
                paths=(p,p.with_suffix(".engine.log"),folder/"model-build.json",folder/"identity.json",folder/"candidate.json",folder/"effective.json")
                if name=="m67_fixed_counterstrategy":paths+=(folder/"strategy.json",)
                if name=="m67_authored_order_recovery":paths+=(folder/"order_reference.json",)
                times=tuple(q.stat().st_mtime_ns for q in paths)
            except OSError:continue
            rows=read_specialized(str(p),times)
            if name=="m67_authored_order_recovery":rows=combine_authored_replay(folder,rows)
            out.extend(rows)
    return out
def specialized_for_gid(g):
    return [r for r in specialized_records(g) if r["category"]=="challenge"]
def resource_recovery_for_gid(g):
    return [r for r in specialized_records(g) if r["category"]=="resource_recovery"]
def specialized_current(g,profile="C"):
    """Public helper: challenge, authored order budget, retry and historical rows for the requested actual profile."""
    from m67_review import receipt_groups,candidate_row
    from m67_effective import load as load_current
    if profile not in ("A","C","D"):raise ValueError("unknown growth profile")
    items=[r for r in specialized_records(g) if r["growth_profile"]==profile]
    if not items:return receipt_groups({},{},{},{})
    c,e=load_current(g,profile)
    return receipt_groups({"model":[r for r in items if r["category"] in ("challenge","order_budget")],"resource_recovery":[r for r in items if r["category"]=="resource_recovery"]},candidate_row(c),{"profile":profile,"effective_id":e["effective_id"],"effective":e},e["m67"])
def supplemental_stamp(folder):
    # Sidecar is written once at start and again after the independent engine
    # exits. Invalidate upon appearance/removal, finish update or probe change.
    sidecars=[]
    def sig(p):
        try:
            st=p.stat();return (p.name,st.st_mtime_ns,st.st_size)
        except FileNotFoundError:return (p.name,0,0)
    for p in sorted(folder.glob("sluice-extended-*.json")):
        if not p.is_file():continue
        evidence=[]
        try:
            d=(ROOT/load(p)["folder"]).resolve()
            if d.parent==(ROOT/"tmp/checks").resolve() and d.name.startswith("m67-sluice-follow-"):
                evidence=[sig(d/"m67_sluice_follow.json"),sig(d/"m67_sluice_follow.engine.log")]
        except (OSError,KeyError,ValueError,TypeError):pass
        sidecars.append((sig(p),tuple(evidence)))
    return (tuple(sidecars),model_build(PROBE)["sha256"] if sidecars else None)
@lru_cache(maxsize=512)
def order_pointer_names(manifest,mtime):
    doc=load(manifest)
    return tuple((j["level"],prefix+j["level"]+"-"+j["growth_profile"]+"-"+j["effective_id"][:12]+".json") for j in doc["jobs"] for prefix in ("authored-order-","authored-order-replay-"))
def authored_projection_stamp(folder,manifest_time):
    names=order_pointer_names(str(folder/"manifest.json"),manifest_time)
    pointers=[]
    replay_sources=("game/tests/m67_order_retry_replay.gd","game/tests/m67_authored_order_recovery.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_order_retry_replay.py")
    replay_present=False
    def sig(p):
        try:
            st=p.stat();return (p.name,st.st_mtime_ns,st.st_size)
        except FileNotFoundError:return (p.name,0,0)
    for gid,name in names:
        p=BASE/name
        if not p.is_file():continue
        evidence=[];replay=name.startswith("authored-order-replay-");replay_present|=replay
        try:
            x=load(p);d=(ROOT/x["folder"]).resolve()
            if d.parent==BASE.parent.resolve() and d.name.startswith("m67-specialized-"+gid+"-"):
                tail=("replay.json","m67_order_retry_replay.json","m67_order_retry_replay.engine.log") if replay else ("order_reference.json","m67_authored_order_recovery.json","m67_authored_order_recovery.engine.log")
                evidence=[sig(d/n) for n in ("identity.json","candidate.json","effective.json","model-build.json",*tail)]
        except (OSError,ValueError,KeyError,TypeError):pass
        pointers.append((sig(p),tuple(evidence)))
    witness=ROOT/"tools/m67_order_witness.py"
    replay_hashes=[]
    if replay_present:
        for rel in replay_sources:
            f=ROOT/rel
            try:replay_hashes.append(sha256(f.read_bytes()).hexdigest())
            except OSError:replay_hashes.append(None)
    return tuple(pointers),(tuple(supplement_hashes(SPECIALIZED_SOURCES["m67_authored_order_recovery"])),tuple(replay_hashes),model_build()["sha256"],sig(witness)) if pointers else None
def batch_cache_key(f):
    paths=(f,f.parent/"manifest.json",f.with_suffix(".engine.log"))
    side=f.parent/"model-build.json"
    effective=tuple((p.parent.name,p.stat().st_mtime_ns,p.stat().st_size) for p in sorted(f.parent.glob("*/effective.json")))
    base=tuple(p.stat().st_mtime_ns for p in paths)
    return base+(side.stat().st_mtime_ns if side.is_file() else 0,supplemental_stamp(f.parent),effective,authored_projection_stamp(f.parent,base[1]))
def for_gid(g):
    out=defaultdict(list)
    for f in BASE.glob("batch-*/m67_qa_runner.json"):
        try:
            times=batch_cache_key(f)
        except FileNotFoundError:continue
        for key,rows in read_batch(str(f),times).get(g,{}).items():out[key].extend(rows)
    special=specialized_records(g)
    for rec in special:
        out["model" if rec["category"] in ("challenge","order_budget") else "resource_recovery"].append(rec)
    for f in BASE.parent.glob("m67-"+g+"-*/m67_play.json"):
        try:
            side=f.parent/"model-build.json";native=f.parent/"native-build.json";times=tuple(p.stat().st_mtime_ns for p in (f,f.parent/"effective.json",f.parent/"candidate.json"))+(side.stat().st_mtime_ns if side.is_file() else 0,native.stat().st_mtime_ns if native.is_file() else 0,)
        except OSError:continue
        for k,items in read_native(str(f),times).items():out[k].extend(items)
    return out

@lru_cache(maxsize=8)
def controlled(f,mtime):
    d=load(f)
    return {"map":d["map"],"scope":d["scope"],"complete":d["complete"],"failures":d["failures"],"assertions":d["assertions"],"routes":len(d["traces"]),"tier_cases":sum(len(x["cases"]) for x in d["traces"]),"proof":Path(f).relative_to(ROOT).as_posix(),"counts_as_G_win":False}
def references(g):
    src=BASE.parent;separate={}
    for f in reversed(sorted(src.glob("m45-m67-evidence-*/m67_evolution_bench.json"))):
        try:
            b=controlled(str(f),f.stat().st_mtime_ns)
            if b["complete"] and not b["failures"]:separate["controlled_Q_fixture"]=b;break
        except (OSError,KeyError,ValueError):continue
    chain=[]
    for f in sorted(src.glob("m67-chain-*-"+g+"/m67_chain.json")):
        try:
            x=load(f);p=load(f.parent/"effective.json");c=load(f.parent/"candidate.json")
            if x.get("stage")!=g or x.get("candidate_id")!=c["candidate_id"] or x.get("growth_hash")!=p["m67"]["growth_hash"] or not x.get("complete"):continue
            chain.append({"level":g,"profile":"live","outcome":x.get("outcome"),"candidate_id":x["candidate_id"],"growth_hash":x["growth_hash"],"effective_id":p["effective_id"],"hp":x["hp"],"coins":x["coins"],"previous_coins":x["previous_coins"],"failures":x["failures"],"proof":f.relative_to(ROOT).as_posix(),"scope":"separate live-checkpoint model test; not A/C/D win, input QA, or human pass"})
        except (KeyError,ValueError,OSError):continue
    if chain:separate["live_checkpoint_chain"]=chain
    return separate

# Public independently signed mechanism results, for audit summaries.
from m67_review_boundaries import order_current,objective_receipts
