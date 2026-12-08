"""Fault probes for the journal asset mapping on a minimal temporary copy."""
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_assets import Checker
from cute_ui_assets import ARCHIVE, POLICY, REVISIONS, ROOT, RUNTIME, check_cute_ui, read_json, register, scene_asset, write_json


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

    def test_scene_registration_keeps_logical_size_and_checks_revisions(self):
        asset = "scene/seed/seed_frame"
        source = "png/@2.5x/seed_frame.png"
        for relative in ("manifest.json", source):
            path = ARCHIVE + "07-art/seed/" + relative
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / path, target)
        self.consumer.write_text(f'const FRAME := "{asset}"\nconst PART := "rule_dashed"\n', encoding="utf8")
        with self.assertRaisesRegex(ValueError, "unavailable"):
            register(self.root, asset, "game/scripts/sample.gd", asset, scale="3x")
        revised = self.root / REVISIONS / "seed" / source
        revised.parent.mkdir(parents=True)
        shutil.copyfile(ROOT / ARCHIVE / "02-ui-kit/png/@1x/rule_dashed.png", revised)
        with self.assertRaisesRegex(ValueError, "match the original"):
            register(self.root, asset, "game/scripts/sample.gd", asset, scale="2.5x", revision=True)
        shutil.copyfile(self.root / ARCHIVE / "07-art/seed" / source, revised)
        register(self.root, asset, "game/scripts/sample.gd", asset, scale="2.5x", revision=True)
        self.assertEqual(self.errors(), set())
        row = read_json(self.root / POLICY)["assets"][asset]
        self.assertEqual(row["canvas"], [1200, 1000])
        self.assertEqual(row["source"], REVISIONS + "seed/" + source)
        entry = read_json(self.root / RUNTIME)[asset]
        self.assertEqual(entry["visible"], [480, 400])
        self.assertNotIn("slice", entry)

    def test_scene_slice_excludes_transparent_padding_from_visible_size(self):
        _, _, _, canvas, entry = scene_asset(ROOT, "scene/breakout/brk_slot_paper", "1x", False)
        self.assertEqual(canvas, [52, 42])
        self.assertEqual(entry["visible"], [48, 38])
        self.assertEqual(entry["pad"], [2, 2, 2, 2])
        self.assertEqual(entry["slice"], [14, 14, 14, 14])
        self.assertTrue(entry["tile"])


if __name__ == "__main__":
    unittest.main()
