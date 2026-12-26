"""Native final-checkpoint replay; never broadens the original failed strategy into a victory."""
from pathlib import Path
from hashlib import sha256
import json,sys,subprocess
from m67_qa_build import ROOT,model_build
from check_assets import engine_errors
LABEL="actual failed wave retry restored"
def load(p):return json.loads(p.read_bytes())
def eligible(r):
    return bool(r.get("loaded") and r.get("runs") and r.get("gate_failures") and set(r["gate_failures"])=={LABEL} and all( (not z.get("gate_failures")) or (set(z["gate_failures"])=={LABEL} and z.get("orders",{}).get("result")=="failed_harvest" and z.get("outcome")=="defeat" and z.get("hp",0)>0 and z.get("retry",{}).get("applied") and z["retry"].get("allowed") and z["retry"].get("phase") in ("prep","reward") and z["retry"].get("actual_wave")==len(z["waves"]) and z["retry"].get("failed_wave")==len(z["waves"])+1) for z in r["runs"]))
def dispatch_pending(q):
    from run_m67_qa import good_reports,load as current,stamp
    from play_m3 import idle
    build=model_build();done=set()
    for f,doc in good_reports():
        md=f.parent/"model-build.json"
        if not md.is_file():continue
        side=load(md)
        if side.get("start")!=build or side.get("finish")!=build:continue
        for r in doc["results"]:
            if not eligible(r):continue
            g,p=r["level"],r["growth_profile"]
            if (g,p) in done:continue
            c,e=current(g,p);exp=stamp(g,p,c,e)
            if any(r.get(k)!=v for k,v in exp.items() if k!="growth_hash"):continue
            done.add((g,p))
            marker=q/f"authored-order-{g}-{p}-{e['effective_id'][:12]}.json"
            replay=False
            if marker.exists():
                prev=load(marker)
                if prev.get("state")!="failed retained" or not prev.get("folder"):continue
                candidate_folder=ROOT/prev["folder"];prior_file=candidate_folder/"m67_authored_order_recovery.json"
                if not prior_file.is_file():continue
                prior=load(prior_file)
                if not prior.get("complete") or not prior.get("loaded") or prior.get("missing_order_retry_pass"):continue
                if prior.get("gate_failures")!=["deliberate missing-order real terminal failure; warehouse alive and expected native last wave"]:continue
                # Different test: repeat the original recorded failing ordinary
                # strategy, not the unsuccessful new omission-army strategy.
                marker=q/f"authored-order-replay-{g}-{p}-{e['effective_id'][:12]}.json"
                if marker.exists():continue
                replay=True
            if not idle():raise RuntimeError("another Godot before verified authored order replay")
            info={"state":"started","gid":g,"profile":p,"original":f.relative_to(ROOT).as_posix()}
            marker.write_text(json.dumps(info),"utf8");log=marker.with_suffix(".log")
            before=set(q.parent.glob("m67-specialized-"+g+"-*"))
            with log.open("wb") as fw:code=subprocess.call([sys.executable,"-B","-X","utf8",("tools/run_m67_order_retry_replay.py" if replay else "tools/run_m67_authored_order_recovery.py"),g,"--profile",p],cwd=ROOT,stdout=fw,stderr=subprocess.STDOUT)
            txt=log.read_text("utf8",errors="ignore")
            if not idle() or any(t in txt for t in ("TimeoutExpired","Godot still present","did not exit")):raise RuntimeError("safety stop in authored order proof")
            after=set(q.parent.glob("m67-specialized-"+g+"-*"))-before
            info.update(state="completed" if not code else "failed retained",exit=code,folder=next(iter(after)).relative_to(ROOT).as_posix() if len(after)==1 else None)
            marker.write_text(json.dumps(info,indent=1),"utf8")
