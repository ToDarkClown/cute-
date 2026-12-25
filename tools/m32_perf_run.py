"""S3 two-factor live benchmark. Distinct fresh test profile per visible process."""
import argparse,json,os,shutil,sys,time
from pathlib import Path
import run_s5_runtime as rt
from play_m3 import idle

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("roster",choices=["18","24","17","low"])
    p.add_argument("cell",choices=["A","B","C","D"],help="A old/old, B old+optimized, C timing only, D both")
    p.add_argument("repeat",type=int,choices=range(1,10))
    p.add_argument("--m3c",action="store_true",help="Mount the M3-C feature art on the S3 benchmark")
    p.add_argument("--legacy-waves",action="store_true",help="Explicit historical monster counts; default current minimum 15")
    a=p.parse_args()
    if not idle():raise SystemExit("Godot still active; no launch")
    rt.GODOT=next(str(q) for q in (os.environ.get("GODOT_BIN"),rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe") if q and Path(q).is_file())
    folder=rt.ROOT/"tmp"/"checks"/(("%s-perf-%s%s-r%d-%d")%("m3c-v2" if a.m3c else "m32",a.cell,a.roster,a.repeat,time.time_ns()))
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(folder)
    roster={"18":["--natural-pressure"],"24":["--stress=mixed","--late-pressure","--pressure-size=24"],"17":["--stress=same","--late-pressure","--pressure-size=17"],"low":["--m32-low","--stress=mixed","--late-pressure","--pressure-size=4"]}[a.roster]
    args=["--preview","--rework","--t10-growth","--t10-waves","--t10-fx","--r2-density","--r2-escort","--r2-food","--r2-hunt","--r2-ui","--r2-fx","--ranged=replace",
          "--m3=S3","--m3-band="+("N" if a.roster in ("18","low") else "H"),"--m3-mix=base","--m3-pattern=standard","--seed=13402","--probe","--m32-counter",*roster]
    if a.m3c:args.append("--m3c-bench")
    if not a.legacy_waves:args.append("--m3-wave-floor")
    if a.cell in ("B","D"):args.append("--m32-opt")
    if a.cell in ("C","D"):args.append("--m32-timing")
    print(folder,flush=True)
    print("Effective launch:",json.dumps(args),flush=True)
    try:rt.run("m3_play",visible=True,extra=args,timeout=150)
    finally:
        if not idle():raise RuntimeError("Godot did not exit. STOP.")
    r=json.loads((folder/"late-pressure.json").read_text("utf8"))
    assert r["wave_floor_active"] == (not a.legacy_waves), "wrong monster-count arm"
    assert r["active_queue_count"] >= 15 or a.legacy_waves, "measured wave below current minimum"
    assert r["active_queue_digest"] and r["actual_switches"], "missing real receipt"
    print(a.cell,a.roster,a.repeat, r["measured_roster"],r["combat"]["p95_ms"],r["combat"]["advance_frame_p95_ms"],r["model_tick"]["p95_us"])
if __name__=="__main__":main()
