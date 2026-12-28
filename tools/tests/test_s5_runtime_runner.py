"""Keep relative report destinations usable across Godot's directory change."""
import json
import os
import sys
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import run_s5_runtime
import workbench_jobs
import studio_guard


class RuntimeReportPathTests(unittest.TestCase):
    def test_relative_report_is_absolute_in_engine_arguments(self):
        with tempfile.TemporaryDirectory(dir=Path.cwd()) as directory:
            root = Path(directory)
            relative = os.path.relpath(root / "reports", Path.cwd())

            def engine(args, **kwargs):
                destination = Path(args[args.index("--") + 1])
                self.assertTrue(destination.is_absolute())
                self.assertEqual(destination, root / "reports" / "example.json")
                destination.write_text(json.dumps({"failures": []}), encoding="utf-8")
                self.assertEqual(args.count("--test-user"), 1)
                self.assertIn("--headless", args)
                kwargs["logfile"].touch()
                return 0

            with patch.object(run_s5_runtime, "ROOT", root), \
                    patch.dict(os.environ, {"GARDEN_GUARD_REPORT_DIR": relative}), \
                    patch.object(run_s5_runtime, "run_guarded", side_effect=engine):
                run_s5_runtime.run("example")

    def test_fresh_profiles_and_positional_arguments(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(run_s5_runtime, "ROOT", Path(folder)), \
                patch.dict(os.environ, {"GARDEN_GUARD_REPORT_DIR": folder}):
            paths = set()

            def engine(args, **kwargs):
                self.assertEqual(args[-2:], ["pinball", "--test-user"])
                for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
                    path = Path(kwargs["env"][key])
                    self.assertTrue(path.is_dir())
                    self.assertNotIn(path, paths)
                    paths.add(path)
                Path(args[args.index("--") + 1]).write_text('{"failures":[]}')
                kwargs["logfile"].touch()
                return 0

            with patch.object(run_s5_runtime, "run_guarded", side_effect=engine), \
                    patch.object(run_s5_runtime.time, "time_ns", return_value=123456789):
                for _ in range(2):
                    run_s5_runtime.run("s5_pinball_shots", extra=["--test-user"])
            self.assertEqual(len(paths), 8)

    @unittest.skipUnless(os.name == "nt", "Windows desktop lock")
    def test_busy_desktop_prevents_launch(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(studio_guard, "RUNS", Path(folder)), \
                patch.object(run_s5_runtime, "ROOT", Path(folder)), studio_guard.desktop_lock(), \
                patch.object(run_s5_runtime, "run_guarded") as launch:
            with self.assertRaisesRegex(RuntimeError, "foreground"):
                run_s5_runtime.run("example", visible=True)
            launch.assert_not_called()

    def test_memory_pressure_kills_and_waits_without_retry(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(studio_guard, "check_memory",
                side_effect=[None, RuntimeError("memory")]), patch("subprocess.Popen") as launch:
            child = launch.return_value
            child.poll.return_value = None
            child.wait.side_effect = [subprocess.TimeoutExpired("example", 2), 1]
            with self.assertRaisesRegex(RuntimeError, "memory"):
                studio_guard.run_guarded(["example"], env={}, logfile=Path(folder)/"log", timeout=20)
            launch.assert_called_once()
            child.kill.assert_called_once()
            child.wait.assert_called_with(timeout=10)

    def test_timeout_keeps_log_and_waits(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(studio_guard, "check_memory"), \
                patch("subprocess.Popen") as launch, patch("time.monotonic", side_effect=[0, 3]):
            child = launch.return_value
            child.poll.return_value = None
            log = Path(folder)/"log"
            with self.assertRaises(subprocess.TimeoutExpired):
                studio_guard.run_guarded(["example"], env={}, logfile=log, timeout=2)
            child.kill.assert_called_once()
            child.wait.assert_called_once_with(timeout=10)
            self.assertTrue(log.exists())

    def test_long_run_rejected_before_launch(self):
        with patch("subprocess.Popen") as launch, self.assertRaises(ValueError):
            studio_guard.run_guarded(["example"], env={}, logfile=None, timeout=1800)
        launch.assert_not_called()

    def test_project_guidance_fits_and_keeps_required_sections(self):
        instructions = Path(__file__).resolve().parents[2] / "AGENTS.md"
        self.assertLessEqual(instructions.stat().st_size, 12 * 1024)
        content = instructions.read_text(encoding="utf8")
        for section in ("测试安全约束", "AI Game Studio 任务路由", "第三方版权与开源许可证"):
            self.assertIn("## " + section, content)

    def test_suite_resolves_report_before_constructing_child_commands(self):
        with tempfile.TemporaryDirectory(dir=Path.cwd()) as directory:
            root = Path(directory)
            relative = Path(os.path.relpath(root / "suite", Path.cwd()))
            observed = []

            def command(case, destination, godot):
                observed.append(destination)
                return ["example"]

            with patch.dict(os.environ, {"GODOT_BIN": "example"}), \
                    patch.object(workbench_jobs, "command", side_effect=command), \
                    patch.object(workbench_jobs.subprocess, "Popen") as process:
                process.return_value.wait.return_value = 0
                self.assertEqual(workbench_jobs.run_suite("model", relative), 0)
            self.assertEqual(observed, [root / "suite" / "model"])


if __name__ == "__main__":
    unittest.main()
