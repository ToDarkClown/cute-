"""Q05 mechanic-only offline checks. Native gate behavior is tested by --check special."""
import unittest,sys,json,copy
from pathlib import Path
from collections import Counter
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from m45_contract import stream,brief_for,site_info,box_cells
from m45_route_geometry import expand,xy,fingerprint
import m45_q05_gate as q
import m45_generate as gen

class SluiceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.b=brief_for('Q05');cls.ref=gen.base_for('Q05')
        cls.seed=stream(cls.b['seed'],'Q05','route')
        cls.z=q.generate(cls.b,cls.seed)
    def test_deterministic_finite_and_real_e_lineage(self):
        self.assertEqual(self.z,q.generate(self.b,self.seed))
        rr=self.z['routes'];self.assertEqual(len(rr),24)
        self.assertLessEqual(self.z['attempts'],self.z['attempt_limit'])
        self.assertEqual(len({r['fingerprint'] for r in rr}),24)
        self.assertTrue(all(r['lineage']['source'].startswith('M3A A4.1 E') for r in rr))
    def test_true_two_to_four_geometry(self):
        for r in self.z['routes']:
            lanes=[expand(p) for p in r['paths']];s=r['special'];pivot=xy(s['fork_cell']);ind=[l.index(pivot) for l in lanes]
            self.assertEqual(len(lanes),4);self.assertEqual(len({l[0] for l in lanes}),2)
            self.assertEqual([m['lanes'] for m in r['mouths']],[[0,2],[1,3]])
            self.assertEqual(lanes[0][:ind[0]+1],lanes[2][:ind[2]+1])
            self.assertEqual(lanes[1][:ind[1]+1],lanes[3][:ind[3]+1])
            self.assertEqual(lanes[0][ind[0]:],lanes[1][ind[1]:])
            self.assertEqual(lanes[2][ind[2]:],lanes[3][ind[3]:])
            self.assertEqual(lanes[0][ind[0]+1],(pivot[0],pivot[1]-1))
            self.assertEqual(lanes[2][ind[2]+1],(pivot[0],pivot[1]+1))
            self.assertGreaterEqual(len(lanes[0])-len(lanes[2]),3)
            wet=list(map(xy,s['wetland_cells']))
            self.assertEqual(wet[0][1],wet[1][1]);self.assertEqual(abs(wet[0][0]-wet[1][0]),1)
            self.assertTrue(all(p in lanes[2] and p not in lanes[0] for p in wet))
            self.assertTrue(all(l[-1]==xy(r['terminal_cell']) for l in lanes))
            self.assertEqual(r['fingerprint'],fingerprint(lanes))
    def test_true_roster_anchors_windows_and_gate_switch(self):
        def inventory(rows):
            return Counter(json.dumps({k:v for k,v in r.items() if k not in ('lane','at_tick')},sort_keys=True) for r in rows)
        for r in copy.deepcopy(self.z['routes']):
            actual=q.compile_waves(self.b,r,self.ref)
            self.assertTrue(actual['accepted'])
            self.assertEqual(len(actual['waves']),4)
            changes=[(i,row) for i,row in enumerate(r['special']['schedule']) if 'switch_tick' in row]
            self.assertEqual(len(changes),1);i,change=changes[0];self.assertEqual(i,2)
            self.assertEqual((change['open'],change['then']),(0,1))
            self.assertGreaterEqual(change['switch_tick'],100);self.assertLessEqual(change['switch_tick'],1600)
            a=r['special']['switch_audit'][0];self.assertGreaterEqual(a['nominal_crossings_before'],3);self.assertGreaterEqual(a['nominal_crossings_after'],3)
            for w,source in zip(actual['waves'],self.ref['waves']):
                self.assertEqual(inventory(w['spawns']),inventory(source['spawns']))
                self.assertGreaterEqual(len(w['spawns']),15)
                self.assertEqual(set(k['lane'] for k in w['spawns']),{0,1})
                self.assertEqual(min(v['at_tick'] for v in w['spawns']),source['start_tick'])
                self.assertLessEqual(max(v['at_tick'] for v in w['spawns']),source['effective_tail_tick'])
                self.assertEqual(w['capacity']['same_tick_pairs'],0);self.assertEqual(w['capacity']['severe_pairs'],0)
    def test_actual_scene_candidates_preserve_both_bank_investments(self):
        data=gen.generate_set('Q05')
        self.assertEqual(data['statistics']['shortage'],0)
        self.assertEqual(len(data['top']),3)
        self.assertTrue(any(r['code']=='GATE_SINGLE_SEAT' for r in data['rejections']))
        for c in data['top']:
            d=c['report']['special']
            self.assertLess(d['max_shared_bank_coverage'],.80)
            self.assertTrue(all(n>0 for n in d['exclusive_bank_seats']))
            self.assertEqual(q.validate(c['brief'],c['route'],c['scene'],c['goal'],c['wave'],self.ref),d)
            self.assertEqual(c['goal']['special'],c['route']['special'])
            # All grass inaccessible: hard veto; not a decorative recommendation.
            bad=dict(c['scene'],blocked_click_cells=list(range(120)))
            with self.assertRaisesRegex(ValueError,'GATE_NO_DISTINCT_BANK_SEATS'):
                q.validate(c['brief'],c['route'],bad,c['goal'],c['wave'],self.ref)
if __name__=='__main__':unittest.main()
