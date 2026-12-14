"""Isolated T13 proof; use only synthetic events and a simulated clock."""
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
    path = ROOT / "tmp/checks" / ("S6-T13-" + mode + "-" + str(time.time_ns()))
    path.mkdir(parents=True)
    print(path, flush=True)
    env = dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(path))
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        (path / key.lower()).mkdir()
        env[key] = str(path / key.lower())
    binary = env.get("GODOT_BIN") or "D:/godot/Godot_v4.7.2-stable_win64.exe"
    script = HERE / ("native.gd" if mode == "baseline" else mode+".gd")
    args = [binary, "--path", str(ROOT / "game"), "--accessibility", "disabled"]
    if mode in ("native","baseline"):
        args += ["--resolution","268x282","--position","-4096,-4096"]
    else:
        args += ["--headless"]
    args += ["--script", str(script), "--quit-after", "550", "--", str(path)]
    if mode == "native":
        args.append(str(HERE / "before.json"))
    if mode == "baseline":
        import hashlib
        current = (ROOT / "game/scripts/garden_guard/s5_typing_view.gd").read_bytes()
        assert hashlib.sha256(current).hexdigest()=="9ce206cdd057ab2105a8878ddf0de28890738300304ff2a59d8734d8a722d12e"
        args.append("--baseline")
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
            subprocess.run([sys.executable,"-B","-X","utf8",str(HERE.parent/"T12/proof.py")],check=True)
        elif name in ("logic","native","baseline"):
            run(name)
        else:
            raise ValueError(name)
