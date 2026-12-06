"""Validate installed S5-2 data without touching approval baselines or game data."""
import argparse
import hashlib
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def check(root=ROOT):
    def read(path):return json.loads((root/path).read_text(encoding="utf-8-sig"))
    spec=read("design/garden-guard/balance_v2/balance_spec.json")
    runtime=read("game/data/s5_balance_v2.json")
    proposal=read("design/garden-guard/balance_v2/campaign_proposal.json")
    presentation=read("tools/policy_garden_guard_s5_guardian_refresh.json")["balance_text"]
    failures=[];assertions=0
    def expect(ok,label):
        nonlocal assertions
        assertions+=1
        if not ok:failures.append(label)
    expect(runtime.get("revision")=="S5-2" and runtime.get("status")=="runtime_v2","version")
    blocking = runtime.get("single_block_rules")
    expect(isinstance(blocking, dict), "S7-3C blocking snapshot")
    if isinstance(blocking, dict):
        expect(blocking.get("revision") == "S7-3C", "blocking revision")
        cap = blocking.get("bigmouth_capacity")
        expect(type(cap) is int and cap == 1, "single-target Bigmouth capacity")
        expect(blocking.get("excluded_upgrades") == ["double_block"], "obsolete blocking upgrade")
        expect(blocking.get("excluded_forms") == ["bigmouth_bastion"], "obsolete blocking form")
    for kind in ["guardians","enemies"]:
        expect(len(runtime[kind])==8,kind+" count")
        indexed={row["id"]:row for row in runtime[kind]}
        for design in spec[kind]:
            row=indexed.get(design["id"],{})
            for key,value in design.items():
                if kind=="guardians" and design["id"] in presentation:
                    labels=presentation[design["id"]]
                    if key=="name":value=labels["name"]
                    elif key=="skill":value={**value,"name":labels["skill_name"]}
                expect(row.get(key)==value,kind+" "+design["id"]+" "+key)
    nodes=set(re.findall(r'^\t"([a-z_]+)":\s*\{',(root/"game/scripts/garden_guard/s5_progress.gd").read_text(encoding="utf-8"),re.M))
    expect(bool(nodes) and set(runtime["talent_mapping"])==nodes,"all legacy talent nodes mapped")
    for row in runtime["guardians"]:
        expect(row["interval_ticks"]>0 and row["cost"]>=2 and row["hp"]>0,"positive guardian values "+row["id"])
    expect(all(0<=e["physical_resist_pct"]<=60 and 0<=e["arcane_resist_pct"]<=60 for e in runtime["enemies"]),"resistance caps")
    waves=0;sync=0;direct=[];potential=[]
    for planned in proposal["levels"]:
        level=read(f"game/data/campaign100/{planned['id'].lower()}.json")
        expect(level.get("balance_revision")=="S5-2" and level.get("schedule_revision")=="authored_v2",level["id"]+" version")
        expect(level["hp_multiplier"]==planned["hp_multiplier"] and level["initial_food"]==planned["initial_food"],level["id"]+" budget")
        expect(level["waves"]==planned["waves"],level["id"]+" exact authored queue")
        lane_count=len(level["recipe"]["variants"][0]["paths"])
        for wave in level["waves"]:
            waves+=1;spawns=wave["spawns"];direct.append(len(spawns))
            entities=len(spawns)+2*sum(s["enemy"]=="sprout_slime" for s in spawns);potential.append(entities)
            expect(entities<=56,level["id"]+" potential entities")
            expect(spawns[0]["at_tick"]==0,level["id"]+" first zero")
            expect(all(isinstance(s["at_tick"],int) and 0<=s["lane"]<lane_count for s in spawns),level["id"]+" integer clock / valid lane")
            expect([s["at_tick"] for s in spawns]==sorted(s["at_tick"] for s in spawns),level["id"]+" stable time order")
            first={}
            for spawn in spawns:first.setdefault(spawn["lane"],spawn["at_tick"])
            sync+=len(set(first.values()))==1
    expect(waves==516 and len(proposal["levels"])==100,"100 levels / 516 waves")
    expect(sync<100,"staggered multi-lane scheduling")
    hashes={}
    for pattern in ["game/scripts/garden_guard/s5_balance*.gd","game/scripts/garden_guard/s5_combat*.gd","game/data/s5_balance_v2.json","game/data/campaign100/*.json"]:
        for path in sorted(root.glob(pattern)):hashes[path.relative_to(root).as_posix()]=hashlib.sha256(path.read_bytes()).hexdigest()
    return {"complete":True,"assertions":assertions,"failures":failures,"levels":100,"waves":waves,"direct_count_range":[min(direct),max(direct)],"max_potential_entities":max(potential),"same_time_first_spawns":sync,"source_sha256":hashes,"scope":"installed data, identities and numeric invariants; gameplay requires Godot trajectory reports"}


def main():
    parser=argparse.ArgumentParser();parser.add_argument("--report",type=Path,default=ROOT/"tmp/checks/s5_balance_data.json");args=parser.parse_args()
    result=check();args.report.parent.mkdir(parents=True,exist_ok=True);args.report.write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(json.dumps({k:v for k,v in result.items() if k!="source_sha256"},ensure_ascii=False))
    raise SystemExit(1 if result["failures"] else 0)

if __name__=="__main__":main()
