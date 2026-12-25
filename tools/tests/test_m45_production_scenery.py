"""Third batch authored cluster source, immutable B2 art and actual spatial placement."""
import hashlib
import json
import random
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
import m45_scene
import m45_scene_production as prod

class ProductionScene(unittest.TestCase):
    def setUp(self):
        self.cat = m45_scene.catalog()
        self.sha,self.src = prod.stamped_input()

    def test_all_members_exact_assets(self):
        self.assertTrue(prod._verify(self.sha))
        inventory=set()
        for cl in self.src['clusters']:
            art=self.cat['regions'][cl['region']]['art']
            for m in cl['members']:
                a=prod.real_resource(art,m);inventory.add(a['path'])
        self.assertEqual(94,len(inventory))
        for uri in sorted(inventory):
            data=(ROOT/'game'/uri.removeprefix('res://')).read_bytes()
            self.assertEqual(hashlib.sha256(data).hexdigest(),self.cat['sources'][uri]['sha256'])
        for path in self.src['asset_inventory']['lists']['dynamic_hook_pure_atmosphere_pngs']:
            self.assertTrue((ROOT/'game'/path.removeprefix('res://')).is_file())

    def test_each_full_definition_footprints_and_clearance(self):
        for g in self.src['clusters']:
            with self.subTest(g=g['id']):
                art=self.cat['regions'][g['region']]['art']; W,H=g['min_clear_area_wh']
                ext=prod.cells(1,1,W,H);direct={15*(1+y)+1+x for x,y in g['solid_cell_offsets']}
                for use_sub in (False,True):
                    rows,subs=prod._member_rows(g,art,16,random.Random(9),use_sub)
                    self.assertEqual(len(rows),len(g['members']))
                    solids=set();deployed=set()
                    for layer,row in rows:
                        fp=prod._group_raw_extent(art,[row])
                        self.assertTrue(fp<=ext)
                        if layer=='ground':deployed.update(fp)
                        else:self.assertTrue(solids.isdisjoint(fp));solids.update(fp)
                    self.assertSetEqual(solids,direct)
                    self.assertTrue(deployed.isdisjoint(solids))
                    self.assertTrue(all(s['to'] in [a['asset_alias'] for a in g['legal_substitutes'][s['from']]] for s in subs))
                    self.assertFalse(subs if not use_sub else [])

    def test_au01_documented_example(self):
        exp=self.src['consumption_example']
        g=next(g for g in self.src['clusters'] if g['id']==exp['cluster_id'])
        art=self.cat['regions']['autumn']['art']
        rows,_=prod._member_rows(g,art,16,random.Random(1),False)
        for (_,r),ex in zip(rows,exp['resolved_objects'],strict=True):
            m=art[r[0]];w,h=m['display_size']
            self.assertEqual(r[0],ex['asset_id'])
            for v,t in zip([r[2]-w/2,r[3]-h/2,w,h],ex['world_rect']):self.assertAlmostEqual(v,t,delta=.01)

    def test_six_regions_mixed_native_rows_replay_lock_and_terrain(self):
        folder=ROOT/'game/tests/m45_frozen'
        for name in ('Q01-A','Q02-A','Q03-A','Q04-A','Q07-A','Q08-A'):
            frozen=json.loads((folder/(name+'.json')).read_text('utf8'))
            with self.subTest(native_geometry=name):
                brief={**frozen['brief'],'id':'Q29'} # inject only opt-in; keep the genuine geometry/biome.
                r=frozen['route'];seeds=frozen['seeds']
                sc=m45_scene.compose(brief,r,seeds);again=m45_scene.compose(brief,r,seeds)
                self.assertEqual(sc,again)
                them=sc['production_clusters'];self.assertEqual(them['input_sha256'],self.sha);self.assertGreater(len(them['placements']),0)
                self.assertTrue(set(sc['free_cells']).isdisjoint(sc['solid']))
                self.assertTrue(set(them['free_low_cells'])<=set(sc['free_cells']))
                for v in them['placements']:
                    self.assertTrue(set(v['clearance_cells']).isdisjoint(r['road_cells']))
                    self.assertTrue(set(v['solid_cells'])<=set(sc['solid']))
                    self.assertEqual(len([row for row in sc['props']+sc['low'] if row[4]==v['group']]),v['whole_members'])
                    self.assertTrue(all(o['scale']==[1,1] and o['rotation']==0 for o in sc['objects'] if o['group']==v['group']))
                self.assertTrue(all(not o['footprint_cells'] for o in sc['objects'] if o['kind']=='ground'))
                if brief['region']=='snow':self.assertGreaterEqual(sum(p[0] in ('star','littleStar') for p in sc['props']),2)
                self.assertGreaterEqual(sc['home']['skins_checked'],5)
                atmos=m45_scene.compose(brief,r,{**seeds,'atmosphere':seeds['atmosphere']+1},prior=sc)
                for k in ('props','low','objects','solid','groups','production_clusters'):self.assertEqual(sc[k],atmos[k])
                # A partial lock must retain complete rows and their input recipe; finite no-fit is valid.
                locked=them['placements'][0]
                replay=None
                for n in range(1,25):
                    try:replay=m45_scene.compose(brief,r,{**seeds,'scene':seeds['scene']+n},[locked['group']],sc);break
                    except ValueError:pass
                self.assertIsNotNone(replay)
                self.assertIn(locked,replay['production_clusters']['placements'])
                id_=locked['group']
                self.assertEqual([p for p in sc['props']+sc['low'] if p[4]==id_],[p for p in replay['props']+replay['low'] if p[4]==id_])

if __name__=='__main__':unittest.main(verbosity=2)
