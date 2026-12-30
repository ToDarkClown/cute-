"""M17 research-only model. No game or player-state writes. Python standard library."""
import bisect, collections, json, math, pathlib, random, re
ROOT=pathlib.Path(__file__).resolve().parents[4]
BASE=pathlib.Path(__file__).resolve().parents[1]
DATA=BASE/'data'
def load(p): return json.loads(pathlib.Path(p).read_text('utf-8-sig'))
def halfup(v): return int(math.floor(v+.5))
def pct(n,d): return round(100*n/d,2) if d else 0.
def quant(a,u):
    s=sorted(a); k=(len(s)-1)*u; i=math.floor(k)
    return s[i]+(s[math.ceil(k)]-s[i])*(k-i)
def sint(n): return int(re.sub('[^0-9]','',str(n)) or '0')
def clamp(x,lo=0,hi=1): return min(hi,max(lo,x))
def codeid(x): return x.get('id',x.get('game_id',x.get('game','')))
class Ledger:
    def __init__(self,opening,cap):
        self.opening=self.balance=opening;self.cap=cap;self.inc=collections.Counter();self.out=collections.Counter();self.pending=collections.Counter()
    def credit(self,src,n,defer=False):
        n=int(n);assert n>=0
        k=min(n,self.cap-self.balance);self.balance+=k;self.inc[src]+=k
        if defer:self.pending[src]+=n-k
        return k
    def spend(self,src,n):
        n=int(n);assert n>=0
        if n>self.balance:return False
        self.balance-=n;self.out[src]+=n;return True
    def retry_pending(self):
        for key in list(self.pending):
            actual=self.credit(key,self.pending[key]);self.pending[key]-=actual
    def valid(self):
        assert self.balance==self.opening+sum(self.inc.values())-sum(self.out.values()) and 0<=self.balance<=self.cap
class Catalog:
    def __init__(self):
        self.ec=load(ROOT/'game/data/economy_v3.json');self.opening=int(self.ec['opening'])
        gd=(ROOT/'game/scripts/garden_guard/economy/wallet.gd').read_text('utf8')
        self.cap=int(re.search(r'MAX_BALANCE\s*:=\s*([0-9_]+)',gd).group(1).replace('_',''))
        c=load(DATA/'campaign.json'); self.levels=c['levels']
        assert [sint(x['level']) for x in self.levels]==list(range(1,301))
        g=load(DATA/'growth.json');self.g=g
        self.tal={r['id']:r for r in g['talents']};self.core={k for k,v in self.tal.items() if v['core']}
        self.battle={k for k,v in self.tal.items() if v['category'] in ('talents','partners')};self.ranks=sum(len(self.tal[k]['costs']) for k in self.battle)
        self.core_ranks=sum(len(self.tal[k]['costs']) for k in self.core)
        self.shop=[r for r in g['shop'] if r['currency']=='gold' and r['is_purchasable'] and not r['owned_default'] and not r.get('repeatable') and int(r['price'])>0]
        assert len({r['id'] for r in self.shop})==len(self.shop)
        self.plot_prices=self.ec['plots'];self.cards=self.ec['packs'];self.card_rules=self.ec['card_rules'];self.pool=g['cards']['pool_size']
        self.m=load(DATA/'modes.json');self.mgames=self.m['minigames']
        from modes import Sampler,AUDIT,reels,counts,FV
        import itertools
        self.sampler_class=Sampler;self.fruit_audit=AUDIT;self.jackpot_seed=FV['jackpot']['seed'];self.reels=reels;self.reel_counts=list(itertools.accumulate(counts.get(i,0) for i in range(9)))
        assert len(self.mgames)==9
        self.skill=[r for r in self.mgames if codeid(r) in self.ec['arcade']]
        assert len(self.skill)==6, [codeid(r) for r in self.mgames]
        self.cab=[r for r in self.mgames if codeid(r) not in self.ec['arcade'] and ('fruit' in codeid(r) or 'slot' in codeid(r) or 'reel' in codeid(r))]
        self.special=set(r['region'] for r in self.levels)
        for r in self.levels:
            for k in ('first_gold','repeat_gold','chapter_gold','fail_gold','treasure_gold','outpost_gold','special_gold','treasures','minutes_1x','minutes_2x','minutes_3x','minutes_mixed'): assert k in r,(r.get('level'),k)
            assert int(r['treasure_gold'])==sum(int(t['coins']) for t in r['treasures'])
        self.yard_conf=load(ROOT/'game/data/s7_1c_growth.json')['garden']
        self.crops=self.ec['harvest'];self.materials={};self.wardrobe_gold_total=sum(int(r['price']) for r in self.shop)
        self.free=next((r for r in self.shop if r['id']=='m16_folded_leaf_cuff'),None)
    def display(self,r):
        return r.get('name',r['id'])
