"""Launch one temporary treasure trial. Close its window to end the session."""
import argparse
import os
import subprocess
import time

from run_s5_runtime import ROOT, run


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="守住萝卜田 · 隔离寻宝试玩")
    parser.add_argument("level", nargs="?", default="G017", choices=["G017", "G134"])
    parser.add_argument("--mode", choices=["original", "active", "splash"])
    args = parser.parse_args()
    mode = args.mode or ("splash" if args.level == "G134" else "active")
    if args.level == "G017" and mode == "splash":
        parser.error("只有 G134 支持蘑菇溅射")
    subprocess.run(["powershell", "-NoProfile", "-Command",
                    "if (Get-Process Godot* -ErrorAction SilentlyContinue) "
                    "{throw 'Close Godot before starting the trial'}"], check=True)
    directory = ROOT / "tmp/checks" / f"{args.level}-{mode}-play-{time.time_ns()}"
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(directory)
    print(args.level, mode, " · 试验金币不入账 · 关闭窗口结束本次试玩", directory, flush=True)
    run("treasure_play", visible=True, extra=["--preview", "--manual", args.level, mode], timeout=1500)
