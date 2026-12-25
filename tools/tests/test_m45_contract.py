"""Contract and replay checks; no engine, formal saves, art modifications or network."""
import copy
import json
import sys
import unittest
from pathlib import Path
TOOLS=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(TOOLS))
import m45_contract as c
import m45_generate as gen

class ContractTests(unittest.TestCase):
    def frame(self):
        # A tiny synthetic straight fixture, not a Q route or production fallback.
        route={"id":"fixture","paths":[[[0,3],[12,3]]],"expanded":[[[x,3] for x in range(13)]],
               "road_cells":list(range(45,58)),"facility_cells":[50],"home_cell":58,"terminal_cell":57,"home_facing":"west"}
        scene={"solid":[0,1,15],"free_cells":sorted(set(range(120))-set(route["road_cells"])-{58,0,1,15})}
        b=c.brief_for("Q01",99)
        seeds={n:c.stream(99,n) for n in ("scene","atmosphere","treasure","seal")}
        return b,route,scene,seeds
    def test_stream_independence_and_seed_limits(self):
        self.assertEqual(c.stream(13,"route"),c.stream(13,"route"))
        self.assertNotEqual(c.stream(13,"route"),c.stream(13,"scene"))
        self.assertNotEqual(c.stream(13,"a","bc"),c.stream(13,"ab","c"))
        for v in [-1,2**32,True,"5"]:
            with self.assertRaises(ValueError):c.brief_for("Q01",v)
    def test_budgets_authorization_and_exploration(self):
        for id,b in c.BRIEFS.items():
            f=c.brief_for(id)
            self.assertGreaterEqual(f["route_budget"],24);self.assertLessEqual(f["route_budget"],96);self.assertEqual(f["scene_budget"],6);self.assertFalse(f["exploratory"])
            self.assertEqual(f["source"],b["source"])
        self.assertTrue(c.brief_for("Q02",region="snow")["exploratory"])
        with self.assertRaises(ValueError):c.brief_for("Q31")
        self.assertEqual(set(c.BRIEFS),{f"Q{i:02d}" for i in range(1,31)})
        with self.assertRaises(ValueError):gen.freeze_result({"brief":c.brief_for("Q03",region="snow")})
    def test_goals_are_real_unique_and_reproducible(self):
        b,r,s,x=self.frame();one=c.goal_for(b,r,s,x);two=c.goal_for(b,r,s,x);self.assertEqual(one,two)
        c.validate_goal(one,r,s)
        self.assertEqual(set(one["boxes"]),{"box","hay","vault"});self.assertEqual(len(one["seals"]),2)
        bad=copy.deepcopy(one);bad["seals"][0]=bad["boxes"]["box"]
        with self.assertRaises(ValueError):c.validate_goal(bad,r,s)
        na=copy.deepcopy(s);na['solid'].append(one['boxes']['box'])
        with self.assertRaises(ValueError):c.validate_goal(one,r,na)
    def test_only_authorized_layers_reselected(self):
        b,r,s,x=self.frame();goal=c.goal_for(b,r,s,x)
        t=c.pick_boxes(r,s,93,[goal['high_cell'],*goal['seals']])
        seals=c.pick_seals(b,r,s,91,[goal['high_cell'],*goal['boxes'].values()])
        self.assertFalse(set(t.values())&set(goal['seals']))
        self.assertFalse(set(seals)&set(goal['boxes'].values()))
        self.assertEqual(goal,c.goal_for(b,r,s,x))
    def test_facility_requires_real_lane(self):
        b,r,s,x=self.frame();r['facility_cells']=[2]
        with self.assertRaises(ValueError):c.goal_for(b,r,s,x)
    def test_component_hash_and_guard_against_tampering(self):
        b,r,s,x=self.frame();g=c.goal_for(b,r,s,x)
        fixture={'schema':c.SCHEMA,'qid':'Q01','brief':b,'route':r,'scene':s,'goal':g,'wave':{},'report':{},'seeds':x,'versions':{},'parents':[]}
        z=c.seal(fixture);self.assertTrue(c.verify(z))
        z['scene']['solid']=[0,1]
        with self.assertRaises(ValueError):c.verify(z)
    def test_frozen_snapshots_when_produced(self):
        idx=c.FROZEN/'index.json'
        if not idx.exists():self.skipTest('waiting for the three delivered real maps')
        reg=c.frozen_index()
        self.assertEqual(set(reg['briefs']),set(c.BRIEFS))
        for q,v in reg['briefs'].items():
            self.assertEqual(len(v['top']),3);self.assertIn(v['recommended'],v['top']);fps=set();ids=set()
            for key in v['top']:
                z=json.loads((c.FROZEN/reg['files'][key]).read_text(encoding='utf-8'))
                self.assertTrue(c.verify(z));self.assertEqual(z['qid'],q);self.assertFalse(z['report']['rejects'])
                self.assertTrue(all(len(w['spawns'])>=15 for w in z['wave']['waves']))
                fps.add(z['route']['fingerprint']);ids.add(z['candidate_id'])
            self.assertEqual((len(fps),len(ids)),(3,3))
