"""Propose tested, static encounters (never rubber band to the current player).
Two real normal reference deployments identify roads that a slower or split assault could
pressure; low-risk landmarks, contracts, known specials, recoveries and unverified data are left alone.
No HP modifier, new elite, extra body, rerouted foe, wave or payout change."""
from pathlib import Path
from math import hypot,dist
from collections import Counter
from statistics import median
import argparse
from calibrate_s7_campaign_ease import *
from observed_s7_campaign_peaks import match
def exposure(z,line,w,ln):
    path=z['recipe']['variants'][0]['paths'][ln]; pads=z['recipe']['pad_cells']
    total=sum(dist(a,b)for a,b in zip(path,path[1:])); traveled=0; points=[]
    for a,b in zip(path,path[1:]):
        span=dist(a,b);ct=max(1,round(span*3))
        for i in range(ct):
            f=(traveled+span*i/ct)/max(total,.001)
            if .025<=f<=.70:points.append((f,(a[0]+(b[0]-a[0])*i/ct,a[1]+(b[1]-a[1])*i/ct)))
        traveled+=span
    # Area shared with non-blockers and the length of the exposed approach are predictors
    # only; Godot is required to decide if a legal cast actually lands or matters.
    def coverage(v):
        f,pt=v;actors=[(actor,p)for actor,p in line if dist(pt,pads[p])*56<=196]
        return min(3,.9*sum(a!='bigmouth'for a,p in actors)+.55*sum(a=='healer'for a,p in actors)+.2*sum(a=='bigmouth'for a,p in actors))*(1.2-f)
    return sum(map(coverage,points))/max(1,len(points))
