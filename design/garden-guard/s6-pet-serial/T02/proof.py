"""One-shot isolated Godot proof. Only the desk and static SVG design are shown."""
from pathlib import Path
import json, os, subprocess, sys, time
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "tools"))
from studio_guard import desktop_lock, run_guarded


def idle():
    task = subprocess.run(["tasklist", "/FO", "CSV", "/NH", "/FI", "IMAGENAME eq Godot*"],
                          capture_output=True, timeout=8)
    if task.returncode or b"godot" in task.stdout.lower():
        raise RuntimeError("Godot active or cannot check process state")


if __name__ == "__main__":
    if sys.argv[1:] not in (["A"], ["B"]):
        raise SystemExit("Choose A or B")
    version = sys.argv[1]
    src = HERE / ("fog-" + version + ".svg")
    if not src.is_file():
        raise SystemExit("No such design")
    out = ROOT / "tmp/checks" / ("S6-T02-" + version + "-" + str(time.time_ns()))
    out.mkdir(parents=True)
    print(out, flush=True)
    env = dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(out))
    for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP"):
        (out / k.lower()).mkdir()
        env[k] = str(out / k.lower())
    cmd = [env.get("GODOT_BIN") or "D:/godot/Godot_v4.7.2-stable_win64.exe",
           "--path",str(ROOT/"game"),"--resolution","268x282","--position","-4096,-4096",
           "--accessibility","disabled","--script",str(HERE / "desk_proof.gd"),"--quit-after","150",
           "--",str(out / "result.json"),str(src),"--test-user"]
    with desktop_lock():
        idle()
        code = run_guarded(cmd, env=env, logfile=out/"engine.log", timeout=40, cwd=ROOT)
        idle()
    log = (out/"engine.log").read_text("utf8", errors="replace")
    print(log[:2500], "exit", code, "stopped", flush=True)
    if code or "ERROR:" in log or json.loads((out/"result.json").read_text("utf8"))["failures"]:
        raise SystemExit("Check " + str(out))
