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
    src = HERE / ("chicken-" + version + ".svg")
    if not src.is_file():
        raise SystemExit("No such design")
    out = ROOT / "tmp/checks" / ("S6-T06-" + version + "-" + str(time.time_ns()))
    out.mkdir(parents=True)
    print(out, flush=True)
    # Export source groups, not edited raster frames. No production scene is modified.
    import xml.etree.ElementTree as ET
    ET.register_namespace("", "http://www.w3.org/2000/svg")
    ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")
    # Verify the seat itself never references a wing, even through a nested use.
    source = ET.parse(src).getroot()
    by_id = {node.get("id"):node for node in source.iter() if node.get("id")}
    def links(group):
        for node in group.iter("{http://www.w3.org/2000/svg}use"):
            label = node.get("{http://www.w3.org/1999/xlink}href")[1:]
            yield label
            yield from links(by_id[label])
    for pose in ("idle","left","right","mouse","happy","sleep"):
        assert not any(k.startswith("wing_") for k in links(by_id[pose+"-rear"]))
        for side in ["L","R"]:
            assert sum(k.startswith("wing_") for k in links(by_id[pose+"-wing-"+side])) == 1
    for name in ("rear","front","wings","heads"):
        root = ET.parse(src).getroot()
        for group in list(root)[1:]:
            pose = group.get("id")
            for layer in list(group):
                kind = layer.get("id").removeprefix(pose+"-")
                if not (kind == name or (name=="front" and kind!="rear") or (name=="heads" and kind=="head")):
                    group.remove(layer)
        ET.ElementTree(root).write(out / (name+".svg"), encoding="utf-8")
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
