"""M20 positive source selection and fail-closed probes. No player launch/export."""
import json,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools"))
import m20_player_delta as m
import m16_player_delta as m16
import m19r_player_delta as m19r
import m21_player_delta as m21

class M20PositiveSource(unittest.TestCase):
    def test_independent_version_boundaries(self):
        early=m16.historical_m16r_names(ROOT)
        self.assertEqual((len(early),m.namesig(early)),(7755,"c29abaf60f0ec793ea6c1cfbc98fa57b60ff39264e62d3a40be41d15a9f129d6"))
        a=m.pinned(ROOT,m.M19);b=m.pinned(ROOT,m.M19R)
        self.assertEqual(b,m19r.facts(ROOT))
        prior=set(early)|set(a["inputs"])|set(b["inputs"])
        self.assertEqual((len(prior),m.namesig(prior)),(7803,"92cdad82448579c424c5d437724250321bd2d986bf048e76b868838e72432067"))
        d=m.read(ROOT,m.POLICY);ret=set(m.pinned(ROOT,"tools/policy_m20_retired_assets.json")["retired_inputs"])
        final=set(m16.historical_m20_names(ROOT))
        self.assertEqual(prior-final,ret)
        self.assertEqual(final-prior,m.expected_names(ROOT))
        self.assertEqual((len(ret),len(d["inputs"]),len(d["imports"]),len(final)),(100,553,262,8256))
        self.assertEqual(m.namesig(final),"32d1cc986ee594cbcb5d8632c9ba2b70046eddaecbd0bff2db1290c329b2f771")
        self.assertFalse(any((ROOT/"game"/n).exists() for n in ret))

    def test_missing_literal_media_or_test_dependency_refused(self):
        with tempfile.TemporaryDirectory() as t:
            g=Path(t)
            for missing in ("tests/legacy.gd","data/unlisted.json","assets/forgotten.png","assets/omitted.wav"):
                (g/"render.gd").write_text('var r = "res://'+missing+'"',encoding="utf8")
                with self.subTest(missing=missing),self.assertRaisesRegex(ValueError,"Unregistered"):
                    m.strict_literals(g,["render.gd"])

    def test_signed_source_and_native_part_cannot_be_swapped(self):
        d=m.read(ROOT,m.POLICY)
        prior=set(m16.historical_m16r_names(ROOT))|set(m.pinned(ROOT,m.M19)["inputs"])|set(m.pinned(ROOT,m.M19R)["inputs"])
        # Inject a defect into the true current bytes; the historical projection still must reject it.
        live=d["inputs"].copy()
        if m21.active(ROOT):
            for n,row in m21.approval(ROOT)["revisions"].items():
                if n in live:live[n]=row["after"]
        for kind,msg in (("inputs","source/sidecar"),("imports","native texture")):
            bad=(live if kind=="inputs" else d[kind]).copy();bad[next(iter(bad))]="0"*64
            a=bad if kind=="inputs" else live
            b=bad if kind=="imports" else d["imports"]
            with self.subTest(kind=kind),patch.object(m,"source_facts",return_value=(a,b)),self.assertRaisesRegex(ValueError,msg):
                m.extend(ROOT,prior)

    def test_required_uid_and_product_path(self):
        with tempfile.TemporaryDirectory() as t:
            g=Path(t);src="fake.png";side=g/(src+".import")
            for txt in ("", 'importer="texture"\ntype="CompressedTexture2D"\nsource_file="res://alien.png"'):
                side.write_text(txt,encoding="utf8")
                with self.assertRaisesRegex(ValueError,"Bad logical texture"):
                    m.source_product(g,src)

    def test_m19_revision_must_match_actual_reviewed_after(self):
        original=m.pinned(ROOT,m.M19);current=original["inputs"].copy()
        for name,row in m.read(ROOT,m.POLICY)["revisions"].items():
            current[name]=row["after"]
        name=next(iter(m.M19_EDITS));current[name]="f"*64
        with self.assertRaisesRegex(ValueError,"Wrong M19->M20"):
            m.historical_m19_view(ROOT,original,current)
