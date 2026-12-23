"""Inventory the M3-only home artwork versus the official catalog. No Godot or asset writes.
May save ONE review JSON via --report. This is not a visual QA/approval or the frozen release policy.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import struct
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
OFFICIAL = GAME / "data/s7_4_landmark_homes.json"
PREFIX = GAME / "tests/m32_home_art"
DIRS = ("west", "east", "north", "south")
def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()

def audit() -> dict:
    catalog = json.loads(OFFICIAL.read_text(encoding="utf8"))["skins"]
    assert len(catalog) == 31 and Counter(r["role"] for r in catalog) == {"default": 6, "shop": 25}
    rows, problems, used = [], [], {}
    for skin in catalog:
        ref = GAME / skin["battle_texture"].removeprefix("res://")
        base = PREFIX / skin["theme"] / ref.stem
        if sha(ref).lower() != skin["battle_texture_sha256"].lower():
            problems.append(f"changed original: {ref.relative_to(GAME)}")
        mf = base / "anchors.json"
        try:
            anchors = json.loads(mf.read_text(encoding="utf-8-sig")) if mf.exists() else {}
        except (ValueError, OSError):
            anchors = {}
            problems.append(f"invalid anchors manifest {skin['skin_id']}")
        for facing in DIRS:
            png = base / (facing + ".png")
            row = dict(skin_id=skin["skin_id"], role=skin["role"], region=skin["region_id"],
                       display_name=skin["name"], facing=facing, reference=skin["battle_texture"],
                       reference_sha256=skin["battle_texture_sha256"], candidate="res://"+png.relative_to(GAME).as_posix())
            if not png.is_file():
                problems.append(f"missing {skin['skin_id']}:{facing}")
                row["status"]="missing";rows.append(row);continue
            raw = png.read_bytes()
            if len(raw)<33 or raw[:8]!=b"\x89PNG\r\n\x1a\n" or raw[12:16]!=b"IHDR":
                row["status"]="invalid";rows.append(row);problems.append("invalid PNG "+str(png));continue
            w,h=struct.unpack(">II",raw[16:24])
            hsh=hashlib.sha256(raw).hexdigest()
            row.update(size=[w,h],sha256=hsh,
                       origin="catalog-original" if hsh==skin["battle_texture_sha256"].lower() else "new-project-directional-art",
                       status="present; see Godot/visual test for approval")
            if hsh in used:problems.append(f"duplicate {png} / {used[hsh]}")
            used[hsh]=str(png)
            md=anchors.get(facing,{})
            if not isinstance(md,dict):md={}
            a,b=md.get("a"),md.get("b")
            if not (isinstance(a,list) and isinstance(b,list) and len(a)==len(b)==2
                    and all(isinstance(n,(int,float)) and not isinstance(n,bool) for n in a+b)
                    and 0<=a[0]<w and 0<=a[1]<h and 0<=b[0]<w and 0<=b[1]<h
                    and abs(a[0 if facing in ("north","south") else 1]-b[0 if facing in ("north","south") else 1])>=4):
                problems.append(f"bad or missing sill calibration {skin['skin_id']}:{facing}")
            else:row["sill_a"]=a;row["sill_b"]=b
            rows.append(row)
    return {"scope":"M3 B2 isolated playable trial; catalog originals are read-only. Not a release license or visual acceptance.",
            "source_catalog":"game/data/s7_4_landmark_homes.json", "types":31, "targets":124,
            "default_types":6, "shop_types":25, "actual_pngs":len([x for x in rows if x.get("sha256")]),
            "skins":rows,"issues":problems}

def main() -> int:
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--report",type=Path)
    a=p.parse_args();data=audit()
    if a.report:
        a.report.parent.mkdir(parents=True,exist_ok=True)
        a.report.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
    print(f"{data['actual_pngs']}/124 images; {len(data['issues'])} missing/invalid/duplicate/original issues")
    return int(bool(data["issues"]))
if __name__ == "__main__":
    raise SystemExit(main())
