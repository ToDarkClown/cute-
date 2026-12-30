"""Negative probes for a file-by-file M20 retirement. Never write to the live game."""
import json,shutil,sys,tempfile,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from check_assets import Checker
import cute_ui_assets as kit

class FolioRetirement(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix='m20-art-')
        self.addCleanup(self.temp.cleanup);self.root=Path(self.temp.name)
        for key in (kit.POLICY,kit.RUNTIME,kit.M20_RETIREMENT):
            p=self.root/key;p.parent.mkdir(exist_ok=True,parents=True);shutil.copyfile(kit.ROOT/key,p)
        self.baseline=kit.read_json(self.root/kit.POLICY)['assets']
        self.delta=kit.read_json(self.root/kit.M20_RETIREMENT)

    def test_exact_baseline_live_mapping_and_real_consumer(self):
        retired,moved=kit.retirement(self.root,self.baseline)
        current=kit.read_json(self.root/kit.RUNTIME)
        self.assertEqual((len(self.baseline),len(current),len(retired)),(441,391,50))
        self.assertEqual(set(current),self.baseline.keys()-retired.keys())
        self.assertEqual(set(moved),{'scene/marble/marble_'+c for c in ('red','blue','green','orange')})
        for k,v in moved.items():
            self.assertIn('_icon("'+k+'"',(kit.ROOT/v['consumer']).read_text('utf8'))
            self.assertIn(k,current)
        for k,name in retired.items():
            row=self.baseline[k]
            self.assertEqual(kit.sha((kit.ROOT/row['source']).read_bytes()),row['sha256'])
            for suffix in ('','.import'):
                self.assertIn(name+suffix,self.delta['retired_inputs'])
                self.assertFalse((kit.ROOT/'game'/(name+suffix)).exists())

    def test_missing_tampered_delta_does_not_enable_old_allowlist(self):
        f=self.root/kit.M20_RETIREMENT
        f.write_bytes(f.read_bytes()+b' ')
        with self.assertRaises(ValueError):kit.retirement(self.root,self.baseline)
        f.unlink()
        with self.assertRaises(ValueError):kit.retirement(self.root,self.baseline)

    def test_old_alias_in_live_mapping_fails_step(self):
        d=kit.read_json(self.root/kit.RUNTIME)
        k='scene/marble/end_hole_0';d[k]={'texture':self.baseline[k]['target']}
        kit.write_json(self.root/kit.RUNTIME,d)
        c=Checker(self.root);kit.check_cute_ui(c,{})
        self.assertIn('cute_ui_mapping',{e['code'] for e in c.errors})

    def test_unknown_missing_current_row_fails_step(self):
        d=kit.read_json(self.root/kit.RUNTIME);del d['scene/marble/marble_red']
        kit.write_json(self.root/kit.RUNTIME,d)
        c=Checker(self.root);kit.check_cute_ui(c,{})
        self.assertIn('cute_ui_mapping',{e['code'] for e in c.errors})

    def test_retired_texture_or_sidecar_reentry_fails(self):
        rel=self.baseline['scene/pinball/pin_backglass']['target'][6:]
        original=kit.ROOT/self.baseline['scene/pinball/pin_backglass']['source']
        for suff in ('','.import'):
            with self.subTest(suffix=suff):
                c=Checker(self.root);f=self.root/'game'/(rel+suff);f.parent.mkdir(parents=True,exist_ok=True)
                f.write_bytes(original.read_bytes() if not suff else b'[remap]\n')
                kit.check_retired_copy(c,rel,'scene/pinball/pin_backglass',{})
                self.assertIn('cute_ui_retired_reentry',{e['code'] for e in c.errors});f.unlink()
if __name__=='__main__':unittest.main()

