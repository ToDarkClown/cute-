"""Focused Q07 immutable-generation checks, no engine/save writes."""
import copy,json,sys,unittest
from pathlib import Path
from collections import Counter
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from m45_contract import brief_for,stream,REFERENCE
import m45_q07 as escort
class EscortProduction(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.brief=brief_for('Q07')
        cls.seed=stream(cls.brief['seed'],'Q07','route')
        cls.base=json.loads((REFERENCE/'Q07.json').read_bytes())
        cls.rows=escort.generate(cls.brief,cls.seed)
    def test_native_credible_route_budget(self):
        rs=self.rows['routes'];self.assertEqual(len(rs),24)
        self.assertEqual(len({r['fingerprint'] for r in rs}),24)
        self.assertTrue(all(r['home_facing'] in ("north","south","west","east") for r in rs))
        self.assertGreaterEqual(len({r['home_facing'] for r in rs}),2)
        self.assertLessEqual(self.rows['attempts'],self.rows['attempt_limit'])
        self.assertGreaterEqual(len({r['family'] for r in rs}),3)
        self.assertEqual(self.rows,escort.generate(self.brief,self.seed))
    def test_station_geometry(self):
        for r in self.rows['routes']:
            points=r['expanded'][0];length=len(points)-1;road=set(r['road_cells'])
            prior=0
            for j,s in enumerate(r['special']['stations']):
                idx=int(s['distance_px']/56)
                self.assertEqual(idx*56,s['distance_px'])
                self.assertTrue(2<=idx-prior<=8)
                self.assertAlmostEqual(s['progress'],idx/length)
                self.assertEqual(s['cell'],points[idx][0]+15*points[idx][1]);prior=idx
                self.assertIn(s['cell'],road)
                self.assertNotIn(s['cell'],r['facility_cells'])
            self.assertEqual(prior,length);self.assertEqual(r['special']['stations'][-1]['progress'],1.0)
            self.assertEqual(r['special']['cart_hp'],14);self.assertEqual(r['special']['speed'],58)
    def test_real_inventory_and_window(self):
        old=copy.deepcopy(self.base)
        for r in copy.deepcopy(self.rows['routes']):
            wave=escort.compile_waves(self.brief,r,self.base)
            self.assertTrue(wave['accepted'])
            self.assertFalse(wave['roster_scaled'])
            ss=r['special']['stations'];n=0
            for i,(native,new) in enumerate(zip(old['waves'],wave['waves'])):
                self.assertGreaterEqual(len(new['spawns']),15)
                self.assertEqual(native['start_tick'],new['spawns'][0]['at_tick'])
                self.assertEqual(native['effective_tail_tick'],new['spawns'][-1]['at_tick'])
                orig=lambda rows:Counter(escort.digest({k:(None if k=='ambush_progress' else v) for k,v in e.items() if k not in ['lane','at_tick']}) for e in rows)
                self.assertEqual(orig(native['spawns']),orig(new['spawns']))
                for v in new['spawns']:
                    if v.get('cart_hunter'):self.assertEqual(v['lane'],0)
                    if 'ambush_progress' in v:
                        n+=1
                        self.assertTrue((ss[i-1]['progress'] if i else 0)<v['ambush_progress']<ss[i]['progress'])
                c=new['capacity'];self.assertEqual(c['same_tick_pairs'],0);self.assertEqual(c['severe_pairs'],0)
            self.assertEqual(n,len(r['special']['ambushes']))
            for a in r['special']['ambushes']:self.assertEqual(a['at_tick']-a['warning_tick'],60)
        self.assertEqual(self.base,old)
if __name__=='__main__':unittest.main()

