"""Serial, isolated Windows test. Run one of one/quiet/before/after with --test-user."""
from pathlib import Path
import os, sys, time, json
sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "s6-pet-serial" / "X03"))
from native import EXE, ROOT, BASE, idle, launch, desktop_lock

if __name__ == "__main__":
    mode = sys.argv[1]
    assert mode in ("one","quiet","before","after") and sys.argv[2:] == ["--test-user"]
    out = BASE / ("S75B-paws-" + mode + "-" + str(time.time_ns()))
    out.mkdir(parents=True, exist_ok=False)
    print(out, flush=True)
    env = dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(out))
    for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
        loc = out / key.lower()
        loc.mkdir()
        env[key] = str(loc)
    cmd = [EXE,"--path",str(ROOT/"game"),"--audio-driver","Dummy","--accessibility","disabled"]
    if mode in ("one","quiet"):
        cmd.append("--headless")
    else:
        cmd.extend(["--max-fps","60"])
    target = out/"result.json"
    cmd.extend(["--script", str(HERE/"walkproof.gd"), "--", str(target), "--test-user", "--"+mode])
    with desktop_lock():
        idle()
        try:
            code = launch(cmd, env, out, 65)
        finally:
            idle()
    log = (out/"engine.log").read_text(encoding="utf8",errors="replace")
    print(log[-2600:], "Exit", code, flush=True)
    if code or "ERROR:" in log or "WARNING:" in log or not target.exists() or json.loads(target.read_text(encoding="utf8"))["failures"]:
        raise SystemExit("STOP and inspect: " + str(out))
