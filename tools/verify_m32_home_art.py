"""One-theme or full acceptance runner for the 31 B2 warehouse skins.
Requires real PNGs and calibrated sills. Never considers the legacy fallback a pass.
Each Godot process gets its own fresh --test-user profile; visible runs are serial.
"""
import argparse
import json
import os
import sys
import time
from pathlib import Path

import audit_m32_home_art as audit
import play_m3
import play_m3_batch2 as maps
import run_s5_runtime as rt

# Technical tests cover every map/skin and every cardinal direction. These real
# samples additionally test the native shop, current region and real camera.
SAMPLES={"spring":"P02","summer":"P03","autumn":"P01","forest":"P12","snow":"P07","ancient":"P08"}
ALL_NATIVE={"spring":["P02"],"summer":["P03","P06"],"autumn":["P01"],"forest":["P05","P12"],
            "snow":["P04","P07"],"ancient":["P08","P09"]}  # P10/P11 checked separately below

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--theme",choices=tuple(SAMPLES)+("all",),default="all")
    ap.add_argument("--visible",action="store_true",help="add serial native camera/sill/foot checks; shop test emits rendered skins")
    ap.add_argument("--only-geometry",action="store_true",help="technical & actual map/skin fits only, no purchase or window")
    ap.add_argument("--shop-refresh",action="store_true",help="refresh native purchase/skin screenshot proof; skip duplicating separate board runs")
    a=ap.parse_args()
    if a.shop_refresh and (not a.visible or a.only_geometry):ap.error("--shop-refresh requires --visible, not --only-geometry")
    themes=list(SAMPLES) if a.theme=="all" else [a.theme]
    base=rt.ROOT/"tmp"/"checks"/("M32-four-homes-"+a.theme+"-"+str(time.time_ns()))
    base.mkdir(parents=True); data=audit.audit()
    (base/"asset-inventory.json").write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding="utf8")
    print("Evidence:",base,flush=True)
    rows=[r for r in data["skins"] if Path(r["reference"]).parent.name in themes]
    if any(not (r.get("sha256") and r.get("sill_a") and r.get("sill_b")) for r in rows):
        print("Missing real artwork or sill metadata: "+", ".join(r["skin_id"]+"/"+r["facing"] for r in rows if not(r.get("sha256") and r.get("sill_a") and r.get("sill_b"))))
        return 2
    if a.theme=="all" and data["issues"]:
        print("Full inventory rejected; see asset-inventory.json");return 2
    engine=next((Path(x) for x in [rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe"] if x and Path(x).is_file()),None)
    if not engine:raise RuntimeError("Missing Godot 4.7.2; set GODOT_BIN")
    os.environ["GODOT_BIN"]=rt.GODOT=str(engine)
    tasks=[]
    def execute(label,call):
        if not play_m3.idle():raise RuntimeError("Existing Godot process: do not open a second one.")
        began=time.time_ns()
        error=""
        try:call()
        except Exception as exc:error=str(exc)
        idle=play_m3.idle()
        tasks.append(dict(label=label,started=began,finished=time.time_ns(),idle=idle,error=error,evidence=os.environ.get("GARDEN_GUARD_REPORT_DIR","")))
        (base/"index.json").write_text(json.dumps(tasks,ensure_ascii=False,indent=2),encoding="utf8")
        if not idle:raise RuntimeError("Godot did not exit: keep evidence and stop.")
        if error:raise RuntimeError(error)
    for theme in themes:
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(base/theme)
        execute(theme+"/technical-and-all-actual",lambda:rt.run("m32_home_four_test",extra=["--theme="+theme],timeout=180))
        if a.only_geometry:continue
        flags=["--home-shop"]+(["--look"] if a.visible else [])
        execute(theme+"/native-shop",lambda:maps.main([SAMPLES[theme]]+flags))
        if a.visible and not a.shop_refresh:
            for cart in ALL_NATIVE[theme]:
                execute(cart+"/native-board",lambda code=cart:maps.main([code,"--look"]))
    if a.theme=="all" and a.visible and not a.only_geometry and not a.shop_refresh:
        for code in ("P10","P11"):
            execute(code+"/basket-cart-regression",lambda code=code:maps.main([code,"--look"]))
        execute("P07/legacy-B1",lambda:maps.main(["P07","--scenery","B1","--look"]))
    print("PASS",len(tasks),"guarded runs; scope",a.theme,"visible",bool(a.visible and not a.only_geometry))
    return 0
if __name__=="__main__":raise SystemExit(main())
