"""Strictly serial single-instance visible native window & 18/24-unit rich-grain perf runner for Trial v4.

Complies 100% with AGENTS.md testing safety rules:
  - Single visible Godot instance at a time; checks play_m3.idle() before & after every run.
  - Uses --test-user + fresh isolated APPDATA/LOCALAPPDATA/TEMP/TMP via play_m45.py / run_s5_runtime.py.
  - Stops immediately on hang/failure without blind auto-retry, preserving all logs & screenshots.
  - Writes structured performance receipts to tmp/checks/m45-v4-pressure/ for the Review Workbench.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import play_m3

CHECKS = ROOT / "tmp/checks"
PERF_DIR = CHECKS / "m45-v4-pressure"
WIN_DIR = CHECKS / "m45-v4-window"


def _run_one(sample: str, check: str, extra_flags: list[str] | None = None, env_extra: dict | None = None) -> dict:
    if not play_m3.idle():
        raise RuntimeError(f"Refusing to start {sample} {check}: another Godot process is running!")
    before_dirs = {p.name for p in CHECKS.glob("m45-*") if p.is_dir()}
    cmd = [sys.executable, "-B", "-X", "utf8", "tools/play_m45.py", sample, f"--check={check}"] + (extra_flags or [])
    env = os.environ.copy()
    if env_extra:
        env.update(env_extra)
    t0 = time.time()
    print(f"\n>>> SERIAL WINDOW RUN: {sample} --check={check} {' '.join(extra_flags or [])}", flush=True)
    proc = subprocess.run(cmd, cwd=ROOT, env=env, capture_output=True, text=True, timeout=260)
    elapsed = round(time.time() - t0, 2)
    if not play_m3.idle():
        raise RuntimeError(f"Godot failed to exit after {sample} --check={check}! Stopping immediately per AGENTS.md.")
    after_dirs = sorted(
        [p for p in CHECKS.glob("m45-*") if p.is_dir() and p.name not in before_dirs],
        key=lambda p: p.stat().st_mtime,
        reverse=True,
    )
    ev_dir = after_dirs[0] if after_dirs else None
    report = {}
    shots = []
    if ev_dir:
        rep_file = ev_dir / "m45_play.json"
        if rep_file.is_file():
            report = json.loads(rep_file.read_bytes())
        shots = sorted(p.name for p in ev_dir.glob("*.png"))
    rec = {
        "sample": sample,
        "check": check,
        "extra_flags": extra_flags or [],
        "returncode": proc.returncode,
        "elapsed_s": elapsed,
        "evidence_dir": str(ev_dir) if ev_dir else None,
        "complete": bool(report.get("complete")),
        "failures": report.get("failures", []),
        "screenshots": shots,
        "opening": report.get("ready", report.get("opening", {})),
        "observations": report.get("steps", report.get("observations", [])),
        "stderr_tail": proc.stderr[-800:] if proc.stderr else "",
    }
    ok = proc.returncode == 0 and rec["complete"] and not rec["failures"]
    print(f"<<< {sample} --check={check}: {'PASS' if ok else 'FAIL'} ({elapsed}s, shots={len(shots)}, failures={len(rec['failures'])})", flush=True)
    if not ok:
        print("  STDERR:", rec["stderr_tail"], flush=True)
        print("  FAILURES:", rec["failures"], flush=True)
    return rec


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--part", choices=["window", "spot", "perf", "all"], default="all")
    ap.add_argument("--profile-q13", action="store_true")
    a = ap.parse_args(argv)
    WIN_DIR.mkdir(parents=True, exist_ok=True)
    PERF_DIR.mkdir(parents=True, exist_ok=True)

    win_runs = []
    if a.part in ("window", "all"):
        for sample, chk in [
            ("Q09-A", "batch3"),
            ("Q13-A", "batch3"),
            ("Q25-C", "batch3"),
            ("Q30-A", "special"),
            ("Q18-A", "special"),
            ("Q18-A-LONG", "special"),
        ]:
            rec = _run_one(sample, chk)
            win_runs.append(rec)
            (WIN_DIR / "window_summary.json").write_text(json.dumps({"runs": win_runs}, ensure_ascii=False, indent=2), encoding="utf-8")
            if rec["returncode"] != 0:
                print("Stopping serial window batch on first failure to preserve exact log!", flush=True)
                return 1

    if a.part in ("spot", "all"):
        for sample, chk in [
            ("Q02-A", "batch3"),
            ("Q07-A", "special"),
            ("Q08-A", "special"),
        ]:
            rec = _run_one(sample, chk)
            win_runs.append(rec)
            (WIN_DIR / "window_summary.json").write_text(json.dumps({"runs": win_runs}, ensure_ascii=False, indent=2), encoding="utf-8")
            if rec["returncode"] != 0:
                print("Stopping serial spot batch on first failure!", flush=True)
                return 1

    perf_runs = []
    if a.part in ("perf", "all"):
        for sample, chk, env_ex in [
            ("Q13-A", "pressure24", {"M45_PRESSURE_PROFILE": "1"} if a.profile_q13 else None),
            ("Q18-A", "pressure24", None),
            ("Q30-A", "pressure18", None),
            ("Q30-A", "pressure24", None),
        ]:
            rec = _run_one(sample, chk, env_extra=env_ex)
            pr = rec.get("opening", {}).get("pressure", {})
            perf_entry = {
                "id": sample,
                "check": chk,
                "returncode": rec["returncode"],
                "evidence_dir": rec["evidence_dir"],
                "screenshots": rec["screenshots"],
                "pressure": pr,
                "failures": rec["failures"],
            }
            perf_runs.append(perf_entry)
            (PERF_DIR / f"{sample}_{chk}.json").write_text(json.dumps(perf_entry, ensure_ascii=False, indent=2), encoding="utf-8")
            if rec["returncode"] != 0:
                print("Stopping serial perf batch on first failure!", flush=True)
                return 1
        (PERF_DIR / "index.json").write_text(json.dumps({"runs": perf_runs}, ensure_ascii=False, indent=2), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