def project(batch,r):
    """If and only if the *same* post-objective native final-wave path is proven."""
    if not eligible(r):return r
    try:
        from run_m67_qa import load as current,stamp
        g,p=r["level"],r["growth_profile"];q=ROOT/"tmp/checks/m67-qa"
        marker=q/(f"authored-order-{g}-{p}-"+r["effective_id"][:12]+".json")
        a=load(marker)
        replay=False
        if a.get("state")!="completed" or a.get("exit")!=0:
            if a.get("state")!="failed retained":return r
            marker=q/(f"authored-order-replay-{g}-{p}-"+r["effective_id"][:12]+".json");a=load(marker)
            replay=True
            if a.get("state")!="completed" or a.get("exit")!=0:return r
        folder=(ROOT/a["folder"]).resolve()
        if folder.parent!=(ROOT/"tmp/checks").resolve() or not folder.name.startswith("m67-specialized-"+g+"-"):return r
        cs,es=current(g,p);now=stamp(g,p,cs,es);wave_table=es["native"]["wave_spawns"]
        side=load(batch/"model-build.json");build=model_build()
        if side.get("start")!=build or side.get("finish")!=build:return r
        stem="m67_order_retry_replay" if replay else "m67_authored_order_recovery"
        key="replay_sha" if replay else "reference_sha";ref_file="replay.json" if replay else "order_reference.json"
        ident=load(folder/"identity.json");native=load(folder/(stem+".json"));sb=load(folder/"model-build.json")
        own_files=[ROOT/("game/tests/"+v+".gd") for v in ((["m67_order_retry_replay"] if replay else [])+["m67_authored_order_recovery","m67_generic_counterstrategy","m67_counterstrategy"])]+[ROOT/("tools/run_"+stem+".py")]
        h=lambda path:sha256(path.read_bytes()).hexdigest()
        own=[h(f) for f in own_files]
        if sb.get("start")!=build or sb.get("finish")!=build or own!=sb.get("supplement_start") or own!=sb.get("supplement_finish"):return r
        if not all(ident.get(k)==v==native.get(k) and (k=="growth_hash" or r.get(k)==v) for k,v in now.items()):return r
        if ident.get("candidate_sha")!=h(folder/"candidate.json") or ident.get("effective_sha")!=h(folder/"effective.json") or ident.get(key)!=h(folder/ref_file) or ident[key]!=sb.get(key):return r
        if not all(native.get(k)==v for k,v in ident.items()):return r
        if replay:
            ref=load(folder/ref_file)
            source=(ROOT/ref["origin"]).resolve()
            if source!=batch/"m67_qa_runner.json" or native.get("replay_source")!=ref["origin"] or native.get("normal_attempts_not_run") is not True or native.get("runs")!=[]:return r
            matches=[t for t in r["runs"] if t["profile"]==ref["profile"] and t["placements"]==ref["placements"] and t["hp"]==ref["previous_hp"] and t.get("orders")==ref.get("previous_goal")]
            rr=native["omission_runs"]
            if len(matches)!=1 or len(rr)!=1 or rr[0]["placements"]!=ref["placements"] or rr[0]["hp"]!=ref["previous_hp"]:return r
        if not native.get("complete") or not native.get("technical_pass") or native.get("failures") or not native.get("missing_order_retry_pass"):return r
        if engine_errors((folder/(stem+".engine.log")).read_text("utf8"))[0]:return r
        z=native["missing_order_retry"];n=len(wave_table);a=z["retry"]
        if not n or not wave_table[-1] or z.get("terminal_goal")!="failed_harvest" or z.get("terminal_phase")!="defeat" or z.get("warehouse",0)<=0:return r
        if any(z.get(k)!=n for k in ("terminal_cursor","native_wave_count","expected_retry_wave")) or z.get("terminal_display_number")!=n+1:return r
        if not z.get("missing") or set(z["missing"])!={k for k,v in z["required"].items() if z["shipped"].get(k,0)<v}:return r
        if not all(a.get(k) is True for k in ("allowed","applied","coins_unchanged","started","wallet_unchanged","actual_enemy_seen")):return r
        if a.get("restored_phase") not in ("reward","prep") or a.get("prep_phase")!="prep" or any(a.get(k)!=n for k in ("expected_wave","actual_wave","actual_enemy_wave")):return r
        if a.get("restored_phase")=="reward" and not a.get("cards"):return r
        if a.get("queue_count")!=len(wave_table[-1]) or a.get("native_count")!=len(wave_table[-1]):return r
        en=a["first_enemy"];expected=wave_table[-1][0]
        # Probe reads b.tick AFTER m.tick(): s5_combat_v2 spawns on the
        # old tick then increments it unconditionally at the end of the tick.
        # This is exact, not a +/-1 tolerance (qualification uses native pre-tick).
        born_t=expected["at_tick"]
        if en.get("id",-1)<0 or en.get("spawn_cursor")!=sum(z["at_tick"]==born_t for z in wave_table[-1]) or en.get("actor")!=expected["enemy"] or en.get("lane")!=expected["lane"] or en.get("tick")!=born_t+1:return r
        if a["first_expected"]!={"actor":expected["enemy"],"lane":expected["lane"]}:return r
        runs=[]
        for t in r["runs"]:
            if not t.get("gate_failures"):runs.append(t);continue
            if t["retry"]["actual_wave"]!=n or not any(t["orders"].get("shipped",{}).get(k,0)<v for k,v in z["required"].items()):return r
            runs.append({**t,"original_gate_failures":t["gate_failures"],"gate_failures":[]})
        return {**r,"runs":runs,"technical_pass":True,"original_gate_failures":r["gate_failures"],"gate_failures":[],
                "order_retry_resolution":{"original":(batch/"m67_qa_runner.json").relative_to(ROOT).as_posix(),"independent_proof":(folder/(stem+".json")).relative_to(ROOT).as_posix(),"final_wave":n,"settlement_display_cursor":n+1,"actual_first_enemy":en,"warehouse_survived":z["warehouse"],"missing":z["missing"],"observed_retry":a,"ordinary_defeats_still_defeats":True}}
    except (OSError,ValueError,KeyError,TypeError,IndexError):return r
