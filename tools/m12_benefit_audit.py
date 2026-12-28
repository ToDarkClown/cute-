"""Read-only M11/M12 natural-receipt audit. Aggregate flags alone cannot establish paid benefit."""
import argparse, json
from collections import Counter
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
OLD=ROOT/"tmp/checks/m11-final-serial-20261227/normal_summary/normal.json"
ROUTES=("bigmouth_bump bigmouth_cover healer_relay healer_leaf fog_corridor fog_runner "
        "bell_duet bell_watch deepseek_rebound deepseek_pool claude_fold claude_trap "
        "longneck_pierce longneck_snipe mushroom_burst mushroom_mat").split()

def read(p): return json.loads(p.read_bytes())

def load_native(p):
    data=read(p); build=read(p.parent/"model-build.json")
    if not data.get("complete") or data.get("failures") or build["start"]!=build["finish"]:
        raise ValueError(f"incomplete/error or changed model {p}")
    return data["results"], build["start"]["sha256"]

def harvest(legacy, indices):
    rows=[]
    if not indices:
        for b in read(legacy)["battles"]:
            p=ROOT/b["receipt"]; entries,sha=load_native(p)
            keys=("level","roster","policy","profile","early_dual","effective_id")
            match=[x for x in entries if all(x.get(k)==b.get(k) for k in keys)]
            if len(match)!=1 or sha!=b["model_sha"] or match[0]["result"]!=b["raw_result"]:
                raise ValueError(f"summary does not match individual native receipt: {p}")
            rows.append((match[0],p,sha))
    else:
        for ind in indices:
            idx=read(ind)
            if idx["total_jobs"]!=idx["completed_jobs"]:raise ValueError(f"incomplete index {ind}")
            for folder in idx["folders"]:
                p=Path(folder)/"m12_qa_runner.json";entries,sha=load_native(p)
                if sha!=idx["source"]["sha256"]:raise ValueError(f"signature mismatch {ind}")
                for row in entries:rows.append((row,p,sha))
    return rows

