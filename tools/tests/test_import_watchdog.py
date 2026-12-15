"""No engine, clock sleeps, player data or editor required."""
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_s3 import S3Checker
import studio_guard as guard


def scan(filename, percent=73):
    return f"[ {percent:3d}% ] \x1b[90m\x1b[1m_update_scan_actions\x1b[22m | {filename}\x1b[0m\n"


class ImportGuardTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def simulate(self, lines, *, exit_at=999, status=0):
        self.now = 0
        self.child = Mock()
        self.child.poll.return_value = None

        def start(command, *, stdout, **kwargs):
            def wait(timeout):
                if self.child.kill.called:
                    return -1
                self.now += timeout
                stdout.write(lines(int(self.now)).encode())
                stdout.flush()
                if self.now >= exit_at:
                    return status
                raise subprocess.TimeoutExpired(command, timeout)
            self.child.wait.side_effect = wait
            return self.child

        with patch.object(guard.time, "monotonic", side_effect=lambda: self.now), \
                patch.object(guard, "check_memory"), \
                patch.object(guard.subprocess, "Popen", side_effect=start) as self.launch:
            return guard.run_guarded(["fake", "--headless", "--import"], env={},
                                     logfile=self.root/"import.log", timeout=300, import_idle=90)

    def test_live_scan_files_and_stage_change_extend_only_idle_budget(self):
        def log(t):
            if t == 2:
                return "[ 99% ] update_scripts_classes | \n"
            if t <= 150:
                return scan(f"plant_{t}.png")
            return "[  0% ] reimport | plant_1.png\n"
        self.assertEqual(self.simulate(log, exit_at=230), 0)
        self.child.kill.assert_not_called()

    def test_reimport_preparation_and_file_pass_share_one_label(self):
        # Godot 4.7: the preparation counter reaches 99 before the real files
        # restart at 0. Neither its messages nor their encoding are fixed.
        for label in ("正在准备重新导入文件……", "Preparing files..."):
            def log(t):
                if t == 2:
                    return (f"[ 33% ] reimport | {label}\n[ 99% ] reimport | {label}\n"
                            "[  0% ] reimport | pre-reimport\n")
                return f"[ {min((t-4)//2, 97)}% ] reimport | sprite_{t}.png\n"
            with self.subTest(label=label):
                self.assertEqual(self.simulate(log, exit_at=200), 0)
                self.child.kill.assert_not_called()

    def test_reimport_reset_does_not_accept_replayed_or_noisy_progress(self):
        setup = "[ 50% ] reimport | prep\n[ 99% ] reimport | prep\n"
        for first, suffix in (
            (setup, "[ 0% ] reimport | warning\n"),
            ("[ 99% ] reimport | done\n", "[ 0% ] reimport | noisy_{t}.png\n"),
            (setup, "[ 17% ] reimport | old_{t}.png\n"),
            ("[ 1% ] reimport | first.png\n" + setup, "[ 0% ] reimport | old_{t}.png\n"),
            (setup + "[ 0% ] reimport | a.png\n[ 99% ] reimport | z.png\n",
             setup + "[ 0% ] reimport | replay_{t}.png\n"),
        ):
            with self.subTest(first=first, suffix=suffix), self.assertRaises(guard.ImportStalled):
                self.simulate(lambda t: first if t == 2 else suffix.format(t=t))
            self.assertEqual(self.now, 92)
            self.child.kill.assert_called_once()
            self.launch.assert_called_once()

    def test_reimport_file_pass_cannot_extend_absolute_deadline(self):
        def log(t):
            if t == 2:
                return "[ 40% ] reimport | preparing\n[ 99% ] reimport | preparing\n"
            return f"[ 0% ] reimport | fresh_file_{t}.svg\n"
        with self.assertRaises(subprocess.TimeoutExpired):
            self.simulate(log)
        self.assertEqual(self.now, 300)
        self.child.kill.assert_called_once()
        self.launch.assert_called_once()

    def test_stalled_and_noisy_scans_stop_once(self):
        for log in (lambda t: "", lambda t: scan("same.png"),
                    lambda t: f"WARNING: waiting {t}\n" + scan("same.png") + scan(f"old{t}.png", 12)):
            with self.subTest(log=log), self.assertRaises(guard.ImportStalled):
                self.simulate(log)
            self.assertLessEqual(self.now, 92)
            self.child.kill.assert_called_once()
            self.launch.assert_called_once()
            self.assertTrue((self.root/"import.log").exists())

    def test_live_files_still_hit_hard_cap(self):
        with self.assertRaises(subprocess.TimeoutExpired):
            self.simulate(lambda t: scan(f"{t}.png"))
        self.assertEqual(self.now, 300)
        self.child.kill.assert_called_once()
        self.launch.assert_called_once()

    def test_nonzero_exit_is_not_retried(self):
        self.assertEqual(self.simulate(lambda t: scan("x.png"), exit_at=4, status=7), 7)
        self.child.kill.assert_not_called()
        self.launch.assert_called_once()

    def test_s3_pipeline_error_codes_and_unchanged_other_stage_limits(self):
        for failure, expected in ((guard.ImportStalled("idle"), "godot_import_stalled"),
                                  (subprocess.TimeoutExpired("fake", 300), "godot_import_hard_timeout"),
                                  (9, "godot_exit"), (0, None)):
            checker = SimpleNamespace(root=self.root, stages={}, error=Mock(),
                                      policy=dict(files=[], generated_assets=[], actors=[], effects=[]))

            def guarded(command, **kwargs):
                self.assertIn("--import", command)
                self.assertEqual((kwargs["timeout"], kwargs["import_idle"]), (300, 90))
                kwargs["logfile"].touch()
                if isinstance(failure, Exception):
                    raise failure
                return failure

            def other(command, **kwargs):
                self.assertNotIn("--import", command)
                self.assertEqual(kwargs["timeout"], 90)
                if "--script" in command:
                    Path(command[-2]).write_text(
                        '{"errors":[],"animations_checked":0,"frames_checked":0}', encoding="utf8")
                return SimpleNamespace(returncode=0)

            with self.subTest(failure=failure), patch("check_s3.run_guarded", side_effect=guarded), \
                    patch("check_s3.subprocess.run", side_effect=other) as rest:
                S3Checker.inspect_s3(checker, "fake", self.root/"game")
                if expected:
                    self.assertEqual(checker.error.call_args.args[0], expected)
                    rest.assert_not_called()
                else:
                    checker.error.assert_not_called()
                    self.assertEqual(rest.call_count, 2)
