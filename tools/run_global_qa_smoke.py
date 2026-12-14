"""Short Windows source QA across modes, followed by a real process restart.

From the repository: python -X utf8 tools/run_global_qa_smoke.py
It never imports resources, exports a build, or uses the player's save directory.
"""
import argparse
import json
import os
from uuid import uuid4

from check_assets import engine_errors
from run_s5_runtime import GODOT, ROOT
from studio_guard import run_guarded


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=GODOT)
    args = parser.parse_args()
    reports = ROOT / "tmp" / "checks"
    reports.mkdir(parents=True, exist_ok=True)
    run = reports / ("global_qa_smoke_" + uuid4().hex)
    run.mkdir()
    print(run, flush=True)
    env = dict(os.environ)
    for name in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        folder = run / name.lower()
        folder.mkdir()
        env[name] = str(folder)
    for phase, flags in (("fresh", ()), ("restore", ("--restore",))):
        log, report = run / f"{phase}.log", run / f"{phase}.json"
        command = [
            args.godot, "--path", str(ROOT / "game"), "--headless",
            "--accessibility", "disabled", "--script", "res://tests/global_qa_smoke.gd",
            "--", str(report), "--test-user", *flags,
        ]
        code = run_guarded(command, env=env, logfile=log, timeout=45, cwd=ROOT)
        output = log.read_text(encoding="utf-8", errors="replace")
        fatal, _ = engine_errors(output)
        if code or fatal or not report.is_file():
            print(output)
            return 1
        state = json.loads(report.read_text(encoding="utf-8"))
        if state["failures"] or state["checks"] <= 0 or state["restore"] != (phase == "restore"):
            print(state)
            return 1
        print(f"{phase}: {state['checks']} passed", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

