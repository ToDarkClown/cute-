"""Reports and grouped source checks for the local workbench."""
import ctypes
import hashlib
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

from run_s5_runtime import ROOT


TOOLS = ROOT / "tools"
CASES = {
    "model": ("s5_model_test", False),
    "balance": ("s5_balance_v2_test", False),
    "balance_skills": ("s5_balance_skills_test", False),
    "rules": ("s5_rules_test", False),
    "battle": ("s5_campaign_test", False),
    "campaign": ("s5_campaign100_test", False),
    "campaign_play": ("s5_balance_campaign_test", False),
    "save": ("s5_compatibility_test", False),
    "editor": ("s5_editor_test", True),
    "arcade": ("s5_arcade_deluxe_test", True),
    "slots": ("s5_slot_test", True),
    "feedback": ("s5_combat_ui_feedback_test", True),
    "windows": ("s5_app_test", True),
    "flow": ("s5_flow_test", True),
    "usability": ("s5_usability_test", True),
}
QUICK = ("assets", "plan", "model", "rules", "campaign", "balance", "balance_skills")
FULL = QUICK + ("battle", "campaign_play", "save", "editor", "arcade", "slots",
                "feedback", "windows", "flow", "usability", "startup", "frozen4", "frozen3", "frozen2", "frozen1")
SUITES = {
    "quick": QUICK,
    "full": FULL,
    "release_preflight": ("release_version",) + FULL,
    "maps": ("campaign", "editor"),
    "desktop": ("windows", "startup", "arcade", "slots"),
    "combat": ("model", "rules", "campaign", "feedback"),
    "legacy": ("save", "frozen4", "frozen3", "frozen2", "frozen1"),
}


def source_identity():
    def git(*args):
        out = subprocess.run(
            ["git", *args], cwd=ROOT, capture_output=True, encoding="utf-8",
            errors="replace", timeout=5, creationflags=subprocess.CREATE_NO_WINDOW,
        )
        return out.stdout.strip() if out.returncode == 0 else ""

    try:
        return {
            "branch": git("branch", "--show-current") or "detached",
            "revision": git("rev-parse", "HEAD"),
            "changes": git("status", "--short"),
            "tracked_diff_sha256": hashlib.sha256(
                git("diff", "--no-ext-diff", "HEAD", "--", "game", "tools").encode("utf-8")
            ).hexdigest(),
        }
    except (OSError, subprocess.SubprocessError):
        return {"branch": "Git 不可用", "revision": "", "changes": ""}


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def fingerprint_file(path):
    if path.is_file():
        return {"path": str(path), "size": path.stat().st_size, "sha256": sha256(path)}
    return {"path": str(path), "available": False}


def process_memory(pid):
    from ctypes import wintypes

    class Counters(ctypes.Structure):
        _fields_ = [("size", wintypes.DWORD), ("faults", wintypes.DWORD)] + [
            (name, ctypes.c_size_t) for name in ("peak", "working_set", "peak_paged", "paged",
                                                "peak_nonpaged", "nonpaged", "pagefile", "peak_pagefile")
        ]

    kernel = ctypes.WinDLL("kernel32")
    kernel.OpenProcess.argtypes = (wintypes.DWORD, wintypes.BOOL, wintypes.DWORD)
    kernel.OpenProcess.restype = wintypes.HANDLE
    kernel.CloseHandle.argtypes = (wintypes.HANDLE,)
    read = ctypes.WinDLL("psapi").GetProcessMemoryInfo
    read.argtypes = (wintypes.HANDLE, ctypes.POINTER(Counters), wintypes.DWORD)
    handle = kernel.OpenProcess(0x1010, False, pid)
    if not handle:
        return None
    try:
        counters = Counters(size=ctypes.sizeof(Counters))
        if read(handle, ctypes.byref(counters), counters.size):
            return {"working_set_bytes":counters.working_set, "peak_working_set_bytes":counters.peak}
        return None
    finally:
        kernel.CloseHandle(handle)


