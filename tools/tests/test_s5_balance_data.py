"""Fault injection for the independently versioned combat data checker."""
import json
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from check_s5_balance import ROOT,check


class BalanceDataTests(unittest.TestCase):
    def setUp(self):
        self.temporary=tempfile.TemporaryDirectory(prefix="s5-balance-",dir=ROOT/"tmp")
        self.addCleanup(self.temporary.cleanup)
        self.root=Path(self.temporary.name)
        files=["design/garden-guard/balance_v2/balance_spec.json","design/garden-guard/balance_v2/campaign_proposal.json","game/data/s5_balance_v2.json","game/scripts/garden_guard/s5_progress.gd","tools/policy_garden_guard_s5_guardian_refresh.json"]
        files += [p.relative_to(ROOT).as_posix() for p in (ROOT/"game/data/campaign100").glob("g*.json")]
        for relative in files:
            destination=self.root/relative;destination.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(ROOT/relative,destination)
    def mutate(self,path,action):
        target=self.root/path;data=json.loads(target.read_text(encoding="utf-8"));action(data)
        target.write_text(json.dumps(data),encoding="utf-8")
    def test_reviewed_runtime_passes(self):
        result=check(self.root)
        self.assertEqual([],result["failures"])
        self.assertEqual(516,result["waves"])
    def test_guardian_stat_drift_rejected(self):
        self.mutate("game/data/s5_balance_v2.json",lambda d:d["guardians"][0].update(damage=99))
        self.assertTrue(check(self.root)["failures"])
    def test_enemy_resistance_drift_rejected(self):
        self.mutate("game/data/s5_balance_v2.json",lambda d:d["enemies"][2].update(physical_resist_pct=95))
        self.assertIn("resistance caps",check(self.root)["failures"])
    def test_authored_stagger_cannot_be_replaced_with_simultaneous(self):
        self.mutate("game/data/campaign100/g001.json",lambda d:d["waves"][0]["spawns"][1].update(at_tick=0))
        self.assertIn("G001 exact authored queue",check(self.root)["failures"])
    def test_unknown_revision_rejected(self):
        self.mutate("game/data/campaign100/g100.json",lambda d:d.update(schedule_revision="future"))
        self.assertIn("G100 version",check(self.root)["failures"])
    def test_unmapped_talent_rejected(self):
        self.mutate("game/data/s5_balance_v2.json",lambda d:d["talent_mapping"].pop("paper_guard"))
        self.assertIn("all legacy talent nodes mapped",check(self.root)["failures"])

if __name__=="__main__":unittest.main()
