"""Opt-in Stage 3 playtest. Only the new test session is observed locally."""
import argparse
import datetime
import os
import subprocess

from run_s5_runtime import ROOT, run


def main():
    parser = argparse.ArgumentParser(description="第三阶段本机隔离试玩。关闭游戏即结束，限时 15 分钟。")
    parser.add_argument("level", nargs="?", default="G081", type=str.upper,
                        choices="G081 G082 G083 G090 G099 G100 G101 G225 G266".split())
    parser.add_argument("--growth", choices=["A", "B", "C"], default="C")
    parser.add_argument("--smoke", action="store_true", help="无窗验证启动和事件记录（G090 自动演练至首次漏怪），不作为真人试玩")
    args = parser.parse_args()
    if not args.smoke and os.name == "nt":
        probe = ("if (Get-Process Godot* -ErrorAction SilentlyContinue | "
                 "Where-Object { $_.MainWindowHandle -ne 0 }) { exit 1 }; exit 0")
        if subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", probe]).returncode:
            parser.error("请先关闭其他 Godot 窗口。")
    label = "smoke" if args.smoke else "play"
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    dest = ROOT / "tmp/checks/stage3-play" / f"{label}-{args.level}-{stamp}"
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(dest)
    flags = ["--preview", "--campaign-level=" + args.level, "--campaign-growth=" + args.growth]
    if args.smoke:
        flags.append("--stage3-smoke")
    print(f"隔离档 {args.level} / {args.growth}。仅在本地记录本局阶段、提示、阵容、技能和受损时点。"
          "不记录原始键鼠或画面。关闭窗口结束，最多 15 分钟。\n"
          f"记录：{dest / 's7_stage3_walkthrough.json'}", flush=True)
    run("s7_stage3_walkthrough", visible=not args.smoke, extra=flags, timeout=60 if args.smoke else 900)


if __name__ == "__main__":
    main()
