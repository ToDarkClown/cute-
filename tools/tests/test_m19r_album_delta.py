"""M19R exact additions and denial cases, not release or visual approval."""
import json,shutil,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
import m19r_player_delta as delta
import m19_player_delta as historical
from m15_export_policy import split,RE_REQUIRED
class AlbumRevision(unittest.TestCase):
    def test_registration_chain_and_original(self):
        original=json.loads((ROOT/historical.POLICY).read_bytes())
        self.assertEqual(delta.sha(ROOT/historical.POLICY),delta.ORIGINAL)
        facts=delta.facts()
        self.assertEqual(facts,json.loads((ROOT/delta.POLICY).read_bytes()))
        expected=set(delta.IMAGES+delta.SCRIPTS)|{p+'.import' for p in delta.IMAGES}|{p+'.uid' for p in delta.SCRIPTS}
        self.assertEqual(set(facts['inputs']),expected)
        self.assertEqual(len(facts['imports']),3)
        self.assertTrue(set(facts['changes'])<=delta.EDITABLE)
        self.assertEqual(set(delta.extend(ROOT,['unchanged.gd'],original)),expected|set(original['inputs'])|{'unchanged.gd'})
        with self.assertRaises(ValueError):delta.extend(ROOT,[delta.IMAGES[0]],original)
    def test_strict_asset_scope(self):
        manifest=json.loads((ROOT/delta.MANIFEST).read_bytes())
        with tempfile.TemporaryDirectory() as t:
            tmp=Path(t)
            paths=[delta.MANIFEST]+[f['source'] for f in manifest['images']]+['game/'+n for n in delta.IMAGES]
            for rel in paths:
                dst=tmp/rel;dst.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/rel,dst)
            self.assertFalse(delta.art_registration(tmp)[1])
            src=tmp/'game'/delta.IMAGES[0]
            raw=src.read_bytes();src.write_bytes(raw[:-3])
            self.assertTrue(delta.art_registration(tmp)[1]);src.write_bytes(raw)
            x=manifest['images'][0];x['source']='../foreign.png';(tmp/delta.MANIFEST).write_text(json.dumps(manifest),'utf8')
            self.assertTrue(delta.art_registration(tmp)[1])
    def test_no_broad_raster_allowlist(self):
        with self.assertRaisesRegex(ValueError,'Unclassified'):split(sorted(set(RE_REQUIRED)|{'assets/unreviewed.webp'}))
        for n in delta.IMAGES:
            named=set(RE_REQUIRED)|{n}
            self.assertIn('res://'+n,split(sorted(named))[0])
if __name__=='__main__':unittest.main()

