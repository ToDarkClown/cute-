"""Q presentation revision only; production geometry and native rules are immutable."""
import hashlib
from pathlib import Path
from m45_contract import canonical,digest
import m45_effective as stable
SCHEMA="q-target-words/1"

def basket_names(a,b):
    dx=b%15-a%15;dy=b//15-a//15
    if abs(dx)>=abs(dy) and dx:
        return ["左筐","右筐"] if dx>0 else ["右筐","左筐"]
    return ["上筐","下筐"] if dy>0 else ["下筐","上筐"]

def project_candidate(candidate,original_range=False,legacy_labels=False):
    e=stable.project_candidate(candidate,original_range=original_range)
    s=e["goal"]["special"]
    if legacy_labels or s["kind"] not in ("dual","counterraid"):return e
    rows=[]
    if s["kind"]=="dual":
        names=basket_names(*s["home_cells"])
        for m in s["markers"]:
            lane=int(m["lane"]);m["label"]=names[lane]
            rows.append(dict(id=m["id"],lane=lane,cell=m["cell"],name=names[lane],label=names[lane]))
        pressure=[]
        for spawns in e["native"]["wave_spawns"]:
            counts=[sum(row["lane"]==i for row in spawns) for i in range(2)]
            pressure.append("两筐同时承压" if abs(counts[0]-counts[1])<=1 else names[0 if counts[0]>counts[1] else 1]+"压力较高")
    else:
        pressure=None
        enemies={"shell_thrower":"果壳投手","burrow_mole":"掘地小鼹鼠"}
        effective_by_id={v["id"]:v for v in e["native"]["counterraid"]}
        for m in s["markers"]:
            native=effective_by_id[m["id"]];lane=int(m["lane"])
            name=f"{lane+1}号窝";route=f"{lane+1}号入口"
            m["label"]=f"{name} · {enemies[native['enemy']]}×{native['count']}"
            rows.append(dict(id=m["id"],lane=lane,cell=m["cell"],name=name,route=route,label=m["label"]))
    legacy=e.pop("effective_id")
    e["presentation"]={"schema":SCHEMA,"source_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
                       "legacy_effective_id":legacy,"targets":rows,"scope":"Display labels only; native field and frozen source remain unchanged."}
    if pressure is not None:e["presentation"]["pressure"]=pressure
    e["effective_id"]=digest(e)
    return e

def write_snapshot(candidate,evidence,original_range=False):
    data=canonical(project_candidate(candidate,original_range=original_range))
    with (Path(evidence)/"effective.json").open("xb") as f:f.write(data)
    return hashlib.sha256(data).hexdigest()

def view_as_candidate(candidate,projection):
    v=stable.view_as_candidate(candidate,projection)
    if "presentation" not in projection:return v
    p=projection["presentation"];v["presentation"]=p
    by_id={r["id"]:r for r in p["targets"]}
    kind=v["goal"]["special"]["kind"]
    if kind=="dual":
        for target in v["scene"]["home"].get("targets",[]):
            target["label"]=by_id[target["id"]]["name"]
    if kind=="counterraid":
        for target in v["wave"].get("special",{}).get("source_target_spec",[]):
            words=by_id[target["id"]]
            target["name"]=words["name"];target["route"]=words["route"]
    return v
