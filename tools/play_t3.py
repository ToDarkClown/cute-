"""One isolated source trial. The default jumps to the real post-wave reward."""
import argparse
import os
import subprocess
import time

from run_s5_runtime import ROOT, run


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="T3 · 末波选牌 / 拦截爆散 / 反撞护田")
    parser.add_argument("stage", choices=["T3a", "T3b", "T3c"], type=lambda s: s.capitalize())
    parser.add_argument("--original", action="store_true", help="原版对照")
    parser.add_argument("--full", action="store_true", help="从第一波备战开始")
    args = parser.parse_args()
    subprocess.run(["powershell", "-NoProfile", "-Command",
                    "if (Get-Process Godot* -ErrorAction SilentlyContinue) "
                    "{throw 'Close Godot before starting the trial'}"], check=True)
    directory = ROOT / "tmp/checks" / f"{args.stage}-play-{time.time_ns()}"
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(directory)
    options = ["--preview", "--manual", args.stage]
    if args.original:
        options.append("--original")
    if args.full:
        options.append("--full")
    print(args.stage, "原版" if args.original else "试验", directory, flush=True)
    run("t3_play", visible=True, extra=options, timeout=1500)

