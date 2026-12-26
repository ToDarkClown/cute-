"""Q08 regression gates on exported real P12 and approved Q maps.
These are contract checks, not balance or simulated wins.
"""
import copy
import json
from pathlib import Path
import sys
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m45_contract
import m45_q08


class Q08NativeBossTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ref=json.loads((m45_contract.REFERENCE/"Q08.json").read_text(encoding="utf-8"))
        cls.data=[json.loads((m45_contract.FROZEN/("Q08-"+letter+".json")).read_text(encoding="utf-8")) for letter in "ABC"]

    def valid(self,c,ref=None):
        m45_q08.validate(c["brief"],c["route"],c["scene"],c["goal"],c["wave"],ref or self.ref)

    def test_native_p12_identity_and_seven_waves(self):
        cfg,line=m45_q08.reference_boss(self.ref)
        self.assertEqual(cfg,{"hp":590,"id":"lantern_warden","tactics_revision":1})
        self.assertEqual(line["enemy"],"shell_slime")
        self.assertEqual(line["at_tick"],94)
        self.assertEqual([len(w["spawns"]) for w in self.ref["waves"]],[15,15,15,15,17,18,15])
        for c in self.data:
            self.valid(c)
            flags=[[row for row in w["spawns"] if row.get("boss")] for w in c["wave"]["waves"]]
            self.assertEqual([len(rows) for rows in flags],[0,0,0,0,0,1,0])
            self.assertEqual(flags[5][0]["lane"],c["goal"]["special"]["boss_lane"])

    def test_real_tactical_difference_without_new_boss(self):
        specs=[c["goal"]["special"] for c in self.data]
        self.assertEqual(len({s["tactic"] for s in specs}),3)
        self.assertEqual(len({c["route"]["fingerprint"] for c in self.data}),3)
        self.assertTrue(any(s["shared_tail_fraction"]>=.6 for s in specs))
        self.assertTrue(any(len(s["paths"])==3 and s["shared_tail_fraction"]<.32 for s in specs))
        for c in self.data:
            self.assertTrue(any(len(f)==4 for f in c["goal"]["box_footprints"].values()))

    def test_dialogue_overlay_cannot_disagree_with_model_lane(self):
        c=copy.deepcopy(self.data[0])
        c["route"]["special"]["markers"][0]["cell"]=(c["route"]["special"]["markers"][0]["cell"]+1)%120
        c["goal"]["special"]=copy.deepcopy(c["route"]["special"])
        with self.assertRaisesRegex(ValueError,"Q08_SPECIAL"):self.valid(c)

    def test_native_phase_timing_inventory_and_failure_negatives(self):
        c=copy.deepcopy(self.data[0])
        boss=next(row for row in c["wave"]["waves"][5]["spawns"] if row.get("boss"))
        boss["at_tick"]+=1
        with self.assertRaisesRegex(ValueError,"Q08_TIMING|Q08_BOSS"):self.valid(c)
        c=copy.deepcopy(self.data[0])
        c["wave"]["waves"][6]["spawns"].pop()
        with self.assertRaisesRegex(ValueError,"Q08_INVENTORY"):self.valid(c)
        c=copy.deepcopy(self.data[0])
        c["goal"]["box_footprints"]={k:[a] for k,a in c["goal"]["boxes"].items()}
        with self.assertRaisesRegex(ValueError,"Q08_LARGE_TREASURE"):self.valid(c)
        ref=copy.deepcopy(self.ref);ref["mechanic_spec"]["mechanics"]["rules"].remove("low_fog")
        with self.assertRaisesRegex(ValueError,"Q08_REFERENCE"):self.valid(self.data[0],ref)

if __name__=="__main__":unittest.main()

