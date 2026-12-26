"""Deterministic evidence for M3-C entry/locked-cell art. Reads the actual P blueprints,
the original V2 delivery and the installed runtime manifest; does not start Godot."""
from pathlib import Path
import argparse, hashlib, json, struct

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "design/garden-guard/art-delivery/M3-B-UI"
ART = ROOT / "game/tests/m3c_art"
THEMES = ["", "spring", "summer", "autumn", "forest", "snow", "ancient"]

def audit():
    index=json.loads((ART/"index.json").read_text("utf-8-sig"))["assets"]
    specs=json.loads((SOURCE/"11_manifest/asset_manifest.json").read_text("utf-8-sig"))["assets"]
    ans={"category":{},"maps":{},"errors":[],"scope":"offline transfer, real authored paths and source timing contract; not rendered QA"}
    for cat,n,expected in [("02_spawn",82,64),("03_locked_cell",73,29)]:
        got=[]
        for item in (i for i in specs if i["category"]==cat):
            pathname=item["relative_path"]; key=pathname[:-4]
            klass="sheet_alternate" if "/anim_" in key else "reserve"
            actual=ART/pathname
            if key in index:
                klass="runtime"
                if not actual.is_file() or (SOURCE/pathname).read_bytes()!=actual.read_bytes():
                    ans["errors"].append("absent/changed runtime: "+key)
                elif item["anim_strip_layout"]!="single":
                    data=actual.read_bytes()
                    w,h=struct.unpack(">II",data[16:24]);count=int(item["anim_frames"])
                    if count>1 and w%count:ans["errors"].append("unaligned sheet: "+key)
            elif actual.exists():
                ans["errors"].append("unregistered install: "+key)
            got.append(klass)
        ans["category"][cat]={k:got.count(k) for k in ["runtime","sheet_alternate","reserve"]}
        if len(got)!=n or got.count("runtime")!=expected:ans["errors"].append(cat+" count mismatch")
    # B1/B2 deliberately share the frozen P routes; theme art does not add a lane.
    src=(ROOT/"game/tests/m32_blueprints.gd").read_text("utf-8-sig").split("const ROWS = ",1)[1].split("\n## region",1)[0]
    table=json.loads(src.replace(",\n}","\n}"))
    for sample,r in table.items():
        theme=THEMES[r["z"]];ports={}
        for lane,path in enumerate(r["P"]):
            (x,y),(bx,by)=path[:2];d=(max(-1,min(1,bx-x)), max(-1,min(1,by-y)))
            side="west" if x==0 else "east" if x==14 else "north" if y==0 else "south" if y==7 else "interior"
            k=f"{x},{y}"; port=ports.setdefault(k,{"direction":d,"lanes":[],"side":side})
            port["lanes"].append(lane)
            if port["direction"]!=d:ans["errors"].append(sample+" shared cell has ambiguous first segment")
            needed=[f"02_spawn/interior/spawn_interior_{theme}"] if side=="interior" else [f"02_spawn/edge/{theme}/spawn_edge_{theme}_{side}"+suffix for suffix in ["","_dormant"]]
            if not all(a in index for a in needed):ans["errors"].append(sample+" lacks actual gate texture")
        if sample=="P06" and sorted(p["lanes"] for p in ports.values())!=[[0,2],[1,3]]:
            ans["errors"].append("P06 four lanes do not resolve to two mouths")
        ans["maps"][sample]={"lane_count":len(r["P"]),"physical":ports,"sealed_cells":r["seals"]}
    return ans

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--out",type=Path); ns=p.parse_args()
    report=audit()
    if ns.out:
        target=ns.out.resolve()
        if not target.is_relative_to((ROOT/"tmp/checks").resolve()):raise SystemExit("QA evidence must be inside tmp/checks")
        target.parent.mkdir(parents=True,exist_ok=True);target.write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding="utf-8")
    print(json.dumps({"category":report["category"],"maps":len(report["maps"]),"lanes":sum(m["lane_count"] for m in report["maps"].values()),"physical":sum(len(m["physical"]) for m in report["maps"].values()),"errors":report["errors"]},ensure_ascii=False))
    raise SystemExit(bool(report["errors"]))
