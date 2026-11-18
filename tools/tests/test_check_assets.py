import copy
import json
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_assets import Checker, SOURCE, engine_errors, quoted_strings, safe_relative
from fixtures import create_game_fixture, read_catalog, workspace_fixture, write_catalog


class AssetPreflightTests(unittest.TestCase):
    def setUp(self):
        self.temporary, self.root = workspace_fixture()

    def tearDown(self):
        self.temporary.cleanup()

    def check(self, code=None, require_game=False):
        report = Checker(self.root).run(require_game=require_game)
        if code:
            self.assertFalse(report["ok"])
            self.assertIn(code, {e["code"] for e in report["errors"]}, report)
        return report

    def mutate(self, change):
        catalog = read_catalog(self.root)
        change(catalog)
        write_catalog(self.root, catalog)

    def test_current_sources_pass_but_game_is_not_checked(self):
        result = self.check()
        self.assertTrue(result["ok"], result)
        self.assertEqual(result["stages"]["source_catalog"]["images"], 148)
        self.assertEqual(result["stages"]["game"]["status"], "not_checked")

    def test_missing_game_fails_strict_mode(self):
        self.check("game_missing", require_game=True)

    def test_incomplete_game_directory_is_not_silently_skipped(self):
        (self.root / "game").mkdir()
        self.check("game_missing")

    def test_duplicate_registration_is_rejected(self):
        self.mutate(lambda c: c["files"].append(copy.deepcopy(c["files"][0])))
        self.check("coverage")

    def test_changed_source_bytes_are_rejected(self):
        path = self.root / SOURCE / "BunnySprite.png"
        path.write_bytes(path.read_bytes() + b"changed")
        self.check("source_hash")

    def test_source_case_mismatch_is_rejected_on_windows_too(self):
        self.mutate(lambda c: c["files"][0].update(source_path="bg/Bunny_Bg (1).png"))
        self.check("source")

    def test_wrong_frame_grid_is_rejected(self):
        def change(c):
            e = next(x for x in c["files"] if x["runtime_alias"] == "bunny_idle")
            e["frame_grid"]["cell_height"] = 128
        self.mutate(change)
        self.check("frame_grid")

    def test_swapped_sleep_idle_aliases_cannot_be_blessed_by_catalog(self):
        def change(c):
            a = next(x for x in c["files"] if x["runtime_alias"] == "bunny_idle")
            b = next(x for x in c["files"] if x["runtime_alias"] == "bunny_sleep")
            a["runtime_alias"], b["runtime_alias"] = b["runtime_alias"], a["runtime_alias"]
        self.mutate(change)
        self.check("semantic_policy")

    def test_animated_preview_adoption_is_rejected(self):
        def change(c):
            e = next(x for x in c["files"] if x["status"] == "reference")
            e.update(status="use", runtime_alias="bad_preview", godot_target="res://assets/brown_bunny/" + e["source_path"])
        self.mutate(change)
        self.check("preview")

    def test_fps_loop_and_order_cannot_drift_from_policy(self):
        self.mutate(lambda c: c["animation_clips"][0].update(fps_initial=99, loop=False))
        self.check("animation_policy")

    def test_document_status_drift_is_rejected(self):
        p = self.root / "research/brown-bunny/legacy-baseline/asset_usage.md"
        p.write_text(p.read_text(encoding="utf8").replace("| BunnySprite.png | 66×48 | 采用 |", "| BunnySprite.png | 66×48 | 备用 |"), encoding="utf8")
        self.check("appendix")

    def test_adopted_runtime_copy_must_be_original_bytes(self):
        game = create_game_fixture(self.root)
        p = game / "assets/brown_bunny/BunnySprite.png"
        p.write_bytes(p.read_bytes() + b"changed")
        self.check("game_hash")

    def test_reserve_image_cannot_enter_game(self):
        game = create_game_fixture(self.root)
        (game / "wrong.png").write_bytes((self.root / SOURCE / "BunnySprite_Young.png").read_bytes())
        self.check("unapproved_image")

    def test_broken_resource_reference_is_rejected(self):
        game = create_game_fixture(self.root)
        (game / "bad.gd").write_text('extends Node\nvar art = preload("res://assets/Missing.png")\n', encoding="utf8")
        self.check("resource_reference")

    def test_absolute_research_reference_is_rejected(self):
        game = create_game_fixture(self.root)
        (game / "bad.gd").write_text('extends Node\nvar art = "E:/research/brown-bunny/preview.png"\n', encoding="utf8")
        self.check("external_reference")

    def test_inline_unregistered_spriteframes_is_rejected(self):
        game = create_game_fixture(self.root)
        (game / "bad.tres").write_text('[gd_resource type="Resource" format=3]\n[sub_resource type="SpriteFrames" id="bad"]\n[resource]\n', encoding="utf8")
        self.check("inline_spriteframes")

    def test_path_traversal_and_absolute_names_are_rejected(self):
        for path in ("../out.png", "/out.png", "x/../out.png", "E:/out.png", "x\\out.png", "x//out.png"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                safe_relative(path)

    def test_comment_paths_do_not_produce_false_references(self):
        code = '# "res://not-real.png"\nvar a = "res://real.png" # "res://also-not-real.png"\nvar b = "text#literal"'
        self.assertEqual(list(quoted_strings(code)), ["res://real.png", "text#literal"])

    def test_offline_certificate_note_does_not_hide_resource_errors(self):
        fatal, notes = engine_errors("ERROR: Failed to read the root certificate store.\nERROR: Missing texture\nSCRIPT ERROR: Parse Error\n")
        self.assertEqual(fatal, ["ERROR: Missing texture", "SCRIPT ERROR: Parse Error"])
        self.assertEqual(len(notes), 1)


if __name__ == "__main__":
    unittest.main()
