"""Summarize exact model builds, candidate identities and actual outcomes. No Godot."""
import argparse,json
from collections import Counter,defaultdict
from functools import lru_cache
from pathlib import Path
from run_m67_qa import BASE,ROOT,FROZEN,read,stamp,load,model_build,engine_errors

def summary():
    build=model_build();levels={};history=[];broken=[];mixed=[];now={};total=list(sorted(FROZEN.glob("G[0-9][0-9][0-9].json")))
    def expected(g,p):
        k=(g,p)
        if k not in now:
            c,e=load(g,p);now[k]=stamp(g,p,c,e)
        return now[k]
    for path in sorted(BASE.glob("batch-*/m67_qa_runner.json")):
        loc=path.parent.name
        try:
            d=read(path);j=read(path.parent/"manifest.json")
            log=path.with_suffix(".engine.log")
            if not d["complete"] or d["failures"] or not log.exists() or d["jobs_total"]!=len(j["jobs"]) or d["jobs_done"]!=d["jobs_total"]:
                broken.append([loc,"incomplete"]);continue
            fatal,_=engine_errors(log.read_text("utf8"))
            if fatal:broken.append([loc,"engine errors",str(fatal)[:200]]);continue
            bfile=path.parent/"model-build.json";b=read(bfile) if bfile.is_file() else {}
            if not b or b.get("start")!=b.get("finish") or b.get("finish")!=build:
                mixed.append([loc,"no or stale native build",len(j["jobs"])]);continue
            for a,r in zip(j["jobs"],d["results"],strict=True):
                from m67_sluice_qa import valid_projection
                r=valid_projection(path.parent,r)
                g,p=r["level"],r["growth_profile"];st=expected(g,p)
                if any(r.get(k)!=v or a.get(k)!=v for k,v in st.items() if k!="growth_hash") or a.get("growth_hash")!=st["growth_hash"]:
                    history.append([loc,g,p,"signature"]);continue
                x=levels.setdefault(g,dict(goal=r.get("goal_kind"),profiles={},references={}))
                prof=x["profiles"].setdefault(p,dict(loaded=False,qualified=False,attempts=[],errors=[],intentional=[]))
                if not r["technical_pass"] or not r.get("loaded"):
                    prof["errors"].append([loc,r.get("gate_failures"),r.get("loaded")])
                    if r.get("runs"):
                        # A real win/loss in a mixed job is valuable evidence, but
                        # is not a fully accepted ordinary job. Never count prep,
                        # an unstartable next wave or an engine rejection as a defeat.
                        prof.setdefault("mixed_job_facts",[]).append({"proof":loc,"gate_failures":r.get("gate_failures",[]),
                            "observations":[{"strategy":z.get("profile"),"phase":z.get("outcome"),"hp":z.get("hp"),"food":z.get("food_end"),
                                "retry":z.get("retry"),"errors":z.get("gate_failures",[]),
                                "event":("real_terminal_sibling_not_in_ordinary_totals" if z.get("outcome") in ("victory","defeat") and not z.get("gate_failures") else "not_a_confirmed_terminal_outcome")}
                                for z in r["runs"]]})
                    continue
                prof["loaded"]=True
                if "qualification" in r:
                    q=r["qualification"];prof["qualified"]=True
                    if r.get("qualification_resolution"):prof["qualification_resolution"]=r["qualification_resolution"]
                    prof["waves"]=[{k:w[k] for k in ("wave","actual","same_mouth","unforced_severe_pairs","first_tick","last_tick")} for w in q["waves"]]
                    x["references"]["qualification"]=loc
                    if q["boss"]:prof["boss"]=q["boss"]
                if r.get("order_retry_resolution"):prof["order_retry_resolution"]=r["order_retry_resolution"]
                for z in r.get("runs",[]):
                    fields=("profile","category","outcome","hp","waves_cleared","food_end","e1_count","e2_count","e1_first_wave","e2_first_wave","leaks_total","special_goal","retry")
                    prof["attempts"].append({**{k:z.get(k) for k in fields},"proof":loc,"errors":z.get("gate_failures",[]),"battle_ticks":sum(int(w.get("ticks",0)) for w in z.get("waves",[]))})
                if "intentional" in r:prof["intentional"].append([loc,r["intentional"]])
                x["references"]["last_load_"+p]=loc
        except (FileNotFoundError,ValueError,KeyError,TypeError) as ex:broken.append([loc,str(ex)[:140]])
    # Native goal (for instance 'survive') and actual frozen map mechanism
    # (for instance 'boss' or 'counterraid') are deliberately separate.
    for f in total:
        if f.stem in levels: levels[f.stem]['mechanism']=read(f)['goal']['kind']
    counts={};gaps={}
    for p in ("C","A","D"):
        stats=Counter();missing=defaultdict(list)
        for f in total:
            g=f.stem;r=levels.get(g,{}).get("profiles",{}).get(p,{})
            for k,ok in (("loaded",r.get("loaded")),("qualified",r.get("qualified")),("actual_battle",r.get("attempts")),("victory",any(z["outcome"]=="victory" for z in r.get("attempts",[])))):
                if ok:stats[k]+=1
                else:missing[k].append(g)
            for z in r.get("attempts",[]):stats["run_"+str(z["outcome"])]+=1
            stats["technical_issues"]+=len(r.get("errors",[]))
        counts[p]=dict(stats);gaps[p]=dict(missing)
    from m67_review_receipts import specialized_current
    import re
    specialized={}; winners={g for g,x in levels.items() if any(r["outcome"]=="victory" for r in x.get("profiles",{}).get("C",{}).get("attempts",[]))}
    for folder in sorted(BASE.parent.glob("m67-*G[0-9][0-9][0-9]-*")):
        if not any(folder.glob("*counterstrategy.json")) and not (folder/"m67_authored_order_recovery.json").is_file():continue
        match=re.search(r"G[0-9]{3}",folder.name)
        if not match or match[0] in specialized:continue
        group=specialized_current(match[0])
        rows=[{k:r.get(k) for k in ("strategy","outcome","hp","objective","proof","group","gate_failures")} for r in group["challenge"]]
        if any(r["outcome"]=="victory" and not r["gate_failures"] for r in rows):winners.add(match[0])
        specialized[match[0]]={"current":rows,"historical_count":len(group["historic"])}
    # Independent same-budget G015 order success is valid feasibility, not
    # another routine victory or record of the natural evolution ledger.
    from m67_review_receipts import order_current
    order=order_current("G015");objective={}
    for r in order.get("current",[]):
        if not r.get("technical_pass") or not r.get("matched_current"):continue
        rows=[{k:v for k,v in row.items() if k not in ("budget","goal")} for row in r["records"]]
        objective.setdefault("G015",[]).append({"proof":r["proof"],"records":rows})
        if any(z.get("resolved")=="victory" and not any(z["missing"].values()) for z in rows):winners.add("G015")
    counts["C"]["maps_with_verified_routine_or_distinct_specialist_victory"]=len(winners)
    qualified=[r for x in levels.values() if (r:=x['profiles'].get('C',{})).get('qualified')]
    wavebar={'maps':len(qualified),'waves':sum(len(r.get("waves",[])) for r in qualified),
             'direct':sum(w['actual'] for r in qualified for w in r['waves']),
             'same_mouth':sum(w['same_mouth'] for r in qualified for w in r['waves']),
             'unforced_first84_pairs':sum(len(w['unforced_severe_pairs']) for r in qualified for w in r['waves']),
             'min_direct':min((w['actual'] for r in qualified for w in r['waves']),default=None)}
    bosses={g:x['profiles'].get('C',{}).get('boss',{}).get('spawn_observations',[]) for g,x in levels.items() if x.get('mechanism')=='boss'}
    return {"objective_independent":objective,"wave_qualification":wavebar,"boss_observation":bosses,"specialist_separate":specialized,"schema":"m67.qa-aggregate/1","scope":"Only matching native build+map+rules+waves+growth, no reused Q outcomes. Purposeful neglect, artificial stress and real owner gameplay are not ordinary model wins.","model_build":build,"frozen_count":len(total),"counts":counts,"gaps":gaps,"levels":levels,"unusable_batches":broken,"prior_native_builds":mixed,"prior_packets":history}
def main():
    parser=argparse.ArgumentParser();parser.add_argument("--out",action="store_true");args=parser.parse_args()
    d=summary()
    print(json.dumps({k:d[k] for k in ("model_build","frozen_count","counts")},ensure_ascii=False))
    if args.out:
        import time
        out=BASE/("actual-summary-%d.json"%time.time_ns());out.write_text(json.dumps(d,ensure_ascii=False,separators=(",",":")),"utf8");print(out)
if __name__=="__main__":main()
