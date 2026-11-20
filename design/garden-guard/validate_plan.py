"""Validate proposed document data; this does not validate the unbuilt game."""
from pathlib import Path
from collections import Counter
import hashlib
import json
import os
import re

ROOT=Path(__file__).resolve().parent
WORK=ROOT.parents[1]
p=json.loads((ROOT/"content_plan.json").read_text(encoding="utf8"))
a=json.loads((ROOT/"asset_plan.json").read_text(encoding="utf8"))
inventory=json.loads((WORK/"research/brown-bunny/review/inventory.json").read_text(encoding="utf8"))
original={e["path"]:e for e in inventory["files"]}
checks=[]


def check(name, condition):
    checks.append({"check":name,"passed":bool(condition)})
    if not condition:raise ValueError(name)


check("source-file counts",len(a["files"])==54 and sum(e["stage"]=="S1" for e in a["files"])==44)
check("unique aliases and source files",len({e["alias"] for e in a["files"]})==54 and len({e["source_path"] for e in a["files"]})==54)
for e in a["files"]:
    old=original[e["source_path"]]
    raw=(WORK/a["source_root"]/e["source_path"]).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==e["sha256"]==old["sha256"],e["source_path"]
    assert [e["width"],e["height"]]==[old["width"],old["height"]]
    assert old["decoded_frames"]==1 and "Preview" not in e["source_path"] and "dead" not in e["source_path"].lower()
    assert e["target"]=="res://assets/brown_bunny/"+e["source_path"]
check("all 54 source hashes, sizes and non-preview/non-death selections",True)
aliases={e["alias"]:e for e in a["files"]}
check("7 actors and 29 clips",len(a["actors"])==7 and sum(len(x["clips"]) for x in a["actors"])==29)
check("S1 actor and clip coverage",sum(x["stage"]=="S1" for x in a["actors"])==5 and sum(len(x["clips"]) for x in a["actors"] if x["stage"]=="S1")==21)
for actor in a["actors"]:
    assert actor["resource"]==f"res://assets/animations/garden_guard/{actor['id']}.tres"
    for clip in actor["clips"]:
        e=aliases[clip["source_alias"]]
        assert clip["frames"]*clip["cell"][0]==e["width"] and clip["cell"][1]==e["height"]
        assert e["stage"]==actor["stage"] and clip["fps"]>0 and type(clip["loop"])is bool
check("all animation frame grids and stage bindings",True)
check("generated-art counts",len(a["generated_assets"])==31 and sum(e["stage"]=="S1" for e in a["generated_assets"])==14)
check("unique planned SVG targets",len({e["target"] for e in a["generated_assets"]})==31 and all(e["target"].endswith(".svg") and e["sha256"]is None and e["status"]=="required_not_created" for e in a["generated_assets"]))
guardians={e["id"] for e in p["guardians"]}
enemies={e["id"] for e in p["enemies"]}
maps={e["id"] for e in p["maps"]}
levels={e["id"] for e in p["levels"]}
check("full-content scope",len(guardians)==4 and len(enemies)==4 and len(maps)==3 and len(levels)==9 and sum(len(l["waves"]) for l in p["levels"])==45)
check("12 upgrades and S1 exact 3 choices",len(p["upgrades"])==12 and {u["id"] for u in p["upgrades"] if u["stage"]=="S1"}=={"bite","herbs","food_bonus"})
for m in p["maps"]:
    assert len(m["paths"])==2 and len(m["pads"])in(4,6)
    assert all(0<=x<=960 and 0<=y<=540 for path in m["paths"] for x,y in path)
    assert all(path[-1]==[900,270] for path in m["paths"])
    assert len({tuple(x) for x in m["pads"]})==len(m["pads"])
for l in p["levels"]:
    assert l["map"]in maps and (l["unlock_after"]is None or l["unlock_after"]in levels)
    for w in l["waves"]:
        assert w["spawns"] and [e["at_tick"] for e in w["spawns"]]==sorted(e["at_tick"] for e in w["spawns"])
        assert all(e["enemy"]in enemies and e["lane"]in(0,1) and type(e["at_tick"])is int and e["at_tick"]>=0 for e in w["spawns"])
check("all 45 waves and map routes have closed references",True)
for stage in ("S1","S2"):
    s=p["stages"][stage]
    assert set(s["levels"])<=levels and set(s["guardians"])<=guardians and set(s["enemies"])<=enemies
    for l in p["levels"]:
        if l["id"]in s["levels"]:assert all(e["enemy"]in s["enemies"] for w in l["waves"] for e in w["spawns"])
check("stage subsets and S1 spawn support",True)
check("desktop and mission caps",p["desktop"]["supply_cap"]==3 and p["mission_assist"]["shield"]==1 and p["mission_assist"]["limit_per_mission"]==1 and not p["desktop"]["offline_progress"])
manual=(ROOT/"素材调用与登记规范.md").read_text(encoding="utf8")
master=(ROOT/"守住萝卜田_双模式开发总纲.md").read_text(encoding="utf8")
check("every source and generated target documented",all(e["source_path"]in manual for e in a["files"]) and all(e["target"]in manual for e in a["generated_assets"]))
appendix=master.split("### B.1 关卡与精确波次表",1)[1]
wave_rows=[line for line in appendix.splitlines() if re.match(r"\| L\d\d ",line)]
check("45 explicit wave rows in main document",len(wave_rows)==45)
check("no unexpanded document markers", "<!-- LEVEL_APPENDIX -->" not in master and "<!-- ASSET_APPENDIX -->" not in manual)
for path in ("执行入口.md","阶段交付清单.md","守住萝卜田_双模式开发总纲.md","素材调用与登记规范.md"):
    check("document exists: "+path,(ROOT/path).is_file())
check("two stage commands", all(f"## {stage}："in(ROOT/"执行入口.md").read_text(encoding="utf8") for stage in("S1","S2")))
report={"document_version":"GG1.0.0","passed":len(checks),"failed":0,"checks":checks,
 "source_status_counts":dict(Counter(e["old_status"] for e in a["files"])),
 "new_art_status":"31 required items not created in this documentation task",
 "not_validated":["new game implementation","new battle balance and solvability","new art appearance","real desktop windows","new save migration","user experience approval"]}
(ROOT/"validation").mkdir(exist_ok=True)
report_directory = Path(os.environ.get("GARDEN_GUARD_REPORT_DIR") or ROOT / "validation")
report_directory.mkdir(parents=True, exist_ok=True)
(report_directory / "plan_checks.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
print(json.dumps({"passed":len(checks),"failed":0,"scope":"planned data and source facts only"},ensure_ascii=False))
