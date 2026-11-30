"""Run the garden's visible performance probe with an isolated Windows profile."""
import argparse
import csv
import json
import os
from pathlib import Path
import statistics
import subprocess
import tempfile

from check_assets import engine_errors
from run_s5_runtime import GODOT, ROOT

MONITOR = r"""
param([int]$LauncherPid, [string]$PhaseFile, [string]$PidFile, [string]$CsvFile, [int]$Interval)
while (!(Test-Path -LiteralPath $PidFile)) {
    if (!(Get-Process -Id $LauncherPid -ErrorAction SilentlyContinue)) { exit }
    Start-Sleep -Milliseconds 200
}
$GamePid = [int](Get-Content -LiteralPath $PidFile)
$previous = $null
$clock = [Diagnostics.Stopwatch]::StartNew()
$processors = [Environment]::ProcessorCount
while ($true) {
    $phase = Get-Content -LiteralPath $PhaseFile -ErrorAction SilentlyContinue
    $process = Get-Process -Id $GamePid -ErrorAction SilentlyContinue
    if (!$process) { break }
    $process.Refresh()
    $now = $clock.Elapsed.TotalSeconds
    $cpu = $process.TotalProcessorTime.TotalSeconds
    if ($previous -and $phase -and $phase -eq $previous.phase) {
        [pscustomobject]@{
            phase = $phase
            elapsed_s = $now
            cpu_percent = 100 * ($cpu - $previous.cpu) / (($now - $previous.time) * $processors)
            working_set_bytes = $process.WorkingSet64
            private_bytes = $process.PrivateMemorySize64
        } | Export-Csv -LiteralPath $CsvFile -Append -NoTypeInformation
    }
    $previous = @{ phase = $phase; time = $now; cpu = $cpu }
    Start-Sleep -Seconds $Interval
}
"""


def summarize(path):
    with path.open(encoding="utf-8-sig") as stream:
        rows = list(csv.DictReader(stream))
    result = {}
    for phase in sorted({row["phase"] for row in rows}):
        group = [row for row in rows if row["phase"] == phase]
        metrics = {"samples": len(group)}
        for key in ("cpu_percent", "working_set_bytes", "private_bytes"):
            values = [float(row[key]) for row in group if row[key]]
            if values:
                metrics[key] = {"median": statistics.median(values), "max": max(values),
                                "first": values[0], "last": values[-1]}
        result[phase] = metrics
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--soak", action="store_true")
    mode.add_argument("--native-input", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    report = out / "s6_garden_perf.json"
    raw = out / "process-samples.csv"
    for path in (report, raw, report.with_suffix(".phase"), report.with_suffix(".pid")):
        path.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(prefix="s6_garden_", dir=ROOT / "tmp") as folder:
        profile = Path(folder)
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
            directory = profile / key.lower()
            directory.mkdir()
            env[key] = str(directory)
        monitor = profile / "monitor.ps1"
        monitor.write_text(MONITOR, encoding="utf-8-sig")
        command = [GODOT, "--path", str(ROOT / "game"), "--script", "res://tests/s6_garden_perf.gd",
                   "--", str(report), "--test-user"]
        if args.soak:
            command.append("--soak-only")
        elif args.native_input:
            command.append("--desktop-check")
        with (out / "engine.log").open("w", encoding="utf-8") as log, (out / "monitor.log").open("w", encoding="utf-8") as monitor_log:
            with subprocess.Popen(command, env=env, stdout=log, stderr=subprocess.STDOUT) as game:
                with subprocess.Popen(
                    ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(monitor),
                     str(game.pid), str(report.with_suffix(".phase")), str(report.with_suffix(".pid")), str(raw), "60" if args.soak else "3"],
                    stdout=monitor_log, stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW,
                ) as sampler:
                    try:
                        game.wait(timeout=2000 if args.soak else 180)
                    finally:
                        if game.poll() is None:
                            subprocess.run(["taskkill", "/PID", str(game.pid), "/T", "/F"],
                                           stdout=monitor_log, stderr=subprocess.STDOUT, check=False,
                                           creationflags=subprocess.CREATE_NO_WINDOW)
                        if sampler.poll() is None:
                            sampler.terminate()
        errors, _ = engine_errors((out / "engine.log").read_text(encoding="utf-8"))
        if game.returncode or errors or not report.is_file():
            raise RuntimeError(f"Garden probe failed. See {out / 'engine.log'}")
        if raw.is_file():
            (out / "process-summary.json").write_text(json.dumps(summarize(raw), indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
