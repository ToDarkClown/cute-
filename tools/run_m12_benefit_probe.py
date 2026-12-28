"""Signed M12 paid-route controlled probe, one headless process per invocation."""
import argparse, json, os, shutil, time
from pathlib import Path
import play_m3
import run_s5_runtime as rt
from run_m67_qa import FLAGS
from studio_guard import desktop_lock
import m11_effective, m12_effective

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--legacy", action="store_true", help="signed M11 (legacy evidence only)")
    args=parser.parse_args()
    if not play_m3.idle(): raise RuntimeError("Godot already active; stop")
    dst=rt.ROOT/"tmp/checks"/("m67-m12-benefit-"+str(time.time_ns()));dst.mkdir(parents=True)
    module=m11_effective if args.legacy else m12_effective
    _,_,cs,es=module.write_packet("G125",dst)
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(dst)
    rt.GODOT=next((str(x) for x in (rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not rt.GODOT: raise RuntimeError("Godot unavailable")
    flags=FLAGS+["--m8","--m9","--m10","--m11","--m67-evolution-evidence","--candidate-sha="+cs,"--effective-sha="+es]
    if not args.legacy: flags+=["--m12"]
    with desktop_lock():
        if not play_m3.idle(): raise RuntimeError("Godot already active; stop")
        try: rt.run("m12_benefit_probe",extra=flags,timeout=90)
        finally:
            if not play_m3.idle(): raise RuntimeError("Godot did not exit; no retry")
    result=json.loads((dst/"m12_benefit_probe.json").read_text(encoding="utf8"))
    if not result.get("complete") or result.get("failures"): raise RuntimeError(result)
    print(dst/"m12_benefit_probe.json",result["assertions"],flush=True)
if __name__=="__main__":main()
