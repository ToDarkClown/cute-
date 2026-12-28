"""Formal-catalog acceptance for the G005-G015 authored difficulty wave; no engine or save writes."""
import json
import unittest
from collections import Counter
from pathlib import Path

GAME = Path(__file__).resolve().parents[2] / "game"

def load(path):
    return json.loads(path.read_text(encoding="utf-8"))

def read_resource(uri):
    assert uri.startswith("res://data/")
    return load(GAME / uri.removeprefix("res://"))

def within(wave, ticks):
    times = [spawn["at_tick"] for spawn in wave["spawns"]]
    return max(sum(start <= t <= start + ticks for t in times) for start in times)

class OpeningCadence(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        index = load(GAME / "data/campaign_s7/world.json")
        cls.rows = {r["id"]:r for reg in index["regions"] for ch in reg["chapters"] for r in ch["levels"]}

    def load_pair(self, n):
        entry = self.rows[f"G{n:03d}"]
        # Use the explicitly archived predecessor so newer revision history remains usable.
        prior = next(r for r in entry["history"] if "/history/intro-20261218/" in r["path"])
        return read_resource(prior["path"]), read_resource(entry["path"])

    def test_formal_numbering_save_history_and_unchanged_mechanics(self):
        for n in range(5, 16):
            with self.subTest(level=n):
                old, new = self.load_pair(n)
                self.assertEqual(new["id"], old["id"])
                self.assertEqual(new["content_revision"], self.rows[new["id"]]["revision"])
                self.assertGreater(new["content_revision"], old["content_revision"])
                self.assertEqual(new["difficulty"], self.rows[new["id"]]["difficulty"])
                for k in ("goal", "mechanics", "enabled_terrain", "recipe", "hp_multiplier", "granary_hp", "initial_food", "team_cap", "first_clear_unlocks", "unlock_after", "economy"):
                    self.assertEqual(old.get(k),new.get(k),k)
                self.assertEqual(len(old["waves"]), len(new["waves"]))
                # Every ranged encounter keeps the same wave, lane and per-enemy properties (including armor).
                for a,b in zip(old["waves"],new["waves"]):
                    def ranged(w):
                        return [dict((k,v) for k,v in s.items() if k != "at_tick") for s in w["spawns"] if s["enemy"]=="shell_thrower"]
                    old_shots = Counter(json.dumps(s,sort_keys=True) for s in ranged(a))
                    now_shots = Counter(json.dumps(s,sort_keys=True) for s in ranged(b))
                    # A later ranged-balance layer may convert ordinary slimes into throwers,
                    # but never erase an existing encounter to hide a measured regression.
                    # G014 W1 was strengthened in reviewed r5 (090615d3):
                    # the encounter remains on lane 1; damage 8 -> 12, armor 6.
                    # Verify this exact historical amendment, not a generic exception.
                    if n == 14 and a["wave"] == 1:
                        before = json.dumps({"enemy":"shell_thrower","lane":1,"throw_damage":8},sort_keys=True)
                        after = json.dumps({"enemy":"shell_thrower","lane":1,"throw_damage":12,"throw_armor":6},sort_keys=True)
                        archive = read_resource("res://data/campaign_s7/history/curve-20261220/g014-r4.json")
                        self.assertEqual(archive["content_revision"],4)
                        self.assertGreaterEqual(new["content_revision"],5)
                        self.assertEqual(Counter(json.dumps(s,sort_keys=True) for s in ranged(archive["waves"][0])),Counter({before:1}))
                        self.assertEqual(old_shots[before],1)
                        self.assertEqual(now_shots[after],1)
                        old_shots[before] -= 1
                        old_shots[after] += 1
                    self.assertFalse(old_shots - now_shots)
                    times = [s["at_tick"] for s in b["spawns"]]
                    self.assertEqual(times, sorted(set(times)))
                    self.assertEqual(times[0],0)
                self.assertEqual(new["threat_budget"], [w["resolved_threat"] for w in new["waves"]])

    def test_peaks_shift_lanes_without_adding_enemies(self):
        for n in (5,10):
            old, new = self.load_pair(n)
            finale = new["waves"][-1]
            self.assertEqual(sum(len(w["spawns"]) for w in old["waves"]),sum(len(w["spawns"]) for w in new["waves"]))
            def signature(level):
                return Counter("rank_and_file" if s["enemy"] in ("shell_thrower","slime") else s["enemy"] for w in level["waves"] for s in w["spawns"])
            self.assertEqual(signature(old),signature(new))
            self.assertEqual({s["lane"] for s in finale["spawns"]},{0,1})
            self.assertGreaterEqual(within(finale,80),3)
            self.assertLess(finale["spawns"][-1]["at_tick"],old["waves"][-1]["spawns"][-1]["at_tick"])

    def test_recovery_reduces_repetition_and_preserves_order_goal(self):
        for n in (6,7,8,9,11,12,13,14):
            old, new = self.load_pair(n)
            self.assertLess(sum(len(w["spawns"]) for w in new["waves"]),sum(len(w["spawns"]) for w in old["waves"]))
            self.assertLess(new["waves"][-1]["spawns"][-1]["at_tick"],old["waves"][-1]["spawns"][-1]["at_tick"])
            self.assertLess(within(new["waves"][-1],80),3)
        old, new = self.load_pair(15)
        self.assertEqual(new["goal"], "harvest")
        self.assertEqual(new["mechanics"]["orders"], old["mechanics"]["orders"])
        self.assertEqual(new["mechanics"]["orders"],{"leafy":2, "daikon":1})
        self.assertLess(sum(new["threat_budget"]),sum(old["threat_budget"]))

if __name__ == "__main__":
    unittest.main()
