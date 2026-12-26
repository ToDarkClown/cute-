"""Versioned isolated first-clear budget ledger. No actual game save writes.
Matches s7_3_growth_ledger.gd policy; Godot applies the public purchase APIs in the
isolated runtime, and recorded actual purchases must match this independently
calculated witness. Does NOT assume earned treasures, outposts, gardens or replays.
"""
from pathlib import Path
from hashlib import sha256
from copy import deepcopy
import re,json,argparse
from m67_reference import ROOT,GAME,INDEX,PROGRESSION,original,recruits,number,boss_for
from m45_contract import digest,canonical
ECON=GAME/"data/economy_v3.json"
GROW=GAME/"data/s7_1c_growth.json"
NODES=GAME/"scripts/garden_guard/s5_progress.gd"
POLICY=GAME/"scripts/garden_guard/s7_growth_profiles.gd"
LEDGER=GAME/"scripts/garden_guard/s7_3_growth_ledger.gd"
BALANCED=["roots","watch","bark","herbs","reach","strike","commands","aid","spore","nurture","paper","orbit","pantry","harvest_yield","sentinel","front_guard","harvest_shield"]
PARTNER=["spec_bigmouth","spec_healer","spec_mushroom","spec_claude"]
SHARE={"A":0,"C":52,"D":80}
def read(p):return json.loads(p.read_bytes())
def quote(gid):
    d=read(ECON); row=d["campaign"].get(gid,original(gid).get("economy",{}))
    first=int(row.get("first",0)); chapter=int(row.get("chapter_end",0))
    if first<=0:raise ValueError("No authentic first-clear reward "+gid)
    return {"base":first,"chapter":chapter,"replay":int(row.get("replay",0))}
def registry():
    e=read(ECON); src=read(GROW)
    s=NODES.read_text(encoding="utf8").split("const NODES := {",1)[1].split("\n}",1)[0]
    parents=dict(re.findall(r'"([a-z0-9_]+)"\s*:\s*\{[^\n]*?"parent"\s*:\s*"([a-z0-9_]*)"',s))
    assert set(parents)==set(e["talents"]), (set(e["talents"])-set(parents),set(parents)-set(e["talents"]))
    result={}
    for k,parent in parents.items():
        depth=0;p=k
        while parents[p]:
            depth+=1;p=parents[p]
        gate=src["campaign_talent_gates"].get(k,e["talent_gates"].get(str(depth),""))
        result[k]={"kind":"talents","parent":parent,"levels":[{"cost":int(e["talents"][k]),"gate":gate,"effects":{}}]+src["talents"].get(k,{}).get("levels",[])}
    for kind in ("talents","partners","garden"):
        for k,v in src[kind].items():
            if k not in result:result[k]=dict(v,kind=kind,parent="")
    return result
def produce():
    e=read(ECON);reg=registry();opening=int(e["opening"]);q={f"G{n:03d}":quote(f"G{n:03d}") for n in range(1,301)}
    actual={}
    for mode,share in SHARE.items():
        spent=partner_spent=income=0;ranks={};purchases=[];sequence=list(BALANCED);partners=list(PARTNER)
        if mode=="D":
            sequence.extend(k for k,x in reg.items() if x["kind"]=="talents" and k not in sequence)
            partners.extend(k for k,x in reg.items() if x["kind"]=="partners" and k not in partners)
        def buy(k,tier,available,after):
            nonlocal spent
            item=reg[k];xs=item["levels"]
            if tier>len(xs) or ranks.get(k,0)!=tier-1:return 0
            l=xs[tier-1];cost=int(l["cost"]);gate=l.get("gate","")
            if cost>available or (gate and number(gate)>after) or (item["parent"] and not ranks.get(item["parent"],0)):return 0
            ranks[k]=tier;spent+=cost;purchases.append({"id":k,"rank":tier,"cost":cost,"gate":gate,"after":after})
            return cost
        for after in range(300):
            if after>0:
                prev=q[f"G{after:03d}"];income+=prev["base"]+prev["chapter"]
            budget=(opening+income)*share//100
            if budget>spent:
                for tier in range(1,4):
                    for k in partners:
                        partner_spent+=buy(k,tier,min(budget-spent,budget*32//100-partner_spent),after)
                for tier in range(1,7):
                    for k in sequence:buy(k,tier,budget-spent,after)
            gid=f"G{after+1:03d}"
            rec={"id":mode,"income":income,"opening":opening,"budget":budget,"spent":spent,"remaining":opening+income-spent,"purchases":deepcopy(purchases),"ranks":dict(ranks),"simulated_after":after,"partner_spent":partner_spent,"income_source":"formal_first_clear_only","scope":"isolated projected purchasing policy; not a battle win"}
            rec["growth_id"]=digest(rec)
            actual.setdefault(gid,{"unlocked":recruits(gid),"prior_clear_count":after,"first_clear":q[gid],"base_food":original(gid)["initial_food"],"levels":{}})["levels"][mode]=rec
    return {"schema":"m67.growth/1.0","scope":"isolated planned budget, verified against native receipts independently; no assumed optional/replay income","source_hashes":{str(p.relative_to(ROOT)).replace("\\","/"):sha256(p.read_bytes()).hexdigest() for p in (ECON,GROW,NODES,POLICY,LEDGER)},"opening":opening,"payouts":[q[k]["base"]+q[k]["chapter"] for k in sorted(q)],"maps":actual}
if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--output",type=Path,default=ROOT/"game/tests/m67_growth.json");ns=a.parse_args()
    obj=produce();ns.output.parent.mkdir(parents=True,exist_ok=True);ns.output.write_bytes(canonical(obj))
    print("growth budget:",len(obj["maps"]),"maps",sum(obj["payouts"]),"base+chapter coins, excluding optional")
