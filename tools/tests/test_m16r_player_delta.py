"""Check current AAA asset delta against the unchanged prior M16. No fixture edits to game/ or real saves."""
from pathlib import Path
import json,sys,unittest,copy
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'tools'))
import m16_player_delta as old
import m16r_player_delta as rev
class M16RDelta(unittest.TestCase):
    def setUp(self):
        if not rev.active(ROOT):self.skipTest("revision exact policy not signed yet")
        self.old_policy=old.policy(ROOT)
        self.prior=sorted((ROOT/old.BASE).read_text('utf8').splitlines()+[r['path'] for r in self.old_policy['additions']])
        self.d=rev.policy(ROOT,self.prior)
        self.seal=json.loads((ROOT/'game/data/campaign/player_media.bin').read_bytes())
    def test_historical_sources_and_complete_delta(self):
        self.assertEqual(rev.sha((ROOT/rev.PREV).read_bytes()),rev.PREV_SHA)
        self.assertEqual(rev.sha((ROOT/rev.OLD_SEAL).read_bytes()),rev.SEAL_SHA)
        a,e=rev.art_registration(ROOT);self.assertEqual(e,[]);self.assertEqual(set(a),rev.IMAGES)
        self.assertEqual(set(old.historical_m16r_names(ROOT))-set(self.prior),{r['path'] for r in self.d['additions']})
        rev.verify_media(self.seal['media'],self.seal['bytes'],ROOT,self.prior)
    def test_reject_prior_byte_change(self):
        bs=copy.deepcopy(self.seal['bytes']);key=next(iter(json.loads((ROOT/rev.OLD_SEAL).read_bytes())['bytes']));bs[key][1]='0'*64
        with self.assertRaises(ValueError):rev.verify_media(self.seal['media'],bs,ROOT,self.prior)
    def test_reject_smuggled_logical_or_physical_file(self):
        im=copy.deepcopy(self.seal['media']);im['res://fake.png']=[]
        with self.assertRaises(ValueError):rev.verify_media(im,self.seal['bytes'],ROOT,self.prior)
        bs=copy.deepcopy(self.seal['bytes']);bs['res://fake.bin']=[1,'0'*64]
        with self.assertRaises(ValueError):rev.verify_media(self.seal['media'],bs,ROOT,self.prior)
    def test_reject_missing_new_logical_or_raw(self):
        im=dict(self.seal['media']);im.pop(self.d['new_logical_media'][0])
        with self.assertRaises(ValueError):rev.verify_media(im,self.seal['bytes'],ROOT,self.prior)
        bs=dict(self.seal['bytes']);bs.pop(self.d['new_raw_media'][0])
        with self.assertRaises(ValueError):rev.verify_media(self.seal['media'],bs,ROOT,self.prior)
