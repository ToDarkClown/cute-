"""Read-only source identity and actual native reference inputs for isolated M6/M7."""
from pathlib import Path
from functools import lru_cache
from hashlib import sha256
from copy import deepcopy
import json
ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/"game"
DATA=GAME/"data/campaign_s7"
def read(p):return json.loads(p.read_bytes())
PROGRESSION=read(DATA/"progression.json")
WORLD=read(DATA/"world.json")
INDEX={l["id"]:l for r in WORLD["regions"] for c in r["chapters"] for l in c["levels"]}
BOSS_ADDITIONS={25:("iron_shell",270,"shell_slime"),75:("bramble_caller",485,"slime"),125:("lantern_warden",944,"shell_slime"),178:("frost_ram",800,"roller"),225:("furrow_ram",930,"roller"),285:("root_caller",1110,"slime")}
@lru_cache(None)
def original(gid):
    if isinstance(gid,int):gid=f"G{gid:03d}"
    row=INDEX[gid]
    p=GAME/row["path"].removeprefix("res://")
    return read(p)
def number(gid):return int(gid[1:]) if isinstance(gid,str) else int(gid)
def recruits(gid):
    n=number(gid)
    return PROGRESSION["initial"]+[k for k,v in PROGRESSION["recruit_after"].items() if number(v)<n]
@lru_cache(None)
def _templates():
    refs=[read(ROOT/"game/tests/m45_reference"/f"Q{i:02d}.json") for i in range(1,9)]
    enemies={}
    for r in refs:enemies.update(r["enemies"])
    # Native sample snapshots contain exact effective movement and foot widths.
    assert {"slime","armadillo","shell_slime","sprout_slime","roller","herb_snail","burrow_mole","shell_thrower","chestnut_slinger","clover_medic","frost_moth","wind_hare","brass_beetle"}<=enemies.keys()
    return refs,enemies
def boss_for(gid):
    n=number(gid);o=original(gid)
    spec=o.get("mechanics",{}).get("boss")
    if spec:
        r=deepcopy(spec)
        r["enemy"]=next(s["enemy"] for w in o["waves"] for s in w["spawns"] if s.get("boss"))
        r["origin"]="formal_identity"
    elif n in BOSS_ADDITIONS:
        i,h,e=BOSS_ADDITIONS[n]
        r={"id":i,"hp":h,"enemy":e,"tactics_revision":1,"origin":"new_isolated_node"}
    else:return None
    # User explicitly retained lantern's approved 944 and .60. Other identities retain
    # their authored force or the above distinct trial values; their charge/summon need no uniform nerf.
    r["original_hp"]=int(r["hp"])
    if r["id"]=="lantern_warden":r.update(hp=944, speed_multiplier=.60)
    elif r["id"] in ("furrow_ram","frost_ram"):r["speed_multiplier"]=.82
    elif r["id"] in ("bramble_caller","root_caller"):r["speed_multiplier"]=.85
    else:r["speed_multiplier"]=.78
    return r
def reference_for(gid,*,goal=None):
    """Q-shaped reference with original G identity, legal roster, original base food and waves.
    Ranges remain UNTRANSFORMED (use existing effective_base_v4 once).
    Actor stats come from real V5-source recorded model snapshots, not a simulated win.
    """
    n=number(gid);gid=f"G{n:03d}";o=original(gid);refs,enemies=_templates()
    kind=goal if isinstance(goal,str) else (goal or {}).get("kind")
    ix={"counterraid":3,"sluice":4,"dual":5,"escort":6,"boss":7,"outpost":1}.get(kind,0 if n<100 else 2)
    r=deepcopy(refs[ix]); r.update(id=gid,source=gid,sample=gid,food=o["initial_food"], waves=deepcopy(o["waves"]),enemies=deepcopy(enemies),mechanic_spec=deepcopy(o),source_identity=INDEX[gid], scope="M67 source identity; reference stats observed on native Q, actual growth purchases are replayed by Godot")
    actors=r["actors"]
    for actor,data in actors.items():
        data["unlocked"]=actor in recruits(gid)
        if "highground" not in o.get("enabled_terrain",[]):data["high_radius"]=data["radius"]
    r["boss_spec"]=boss_for(gid)
    return r
