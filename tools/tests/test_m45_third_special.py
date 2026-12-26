"""Third batch special adapters: signed geometry, original inventory and exact source occurrence."""
from __future__ import annotations
import copy, json, sys, unittest
from collections import Counter
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'tools'))
from m45_contract import brief_for, special_module, stream
from m45_generate import base_for
from m45_q04 import entrance_reference
from m45_effective import escort_events
from m45_production_roads import library
from m45_route_geometry import xy,cell,man
from m45_wave_capacity import compile_waves

class ProductionSpecials(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.refs={x["candidate_id"]:x for x in library()[0]}
        cls.geometry={}
        for q in ('Q13','Q18','Q20','Q22','Q30'):
            b=brief_for(q);s=stream(b['seed'],q,'route');mod=special_module(q)
            result=mod.generate(b,s,24)
            cls.geometry[q]=(b,base_for(q),mod,result)

    def test_enough_unique_native_topologies(self):
        for q,(b,ref,mod,result) in self.geometry.items():
            with self.subTest(q=q):
                rs=result['routes'];self.assertEqual(len(rs),24)
                self.assertEqual(len({r['fingerprint'] for r in rs}),24)
                self.assertLessEqual(result['attempts'],result['attempt_limit'])
                self.assertTrue(all(r['special']['kind']==b['goal_kind'] for r in rs))
                self.assertTrue(any(r['lineage'].get('source_candidate_id') in self.refs for r in rs))
                self.assertGreaterEqual(min(len(w['spawns']) for w in ref['waves']),15)

    def test_fork_and_wings_keep_actual_input_segments(self):
        for r in self.geometry['Q13'][3]['routes']:
            s=r['special'];self.assertEqual(len(r['mouths']),2);self.assertEqual(len(r['paths']),4)
            c=r['lineage']['morph']['transferred_cells'];self.assertGreater(len(c),3)
            bank=s['paths'][0]['cells'];start=bank.index(c[0]);self.assertEqual(bank[start:start+len(c)],c)
            self.assertTrue(set(s['wetland_cells'])<=set(s['paths'][1]['exclusive_cells']))
        for r in self.geometry['Q20'][3]['routes']:
            src=self.refs[r['lineage']['source_candidate_id']]
            self.assertEqual(len(src['paths']),2);self.assertGreater(r['lineage']['morph']['retained_arc_steps'],15)
            self.assertEqual(len(set(r['special']['home_cells'])),2)
            lanes=[set(map(cell,l)) for l in r['expanded']]
            self.assertFalse(lanes[0]&lanes[1])

    def test_binding_raids_before_scheduler_and_after_choice(self):
        old=json.loads((ROOT/'game/tests/m45_reference/Q04.json').read_bytes())
        before=copy.deepcopy(old);derived=entrance_reference(old)
        self.assertEqual(old,before);self.assertEqual(entrance_reference(derived),derived)
        with self.assertRaises(ValueError):
            wrong=copy.deepcopy(old);wrong['mechanic_spec']['counterraid']['targets'][1]['lane']=0
            entrance_reference(wrong)
        b,ref,mod,result=self.geometry['Q22']
        for route in result['routes']:
            self.assertEqual(route['special']['reserved_cells'],[])
            for m in route['special']['markers']:
                self.assertEqual(m['footprint'],[cell(route['expanded'][m['lane']][0])])
            w=mod.compile_waves(b,copy.deepcopy(route),ref)['waves'][1]
            for side,kind in (('south','burrow_mole'),('north','shell_thrower')):
                self.assertEqual(w['branches'][side],[r for r in w['spawns'] if r.get('counterraid_group')!=side])
                self.assertEqual([r['enemy'] for r in w['spawns'] if r.get('counterraid_group')==side],[kind]*2)
                self.assertGreaterEqual(len(w['branches'][side]),15)
                self.assertEqual(w['branch_receipts'][side]['unforced_serious_frames'],0)

    def test_escort_follows_real_stops_with_occurrence_ids(self):
        b,ref,mod,result=self.geometry['Q18']
        passed=0
        for original in result['routes']:
            r=copy.deepcopy(original)
            try:w=mod.compile_waves(b,r,ref)
            except ValueError:continue
            try:events=escort_events(r,r['special'],w['waves'])
            except ValueError:continue # candidate gate must reject this route before publication
            passed+=1;self.assertEqual(len(events),8);self.assertEqual(len({e['id'] for e in events}),8)
            self.assertTrue(all(e['at_tick']-e['warning_tick']==60 and e['world_clearance_px']>=78 for e in events))
            for wi in range(1,8):
                a=[e for e in events if e['wave']==wi]
                for idx,e in enumerate(a):
                    for f in a[:idx]:
                        from math import dist
                        self.assertGreaterEqual(dist(e['point'],f['point']),42.)
            ids=[(e['wave'],e['source_index']) for e in r['special']['events'] if e['kind']=='ambush']
            self.assertEqual(len(set(ids)),8)
        self.assertGreaterEqual(passed,3)

    def test_boss_not_last(self):
        b,ref,mod,result=self.geometry['Q30'];checked=0
        for route in result['routes']:
            try:w=mod.compile_waves(b,copy.deepcopy(route),ref)
            except ValueError:continue
            if not w['accepted']:continue
            boss=[(wi,r) for wi,v in enumerate(w['waves'],1) for r in v['spawns'] if r.get('boss')]
            self.assertEqual(len(boss),1);self.assertEqual(boss[0][0],6);self.assertEqual(len(w['waves']),7)
            self.assertEqual(cell(route['expanded'][boss[0][1]['lane']][0]),route['special']['markers'][0]['cell'])
            checked+=1
        self.assertGreaterEqual(checked,3)
if __name__=='__main__':unittest.main()
