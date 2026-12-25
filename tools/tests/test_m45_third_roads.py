import hashlib,json,random,sys,unittest
from pathlib import Path
TOOLS=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(TOOLS))
from m45_road_similarity import GlobalRoadCatalogue,audit_pair
from m45_production_roads import library,generate,SOURCE
from m45_route_geometry import expand,components,xy

def road(*paths):
    return {'expanded':[[list(q) for q in expand(line)] for line in paths],
            'lineage':{'similarity_family':'fixture','repetition_weight':.7}}
class GlobalGeometry(unittest.TestCase):
    def test_rotation_translation_reflection_and_lane_rename(self):
        original=road([(1,1),(5,1),(5,5)],[(2,5),(5,5)])
        rotated={'expanded':[[[y+3,7-x] for x,y in l] for l in reversed(original['expanded'])]}
        self.assertEqual(audit_pair(original,rotated)['code'],'GLOBAL_D4_IDENTICAL')
        mirror={'expanded':[[[13-x,y] for x,y in l] for l in original['expanded']]}
        self.assertTrue(audit_pair(original,mirror)['reject'])
    def test_single_ear_extension_is_not_a_new_level(self):
        one=road([(0,1),(10,1),(10,5),(3,5),(3,3),(7,3)])
        two=road([(0,0),(0,1),(10,1),(10,5),(3,5),(3,3),(7,3)])
        self.assertEqual(audit_pair(one,two)['code'],'GLOBAL_LOCAL_CLONE')
    def test_genuine_extra_branch_and_split_decision(self):
        a=road([(0,1),(10,1),(10,6)])
        b=road([(0,1),(10,1),(10,6)],[(2,7),(2,4),(7,4),(7,1),(10,1),(10,6)])
        self.assertFalse(audit_pair(a,b)['reject'])
        cat=GlobalRoadCatalogue();w=cat.assess(b)['template_weight'];cat.add('Q02-test',a)
        self.assertEqual(cat.assess(b)['nearest_id'],'Q02-test')
        self.assertLess(cat.assess(b)['template_weight'],w)
        self.assertTrue(cat.assess(a)['reject'])
    def test_tactics_used_but_not_a_geometry_substitute(self):
        a=road([(0,1),(10,1),(10,5),(2,5)]);b=road([(0,2),(9,2),(9,4),(1,4)])
        s={'tactical_signature':{'repeat_access':.93,'cross_access':.8}}
        v={'tactical_signature':{'repeat_access':.12,'cross_access':.05}}
        self.assertGreater(audit_pair(a,b,s,s)['tactical_similarity'],audit_pair(a,b,s,v)['tactical_similarity'])
        self.assertTrue(audit_pair(a,a,s,v)['reject'])
class InputPipeline(unittest.TestCase):
    def test_input_expanded_and_hash_verified(self):
        rows,sha=library()
        self.assertEqual(sha,hashlib.sha256(SOURCE.read_bytes()).hexdigest())
        self.assertEqual((len(rows),len({r['prototype_id'] for r in rows})),(60,40))
        for r in rows:
            ll=[expand(l) for l in r['paths']]
            comps=components(ll);self.assertEqual(len(comps[0]),r['metrics']['road_cells'])
            self.assertEqual([l[0] for l in ll],[tuple(e['xy']) for e in r['entrances']])
    def test_twin_ears_real_coordinates_and_reproduction(self):
        b={'id':'Q09','region':'spring','goal_kind':'warehouse','mouth_range':[2,2]}
        a=generate(b,137,budget=6)
        self.assertEqual(a,generate(b,137,budget=6))
        self.assertEqual(len({r['global_geometry_id'] for r in a['routes']}),6)
        gem=next(r for r in a['routes'] if r['lineage'].get('source_candidate_id')=='M3A-T-BASE' and not r['lineage']['morph'])
        original=next(r for r in library()[0] if r['candidate_id']=='M3A-T-BASE')
        for path,source in zip(gem['expanded'],original['paths']):
            src=expand(source)
            self.assertEqual(list(map(tuple,path))[:len(src)-1],src[:-1])
        self.assertEqual(gem['geometry_brief']['kind'],'recognizable-silhouette')
        self.assertNotIn('source',b)
    def test_ear_and_claw_door_joint_all_original_skins(self):
        from m45_scene import _home,compact
        for qid,region,src in [('Q09','spring','M3A-T-BASE'),('Q12','summer','M3A-V-BASE')]:
            b={'id':qid,'region':region,'goal_kind':'warehouse','mouth_range':[2,2]}
            routes=generate(b,137,budget=6)['routes']
            r=next(x for x in routes if x['lineage']['source_candidate_id']==src and not x['lineage']['morph'])
            dock=r['lineage']['dock_fit']
            self.assertNotEqual(dock['door_cell'],dock['body_cell'])
            self.assertEqual(r['reserved_cells'],[dock['body_cell']])
            house,_=_home(region,compact({k:r.get(k) for k in ('home_facing','terminal_cell','home_cell','road_cells','home_spur','home_junction')}))
            self.assertEqual(len(house['skin_fits']),5)
            for skin in house['skin_fits'].values():
                self.assertFalse(skin['covered_legal_foot_cells'])
                self.assertEqual((skin['other_road_footprints'],skin['cap_uncovered_samples']),(0,0))
                self.assertGreaterEqual(skin['exposed_south_spur_px'],9)
    def test_outpost_two_sides_and_true_midpath(self):
        a=generate({'id':'Q25','region':'snow','goal_kind':'outpost','mouth_range':[2,2]},153,budget=6)
        self.assertEqual(len(a['routes']),6)
        for r in a['routes']:
            post=r['outpost'];x,y=xy(post['cell'])
            self.assertEqual({xy(c)[1]-y for c in post['guard_feet']},{-1,1})
            self.assertTrue(.40<=post['progress']<=.60);self.assertTrue(post['approach_feet'])
    def test_failure_budget(self):
        with self.assertRaises(ValueError):generate({'id':'Q09'},99,budget=0)
if __name__=='__main__':unittest.main()

