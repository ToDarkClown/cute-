"""Open a sourced S7 formal mission or sample in an isolated preview."""
import argparse
from contextlib import nullcontext
import json
import os
from pathlib import Path
import subprocess
import tempfile

from run_s5_runtime import GODOT, ROOT


def campaign_ids():
    data = ROOT / "game/data/campaign_s7"
    world = json.loads((data / "world.json").read_text(encoding="utf-8"))
    formal = {entry["id"] for region in world["regions"] for chapter in region["chapters"]
              for entry in chapter["levels"]}
    samples = {path.stem.upper() for path in (data / "samples").glob("g*.json")}
    return formal | samples


def preview_lock():
    if os.name != "nt":
        return nullcontext()
    from studio_playtest import RUNS, desktop_lock
    RUNS.mkdir(parents=True, exist_ok=True)
    return desktop_lock()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("level", type=str.upper, metavar="G编号")
    parser.add_argument("--recruits", choices=("natural", "all"), default="natural",
                        help="按关卡正常进度开放守卫，或开放全部守卫（默认 natural）")
    parser.add_argument("--talents", choices=("zero", "full"), default="zero",
                        help="零天赋或完整天赋树（默认 zero）")
    parser.add_argument("--growth", choices=("A", "B", "C", "C-guard", "C-field", "C-tools", "D", "E", "F", "G"),
                        help="S7-1C 隔离成长档案；与旧版 --recruits / --talents 选项分开使用")
    args = parser.parse_args()
    if args.level not in campaign_ids():
        parser.error("关卡编号未登记：" + args.level)
    if args.growth and (args.recruits != "natural" or args.talents != "zero"):
        parser.error("S7-1C 成长档案自带守卫和天赋预算")

    try:
        with preview_lock():
            if os.name == "nt":
                listing = subprocess.run(["tasklist", "/FO", "CSV", "/NH"], check=True, capture_output=True).stdout
                godot_name = os.fsencode(Path(GODOT).name).lower()
                if any(row.lower().startswith((b'"godot', b'"' + godot_name + b'"'))
                       for row in listing.splitlines()):
                    parser.exit(2, "请先关闭正在运行的 Godot，再打开主线试玩。\n")

            with tempfile.TemporaryDirectory(prefix="garden-campaign-preview-") as folder:
                env = os.environ.copy()
                for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
                    destination = Path(folder) / key
                    destination.mkdir()
                    env[key] = str(destination)
                growth = ["--campaign-growth=" + args.growth] if args.growth else []
                return subprocess.run([
                    GODOT, "--path", str(ROOT / "game"), "--accessibility", "disabled", "--",
                    "--preview", "--test-user", "--campaign-level=" + args.level,
                    "--campaign-recruits=" + args.recruits, "--campaign-talents=" + args.talents,
                    *growth,
                ], env=env).returncode
    except RuntimeError as error:
        parser.exit(2, "已有工作台试玩占用前台，请结束后再启动。\n" + str(error) + "\n")


if __name__ == "__main__":
    raise SystemExit(main())
