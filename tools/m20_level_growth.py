"""Independent current player C witness for selected-level and workbench fixtures only.
M67 original qualification stays immutable. Match the approved 52% growth plan,
32% partner reserve, actual M19 per-tier 80% pricing from G100, never a mock wallet.
"""
import argparse,hashlib,json
from pathlib import Path
from m67_growth import ROOT,GAME,registry,BALANCED,PARTNER,ECON,GROW,NODES,POLICY,LEDGER
BASE=GAME/"tests/m67_growth.json"
OUT=GAME/"tests/m20_level_growth.json"
PRICE=GAME/"scripts/garden_guard/s7_growth.gd"
def render():
    base=json.loads(BASE.read_bytes());reg=registry();ranks={};purchases=[];spent=partner_spent=income=0
    maps={}
    for after in range(300):
        if after:income+=int(base["payouts"][after-1])
        budget=(int(base["opening"])+income)*52//100
        def buy(k,t,available):
            nonlocal spent
            v=reg[k];ls=v["levels"]
            if t>len(ls) or ranks.get(k,0)!=t-1:return 0
            step=ls[t-1];gate=int(step["gate"][1:]) if step["gate"] else 0
            c=int(step["cost"]);c=(c*4+2)//5 if gate>=100 else c
            if c>available or gate>after or (v["parent"] and not ranks.get(v["parent"])):return 0
            ranks[k]=t;spent+=c;purchases.append({"id":k,"rank":t,"cost":c,"gate":step["gate"],"after":after});return c
        if budget>spent:
            for t in range(1,4):
                for k in PARTNER:partner_spent+=buy(k,t,min(budget-spent,budget*32//100-partner_spent))
            for t in range(1,7):
                for k in BALANCED:buy(k,t,budget-spent)
        maps[f"G{after+1:03}"]={"spent":spent,"remaining":int(base["opening"])+income-spent,"ranks":ranks.copy(),"purchases":purchases.copy()}
    return {"schema":"gg.m20.developer-c/1","pricing":"M19 explicit 80% for combat talents/partner tiers gated G100 or later","scope":"developer C fixture, sequential M67 approved modeled first-clear payouts; no natural play claim","source_hashes":{p.relative_to(ROOT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in [BASE,ECON,GROW,NODES,POLICY,LEDGER,PRICE,Path(__file__)]},"maps":maps}
def main():
    a=argparse.ArgumentParser(description=__doc__);a.add_argument("--verify",action="store_true");args=a.parse_args()
    data=(json.dumps(render(),sort_keys=True,separators=(",",":"),ensure_ascii=False)+"\n").encode()
    if args.verify:
        if OUT.read_bytes()!=data:raise ValueError("Current developer C witness is stale")
    else:OUT.write_bytes(data)
    print("300 independent formal C witnesses; original M67 untouched")
if __name__=="__main__":main()
