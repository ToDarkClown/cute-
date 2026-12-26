"""M3 physical entrance telemetry + real-window film (private save for every command)."""
import argparse
import os
import sys
import time
from pathlib import Path
import run_s5_runtime as rt
import play_m3

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("arm", choices=["model", "p-matrix","p-real","ranged-controls", "old", "new", "fast", "slow-render"])
    parser.add_argument("--legacy-waves",action="store_true",help="Historical B1/P and original S quantities")
    args = parser.parse_args()
    if not play_m3.idle():
        parser.error("Godot already running; no test launched")
    exe = next((str(p) for p in [Path(rt.GODOT), Path("D:/godot/Godot_v4.7.2-stable_win64_console.exe")] if p.is_file()),None)
    if not exe: parser.error("set GODOT_BIN to Godot 4.7.2")
    rt.GODOT = exe
    root = rt.ROOT / "tmp/checks" / ("m32-timing-"+args.arm+"-"+str(time.time_ns()))
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(root)
    print(root, flush=True)
    try:
        if args.arm=="ranged-controls":
            for name in ["s7_chestnut_combat_test","s7_ranged_mole_test"]:
                if not play_m3.idle():raise RuntimeError("Godot did not exit")
                rt.run(name,False,[],timeout=85)
                if not play_m3.idle():raise RuntimeError("Godot did not exit")
        elif args.arm in ["model","p-matrix","p-real"]:
            rt.run("m32_timing_test", False, ["--preview","--rework"]+([] if args.legacy_waves else ["--m3-wave-floor","--scenery=B2"])+(["--"+args.arm+"-only"] if args.arm!="model" else []),timeout=220)
        else:
            arm = args.arm if args.arm in ["fast","slow-render"] else "normal"
            flags = ["--preview","--rework","--probe","--t10-growth","--t10-waves","--t10-fx","--r2-density","--r2-escort","--r2-food","--r2-hunt","--r2-ui","--r2-fx","--ranged=replace","--m3=S3","--m3-band=N","--m3-pattern=standard","--seed=13402","--m32-footage="+arm]
            if not args.legacy_waves:flags += ["--m3-wave-floor","--m3c-bench"]
            if args.arm!="old":flags += ["--m32-timing"]
            rt.run("m3_play",True,flags,timeout=90)
    finally:
        if not play_m3.idle():raise RuntimeError("Godot did not exit; stop the test series")
    return 0

if __name__=="__main__":
    sys.exit(main())

