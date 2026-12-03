"""Run short, serial S7-1B evidence batches with a fresh Godot profile per process."""

import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile

from check_assets import engine_errors
from run_s5_runtime import GODOT, ROOT


def assert_no_godot():
    if os.name == "nt":
        processes = subprocess.run(["tasklist", "/FO", "CSV", "/NH"], check=True, capture_output=True)
        if any(line.lower().startswith(b'"godot') for line in processes.stdout.splitlines()):
            raise RuntimeError("请先关闭当前 Godot 实例。")


def run_case(folder, name, extra=(), timeout=75):
    folder.mkdir(parents=True, exist_ok=True)
    report = folder / f"{name}.json"
    log = folder / f"{name}.engine.log"
    if report.exists() and json.loads(report.read_text(encoding="utf-8")).get("complete", False):
        print(f"已记录 {folder.name}", flush=True)
        return
    if report.exists() or log.exists():
        raise RuntimeError(f"保留原始证据，重跑请使用新目录：{folder}")
    assert_no_godot()
    print(f"运行 {folder.name}", flush=True)
    executable = Path(GODOT)
    direct = executable.with_name(executable.name.replace("_console.exe", ".exe"))
    with tempfile.TemporaryDirectory(prefix="garden-s7-1b-") as runtime, log.open("wb") as output:
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
            directory = Path(runtime) / key
            directory.mkdir()
            env[key] = str(directory)
        command = [str(direct if direct.is_file() else executable), "--path", str(ROOT / "game"),
                   "--headless", "--accessibility", "disabled", "--script", f"res://tests/{name}.gd",
                   "--", str(report.resolve()), "--test-user", *extra]
        result = subprocess.run(command, env=env, stdout=output, stderr=subprocess.STDOUT, timeout=timeout)
    assert_no_godot()
    logs = log.read_text(encoding="utf-8", errors="replace")
    fatal, _ = engine_errors(logs)
    if result.returncode or fatal or not report.exists():
        raise RuntimeError(f"引擎专项异常，保留日志：{log}\n{logs[-1800:]}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--stage", default="D")
    parser.add_argument("--ids", default="G099")
    parser.add_argument("--policies", default="mixed")
    parser.add_argument("--variant-dir", type=Path)
    parser.add_argument("--test", default="s7_1b_strategy_test")
    parser.add_argument("--label", default="")
    parser.add_argument("--arg", action="append", default=[])
    parser.add_argument("--batch-size", type=int, choices=range(1, 9), default=1)
    args = parser.parse_args()
    root = args.root.resolve() / args.stage
    if args.test != "s7_1b_strategy_test":
        run_case(root / (args.label or args.test), args.test, args.arg)
        return
    extra = [f"--stage={args.stage}", *args.arg]
    if args.stage == "before":
        extra.append("--previous-catalog")
    if args.variant_dir:
        extra.append(f"--variant-dir={args.variant_dir.resolve()}")
    levels = args.ids.split(",")
    for policy in args.policies.split(","):
        for offset in range(0, len(levels), args.batch_size):
            group = levels[offset:offset + args.batch_size]
            label = group[0] if len(group) == 1 else f"{group[0]}-{group[-1]}"
            suffix = f"-{args.label}" if args.label else ""
            run_case(root / f"{label.lower()}-{policy}{suffix}", args.test,
                     [*extra, f"--ids={','.join(group)}", f"--policies={policy}"])


if __name__ == "__main__":
    main()
