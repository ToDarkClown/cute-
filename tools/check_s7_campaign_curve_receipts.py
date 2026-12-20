"""Audit the current source vs certified Godot battle receipts. Never equate a missing test to a loss."""
import argparse,collections,hashlib,json
from pathlib import Path
from statistics import median
from run_s7_campaign_curve_audit import PROJECT,ROOT,sha
def read(path):return json.loads(path.read_text(encoding="utf-8-sig"))
def evaluate(label,project=PROJECT,required=()):
    root=ROOT/"tmp/checks/campaign-curve-20261220"/label
    cert={};unverified=[];errors=[];by_id={}; summary={}
    for v in sorted((root/"batches").glob("*/verified.json")):
        inp=read(v.parent/"input.json");ver=read(v)
        if inp["harness_sha"]!=sha(project/"tests/s7_campaign_curve_audit.gd"):continue
        for k in ver["ids"]:
            for p in inp["profiles"].split(","):
                for s in inp["policies"].split(","):cert[(k,p,int(s))]=inp["level_sha"][k]
    world=read(project/"data/campaign_s7/world.json")
    entries={v["id"]:v for r in world["regions"] for c in r["chapters"] for v in c["levels"]}
    for f in (root/"raw").glob("G*-*.json"):
        r=read(f);k,p,s=r["level"],r["profile"],r["style"]
        if (k,p,s) not in cert:unverified.append(f.name);continue
        path=project/entries[k]["path"].removeprefix("res://");lev=read(path)
        if cert[k,p,s]!=r["level_sha"] or sha(path)!=r["level_sha"]:errors.append((k,p,s,"source drift"));continue
        if r.get("error") or r["phase"] not in {"victory","defeat"} or r["assist"] or r["growth"]["future_income"]: errors.append((k,p,s,"invalid"))
        if p=="A" and (r["growth"]["spent"] or r["growth"]["purchases"]):errors.append((k,p,s,"zero growth spent"))
        if k in {"G001","G002"} and (r["growth"]["spent"] or any(r["equipped"])):errors.append((k,p,s,"premature equipment/growth"))
        if ("counterraid" in lev)!=r["counterraid_present"]:errors.append((k,p,s,"raid missing"))
        if (lev.get("sluice_revision")==2)!=r["auto_sluice"]:errors.append((k,p,s,"gate missing"))
        if (k=="G028" or "frontline_outpost" in lev)!=bool(r["outpost"]):errors.append((k,p,s,"outpost presence mismatch"))
        if not (len(r["goal_hp"])==len(r["goal_hp_max"])==(2 if r["goal"]=="dual" else 1)):errors.append((k,p,s,"objective mapping"))
        if r["growth"]["spent"]!=sum(int(q["cost"]) for q in r["growth"]["purchases"]):errors.append((k,p,s,"growth ledger"))
        if r["phase"]=="victory" and r["goal"]=="harvest" and r["goal_result"] not in {"complete","success","victory"}:
            orders=lev.get("mechanics",{}).get("orders",{})
            if any(r["harvest_shipped"].get(crop,0)<n for crop,n in orders.items()):errors.append((k,p,s,"harvest incomplete"))
        by_id.setdefault(k,[]).append(r)
    for k,rs in by_id.items():
        if len(set(r["seed"] for r in rs))!=1:errors.append((k,"strategy seed mismatch"))
    summary["counts"]={p:dict(collections.Counter(r["phase"] for rs in by_id.values() for r in rs if r["profile"]==p)) for p in sorted({r["profile"] for rs in by_id.values() for r in rs})}
    summary["mode_levels"]=dict(collections.Counter(rs[0]["goal"] for rs in by_id.values()))
    complete=sorted(k for k,rs in by_id.items() if ({"A0","A1","C0","C1"}<={r["profile"]+str(r["style"]) for r in rs}))
    not_tested=sorted(set(entries)-set(complete))
    summary.update({"certified_levels":len(by_id),"complete_AC_levels":len(complete),"certified_matches":sum(map(len,by_id.values())),"missing_levels":not_tested,"required_missing":sorted(set(required)-set(complete)),"raw_not_certified_yet":unverified,"errors":errors})
    return summary
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--label",default="baseline");p.add_argument("--project",type=Path,default=PROJECT);p.add_argument("--require-complete",action="store_true");p.add_argument("--out",type=Path);a=p.parse_args()
    s=evaluate(a.label,a.project.resolve(),[f"G{x:03}" for x in range(1,301)] if a.require_complete else [])
    if a.out:a.out.write_text(json.dumps(s,indent=2,ensure_ascii=False),encoding="utf8")
    print(json.dumps({k:v for k,v in s.items() if k not in {"missing_levels","required_missing","raw_not_certified_yet"}},ensure_ascii=False,indent=2))
    raise SystemExit(bool(s["errors"] or s["required_missing"]))
