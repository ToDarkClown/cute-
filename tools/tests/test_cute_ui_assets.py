"""Fault probes for the journal asset mapping on a minimal temporary copy."""
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_assets import Checker
from cute_ui_assets import ARCHIVE, POLICY, ROOT, RUNTIME, check_cute_ui, read_json, register, write_json


class JournalAssetTests(unittest.TestCase):
    def setUp(self):
        scratch = ROOT / "tmp/checks/s8-cute-ui"
        scratch.mkdir(parents=True, exist_ok=True)
        temporary = tempfile.TemporaryDirectory(prefix="asset-fault-", dir=scratch)
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        self.assertTrue(self.root.is_relative_to(scratch.resolve()))
        self.consumer = self.root / "game/scripts/sample.gd"
        self.consumer.parent.mkdir(parents=True)
        self.consumer.write_text('const PART := "rule_dashed"\n', encoding="utf8")
        (self.root / "game/data").mkdir()
        (self.root / "tools").mkdir()
        for relative in (ARCHIVE + "02-ui-kit/ui-kit-manifest.json", ARCHIVE + "02-ui-kit/png/@1x/rule_dashed.png"):
            target = self.root / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / relative, target)
        register(self.root, "rule_dashed", "game/scripts/sample.gd", "rule_dashed")

    def errors(self):
        checker = Checker(self.root)
        check_cute_ui(checker, {})
        return {error["code"] for error in checker.errors}

    def test_registration_preserves_bytes_and_corrects_rule_height(self):
        self.assertEqual(self.errors(), set())
        self.assertEqual(read_json(self.root / RUNTIME)["rule_dashed"]["visible"][1], 3)
        with self.assertRaises(ValueError):
            register(self.root, "rule_dashed", "game/scripts/sample.gd", "rule_dashed")

    def test_changed_deployment_is_rejected(self):
        skin = read_json(self.root / POLICY)["assets"]["rule_dashed"]["target"]
        with (self.root / "game" / skin[6:]).open("ab") as file:
            file.write(b"changed")
        self.assertEqual(self.errors(), {"cute_ui_bytes"})

    def test_runtime_geometry_drift_is_rejected(self):
        data = read_json(self.root / RUNTIME)
        data["rule_dashed"]["visible"][1] = 4
        write_json(self.root / RUNTIME, data)
        self.assertEqual(self.errors(), {"cute_ui_geometry"})

    def test_broken_consumer_is_rejected(self):
        self.consumer.write_text("extends RefCounted\n", encoding="utf8")
        self.assertEqual(self.errors(), {"cute_ui_consumer"})


if __name__ == "__main__":
    unittest.main()
