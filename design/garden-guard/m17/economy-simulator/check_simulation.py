"""Contract + recorded evidence for M17. Run: python -B -X utf8 check_simulation.py"""
import copy, csv, hashlib, json, pathlib, sys, collections
from run import A, BASE, DATA, Catalog, Ledger, Player, garden, trace, arcade, quant, snap, writejson, hashfile
c=Catalog(); checks=[]
def check(k,v):
    checks.append(k);assert v,k
def player(pid='B',plan='0',seed=541):
    return Player(c,pid,dict(A['personas'][pid]),dict(A['plans'][plan]),seed)
def test():
    check('identity:300-levels',len(c.levels)==300);check('identity:118 finite SKUs',len(c.shop)==118 and sum(i['price'] for i in c.shop)==1147500)
    check('identity:98+24 battle ranks',len(c.battle)==50 and c.ranks==122)
    check('current node caps and mono ramps',all(len(r['gates'])==len(r['costs']) and all(b>=a for a,b in zip(r['gates'],r['gates'][1:])) for r in c.tal.values()))
    p=player();w=p.w;check('opening/G001',w.balance==6000 and p.lvl==0)
    check('payment never negative',not w.spend('shop',6001) and w.balance==6000);w.valid()
    for i,v in enumerate((0,3,6,9,16,1000,10**12)):
        b=Ledger(10,20);b.credit('x',v,True);check('pending cap '+str(i),b.balance==min(20,10+v) and b.pending['x']==max(0,v-10))
        b.spend('shop',5);b.retry_pending();b.valid();check('retry pending cap '+str(i),b.balance<=20)
    check('prereq reject watch without roots','watch' not in dict(p.talent_opts()))
    p.lvl=3;p.one_talent('roots',1500);check('roots unlocks watch','watch' in dict(p.talent_opts()))
    check('shop alternative locked',not p.allowed(next(r for r in c.shop if r['id']=='paper_bow')))
    p.tiers['paper']=1;check('shop alternative via talent',p.allowed(next(r for r in c.shop if r['id']=='paper_bow')))
    q=player();q.p['treasure_probability']=q.p['outpost_probability']=1
    i=next(row['level'] for row in c.levels if row['treasures'] and row['outpost_gold'])
    row=c.levels[i-1];q.campaign_settle(i,False,tx='fail');check('loss no box no outpost',q.w.balance==6000 and not q.treasures and not q.outposts)
    q.campaign_settle(i,True,tx='win');v=q.w.balance;keys=set(q.treasures)
    check('source first win formula',v==6000+row['first_gold']+row['chapter_gold']+row['outpost_gold']+row['treasure_gold']+row['special_gold'])
    q.campaign_settle(i,True,tx='win');check('same transaction idempotent',q.w.balance==v)
    q.campaign_settle(i,True,tx='rep');check('distinct replay only repeat payout',q.w.balance==v+row['repeat_gold'] and keys==q.treasures and q.w.inc['outpost']==row['outpost_gold'])
    q=player();q.p['treasure_probability']=0;q.campaign_settle(i,True);q.p['treasure_probability']=1;q.campaign_settle(i,True)
    check('missed fixed box collect on replay',q.w.inc['treasure']==row['treasure_gold'] and len(q.treasures)==len(row['treasures']))
    q=player();q.p['treasure_probability']=q.p['outpost_probability']=1
    for j in range(1,301):q.campaign_settle(j,True)
    check('all 300 first max',q.w.balance==6000+1957141);q.w.valid()
    q=player('F');garden(q,0,True);check('initial crop one only',q.w.inc['yard']==160);garden(q,0,True);check('immediate revisit no new harvest',q.w.inc['yard']==160);garden(q,24*60*7,False)
    check('idle without caretaker no deposits',q.w.inc['yard']==160);garden(q,0,True);check('no caretaker caps ripe stock',q.w.inc['yard']==160+210)
    q=player('B','B');row=c.free;check('starter no G3 credit',q.costs(row)==(3570,False));q.lvl=3;check('starter capped/no cash',q.costs(row)==(0,True));q.purchased_rebate=True;check('no second voucher',q.costs(row)==(3570,False))
    for pid in A['personas']:
        ps=A['personas'][pid];check('time shares '+pid,abs(sum(ps[k+'_share'] for k in ('campaign','arcade','yard','other'))-1)<1e-8 and ps['background_minutes']+ps['day_minutes']<=1440)
    a,s=trace(c,'B',A['personas']['B'],A['plans']['B'],813,10,900)
    aa,ss=trace(c,'B',A['personas']['B'],A['plans']['B'],813,10,900)
    bb,sb=trace(c,'B',A['personas']['B'],A['plans']['C'],813,10,900)
    check('reproducible seed/all fields',a==aa and s==ss)
    check('noncash C identical in economic ledger',s==sb and all(all(v==bb[n][k] for k,v in r.items() if k!='region_mementos') for n,r in a.items()))
    for n,x in a.items():
        check('wallet identity '+n,x['balance']==6000+x['income']-x['spend'])
        check('non-overlapping active clock '+n,abs(x['hours']-sum(x['clock_'+k] for k in ('campaign','arcade','yard','other')))<.0004)
    if (DATA/'simulation.json').is_file():
        sim=json.loads((DATA/'simulation.json').read_text('utf-8'));rows=sim['rows'];co=sim['cohorts']
        check('28 complete cohorts;2100 snapshots',len(co)==28 and len(rows)==2100)
        check('48 observations every node',all(r['samples']==48 for r in rows))
        for fname,digest in sim['meta']['identity'].items():
            path=DATA/fname
            if not path.exists():path=pathlib.Path(__file__).with_name(fname)
            check('input checksum '+fname,hashfile(path)==digest)
        by={(r['plan'],r['persona'],r['node'],r['q']):r for r in rows}
        for p in A['personas']:
            for n in ('h0','h10m','h100','d30','g300','post'):
                trio=[by['0',p,n,q] for q in ('p10','p50','p90')]
                check('ordered marginal quantiles '+p+'/'+n,all(trio[0][k]<=trio[1][k]<=trio[2][k] for k in ('balance','income','spend','level','collection_pct')))
    writejson(BASE/'evidence'/'simulator-validation.json',{'schema':'m17.sim-tests/1','outcome':'pass','assertions':len(checks),'checks':checks,'source':'Python offline; not Godot, slots, published artifacts or player telemetry','simulation_sha256':hashfile(DATA/'simulation.json') if (DATA/'simulation.json').exists() else None})
    print(len(checks),'passed')
if __name__=='__main__':test()
