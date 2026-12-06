from copy import deepcopy
import json
from pathlib import Path
import sys
import tempfile
import unittest

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
from campaign_s7 import (  # noqa: E402
    GAME, TEMPLATES, WORLD, audit_catalog, catalog_entries, compile_level,
    read, signatures, write_new,
)


class CampaignPipelineTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.registry = read(TEMPLATES)
        cls.themes = read(GAME / "data/s5_scene_themes.json")["themes"]
        cls.plan = read(Path(__file__).with_name("campaign_s7_plan.json"))

    def compile(self, seed=117, changes=None):
        plan = deepcopy(self.plan)
        if changes:
            changes(plan)
        return compile_level(plan, self.registry, self.themes, seed)

    def test_seeded_flat_output_is_reproducible_and_variants_are_reachable(self):
        first = self.compile()
        self.assertEqual(first, self.compile())
        self.assertEqual(first["id"], "G301")
        self.assertEqual(first["chapter"], 31)
        self.assertEqual(first["campaign_rules"], 2)
        self.assertEqual(len(first["recipe"]["variants"][0]["paths"]), 1)
        self.assertEqual(first["waves"][0]["spawns"][0]["at_tick"], 0)
        variants = {self.compile(seed)["waves"][-1]["spawns"][0]["enemy"] for seed in range(10)}
        self.assertEqual(variants, {"shell_slime", "slime"})

    def test_budget_and_counter_validation_tracks_selected_content(self):
        with self.assertRaisesRegex(ValueError, "超过预算"):
            self.compile(changes=lambda plan: plan["waves"][1].update(budget=1))
        with self.assertRaisesRegex(ValueError, "可招募守卫"):
            self.compile(changes=lambda plan: plan["available_recruits"].remove("mushroom"))
        with self.assertRaisesRegex(ValueError, "目标与地图模板不兼容"):
            self.compile(changes=lambda plan: plan.update(goal="dual"))

    def test_fingerprints_ignore_palette_and_collinear_waypoints(self):
        original = self.compile()
        recolored = deepcopy(original)
        recolored["map"] = "M03"
        recolored["recipe"]["variants"][0]["paths"][0].insert(1, [3, 3])
        self.assertEqual(signatures(original), signatures(recolored))
        recolored["initial_food"] += 1
        self.assertEqual(signatures(original)[0], signatures(recolored)[0])
        self.assertNotEqual(signatures(original)[1], signatures(recolored)[1])

    def test_future_economy_is_explicit_and_optional(self):
        self.assertNotIn("economy", self.compile())
        row = self.compile(changes=lambda plan: plan.update(economy={"first": 120, "replay": 12}))
        self.assertEqual(row["economy"], {"first": 120, "replay": 12})
        with self.assertRaisesRegex(ValueError, "经济字段"):
            self.compile(changes=lambda plan: plan.update(economy={"first": -10}))

    def test_write_new_preserves_preexisting_output(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "stage.json"
            write_new(path, self.compile())
            before = path.read_bytes()
            with self.assertRaises(FileExistsError):
                write_new(path, self.compile(118))
            self.assertEqual(path.read_bytes(), before)

    def test_manifest_references_sparse_ordered_ids_without_reading_maps(self):
        with tempfile.TemporaryDirectory() as temporary:
            game = Path(temporary)
            world = game / "world.json"
            manifest = {"version": 1, "regions": [{"id": "region", "version": 1, "chapters": [
                {"id": "chapter", "number": 301, "levels": [
                    {"id": "G1003", "revision": 1, "path": "res://data/absent.json", "unlock_after": None},
                    {"id": "G2051", "revision": 1, "path": "res://data/absent_2.json", "unlock_after": "G1003"},
                ]}
            ]}]}
            world.write_text(json.dumps(manifest), encoding="utf-8")
            self.assertEqual([row["id"] for _, _, row, _ in catalog_entries(world, game)], ["G1003", "G2051"])
            manifest["regions"][0]["chapters"][0]["levels"].reverse()
            world.write_text(json.dumps(manifest), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "前置关卡"):
                list(catalog_entries(world, game))

    def test_formal_world_allows_authored_templates_without_play_duplicates(self):
        audit = audit_catalog(WORLD)
        self.assertGreater(audit["levels"], 0)
        levels = {row["id"]: read(path) for _, _, row, path in catalog_entries(WORLD)}
        for group in audit["repeated_geometry"]:
            with self.subTest(shared_geometry=group):
                self.assertTrue(all(levels[level_id].get("map_template") for level_id in group))
        self.assertEqual(audit["repeated_play"], [])


if __name__ == "__main__":
    unittest.main()
