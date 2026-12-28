"""Offline contract checks. No saves, Godot, packet directories or user state."""
from collections import Counter
from copy import deepcopy
import json,sys
from m45_contract import digest
from m67_effective import FROZEN, prepare as m67_prepare
from m8_effective import prepare as m8_prepare
from m9_effective import prepare,stage_slots,load_overlay

def denied(f):
    try: f()
    except ValueError: return
    raise AssertionError("foreign or altered input was accepted")

def run():
    totals=Counter()
    problems=[]
    for n in range(1,301):
        gid=f"G{n:03}"
        try:
            source=json.loads((FROZEN/(gid+".json")).read_bytes())
            overlay=load_overlay(gid)
            new,p=prepare(source)
            old,c=m67_prepare(source)
            assert source==old and new["scene"]==source["scene"] and new["route"]==source["route"]
            assert new["wave"]==overlay["wave"] and new["goal"].get("special",{})==(overlay["special"] or source["goal"].get("special",{}))
            expected=p["native"]
            before=c["native"]
            assert expected["actors"]["claude"]["cost"]==5 and before["actors"]["claude"]["cost"]==4
            old_actors=deepcopy(before["actors"]);old_actors["claude"]["cost"]=5
            assert expected["actors"]==old_actors
            for field in ("pad_cells","free_cells","treasure_cells","seals","entrances"):
                assert expected[field]==before[field]
            assert expected["wave_spawns"]==[w["spawns"] for w in overlay["wave"]["waves"]]
            assert p["m9"]["offer_waves"]==stage_slots(gid,len(new["wave"]["waves"]))[1]
            assert p["m9"]["route_capacity"]==stage_slots(gid,len(new["wave"]["waves"]))[0]
            assert p["effective_id"]==digest({k:v for k,v in p.items() if k!="effective_id"})
            assert "m9" not in c and p["effective_id"]!=c["effective_id"]
            totals["default_maps"]+=1
            totals["default_waves"]+=len(new["wave"]["waves"])
            totals[f'default_cap_{p["m9"]["route_capacity"]}']+=1
            if 31<=n<=99:
                alt,e=prepare(source,early_dual=True)
                assert alt==new and e["m9"]["route_capacity"]==2
                assert e["m9"]["offer_waves"][0]==1 and e["m9"]["offer_waves"][1]<len(new["wave"]["waves"])-1
                assert e["effective_id"]!=p["effective_id"]
                totals["early_dual_maps"]+=1
        except Exception as exc:problems.append((gid,str(exc)))
    source=json.loads((FROZEN/"G031.json").read_bytes())
    altered=deepcopy(source);altered["goal"]["home_cell"]=999
    for fn in (
        lambda:prepare(altered),
        lambda:prepare(source,"live",{"experiment":"m8"}),
        lambda:prepare(source,"live",{"experiment":"m9"},early_dual=True),
        lambda:prepare(source,"live",{"experiment":"m9-early-dual"}),
        lambda:m8_prepare(source,"live",{"experiment":"m9"}),
    ):
        denied(fn);totals["cross_domain_or_forged_rejections"]+=1
    print(json.dumps({"scope":"offline signature and source projection only","counts":totals,"problems":problems},ensure_ascii=False,indent=2))
    return int(bool(problems))

if __name__=="__main__":sys.exit(run())
