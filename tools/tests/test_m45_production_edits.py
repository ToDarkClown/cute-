"""Replay edited real frozen Q maps, never writes an application save."""
import copy
import hashlib
import json
import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m45_contract as c
import m45_generate as g

def load(key):
    path=c.FROZEN/(key+'.json')
    if not path.is_file():raise AssertionError(f'no actual frozen candidate: {key}')
    d=json.loads(path.read_text('utf8'));c.verify(d);return d

OLD_SHA={
"Q01-A":"457ad10f5d39caa1e8d358875b48339f376c225b1521b2d679e261df1aca8fbb",
"Q01-B":"b38a34012b31fe73f28e1b81e87136047cb6139f695ee8dc5f3700191ed0b37b",
"Q01-C":"f95ce43d72fb9c5def019dfd0fda9aa24474c701f243520fa1b7bf367fa33a1d",
"Q02-A":"0dcebd5fa20b93923d646708430a1e6757c628164bfa5b05b07a3e53dbf8d980",
"Q02-B":"0fade0eee2bc3302452e8bf22dd527adf6e1bd5d8bf02c3ca90ce512e27818f5",
"Q02-C":"30add23867003706a96eaec820f54e63f828c2396ad3e57bebc42058c338a135",
"Q03-A":"407559d5f85d181db811ff81bc5fc3d6f84669118c9cb6577e15c1dc37928c5e",
"Q03-B":"25ebfd1e79b3daaf80d231515764b7f8148083a53c05d9331ea008c29e659356",
"Q03-C":"e99cca81edcfdc12fcd6e5a9f12d827cc23ed2422e5d39828235941fc055c8bf"}
OLD_SHA.update({'Q04-A': '5ec2a36caea59d17c2d6d39e75f1618e1d49771c9b9545282b246c07dd635538', 'Q04-B': '9ffed7eadccee59df6b0a71ef870caf7fd8a4461521604fa4d024b8ce50f2f06', 'Q04-C': 'a0e8ae7f373ef59f05dd582fa243b11ce1567096e020152a73f3d9c7111239cf', 'Q05-A': 'afa7566dfd55a27485baa503433f493c81dfa7776109d363a08170874d72753f', 'Q05-B': 'da594accf9d79453f3252c158a8462539011ab4e1e7c645cd006afc39a12551f', 'Q05-C': '2eeb64117b3f81684a8f194187568d32f5e24d3494489525a5559fb4693f4496', 'Q06-A': '09a8e4ce523221b5a0a42e142ec9732d9d27999f41e54c70e1b19a1541699c0f', 'Q06-B': '2b90e85d8b3f3402791f29eb4fccbbc41d3e6d67500a14ce626ee1c7b311fabb', 'Q06-C': '069dae4aac95c7918f85328faf726074ff62f92415a236f294336afdf8a992f1', 'Q07-A': '6fa4d431ef737e9a0d2fe8a388fab1dc194810367052fec8e04c9ed627fb21bc', 'Q07-B': 'deddcb64f29bb0933e5f6768dab0d190b055a59b7bcf06d80a9932b587a756ec', 'Q07-C': 'dd1e97d2a77327a39a9fae6e07b82415e309828489dbb839a1246a596037bc11', 'Q08-A': '9b3fad7cbe58e69e5c2841c7b148005556ac787ae6a7c29ca5bab4386b442500', 'Q08-B': '52a5441e97aeeb9d344478045c69c3035aa1809564a4181258787b030d8db5b9', 'Q08-C': 'e4de9afacabb0356d86f5172f32dd823c4755cf498673a6ed9de67b1b85177e7'})
CURRENT=("Q22","Q13","Q20","Q18","Q30")

