"""One-shot isolated Godot proof. Only the production typing view is rendered."""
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



SCALES = (50,75,100,150,200,300)


def run(percentage):
    out = ROOT / "tmp/checks" / ("S6-T10-" + str(percentage) + "-" + str(time.time_ns()))
    out.mkdir(parents=True)
    print(out, flush=True)
    env = dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(out))
    for key in ("APPDATA","LOCALAPPDATA","TEMP","TMP"):
        (out / key.lower()).mkdir()
        env[key]=str(out / key.lower())
    cmd = [env.get("GODOT_BIN") or "D:/godot/Godot_v4.7.2-stable_win64.exe",
           "--path", str(ROOT/"game"), "--resolution", "268x282", "--position", "-4096,-4096",
           "--accessibility", "disabled", "--script", str(HERE / "native_scale.gd"), "--quit-after", "650",
           "--",str(out / "result.json"), str(percentage), str(HERE / "accepted.json"), "--test-user"]
    with desktop_lock():
        idle()
        code = run_guarded(cmd, env=env, logfile=out/"engine.log", timeout=95, cwd=ROOT)
        idle()
    log = (out/"engine.log").read_text("utf8",errors="replace")
    print(log[:1400], "exit", code, "stopped", flush=True)
    if code or "ERROR:" in log or json.loads((out/"result.json").read_text("utf8"))["failures"]:
        raise SystemExit("Check " + str(out))


if __name__ == "__main__":
    script = (HERE / "native_scale.gd").read_text("utf8")
    source = (HERE.parent / "T01/typing_reference.gd").read_text("utf8")
    if source[source.index("func start()"):source.index("func shot(")] not in script:
        raise RuntimeError("T01 event sequence changed, inspect before testing")
    selected = tuple(map(int, sys.argv[1:])) or SCALES
    if not set(selected).issubset(SCALES):
        raise SystemExit("Choose " + str(SCALES))
    for percent in selected:
        run(percent)
