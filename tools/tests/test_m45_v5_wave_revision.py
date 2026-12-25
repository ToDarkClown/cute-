"""V5.1 Q14-C evidence-driven local hotfix; non-selected projections stay bit-identical."""
import unittest,sys,json
from pathlib import Path
from collections import Counter
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m45_live_v5 as live
from m45_trial_v5 import prepare_v5 as old

class LiveWaveCase(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.c=json.loads((live.FROZEN/"Q14-C.json").read_bytes())
    def test_orig_retained_and_new_exp_separate_from_both_parents(self):
        _,p=live.prepare_v5(self.c); self.assertEqual(p,old(self.c)[1])
        _,e=live.prepare_v5(self.c,wave_variant="exp")
        _,h=old(self.c,wave_variant="exp")
        from m45_q14_wave_r2 import prepare_v5 as replay_r2
        _,second=replay_r2(self.c,wave_variant="exp")
        self.assertEqual(e["trial_v5"]["wave_experiment"]["first_experiment_id"],h["effective_id"])
        self.assertEqual(e["trial_v5"]["wave_experiment"]["previous_effective_id"],second["effective_id"])
        self.assertEqual(e["trial_v5"]["wave_experiment"]["basis"],p["effective_id"])
        self.assertNotIn(e["effective_id"],(h["effective_id"],p["effective_id"]))
        for n in (0,1,2,3):self.assertEqual(e["wave"]["waves"][n],p["wave"]["waves"][n])
        for a,b in zip(e["wave"]["waves"],p["wave"]["waves"],strict=True):
            self.assertTrue(a["capacity"]["accepted"])
            self.assertEqual([(r["at_tick"],r["lane"]) for r in a["spawns"]],[(r["at_tick"],r["lane"]) for r in b["spawns"]])
            self.assertFalse(a["capacity"]["same_tick_pairs"]);self.assertFalse(a["capacity"]["severe_ticks"])
        rc=lambda v:Counter(r["enemy"] for w in v["wave"]["waves"] for r in w["spawns"] if r["enemy"] in (live.HOT,live.THROW))
        self.assertEqual(rc(second),rc(h));self.assertEqual(rc(h),{live.THROW:7,live.HOT:6})
        self.assertEqual(rc(e),{live.THROW:6,live.HOT:4});self.assertEqual(rc(p),{live.THROW:5,live.HOT:3})
    def test_other_featured_exp_exactly_unchanged(self):
        for cid in ("Q09-A","Q12-A","Q21-A"):
            c=json.loads((live.FROZEN/(cid+".json")).read_bytes())
            self.assertEqual(live.prepare_v5(c,wave_variant="exp"),old(c,wave_variant="exp"))
