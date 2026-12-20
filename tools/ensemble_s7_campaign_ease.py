"""Prepare an evidence-driven local formation (not global HP scaling) for an over-easy or over-hard stage."""
from collections import Counter
from copy import deepcopy
from audit_s7_campaign_ease import BASELINE,OUT,id_rows,dig
from calibrate_s7_campaign_ease import candidate,hand_candidate
def ensemble(db,tg,key,direction,power):
    e,z,raw=db[key];n=int(key[1:]);t=tg[key]; b=id_rows(OUT/BASELINE,key)
    rr=[r for (p,_),r in b.items() if p=='C']
    if not rr:return None
    protected=bool(z.get('sluice_revision')or z.get('counterraid')or z.get('intro_course')or z.get('mechanics',{}).get('escort'))
    # No rescheduling a switch, ambush or optional route objective and no changing a boss attack.
    first={}
    for k,(_,doc,_) in db.items():
        for w in doc['waves']:
            for s in w['spawns']:first.setdefault(s['enemy'],int(k[1:]))
    def burden(i):
        pieces=[]
        for r in rr:
            wr=next((w for w in r['waves']if int(w['wave'])==i+1),None)
            if wr is None:continue
            lost=max(0,wr['hp_open']-wr['hp_end'],max((a-b for a,b in zip(wr['objective_open'],wr['objective_end'])),default=0))
            pieces.append(1.8*lost+wr['deaths']*1.3+min(2.,wr['danger_ticks']/160))
        return max(pieces,default=0)
    windows=[i for i,w in enumerate(z['waves'])if i>0 and not any(s.get('boss') for s in w['spawns'])]
    if direction=='relief':windows=sorted(windows,key=lambda i:(-burden(i),i))
    # Prefer established formation waves and skip tightening the first introduction to a new special actor.
    else:windows=sorted(windows,key=lambda i:(-i,-len(z['waves'][i]['spawns'])))
    wid=1 if power<=2 or direction=='relief'else 2
    updates=[];extra_food=0
    if direction=='relief' and all(r['phase']=='defeat' for r in rr) and z['initial_food']<=12 and any(r['waves'] and len(r['waves'][0]['lineup'])<=3 for r in rr):
        # Economy isn't generally the answer: restrict this to verified opening underdeployment.
        extra_food=1
    for wi in windows[:wid]:
        wave=z['waves'][wi];sp=wave['spawns']
        # Never replace an actor's first-ever tutorial. Tagged targets remain byte-identical.
        edible=lambda s: not any(kk in s for kk in ('boss','ambush_progress','counterraid_group','cart_hunter')) and first.get(s['enemy'],n)<n
        groups={lane:sorted([i for i,s in enumerate(sp)if s['lane']==lane and edible(s)],key=lambda i:sp[i]['at_tick']) for lane in set(s['lane'] for s in sp)}
        choices=[]
        width=4 if power>=3 else 3
        for lane,indices in groups.items():
            for start in range(len(indices)):
                bag=indices[start:start+width]
                if len(bag)<2:continue
                times=[sp[i]['at_tick']for i in bag];span=times[-1]-times[0]
                if span<20:continue
                actor={sp[i]['enemy']for i in bag}
                synergy=2*bool(actor&{'shell_thrower','chestnut_slinger','burrow_mole','clover_medic','wind_hare','herb_snail','frost_moth'})
                # Real existing high/low gaps make timing matter more than arbitrary HP.
                availability=min(span/75,2) if direction=='press' else (1-min(1,span/(len(bag)*35)))
                merit=synergy+availability+.35*len(bag)-.4*(start==0)
                choices.append((merit,lane,bag))
        if not choices:continue
        _,lane,indices=max(choices,key=lambda x:(x[0],-x[1],-x[2][0]))
        times=[sp[i]['at_tick']for i in indices];occupied={sp[i]['at_tick']for i in range(len(sp))if i not in indices and sp[i]['lane']==lane}
        last=times[0]; hi=max(x['at_tick']for x in sp)
        for j,i in enumerate(indices):
            old=sp[i];ch={}
            if not protected and j and direction=='press':
                # Group towards the natural leader, preserving order & enough distance for visual readability.
                newtick=max(last+15,times[0]+round((times[j]-times[0])*(.68 if power<=2 else .54)))
                while newtick in occupied and newtick<times[j]:newtick+=1
                if newtick<times[j] and newtick<=hi and newtick not in occupied:ch['at_tick']=newtick
            last=ch.get('at_tick',old['at_tick']);occupied.add(last)
            if direction=='press' and j==0 and old['enemy'] in ('armadillo','shell_slime','roller') and not old.get('elite') and n>=12:
                ch['elite']=True
            elif direction=='press' and old['enemy']=='slime' and j in (0,1):
                same={sp[k]['enemy']for k in indices}
                # Existing healer or marksman gets a screen; armor/slow actors get a speed or ranged partner.
                if j==0:kind='shell_slime' if first.get('shell_slime',999)<n else 'armadillo'
                elif same&{'clover_medic','herb_snail','shell_thrower','chestnut_slinger'}:kind='roller' if first.get('roller',999)<n else 'armadillo'
                else:
                    kind='wind_hare' if n<30 or (n//5)%2==0 else 'shell_thrower'
                if first.get(kind,999)<n:
                    ch['enemy']=kind
                    if kind=='shell_thrower':ch['throw_damage']=7 if n<60 else 9 if n<170 else 11
            elif direction=='relief' and old['enemy']=='shell_thrower' and old.get('throw_damage',0)>=8:
                ch['throw_damage']=max(6,old['throw_damage']-(2 if power<=3 else 3))
            elif direction=='relief' and old['enemy'] in ('armadillo','shell_slime','roller','sprout_slime') and j in (1,2) and not old.get('elite'):
                ch['enemy']='slime'
            if ch:updates.append([wi+1,old['at_tick'],lane,old['enemy'],ch])
    hand=dict(id=key,base_sha=dig(raw),mode=direction,slots=updates)
    if extra_food:hand['food_change']=extra_food
    if not updates and not extra_food:return candidate(db,tg,key,direction,power)
    try:return hand_candidate(db,hand)
    except AssertionError:
        # A dense authored schedule might admit no safe rescheduling (e.g. protected timestamps).
        return candidate(db,tg,key,direction,power)