def recipe(d,tg,observed,k):
    entry,z,raw=d[k];n=int(k[1:]); mode=z['goal'];t=tg[k];o=observed[k]
    if ('C_ease'not in o or 'A_ease'not in o or o['C_wins']<2 or o['A_wins']<1 or
        o['C_ease']<t['normal_target']+.85 or t['role'] not in ('peak','normal') or
        n<95 or k in {'G100','G101','G190','G270','G276','G292'} or len(z['recipe']['variants'])!=1 or
        mode not in ('survive','dual')or any(z.get(x) for x in ('intro_course','sluice_revision','auto_sluice','counterraid','frontline_outpost'))or
        (z.get('mechanics')or{}).get('boss') or set((z.get('mechanics')or{}).get('rules',[]))-{'market_crates','quick_convoy'}):return
    R=id_rows(OUT/BASELINE,k);cr=[R['C',s]for s in ('0','1')]; major=t['role']=='peak' or o['C_ease']>9.6
    if any(r.get('outpost') for r in cr):return
    opts=[];paths=z['recipe']['variants'][0]['paths'];wr=z['waves']
    for wi,w in enumerate(wr):
        if w['wave']!=wi+1 or wi>=len(cr[0]['waves']) or wi>=len(cr[1]['waves']):continue
        s=w['spawns'];lanes=sorted({q['lane']for q in s});cs=[r['waves'][wi] for r in cr]
        if min(c['peak_progress']for c in cs)>.88 or sum(c['deaths']for c in cs)>1:continue
        for lane in lanes:
            if lane>=len(paths):continue
            aa=[q for q in s if q['lane']==lane and not any(q.get(x) for x in ('elite','boss','ambush_progress','cart_hunter','counterraid_group'))]
            if len(aa)<2 or any(q['enemy']=='chestnut_slinger'for q in aa):continue
            ball=next((q for q in aa if q['enemy']=='shell_thrower'),None);easy={'slime','armadillo','shell_slime','roller'}
            if not ball:
                ball=next((q for q in aa[1:]if q['enemy']in easy and q['at_tick']>=20),None)
            if not ball:continue
            front=next((q for q in aa if q['enemy']in easy and q['at_tick']<ball['at_tick']),None)
            if not front:continue
            ex=min(exposure(z,c['lineup'],wi,lane) for c in cs)
            if ex<.35:continue
            op=len({q['lane'] for q in s if q['enemy']=='burrow_mole'and q['lane']!=lane})
            slack=1-median(c['peak_progress'] for c in cs); lineup=median(len(c['lineup'])for c in cs)
            val=ex+.35*op+.4*slack+.1*min(3,lineup-3)-.03*wi + .12*('throw_damage'in ball)
            opts.append((val,wi,lane,front,ball,aa,ex))
    if not opts:return
    _,i,l,f,b,aa,e=max(opts,key=lambda v:v[0]);wave=i+1;s=wr[i]['spawns'];used={q['at_tick'] for q in s if q['lane']==l and q is not b}
    family=('screen','route_split','armored')[((n//5)+(n//13))%3]
    lead={'screen':'shell_slime','route_split':'roller','armored':'armadillo'}[family]
    # The tougher option has a readable armored-pod flag, not a universal enemy buff.
    dmg=(17 if n<185 else 21)+(2 if major else 0)
    armor={'screen':10,'route_split':8,'armored':32 if n>=150 else 18}[family]
    gap=28 if family=='screen'else 20
    beat=min(b['at_tick'],max(f['at_tick']+gap,b['at_tick']-85))
    while beat<b['at_tick'] and beat in used:beat+=1
    edits=[]
    if lead!=f['enemy']:edits.append((wave,f['at_tick'],l,f['enemy'],dict(enemy=lead)))
    x=dict(throw_damage=dmg,throw_armor=armor)
    if b['enemy']!='shell_thrower':x['enemy']='shell_thrower'
    if beat!=b['at_tick']:x['at_tick']=beat
    edits.append((wave,b['at_tick'],l,b['enemy'],x))
    support=next((q for q in aa if q['enemy']=='slime'and q['at_tick']>b['at_tick']),None)
    if support and major:
        x={'enemy':'wind_hare' if family=='screen' else 'chestnut_slinger' if family=='armored' and n>=200 else 'roller'}
        edits.append((wave,support['at_tick'],l,'slime',x))
    spec=dict(id=k,base_sha=dig(raw),mode='press',slots=edits)
    return spec,dict(family=family,wave=wave,lane=l,exposure=round(e,3),change='one authored wave only; real spawns / no added bodies / existing ranged UI / no health or income change')
def main():
    p=argparse.ArgumentParser();p.add_argument('--output',required=True);p.add_argument('--start',type=int,default=101);p.add_argument('--end',type=int,default=300);p.add_argument('--limit',type=int,default=14);p.add_argument('--exclude',default='');a=p.parse_args(); db=directory();tg={t['id']:t for t in static_rows(db,roles(db))};obs={k:annotate(t,id_rows(OUT/BASELINE,k))for k,t in tg.items()};nat=match(list(obs.values()))
    protected={x['recovery']for x in nat.values()if x.get('recovery')};ex=set(a.exclude.split(','));rs=[]
    for k,t in tg.items():
        n=int(k[1:])
        if not a.start<=n<=a.end or k in ex or k in protected:continue
        v=recipe(db,tg,obs,k)
        if v:
            spec,note=v; wild=obs[k]['C_ease']-t['normal_target']
            rs.append((wild+.42*(t['role']=='peak'),k,spec,note))
    chosen=[];rules={};out=tag(a.output)
    for _,k,s,note in sorted(rs,key=lambda q:(-q[0],q[1])):
        if len(chosen)>=a.limit:break
        # Leave visible relief and do not carpet every easy-looking lane with the same tactic.
        if any(abs(int(k[1:])-int(e['id'][1:]))<3 for e in chosen):continue
        chosen.append(s);rules[k]=note
    exclusive(out/'focused.json',canonical(chosen));exclusive(out/'design.json',canonical(rules))
    print('ready',len(chosen),','.join(r['id']for r in chosen))
if __name__=='__main__':main()
