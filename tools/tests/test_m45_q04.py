"""Q04 production and rejection evidence on the real isolated P04 reference."""
from copy import deepcopy
import json
import sys
import unittest
from pathlib import Path
from collections import Counter

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m45_contract as con
import m45_generate as gen
import m45_q04 as raid

class CounterraidProduction(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.a=gen.generate_set("Q04",legacy_rules=True)
        cls.base=gen.base_for("Q04",legacy_rules=True)
    def test_three_real_archetypes_and_reproducibility(self):
        a=self.a
        self.assertEqual(a["statistics"]["distinct_routes"],24)
        self.assertEqual(a["statistics"]["scene_attempts"],144)
        self.assertEqual(len(a["top"]),3)
        self.assertEqual({d["route"]["special"]["archetype"] for d in a["top"]},{"long-side","pinch","convergence"})
        self.assertEqual(con.canonical(a),con.canonical(gen.generate_set("Q04",legacy_rules=True)))
        for c in a["top"]:
            self.assertTrue(con.verify(c))
            self.assertTrue(con.verify(json.loads(con.canonical(c))))
            self.assertEqual(c["goal"]["special"],c["route"]["special"])
            self.assertNotEqual(c["route"]["paths"],self.base["original_paths"])
    def test_nests_real_boundaries(self):
        for c in self.a["top"]:
            s=c["route"]["special"]
            self.assertEqual(len(s["reserved_cells"]),8)
            self.assertFalse(set(s["reserved_cells"]) & (set(c["scene"]["free_cells"])|set(c["scene"]["solid"])|set(c["route"]["road_cells"])|con.box_cells(c["goal"])|set(c["goal"]["seals"])))
            for n in s["markers"]:
                lane=c["route"]["expanded"][n["lane"]]
                self.assertEqual(con.cell(lane[n["approach_steps"]]),n["approach_cell"])
                self.assertEqual(len(n["footprint"]),4)
            damaged=deepcopy(c["goal"]);damaged["boxes"]["box"]=s["markers"][0]["cell"];damaged["box_footprints"]["box"]=[s["markers"][0]["cell"]]
            with self.assertRaises(ValueError):
                raid.validate(c["brief"],c["route"],c["scene"],damaged,c["wave"],self.base)
    def test_no_shortcut_in_reinforcement_squad(self):
        for c in self.a["top"]:
            w=c["wave"]["waves"][1]
            self.assertEqual([len(x["spawns"]) for x in c["wave"]["waves"]],[15,17,15,20,16])
            for side in raid.SIDES:
                fit=w["branch_receipts"][side]
                self.assertEqual(w["branches"][side],[r for r in w["spawns"] if r.get("counterraid_group")!=side])
                self.assertEqual(fit["direct"],15)
                self.assertEqual(fit["same_mouth_tick_pairs"],0)
                self.assertEqual(fit["unforced_serious_frames"],0)
            damaged=deepcopy(c["wave"]);damaged["waves"][1]["branches"]["north"].append(w["branches"]["north"][0])
            with self.assertRaises(ValueError):
                raid.validate(c["brief"],c["route"],c["scene"],c["goal"],damaged,self.base)
