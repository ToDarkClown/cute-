"""M13 read-only economic projection & test-only in-memory settlement journal.
This module never loads player data, changes an economy setting or opens a bank file.
"""
import hashlib
import json
import sqlite3
import re
from collections import Counter
from functools import lru_cache
from m13_migration import ROOT, Refused, Interrupted, canonical_clears

def read(path):return json.loads((ROOT/path).read_text('utf-8-sig'))

@lru_cache(1)
def rules():return read('game/tests/m45_v5_reward_rules.json')

@lru_cache(1)
def catalog():return read('game/tests/m67_growth.json')

@lru_cache(300)
def board(gid):
    if gid not in catalog()['maps']:raise Refused('not an authored candidate')
    return read('game/tests/m67_frozen/'+gid+'.json')

def quote_box(gid,key):
    c=board(gid)
    if key not in c['goal']['boxes']:raise Refused('not a box on this map')
    uid=f"M11/m11/{gid}/{c['candidate_id']}/{gid}/{key}"
    bits=hashlib.sha256(('cache-coin-v1|'+uid).encode()).hexdigest()
    ticket=int(bits[:7],16)%rules()['treasure']['ticket_count'];v=int(bits[7:14],16)
    for n,lo,hi in rules()['treasure']['tiers']:
        if ticket<n:return lo+v%(hi-lo+1)
        ticket-=n
    raise ValueError('invalid prize rules')

class ShadowWallet:
    """Single SQLite transaction ties original payment record, reward claims and balance.
    Memory only. One logical slot / single writer. Retried commands require the same payload.
    """
    def __init__(self,progress):
        self.db=sqlite3.connect(':memory:');self.db.executescript(
            'create table coins(n integer not null);create table processed(kind text,id text,payload text,net integer,primary key(kind,id));'
            'create table claims(g text,k text,primary key(g,k));')
        profile=progress['profile']; self.legacy_settled=set(profile.get('settled',[]))
        self.legacy_watermark=profile['economy'].get('watermarks',{}).get('campaign',0)
        self.legacy_tx={(x.get('source'),x.get('tx_id')) for x in profile['economy'].get('recent',[]) if x.get('ok')}
        self.db.execute('insert into coins values(?)',(profile['coins'],))
        for gid in canonical_clears(progress['profile']['cleared']):self.db.execute('insert into claims values(?,?)',(gid,'first'))
        for gid,items in progress['treasure_book'].items():
            for k in items:
                kk=k[len(gid)+1:] if k.startswith(gid+'/') else k
                self.db.execute('insert or ignore into claims values(?,?)',(gid,'box:'+kk))
        for gid in catalog()['maps']:
            if progress['profile'].get('frontline_scout_'+gid.lower(),False):self.db.execute('insert or ignore into claims values(?,?)',(gid,'outpost'))
        self.db.commit()
    def close(self): self.db.close()
    @property
    def coins(self):return self.db.execute('select n from coins').fetchone()[0]
    def operation(self,family,tx,payload,make_delta,fail=''):
        if not isinstance(tx,str) or not tx or len(tx)>150:raise Refused('bad transaction id')
        key=json.dumps(payload,sort_keys=True,separators=(',',':'))
        with self.db:
            old=self.db.execute('select payload,net from processed where kind=? and id=?',(family,tx)).fetchone()
            if old:
                if old[0]!=key:raise Refused('same transaction id, conflicting payload')
                return 0
            delta=make_delta()
            if type(delta)!=int or self.coins+delta<0 or self.coins+delta>1_000_000_000:
                raise Refused('balance outside range; never partially post')
            self.db.execute('update coins set n=n+?',(delta,))
            self.db.execute('insert into processed values(?,?,?,?)',(family,tx,key,delta))
            if fail=='before_commit':raise Interrupted('precommit')
        if fail=='after_commit':raise Interrupted('postcommit')
        return delta
    def settle(self,attempt,gid,outcome,broken=(),outpost_alive=False,fail=''):
        c=board(gid);boxes=sorted(set(broken));goal=c['goal']
        m=re.fullmatch(r'mission_([0-9]+)',attempt) if isinstance(attempt,str) else None
        if attempt in self.legacy_settled or ('campaign',attempt) in self.legacy_tx or (m and int(m[1])<=self.legacy_watermark):return 0
        if outcome not in ('victory','defeat','quit','withdraw','restart'):raise Refused('not a terminal result')
        if any(k not in goal['boxes'] for k in boxes):raise Refused('unknown cache')
        if outpost_alive and goal['kind']!='outpost':raise Refused('outpost not present')
        def once(key):
            return self.db.execute('insert or ignore into claims values(?,?)',(gid,key)).rowcount==1
        def change():
            if outcome!='victory':return 0
            q=catalog()['maps'][gid]['first_clear']
            total=q['base']+q['chapter'] if once('first') else q['replay']
            if outpost_alive and once('outpost'):total+=rules()['outpost']['survive_and_win']
            return total+sum(quote_box(gid,k) for k in boxes if once('box:'+k))
        return self.operation('campaign',attempt,[gid,outcome,boxes,outpost_alive],change,fail)
    def cross_mode(self,source,tx,delta,fail=''):
        # This is a shadow of already quoted native events; not a grant endpoint.
        signs={'talent':-1,'shop':-1,'garden_plot':-1,'card_buy':-1,'garden':1,'arcade':1,'card_return':1}
        if source not in signs or type(delta)!=int or delta*signs[source]<=0:raise Refused('invalid operation polarity')
        if (source,tx) in self.legacy_tx:return 0
        return self.operation('shared:'+source,tx,[delta],lambda:delta,fail)

