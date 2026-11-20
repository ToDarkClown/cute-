"""Keep relative report destinations usable across Godot's directory change."""
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import run_s5_runtime
import workbench_jobs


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
                return type("Result", (), {"returncode": 0})()

            with patch.object(run_s5_runtime, "ROOT", root), \
                    patch.dict(os.environ, {"GARDEN_GUARD_REPORT_DIR": relative}), \
                    patch.object(run_s5_runtime.subprocess, "run", side_effect=engine):
                run_s5_runtime.run("example")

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
