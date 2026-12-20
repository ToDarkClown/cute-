"""Select different opening tactics by road access / actual legal lineups (editor-side only).
Inputs: native map and measured baseline. Output: optional, stage-local regular spawns. Unchanged:
wave count/length, roster limits, economy, geometry, objectives, HP, enemy totals, boss/encounter unlocks.
Never dynamically adapt the game to a player's profile."""
from collections import Counter
from itertools import pairwise
from statistics import median
from math import dist
from calibrate_s7_campaign_ease import *
from focus_s7_campaign_stance import exposure
from synchronize_s7_campaign_encounter import poly
from observed_s7_campaign_peaks import match
import argparse
def plan(db,t,v,k):
    z=db[k][1];n=int(k[1:]);r=id_rows(OUT/BASELINE,k);cr=[r['C',s] for s in ('0','1')];wi=z['waves']
    if n<62 or k in ('G101','G152','G190','G270','G271','G276','G292') or t['role'] in ('recovery','tutorial','introduction')or v.get('C_ease',0)<t['normal_target']+.85 or v.get('C_wins')!=2 or v.get('A_wins',0)<1:return
    if z['goal']not in ('survive','dual','harvest')or any(z.get(field)for field in ('sluice_revision','auto_sluice','counterraid','frontline_outpost','intro_course'))or(z.get('mechanics')or{}).get('boss') or len(z['recipe']['variants'])!=1:return
    if z['initial_food']>=14 or max(b['waves'][0]['deaths'] for b in cr)>1:return
    if any(r.get('outpost')for r in cr) or median(b['guard_hp_lost']for b in cr)>420:return
    primary=lambda q:set(q)<= {'enemy','lane','at_tick','throw_damage','throw_armor'} and q['enemy'] in ('slime','armadillo','shell_slime','roller','wind_hare','shell_thrower')
    lanes=sorted(set(s['lane']for s in wi[0]['spawns']));streams={l:[s for s in wi[0]['spawns']if s['lane']==l and primary(s)]for l in lanes}
    if len(lanes)<2:return
    legal=[l for l in lanes if len(streams[l])>=3]
    if not legal:return
    teams=[b['waves'][0]['lineup'] for b in cr];paths=z['recipe']['variants'][0]['paths'];pads=z['recipe']['pad_cells']
    def exposed(ln,line):
        size,pts=poly(paths[ln]); early=[p for a,p in pts if a<=size*.12]
        return sum(a!='bigmouth' and any(dist(v,pads[p])*56<=196 for v in early) for a,p in line)
    # The second wave is after a harvest/deployment; using only the opening formation
    # missed the G263 healer standing at north gate on W2 in both reference trajectories.
    w2teams=[b['waves'][1]['lineup']for b in cr]
    front={l:min(exposed(l,line) for line in w2teams) for l in lanes}
    def sight(l):return min(exposure(z,line,0,l)for line in teams)
    priority=lambda l:(bool(front[l]),any(x['enemy']=='shell_thrower'for x in streams[l]),sight(l),len(streams[l]))
    l=max(legal,key=priority);other=max([ln for ln in lanes if ln!=l],key=lambda ln:(len(streams[ln]),sight(ln)))
    # Every individual move remains on the same road, same original spawn window.
    ret=[];logs=[];seen={}
    def change(w,s,kind,delay=None,payload=None,elite=False):
        if not primary(s)or (s['enemy']=='shell_thrower' and kind!='shell_thrower'):return
        d={};road=s['lane'];old=s['at_tick']
        if kind!=s['enemy']:d['enemy']=kind
        if elite and not any(q.get('elite')for q in wi[w-1]['spawns']) and not any(x[0]==w and x[4].get('elite')for x in ret):d['elite']=True
        if payload and kind=='shell_thrower':d.update(throw_damage=payload[0],throw_armor=payload[1])
        if delay is not None and old>0:
            t0=max(1,max(old-140,min(delay,old))); used={q['at_tick']for q in wi[w-1]['spawns'] if q['lane']==road and q is not s}|seen.get((w,road),set())
            while t0<old and any(abs(t0-x)<12 for x in used):t0+=1
            if t0!=old:d['at_tick']=t0
        if not d:return
        seen.setdefault((w,road),set()).add(d.get('at_tick',old));ret.append((w,old,road,s['enemy'],d))
    a=streams[l];othera=streams[other];base=a[0]['at_tick']
    # A ranged payload is an existing visible formal parameter, never an invisible level scaling rule.
    dmg=13 if n<105 else 16 if n<155 else 19 if n<205 else 22
    distance=front[l];bwave=wi[1]['spawns'];bs=[s for s in bwave if s['lane']==l and primary(s)]
    gun=next((q for q in bs[1:]if q['enemy']=='shell_thrower'),None)
    if distance>=1 and gun and len(bs)>=3 and base<=80:
        family='pressure the exposed support, then provide a counterable second volley'
        if a[0]['enemy']=='shell_thrower':return
        change(1,a[0],'armadillo',elite=True);change(1,a[1],'wind_hare',base+25)
        change(1,a[2],'burrow_mole',base+48)
        initial=bs[0]['at_tick'];change(2,bs[0],'armadillo',elite=True)
        otherfront=next((u for u in bs[1:]if u is not gun and u['at_tick']<gun['at_tick']),None)
        if otherfront:change(2,otherfront,'wind_hare',initial+25)
        change(2,gun,'shell_thrower',initial+48,(min(29,dmg+4),25 if n>=150 else 12))
        aft=next((q for q in bs if q['enemy']=='slime'and q['at_tick']>=gun['at_tick']+24),None)
        if aft:change(2,aft,'chestnut_slinger',max(initial+95,gun['at_tick']+24))
    elif len(othera)>=2:
        # If the first wave naturally splits, thrower and one distinct flank stealth attacker
        # act on different roads. No healer + armor stall, no new elite, no global HP.
        family='front runner on one road, burrow/ember on the other'
        if a[0]['enemy']=='shell_thrower':return
        change(1,a[0],'roller');nextgun=next((q for q in a[1:]if q['enemy']=='shell_thrower'),a[2])
        runner=next((q for q in a[1:]if q is not nextgun),None)
        if runner:change(1,runner,'wind_hare',base+25)
        change(1,nextgun,'shell_thrower',base+53,(dmg,5 if n<170 else 10))
        start=othera[0]['at_tick']; ix=1 if len(othera)>=3 else 0
        change(1,othera[ix],'burrow_mole',start+31)
        change(1,othera[ix+1],'chestnut_slinger',start+80)
    else:return
    if len(ret)<3:return
    return dict(id=k,base_sha=dig(db[k][2]),mode='press',slots=ret),dict(family=family,road=l,other_road=other,exposed_backliners=distance,changes=len(ret),C=v['C_scores'],A=v['A_scores'])
