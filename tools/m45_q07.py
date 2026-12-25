"""Q07 isolated seven-station production on actual route arc length.
No authored path overrides, enemy grants, save writes or tail growth.
"""
from __future__ import annotations
import random
import copy
from collections import Counter
from itertools import combinations
from math import hypot
from functools import lru_cache
from m45_routes import _bank,_candidate
from m45_route_geometry import (Rejected,cell,xy,man,inside,adj,bends,sub,fingerprint)
from m45_contract import box_cells
from m45_wave_capacity import compile_waves as ordinary_waves,paths,TILE,digest
# P11 canonical station wait periods; names, HP, speed and timing are verified
# against exported live reference in compile_waves, not copied from G201/3.
WAITS=(22,35,39,24,45,53,60)
NAMES=("起程装车","草棚驿点","水湾桥头","茶棚短歇","粮栈转运","田垄转运","终仓卸货")
def annotate(r,brief):
    # Longest geometric path is the cart's lane. Preserve real directed suffix
    # and reverse entrance direction if first recipe happened to be the short path.
    lens=r['lengths'];i=max(range(len(lens)),key=lambda j:(lens[j],-j))
    if i:
        order=[i]+[j for j in range(len(lens)) if j!=i]
        for key in ('paths','expanded','lengths','mouths','facility_cells'):
            r[key]=[r[key][j] for j in order]
        for j,p in enumerate(r['mouths']):p['lanes']=[j]
    lane=[tuple(p) for p in r['expanded'][0]]; L=len(lane)-1
    if not 22<=L<=36 or not 12<=r['lengths'][1]<=L-3:
        raise Rejected('ESCORT_ARC_OR_BYPASS',detail={'lengths':r['lengths']})
    roads=set(r['road_cells']);home=int(r['home_cell']);roads.add(home)
    def adjacent(k):return {cell(p) for p in adj(lane[k]) if cell(p) not in roads}
    # Stops on a straight, away from the road mouth, and preferably on an
    # inside row. Final stop is the true logical road terminus.
    choices=[]
    for k,p in enumerate(lane):
        if k<2 or k>=L-1:continue
        close=adjacent(k)
        if not close:continue
        straight=sub(lane[k],lane[k-1])==sub(lane[k+1],lane[k])
        # Main cart art is horizontal/vertical facing, not rotated geometry.
        if not straight:continue
        choices.append((k,len(close),p[1] not in (0,7)))
    # Dynamic program. Seven distinct distances; no proportional scaling
    # of the old 26-step path, allow physically valid alternatives.
    @lru_cache(None)
    def best(count,prev):
        if count==6:
            return (0.,(L,)) if max(3,int(.08*L+1.35))<=L-prev<=8 and adjacent(L) else None
        out=[]
        target=L*(count+1)/7.
        for k,n,inside_y in choices:
            if k-prev<2 or k-prev>8 or (count==0 and k>5):continue
            remain=6-count
            if not 2*remain<=L-k<=8*remain:continue
            nxt=best(count+1,k)
            if nxt is None:continue
            score=abs(k-target)*.85 + .28*abs((k-prev)-L/7.) - .30*n - .35*inside_y + nxt[0]
            out.append((score,(k,)+nxt[1]))
        return min(out,default=None)
    winner=best(0,0)
    if winner is None:raise Rejected('ESCORT_NO_SEVEN_LEGAL_STATIONS',detail=L)
    seats=winner[1];stations=[];markers=[];events=[]
    # Reposition lane facility when it would sit underneath a cart stop.
    for j,old in enumerate(r['facility_cells']):
        expanded=r['expanded'][j]
        candidates=[cell(p) for p in expanded[2:-2] if cell(p) not in {cell(lane[s]) for s in seats} and cell(p)!=home]
        if not candidates:raise Rejected('ESCORT_FACILITY_CLASH')
        r['facility_cells'][j]=min(candidates,key=lambda c:(man(xy(c),xy(old)),c))
    if len(set(r['facility_cells']))!=len(r['facility_cells']):
        raise Rejected('ESCORT_FACILITY_CLASH')
    for j,k in enumerate(seats):
        pos=cell(lane[k]);s={'index':j,'cell':pos,'progress':k/L,'distance_px':k*56,'wait_ticks':WAITS[j],'name':NAMES[j]}
        stations.append(s)
        markers.append({'id':f'station-{j+1}','type':'escort_stop','cell':pos,'label':f'{j+1} {NAMES[j]}','lane':0,'state':'waiting','wave':j+1})
        events.append({'kind':'cart_stop','wave':j+1,'cell':pos,'distance_px':k*56,'duration_ticks':WAITS[j],'lane':0})
    markers.append({'id':'warehouse','type':'escort_home','cell':home,'label':'终仓','lane':1})
    r['special']={'kind':'escort','lane':0,'cart_start':cell(lane[0]),'cart_hp':14,'speed':58,
                 'stations':stations,'markers':markers,'paths':[{'id':'escort-route','lane':0,'cells':[cell(p) for p in lane]},
                 {'id':'warehouse-bypass','lane':1,'cells':[cell(p) for p in r['expanded'][1]]}],
                 'events':events,'reserved_cells':[],'planning':'Seven native stages by physical distance; no proportional copy of P11.'}
    return r

