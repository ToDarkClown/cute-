"""Run from any directory: python -B -X utf8 run.py [--replicates 48] [--inputs-only]."""
import argparse, collections, csv, hashlib, itertools, json, math, pathlib, statistics, sys, time
from engine import BASE,DATA,Catalog,Ledger,Player,clamp,codeid,halfup,load,pct,quant,random,sint
A=load(pathlib.Path(__file__).with_name('assumptions.json'))
MINS={'h0':0,'h10m':10,'h30m':30,'h1':60,'h3':180,'h5':300,'h10':600,'h20':1200,'h30':1800,'h50':3000,'h100':6000}
DAYS=(1,3,7,14,30)
LEVELS=(10,30,50,100,150,200,250,300)
INC=['campaign','chapter','treasure','outpost','special','failure','arcade','yard','pet','cards']
EXP=['talents','shop','cards','arcade','yard']
def writejson(p,obj):p.write_text(json.dumps(obj,ensure_ascii=False,separators=(',',':'),allow_nan=False)+'\n','utf-8')
def writecsv(p,rows):
    with p.open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.DictWriter(f, list(dict.fromkeys(k for r in rows for k in r)));w.writeheader();w.writerows(rows)
def hashfile(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def garden(pl,m,manual):
    # Units are per bed. A harvest is credited only on manual collection or an eligible caretaker action.
    if not hasattr(pl,'beds'):pl.beds=[{'clock':0.,'stock':1,'credit':0.,'on':False}]
    while len(pl.beds)<pl.plots:pl.beds.append({'clock':0.,'stock':0,'credit':0.,'on':False})
    caretaker=pl.tiers['caretaker']; reserve=1+pl.tiers['storage']
    nominal=240 if pl.pid in ('F','E') else 180
    price=halfup((int(pl.c.crops[str(nominal)])+10*pl.tiers['cultivation'])*pl.plan.get('yard_factor',1));period=(nominal-6*pl.tiers['irrigation'])/60.
    for b in pl.beds:
        if manual and b['stock']:
            amount=b['stock']*(int(pl.c.crops['180']) if pl.naturopathy==0 else price)
            pl.w.credit('yard',amount);pl.naturopathy+=b['stock'];b['stock']=0;b['clock']=0.
        if caretaker and not b['on']:b['on']=True;b['credit']=1
        remaining=m
        # A long background session is processed to the next real harvest/credit, not as infinite offline accrual.
        while remaining>1e-7:
            if b['stock']>=reserve and not b['on']:break
            if b['on'] and b['stock'] and b['credit']+1e-7>=b['stock']:
                n=b['stock'];pl.w.credit('yard',price*n);pl.auto_harvests+=n; b['credit']-=n;b['stock']=0;b['clock']=0
            elif b['stock']>=reserve:
                if not caretaker:break
                dt=min(remaining,max(1e-7,(b['stock']-b['credit'])*60/(2*caretaker)))
                b['credit']=min(4+2*caretaker,b['credit']+2*caretaker*dt/60);remaining-=dt
            else:
                dt=min(remaining,period-b['clock'])
                if b['on']:b['credit']=min(4+2*caretaker,b['credit']+2*caretaker*dt/60)
                b['clock']+=dt;remaining-=dt
                if b['clock']+1e-8>=period:b['stock']+=1;b['clock']=0.
        # A check-in can claim at most the actual stock, never proportional to days offline.
    if manual and m>0:
        for b in pl.beds:
            if b['stock']:pl.w.credit('yard',price*b['stock']);pl.naturopathy+=b['stock'];b['stock']=0;b['clock']=0.
def arcade(pl,mins):
    c=pl.c; rng=pl.arc_rng
    # Skill cohort rate, NOT maximum scoring: rows derive from authored rules and the specialist cohort assumptions.
    if pl.pid=='E':row=max(c.skill,key=lambda x:x['net_per_hour_p50']);u0=.70
    else:row=rng.choice(c.skill);u0={'A':.5,'B':.5,'C':.47,'D':.67,'F':.35,'G':.20}.get(pl.pid,.5)
    if pl.pid in ('D','E') and rng.random() < (.35 if pl.pid=='D' else .12):
        # Virtual entertainment only; same low fixed ticket, neutral choice, no optimizing stakes.
        import bisect
        cab=rng.choice(['slots','fruit']);ticket=100;n=int(mins*60//8)
        for _ in range(n):
            if not pl.w.spend('arcade',ticket):break
            if cab=='slots':
                idx=bisect.bisect_right(c.reel_counts,rng.randrange(c.reel_counts[-1]))
                pay=ticket*c.reels['payout_numerators'][idx]//c.reels['payout_denominator']
            else:
                if pl.cab_sampler is None:pl.cab_sampler=c.sampler_class(c.fruit_audit,rng.randrange);pl.jackpot=c.jackpot_seed
                samp=pl.cab_sampler; _,base,events,nxt=samp.round(pl.jackpot);bets=[ticket]+[0]*7
                pay=samp.gross([base],1,bets) if base is not None else 0
                pay+=sum(pl.jackpot if k=='jackpot' else samp.gross(path,fac,bets) for k,path,fac in events);pl.jackpot=nxt
            pl.w.credit('arcade',int(pay));pl.cabinet_rounds+=1
        return
    u=clamp(u0+(.5-pl.ability)*.25+rng.uniform(-.23,.23),.10,.90)
    profile='novice' if pl.pid in ('F','G') else 'expert' if pl.pid=='E' else 'ordinary'
    a,b,d=[float(row['profiles'][profile][k]) for k in ('p10','p50','p90')]
    rate=(a+(b-a)*(u-.10)/.40) if u<=.50 else (b+(d-b)*(u-.50)/.4)
    net=halfup(rate*mins/60*pl.plan.get('arcade_skill_factor',1))
    if net<0:pl.w.spend('arcade',min(pl.w.balance,-net))
    else:pl.w.credit('arcade',net)
def available_info(pl):
    eligible=[r for r in pl.costumes if r['id'] not in pl.skus and pl.allowed(r)]
    opts=pl.talent_opts(); opts.sort(key=lambda it:(it[0] not in pl.c.core,pl.tiers[it[0]]>0,it[1]))
    affordable=sum(pl.costs(r)[0]<=pl.w.balance for r in eligible)
    targets=[]
    if eligible:
        row=eligible[0];targets.append(('外观：'+row['name'],pl.costs(row)[0]))
    if opts:
        k,v=opts[0];targets.append(('天赋：'+pl.c.tal[k]['name'],v))
    if pl.pid not in ('C','F') and len(targets)>1:targets.reverse()
    if not targets and pl.plots<pl.p['target_plots']:targets=[('小院：下一块田',int(pl.c.plot_prices[pl.plots-1]))]
    return affordable,*(targets[0] if targets else ('没有未购的当前目标',0))
def snap(pl):
    c=pl.c;w=pl.w;aff,target,price=available_info(pl);avg=(sum(w.inc.values())-w.inc['cards']+min(0,w.inc['cards']-w.out['cards'])-w.out['arcade'])/max(1,pl.t)
    target_min=None if price>w.balance and avg<=0 else round(max(0,price-w.balance)/max(.001,avg),1)
    st=pl.tiers;out={ 'hours':round(pl.t/60,4),'calendar_days':round(pl.days+pl.daily/pl.p['day_minutes'],3),'day':pl.days+1,'background_hours':round(pl.bg/60,3),'level':pl.lvl,'wins':pl.wins,'failed_attempts':pl.fails,
      'replays':pl.replays,'talent_ranks':sum(st[k] for k in c.battle),'mature_core_ranks':sum(st[k] for k in c.core),'claimed_boxes':len(pl.treasures),'surviving_outposts':len(pl.outposts),'rebate_used':int(pl.purchased_rebate),'cabinet_rounds':pl.cabinet_rounds,'income':sum(w.inc.values()),'spend':sum(w.out.values()),'balance':w.balance,'pending':sum(w.pending.values()),
      'net_card_cost':w.out['cards']-w.inc['cards'],'shop_ref_display_total':sum(int(r['price']) for r in c.shop if r['id'] in pl.skus),
      'talent_pct':pct(sum(st[k] for k in c.battle),c.ranks),'core_pct':pct(sum(st[k] for k in c.core),c.core_ranks),'sku_count':len(pl.skus),
      'collection_pct':pct(len(pl.skus)+len(pl.card),len(c.shop)+c.pool*5),'card_unique':len(pl.card),'card_open':pl.card_packs,'card_dup':pl.dups,
      'yard_level':pl.plots,'yard_build_ranks':sum(st[k] for k,v in c.tal.items() if v['category']=='garden'),
      'affordable_count':aff,'next_goal':target,'next_goal_cost':price,'next_minutes':target_min,'region_mementos':len(pl.memos),
      'bottleneck':int(price>w.balance),'surplus':int(pl.t>=600 and w.balance>=max(100000,5*price)),
      'asset_at_cost':w.balance+w.out['shop']+w.out['talents']+w.out['yard'],
      'core1_hours':round(pl.core1_at/60,3) if pl.core1_at is not None else None,
      'core_hours':round(pl.core_at/60,3) if pl.core_at is not None else None,
      'full_talent_hours':round(pl.full_at/60,3) if pl.full_at is not None else None,
      'first_outfit_hours':round(pl.first_outfit_at/60,3) if pl.first_outfit_at is not None else None,
      'clock_campaign':round(pl.mode_minutes['campaign']/60,4),'clock_yard':round(pl.mode_minutes['yard']/60,4),
      'clock_arcade':round(pl.mode_minutes['arcade']/60,4),'clock_other':round(pl.mode_minutes['other']/60,4)}
    out.update({'income_'+k:w.inc[k] for k in INC});out.update({'spend_'+k:w.out[k] for k in EXP})
    for k in INC:out['share_'+k]=pct(w.inc[k],sum(w.inc.values()))
    w.valid();return out
def trace(c,pid,p,plan,seed,post_hours,max_hours):
    pl=Player(c,pid,p,plan,seed);pl.ability=pl.r.random()
    output={};output['h0']=snap(pl)
    times=sorted((t,k) for k,t in MINS.items() if t)
    times_idx=0;D=float(p['day_minutes']);limit=max_hours*60;thresholds=set(LEVELS)
    # Draw one stable skill trait + modest volume variation, not a human success estimate or bot win rate.
    fp=clamp(p['failure_probability']*(.68+.64*pl.ability),0,.85)
    while pl.t<limit and (pl.cleared_at is None or pl.t<pl.cleared_at+post_hours*60 or times_idx<len(times) or pl.days<30):
        # Time-allocation deficit scheduling keeps the stated active shares over sustained play.
        shares={k:p[k+'_share'] for k in ('campaign','arcade','yard','other')};mode=max(shares,key=lambda k:(pl.t+7)*shares[k]-pl.mode_minutes[k])
        L=None
        if mode=='campaign':
            L=pl.campaign_choice();row=c.levels[L-1]
            prob=clamp(fp*(.7+.6*(L/300))*(1.3 if L%10==0 else 1),.005,.85)
            won=pl.r.random()>=prob;duration=float(row['minutes_'+p['speed']])*(1+p['hesitation'])*pl.r.uniform(.86,1.16)*(1 if won else pl.r.uniform(.45,.85))
            duration=max(.12,duration)+(.15*len(row['treasures'])*p['treasure_probability'] if L not in pl.first else .05*len(row['treasures']))
        elif mode=='arcade':duration=5.0 if pid=='F' else 10.0
        elif mode=='yard':duration=2.0 if pid in ('E','F') else 3.0
        else:duration=3.0 if pid=='F' else 5.0
        end=pl.t+duration
        while pl.t<end-1e-7:
            tm=times[times_idx][0] if times_idx<len(times) else math.inf
            dt=max(0,min(end-pl.t,D-pl.daily,tm-pl.t))
            if dt>0:
                pl.t+=dt;pl.daily+=dt;pl.mode_minutes[mode]+=dt
                # No growth in combat, typing or arcade; garden time counts once during an actual yard visit.
                if mode=='yard':garden(pl,dt,False)
            at_end=abs(end-pl.t)<1e-6
            if at_end:
                if mode=='campaign':pl.campaign_settle(L,won)
                elif mode=='arcade':arcade(pl,duration)
                elif mode=='yard':garden(pl,0,True)
                if mode=='campaign' or pl.t-pl.last_shop_check>=8:
                    pl.shopping();pl.last_shop_check=pl.t
                if mode=='campaign' and won and L in thresholds and L==pl.lvl:
                    output['g'+str(L)]=snap(pl);thresholds.remove(L)
            if times_idx<len(times) and abs(pl.t-times[times_idx][0])<1e-6:
                output[times[times_idx][1]]=snap(pl);times_idx+=1
            if pl.daily>=D-1e-7:
                # Only F elects to keep the game in pet mode, after—not during—the active block.
                if p['background_minutes']:
                    garden(pl,p['background_minutes'],False);pl.bg+=p['background_minutes']
                if pl.days+1 in DAYS:output['d'+str(pl.days+1)]=snap(pl)
                pl.days+=1;pl.daily=0.
            if pl.cleared_at is not None and 'g300' in output and pl.t>=pl.cleared_at+post_hours*60 and 'post' not in output:output['post']=snap(pl)
            if at_end:break
        if pl.cleared_at is not None and 'post' not in output and pl.t>=pl.cleared_at+post_hours*60:output['post']=snap(pl)
    pl.w.valid()
    return output,{'core1_hours':None if pl.core1_at is None else pl.core1_at/60,'core_hours':None if pl.core_at is None else pl.core_at/60,
      'core_gate':pl.core_at_g,'full_talent_hours':None if pl.full_at is None else pl.full_at/60,'full_gate':pl.full_at_g,
      'first_outfit_hours':None if pl.first_outfit_at is None else pl.first_outfit_at/60,
      'first_affordable_wishlist_hours':None if pl.affordable_fave_at is None else pl.affordable_fave_at/60,
      'g300_hours':None if pl.cleared_at is None else pl.cleared_at/60,'horizon_hours':pl.t/60}
def finish(c,A,n,plans=None,personas=None):
    node_rows=[];cohorts=[];start=time.time()
    for plan,pid in itertools.product(plans or A['plans'],personas or A['personas']):
        p=A['personas'][pid]; samples=collections.defaultdict(list); summaries=[]
        for j in range(n):
            nodes,s=trace(c,pid,p,A['plans'][plan],int(A['seed'])+int(j)*10007+ord(pid)*673,A['post_hours'],A['max_active_hours']);summaries.append(s)
            for key,row in nodes.items():samples[key].append(row)
        for node,obs in samples.items():
            for tag,u in [('p10',.1),('p50',.5),('p90',.9)]:
                row={'plan':plan,'persona':pid,'node':node,'q':tag,'samples':len(obs)}
                for k in obs[0]:
                    vals=[x[k] for x in obs if x[k] is not None]
                    if not vals:row[k]=None
                    elif isinstance(vals[0],str):row[k]=collections.Counter(vals).most_common(1)[0][0]
                    else:row[k]=round(quant(vals,u),4)
                node_rows.append(row)
        co={'plan':plan,'persona':pid,'iterations':n}
        for k in summaries[0]:
            vals=[x[k] for x in summaries if x[k] is not None]
            co[k]={'reached':len(vals),**{q:round(quant(vals,u),4) if vals else None for q,u in [('p10',.1),('p50',.5),('p90',.9)]}}
        cohorts.append(co)
        print('complete',plan,pid,n,'seeds',round(time.time()-start,2),'s',flush=True)
    return node_rows,cohorts
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--replicates',type=int,default=A['replicates']);ap.add_argument('--plans',default='');ap.add_argument('--personas',default='');ap.add_argument('--inputs-only',action='store_true');ap.add_argument('--out',default='simulation');ap.add_argument('--seed',type=int);ap.add_argument('--assumptions',type=pathlib.Path);ns=ap.parse_args()
    if ns.assumptions:A=load(ns.assumptions)
    if ns.seed is not None:A['seed']=ns.seed
    assert ns.out.startswith('simulation') and ns.out.replace('-','').replace('_','').isalnum()
    c=Catalog()
    if ns.inputs_only:
        print('current input qualification',len(c.levels),len(c.shop),len(c.tal),len(c.mgames));sys.exit(0)
    assert 0<ns.replicates<=4096
    rows,co=finish(c,A,ns.replicates,list(ns.plans) or None,list(ns.personas) or None)
    manifest={p.name:hashfile(p) for p in [DATA/'campaign.json',DATA/'growth.json',DATA/'modes.json',pathlib.Path(__file__).with_name('engine.py'),pathlib.Path(__file__),ns.assumptions or pathlib.Path(__file__).with_name('assumptions.json')]}
    m={'schema':'m17-economy-sim/2','seed':A['seed'],'replicates_each':ns.replicates,'identity':manifest,'opening':c.opening,'cap':c.cap,'post_hours':A['post_hours'],'time_unit':'active hours; background_hours separately. d1/d3/d7/d14/d30 are calendar days under persona schedule.',
       'percentile':'Marginal sample quantiles for each number; median columns need not add. Raw-trajectory wallet conservation asserted after each event.',
       'surplus':'operational indicator: >=10 active hours AND cash >= max(100,000,5x active wish price); not player dissatisfaction.',
       'core':'seven named nodes all ranks; core1 = first rank of each; all battle = talent & partner ranks, excludes yard buildings.',
       'money':'income excludes initial 6000; card refunds recorded gross with opening costs; assets_at_cost excludes notional resale and consumables; collection denominator=gold-permanent SKUs+75 card cells, NOT all game items.',
       'limits':'counterfactual behavior assumptions; no production config writes or player saves; bank/cabinet quantiles see minigame report; human telemetry not collected.'}
    writejson(DATA/(ns.out+'.json'),{'meta':m,'personas':A['personas'],'plans':A['plans'],'rows':rows,'cohorts':co})
    writecsv(DATA/(ns.out+'.csv'),rows)