def main():
    p=argparse.ArgumentParser();p.add_argument('--output',required=True);p.add_argument('--ids',default='');p.add_argument('--min',type=int,default=101);p.add_argument('--max',type=int,default=300);p.add_argument('--limit',type=int,default=10);p.add_argument('--omit',default='');a=p.parse_args()
    db=directory();ts={r['id']:r for r in static_rows(db,roles(db))};observed={k:annotate(t,id_rows(OUT/BASELINE,k))for k,t in ts.items()}; protected={p['recovery']for p in match(list(observed.values())).values()if p.get('recovery')}
    need=set(a.ids.split(','))if a.ids else None; omit=set(a.omit.split(','));possible=[];picked=[];notes={}
    for k,t in ts.items():
        n=int(k[1:]);o=observed[k]
        if k in protected or k in omit or not a.min<=n<=a.max or 'A_ease'not in o or 'C_ease'not in o or (need and k not in need):continue
        z=plan(db,t,o,k)
        if not z:continue
        spec,context=z; possible.append((o['C_ease']-t['normal_target']+.35*(t['role']=='peak'),k,spec,context))
    fam_count=Counter()
    for _,k,s,c in sorted(possible,key=lambda i:(-i[0],i[1])):
        if len(picked)>=a.limit:break
        if any(abs(int(x['id'][1:])-int(k[1:]))<3 for x in picked):continue
        if fam_count[c['family']]>=max(2,(a.limit+1)//2):continue
        picked.append(s);notes[k]=c;fam_count[c['family']]+=1
    base=tag(a.output);exclusive(base/'focused.json',canonical(picked));exclusive(base/'design.json',canonical(notes))
    print([(s['id'],notes[s['id']]['family']) for s in picked])
if __name__=='__main__':main()
