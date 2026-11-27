"""Run existing S5 playtest entry points against an isolated source snapshot."""
import argparse
import hashlib
import json
import msvcrt
import os
from pathlib import Path
import shutil
import stat
import subprocess
import tempfile
from contextlib import contextmanager
from datetime import datetime, timezone

import run_s5_runtime
from check_assets import engine_errors
from workbench_jobs import sha256, source_identity


ROOT = run_s5_runtime.ROOT
RUNS = ROOT / "tmp/studio-playtest"
RUNTIME = ROOT / "tools/workbench_runtime.gd"
CASES = {
    "battle": ({"mode": "main"}, ("s5_app_test",)),
    "pet": ({"mode": "pet"}, ("s5_pet_regression_test",)),
    "arcade": ({"mode": "pet", "activity": "play_fruit", "starting_coins": 1000}, ("s5_slot_test",)),
    "bubble": ({"mode": "pet", "activity": "play_bubble"}, ("s5_bubble_test",)),
    "card-pack": ({"mode": "main"}, ("s5_card_pack_test",)),
}


def write_json(path, data):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)


def snapshot(root, target=None):
    """Hash the path and bytes of each included file, including untracked source."""
    digest = hashlib.sha256()
    count = 0

    def reject_link(path):
        attributes = path.lstat().st_file_attributes
        if attributes & stat.FILE_ATTRIBUTE_REPARSE_POINT:
            raise ValueError(f"Snapshot cannot follow a Windows reparse point: {path}")

    def raise_walk_error(error):
        raise error

    reject_link(root)
    for folder, directories, files in os.walk(root, onerror=raise_walk_error):
        directories[:] = sorted(name for name in directories if name not in {".godot", ".git", "__pycache__"})
        for name in directories:
            reject_link(Path(folder) / name)
        for name in sorted(files):
            path = Path(folder) / name
            reject_link(path)
            relative = path.relative_to(root)
            if target is not None:
                destination = target / relative
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(path, destination)
                path = destination
            digest.update(relative.as_posix().encode("utf-8") + b"\0" + bytes.fromhex(sha256(path)))
            count += 1
    return {"sha256": digest.hexdigest(), "files": count}


def isolated_profile(folder):
    env = dict(os.environ)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = folder / key.lower()
        path.mkdir(parents=True, exist_ok=True)
        env[key] = str(path)
    return env


@contextmanager
def desktop_lock():
    with (RUNS / "desktop.lock").open("a+b") as lock:
        lock.seek(0)
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError as error:
            raise RuntimeError("Another Studio desktop run holds the foreground slot.") from error
        yield


def run_engine(command, env, logfile, timeout):
    with logfile.open("wb") as output:
        result = subprocess.run(command, cwd=logfile.parent, env=env, stdout=output,
                                stderr=subprocess.STDOUT, timeout=timeout, check=False)
    fatal, _ = engine_errors(logfile.read_text(encoding="utf-8", errors="replace"))
    if result.returncode or fatal:
        raise RuntimeError(f"Godot failed (exit {result.returncode}). See {logfile}")


