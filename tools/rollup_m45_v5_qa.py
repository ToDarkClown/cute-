"""Compact stage evidence, not a player win-rate claim. No engine launches."""
from collections import Counter, defaultdict
from pathlib import Path
from check_assets import engine_errors
import json
from run_m45_v5_qa import ROOT,BASE,read,save,REPS,CHALLENGE
from m45_live_v5 import prepare_v5,FROZEN
def rel(p):return p.relative_to(ROOT).as_posix()
def main():
    natural={}; extras={}; qualified={}; modes=defaultdict(list); errors=[]; skipped=[]; signature={}
    for f in sorted(BASE.glob("*/*_runner.json"),key=lambda x:x.stat().st_mtime):
        d=read(f);m=read(f.parent/"manifest.json");v=m["version"]
        logfile=f.with_suffix(".engine.log")
        engine_faults=engine_errors(logfile.read_text("utf8"))[0] if logfile.is_file() else ["missing engine log"]
        if engine_faults:
            errors.append([rel(f),engine_faults]);continue
        if not d.get("complete") or d.get("failures"):
            errors.append([rel(f),d.get("failures")]);continue
        for e in d["results"]:
            ci=e["id"];variant=e["wave_variant"];subset=",".join(m.get("extra",[])) or "full"
            if v=="v5":
                key=(ci,variant)
                if key not in signature:signature[key]=prepare_v5(read(FROZEN/(ci+".json")),wave_variant=variant)[1]["effective_id"]
                if e.get("effective_id")!=signature[key]:skipped.append([ci,rel(f),e.get("effective_id")]);continue
            if e.get("error"):errors.append([rel(f),ci,e["error"]]);continue
            if m["suite"]=="qualification":
                if v=="v5":qualified[ci]=dict(file=rel(f),restart=e["qualification"].get("restart",{}))
                continue
            if m["suite"]=="normal" and v=="v5":
                r=e["runs"];a=[x for x in r if not x.get("intentional_fail")];u=[x for x in r if x.get("intentional_fail")]
                natural[ci]={"attempts":len(a),"wins":sum(x["phase"]=="victory" for x in a),"losses":sum(x["phase"]=="defeat" for x in a),
                    "intentional":u,"score":[[x["profile"],x["phase"],x["hp"],x.get("special_goal",{}).get("dual_hp"),len(x["waves"]),x["leaks_total"]] for x in a],"file":rel(f)}
            for x in e.get("runs",[]):
                if x.get("intentional_fail") or x.get("phase") not in ("defeat","victory"):continue
                s=x.get("special_goal",{});rows=x["waves"]; ls=[w.get("ledger",{}) for w in rows]
                summary={"v":v,"map":ci,"subset":subset,"variant":variant,"profile":x["profile"],"phase":x["phase"],"hp":x["hp"],"leaks":x["leaks_total"],"waves":len(rows),"dual":s.get("dual_hp"),
                    "E1":x.get("e1_first_wave"),"E2":x.get("e2_first_wave"),"eligible":x.get("first_affordable_wave"),"ending_food":x.get("food_end"),"initial_food":ls[0].get("opening") if ls else None,
                    "grain":{k:sum(l.get(k,0) for l in ls) for k in ("harvest","other_net","recruit","unseal","E1","E2","tools")},
                    "natural_placements":x.get("placements"),"challenge_paid_casts":x.get("challenge_paid_casts",[]),"combat_ticks":sum(w["ticks"] for w in rows),
                    "last_wave_summary":rows[-1] if rows else None,"special_goal":s,"enemy_threats":x.get("enemy_threats",{}),"file":rel(f)}
                modes[m["suite"]].append(summary)
            for key in ["retry_check","audit","growth_probe"]:
                if e.get(key):extras[ci+":"+key]={"file":rel(f),"data":e[key]}
    def latest(c,kind):
        a=[x for x in sorted(BASE.glob("native-"+c+"-"+kind+"-*/run.json"),key=lambda p:p.stat().st_mtime)];return [read(x)|{"receipt":rel(x)} for x in a]
    native={};perfs={}
    for c in REPS:
        kinds=("special","batch3","guard-size","large-treasure")
        native[c]=[x for kind in kinds for x in latest(c,kind)]
    native["Q01-A"]=latest("Q01-A","large-treasure")
    for c in ("Q13-A","Q18-A","Q30-A"):
        for n in (18,24):perfs[c+"/"+str(n)]=latest(c,"pressure"+str(n))
    totals={"map_receipts":len(natural),"maps_with_any_active_win":sum(x["wins"]>0 for x in natural.values()),"active_wins":sum(x["wins"] for x in natural.values()),"active_defeats":sum(x["losses"] for x in natural.values()),
            "intentional_defeats":sum(r["phase"]=="defeat" for x in natural.values() for r in x["intentional"]),"qualified_maps":len(qualified),"no_active_win":[c for c,x in natural.items() if not x["wins"]]}
    # Keep fixed initial-sample totals stable; expose separately all legal default
    # normal-grain wins including dedicated challenge/focus strategies.
    winning=set(ci for ci,row in natural.items() if row["wins"]>0)
    for mode in ("challenge","budget","wave","roster","focus","mechanic"):
        winning.update(row["map"] for row in modes.get(mode,[]) if row["v"]=="v5" and row["subset"]=="full" and row["variant"]=="orig" and row["phase"]=="victory")
    totals.update(maps_with_any_legal_default_win_after_extras=len(winning),no_legal_default_win_after_extras=sorted(set(natural)-winning))
    o=BASE/"latest-rollup.json";save(o,{"totals":totals,"natural":natural,"qualification":qualified,"modes":modes,"extras":extras,"native":native,"pressure":perfs,
        "historical_unmatched":skipped,"retained_failed_processes":errors,"scope":"normal campaigns are developer-run models; native captures and pressure fixtures are not natural wins or independent QA"})
    print(json.dumps(totals,ensure_ascii=False),rel(o));return o
if __name__=="__main__":main()
