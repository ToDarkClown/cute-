"""Dual-basket geometry contract; no Godot process or campaign writes."""
import copy
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m45_q06 as dual
from m45_contract import brief_for,stream,box_cells
from m45_generate import generate_set
from m45_effective import effective_base


class DualTests(unittest.TestCase):
    def test_seeded_routes(self):
        b=brief_for('Q06')
        for seed in (b['seed'],123,321,9074):
            out=dual.generate(b,stream(seed,'Q06','route'))
            self.assertEqual(len(out['routes']),24)
            self.assertLessEqual(out['attempts'],432)
            self.assertEqual(len({r['fingerprint'] for r in out['routes']}),24)
            self.assertEqual(out,dual.generate(b,stream(seed,'Q06','route')))
            for route in out['routes']:
                ends=[dual.cell(l[-1]) for l in route['expanded']]
                self.assertEqual(ends,route['special']['home_cells'])
                self.assertEqual({p['lane'] for p in route['special']['markers']},{0,1})
                self.assertFalse(set(map(tuple,route['expanded'][0])) & set(map(tuple,route['expanded'][1])))

    def test_real_reference_and_three_scenic_candidates(self):
        self._profiles(legacy=True)

    def test_effective_reference_and_three_scenic_candidates(self):
        self._profiles(legacy=False)

    def _profiles(self,legacy):
        d=generate_set('Q06',legacy_rules=legacy)
        self.assertEqual(d['statistics']['distinct_routes'],24)
        self.assertEqual(d['statistics']['scene_attempts'],144)
        self.assertEqual(len(d['top']),3)
        ref=json.loads((Path(__file__).resolve().parents[2]/'game/tests/m45_reference/Q06.json').read_text(encoding='utf8'))
        if not legacy:
            raw=ref
            ref=effective_base(raw,brief_for('Q06'))
            self.assertLess(ref['actors']['longneck']['radius'],raw['actors']['longneck']['radius'])
            self.assertEqual(ref['actors']['longneck']['high_radius']-ref['actors']['longneck']['radius'],
                             raw['actors']['longneck']['high_radius']-raw['actors']['longneck']['radius'])
        for c in d['top']:
            self.assertEqual(c['scene']['home']['kind'],'dual')
            self.assertEqual(len(c['scene']['home']['targets']),2)
            self.assertFalse(box_cells(c['goal']) & set(c['route']['special']['home_cells']))
            self.assertEqual([len(w['spawns']) for w in c['wave']['waves']],[len(w['spawns']) for w in ref['waves']])
            dual.validate(c['brief'],c['route'],c['scene'],c['goal'],c['wave'],ref)
            with self.assertRaisesRegex(ValueError,'DUAL_WAVE_LANE_INVENTORY'):
                wave=copy.deepcopy(c['wave']);wave['waves'][0]['spawns'][0]['lane']^=1
                dual.validate(c['brief'],c['route'],c['scene'],c['goal'],wave,ref)
            with self.assertRaisesRegex(ValueError,'DUAL_CONTRACT'):
                goal=copy.deepcopy(c['goal']);goal['special']['home_cells'][1]=goal['special']['home_cells'][0]
                dual.validate(c['brief'],c['route'],c['scene'],goal,c['wave'],ref)
        self.assertGreaterEqual(min(p['distance'] for p in d['statistics']['pairwise_top_distances']),.055)


if __name__=='__main__':unittest.main()
