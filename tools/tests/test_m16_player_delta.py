"""M16 exact-delta and retained M15 media invariants (no launch, no real save)."""
import json,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools"))
import m16_player_delta as m
import check_m15_formal as gate

class M16Delta(unittest.TestCase):
    def test_historical_policy_remains_exact(self):
        raw=(ROOT/m.BASE).read_bytes()
        self.assertEqual(m.sha(raw),m.BASE_SHA)
        self.assertEqual(len(gate.positive_names(raw.decode().splitlines())),7720)
        self.assertEqual(m.sha((ROOT/m.SEAL).read_bytes()),m.MEDIA_SHA)

    def test_reject_tampered_addition_and_old_media(self):
        if not m.active():
            self.skipTest("M16 assets not activated yet")
        data=json.loads((ROOT/"game/data/campaign/player_media.bin").read_bytes())
        m.verify_media(data["media"],data["bytes"])
        old=json.loads((ROOT/m.SEAL).read_bytes())
        b=dict(data["bytes"])
        target=next(iter(old["bytes"]))
        b[target]=[b[target][0],"f"*64]
        with self.assertRaises(ValueError):m.verify_media(data["media"],b)
        im=dict(data["media"])
        im["res://assets/unknown.png"]=["res://.godot/imported/unknown.ctex"]
        with self.assertRaises(ValueError):m.verify_media(im,data["bytes"])
        im.pop("res://assets/unknown.png")
        del im[next(iter(old["media"]))]
        with self.assertRaises(ValueError):m.verify_media(im,data["bytes"])

    def test_active_exact(self):
        if not m.active():
            self.skipTest("M16 assets not activated yet")
        d=m.policy()
        baseline=set((ROOT/m.BASE).read_text("utf8").splitlines())
        from m16r_player_delta import policy as revision_policy
        prior=baseline|{x["path"] for x in d["additions"]}
        rev=revision_policy(ROOT,sorted(prior))
        self.assertEqual(set(m.historical_m16r_names())-baseline,{x["path"] for x in d["additions"]}|({x["path"] for x in rev["additions"]} if rev else set()))
        summary=gate.check()
        self.assertEqual(summary["source_members"],len(m.current_names()))
        self.assertEqual(summary["real_registered_music"],11)

if __name__=="__main__":unittest.main()
