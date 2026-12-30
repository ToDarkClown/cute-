"""M19: source-ledger and matched-seed before/after comparison; no Godot or save writes.
Writes only the declared M19 evidence files. Reuses the *unchanged* M17 simulator.
python -B -X utf8 tools/m19_growth_audit.py [--simulate]
"""
from __future__ import annotations
import argparse, csv, hashlib, json, sys
from collections import Counter
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
M17=ROOT/"design/garden-guard/m17"
OUT=ROOT/"design/garden-guard/m19/evidence/growth"
sys.dont_write_bytecode=True
sys.path.insert(0,str(M17/"economy-simulator"))
from extract_growth import extract_talents
from run import A, Catalog, finish

def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def dump(p,data): p.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
def main(sim):
    # Re-extract from the actual JSON/GDScript definitions. A frozen audit row
    # is a guard against silently comparing a future baseline to itself.
    _, current=extract_talents()
    with (M17/"data/talents.csv").open(encoding="utf-8-sig",newline="") as fp:
        baseline={(r["id"],int(r["rank"])):r for r in csv.DictReader(fp)}
    rows=[]
    for r in current:
        key=r["id"],r["rank"]
        previous=baseline[key]; p,g,k=r["price"],r["clear_gate"],r["category"]
        assert (p,g,k)==(int(previous["price"]),int(previous["clear_gate"]),previous["category"]),key
        eligible=k in ("talents","partners") and g>=100
        ep=(p*80+50)//100 if eligible else p
        rows.append(dict(id=key[0],rank=key[1],name=r["name"],kind=k,gate=g,old_price=p,effective_price=ep,saving=p-ep))
    assert len(rows)==len(baseline)==138
    by={k:{col:sum(r[col] for r in rows if r["kind"]==k) for col in ("old_price","effective_price","saving")}
        |{"tiers":sum(r["kind"]==k for r in rows),"discounted":sum(r["kind"]==k and bool(r["saving"]) for r in rows)}
        for k in ("talents","partners","garden")}
    assert by["talents"]["saving"]==263000 and by["partners"]["saving"]==142600 and by["garden"]["saving"]==0,by
    assert by["talents"]["effective_price"]+by["partners"]["effective_price"]==2360700
    assert sum(r["id"]=="spec_mushroom" and r["gate"]==90 and r["effective_price"]==15000 for r in rows)==1
    assert sum(r["id"]=="spec_longneck" and r["gate"]==100 and r["effective_price"]==12000 for r in rows)==1
    OUT.mkdir(parents=True,exist_ok=True)
    with (OUT/"prices-138.csv").open("w",encoding="utf-8-sig",newline="") as fp:
        w=csv.DictWriter(fp,fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)
    sources=[ROOT/"game/scripts/garden_guard/s7_growth.gd",ROOT/"game/data/s7_1c_growth.json",
        ROOT/"game/data/economy_v3.json",ROOT/"game/scripts/garden_guard/s5_progress.gd",
        ROOT/"game/scripts/garden_guard/s5_model.gd",M17/"data/talents.csv",Path(__file__).resolve()]
    dump(OUT/"prices-audit.json",{"schema":"m19.talent-price/1","scope":"independent price specification; engine actuals in separate receipt","by_kind":by,
        "price_csv_sha256":digest(OUT/"prices-138.csv"),"source_hashes":{p.relative_to(ROOT).as_posix():digest(p) for p in sources}})
    print(by,flush=True)
    if not sim:return
    # Use the same published personas and coins. Change the actual tier amounts
    # in their catalog, not the simulator's former multi-feature 'A' scenario.
    old=Catalog(); new=Catalog()
    for r in rows:
        k,n=r["id"],r["rank"]-1
        assert old.tal[k]["costs"][n]==r["old_price"]
        new.tal[k]["costs"][n]=r["effective_price"]
    plans=[("pre", old),("m19",new)]
    result={}
    for label,c in plans:
        out,_=finish(c,A,48,["0"],["A","B"])
        result[label]={r["persona"]:{key:r[key] for key in ("samples","hours","talent_pct","talent_ranks","balance","sku_count","spend_shop")}
            for r in out if r["node"]=="g300" and r["q"]=="p50"}
    assert [(result[l][p]["samples"],result[l][p]["talent_pct"],result[l][p]["balance"]) for l,c in plans for p in ("A","B")]==[
        (48,83.61,72229),(48,76.23,206852),(48,88.52,59846),(48,79.51,203305)],result
    sim_sources=[M17/"data"/n for n in ("campaign.json","growth.json","modes.json")]+[M17/"economy-simulator"/n for n in ("engine.py","run.py","assumptions.json")]
    dump(OUT/"growth-simulation.json",{"schema":"m19.matched-growth/1","g300_p50":result,"replicates":192,"seed":A["seed"],
         "input_hashes":{p.relative_to(ROOT).as_posix():digest(p) for p in sim_sources},
         "limits":"Fixed M17 catalogue (M16; excludes changing M18 stock). Fixed battle failure assumptions; not player behavior, victory rate or a prediction of actual spend."})
    print(result,flush=True)
if __name__=="__main__":
    ap=argparse.ArgumentParser();ap.add_argument("--simulate",action="store_true");main(ap.parse_args().simulate)
