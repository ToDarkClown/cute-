"""Read-only V5 natural-play receipt auditor. Missing/failed/partial is never success.

Inputs: one or more runner JSON files. Do not mix headless/manual/pressure or V4
controls into the V5 branch count. It accepts only explicitly identified V5 rows.
Writes nothing unless --output is supplied. No Godot process is launched.
"""
import argparse, json
from m45_live_v5 import FROZEN, prepare_v5
from pathlib import Path
from fractions import Fraction

KEY_EFFECT = {
 "bigmouth_bump":{"bump","push"}, "bigmouth_cover":{"cover","brace"},
 "healer_relay":{"relay"}, "healer_leaf":{"rescue","shield"},
 "longneck_pierce":{"pierce"}, "longneck_snipe":{"aim","interrupt"},
 "fog_corridor":{"mist"}, "fog_runner":{"mist","slow"},
 "mushroom_burst":{"burst","echo"}, "mushroom_mat":{"mat","echo"},
 "deepseek_rebound":{"push","rebound"}, "deepseek_pool":{"pool"},
 "claude_fold":{"fold","shield"}, "claude_trap":{"snare","slow"},
 "bell_duet":{"beat","duet"}, "bell_watch":{"shield","watch"}}
# Mere "charge" stores an opportunity (e.g. medic rescue), not the saved unit.
PAID_EFFECT = {
 "bigmouth_bump":{"push"}, "bigmouth_cover":{"brace"},
 "healer_relay":{"relay"}, "healer_leaf":{"rescue","shield"},
 "longneck_pierce":{"pierce"}, "longneck_snipe":{"interrupt"},
 "fog_corridor":{"mist"}, "fog_runner":{"slow"},
 "mushroom_burst":{"echo"}, "mushroom_mat":{"echo"},
 "deepseek_rebound":{"rebound"}, "deepseek_pool":{"pool"},
 "claude_fold":{"shield"}, "claude_trap":{"slow"},
 "bell_duet":{"duet"}, "bell_watch":{"watch"}}
