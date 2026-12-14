"""Run from the project root, never on a real profile. Optional --native is a directed PostMessage, not mouse hardware."""
import json
import os
from pathlib import Path
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0,str(ROOT / "tools"))
from studio_guard import desktop_lock,run_guarded

def idle():
    task = subprocess.run(["tasklist","/FO","CSV","/NH","/FI","IMAGENAME eq Godot*"],capture_output=True)
    if task.returncode != 0 or b"godot" in task.stdout.lower():
        raise RuntimeError("An engine process is active or status cannot be checked")

if __name__ == "__main__":
    native = sys.argv[1:] == ["--native"]
    mirror = sys.argv[1:] == ["--win10-geometry"]
    if not native and not mirror and sys.argv[1:]:
        raise SystemExit("Pass either --native or --win10-geometry")
    idle()
    label = "native" if native else ("mirror" if mirror else "matrix")
    out = ROOT / "tmp/checks" / ("S6-P01-" + label + "-" + str(time.time_ns()))
    out.mkdir(parents=True)
    print(out,flush=True)
    env = dict(os.environ)
    env["P01_PYTHON"] = sys.executable
    env["GARDEN_GUARD_REPORT_DIR"] = str(out)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        d = out / key.lower()
        d.mkdir()
        env[key] = str(d)
    cmd = [env.get("GODOT_BIN","D:/godot/Godot_v4.7.2-stable_win64.exe"),"--path",str(ROOT / "game")]
    if not native:
        cmd += ["--headless","--quit-after","100"]
    else:
        cmd += ["--quit-after","600"]
    cmd += ["--script",str(HERE / "p01.gd"),"--accessibility","disabled","--",str(out/"result.json"),"--test-user"]
    if mirror:
        cmd += ["--win10-geometry"]
    (out/"command.json").write_text(json.dumps(cmd,ensure_ascii=False),encoding="utf8")
    with desktop_lock():
        idle()
        code = run_guarded(cmd,env=env,logfile=out/"engine.log",timeout=80,cwd=ROOT)
        idle()
    log=(out/"engine.log").read_text("utf8",errors="replace")
    print(log[:2200],log[-480:] if len(log)>2200 else "")
    print("Godot exit",code,"process exited")
    if code or "ERROR:" in log or not (out/"result.json").exists():
        raise SystemExit(code or 1)