def generate(brief,seed,budget=24):
    if not 1<=budget<=24:raise ValueError('route budget')
    if brief.get('id')!='Q07':
        from m45_production_roads import generate as production
        return production(brief,seed,budget,adapt=lambda route,b,rng: annotate(route,b))
    bank=_bank(int(seed));rng=random.Random(int(seed)); families=list(bank['bank']);rng.shuffle(families)
    variants=[]
    for f in families:
        rr=list(f['rows']);rng.shuffle(rr);variants.append((f,rr))
    result=[];rejections=[];seen=set();attempts=0;limit=budget*18
    for ii in range(max(map(lambda x:len(x[1]),variants))):
        for f,rr in variants:
            if len(result)>=budget or attempts>=limit:break
            if ii>=len(rr):continue
            row=rr[ii];attempts+=1
            try:
                r=annotate(_candidate(brief,f,row,bank['source_sha256'],2,rng,int(seed)),brief)
                if r['fingerprint'] in seen:raise Rejected('GEOM_MIRROR_TRANSLATION_OR_LANE_RENAME')
            except Rejected as exc:
                v=exc.row();v.update(family=f['family'],source_variant_index=row['j'],seed=seed,target_mouths=2);rejections.append(v);continue
            seen.add(r['fingerprint']);result.append(r)
        if len(result)>=budget or attempts>=limit:break
    return {'routes':result,'rejections':rejections,'attempts':attempts,'attempt_limit':limit,'shortfall':budget-len(result),
            'source_audit':{'version':bank['version'],'source_sha256':bank['source_sha256']}}

def definition(base):
    raw=base.get('mechanic_spec',{}).get('mechanics',{}).get('escort',{})
    if len(raw.get('stops',[]))!=7 or raw.get('hp')!=14 or raw.get('speed')!=58 or [x['wait_ticks'] for x in raw['stops']]!=list(WAITS):
        raise ValueError('ESCORT_REFERENCE: exact native seven stop, hp14 and speed58 P11 base required')
    if len(base['waves'])!=7:raise ValueError('ESCORT_REFERENCE: expected seven true waves')
    return raw

def ambush_positions(special,base):
    """Rebind old ambushes to corresponding actual segment distance, not old
    whole-path progress. Preserve warning times, actor and cart-hunter role.
    """
    old=definition(base);new=special['stations'];p=special['paths'][0]['cells'];L=len(p)-1
    result=[]
    for wi,w in enumerate(base['waves']):
        start=old['stops'][wi-1]['progress'] if wi else 0.
        end=old['stops'][wi]['progress']; aa=new[wi-1]['distance_px'] if wi else 0
        bb=new[wi]['distance_px']; aa/=56;bb/=56
        attacks=sorted(((index,row) for index,row in enumerate(w['spawns']) if 'ambush_progress' in row),key=lambda p:(p[1]['ambush_progress'],p[0]))
        if not attacks:continue
        targets=[aa+(row['ambush_progress']-start)/(end-start)*(bb-aa) for _,row in attacks]
        # Joint assignment, preserving the source's order along the travelled
        # segment. Independent nearest snaps can otherwise reverse two attackers.
        points=[i/4 for i in range(int(aa*4)+1,int(bb*4)) if .1<=i/4/L<=.92 and i/4>=2]
        placements=[(sum(abs(p-v) for p,v in zip(combo,targets)),combo) for combo in combinations(points,len(attacks)) if all(b-a>=.5 for a,b in zip(combo,combo[1:]))]
        if not placements:raise ValueError(f'ESCORT_AMBUSH: no distinct native points W{wi+1} within current physical segment')
        selected=min(placements)[1]
        items=[]
        for (index,row),step in zip(attacks,selected):
            items.append({'wave':wi+1,'source_index':index,'enemy':row['enemy'],'lane':0,'at_tick':row['at_tick'],'warning_tick':row['at_tick']-60,'progress':step/L,'source_progress':row['ambush_progress'],'distance_px':step*56,'cell':p[min(L, int(step+.5))]})
        result.extend(sorted(items,key=lambda item:item['source_index']))
    return result

