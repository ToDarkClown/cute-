"""Run isolated, resumable S7-3A end-to-end campaign batches serially."""
from argparse import ArgumentParser
from hashlib import sha256
import json
import os
from pathlib import Path
import subprocess

from calibrate_s7_3a_campaign import BEFORE_SAMPLE, DESIGN, DESTINATION, REPRESENTATIVES, SOURCE
from check_assets import engine_errors
from run_s5_runtime import GODOT, ROOT
from tempfile import TemporaryDirectory


EVIDENCE = DESIGN / "s7-3a-campaign/gate"
STRATEGY_FILES = ("s7_3_campaign_gate.gd", "s7_2_strategy_test.gd", "s7_1b_strategy_test.gd",
                  "campaign_s7_strategy_test.gd", "s5_campaign_test.gd", "s7_3b_campaign_gate.gd")


def revision(project=None):
    digest = sha256()
    project = project or ROOT / "game"
    script_dir = project / "scripts/garden_guard"
    scripts = [file for file in script_dir.rglob("*.gd") if any(
        subject in file.name for subject in ("model", "combat", "balance", "route", "campaign", "economy", "growth", "wallet", "mechanics", "progress"))]
    configs = sorted((project / "data").glob("*.json"))
    tests = [project / "tests" / name for name in STRATEGY_FILES]
    for file in sorted([*scripts, *configs, *tests]):
        digest.update(("game/" + file.relative_to(project).as_posix()).encode())
        digest.update(file.read_bytes())
    return digest.hexdigest()


