"""Run 100 S5 missions for each of three talent profiles, with isolated chapter batches."""
import argparse
import concurrent.futures
import json
import os
from pathlib import Path
import subprocess
import sys

from run_s5_runtime import ROOT

PROFILES = {"zero": [], "stage": ["--campaign-tree"], "full": ["--full-economy-tree"]}
TEST = "economy_v3_campaign_test"


def batch(root, profile, chapter):
    folder = root / profile / f"{chapter:02}"
    folder.mkdir(parents=True, exist_ok=True)
    ids = [f"G{i:03}" for i in range(chapter * 10 - 9, chapter * 10 + 1)]
    env = dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(folder))
    args = [f"--levels={','.join(ids)}", *PROFILES[profile]]
    command = [sys.executable, "-X", "utf8", "-c",
               f"from run_s5_runtime import run; run({TEST!r}, extra={args!r}, timeout=600)"]
    with (folder / "runner.log").open("w", encoding="utf8") as log:
        proc = subprocess.run(command, cwd=ROOT / "tools", env=env, stdout=log, stderr=subprocess.STDOUT)
    path = folder / f"{TEST}.json"
    if proc.returncode == 0:
        report = json.loads(path.read_text(encoding="utf8"))
        if report["complete"] and [row["level"] for row in report["traces"]] == ids:
            return report
    raise RuntimeError(f"Failed: {profile} chapter {chapter}, {folder}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--jobs", type=int, default=3)
    args = parser.parse_args()
    root = args.output.resolve()
    result = {name: [] for name in PROFILES}
    errors = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        pending = {pool.submit(batch, root, name, chapter): (name, chapter)
                   for chapter in range(1, 11) for name in PROFILES}
        for future in concurrent.futures.as_completed(pending):
            name, chapter = pending[future]
            try:
                result[name].append(future.result())
                print(name, chapter, "complete", flush=True)
            except (OSError, ValueError, RuntimeError) as error:
                errors.append(str(error))
                print(error, flush=True)
    aggregate = {"complete": not errors, "errors": errors, "profiles": {
        name: sorted((row for batch_report in reports for row in batch_report["traces"]),
                     key=lambda row: row["level"])
        for name, reports in result.items()}}
    (root / "campaign.json").write_text(json.dumps(aggregate, ensure_ascii=False), encoding="utf8")
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
