"""Publish version-keyed evidence from completed DOT QA jobs; keep active policies, injected pressure & unattended results separate."""
import json, os, time
from pathlib import Path
from check_assets import engine_errors
ROOT=Path(__file__).resolve().parents[1];BASE=ROOT/"tmp/checks/m45-v5-qa"
OUT=ROOT/"tmp/checks/m45-v5-qa-index.json"
def read(p):return json.loads(p.read_bytes())
def rel(p):return str(p.relative_to(ROOT)).replace(chr(92),"/")
def index():
    maps={}; variants={}; historical={};errors=[]
    def bucket(cid,eid,cand,variant,dest):
        return dest.setdefault(cid,{}).setdefault(eid,{"effective_id":eid,"candidate_id":cand,"variant":variant,"model":[],"native":[],"pressure":[],"evidence":[],"intentional":[],"checks":{}})
    for f in sorted(BASE.glob("*/*_runner.json"),key=lambda p:p.stat().st_mtime):
        try:d=read(f);manifest=read(f.parent/"manifest.json")
        except Exception:continue
        logfile=f.with_suffix(".engine.log")
        engine_faults=engine_errors(logfile.read_text("utf8"))[0] if logfile.is_file() else ["missing engine log"]
        if engine_faults:
            errors.append([rel(f),engine_faults]);continue
        if not d.get("complete") or d.get("failures"):errors.append(rel(f));continue
        for e,j in zip(d["results"],manifest["jobs"],strict=True):
            if e.get("error"):errors.append([rel(f),e.get("id"),e["error"]]);continue
            cid=e["id"];eid=e["effective_id"];vr=manifest["version"];var=e["wave_variant"]
            ds=historical if vr=="v4" else variants
            if manifest.get("extra"):var+=":"+",".join(manifest["extra"])
            index_id=eid+":"+var if manifest.get("extra") else eid
            b=bucket(cid,index_id,e["candidate_id"],var,ds);b["effective_id"]=eid
            b["evidence"].append(rel(f))
            if vr=="v5" and var=="orig":maps[cid]=b
            for key in ["growth_probe","audit","retry_check","qualification"]:
                if key in e:b["checks"][key]={"path":rel(f),"tag":e["tag"]}
            for r in e.get("runs",[]):
                if r.get("intentional_fail"): b["intentional"].append({"profile":r["profile"],"outcome":r["phase"],"hp":r["hp"],"retry":r["retry"],"path":rel(f)});continue
                z={k:v for k,v in r.items() if k in ["profile","hp","leaks_total","e1_first_wave","e2_first_wave","food_end","chosen_routes","guardian_metrics","route_totals","route_triggers_by_tier","first_affordable_wave","tier_unit_ticks","enemy_threats","e1_count","e2_count"]}
                z.update(outcome=r.get("phase"),waves=r.get("waves",[]),path=rel(f),tag=e["tag"],suite=manifest["suite"],variant=var)
                b["model"].append(z)
    for f in sorted(BASE.glob("native-*/run.json"),key=lambda p:p.stat().st_mtime):
        r=read(f);eff=read(ROOT/r["effective_path"]);cid=r["id"];eid=eff["effective_id"];v=r.get("variant","orig");alt=r.get("runtime_flags",{}).get("M45_CACHE_ROAD")=="1"
        if alt:v+=":optin-static-cache"
        b=bucket(cid,eid+(":optin-static-cache" if alt else ""),eff["candidate_id"],v,variants);b["effective_id"]=eid
        if not r["complete"] or r["failures"]:errors.append([rel(f),r["failures"]]);continue
        if v=="orig":maps[cid]=b
        key="pressure" if "pressure" in r else "native"
        b[key].append(r);b["evidence"].append(rel(f))
    for bucket_ in maps.values():
        rows=bucket_["model"]
        active=[r for r in rows if r["suite"]=="normal"]
        extra=[r for r in rows if r["suite"]=="challenge"]
        bucket_["challenge_grain"]={"active_wins":sum(r["outcome"]=="victory" for r in extra),"active_defeats":sum(r["outcome"]=="defeat" for r in extra),"any_legal_solution":any(r["outcome"]=="victory" for r in active+extra),"winning_profiles":[r["profile"] for r in extra if r["outcome"]=="victory"]}
        bucket_["normal_grain"]={"active_wins":sum(r["outcome"]=="victory" for r in active),"active_losses":sum(r["outcome"]=="defeat" for r in active),"other_outcomes":[r["outcome"] for r in active if r["outcome"] not in ("victory","defeat")],"intentional_losses":sum(r["outcome"]=="defeat" for r in bucket_["intentional"]),"qualified":bool(bucket_["checks"].get("qualification"))}
    def cards(versions):
        out={}
        for cid,bins in versions.items():
            out[cid]={}
            for k,b in bins.items():
                keys=["profile","outcome","hp","e1_first_wave","e2_first_wave","e1_count","e2_count","food_end","leaks_total","suite","variant","path"]
                rv=b["model"]
                out[cid][k]={"effective_id":b["effective_id"],"candidate_id":b["candidate_id"],"variant":b["variant"],"evidence":b["evidence"],
                    "stored_active_runs":len(rv),"active_wins":sum(r["outcome"]=="victory" for r in rv),"active_defeats":sum(r["outcome"]=="defeat" for r in rv),
                    "intentional_defeats":sum(r["outcome"]=="defeat" for r in b["intentional"]),"profiles":[{sk:r[sk] for sk in keys if sk in r} for r in rv],"native":b["native"],"pressure":b["pressure"],
                    "scope":"All stored rows for the exact signature, variant and flags. Same-seed repeated profiles in multiple suites are receipts, not unique campaigns or player win rate."}
        return out
    return {"schema":"m45.v5.qa-index/1","generated_at_unix":int(time.time()),"method":"developer-run; not independent QA / human play","partial":len(maps)<90,"maps":maps,"versions":cards(variants),"historical":cards(historical),"failed_processes":errors}
if __name__=="__main__":
    data=index();temp=OUT.with_suffix(".new");temp.write_text(json.dumps(data,ensure_ascii=False,separators=(",",":")),encoding="utf-8");os.replace(temp,OUT);print("Maps with local receipts:",len(data["maps"]),OUT)