def run_batch(folder, catalog, ids, profiles, policies, timeout, natural_seed, first_win,
              slug="s7_3_campaign_gate", project=None, multi_block=False):
    folder.mkdir(parents=True, exist_ok=True)
    stamp = {"engine_inputs_sha256": revision(project), "catalog": catalog.name,
             "files": {row["id"]: sha256((catalog / row["path"]).read_bytes()).hexdigest()
                       for row in json.loads((catalog / "manifest.json").read_text(encoding="utf-8"))["levels"]
                       if row["id"] in ids}, "ids": ids, "profiles": profiles, "policies": policies,
             "natural_seed": natural_seed, "first_win": first_win, "multi_block": multi_block}
    if project is not None:
        stamp["formal_world_sha256"] = sha256((project / "data/campaign_s7/world.json").read_bytes()).hexdigest()
        stamp["candidate_manifest_sha256"] = sha256((catalog / "manifest.json").read_bytes()).hexdigest()
        for entry in json.loads((catalog / "manifest.json").read_text(encoding="utf-8"))["levels"]:
            if entry["id"] in ids and sha256((project / entry["path"]).read_bytes()).hexdigest() != stamp["files"][entry["id"]]:
                raise RuntimeError(f"Formal sandbox does not use the reviewed {entry['id']}")
    identity = folder / "inputs.json"
    report = folder / (slug + ".json")
    if identity.is_file() and report.is_file() and json.loads(identity.read_text(encoding="utf-8")) == stamp:
        data = json.loads(report.read_text(encoding="utf-8"))
        if data["complete"] and not data["failures"]:
            print(f"Verified existing {folder.name}", flush=True)
            return
    identity.write_text(json.dumps(stamp, indent=2) + "\n", encoding="utf-8")
    flags = ["--natural-seed"] if natural_seed else []
    if multi_block:
        flags.append("--multi-block")
    if first_win:
        flags.append("--first-win")
    if project is not None:
        flags.append("--formal-catalog")
    report.unlink(missing_ok=True)
    log = folder / f"{slug}.engine.log"
    engine = Path(GODOT)
    if os.name == "nt" and engine.name.endswith("_console.exe"):
        executable = engine.with_name(engine.name.removesuffix("_console.exe") + ".exe")
        if executable.is_file():
            engine = executable
    command = [str(engine), "--headless", "--path", str(project or ROOT / "game"), "--accessibility", "disabled",
               "--script", f"res://tests/{slug}.gd", "--", str(report), str(catalog), ",".join(ids),
               ",".join(profiles), ",".join(policies), "--test-user", "--sequential-growth", *flags]
    with TemporaryDirectory(prefix="s7-3a-") as directory:
        environment = os.environ.copy()
        for variable in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            path = Path(directory) / variable
            path.mkdir()
            environment[variable] = str(path)
        with log.open("w", encoding="utf-8") as output:
            process = subprocess.Popen(command, env=environment, stdout=output, stderr=subprocess.STDOUT)
            try:
                return_code = process.wait(timeout=timeout)
            except (KeyboardInterrupt, subprocess.TimeoutExpired):
                if process.poll() is None:
                    if os.name == "nt":
                        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], check=False,
                                       capture_output=True, timeout=12)
                    else:
                        process.kill()
                    process.wait(timeout=12)
                raise
    issues, _ = engine_errors(log.read_text(encoding="utf-8", errors="replace"))
    if return_code or issues or not report.is_file():
        raise RuntimeError(f"Campaign batch exited with code {return_code}. Engine log: {log}")
    result = json.loads(report.read_text(encoding="utf-8"))
    if not result["complete"] or result["failures"]:
        raise RuntimeError(f"Campaign batch incomplete. Engine log: {log}")
    print(f"{folder.name}: {len(result['traces'])} finished attempts", flush=True)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("suite", choices=("all", "fixed", "strict", "baseline", "directions", "rosters", "retries", "custom"))
    parser.add_argument("--range", nargs=2, type=int, default=[1, 300], metavar=("START", "END"))
    parser.add_argument("--batch", type=int, default=15)
    parser.add_argument("--timeout", type=int, default=210)
    parser.add_argument("--ids", default="", help="Comma-separated G IDs for custom attempts")
    parser.add_argument("--profiles", default="C")
    parser.add_argument("--policies", default="mixed_story")
    parser.add_argument("--label", default="custom")
    parser.add_argument("--retain-preview-seed", action="store_true", help="Use the seed from the original fixed-opening preview")
    args = parser.parse_args()
    catalog = SOURCE if args.suite == "baseline" else DESTINATION
    ids = list(range(args.range[0], args.range[1] + 1))
    profiles, policies = ["C"], ["mixed_story"]
    if args.suite in {"fixed", "strict"}:
        ids = list(REPRESENTATIVES)
        policies = ["mixed_strict_fixed" if args.suite == "strict" else "mixed_fixed"]
    elif args.suite == "baseline":
        ids = list(BEFORE_SAMPLE)
        policies = ["mixed_fixed", "mixed_story"]
    elif args.suite == "directions":
        ids = [35, 99, 125, 150, 225, 300]
        profiles = ["A", "B", "C-field", "C-guard", "C-tools", "D", "E", "F"]
    elif args.suite == "rosters":
        ids = [36, 99, 102, 200, 225, 254]
        policies = ["mixed_low", "mushroom", "longneck", "frontline", "mixed_ranged", "mixed_healing"]
    elif args.suite == "retries":
        from report_s7_3a_campaign import collect
        levels, _ = collect()
        ids = [int(code[1:]) for code, level in levels.items() if level["status"] == "终局待通过"]
        policies = ["mixed_rebalance", "mixed_move", "mixed_ranged", "mixed_healing", "mixed_boss", "mixed_rotation"]
        if not ids:
            print("No attempted stages awaiting a normal-growth win.")
            return
    elif args.suite == "custom":
        ids = [int(value.removeprefix("G")) for value in args.ids.split(",") if value]
        profiles, policies = args.profiles.split(","), args.policies.split(",")
    if args.ids and args.suite != "custom":
        parser.error("--ids is for custom batches")
    ids = [f"G{number:03}" for number in ids if args.range[0] <= number <= args.range[1]]
    if not ids or args.batch < 1:
        parser.error("The requested batch has no stages or its size is invalid")
    for index in range(0, len(ids), args.batch):
        batch = ids[index:index + args.batch]
        suffix = args.label if args.suite == "custom" else args.suite
        run_batch(EVIDENCE / suffix / f"{batch[0]}-{batch[-1]}", catalog, batch, profiles, policies,
                  args.timeout, args.suite not in {"fixed", "baseline"} and not args.retain_preview_seed,
                  args.suite == "retries", multi_block=True)


if __name__ == "__main__":
    main()
