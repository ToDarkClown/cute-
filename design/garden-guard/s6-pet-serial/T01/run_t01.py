"""T01 single-shot fixture. Requires an idle Windows Godot 4.7.2 installation."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "tools"))
from studio_guard import desktop_lock, run_guarded
import run_s5_runtime


def idle():
    task = subprocess.run(["tasklist", "/FO", "CSV", "/NH", "/FI", "IMAGENAME eq Godot*"],
                          capture_output=True, timeout=8)
    if task.returncode or b"godot" in task.stdout.lower():
        raise RuntimeError("Godot is active or process state could not be checked")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--compare", type=Path, help="Existing 1x sheets and result.json; never overwritten")
    parser.add_argument("--protect-cat", action="store_true", help="Check cat only against this card's baseline")
    opts = parser.parse_args()
    if opts.protect_cat and not opts.compare:
        opts.compare = HERE / "reference"
    prior = None
    if opts.compare:
        opts.compare = opts.compare.resolve()
        prior = json.loads((opts.compare / "result.json").read_text("utf8"))
        if prior["failures"] or any(not (opts.compare / (n + "-1x.png")).is_file() for n in prior["sheets"]):
            raise ValueError("Incomplete or failed reference")
    os.chdir(ROOT)
    run_s5_runtime.GODOT = os.environ.get("GODOT_BIN") or "D:/godot/Godot_v4.7.2-stable_win64.exe"
    idle()
    out = ROOT / "tmp/checks" / ("S6-T01-" + str(time.time_ns()))
    out.mkdir(parents=True)
    print(out, flush=True)
    with desktop_lock():
        for name, extra in [("s6_typing_actors_test", ()), ("s5_typing_test", ("--simulation-only",))]:
            idle()
            os.environ["GARDEN_GUARD_REPORT_DIR"] = str(out)
            run_s5_runtime.run(name, extra=extra, timeout=60)
            idle()
            report = json.loads((out / (name + ".json")).read_text("utf8"))
            if not report.get("assertions") or report["failures"]:
                raise RuntimeError("Empty or failed test: " + name)
            print(name, report["assertions"], "exit 0, stopped", flush=True)
        env = dict(os.environ, T01_COMPARE_DIR=str(opts.compare or ""))
        for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
            location = out / key.lower()
            location.mkdir()
            env[key] = str(location)
        cmd = [run_s5_runtime.GODOT, "--path", str(ROOT / "game"),
               "--resolution", "268x282", "--position", "-4096,-4096",
               "--script", str(HERE / "typing_reference.gd"), "--accessibility", "disabled",
               "--quit-after", "400", "--", str(out / "result.json"), "--test-user"]
        if opts.protect_cat:
            cmd.append("--protect-cat")
        idle()
        code = run_guarded(cmd, env=env, logfile=out / "engine.log", timeout=40, cwd=ROOT)
        idle()
    log = (out / "engine.log").read_text("utf8", errors="replace")
    print(log[:1800], "exit", code, "stopped", flush=True)
    if code or "ERROR:" in log or not (out / "result.json").is_file():
        raise RuntimeError("Check " + str(out / "engine.log"))
    result = json.loads((out / "result.json").read_text("utf8"))
    if result["failures"] or result["changed_pixels"]:
        raise RuntimeError("Check result.json in " + str(out))
    if prior is not None:
        for key in ("engine", "adapter", "seed", "cursor", "size", "crop", "actors", "sheets", "fast_scans"):
            if result[key] != prior[key]:
                raise RuntimeError("Reference conditions changed: " + key)
        for actor in ["claude"] if opts.protect_cat else result["actors"]:
            if result["frames"][actor] != prior["frames"][actor]:
                raise RuntimeError("Clock, pose, contact trace or RGBA mismatch: " + actor)
        print("Per-slot state and pixels match:", result["compared"], flush=True)


if __name__ == "__main__":
    main()
