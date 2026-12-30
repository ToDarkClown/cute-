"""Normal player source selection. No engine, real save, or export."""
import json
import unittest
import sys
from pathlib import Path
from hashlib import sha256
from zipfile import ZipFile
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m15_export_policy as policy

class FormalPlayerInputs(unittest.TestCase):
    def test_reviewed_source_origin(self):
        base=policy.ROOT/"design/garden-guard/m14/evidence/candidate-c-archive/M14-C-native-evidence.zip"
        with ZipFile(base) as archive:
            raw=archive.read("installed/build/selected-inputs.json")
        self.assertEqual(sha256(raw).hexdigest(),"d1d891dcc8d38cca0576f3cb2497acc65250eaa2e5805a80f457e9b001ca3503")
        historical={x["path"] for x in json.loads(raw)}
        files,_,_=policy.source_rows()
        self.assertEqual(historical-set(files),{"scenes/garden_guard/m14_candidate.tscn"})
        self.assertEqual(set(files)-historical,{policy.SCENE,policy.STAMP,policy.MEDIA,
            "scripts/garden_guard/campaign.gd","scripts/garden_guard/m14/performance_geometry.gd",
            "scripts/garden_guard/campaign_player_words.gd"})

    def test_preset_rejects_unreviewed_and_ambiguous_selection(self):
        base=set(policy.RE_REQUIRED)
        for extra in ["tests/check.gd","scenes/garden_guard/m14_candidate.tscn","../escape.gd",
                      "data/unsafe?.json","data/[ab].json","data/unsupported.csv","data/**.json",
                      "data/hide.gd,assets","data/../escape.gd","tools/private.gd","/escape.gd"]:
            with self.subTest(extra=extra), self.assertRaises(ValueError):
                policy.split(sorted(base|{extra}))
        with self.assertRaises(ValueError):policy.split(sorted(base|{"data/One.json","data/one.json"}))
        with self.assertRaises(ValueError):policy.split(sorted(base-{policy.MEDIA}))
        with self.assertRaises(ValueError):policy.split(sorted(base,reverse=True))

    def test_terms_open_after_formal_namespace_validation(self):
        # Structural guard, not evidence for Windows reparse-point behavior.
        host=(policy.GAME/"scripts/garden_guard/m14/player.gd").read_text("utf8")
        beginning=host[host.index("func _ready()"):host.index("func _boot()")]
        self.assertLess(beginning.index("store.Paths.roots(true)"),beginning.index(".confirm(self)"))
        checks=(policy.GAME/"scripts/garden_guard/m14/save_path.gd").read_text("utf8")
        early=checks[checks.index("if player_profile:"):checks.index("if not isolated:")]
        self.assertIn("redirected(current)",early)
        self.assertIn('redirected(current.path_join("audio_terms.sha256"))',early)
        self.assertIn('return {"error":',early)

    def test_actual_imported_media_shape_and_source_preset(self):
        info=policy.verify(write=False)
        media=json.loads((policy.GAME/policy.MEDIA).read_bytes())
        if policy.m16.active():
            approved=policy.m16.policy()
            old=json.loads((policy.ROOT/policy.m16.SEAL).read_bytes())
            self.assertEqual((len(old["media"]),len(old["bytes"])),(527,547))
            from m16r_player_delta import policy as revision_policy
            prior=sorted(policy.LIST.read_text("utf8").splitlines()+[r["path"] for r in approved["additions"]])
            rev=revision_policy(policy.ROOT,prior)
            extra=set(rev["new_logical_media"]) if rev else set()
            self.assertEqual(set(media["media"])-set(old["media"]),set(approved["new_logical_media"])|extra)
            policy.m16.verify_media(media["media"],media["bytes"])
            self.assertEqual(info["imported_logical"],527+len(approved["new_logical_media"])+len(extra))
            self.assertEqual(info["actual_media_targets"],len(media["bytes"]))
        else:
            self.assertEqual((info["imported_logical"],info["actual_media_targets"]),(527,547))
        self.assertEqual(set(k for destinations in media["media"].values() for k in destinations)-set(media["bytes"]),set())
        self.assertTrue(all(a[0]>0 and len(a[1])==64 for a in media["bytes"].values()))

if __name__=="__main__":unittest.main()
