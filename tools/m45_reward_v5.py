"""Read-only treasury quote for the Q reviewer; no wallet mutation or game RNG."""
from __future__ import annotations
import hashlib
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
FROZEN=ROOT/"game/tests/m45_frozen"
V5=json.loads((ROOT/"game/tests/m45_v5_reward_rules.json").read_bytes())
V4=[[9500,200,300],[400,301,1000],[90,1001,5000],[10,5001,9999]]

def reward(tiers,ticket,value):
    assert 0 <= ticket < 10000 and value >= 0
    for n,low,high in tiers:
        if ticket < n:
            return low+value%(high-low+1)
        ticket-=n
    raise ValueError("tier distribution truncated")

def sample(candidate,playable=None):
    goal=(playable or candidate)["goal"]
    items=[]
    for key in sorted(candidate["goal"]["boxes"]):
        uid=f"M45/{candidate['candidate_id']}/{candidate['brief']['source']}/{key}"
        seed=hashlib.sha256(("cache-coin-v1|"+uid).encode("utf8")).hexdigest()
        ticket=int(seed[:7],16)%10000
        value=int(seed[7:14],16)
        items.append(dict(key=key,uid=uid,footprint=goal.get("box_footprints",{}).get(key,[goal["boxes"][key]]),ticket=ticket,
            v4=reward(V4,ticket,value),v5=reward(V5["treasure"]["tiers"],ticket,value)))
    return dict(id=candidate["id"],items=items,v4=sum(x["v4"] for x in items),v5=sum(x["v5"] for x in items))

