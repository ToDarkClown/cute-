"""Reviewed redistribution of ordinary, already-introduced escorts between existing waves; no extra enemies."""
from copy import deepcopy
from collections import Counter
from probe_s7_campaign_cadence import WEIGHT
def apply(base,stage,spec,first,changes):
    moves=spec.get('transfers',[]);difference=0
    if not moves:return 0
    n=int(base['id'][1:]);m=base.get('mechanics')or{}
    assert n>=61 and base['goal'] in ('survive','dual') and not any(base.get(k) for k in ('sluice_revision','counterraid','frontline_outpost','intro_course'))
    follow=spec.get('g263_second_line',False)
    if follow:
        assert base['id']=='G263' and m.get('rules')==['quick_convoy'] and 1<=len(moves)<=2 and not spec.get('add_slots')
        # The staged source loses its healer at tick178, second damage dealer at 306, in both nominal profiles.
        assert all(x[0]==3 and x[4]==2 and x[6]==0 and x[3] in ('wind_hare','roller') and not x[7] and 146<=x[5]<=226 for x in moves)
    else:assert set(m.get('rules',[]))<={'market_crates'}
    assert not any(m.get(k)for k in ('boss','escort'))
    matched=spec.get('independent_fronts',False)
    if matched:
        # Narrow branch-play experiment: same enemies and total wallets/rounds; no stat override.
        assert base['id'] in ('G214','G220') and 3<=len(moves)<=4 and not spec.get('slots') and not spec.get('add_slots')
        assert {x[4]for x in moves}=={2} and all(not x[-1]for x in moves)
        assert len(set(x[6]for x in moves))==2 and max(Counter(x[6]for x in moves).values())<=2
        assert max(Counter(x[0]for x in moves).values())<=2
    else:
        assert len(moves)<=4 and not spec.get('add_slots') and max(Counter(x[0]for x in moves).values())<=2 and max(Counter(x[4]for x in moves).values())<=2
    for src,t,lane,kind,dst,tick,road,extra in moves:
        assert 1<=dst<src<=len(base['waves']) and first[kind]<n and first[extra.get('enemy',kind)]<n
        assert set(extra)<={'enemy','elite','throw_damage','throw_armor'}
        out,into=stage['waves'][src-1],stage['waves'][dst-1];wo,wi=base['waves'][src-1],base['waves'][dst-1]
        found=[s for s in out['spawns'] if(s['at_tick'],s['lane'],s['enemy'])==(t,lane,kind)];assert len(found)==1
        old=found[0];assert set(old)<={'at_tick','lane','enemy','elite','throw_damage','throw_armor'}
        assert len(out['spawns'])>=5 and sum(s['lane']==lane for s in out['spawns'])>=2
        assert road in {s['lane']for s in wi['spawns']} and min(s['at_tick'] for s in wi['spawns'])<=tick<=max(s['at_tick']for s in wi['spawns'])+(100 if follow else 0)
        assert all(abs(s['at_tick']-tick)>=14 for s in into['spawns']if s['lane']==road)
        new=deepcopy(old);new.update(extra);new['at_tick']=tick;new['lane']=road
        if kind=='shell_thrower':assert new['enemy']=='shell_thrower'
        if 'throw_damage'in new:assert new['enemy']=='shell_thrower' and 5<=new['throw_damage']<=15
        if 'throw_armor'in new:assert new['enemy']=='shell_thrower' and 0<=new['throw_armor']<=8
        cost=lambda s:WEIGHT[s['enemy']]*(1.6 if s.get('elite')else 1)
        take,give=cost(old),cost(new);out['spawns'].remove(old);into['spawns'].append(new)
        for w,delta in ((out,-take),(into,give)):
            i=w['wave']-1
            if 'resolved_threat'in w:w['resolved_threat']=round(w['resolved_threat']+delta,3)
            stage['threat_budget'][i]=round(stage['threat_budget'][i]+delta,3)
        changes.append(dict(kind='cohort_transfer',from_wave=src,wave=dst,old=deepcopy(old),new=new))
        difference+=give-take
    return difference