def audit(rows):
    builds={x[2] for x in rows}
    if len(builds)!=1:raise ValueError("do not pool different model signatures")
    auditrows=[]; totals={r:Counter() for r in ROUTES}; seen=set(); certified=set()
    for row,path,sha in rows:
        if not row.get("technical_pass") or row.get("intentional") or not row.get("result"):
            raise ValueError(f"non-natural or failing technical gates {path}")
        key=tuple(row.get(k) for k in ("level","profile","policy","roster","early_dual","effective_id"))
        if key in seen:raise ValueError("same native run repeated")
        seen.add(key)
        raw=row["result"]; proof=raw["evolution_contributions"]; chosen=set(raw["chosen_routes"].values())
        if any(t[4]!=4 for t in raw["evolutions"]) or raw["category"]!="normal-grain-model" or proof["violations"]:raise ValueError(f"invalid transactions, category or stage {path}")
        for route in ROUTES:
            cnt=totals[route]
            bought={int(x[3]) for x in raw["evolutions"] if x[2]==route}
            eff={k:v for k,v in proof["effects"].items() if k.split("/")[0]==route}
            aggregated=any(v["is_paid_effect"] and v["proof"]=="realized" and v["quantity"]>0 for v in eff.values())
            # First event per per-wave/overall group is actually from the recorded
            # minimum tier even in M11. Total quantity is NOT reliable before M12.
            paid_seen=[w for k,group in proof["witnesses"].items() if k.split("/")[0]==route for w in group if w["evidence"]["required_tier"]>0 and w["evidence"]["value"]>0 and w["evidence"]["proof"]=="realized"]
            wave_seen=any(v["required_tier"]>0 and v["proof"]=="realized" and v["quantity"]>0 for wave in proof["by_wave"].values() for k,v in wave.items() if k.split("/")[0]==route)
            proved=bool(paid_seen or wave_seen or aggregated)
            coded_proof=proved
            mechanical=[]
            if route=="healer_leaf" and 2 in bought:
                # Historical immutable raw facts: a medic can do this once per
                # wave at E0/E1. The second actual heal by THAT instance in
                # THAT wave is an E2 leg. No inference from grants alone.
                live=[x for k,ws in proof["witnesses"].items() if k.split("/")[0]==route for x in ws if x["evidence"]["effect"]=="leaf_rescue_heal" and x["evidence"]["proof"]=="realized" and x["evidence"]["value"]>0]
                groups={}
                for x in sorted(live,key=lambda z:(z["wave"],z["tick"])):
                    key0=(x["wave"],x["unit_id"])
                    if key0 in groups and x["tick"]>groups[key0] and x["evidence"]["observed_tier"]==2:
                        mechanical.append({"reason":"E2 second actual rescue by same medic in same wave","wave":x["wave"],"tick":x["tick"],"first_tick":groups[key0],"source":x["unit_id"],"target":x["target_id"],"healed_hp":x["evidence"]["value"]})
                    groups.setdefault(key0,x["tick"])
            proved=coded_proof or bool(mechanical)
            if coded_proof:cnt["explicit_paid_witness_or_row"]+=1
            if proved and (route not in chosen or 1 not in bought):raise ValueError(f"paid without transaction {path} {route}")
            if proved:certified.add(route)
            if route in chosen:cnt["selected"]+=1
            if 1 in bought:cnt["E1"]+=1
            if 2 in bought:cnt["E2"]+=1
            if aggregated:cnt["aggregate_paid_real"]+=1
            if proved:cnt["paid_real_lower_bound"]+=1
            if route not in chosen:state="未选择"
            elif 1 not in bought:state="已选择未购买"
            elif proved:state="已确认净收益" if aggregated else "旧整局汇总漏记，逐条或逐波已证"
            elif any(v["required_tier"]>0 and v["quantity"]>0 for v in eff.values()):
                state="付费条件有触发，无可证净收益；不能凭授予或标记反推"
            elif eff:state="已购且基础效果有记录；合法付费机会未被证明"
            else:state="已购无事件；机会未知"
            cnt[state]+=1
            auditrows.append({"map":row["level"],"roster":row["roster"],"policy":row["policy"],"profile":row["profile"],"outcome":raw["outcome"],"route":route,"bought":sorted(bought),"status":state,"receipt":path.relative_to(ROOT).as_posix(),"aggregate_paid_real":aggregated,"mechanical_witnesses":mechanical,"witnesses":[{"wave":w["wave"],"tick":w["tick"],"source":w["unit_id"],"target":w["target_id"],"required":w["evidence"]["required_tier"],"value":w["evidence"]["value"],"effect":w["evidence"]["effect"]} for w in paid_seen]})
    return {"schema":"m12.benefit-audit/1","source_sha":next(iter(builds)),"battles":len(rows),"distinct_routes_with_paid_real_lower_bound":len(certified),"by_route":totals,"records":auditrows}

def main():
    p=argparse.ArgumentParser();p.add_argument("--legacy-summary",type=Path,default=OLD);p.add_argument("--index",nargs="+",type=Path);p.add_argument("--out",type=Path)
    a=p.parse_args();result=audit(harvest(a.legacy_summary,a.index))
    print("battles",result["battles"],"routes with paid realized evidence (strict lower bound)",result["distinct_routes_with_paid_real_lower_bound"])
    for k,v in result["by_route"].items():print(k,*(v[n] for n in ("selected","E1","E2","aggregate_paid_real","explicit_paid_witness_or_row","paid_real_lower_bound")))
    if a.out:
        a.out.parent.mkdir(parents=True,exist_ok=True)
        with a.out.open("w",encoding="utf8") as f:json.dump(result,f,ensure_ascii=False,indent=1)
if __name__=="__main__":main()
