"""Read-only replay of the exact historical G050 QA probe; developer rerun, not independent QA.
Never execute the QA provider's Python wrappers (they replace their original evidence).
Usage: python -B -X utf8 tools/replay_m18r_qa3.py path/to/m18_independent_qa_part3.gd
"""
import argparse
import csv
import datetime
import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile
from check_assets import engine_errors
from run_s5_runtime import GODOT, ROOT
from studio_guard import desktop_lock, run_guarded

REVIEWED_SOURCE = "f1cf37008742d934d722d56f98e4bb8c61b156fe5ba97688de4873b87ee3e59a"


def engine_processes():
    txt = subprocess.check_output(["tasklist", "/fo", "csv", "/nh"], text=True, errors="replace")
    return [r[:2] for r in csv.reader(txt.splitlines()) if r and r[0].lower().startswith("godot") and r[0].lower().endswith(".exe")]


def run(script):
    if os.name != "nt" or script.name != "m18_independent_qa_part3.gd":
        raise ValueError("Supply the reviewed original Win32 G050 QA probe")
    if hashlib.sha256(script.read_bytes()).hexdigest() != REVIEWED_SOURCE:
        raise ValueError("Probe differs from the reviewed source: do not run an unknown program")
    if engine_processes():
        raise RuntimeError("Another Godot instance is running; leave it alone")
    tmp = ROOT / "tmp"
    tmp.mkdir(exist_ok=True)
    base = Path(tempfile.mkdtemp(dir=tmp, prefix="m18rqa3_"))
    env = dict(os.environ)
    for key in ["APPDATA", "LOCALAPPDATA", "TEMP", "TMP"]:
        d = base / key.lower()
        d.mkdir()
        env[key] = str(d)
    env.pop("GG_M14_PROFILE_ROOT", None)
    folder = ROOT / "design/garden-guard/m18-qa-repair/evidence" / ("original-qa3-replay-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
    folder.mkdir(parents=True, exist_ok=False)
    report, capture = folder/"receipts.json", folder/"captures"
    capture.mkdir()
    engine_log = folder/"engine.log"
    with desktop_lock():
        if engine_processes():
            raise RuntimeError("Another Godot instance is running")
        rc = run_guarded([GODOT,"--path",str(ROOT/"game"),"--script",str(script),"--accessibility","disabled","--",str(report),str(capture),"--test-user"], env=env, logfile=engine_log, timeout=180)
        if engine_processes():
            raise RuntimeError("Godot still active after probe; stop here")
    fatal, notes = engine_errors(engine_log.read_text(encoding="utf-8",errors="replace"))
    if rc or fatal or not report.is_file():
        raise RuntimeError(f"Original probe did not complete cleanly: {folder}")
    data = json.loads(report.read_text(encoding="utf-8"))
    required = ("baseline_clean","full_m18_normal_clean","full_m18_compact_clean","full_m18_reduced_clean")
    perf = data["perf"]
    sizes = {}
    for name in ("12b_battle_8guards_20enemies_normal.png", "13b_battle_8guards_20enemies_compact.png"):
        with (capture/name).open("rb") as f:
            header = f.read(24)
        if header[:8] != b"\x89PNG\r\n\x1a\n":
            raise ValueError("Invalid native screenshot")
        sizes[name] = struct.unpack(">2I",header[16:24])
    conditions = (
        data["findings"]["dense_level"]=="G050", data["findings"]["dense_guards_placed"]==8,
        all(perf[k]["frames"]==120 and not perf[k]["modal_open"] and not perf[k]["paused"] for k in required),
        all(s==(2680,1508) for s in sizes.values()),
    )
    result = {"reviewed_probe_sha256": REVIEWED_SOURCE, "source_kind":"user-provided QA fixture", "run_kind":"developer post-fix replay", "same_original_resolution_and_arms":all(conditions), "native_capture_sizes":sizes, "frames":perf, "known_limit":"The original historical probe did not log per-arm actor state hashes. See separate fixed-load run. Not a natural victory, not cross-device acceptance.", "engine_notes":notes}
    (folder/"replay-summary.json").write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding="utf8")
    print(folder, json.dumps(result,ensure_ascii=False,indent=2), sep="\n")
    if not all(conditions):
        raise SystemExit("Preserved observations; NOT comparable to original")


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source",type=Path)
    run(parser.parse_args().source.resolve())
