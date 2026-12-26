"""Real public candidates, reversible projections and shared launcher/Studio acceptance."""
import argparse,collections,hashlib,json,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m45_contract as contract,m45_review,play_m45
from m45_road_similarity import GlobalRoadCatalogue,audit_pair
class Production24Plus66(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.idx=contract.frozen_index()
        cls.old=json.loads((contract.FROZEN/'index.json').read_bytes())
        cls.st=m45_review.Studio()
    @classmethod
    def tearDownClass(cls):cls.st.worker.shutdown()
    def test_membership_and_real_footprints(self):
        self.assertEqual(len(self.old['files']),24)
        self.assertEqual(len(self.idx['files']),90)
        self.assertEqual(set(self.idx['briefs']),set(self.st.keys()))
        for k in ['files','briefs']:
            self.assertTrue(self.old[k].items()<=self.idx[k].items() if k=='files' else all(self.idx[k][q]==v for q,v in self.old[k].items()))
        self.assertEqual(collections.Counter(d['region'] for d in self.idx['briefs'].values()),{k:5 for k in contract.REGIONS})
        for q,group in sorted(self.idx['briefs'].items()):
            with self.subTest(q=q):
                items=self.st.openset(q)
                self.assertEqual(group['recommended'],q+'-A')
                for label,item in zip(group['top'],items['top'],strict=True):
                    raw=item['raw'];self.assertTrue(contract.verify(raw))
                    f=play_m45.choose(argparse.Namespace(sample=label,candidate_file=None))
                    self.assertEqual(json.loads(f.read_bytes()),raw)
                    e=item['effective']
                    self.assertEqual(e['source_candidate_digest'],contract.digest(raw))
                    self.assertTrue(item['data']['view_only'])
                    self.assertEqual(item['data']['source_candidate_id'],raw['candidate_id'])
                    self.assertTrue(all(len(w)>=15 for w in e['native']['wave_spawns']))
                    if q not in contract.HISTORICAL_BRIEFS:
                        self.assertEqual(e['native']['actors']['longneck']['radius'],round(e['native']['actors']['longneck']['original_radius']*.90))
                        self.assertTrue(raw['scene']['production_clusters']['placements'])
                        self.assertIn('game/tests/m45_effective_rules.json',raw['versions']['component_hashes'])
                        self.assertEqual(raw['report']['actors']['longneck']['radius'],e['native']['actors']['longneck']['radius'])
                        self.assertEqual(len(raw['route']['mouths']),len(e['native']['entrances']))
    def test_bound_to_actual_entrances(self):
        for q in ['Q04','Q22']:
            for row in self.st.openset(q)['top']:
                e=row['effective'];targets=e['goal']['special']['markers']
                self.assertEqual({v['enemy'] for v in targets},{'burrow_mole','shell_thrower'})
                self.assertEqual({v['cell'] for v in targets},{m['cell'] for m in e['native']['entrances']})
                self.assertEqual(e['goal']['special']['reserved_cells'],[])
    def test_new_candidates_are_not_global_clones(self):
        cat=GlobalRoadCatalogue()
        for label,name in sorted(self.idx['files'].items()):
            c=json.loads((contract.FROZEN/name).read_bytes())
            if c['qid'] not in contract.HISTORICAL_BRIEFS:self.assertFalse(cat.assess(c['route'],c['report'])['reject'],label)
            cat.add(label,c['route'],c['report'])
    def test_four_port_comparison(self):
        self.assertIn(4,[len(x['raw']['route']['mouths']) for x in self.st.openset('Q21')['top']])
if __name__=='__main__':unittest.main()
