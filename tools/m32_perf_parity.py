"""Bounded isolated headless checks for M3 optimization equivalence."""
from pathlib import Path
import argparse,os,time
import run_s5_runtime as rt
from play_m3 import idle
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--new-timing",action="store_true");cfg=p.parse_args()
 if not idle():raise SystemExit("Godot active: no launch")
 rt.GODOT=next(str(p) for p in [rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe"] if p and Path(p).is_file())
 folder=rt.ROOT/"tmp"/"checks"/("m32-perf-parity-"+str(time.time_ns()))
 os.environ["GARDEN_GUARD_REPORT_DIR"]=str(folder)
 print(folder,flush=True)
 try:rt.run("m32_perf_parity",False,["--preview","--rework"]+(["--m32-timing"] if cfg.new_timing else []),timeout=150)
 finally:
  if not idle():raise RuntimeError("Godot has not exited")