def audit(paths):
    branch={k:{"offered_chosen_runs":0,"E1_payments":0,"E2_payments":0,"stage_trigger_counts":{},"examples":{}} for k in KEY_EFFECT}
    files=[]; problems=[]; policies=[]; seen=set(); probes=[]; cached={}; superseded=[]; repeats=[]
    for path in sorted(set(Path(x).resolve() for x in paths)):
        data=json.loads(path.read_text(encoding="utf-8-sig"))
        file_id=path.parent.name
        if not file_id.startswith("v5-"):
            problems.append([file_id,"not explicit V5 run; kept out of totals"])
            continue
        files.append(file_id)
        manifest=json.loads((path.parent/"manifest.json").read_bytes())
        subset=tuple(manifest.get("extra",[]))
        if manifest.get("version")!="v5":problems.append([file_id,"non V5 manifest"]);continue
        if not data.get("complete") or data.get("jobs_done")!=data.get("jobs_total"):
            problems.append([file_id,"incomplete receipt"]); continue
        if data.get("failures"):
            problems.append([file_id,"assertion failures",data["failures"]])
        for job in data.get("results",[]):
            if job.get("error"):
                problems.append([file_id,job.get("id"),job["error"]]); continue
            pair=(job["id"],job.get("wave_variant","orig"))
            if pair not in cached:
                raw=json.loads((FROZEN/(pair[0]+".json")).read_bytes())
                cached[pair]=prepare_v5(raw,wave_variant=pair[1])[1]["effective_id"]
            if job.get("effective_id")!=cached[pair]:
                superseded.append([file_id,pair[0],job.get("effective_id"),cached[pair]])
                continue
            if job.get("growth_probe"): probes.append([file_id, job["growth_probe"]])
            for run in job.get("runs",[]):
                if run.get("intentional_fail") or run.get("phase") not in ("victory","defeat"): continue
                if "route_triggers_by_tier" not in run: continue
                cid,who=run["id"],run["profile"]
                key=(cached[pair],subset,who)
                if key in seen: repeats.append([file_id,cid,who]);continue
                primary=not subset
                seen.add(key)
                for route in run.get("chosen_routes",{}).values():
                    if primary and route in branch: branch[route]["offered_chosen_runs"]+=1
                for ev in run.get("evolutions",[]):
                    if primary and len(ev)>=6 and ev[2] in branch:
                        if ev[3] in (1,2) and ev[4]==4: branch[ev[2]][f"E{ev[3]}_payments"]+=1
                        else: problems.append([file_id,cid,who,"bad evolution payment",ev])
                for key2,n in run.get("route_triggers_by_tier",{}).items():
                    route,tier,kind=key2.split("/",2)
                    if not primary or route not in branch or tier not in ("0","1","2") or kind not in KEY_EFFECT[route] or n<=0: continue
                    b=branch[route]; tag=f"E{tier}/{kind}"
                    b["stage_trigger_counts"][tag]=b["stage_trigger_counts"].get(tag,0)+n
                    if tier!="0" and kind in PAID_EFFECT[route]:
                        b["examples"].setdefault(tag,[cid,who,file_id])
                ledgers=[w.get("ledger",{}) for w in run.get("waves",[])]
                if not ledgers:continue
                carried=Fraction(0)
                for wi,L in enumerate(ledgers):
                    if not L: continue
                    started=L["opening"]
                    if wi and started!=ledgers[wi-1].get("closing"):
                        problems.append([file_id,cid,who,"discontinuous food",wi+1])
                    net=started+L["harvest"]+L["other_net"]-sum(L[k] for k in ("recruit","unseal","E1","E2","tools"))
                    if net!=L["closing"]:problems.append([file_id,cid,who,"ledger mismatch",wi+1])
                    for h in L["harvest_receipts"]:
                        old=Fraction(*h["old"]); new=Fraction(*h["fraction"])
                        desired=(1+old)/2 if old<1 else old
                        due=carried+h["main"]*desired
                        whole=due.numerator//due.denominator
                        carried=due-whole
                        if (new!=desired or Fraction(*h["remainder"])!=carried
                            or h["quoted"]!=whole+h["bonus"]+h.get("fullrate_credit",0)
                            or ("displayed" in h and not (h["displayed"]==h["quoted"]+h["pantry"]==h["net"]))):
                            problems.append([file_id,cid,who,"independent harvest fraction or preview mismatch",wi+1,h])
                    if L["harvest"]!=sum(h["net"] for h in L["harvest_receipts"]):
                        problems.append([file_id,cid,who,"harvest receipts differ from action totals",wi+1])
                summary={k:sum(L.get(k,0) for L in ledgers) for k in ("harvest","other_net","recruit","unseal","E1","E2","tools")}
                units=run.get("guardian_metrics",{})
                ticks=run.get("tier_unit_ticks",[])
                impact={k:sum(u[k] for u in units.values() if k in u) if any(k in u for u in units.values()) else None for k in ("real_hp_damage","shield_damage","heals","blocks")}
                spawn_counts=run.get("spawn_hp_bins",{})
                if any(int(v.get("mismatches",0)) for v in spawn_counts.values()):
                    problems.append([file_id,cid,who,"enemy HP differs from own native baseline",{k:v for k,v in spawn_counts.items() if v.get("mismatches")}])
                goal=run.get("special_goal",{}); cart=goal.get("escort",{}).get("cart",{})
                # The ordinary and skipped-harvest rows both retain one ledger per actual wave;
                # incomplete/failed sessions are not back-filled with theoretical future income.
                wave_ledger=[{k:L.get(k) for k in ("opening","harvest","other_net","recruit","unseal","E1","E2","tools","closing","harvest_skipped")} for L in ledgers] if who in ("army","evolve","hybrid","hybrid_miss") else None
                policies.append({"run":file_id,"subset":list(subset),"wave_variant":pair[1],"effective_id":cached[pair],"map":cid,"policy":who,"result":run["phase"],"warehouse":run.get("hp"),"leaks":run.get("leaks_total"),
                    "wave_ledger":wave_ledger,"objective_kind":goal.get("kind"),"cart_health":cart.get("hp"),"cart_max_health":cart.get("max_hp"),
                    "first_affordable_wave":run.get("first_affordable_wave"),"first_E1_wave":run.get("e1_first_wave"),"first_E2_wave":run.get("e2_first_wave"),
                    "income_per_wave":[L["harvest"]+L["other_net"] for L in ledgers],"actual_impact":impact,"spawn_hp_bins":spawn_counts,"live_guard_ticks_by_tier":ticks if ticks and any(ticks) else None,"opening":ledgers[0].get("opening"),"closing":ledgers[-1].get("closing"),"totals":summary})
    budget={}
    for r in policies:
        if r["policy"] not in ("army","evolve","hybrid","hybrid_miss"): continue
        key=(r["map"],r["wave_variant"],tuple(r["subset"]),r["effective_id"])
        budget.setdefault(key,{})[r["policy"]]=r
    pairs=[]
    for (cid,variant,subset,eid), rs in budget.items():
        trio=[rs[k] for k in ("army","evolve","hybrid") if k in rs]
        if len(trio)!=3: continue
        n=min(len(x["income_per_wave"]) for x in trio)
        start={x["opening"] for x in trio}
        common=[len({x["income_per_wave"][i] for x in trio})==1 for i in range(n)]
        pairs.append({"map":cid,"variant":variant,"subset":list(subset),"effective_id":eid,
            "same_opening":len(start)==1,"common_waves_observed":n,"same_income_every_common_wave":all(common),
            "different_income_waves":[i+1 for i,ok in enumerate(common) if not ok],
            "income_per_wave":[[x["policy"],x["income_per_wave"]] for x in trio],
            "results":[[x["policy"],x["result"],x["warehouse"],x["first_E2_wave"],x["totals"],x["actual_impact"]] for x in trio]})
    return {"budget_triads":pairs,"scope":"Godot isolated Q normal-food runs; excludes pressure, intentional defeat, V4 and missing data. Native operator/human QA separate. Multiple runs are observations, not player win rates.",
        "files":files,"branch_count":len(branch),"observed_routes":sum(bool(r["stage_trigger_counts"]) for r in branch.values()),
        "paid_effect_examples":sum(bool(r["examples"]) for r in branch.values()),"routes":branch,"policy_runs":policies,
        "probe_count":len(probes),"superseded_jobs":superseded,"redundant_same_seed_profiles":repeats,
        "other_net_note":"Residual net food outside independently observed harvest/recruit/unseal/evolution/tool transactions, not a separate income grant.",
        "branch_note":"Only joint V5, current production signature. A branch action observed at a paid tier is not by itself proof that its conditional paid bonus fired (e.g. two penetrations versus one).",
        "problems":problems}

if __name__=="__main__":
    a=argparse.ArgumentParser(__doc__);a.add_argument("receipts",type=Path,nargs="+");a.add_argument("--output",type=Path)
    opt=a.parse_args();data=audit(opt.receipts);out=json.dumps(data,ensure_ascii=False,indent=2)
    if opt.output:
        opt.output.parent.mkdir(parents=True,exist_ok=True);opt.output.write_text(out+"\n",encoding="utf-8")
    print(json.dumps({"runs":len(data["policy_runs"]),"triggered":data["observed_routes"],"paid_effect_examples":data["paid_effect_examples"],"probes":data["probe_count"],"problems":len(data["problems"])},ensure_ascii=False))
