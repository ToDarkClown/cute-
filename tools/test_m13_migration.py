"""Fixture-only save rehearsal, same-key reward and no cross-wallet writes."""
import json
import unittest
from copy import deepcopy
from pathlib import Path
import tempfile
from m13_migration import (ROOT,CASES,Journal,Refused,Interrupted,blob,build_rehearsal,digest,
                           load_fixture,native_fresh,project_synthetic,synthetic_source)
from m13_economy_sim import ShadowWallet,board,catalog,quote_box

class Migration(unittest.TestCase):
    def setUp(self):
        self.j=Journal();self.addCleanup(self.j.close)
    def test_seven_cases_and_retention(self):
        for c,g in zip(CASES,('G001','G004','G012','G151','G271','G300','G001')):
            with self.subTest(case=c):
                src=synthetic_source(c); raw=blob(src); p,r=build_rehearsal(c)
                self.assertEqual(g,p['current']);self.assertEqual(raw,blob(src))
                self.assertEqual(p['profile']['coins'],src['profile']['coins'])
                for k in src['profile']: self.assertEqual(src['profile'][k],p['profile'][k])
                for k in src['settings']:self.assertEqual(src['settings'][k],p['settings'][k])
                if 'camp' in src:self.assertEqual(src['camp'],p['m13_context']['camp'])
                self.assertEqual(r['target_sha256'],digest(blob(p)))
                self.assertEqual(p,self.j.import_bytes(c,raw));self.assertEqual(raw,self.j.rollback_bytes(c))
    def test_tutorial_exact_live_receipt(self):
        p,r=build_rehearsal('tutorial')
        self.assertEqual(p['profile']['coins'],9300);self.assertEqual(p['profile']['growth_ranks']['roots'],1)
        self.assertIn('whistle_focus',p['profile']['tools']);self.assertTrue(r['warnings'])
        self.assertEqual(len(p['profile']['economy']['recent']),5)
    def test_legacy_fields_preserve_unknown(self):
        src=synthetic_source('legacy'); p,r=project_synthetic(src)
        self.assertCountEqual(r['optional_defaults'],['growth_notices','typing_mute'])
        self.assertEqual(p['profile']['future_cosmetic_note'],'preserve opaque data')
        self.assertNotIn('growth_notices',src['profile'])
    def test_scope_future_pending(self):
        for k,v in [('schema_version',6),('battle',{'phase':'battle'}),('mode','not_known')]:
            d=native_fresh();d[k]=v
            with self.assertRaises(Refused):self.j.import_bytes('bad',blob(d))
        for k,v in [('coins',-1),('economy_version',4),('card_pack_pending',{'id':'paid-not-open'}),('cosmetics',{'version':2})]:
            d=native_fresh();d['profile'][k]=v
            with self.assertRaises(Refused):project_synthetic(d)
        with self.assertRaises(Refused):build_rehearsal('../')
        with self.assertRaises(Refused):build_rehearsal('tutorial','production')
        with self.assertRaises(Refused):self.j.import_bytes('a',b'{')
        with self.assertRaises(Refused):Journal(ROOT)
    def test_contradictory_or_unknown_old_progress(self):
        d=load_fixture('m12_tutorial.json'); d['current']='G300'
        with self.assertRaises(Refused):project_synthetic(d)
        d=native_fresh();d['profile']['cleared']=['L03']
        with self.assertRaises(Refused):project_synthetic(d)
    def test_committed_gameplay_not_overwritten_by_migration(self):
        b=blob(synthetic_source('mid'));p=self.j.import_bytes('x',b);p['profile']['coins']-=12
        p['m13_context']['camp']['materials']['leaf']+=2
        self.j.checkpoint('x',p);self.assertEqual(self.j.import_bytes('x',b),p)
        with self.assertRaises(Refused):self.j.import_bytes('x',blob(native_fresh()))
        self.assertEqual(self.j.rollback_bytes('x'),b)
    def test_interrupted_source_and_gameplay_checkpoints(self):
        b=blob(native_fresh())
        with self.assertRaises(Interrupted):self.j.import_bytes('x',b,'before_commit')
        self.assertEqual(self.j.db.execute('select count(*) from original').fetchone()[0],0)
        with self.assertRaises(Interrupted):self.j.import_bytes('x',b,'after_commit')
        p=self.j.import_bytes('x',b)
        self.assertEqual(self.j.db.execute('select count(*) from original').fetchone()[0],1)
        z=deepcopy(p);z['profile']['coins']+=42
        with self.assertRaises(Interrupted):self.j.checkpoint('x',z,'before_commit')
        self.assertEqual(self.j.read('x'),p)
    def test_latest_committed_backup_and_quarantine(self):
        raw=blob(native_fresh());p=self.j.import_bytes('s',raw);p['profile']['coins']-=17;self.j.checkpoint('s',p)
        self.j.db.execute('update slots set state=?',(b'bad',));self.assertEqual(self.j.read('s'),p)
        self.j.db.execute('update slots set spare=?',(b'bad',))
        with self.assertRaises(Refused):self.j.read('s')
        self.assertEqual(self.j.rollback_bytes('s'),raw)
    def test_checkpoint_refuses_profile_confusion_or_stale_transaction_counter(self):
        p=self.j.import_bytes('x',blob(synthetic_source('tutorial')))
        bad=deepcopy(p);bad['mission_counter']-=1
        with self.assertRaises(Refused):self.j.checkpoint('x',bad)
        bad=deepcopy(p);bad['m13_context']['provenance']['source_sha256']='some-other-slot'
        with self.assertRaises(Refused):self.j.checkpoint('x',bad)
        self.assertEqual(self.j.read('x'),p)
    def test_active_minigame_stays_recoverable_on_original(self):
        d=native_fresh();d['camp']['activity']={'kind':'slot','id':11}
        with self.assertRaises(Refused):self.j.import_bytes('a',blob(d))
        self.assertEqual(d['camp']['activity']['id'],11)
    def test_exact_rollback_not_reserialized(self):
        raw=(ROOT/'tools/fixtures/m13/s5_model_fresh.json').read_bytes()
        self.j.import_bytes('s',raw);self.assertEqual(raw,self.j.rollback_bytes('s'))
    def test_other_modes_and_currencies(self):
        s=synthetic_source('late');q,_=project_synthetic(s)
        self.assertEqual(q['m13_context']['provenance']['legacy_mode'],'desktop')
        self.assertEqual(q['profile']['arcade_tokens'],{'play_ball':1})
        self.assertEqual(q['profile']['card_dex_new'],['bigmouth'])
        self.assertEqual(q['profile']['cosmetics']['equipped']['bigmouth'],{'skin':'bigmouth_garden','color':'bigmouth_palette','head':'straw_hat'})
        self.assertEqual(q['m13_context']['camp']['companion_affection']['toys'],['bell_ball'])

