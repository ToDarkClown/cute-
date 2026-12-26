"""V5 isolated packet contracts, all native validation is separately recorded."""
from collections import Counter
import hashlib,json,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools"))
from m45_contract import FROZEN,canonical,digest
from m45_trial_v5 import prepare_v5, write_play_packet
from m45_trial_v4 import project_trial_v4
from m45_review import crop_fraction_v5

def read(cid):return json.loads((FROZEN/(cid+".json")).read_bytes())
class V5Integration(unittest.TestCase):
    def test_boss_uses_its_own_lane_and_v4_is_replayable(self):
        for q in ("Q08","Q30"):
            for suffix in "ABC":
                raw=read(q+"-"+suffix);_,p=prepare_v5(raw)
                r=p["trial_v5"]["map"]["route_metrics"];b=p["trial_v4"]["boss"]
                self.assertTrue(33<=r["steps"]<=37);self.assertEqual(r["distance_px"],56*r["steps"])
                self.assertEqual(r["lane"],b["boss_lane"]);self.assertEqual((b["effective_hp"],b["speed_multiplier"]),(944,.6))
                self.assertEqual((b["boss_wave"],b["cleanup_wave"]),(6,7))
                self.assertEqual(project_trial_v4(raw)["trial_v4"]["boss"]["speed_multiplier"],.55)
    def test_alias_packet_and_fixed_rewards(self):
        c,p=prepare_v5(read("Q18-A"))
        alt=json.loads((ROOT/"game/tests/m45_derived/Q18-A-long.json").read_bytes())
        with tempfile.TemporaryDirectory() as t:
            c2,p2,ch,eh=write_play_packet(alt,Path(t))
            self.assertEqual(c,c2);self.assertEqual(p,p2);self.assertEqual(hashlib.sha256(canonical(p)).hexdigest(),eh)
        self.assertEqual(p["trial_v5"]["map"]["route_metrics"]["steps"],36)
        self.assertEqual(crop_fraction_v5(c)["v5"],[2,3])
    def test_exp_keeps_slots_and_units(self):
        raw=read("Q14-C");_,a=prepare_v5(raw,wave_variant="exp");old=project_trial_v4(raw,wave_variant="exp")
        self.assertEqual(len(a["trial_v5"]["burn_stagger"]),3)
        for change in a["trial_v5"]["burn_stagger"]:
            self.assertGreater(change["tick_gap_after"],change["tick_gap_before"])
            self.assertNotEqual(change["new"][0][0],change["new"][1][0])
        for w,prev in zip(a["wave"]["waves"],old["wave"]["waves"]):
            self.assertEqual([(r["lane"],r["at_tick"]) for r in w["spawns"]],[(r["lane"],r["at_tick"]) for r in prev["spawns"]])
            payload=lambda rr:Counter(canonical({k:v for k,v in x.items() if k not in ("lane","at_tick")}) for x in rr)
            self.assertEqual(payload(w["spawns"]),payload(prev["spawns"]))
            self.assertEqual((w["capacity"]["same_tick_pairs"],w["capacity"]["severe_ticks"]),(0,0))
    def test_seals_and_tiers(self):
        for x,needle in (("Q09-A",{39,78}),("Q13-A",None)):
            raw=read(x);d,p=prepare_v5(raw);m=p["trial_v5"]
            self.assertEqual(m["source_digest"],digest(raw))
            if needle:self.assertEqual(set(p["native"]["seals"]),needle)
            else:self.assertIn(62,p["native"]["free_cells"])
            self.assertEqual(m["actor_stages"]["longneck"]["range"],[110,123,138])
            self.assertEqual(m["actor_stages"]["mushroom"]["range"],[123,138,154])
            self.assertEqual(m["actor_stages"]["bigmouth"]["range"],[94,98,102])
