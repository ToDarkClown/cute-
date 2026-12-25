"""Unit tests for M4/M5 Trial v4 rules, seals, 60% attack radius, boss, escort 4-segment, waves & receipts."""
from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

from m45_contract import FROZEN, frozen_index
import m45_effective as v3_eff
from m45_escort_v4 import build_escort_v4_special
from m45_receipts_v4 import receipts_for_candidate, scenery_cluster_receipt
from m45_seal_v4 import evaluate_seal_candidates, load_v4_rules, v4_actor_radii
from m45_trial_v4 import SCHEMA_V4, project_trial_v4, view_as_candidate_v4
from m45_waves_v4 import build_experimental_waves


class TrialV4Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.idx = frozen_index(FROZEN)

    def _load(self, cid: str) -> dict:
        return json.loads((FROZEN / self.idx["files"][cid]).read_bytes())

    def test_01_three_tier_range_values_and_idempotence(self):
        """60% non-melee enemy attack radius starts from 90% rounded int, keeps bigmouth/healer/bell, HG +32 once."""
        c = self._load("Q09-A")
        raw_ref = v3_eff.read_reference(c)
        r_orig = v4_actor_radii(raw_ref, "original")
        r_90 = v4_actor_radii(raw_ref, "legacy_90")
        r_60 = v4_actor_radii(raw_ref, "trial_60")

        expected_60 = {
            "bigmouth": (94, 94),
            "healer": (184, 184),
            "bell": (182, 182),
            "fog": (97, 97),
            "deepseek": (123, 155),
            "claude": (119, 151),
            "longneck": (110, 142),
            "mushroom": (123, 155),
        }
        for actor, (rad, hrad) in expected_60.items():
            self.assertEqual(r_60[actor]["radius"], rad, actor)
            self.assertEqual(r_60[actor]["high_radius"], hrad, actor)
            self.assertEqual(r_60[actor]["legacy_90_radius"], r_90[actor]["radius"], actor)
            self.assertEqual(r_60[actor]["original_radius"], r_orig[actor]["radius"], actor)

        # Q02/Q25 lower base table check
        c25 = self._load("Q25-C")
        ref25 = v3_eff.read_reference(c25)
        r25_60 = v4_actor_radii(ref25, "trial_60")
        self.assertEqual(r25_60["bigmouth"]["radius"], 94)
        self.assertEqual(r25_60["healer"]["radius"], 184)
        self.assertEqual(r25_60["longneck"]["radius"], 104)
        self.assertEqual(r25_60["longneck"]["high_radius"], 104)

        # Idempotence: projecting twice never double-shrinks
        p1 = project_trial_v4(c, profile="trial_v4")
        self.assertEqual(p1["native"]["actors"]["longneck"]["radius"], 110)
        self.assertEqual(p1["native"]["actors"]["longneck"]["high_radius"], 142)

    def test_02_q09a_seal_relocation_and_general_seal_algo(self):
        """Q09-A moves seals to [39, 78], releasing [69, 86], keeping free golden highground 79 & free mouth anchor."""
        c = self._load("Q09-A")
        p_v4 = project_trial_v4(c, profile="trial_v4")
        p_90 = project_trial_v4(c, profile="legacy_90")
        p_r60 = project_trial_v4(c, profile="range_only_60")

        self.assertEqual(p_v4["native"]["seals"], [39, 78])
        self.assertIn(69, p_v4["native"]["free_cells"])
        self.assertIn(86, p_v4["native"]["free_cells"])
        self.assertNotIn(39, p_v4["native"]["free_cells"])
        self.assertNotIn(78, p_v4["native"]["free_cells"])
        self.assertIn(79, p_v4["native"]["free_cells"])

        # Legacy 90 & range_only_60 preserve original seals [69, 86]
        self.assertEqual(p_90["native"]["seals"], [69, 86])
        self.assertEqual(p_r60["native"]["seals"], [69, 86])

        # General algorithm ranks 39 #1 and flags old seal 69 as weak
        ev = evaluate_seal_candidates(c, v3_eff.read_reference(c), range_mode="trial_60")
        self.assertIn(39, ev["recommended_seals"])
        old_69 = next(x for x in ev["current_seals_audit"] if x["cell"] == 69)
        self.assertEqual(old_69["flag"], "WEAK_OR_LOW_VALUE")

    def test_03_outpost_reward_reads_real_source_bonus(self):
        c25 = self._load("Q25-C")
        p25 = project_trial_v4(c25, profile="trial_v4")
        om = p25["trial_v4"]["outpost"]
        self.assertIsNotNone(om)
        self.assertEqual(om["reward_coins"], 180)
        self.assertEqual(om["claim_key"], "frontline_scout_g010")
        self.assertEqual(om["currency_scope"], "isolated_simulation_preview")

    def test_04_boss_trial_hp_and_speed_with_legacy_toggle(self):
        c30 = self._load("Q30-A")
        p_v4 = project_trial_v4(c30, profile="trial_v4")
        p_leg = project_trial_v4(c30, profile="trial_v4", legacy_boss=True)
        self.assertEqual(p_v4["trial_v4"]["boss"]["original_hp"], 590)
        self.assertEqual(p_v4["trial_v4"]["boss"]["effective_hp"], 944)
        self.assertAlmostEqual(p_v4["trial_v4"]["boss"]["speed_multiplier"], 0.55)
        self.assertTrue(p_v4["trial_v4"]["boss"]["alerts_enabled"])
        self.assertEqual(p_v4["goal"]["special"]["boss"]["hp"], 944)
        self.assertEqual(p_leg["trial_v4"]["boss"]["effective_hp"], 590)
        self.assertAlmostEqual(p_leg["trial_v4"]["boss"]["speed_multiplier"], 1.0)
        self.assertEqual(p_leg["goal"]["special"]["boss"]["hp"], 590)

    def test_05_escort_four_segment_and_extended_long_route(self):
        """All 6 frozen escort maps + derived Q18-A-long project to 7-wave 4-segment with safe ambushes."""
        for cid in ("Q18-A", "Q18-B", "Q18-C", "Q07-A", "Q07-B", "Q07-C"):
            c = self._load(cid)
            p = project_trial_v4(c, profile="trial_v4")
            sp = p["goal"]["special"]
            self.assertEqual(sp["schedule_mode"], "seven_waves_four_segments")
            self.assertEqual(len(sp["stations"]), 4)
            self.assertEqual(len(sp["wave_plan"]), 7)
            self.assertEqual([w["mode"] for w in sp["wave_plan"]], ["drive", "hold", "drive", "hold", "drive", "hold", "drive"])
            self.assertEqual(len(p["native"]["ambushes"]), 8)
            for amb in p["native"]["ambushes"]:
                self.assertEqual(amb["at_tick"] - amb["warning_tick"], 60)
                self.assertGreaterEqual(amb["clearance_px"], 200.0)
                self.assertGreaterEqual(amb["world_clearance_min_warn_window_px"], 140.0)
                self.assertGreaterEqual(amb["unintervened_hit_seconds"], 1.8)
            # Legacy escort comparison retains 7 stops
            p_leg = project_trial_v4(c, profile="trial_v4", legacy_escort=True)
            self.assertEqual(len(p_leg["goal"]["special"]["stations"]), 7)

        c_long = json.loads((ROOT / "game/tests/m45_derived/Q18-A-long.json").read_bytes())
        p_long = project_trial_v4(c_long, profile="trial_v4")
        self.assertEqual(len(p_long["goal"]["special"]["stations"]), 4)
        self.assertEqual(len(c_long["route"]["expanded"][0]) - 1, 36)
        self.assertTrue(all(a["tier"] == 0 and a["world_clearance_min_warn_window_px"] >= 168.0 for a in p_long["native"]["ambushes"]))

    def test_06_differentiated_experimental_waves_preserve_floor_and_totals(self):
        for cid in ("Q09-A", "Q12-A", "Q14-C", "Q21-A"):
            c = self._load(cid)
            raw_ref = v3_eff.read_reference(c)
            orig_counts = [len(w["spawns"]) for w in c["wave"]["waves"]]
            p_exp = project_trial_v4(c, profile="trial_v4", wave_variant="exp")
            exp_spawns = p_exp["native"]["wave_spawns"]
            self.assertEqual([len(w) for w in exp_spawns], orig_counts)
            for wi, w in enumerate(exp_spawns):
                self.assertGreaterEqual(len(w), 15)
                # Ensure shell_thrower carries throw_damage
                for ev in w:
                    if ev["enemy"] == "shell_thrower":
                        self.assertIn("throw_damage", ev)
                # Ensure 0 same-mouth same-tick
                seen = set()
                for ev in w:
                    mouth = tuple(c["route"]["paths"][ev["lane"]][0])
                    key = (mouth, ev["at_tick"])
                    self.assertNotIn(key, seen, f"{cid} W{wi+1} same-mouth-tick {key}")
                    seen.add(key)

    def test_07_all_90_frozen_maps_project_cleanly_and_scenery_clusters_extracted(self):
        batch3_with_clusters = 0
        for cid, fname in sorted(self.idx["files"].items()):
            c = json.loads((FROZEN / fname).read_bytes())
            p = project_trial_v4(c, profile="trial_v4")
            self.assertEqual(p["schema"], SCHEMA_V4)
            v = view_as_candidate_v4(c, p)
            self.assertTrue(v["view_only"])
            sc = scenery_cluster_receipt(c)
            if int(cid.split("-")[0][1:]) >= 9:
                self.assertEqual(sc["source"], "production_clusters")
                self.assertTrue(len(sc["cluster_ids"]) >= 1)
                batch3_with_clusters += 1
            rec = receipts_for_candidate(c, p)
            self.assertEqual(rec["human_playtest"], "untested")
        self.assertEqual(batch3_with_clusters, 66)


if __name__ == "__main__":
    unittest.main()
