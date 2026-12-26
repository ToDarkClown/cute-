"""Contract tests for native rule projections, archived byte preservation and UI source separation."""
from __future__ import annotations
import copy
import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'tools'))
import m45_effective as e
from m45_contract import digest,canonical,box_cells

def src(key):
    return json.loads((ROOT/'game/tests/m45_frozen'/(key+'.json')).read_bytes())

class EffectiveRules(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows={}
        for i in range(1,9):
            for suffix in 'ABC':
                key=f'Q{i:02d}-{suffix}';path=ROOT/'game/tests/m45_frozen'/(key+'.json')
                b=path.read_bytes();c=json.loads(b);d=digest(c)
                a=e.project_candidate(c)
                assert d==digest(c) and b==path.read_bytes()
                cls.rows[key]=c,a

    def test_all_archived_raw_digests_and_effective_id(self):
        self.assertEqual(len(self.rows),24)
        for key,(c,v) in self.rows.items():
            with self.subTest(key=key):
                self.assertEqual(v['source_candidate_digest'],digest(c))
                self.assertEqual(v['reference_digest'],digest(e.read_reference(c)))
                self.assertEqual(v['effective_id'],digest({k:x for k,x in v.items() if k!='effective_id'}))
                self.assertEqual(v['rules_sha256'],hashlib.sha256(e.POLICY_PATH.read_bytes()).hexdigest())

    def test_ranges_original_highground_and_no_rescale(self):
        for key,(c,v) in self.rows.items():
            with self.subTest(key=key):
                raw=e.read_reference(c);orig=copy.deepcopy(raw)
                current=e.effective_base(raw);back=e.effective_base(current,original_range=True)
                self.assertEqual(current,e.effective_base(current))
                self.assertEqual(current,e.effective_base(back));self.assertEqual(raw,orig)
                for name,a in v['native']['actors'].items():
                    o=raw['actors'][name];self.assertEqual(a['radius'],(o['radius']*9+5)//10)
                    self.assertEqual(a['high_radius']-a['radius'],o['high_radius']-o['radius'])
                    self.assertEqual(back['actors'][name]['radius'],o['radius'])
                    self.assertEqual(back['actors'][name]['high_radius'],o['high_radius'])
                    self.assertEqual((a['cost'],a['unlocked']),(o['cost'],o['unlocked']))

    def test_current_free_footprints(self):
        for key,(c,v) in self.rows.items():
            with self.subTest(key=key):
                n=v['native'];pads=set(n['pad_cells']);free=set(n['free_cells']);blocked=set(n['seals'])|box_cells(c['goal'])
                self.assertEqual(set(n['treasure_cells']),box_cells(c['goal']))
                self.assertEqual(pads-blocked,free)
                self.assertEqual(free & set(c['route']['road_cells']),set());self.assertEqual(free & set(c['scene']['solid']),set())
                self.assertEqual(set(n['unobscured_free_cells']),free-set(c['scene'].get('hidden_cells',[]))-set(c['scene'].get('blocked_click_cells',[])))

    def test_raid_old_raw_and_profiles(self):
        for key in ('Q04-A','Q04-B','Q04-C'):
            c,p=self.rows[key];s=p['goal']['special'];n=p['native']
            self.assertEqual(len(p['scene']['released_legacy_footprints']),8)
            self.assertEqual(c['goal']['special']['markers'][1]['enemy'],'wind_hare')
            for m,kind in zip(s['markers'],['shell_thrower','burrow_mole']):
                gate=c['route']['expanded'][m['lane']][0]
                self.assertEqual(m['cell'],gate[1]*15+gate[0]);self.assertEqual(m['footprint'],[m['cell']])
                w=p['wave']['waves'][m['wave']-1];self.assertEqual(w['branches'][m['id']],[r for r in w['spawns'] if r.get('counterraid_group')!=m['id']])
                self.assertEqual([r['enemy'] for r in w['spawns'] if r.get('counterraid_group')==m['id']],[kind]*2)
                self.assertGreaterEqual(len(w['branches'][m['id']]),15)
                self.assertEqual(w['branch_receipts'][m['id']]['unforced_serious_frames'],0)
                path=s['paths'][m['lane']]
                self.assertEqual(path['traversal_cells'][-1],m['cell'])
            self.assertEqual(p['wave']['waves'][1]['capacity']['same_tick_pairs'],0)

    def test_new_raid_reference_and_legacy_reproduction(self):
        c=src('Q04-A');raw=e.read_reference(c)
        for brief in ({'id':'Q22'},{'id':'Q04','runtime_rules':'effective-v3'}):
            d=e.effective_base(raw,brief);self.assertEqual(d,e.effective_base(d,brief))
            self.assertEqual(d['mechanic_spec']['counterraid']['targets'][1]['enemy'],'burrow_mole')
            self.assertTrue(all(r['enemy']=='burrow_mole' for r in d['waves'][1]['spawns'] if r.get('counterraid_group')=='south'))
        self.assertEqual(e.effective_base(raw,{'id':'Q04'})['mechanic_spec']['counterraid']['targets'][1]['enemy'],'wind_hare')

    def test_escort_actual_schedule_and_3s_warnings(self):
        for key in ['Q07-A','Q07-B','Q07-C']:
            c,p=self.rows[key];events=p['native']['ambushes']
            self.assertEqual(len(events),8);self.assertEqual(len({a['id'] for a in events}),8)
            for a in events:
                self.assertEqual(a['at_tick']-a['warning_tick'],60)
                row=p['native']['wave_spawns'][a['wave']-1][a['spawn_index']]
                self.assertEqual(row['ambush_progress'],a['progress']);self.assertEqual(row['enemy'],a['enemy'])
                self.assertGreaterEqual(a['world_clearance_px'],78)
                self.assertTrue(.1<=a['progress']<=.92)
                lane=c['route']['expanded'][c['goal']['special']['lane']]
                self.assertAlmostEqual(a['progress']*(len(lane)-1)*e.TILE,a['distance_px'])
                self.assertAlmostEqual(abs(a['distance_px']-a['car_distance_px']),a['clearance_px'])
            self.assertTrue(any(a['authored_progress']!=a['progress'] for a in events))
            raw_progress=[a['progress'] for a in c['goal']['special']['ambushes']]
            self.assertEqual(raw_progress,[a['authored_progress'] for a in events])
        aa=self.rows['Q07-A'][1]['native']['ambushes']
        self.assertEqual([round(a['clearance_px']) for a in aa],[120,120,120,112,160,112,160,112])

    def test_escort_rejects_orphan_duplicate_and_missing_warning(self):
        c=src('Q07-A')
        for op in ['dup','orphan','warning','no_marker_event']:
            d=copy.deepcopy(c);s=d['goal']['special']
            if op=='dup':s['ambushes'].append(s['ambushes'][0])
            elif op=='orphan':s['ambushes'][0]['at_tick']+=1000
            elif op=='warning':s['ambushes'][0]['warning_tick']+=1
            else:s['events']=[v for v in s['events'] if v['kind']!='ambush']
            with self.subTest(op=op),self.assertRaisesRegex(ValueError,'ESCORT'):e.project_candidate(d)

    def test_distinct_source_and_display_and_negative_entrance(self):
        c,p=self.rows['Q04-A'];v=e.view_as_candidate(c,p)
        self.assertTrue(v['view_only']);self.assertNotIn('hashes',v);self.assertIn('hashes',c)
        self.assertEqual(v['source_candidate_id'],c['candidate_id'])
        v['goal']['special']['markers'].clear()
        self.assertEqual(len(c['goal']['special']['markers']),2);self.assertEqual(len(p['goal']['special']['markers']),2)
        with self.assertRaisesRegex(ValueError,'Different projection'):e.view_as_candidate(src('Q04-B'),p)
        d=copy.deepcopy(c);d['route']['mouths'][0]['lanes']=[]
        with self.assertRaisesRegex(ValueError,'ENTRANCE_LANE_ID_MISMATCH'):e.project_candidate(d)

    def test_snapshot_is_exclusive_and_writes_outside_frozen(self):
        c,p=self.rows['Q07-A']
        with tempfile.TemporaryDirectory() as folder:
            sha=e.write_snapshot(c,folder);raw=(Path(folder)/'effective.json').read_bytes()
            self.assertEqual(sha,hashlib.sha256(raw).hexdigest());self.assertEqual(json.loads(raw),p)
            with self.assertRaises(FileExistsError):e.write_snapshot(c,folder)
            self.assertEqual((Path(folder)/'effective.json').read_bytes(),raw)
        o=e.project_candidate(c,True);self.assertTrue(o['original_range']);self.assertNotEqual(o['effective_id'],p['effective_id'])
        self.assertEqual(o['native']['wave_spawns'],p['native']['wave_spawns']);self.assertEqual(o['native']['free_cells'],p['native']['free_cells'])
if __name__=='__main__':unittest.main()