def command(case, report, godot):
    python = [sys.executable, "-X", "utf8"]
    if case == "import":
        return [godot, "--headless", "--editor", "--path", str(ROOT / "game"),
                "--import", "--quit", "--", "--test-user"]
    if case == "assets":
        return ["powershell.exe", "-NoProfile", "-File", str(TOOLS / "check.ps1"),
                "-RequireGame", "-Python", sys.executable, "-Godot", godot,
                "-Report", str(report / "asset_check.json")]
    if case == "plan":
        return python + [str(ROOT / "design/garden-guard/validate_plan.py")]
    if case == "release_version":
        return python + [str(Path(__file__).resolve()), "--release-version", str(report)]
    scripts = {
        "startup": "run_s5_startup_checks.py", "frozen4": "run_frozen_s4_tests.py",
        "frozen3": "run_s5_legacy_s3.py", "frozen2": "run_frozen_s2_tests.py",
        "frozen1": "test_godot_checker.py",
    }
    if case in scripts:
        return python + [str(TOOLS / scripts[case])] + (["--godot", godot] if case in {"frozen1", "frozen2"} else [])
    if case == "windows":
        return python + ["-c", "import sys; sys.path.insert(0, 'tools'); from run_s5_runtime import run; "
                               "run('s5_app_test', visible=True, extra=['--preview'], timeout=180)"]
    name, visible = CASES[case]
    return python + [str(TOOLS / "run_s5_runtime.py"), name, "--timeout", "180" if visible else "1200"] + (
        ["--visible"] if visible else []
    )


def run_suite(name, report):
    report = report.resolve()
    cases = SUITES.get(name, tuple(name.split(",")))
    records = []
    def write_progress():
        path = report / "suite.tmp"
        path.write_text(json.dumps({"group":name, "cases":records, "pending":list(cases[len(records):])},
                                   ensure_ascii=False, indent=2), encoding="utf-8")
        path.replace(report / "suite.json")

    report.mkdir(parents=True, exist_ok=True)
    write_progress()
    for case in cases:
        destination = report / case
        destination.mkdir(parents=True)
        args = command(case, destination, os.environ["GODOT_BIN"])
        print(f"[{len(records) + 1}/{len(cases)}] {case} · {subprocess.list2cmdline(args)}", flush=True)
        began = time.monotonic()
        env = {**os.environ, "GARDEN_GUARD_REPORT_DIR": str(destination)}
        if case == "import":
            for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
                folder = destination / "isolated" / key.lower()
                folder.mkdir(parents=True, exist_ok=True)
                env[key] = str(folder)
        with (destination / "check.log").open("wb") as log:
            try:
                process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT,
                                           creationflags=subprocess.CREATE_NO_WINDOW)
                code = process.wait(timeout=120 if case == 'import' else 1300)
                state = "通过" if code == 0 else "失败"
            except OSError as error:
                log.write(str(error).encode("utf-8", errors="replace"))
                code, state = None, "失败"
            except subprocess.TimeoutExpired:
                subprocess.run(["taskkill.exe", "/PID", str(process.pid), "/T", "/F"],
                               capture_output=True, check=False)
                process.wait(timeout=10)
                code, state = None, "超时"
        if case == "import" and state == "通过":
            from check_assets import engine_errors
            fatal, _warnings = engine_errors((destination / "check.log").read_text("utf-8", errors="replace"))
            if fatal:
                code, state = 1, "失败"
        item = {"case": case, "command": args, "state": state, "exit": code,
                "seconds": round(time.monotonic() - began, 2)}
        records.append(item)
        print(f"{case} · {state} · {item['seconds']}s", flush=True)
        if state != "通过":
            print((destination / "check.log").read_text("utf-8", errors="replace")[-7000:], flush=True)
        write_progress()
    return int(any(item["state"] != "通过" for item in records))


def check_release_version(report):
    project = (ROOT / "game/project.godot").read_text("utf-8")
    handbook = (ROOT / "README.md").read_text("utf-8")
    source = re.search(r'(?m)^config/version="([^"]+)"', project)
    documented = re.search(r"(?m)^当前发行版[^\n]*?S5 (\d+\.\d+\.\d+)", handbook)
    source_version = source[1] if source else None
    documented_version = documented[1] if documented else None
    result = {"source_version":source_version, "documented_release":documented_version,
              "match":source_version is not None and source_version == documented_version}
    (report / "release_versions.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    print("源码版本", source_version, "README 发行版本", documented_version)
    return int(not result["match"])


if __name__ == "__main__":
    runner = check_release_version if sys.argv[1] == "--release-version" else None
    if runner:
        raise SystemExit(runner(Path(sys.argv[2])))
    raise SystemExit(run_suite(sys.argv[1], Path(sys.argv[2])))