def compile_waves(brief,route,base):
    s=route['special'];raw=definition(base)
    placements=ambush_positions(s,base)
    remap={(p['wave'],p['source_index']):p for p in placements}
    # The ordinary generic scheduler preserves all hunter anchors and warning times.
    fixed=copy.deepcopy(base)
    for wi,w in enumerate(fixed['waves'],1):
        for ii,row in enumerate(w['spawns']):
            if (wi,ii) in remap:row['ambush_progress']=remap[(wi,ii)]['progress']
    w=ordinary_waves(brief,route,fixed)
    w['source_digest']=digest(base);w['ambush_mapping']=placements
    # Internal point ambushes are not physical entrance births. Preserve exact
    # original timing; no additional tail allowances or changes due to formation.
    s['ambushes']=placements
    s['events']=[e for e in s['events'] if e['kind']=='cart_stop']+[{'kind':'ambush','wave':v['wave'],'cell':v['cell'],'lane':0,'tick':v['at_tick'],'source_index':v['source_index'],'enemy':v['enemy'],'warning_tick':v['warning_tick'],'progress':v['progress']} for v in placements]
    s['markers']=[m for m in s['markers'] if m['type']!='escort_ambush']+[{'id':f"ambush-{v['wave']}-{v['source_index']}",'type':'escort_ambush','cell':v['cell'],'label':f"W{v['wave']} 伏击",'lane':0,'wave':v['wave'],'state':'warning','progress':v['progress']} for v in placements]
    return w

def validate(brief,route,scene,goal,wave,base):
    s=route['special'];old=definition(base);stations=s['stations']
    if len(stations)!=7 or [v['wait_ticks'] for v in stations]!=list(WAITS) or goal.get('special',s)!=s:raise ValueError('ESCORT: incomplete native station/preview map')
    p=s['paths'][0]['cells'];L=len(p)-1
    if stations[-1]['cell']!=route['terminal_cell'] or stations[-1]['progress']!=1:raise ValueError('ESCORT: last station must actually reach terminal road')
    available=set(scene['free_cells'])-box_cells(goal)-set(goal['seals'])-set(scene.get('hidden_cells',[]))-set(scene.get('blocked_click_cells',[]))
    actors=base['actors'];long=actors.get('longneck',{});short=actors.get('bigmouth',{})
    if not long.get('unlocked') or not short.get('unlocked'):raise ValueError('ESCORT: no real affordable encounter guards')
    def dist(k,c):return TILE*hypot(xy(k)[0]-xy(c)[0],xy(k)[1]-xy(c)[1])
    rows=[];prev=0
    for j,a in enumerate(stations):
        after=a['distance_px']/56;begin=int(prev);end=int(after)
        if a['cell']!=p[end] or not 2<=after-prev<=8 or abs(a['progress']-after/L)>1e-9:raise ValueError('ESCORT: invalid physical station '+str(j+1))
        # A true foot next to each stop plus attainable ranged seats
        near=sorted(k for k in available if dist(k,a['cell'])<=short['radius'])
        across=sorted(k for k in available if dist(k,a['cell'])<=long['radius'] and dist(k,p[begin])<=long['radius'])
        ranged=sorted(k for k in available if dist(k,a['cell'])<=long['radius'])
        along={k for k in available if min(dist(k,c) for c in p[begin:end+1])<=short['radius']}
        if not near or not ranged or not along:raise ValueError(f'ESCORT_STATION_FOOT: W{j+1} legal stop support blocked')
        rows.append({'wave':j+1,'cell':a['cell'],'near_feet':near,'ranged_feet':ranged,'cross_segment_feet':across,'segment_feet':sorted(along)})
        prev=after
    if not rows[0]['near_feet'] or len(set(k for r in rows for k in r['near_feet']))<7 or sum(bool(r['cross_segment_feet']) for r in rows)<3:raise ValueError('ESCORT: no ordinary fixed formation progression')
    for amb in s.get('ambushes',[]):
        if amb['warning_tick']!=amb['at_tick']-60 or not any(dist(k,amb['cell'])<=long['radius'] for k in available):raise ValueError('ESCORT_AMBUSH: warning/site cannot be reasonably defended')
    for wi,(cur,src) in enumerate(zip(wave['waves'],base['waves']),1):
        inv=lambda rs:Counter(digest({k:(None if k=='ambush_progress' else v) for k,v in r.items() if k not in ('at_tick','lane')}) for r in rs)
        if inv(cur['spawns'])!=inv(src['spawns']) or len(cur['spawns'])<15 or cur['spawns'][-1]['at_tick']!=src['effective_tail_tick']:raise ValueError('ESCORT: reference inventory/window mismatch W'+str(wi))
        if any(r.get('cart_hunter') and r['lane']!=0 for r in cur['spawns']):raise ValueError('ESCORT: hunter not on actual cart lane')
    if brief.get("id")!="Q07":
        from m45_effective import escort_events
        actual=escort_events(route,s,wave['waves'],speed=old['speed'],step=base['step'])
        for event in actual:
            target=event['point']
            def can_cover(k):
                at=xy(k);px,py=60+TILE*at[0],88+TILE*at[1]
                reach=long['high_radius'] if k==goal['high_cell'] else long['radius']
                return hypot(px-target[0],py-target[1])<=reach
            if not any(can_cover(k) for k in available):raise ValueError(f"ESCORT_EFFECTIVE_AMBUSH_UNDEFENDABLE_W{event['wave']}")
        return {'escort_stations':rows,'actual_ambushes':actual}
    # Return auditable per-layout validation (shared integration may choose to
    # include this in report; avoid mutating frozen route or goal per-scene).
    return {'escort_stations':rows}

