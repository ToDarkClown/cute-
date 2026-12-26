"""Offline audit of the paired V4/V5 prize tables, *not* a battle win or a live payout.
Run: python -X utf8 tools/check_m45_v5_rewards.py --out tmp/checks/m45-v5-rewards/frozen-income.json
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
from statistics import mean, median
from collections import Counter

from m45_reward_v5 import ROOT, FROZEN, V5, V4, reward, sample

def weights(tiers):
    assert sum(n for n,_,_ in tiers)==10000
    counts=Counter()
    for i in range(10000):
        val=reward(tiers,i,123456)
        (band,)=tuple(j for j,(_,lo,hi) in enumerate(tiers) if lo<=val<=hi)
        counts[band]+=1
    before=0
    for j,(n,lo,hi) in enumerate(tiers):
        for ticket in (before,before+n-1):
            assert reward(tiers,ticket,0)==lo and reward(tiers,ticket,hi-lo)==hi
        before+=n
        assert counts[j]==n
    return [counts[j] for j in range(4)]

def audit():
    rows=[sample(json.loads(p.read_bytes())) for p in sorted(FROZEN.glob("Q??-?.json"))]
    assert len(rows)==90 and sum(len(r["items"]) for r in rows)==270
    res={"kind":"same 90 original maps, paired same UID and ticket: all boxes broken and won; not actual player earnings",
         "maps":rows,"tier_counts":{"v4":weights(V4),"v5":weights(V5["treasure"]["tiers"])},"summary":{}}
    for v,tiers in (("v4",V4),("v5",V5["treasure"]["tiers"])):
        each=[x[v] for r in rows for x in r["items"]];total=[r[v] for r in rows]
        res["summary"][v]={"theoretical_box_mean":sum(n*(l+h)/2 for n,l,h in tiers)/10000,
         "sample_box_mean":round(mean(each),3),"sample_box_range":[min(each),max(each)],
         "sample_tier_counts":[sum(lo<=i<=hi for i in each) for _,lo,hi in tiers],
         "map_all_cache_mean":round(mean(total),3),"map_all_cache_median":median(total),"map_all_cache_range":[min(total),max(total)]}
    assert all(x["v4"]==x["v5"] for r in rows for x in r["items"] if x["ticket"]>=9900)
    return res

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out",type=Path)
    args=parser.parse_args()
    result=audit()
    if args.out:
        out=args.out.resolve();out.relative_to((ROOT/"tmp/checks").resolve());out.parent.mkdir(parents=True,exist_ok=True)
        out.write_text(json.dumps(result,ensure_ascii=False,indent=1)+"\n",encoding="utf-8")
    print(json.dumps(result["summary"],ensure_ascii=False,indent=2))

