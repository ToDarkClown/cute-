"""Contracts on real Q data, including old single-foot snapshots and a deliberately cramped board."""
import copy
import json
from pathlib import Path
import sys
import unittest

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
import m45_contract as rules

class LargeCaches(unittest.TestCase):
    def test_every_registered_map_and_complete_cell_projection(self):
        sized=0
        for name in sorted(rules.FROZEN.glob('Q??-?.json')):
            c=json.loads(name.read_text(encoding='utf8'))
            signed=rules.verify(c)
            self.assertTrue(signed)
            # Old copies remain valid one-foot maps, not silently interpreted as 2x2.
            g=rules.goal_for(c['brief'],c['route'],c['scene'],c['seeds'])
            self.assertEqual(g,rules.goal_for(c['brief'],c['route'],c['scene'],c['seeds']))
            squares=g['box_footprints']
            self.assertEqual(set(squares),{'box','hay','vault'})
            self.assertLessEqual(sum(len(v)==4 for v in squares.values()),1)
            self.assertEqual(len(rules.box_cells(g)),sum(len(v) for v in squares.values()))
            rules.validate_goal(g,c['route'],c['scene'])
            for kind,v in squares.items():
                self.assertEqual(v[0],g['boxes'][kind])
                self.assertIn(len(v),(1,4))
                if len(v)==4:
                    sized+=1; a=v[0]
                    self.assertEqual(v,[a,a+1,a+15,a+16])
                    denied={g['home_cell'],g['high_cell'],*g['seals'],*c['scene']['solid'],*c['route']['road_cells'],*c['scene'].get('hidden_cells',[]),*c['scene'].get('blocked_click_cells',[])}
                    self.assertTrue(set(v).isdisjoint(denied))
                    mutated=copy.deepcopy(g);mutated['box_footprints'][kind][-1]=a
                    with self.assertRaises(ValueError):rules.validate_goal(mutated,c['route'],c['scene'])
            small=copy.deepcopy(g);small.pop('box_footprints')
            self.assertEqual(rules.box_cells(small),set(small['boxes'].values()))
        self.assertGreater(sized,0)

    def test_no_square_no_invented_grass_no_lost_small_treasure(self):
        c=json.loads((rules.FROZEN/'Q01-A.json').read_text(encoding='utf8'))
        g=copy.deepcopy(c['goal']);g.pop('box_footprints',None)
        before=g['boxes'].copy()
        s=dict(c['scene']);s['free_cells']=list(before.values())
        rules.install_footprints(g,c['route'],s,1234)
        self.assertEqual(g['boxes'],before)
        self.assertEqual(g['box_footprints'],{k:[v] for k,v in before.items()})

if __name__=='__main__':unittest.main()