class Player:
    def __init__(self,c,pid,p,plan,seed):
        self.c=c;self.pid=pid;self.p=p;self.plan=plan
        self.r=random.Random(seed);self.market_rng=random.Random(seed+19937);self.arc_rng=random.Random(seed+911);self.garden_rng=random.Random(seed+313)
        self.w=Ledger(c.opening,c.cap);self.lvl=0;self.t=0.;self.bg=0.;self.daily=0.;self.days=0
        self.first=set();self.chap=set();self.treasures=set();self.outposts=set();self.special=set()
        self.tiers=collections.Counter();self.skus=set();self.card=set();self.pages=set();self.pity=collections.Counter()
        self.card_packs=self.dups=0;self.plots=1;self.ready=1;self.yclock=0.;self.auto_credit=0.;self.purchased_rebate=False
        self.first_outfit_at=None;self.core_at=None;self.core1_at=None;self.full_at=None;self.full_at_g=None;self.core_at_g=None;self.cleared_at=None
        self.startbar=0;self.attempts=self.wins=self.fails=self.replays=0;self.memos=set();self.mode_minutes=collections.Counter()
        self.costumes=list(c.shop);self.market_rng.shuffle(self.costumes)
        # Wishlist is a choice, not cheapest-SKU shopping. Visible broadly available corgi cuff is a comparable anchor.
        pref=c.free
        if pref and pid in ('B','C','F'):self.costumes.remove(pref);self.costumes.insert(0,pref)
        self.first_choice=next((x['id'] for x in self.costumes if self.allowed(x)),'')
        self.eligible_cache={};self.talent_cache={};self.talent_generation=0;self.last_shop_check=-100.;self.txids=set();self.shop_index=0;self.affordable_fave_at=None;self.talent_order=list(c.tal);self.market_rng.shuffle(self.talent_order)
        if self.first_choice and any(x['id']==self.first_choice and self.costs(x)[0]<=self.w.balance for x in self.costumes):self.affordable_fave_at=0.
        self.last_pack=-999.;self.last_shop=-999.;self.progress=collections.Counter();self.last_unlock=-1
        self.income_snap={};self.lv_snap={};self.modes_since_purchase=0;self.last_mode='';self.xp=0;self.card_gross=0
        self.naturopathy=0;self.auto_harvests=0;self.last_eligible=();self.force_next=False;self.cab_sampler=None;self.jackpot=None;self.cabinet_rounds=0
    def costs(self,row):
        pr=int(row['price']);free=self.lvl>=3 and not self.purchased_rebate and self.is_cosmetic(row) and pr<=6000
        discount=int(self.plan['starter_rebate']) if free else 0
        pr=halfup(pr*self.plan.get('shop_factor',1));factor=self.plan['cheap_skin_factor'] if self.is_cosmetic(row) and pr<=6000 else 1.
        return max(0,halfup(pr*factor)-discount),bool(discount)
    @staticmethod
    def is_cosmetic(row):
        return row.get('is_cosmetic',row.get('kind',row.get('category')) not in ('toy','toys','furniture','garden','consumable','watering','item','pack','water'))
    def allowed(self,row):
        return self.lvl>=row.get('unlock_level',0) or any(self.tiers[pre]>0 for pre in row.get('unlock_alternatives',{}).values())
    def talent_opts(self,cat='battle'):
        cache=(self.lvl,self.talent_generation,cat)
        if cache in self.talent_cache:return self.talent_cache[cache][:]
        out=[]
        for k in self.talent_order:
            row=self.c.tal[k]
            if cat=='battle' and k not in self.c.battle:continue
            if cat=='garden' and row['category']!='garden':continue
            n=self.tiers[k];costs=row['costs']
            if n>=len(costs):continue
            gate=row['gates'][n]
            if self.lvl<sint(gate) or any(not self.tiers[pre] for pre in row.get('prereqs',[])):continue
            factor=self.plan.get('talent_factor',1) if cat=='battle' else 1
            if cat=='battle' and sint(gate)>=100:factor*=self.plan.get('talent_late_cost_multiplier',1)
            out.append((k,halfup(costs[n]*factor)))
        self.talent_cache[cache]=out;return out[:]
    def one_talent(self,k,price):
        if not self.w.spend('talents' if k in self.c.battle else 'yard',price):return False
        self.tiers[k]+=1;self.talent_generation+=1;self.talent_cache.clear()
        if self.core1_at is None and all(self.tiers[t]>=1 for t in self.c.core):self.core1_at=self.t
        if self.core_at is None and all(self.tiers[t]>=len(self.c.tal[t]['costs']) for t in self.c.core):self.core_at=self.t;self.core_at_g=self.lvl
        if self.full_at is None and all(self.tiers[t]>=len(self.c.tal[t]['costs']) for t in self.c.battle):self.full_at=self.t;self.full_at_g=self.lvl
        return True
    def open_pack(self,style):
        rule=self.c.cards[style]
        if not self.w.spend('cards',rule['price']):return False
        rng=self.market_rng;N=self.c.card_rules['cards_per_pack'];R=range(1,1+len(rule['weights']))
        stars=rng.choices(R,weights=rule['weights'],k=N)
        if max(stars)==1:stars[rng.randrange(N)]=self.c.card_rules['floor_star']
        if self.pity[style]+1>=rule['pity'] and 5 not in stars:stars[rng.randrange(N)]=5
        self.pity[style]=0 if 5 in stars else self.pity[style]+1
        ratio=self.c.card_rules['first_copy'];pg=self.c.card_rules['page_size']
        for actor,s in zip(rng.sample(range(self.c.pool),N),stars):
            cell=(actor,s);base=int(rule['pay'][s-1]);fresh=cell not in self.card;self.dups+=not fresh
            self.card.add(cell);credit=(base*ratio[0]+ratio[1]-1)//ratio[1] if fresh else base;self.w.credit('cards',credit)
            page=(actor//pg,s)
            if fresh and page not in self.pages and all((i,s) in self.card for i in range(page[0]*pg,min((page[0]+1)*pg,self.c.pool))):
                self.w.credit('cards',int(self.c.ec['card_page_per_star'])*s);self.pages.add(page)
        self.card_packs+=1;self.last_pack=self.t;return True
    def shopping(self):
        # Shopping time is part of planned active overhead; do not count refunds as income available to spend again indefinitely.
        if self.lvl>=3 and self.tiers['roots']==0 and 'roots' in self.c.tal:
            self.one_talent('roots',int(self.c.tal['roots']['costs'][0]))
        earned=self.w.opening+sum(self.w.inc[k] for k in ('campaign','chapter','outpost','treasure','special','failure','yard','arcade','pet'))-self.w.out['arcade']
        budget=max(0,earned)
        # Food is isolated: no permanent-gold purchase of deployment/evolution.
        if self.lvl>=3:
            opts=self.talent_opts()
            opts.sort(key=lambda it:(it[0] not in self.c.core,self.tiers[it[0]]>0,it[1]))
            if opts:
                for k,pr in opts[:3]:
                    if self.w.out['talents']+pr<=budget*self.p['talent_budget'] and self.one_talent(k,pr):break
        if self.costumes and self.t-self.last_shop>=7.:
            ck=(self.lvl,len(self.skus),self.talent_generation)
            if ck not in self.eligible_cache:self.eligible_cache={ck:next((r for r in self.costumes if self.allowed(r) and r['id'] not in self.skus),None)}
            chosen=self.eligible_cache[ck]
            if chosen:
                # Keep saving for the favourite rather than substituting every cheap item for it.
                row=chosen;pr,reb=self.costs(row)
                if self.affordable_fave_at is None and row['id']==self.first_choice and pr<=self.w.balance:self.affordable_fave_at=self.t
                if pr<=self.w.balance and (self.w.out['shop']+pr<=budget*self.p['skin_budget'] or (self.pid=='C' and not self.skus and (self.lvl>=3 or self.plan['starter_rebate']==0))):
                    self.w.spend('shop',pr);self.skus.add(row['id']);self.purchased_rebate|=reb;self.last_shop=self.t
                    if self.first_outfit_at is None and self.is_cosmetic(row):self.first_outfit_at=self.t
        if self.plots<self.p['target_plots'] and self.plots<=len(self.c.plot_prices):
            pr=int(self.c.plot_prices[self.plots-1])
            if self.w.out['yard']+pr<=budget*self.p['other_budget']*.73 and self.w.spend('yard',pr):
                self.plots+=1
        if self.pid in ('F','E','B','C') and self.p['yard_share']>0:
            opts=self.talent_opts('garden')
            opts.sort(key=lambda it:(it[0]!='caretaker',it[1]))
            for k,pr in opts[:2]:
                if self.w.out['yard']+pr<=budget*self.p['other_budget']*.73 and self.one_talent(k,pr):break
        if self.p['packs_per_hour']>0 and self.t-self.last_pack>=60/self.p['packs_per_hour'] and self.card_packs<1+self.t/60*self.p['packs_per_hour']:
            style='normal' if self.pid!='C' or len(self.card)<45 else 'premium' if len(self.card)<60 else 'deluxe'
            price=self.c.cards[style]['price']
            if self.w.out['cards']-self.w.inc['cards']+price<=budget*self.p['other_budget']*(.85 if self.pid in ('C','D') else .33):self.open_pack(style)
        self.w.retry_pending();self.w.valid()
    def campaign_choice(self):
        if self.lvl<3:return self.lvl+1
        if self.lvl==300 or self.r.random()<self.p['replay_probability']:
            # Select an old level, not a new seed; intended attempts at missed treasures have no repeat claim.
            return self.r.randint(max(1,self.lvl-25),self.lvl)
        return self.lvl+1
    def campaign_settle(self,L,won,rng=None,tx=None):
        if tx is None:tx=self.attempts+1
        if tx in self.txids:return
        self.txids.add(tx)
        rng=rng or self.r;r=self.c.levels[L-1];self.attempts+=1
        if not won:
            self.fails+=1;self.w.credit('failure',int(r['fail_gold']),True);return
        self.wins+=1;once=L not in self.first
        self.w.credit('campaign',halfup(float(r['first_gold'] if once else r['repeat_gold'])*self.plan.get('campaign_factor',1)),True)
        if once:
            self.first.add(L);self.lvl=max(self.lvl,L)
            if r['chapter_gold'] and L not in self.chap:self.chap.add(L);self.w.credit('chapter',int(r['chapter_gold']),True)
            if r['special_gold'] and L not in self.special:self.special.add(L);self.w.credit('special',int(r['special_gold']),True)
        else:self.replays+=1
        if r['outpost_gold'] and L not in self.outposts and rng.random()<self.p['outpost_probability']:
            self.outposts.add(L);self.w.credit('outpost',int(r['outpost_gold']),True)
        for token in r['treasures']:
            key=(L,token['id'])
            if key not in self.treasures and rng.random()<self.p['treasure_probability']:
                self.treasures.add(key);self.w.credit('treasure',halfup(token['coins']*self.plan.get('treasure_factor',1)),True)
        if L==300 and self.cleared_at is None:self.cleared_at=self.t
        if self.plan['memento'] and (self.lvl>=30 and self.skus):self.memos.add(r['region'])

