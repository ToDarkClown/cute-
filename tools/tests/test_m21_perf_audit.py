"""M21 evidence comparator regressions; uses only synthetic JSON, never game or any save."""
from __future__ import annotations
import copy,json,sys,tempfile,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from m21_perf_audit import pair

class TestM21PressureWitness(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name)
        self.a={'case':'18:2:1:0','guards':18,'wave':2,'queue':'fixture-queue','spawns':17,'alive_min':18,'signed_switch_tick':210,'transactions':[['a',1,4]],'selected_routes_controlled':{'a':'r'},'evolutions':[['a',1,1]],'renderer':'fixture','viewport':'(2680,1508)','complete':True,'same_rgba':True,'live_source_verified':True,'source_drift':[],'ticks':{'16':'s16','32':'s32'},'p95_ms':62,'advancing_p95_ms':63,'monitors':{'vsync':1,'logical':'(1280,720)'},'style':'plain','metric':{'variant':'original','unique_atlases_compared_after_sample':1},'wearers':[]}
        self.b=copy.deepcopy(self.a);self.b['metric']['variant']='cache'
    def check(self,change=None,scope_b=True):
        if change: self.b.update(change)
        paths=[]
        for n,row in [('a',self.a),('b',self.b)]:
            d=self.root/n;d.mkdir();p=d/'verdict.json';p.write_text(json.dumps(row));paths.append(p)
            (d/'source-before.json').write_text(json.dumps({'project':'s' if n=='a' or scope_b else 'other'}))
        return pair(*paths)
    def test_exact_cache_arm(self):
        self.assertEqual(self.check()['matching_ticks'],['16','32'])
    def test_advancing_mismatch(self):
        with self.assertRaisesRegex(ValueError,'business state'):self.check({'ticks':{'16':'s16','32':'other'}})
    def test_no_common_tick(self):
        with self.assertRaisesRegex(ValueError,'business state'):self.check({'ticks':{'48':'s48'}})
    def test_legacy_source(self):
        with self.assertRaisesRegex(ValueError,'official evidence'):self.check({'live_source_verified':False})
    def test_cpu_viewport(self):
        with self.assertRaisesRegex(ValueError,'viewport'):self.check({'viewport':'(960,540)'})
    def test_mutating_inputs(self):
        with self.assertRaisesRegex(ValueError,'compiled input'):self.check(scope_b=False)
    def test_unverified_freeze(self):
        with self.assertRaisesRegex(ValueError,'official evidence'):self.check({'same_rgba':False})
    def test_no_geometry(self):
        with self.assertRaisesRegex(ValueError,'geometry'):self.check({'metric':{'variant':'cache','unique_atlases_compared_after_sample':0}})
    def test_drop_real_wearers(self):
        self.a['style']='before';self.a['metric']['variant']='original';self.b['metric']['variant']='original'
        with self.assertRaisesRegex(ValueError,'actual combat outfits'):self.check({'style':'after'})
    def test_two_variables(self):
        self.a['style']='before'
        with self.assertRaisesRegex(ValueError,'multiple independent'):self.check({'style':'after'})
    def test_different_vsync(self):
        with self.assertRaisesRegex(ValueError,'settings'):self.check({'monitors':{'vsync':0,'logical':'(1280,720)'}})
