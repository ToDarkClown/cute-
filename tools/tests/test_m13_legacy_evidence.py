"""Small read-only unit tests for the distinction between ability casts and paid results."""
import sys, unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from run_m13_legacy_qa import evidence

def row(target="bell_duet",paid=True):
    return {"technical_pass":True,"tag":"test","level":"G227","focus":target,"opening":{"food":8},"goal":"normal",
     "result":{"category":"normal-grain-model","outcome":"defeat","hp":0,"waves":[{"wave":1,"phase":"defeat","ticks":10}],
     "chosen_routes":{"a":target},"evolutions":[[1,"a",target,1,4,0]] if paid else [],
     "evolution_contributions":{"violations":[],"effects":{},"witnesses":{},"by_wave":{}}}}
def add(r,effect,proof,req,value,wave_evidence=False):
    target=r["focus"];key=f"{target}/E1/{effect}/{proof}/R{req}"
    path=r["result"]["evolution_contributions"]
    if wave_evidence:
        path["by_wave"]={"1":{key:{"required_tier":req,"proof":proof,"quantity":value}}}
    else:
        path["witnesses"][key]=[{"wave":1,"tick":19,"unit_id":4,"target_id":9,
           "evidence":{"effect":effect,"proof":proof,"required_tier":req,"value":value}}]
    return r
class M13EvidenceTests(unittest.TestCase):
    def test_cooldown_or_grant_is_not_early_action(self):
        for effect,p,req,x in [("duet_advance","realized",1,8),("actual_action_after_advance","scheduled",1,1),("actual_action_after_advance","realized",0,1),("actual_action_after_advance","realized",1,0)]:
            self.assertFalse(evidence(add(row(),effect,p,req,x))["witnesses"])
    def test_positive_route_specific_increment(self):
        for route,effect in [("fog_corridor","rain_net_step"),("fog_runner","rain_net_step"),("deepseek_pool","tidal_relocated_step"),("claude_trap","fire_tick"),("bell_duet","actual_action_after_advance")]:
            self.assertEqual(len(evidence(add(row(route),effect,"realized",1,2))["witnesses"]),1)
    def test_realized_wave_cannot_precede_any_purchase(self):
        with self.assertRaises(ValueError):evidence(add(row(paid=False),"actual_action_after_advance","realized",1,1,True))
    def test_failed_battle_is_retained(self):
        out=evidence(row());self.assertEqual(out["outcome"],"defeat");self.assertEqual(out["last_wave"],1)
    def test_fixture_does_not_count_as_natural(self):
        r=row();r["result"]["category"]="controlled";self.assertRaises(ValueError,evidence,r)
if __name__=="__main__":unittest.main()