def projection():
    cfg=read('game/data/economy_v3.json')
    by=[];all_rewards=[];total=Counter()
    for start in range(1,301,50):
        b=Counter()
        for n in range(start,start+50):
            gid='G%03d'%n; c=board(gid);g=c['goal'];q=catalog()['maps'][gid]['first_clear']
            b['maps']+=1;b['first']+=q['base'];b['chapter']+=q['chapter'];b['one_replay_each']+=q['replay']
            for k in g['boxes']:
                amount=quote_box(gid,k);all_rewards.append(amount);b['all_cache_once']+=amount;b['caches']+=1
                if len(g.get('box_footprints',{}).get(k,[]))==4:b['quad']+=1;b['quad_coin_subset']+=amount
            if g['kind']=='outpost':b['outposts']+=1;b['all_outposts_once']+=rules()['outpost']['survive_and_win']
        by.append({'levels':[start,start+49],**b});total.update(b)
    q=catalog()['maps']['G300']['levels']['C']
    t=cfg['talents']
    return {'scope':'frozen authored income projection; not natural win rate, player behaviour, prices or a real wallet',
        'by_50':by,'totals':dict(total),'opening':int(cfg['opening']),'growth_before_G300':{k:q[k] for k in ('income','spent','remaining')},
        'all_first_clear_plus_all_optional_once':total['first']+total['chapter']+total['all_cache_once']+total['all_outposts_once'],
        'box_range':[min(all_rewards),max(all_rewards)],'main_tier_observed':sum(100<=v<=600 for v in all_rewards),
        'first_policy_source':'m67_growth.json native battle_quote data; replay shown separately, never added as an automatic second reward',
        'compare_costs':{'straw_hat':18*int(cfg['shop']['standard']),'bigmouth_garden_skin':60*int(cfg['shop']['skin']),
                         'garden_plots':cfg['plots'],'normal_pack':cfg['packs']['normal']['price'],'first_roots':q['purchases'][0]['cost']},
        'rarity_tickets':rules()['treasure']['tiers'],'outpost_once':rules()['outpost']['survive_and_win']}
