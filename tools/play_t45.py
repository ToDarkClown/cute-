"""Launch one isolated, four-wave source trial. No export or persistent save."""
import argparse
import os
import subprocess
import time

from run_s5_runtime import ROOT, run


def main():
    parser = argparse.ArgumentParser(description="守住萝卜田 · 培养与寻宝试玩")
    parser.add_argument("level", nargs="?", default="G017", type=str.upper, choices=["G017", "G134"])
    parser.add_argument("--mode", type=str.upper, default="E", choices=list("ABCDE"),
                        help="A 原版 / B 单人培养 / C 搭档 / D 搭档培养 / E 搭档培养寻宝")
    parser.add_argument("--inherit", action="store_true", help="同类新招伙伴可继承一次")
    parser.add_argument("--empty", action="store_true", help="取消推荐阵容和预种菜")
    args = parser.parse_args()
    subprocess.run(["powershell", "-NoProfile", "-Command",
                    "if (Get-Process Godot* -ErrorAction SilentlyContinue) "
                    "{throw 'Close Godot before starting the trial'}"], check=True)
    directory = ROOT / "tmp/checks" / f"T45-{args.level}-{args.mode}-{time.time_ns()}"
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(directory)
    options = [args.mode, args.level, "--preview", "--manual"]
    if args.inherit:
        options.append("--inherit")
    if args.empty:
        options.append("--empty")
    print(args.level, args.mode, "隔离试玩 · 单次限时 25 分钟 · 关闭游戏后再开下一局", directory, flush=True)
    run("t45_play", visible=True, extra=options, timeout=1500)


if __name__ == "__main__":
    main()
