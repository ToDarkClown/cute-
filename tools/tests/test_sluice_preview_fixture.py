"""Checks staging the original audited water preview materials; no game or profile writes."""
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
from sluice_preview_fixture import NAMES, stage

class WaterPreviewFixtureTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.src = self.root / "source"
        self.dst = self.root / "out"
        self.dst.mkdir()
        self.src.mkdir()
        origin=TOOLS.parent / "research/garden-guard/sluice-waterflow-choices-20261220"
        for name in [*NAMES, "manifest.json"]: shutil.copyfile(origin/name, self.src/name)

    def test_all_ten_original_bytes(self):
        result = stage(self.src, self.dst)
        self.assertEqual({p.name for p in result.iterdir()}, NAMES)
        for name in NAMES:
            self.assertEqual((result / name).read_bytes(), (self.src / name).read_bytes())

    def test_tampering_does_not_create_partial_output(self):
        (self.src / "water-1.png").write_bytes(b"invalid")
        with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
            stage(self.src, self.dst)
        self.assertEqual(list(self.dst.iterdir()), [])

    def test_missing_image_does_not_create_partial_output(self):
        (self.src / "water-2.png").unlink()
        with self.assertRaises(FileNotFoundError):
            stage(self.src, self.dst)
        self.assertEqual(list(self.dst.iterdir()), [])

    def test_manifest_cannot_add_path_or_duplicate_or_omit(self):
        p = self.src / "manifest.json"
        original = p.read_text(encoding="utf-8")
        for mode in ("extra", "repeat", "omit"):
            data = json.loads(original)
            s0 = data["styles"][0]["native_material_files"]
            if mode == "extra": s0["../water-1.png"] = "x"
            elif mode == "repeat": data["styles"][1]["native_material_files"]["water-1.png"] = s0["water-1.png"]
            else: del s0["water-1.png"]
            p.write_text(json.dumps(data), encoding="utf-8")
            with self.subTest(mode=mode), self.assertRaises(ValueError): stage(self.src,self.dst)
            self.assertEqual(list(self.dst.iterdir()), [])