class LiveProductionTests(unittest.TestCase):
    def test_historical_nine_frozen_bytes(self):
        for key,expected in OLD_SHA.items():
            with self.subTest(key=key):
                self.assertEqual(hashlib.sha256((c.FROZEN/(key+".json")).read_bytes()).hexdigest(),expected)
                self.assertTrue(c.verify(load(key)))
    def test_versions_and_legal_post_sides_all_nine(self):
        for q in c.BRIEFS:
            for rank in "ABC":
                with self.subTest(q=q,rank=rank):
                    d=load(q+'-'+rank)
                    if q not in c.HISTORICAL_BRIEFS:self.assertEqual(d['versions'],g.versions(q))
                    else:self.assertEqual(hashlib.sha256((c.FROZEN/(q+"-"+rank+".json")).read_bytes()).hexdigest(),OLD_SHA[q+"-"+rank])
                    g.require_frontline_seat(d['goal'],d['route'],d['scene'])
                    deps=d['versions']['component_hashes']
                    for name in ('m45_generate.py','m45_contract.py','m45_routes.py','m45_route_geometry.py',
                                 'm45_scene.py','m45_scene_home.py','m45_scene_catalog.json','m45_capacity.py','m45_wave_capacity.py'):
                        self.assertIn('tools/'+name,deps)
                    self.assertIn('game/tests/m45_reference/'+c.reference_id(q)+'.json',deps)
                    self.assertEqual({k.split('/')[-1] for k in deps if k.endswith('.html')},
                                     {'M3A-随机道路生成室.html','M3B2-六区景群对照.html'})
                    hidden=set(d['scene'].get('blocked_click_cells',[]))
                    self.assertTrue(hidden.isdisjoint(d['report']['advantages']))
                    self.assertTrue(hidden.isdisjoint(d['goal']['seals']))
                    self.assertTrue(hidden.isdisjoint(c.box_cells(d['goal'])))
                    self.assertTrue(c.box_cells(d['goal']).isdisjoint(set(d['scene']['solid'])|set(d['route']['road_cells'])|set(d['goal']['seals'])|{d['goal']['high_cell'],d['goal']['home_cell']}))
    def test_historical_producer_is_not_current(self):
        for q in sorted(c.HISTORICAL_BRIEFS):
            parent=load(q+'-A')
            with self.assertRaisesRegex(ValueError,'版本或真实底本已更新'):
                g.revise(parent,'seal',1)
    def test_current_registered_midpoint_is_not_a_noncombat_poster(self):
        for rank in "ABC":
            d=load('Q02-'+rank);sc=copy.deepcopy(d['scene'])
            # Make even interior unoccupied squares unclickable; the extra readiness gate
            # must refuse this, not move the post, grant food, or count a rear defender.
            sc['blocked_click_cells']=list(range(120))
            with self.assertRaisesRegex(ValueError,'OUTPOST_SIDE'):g.require_frontline_seat(d['goal'],d['route'],sc)
    def test_manual_layer_history_and_parent_quarantine(self):
        for q in CURRENT:
            orig=load(q+'-A');prev=c.canonical(orig)
            gid=orig['scene']['groups'][0]['id']
            for layer,lock in [('scene',[]),('scene',[gid]),('atmosphere',[]),('treasure',[]),('seal',[])]:
                with self.subTest(q=q,layer=layer,lock=lock):
                    failed=[]
                    # Explicit, observable attempts, never retry by relaxing or altering a locked layer.
                    for i in range(1,9):
                        try:edited=g.revise(orig,layer,i,lock);break
                        except ValueError as exc:failed.append(str(exc))
                    else:self.fail(f'{layer}: no legal edit within 8 finite attempts: {failed}')
                    self.assertEqual(c.canonical(edited),c.canonical(g.revise(orig,layer,i,lock)))
                    self.assertEqual(c.canonical(orig),prev);self.assertTrue(c.verify(edited))
                    self.assertEqual(edited['parents'][-1]['id'],orig['candidate_id'])
                    self.assertNotEqual(edited['candidate_id'],orig['candidate_id'])
                    for k in ['brief','wave','route','versions']:self.assertEqual(edited[k],orig[k],k)
                    self.assertEqual([k for k,v in orig['seeds'].items() if v!=edited['seeds'][k]],[layer])
                    if layer in ('seal','treasure'):
                        self.assertEqual(edited['scene'],orig['scene'])
                        expected={'seals'} if layer=='seal' else {'boxes','box_footprints'}
                        self.assertEqual({k for k in orig['goal'] if edited['goal'][k]!=orig['goal'][k]},expected)
                        c.validate_goal(edited['goal'],edited['route'],edited['scene'])
                    else:
                        self.assertEqual(edited['goal'],orig['goal'])
                        if layer=='scene':
                            for k in ['edges','atmosphere']:self.assertEqual(edited['scene'][k],orig['scene'][k],k)
                            self.assertNotEqual(edited['scene']['props'],orig['scene']['props'])
                        else:
                            for k in ['groups','props','low','accents','free_cells','solid','objects','home']:
                                self.assertEqual(edited['scene'][k],orig['scene'][k],k)
                            self.assertNotEqual(edited['scene']['edges'],orig['scene']['edges'])
                    if lock:
                        def members(obj):return [x for x in obj['scene']['objects'] if x['group']==gid]
                        self.assertEqual(members(edited),members(orig))
    def test_all_groups_locked_refuses_and_parent_survives(self):
        for q in c.BRIEFS:
            d=load(q+'-A');p=c.canonical(d);keys=[x['id'] for x in d['scene']['groups']]
            with self.assertRaisesRegex(ValueError,'LOCK_GROUP_FULL'):g.revise(d,'scene',1,keys)
            self.assertEqual(p,c.canonical(d))
    def test_revision_history_chains_back_to_frozen(self):
        p=load('Q30-A')
        for it in range(1,9):
            try:a=g.revise(p,'treasure',it);break
            except ValueError:continue
        else:self.fail('no legal treasure edit for current candidate')
        for i in range(1,9):
            try:b=g.revise(a,'seal',i);break
            except ValueError:continue
        else:self.fail('no legal seal edit after treasure edit')
        self.assertEqual([h['id'] for h in b['parents']],[p['candidate_id'],a['candidate_id']])
