"""Isolated T14 proof; use only synthetic events and a simulated clock."""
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


def idle():
    proc = subprocess.run(["tasklist", "/FO", "CSV", "/NH", "/FI", "IMAGENAME eq Godot*"],
                          capture_output=True, timeout=10)
    if proc.returncode or b"godot" in proc.stdout.lower():
        raise RuntimeError("Idle Godot required")


def previous(mode, path):
    # Run previous snapshots with identical inputs, checks and artwork.
    # Only the host window is swapped for the actual no-focus child shell.
    source = (HERE.parent / mode / "native.gd").read_text("utf8")
    shell = (HERE / "native.gd").read_text("utf8")
    start = "\troot.position=Vector2i(-4096,-4096)"
    end = "\tEngine.max_fps=60"
    source = source[:source.index(start)] + shell[shell.index(start):shell.index(end)] + source[source.index(end):]
    source = source.replace("var view: Control", "var panel: Window\nvar view: Control")
    source = source.replace("root.add_child(view)", "panel.add_child(view)").replace("root.get_texture()", "panel.get_texture()")
    source = source.replace("view=View.new()", "if not panel.unfocusable or panel.has_focus():\n\t\tquit(2)\n\t\treturn\n\tview=View.new()")
    script = path / "prior.gd"
    script.write_text(source, encoding="utf8", newline="\n")
    return script


def run(mode):
    path = ROOT / "tmp/checks" / ("S6-T14-" + mode + "-" + str(time.time_ns()))
    path.mkdir(parents=True)
    print(path, flush=True)
    env = dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(path))
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        (path / key.lower()).mkdir()
        env[key] = str(path / key.lower())
    binary = env.get("GODOT_BIN") or "D:/godot/Godot_v4.7.2-stable_win64.exe"
    script = HERE / (mode+".gd")
    args = [binary, "--path", str(ROOT / "game"), "--accessibility", "disabled"]
    if mode in ("T12","T13"):
        script = previous(mode, path)
    if mode != "logic":
        args += ["--resolution","268x282","--position","-4096,-4096"]
    else:
        args += ["--headless"]
    args += ["--script", str(script), "--quit-after", "550", "--", str(path)]
    if mode == "T12":
        args.append(str(HERE.parent/"T10/accepted.json"))
    if mode == "T13":
        args.append(str(HERE.parent/"T13/before.json"))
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
    for name in sys.argv[1:] or ("logic","native","regress"):
        if name == "regress":
            for probe, options in [("T13",["logic"]),("T12",["logic","cadence","original"])]:
                run(probe)
                subprocess.run([sys.executable,"-B","-X","utf8",str(HERE.parent/probe/"proof.py"),*options],check=True)
        elif name in ("logic","native"):
            run(name)
        else:
            raise ValueError(name)