class Economy(unittest.TestCase):
    def setUp(self):
        p,_=build_rehearsal('new');self.w=ShadowWallet(p);self.addCleanup(self.w.close)
    def test_non_victory_has_no_reward_or_mark(self):
        for i,x in enumerate(('defeat','withdraw','restart','quit')):
            self.assertEqual(self.w.settle(str(i),'G030',x,['box','hay']),0);self.assertEqual(self.w.coins,6000)
            self.assertEqual(self.w.settle(str(i),'G030',x,['box','hay']),0)
        self.assertEqual(self.w.db.execute('select count(*) from claims').fetchone()[0],0)
    def test_first_replay_unrecovered_and_quad(self):
        g='G030';f=catalog()['maps'][g]['first_clear'];self.assertEqual(len(board(g)['goal']['box_footprints']['hay']),4)
        got=self.w.settle('win1',g,'victory',['box','hay','hay'])
        self.assertEqual(got,f['base']+f['chapter']+quote_box(g,'box')+quote_box(g,'hay'))
        self.assertEqual(self.w.settle('win1',g,'victory',['hay','box']),0)
        self.assertEqual(self.w.settle('win2',g,'victory',['hay','vault']),f['replay']+quote_box(g,'vault'))
    def test_legacy_marks_block_old_first_and_outpost(self):
        g=next(x for x in catalog()['maps'] if board(x)['goal']['kind']=='outpost')
        p,_=build_rehearsal('cleared');p['profile']['frontline_scout_'+g.lower()]=True
        p['treasure_book'][g]={g+'/box':True};q=ShadowWallet(p);self.addCleanup(q.close)
        self.assertEqual(q.settle('n',g,'victory',['box'] if 'box' in board(g)['goal']['boxes'] else [],True),catalog()['maps'][g]['first_clear']['replay'])
    def test_old_settlement_and_old_purchase_cannot_be_booked_again(self):
        p,_=build_rehearsal('tutorial'); w=ShadowWallet(p);self.addCleanup(w.close)
        self.assertEqual(w.settle('mission_1','G001','victory'),0)
        self.assertEqual(w.cross_mode('talent','talent/roots/1',-1500),0)
        self.assertEqual(w.coins,9300)
        self.assertEqual(w.settle('mission_6','G001','victory'),500)
    def test_award_outpost_only_on_survival_once(self):
        g=next(x for x in catalog()['maps'] if board(x)['goal']['kind']=='outpost');f=catalog()['maps'][g]['first_clear']
        self.assertEqual(self.w.settle('d',g,'defeat',[],True),0)
        self.assertEqual(self.w.settle('w1',g,'victory'),f['base']+f['chapter'])
        self.assertEqual(self.w.settle('w2',g,'victory',[],True),f['replay']+1000)
        self.assertEqual(self.w.settle('w3',g,'victory',[],True),f['replay'])
    def test_atomic_before_after_and_conflict(self):
        before=self.w.coins;args=('w','G030','victory',['hay'])
        with self.assertRaises(Interrupted):self.w.settle(*args,fail='before_commit')
        self.assertEqual(self.w.coins,before);self.assertEqual(self.w.db.execute('select count(*) from claims').fetchone()[0],0)
        with self.assertRaises(Interrupted):self.w.settle(*args,fail='after_commit')
        posted=self.w.coins;self.assertGreater(posted,before);self.assertEqual(self.w.settle(*args),0)
        with self.assertRaises(Refused):self.w.settle('w','G030','defeat')
        self.assertEqual(self.w.coins,posted)
    def test_shared_modes_transactions_are_idempotent(self):
        for n,(s,d) in enumerate([('talent',-1500),('garden',160),('arcade',200),('card_buy',-1900),('card_return',200),('shop',-5400)]):
            if d<-self.w.coins:
                with self.assertRaises(Refused):self.w.cross_mode(s,str(n),d)
            else:
                self.assertEqual(self.w.cross_mode(s,str(n),d),d);self.assertEqual(self.w.cross_mode(s,str(n),d),0)
        self.assertEqual(self.w.coins,3160)
        with self.assertRaises(Refused):self.w.cross_mode('garden','foo',-1)
    def test_isolated_wallet_not_exported(self):
        p,_=build_rehearsal('new');q=deepcopy(p);w=ShadowWallet(q)
        try:w.cross_mode('arcade','reward',200)
        finally:w.close()
        self.assertEqual(p,q);self.assertEqual(build_rehearsal('new')[0],q)
    def test_256_history_eviction_does_not_reset_stable_claim(self):
        self.w.settle('start','G030','victory',['hay'])
        for n in range(257):self.w.cross_mode('garden',str(n),100)
        self.assertEqual(self.w.settle('start','G030','victory',['hay']),0)
        self.assertEqual(self.w.settle('next','G030','victory',['hay']),catalog()['maps']['G030']['first_clear']['replay'])

if __name__=='__main__':unittest.main(verbosity=2)
