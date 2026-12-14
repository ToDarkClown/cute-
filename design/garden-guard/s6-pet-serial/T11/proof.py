"""T11: deterministic isolated typing trace; never attach a system input listener."""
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


def idle():
    state = subprocess.run(["tasklist", "/FO", "CSV", "/NH", "/FI", "IMAGENAME eq Godot*"],
                           capture_output=True, timeout=10)
    if state.returncode or b"godot" in state.stdout.lower():
        raise RuntimeError("Expected an idle Godot desktop")


def run(which):
    headless = which == "logic"
    out = ROOT / "tmp/checks" / ("S6-T11-" + which + "-" + str(time.time_ns()))
    out.mkdir(parents=True)
    print(out, flush=True)
    env = dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(out))
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        folder = out / key.lower()
        folder.mkdir()
        env[key] = str(folder)
    cmd = [env.get("GODOT_BIN") or "D:/godot/Godot_v4.7.2-stable_win64.exe",
           "--path", str(ROOT / "game"), "--accessibility", "disabled"]
    if headless:
        cmd += ["--headless", "--script", str(HERE / "logic.gd"), "--quit-after", "850", "--", str(out)]
    elif which == "clip":
        cmd += ["--resolution", "804x282", "--position", "-4096,-4096",
                "--script", str(HERE / "replay.gd"), "--quit-after", "390", "--", str(out)]
    else:
        pct = 100 if which == "before" else int(which)
        reference = "before" if which == "before" else str(HERE / "before.json") if pct == 100 else "-"
        cmd += ["--resolution", "268x282", "--position", "-4096,-4096",
                "--script", str(HERE / "native.gd"), "--quit-after", "370", "--", str(out), str(pct), reference]
    cmd += ["--test-user"]
    with desktop_lock():
        idle()
        code = run_guarded(cmd, env=env, logfile=out / "engine.log", timeout=88, cwd=ROOT)
        idle()
    log = (out / "engine.log").read_text("utf8", errors="replace")
    print(log[:1600], "exit", code, "stopped", flush=True)
    if code or "ERROR:" in log or json.loads((out / "result.json").read_text("utf8"))["failures"]:
        raise SystemExit("Check " + str(out))


    if which == "clip":
        sys.path.insert(0, str(HERE.parent / "P09"))
        from pack import make
        times = json.loads((out / "result.json").read_text("utf8"))["times"]
        make(out, times, 0, len(times), "rhythm.apng")


if __name__ == "__main__":
    for mode in sys.argv[1:] or ("logic", "100", "50", "300", "clip"):
        if mode not in ("logic", "clip", "50", "75", "100", "150", "200", "300", "before"):
            raise ValueError("Unknown mode")
        run(mode)
