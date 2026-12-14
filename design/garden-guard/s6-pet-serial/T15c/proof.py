"""Isolated, serial T15c. No live capture, no non-fixture data."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "tools"))
from studio_guard import desktop_lock, run_guarded


def idle():
    proc = subprocess.run(["tasklist", "/FO", "CSV", "/NH", "/FI", "IMAGENAME eq Godot*"],
                          capture_output=True, timeout=10)
    if proc.returncode or b"godot" in proc.stdout.lower():
        raise RuntimeError("Idle Godot required")


def run(mode, previous=None):
    path = ROOT / "tmp/checks" / ("S6-T15c-" + mode + "-" + str(time.time_ns()))
    path.mkdir(parents=True)
    print(path, flush=True)
    env = dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(path))
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        (path / key.lower()).mkdir()
        env[key] = str(path / key.lower())
    binary = env.get("GODOT_BIN") or "D:/godot/Godot_v4.7.2-stable_win64.exe"
    display = mode in ("mixer","menu")
    script = HERE / ((mode if display else "logic") + ".gd")
    report = path / "appdata/GardenGuardS1/test_garden_guard_s5/save.json"
    if previous:
        # Only the main fixture just written by this run, never a user profile.
        assert previous.is_relative_to(ROOT / "tmp/checks") and previous.is_file()
        if mode == "legacy":
            report.parent.mkdir(parents=True,exist_ok=True)
            data = json.loads(previous.read_text("utf8"))
            del data["settings"]["typing_tone"]
            report.write_text(json.dumps(data,ensure_ascii=False),encoding="utf8")
        else:
            # Use the same isolated profile and the same normal lock on reboot.
            # Do not re-hash the profile to a different lock for every phase.
            report = previous
            env["APPDATA"] = str(report.parents[2])
    args = [binary, "--path", str(ROOT / "game"), "--accessibility", "disabled"]
    if display:
        args += ["--resolution","268x282","--position","-4096,-4096"]
    else:
        args += ["--headless"]
    if mode == "settings":
        script = ROOT / "game/tests/s5_audio_settings_test.gd"
    target = path / "result.json" if mode=="settings" else path
    args += ["--script",str(script),"--quit-after","900","--",str(target),mode,"--test-user"]
    with desktop_lock():
        idle()
        code = run_guarded(args,env=env,logfile=path/"engine.log",timeout=95,cwd=ROOT)
        idle()
    log = (path/"engine.log").read_text("utf8",errors="replace")
    print(log[:1320], "exit", code, "stopped",flush=True)
    if code or "ERROR:" in log or json.loads((path/"result.json").read_text("utf8"))["failures"]:
        raise RuntimeError("Inspect "+str(path))
    if not display and mode != "settings":
        shutil.copyfile(report, path / "fixture-after.json")
    return report


if __name__ == "__main__":
    for name in sys.argv[1:] or ("logic","menu","mixer","settings","regress"):
        if name == "logic":
            current = run("write")
            for phase in ("feather","paw","legacy"):
                current = run(phase,current)
        elif name in ("mixer","menu","settings"):
            run(name)
        elif name == "regress":
            subprocess.run([sys.executable,"-B","-X","utf8",str(HERE.parent/"T15b/proof.py")],check=True)
        else:
            raise ValueError(name)
