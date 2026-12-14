"""Isolated T12 proof; use only synthetic events and a simulated clock."""
from pathlib import Path
import json
import os
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "tools"))
from studio_guard import desktop_lock, run_guarded
import run_s5_runtime


def idle():
    proc = subprocess.run(["tasklist", "/FO", "CSV", "/NH", "/FI", "IMAGENAME eq Godot*"],
                          capture_output=True, timeout=10)
    if proc.returncode or b"godot" in proc.stdout.lower():
        raise RuntimeError("Idle Godot required")


def run(mode):
    path = ROOT / "tmp/checks" / ("S6-T12-" + mode + "-" + str(time.time_ns()))
    path.mkdir(parents=True)
    print(path, flush=True)
    env = dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(path))
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        (path / key.lower()).mkdir()
        env[key] = str(path / key.lower())
    binary = env.get("GODOT_BIN") or "D:/godot/Godot_v4.7.2-stable_win64.exe"
    if mode == "original":
        os.environ["GARDEN_GUARD_REPORT_DIR"] = str(path)
        run_s5_runtime.GODOT = binary
        with desktop_lock():
            for test, options in [("s6_typing_actors_test", ()), ("s5_typing_test", ("--simulation-only",))]:
                idle()
                run_s5_runtime.run(test, extra=options, timeout=65)
                idle()
                result = json.loads((path / (test + ".json")).read_text("utf8"))
                assert result["assertions"] and not result["failures"]
        return
    script = HERE / (mode + ".gd")
    if mode == "cadence":
        # Materialize a temporary copy: change only the old sleep-time seek,
        # retaining the actual 7,273 T11 assertions and the original evidence.
        old = (HERE.parent / "T11/logic.gd").read_text("utf8")
        if old.count("tick(25.9)") != 1:
            raise ValueError("Inspect T11 fixture")
        script = path / "cadence.gd"
        script.write_text(old.replace("tick(25.9)", "tick(view.SLEEP_AFTER - .1)"), encoding="utf8", newline="\n")
    args = [binary, "--path", str(ROOT / "game"), "--accessibility", "disabled"]
    if mode == "native":
        fixture = (HERE.parent / "T01/typing_reference.gd").read_text("utf8")
        old = fixture[fixture.index("func start()"):fixture.index("\tstart()\n\tfor i in 270:")]
        if old not in script.read_text("utf8"):
            raise ValueError("T01 awake sequence changed")
        args += ["--resolution", "268x282", "--position", "-4096,-4096"]
    else:
        args += ["--headless"]
    args += ["--script", str(script), "--quit-after", "550", "--", str(path)]
    if mode == "native":
        args.append(str(HERE.parent / "T10/accepted.json"))
    args += ["--test-user"]
    with desktop_lock():
        idle()
        code = run_guarded(args, env=env, logfile=path / "engine.log", timeout=90, cwd=ROOT)
        idle()
    log = (path / "engine.log").read_text("utf8", errors="replace")
    print(log[:1600], "exit", code, "stopped", flush=True)
    if code or "ERROR:" in log or json.loads((path / "result.json").read_text("utf8"))["failures"]:
        raise RuntimeError("Inspect " + str(path))


if __name__ == "__main__":
    modes = ("logic", "native", "cadence", "original")
    for name in sys.argv[1:] or modes:
        if name not in modes:
            raise ValueError(name)
        run(name)
