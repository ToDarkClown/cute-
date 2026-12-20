"""Candidate-only encounter designer. Never uses the level number in the measured ease score."""
from collections import Counter
from statistics import median
from audit_s7_campaign_ease import *
from calibrate_s7_campaign_ease import candidate,hand_candidate
def formation(db,tg,key,direction,power):
    if direction!='press':return candidate(db,tg,key,direction,power)
    n=int(key[1:]);e,z,raw=db[key];base=id_rows(OUT/BASELINE,key)
    cr=[r for (p,s),r in base.items() if p=='C']; ar=[r for(p,s),r in base.items()if p=='A']
    if len(cr)!=2 or len(ar)!=2:return None
    if n<7 or n in {10,37,51,100,101,190,270,292}or(z.get('mechanics')or{}).get('boss'):return None
    role=tg[key]['role'];mode=z['goal'];allwatched=all(r['phase']=='victory'for r in cr);zero2=all(r['phase']=='victory'for r in ar)
    if not allwatched:return None
    realpeak=max(r['peak_progress'] for r in cr);inj=median(r['guard_hp_lost'] for r in cr);count=len(z['waves'])
    if role in ('recovery','introduction'):return None # preserve true breathing rooms
    protected=bool(z.get('sluice_revision') or z.get('counterraid') or z.get('intro_course') or (z.get('mechanics')or{}).get('escort'))
    post=bool(z.get('frontline_outpost')or n==28)
    if post and not all(r.get('outpost',{}).get('hp',0)>0 for r in cr):return None
    first={}
    for k,(_,zz,_)in db.items():
        for w in zz['waves']:
            for s in w['spawns']:first.setdefault(s['enemy'],int(k[1:]))
    def legal(s):return not({'boss','cart_hunter','counterraid_group','ambush_progress'}&s.keys())
    tough=(n>66 and zero2 and realpeak<.86 and power>=3)
    # Overbuilt late waves add real time with little tactical value. For guarded near-start
    # routs, tackle an open formation first. Use a later packet for already-tense/mature maps.
    pre=(not protected and not post and n>=55 and max(w['waves'][0]['peak_progress']for w in cr)<.62 and realpeak<.8)
    if pre:priority=[0,1,count-1]
    elif protected:priority=[count-1,1,max(0,count-2)]
    else:priority=[count-2,count-1,1]
    if n<20:priority=[count-1,1]
    total=[]; wave_used=0; seenwaves=set()
    for i in priority:
        if i<0 or i>=count or i in seenwaves:continue
        seenwaves.add(i);w=z['waves'][i];sp=w['spawns']; groups={}
        if any(s.get('boss')for s in sp):continue
        for s in sp:
            if legal(s):groups.setdefault(s['lane'],[]).append(s)
        if not groups:continue
        lane,actors=max(groups.items(),key=lambda l:(sum(s['enemy'] in ('slime','armadillo','shell_slime','roller')for s in l[1])+.2*len(l[1]),-l[0]))
        actors=sorted(actors,key=lambda s:s['at_tick'])
        # Each alternative uses a distinct response: back-line cover, interrupting casters
        # before the rush, or holding a second blocking spot for a digging escort.
        if mode=='dual':theme=('armadillo','wind_hare','burrow_mole','shell_thrower','shell_slime')
        elif mode=='harvest':theme=('shell_slime','brass_beetle','shell_thrower','roller','burrow_mole')
        elif mode=='escort':theme=('armadillo','chestnut_slinger','roller','brass_beetle','shell_slime')
        elif z.get('sluice_revision'):theme=('burrow_mole','shell_thrower','armadillo','wind_hare','shell_slime')
        elif n%3==0:theme=('shell_slime','brass_beetle','shell_thrower','armadillo','wind_hare')
        elif n%3==1:theme=('armadillo','chestnut_slinger','roller','wind_hare','shell_slime')
        else:theme=('armadillo','wind_hare','burrow_mole','frost_moth','shell_thrower')
        if n<25:theme=('armadillo','wind_hare','shell_slime','roller','sprout_slime')
        look=min(len(actors),5 if tough or role=='peak'else 4)
        if look<2:continue
        setids=actors[:look]
        # Retain known actors at meaningful (not tutorial) appearances. Never change a tagged hunter/ambush.
        occupied={s['at_tick']for s in sp if s['lane']==lane and all(s is not v for v in setids)}
        latest=setids[0]['at_tick']-15; edits=[]
        for j,(s,kind)in enumerate(zip(setids,theme)):
            old=s['enemy'];kind=old if old=='shell_thrower' or first.get(kind,999)>=n else kind;new={}
            if kind!=old:new['enemy']=kind
            if n>=35 and (j==0 or tough and j in (2,4)) and not s.get('elite'):new['elite']=True
            if kind=='shell_thrower'and (old!=kind or tough):
                damage=min(14,max(s.get('throw_damage',0),8 if n<60 else 11 if n<180 else 13))
                if s.get('throw_damage')!=damage:new['throw_damage']=damage
            tick=s['at_tick']
            if not protected and j>0:
                nt=max(latest+15,setids[0]['at_tick']+round((tick-setids[0]['at_tick'])*(.57 if tough else .72)));nt=max(tick-175,nt)
                while nt<tick and nt in occupied:nt+=1
                if nt<tick and nt not in occupied:new['at_tick']=nt
            occupied.add(new.get('at_tick',tick));latest=new.get('at_tick',tick)
            if new:edits.append([i+1,tick,lane,old,new])
        if edits:total.extend(edits);wave_used+=1
        if wave_used>=1+(tough and len(edits)<4 and len(groups)>1 and n>=60):break
    if not total:return None
    s=dict(id=key,base_sha=dig(raw),mode='press',slots=total)
    # A large reserve of both legal tactics before the next crop justifies a measured local
    # endurance increment, not a biome-wide stat. Protected branches and special goals avoid it.
    if tough and not protected and not post and mode in ('survive','dual') and inj<180 and realpeak<.77:
        current=z['hp_multiplier'];rate=(.10 if realpeak>.61 else .17)+(.035 if role=='peak'else 0)+(.015 if n>190 else 0)
        h=round(min(1.85,current*(1+rate)),3)
        if h>current:s['map_hp']=h
    try:return hand_candidate(db,s)
    except AssertionError:return None