def verify(args, evidence, project):
    # The existing runner gets a run-local root for its per-test save directories.
    run_s5_runtime.ROOT = evidence / "test-profiles"
    run_s5_runtime.GODOT = args.godot
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(evidence)
    for name in CASES[args.case][1]:
        extra = ["--preview"] if name == "s5_app_test" else []
        run_s5_runtime.run(name, visible=True, extra=extra, timeout=args.timeout, project=project)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", choices=CASES)
    parser.add_argument("--godot", default=run_s5_runtime.GODOT)
    parser.add_argument("--verify", action="store_true", help="run the case's existing visible S5 assertions")
    parser.add_argument("--prepare", action="store_true", help="import the isolated copy and exit without opening a window")
    parser.add_argument("--seed", type=int, default=42, help="workbench preview seed for battle/activity streams")
    parser.add_argument("--timeout", type=int, default=300, help="visible test or preview time limit, in seconds")
    parser.add_argument("--import-timeout", type=int, default=900, help="fresh Godot import time limit, in seconds")
    args = parser.parse_args()
    if args.verify and args.prepare:
        parser.error("--verify and --prepare are mutually exclusive")
    if args.timeout <= 0 or args.import_timeout <= 0:
        parser.error("Time limits must be positive")
    if (args.verify or args.prepare) and args.seed != 42:
        parser.error("--seed applies to workbench previews")
    godot = shutil.which(args.godot)
    if not godot:
        parser.error("Godot console executable unavailable. Set GODOT_BIN or pass --godot.")
    engine = Path(godot).resolve()
    # The official Windows console launcher starts a second process. Use its
    # engine directly so a timeout terminates the window before releasing the lock.
    if engine.name.lower().endswith("_console.exe"):
        native = engine.with_name(engine.name[:-len("_console.exe")] + ".exe")
        if native.is_file():
            engine = native
    args.godot = str(engine)
    RUNS.mkdir(parents=True, exist_ok=True)
    evidence = Path(tempfile.mkdtemp(prefix=f"{args.case}-", dir=RUNS))
    project = evidence / "game"
    profile = evidence / "profile"
    print(f"Evidence: {evidence}", flush=True)
    record = {
        "schema": 1, "case": args.case, "started_utc": datetime.now(timezone.utc).isoformat(),
        "mode": "prepare" if args.prepare else "verify" if args.verify else "preview",
        "source": source_identity(), "engine_path": args.godot,
        "profile": "test-profiles" if args.verify else "profile",
        "profile_initial_state": "empty, generated test data only",
        "window": None, "manual_play_verified": False, "status": "running",
        "limits_seconds": {"import": args.import_timeout, "visible": args.timeout},
    }
    write_json(evidence / "run.json", record)
    try:
        env = isolated_profile(profile)
        record["engine_version"] = subprocess.check_output(
            [args.godot, "--version"], cwd=evidence, env=env, encoding="utf-8", timeout=30
        ).strip()
        record["game_snapshot"] = snapshot(ROOT / "game", project)
        if snapshot(ROOT / "game") != record["game_snapshot"]:
            raise RuntimeError("Game sources changed during capture. Repeat after edits finish.")
        runtime = evidence / RUNTIME.name
        shutil.copyfile(RUNTIME, runtime)
        record["workbench_runtime_sha256"] = sha256(runtime)
        record["launcher_sha256"] = sha256(Path(__file__))
        if sha256(RUNTIME) != record["workbench_runtime_sha256"]:
            raise RuntimeError("Workbench runtime changed during capture. Repeat after edits finish.")
        record["conditions"] = (
            {"scripts": CASES[args.case][1], "seed": "see assertions and scripts for any fixed seed"}
            if args.verify else
            {"action": "preview", "level": "G001", "phase": "prep", "capture": True,
             "start_paused": False, "seed": args.seed, **CASES[args.case][0]}
        )
        write_json(evidence / "run.json", record)
        run_engine([args.godot, "--headless", "--path", str(project), "--import"],
                   env, evidence / "import.log", args.import_timeout)
        if not args.prepare:
            with desktop_lock():
                if args.verify:
                    verify(args, evidence, project)
                else:
                    request = evidence / "request.json"
                    report = evidence / "report.json"
                    write_json(request, record["conditions"])
                    run_engine([args.godot, "--path", str(project), "--script", str(runtime),
                                "--", str(report), str(request), "--preview"],
                               env, evidence / "preview.log", args.timeout)
                    result = json.loads(report.read_text(encoding="utf-8"))
                    if (not isinstance(result, dict) or not result.get("ready")
                            or not isinstance(result.get("window"), dict) or not any(evidence.glob("scene_*.png"))):
                        raise RuntimeError(f"Preview did not produce ready report and screenshot: {evidence}")
                    record["window"] = result["window"]
        record["status"] = "imported" if args.prepare else "assertions_passed" if args.verify else "preview_closed"
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError, KeyboardInterrupt) as error:
        record.update(status="failed", error=str(error) or type(error).__name__)
        parser.exit(1, f"{record['error']}\nEvidence: {evidence}\n")
    finally:
        write_json(evidence / "run.json", record)


if __name__ == "__main__":
    main()
