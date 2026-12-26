"""Read-only, signed mechanism-boundary receipts. Never routine/challenge rates."""
import json
from pathlib import Path
from m45_contract import ROOT,digest
from m67_qa_build import model_build
from check_assets import engine_errors
from m67_effective import load as current_load,prepare

EVIDENCE=ROOT/"tmp/checks"
SOURCES={"order":"tests/m67_order_follow.gd","reward":"tests/m67_reward_follow.gd"}
def read(p):return json.loads(p.read_bytes())
def stamp(c,e):
    m=e["m67"]
    return {"level":c["id"],"growth_profile":m["growth_profile"],"growth_id":m["growth_plan"].get("growth_id",m["growth_hash"]),"growth_hash":m["growth_hash"],
            "candidate_id":c["candidate_id"],"effective_id":e["effective_id"],
            "rules_sha":digest({"base":e["rules_sha256"],"v4":e["v4_rules_sha256"],"v5":e["trial_v5"]["source_sha256"],"m67":m["runtime_rules_sha256"]}),
            "waves_sha":digest(e["native"]["wave_spawns"])}
def linked_origin(folder,build,progress,purpose):
    # Live replay must be the exact signed prior isolated checkpoint.
    # Older probes did not write live_origin_checkpoint. Recover the
    # origin only if exactly one actual isolated checkpoint equals the
    # full signed progress, with a proved successful earlier settlement.
    if purpose=="first":
        pat="m67-chain-*-G004";report="m67_chain.json"
    elif purpose=="replay":
        pat="m67-reward-G005-*";report="m67_reward_follow.json"
    else:return None
    declared=build.get("live_origin_checkpoint")
    candidates=[(ROOT/declared).resolve()] if declared else list(EVIDENCE.glob(pat))
    valid=[]
    for prior in candidates:
        try:
            if prior.parent!=EVIDENCE.resolve() or not prior.match(pat) or prior==folder:continue
            earlier=read(prior/report)
            if not earlier["complete"] or earlier["outcome"]!="victory" or earlier["failures"] or read(prior/"progress.json")!=progress:continue
            if purpose=="replay":
                old=read(prior/"model-build.json")
                if old.get("purpose")!="first" or old.get("start")!=old.get("finish"):continue
            valid.append(prior.relative_to(ROOT).as_posix())
        except (KeyError,ValueError,TypeError,OSError):continue
    if len(valid)!=1:return None
    return {"live_origin_checkpoint":valid[0],"origin_link":"launcher-declared" if declared else "unique exact isolated signed-progress match"}
def packet(folder):
    c=read(folder/"candidate.json");e=read(folder/"effective.json")
    if not (c["id"]==c["qid"]==c["brief"]["source"]==e["id"]==e["qid"]==e["m67"]["identity"] and c["candidate_id"]==e["candidate_id"] and digest(c)==e["source_candidate_digest"] and digest({k:v for k,v in e.items() if k!="effective_id"})==e["effective_id"]):raise ValueError("mismatched signed archived map/packet")
    return c,e
def read_receipt(folder,kind):
    try:
        f=folder/("m67_"+kind+"_follow.json")
        log=f.with_suffix(".engine.log")
        if not log.is_file():return None
        engine_issues=engine_errors(log.read_text("utf8"))[0]
        raw=read(f);build=read(folder/"model-build.json");c,e=packet(folder)
        sig=stamp(c,e)
        accepted=bool(raw.get("complete") is True and raw.get("failures")==[] and raw.get("checks") and all(x.get("ok") for x in raw["checks"]) and not engine_issues)
        if any(raw.get(k)!=sig[k] for k in ("level","candidate_id","effective_id")):return None
        if kind=="order":
            if sig["growth_profile"]!="C" or build.get("identity")!=sig:return None
            rows=raw["records"]
            result={"records":rows}
        else:
            if any(build.get(k)!=sig[k] for k in ("candidate_id","effective_id")):return None
            purpose=build.get("purpose")
            if purpose in ("first","replay"):
                origin=linked_origin(folder,build,e["m67"]["progress"],purpose)
                if sig["growth_profile"]!="live" or not origin:return None
                result={"purpose":purpose,**origin,"paid":raw["paid"],"broken":raw["broken"],"preexisting":raw["preexisting"],"outcome":raw["outcome"],"hp":raw["hp"]}
            else:
                if purpose!="outpost" or sig["growth_profile"]!="C":return None
                result={"purpose":"outpost","outpost":raw["outpost"]}
        start=build.get("start");current=bool(start and start==build.get("finish") and start==model_build(SOURCES[kind]))
        # Recreate only current isolated signed data; for live, the exact
        # saved prior progress is part of the signature, not a C profile.
        cc,ce=current_load(sig["level"],"C")
        profile=sig["growth_profile"]
        if profile=="live":ce=prepare(cc,"live",e["m67"]["progress"])[1]
        same=bool(accepted and current and sig==stamp(cc,ce))
        return {**sig,**result,"kind":kind,"proof":f.relative_to(ROOT).as_posix(),"model_build":start,"matched_current":same,"scope":"independent objective-boundary fixture; not routine or challenge rate","checks":len(raw.get("checks",[])),"technical_pass":accepted,"probe_failures":raw.get("failures",[]),"engine_log":log.relative_to(ROOT).as_posix(),"engine_issue_count":len(engine_issues) if isinstance(engine_issues,(list,tuple)) else int(bool(engine_issues))}
    except (OSError,ValueError,KeyError,TypeError):return None

def objective_receipts(gid,profile="C",kind_filter=None):
    result={"current":[],"live":[],"historic":[]}
    for kind in SOURCES:
        if kind_filter is not None and kind!=kind_filter:continue
        for d in sorted(EVIDENCE.glob("m67-"+kind+"-"+gid+"-*")):
            v=read_receipt(d,kind)
            if v and v["level"]==gid:
                key=("live" if v["growth_profile"]=="live" else "current" if v["growth_profile"]==profile else "historic") if v["matched_current"] else "historic"
                result[key].append(v)
    return result

def order_current(gid="G015"):
    """QA can use only current entries' records as independent legal-order win proof."""
    return objective_receipts(gid,"C","order")

