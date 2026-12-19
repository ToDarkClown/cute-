"""Read the live Godot campaign, separate estimated arrival pressure from actual battle data.

This script never writes gameplay files or starts Godot. Temporary proposals keep each
enemy, its lane, stats, every authored time slot, the number of waves and all rewards.
"""
import argparse
from collections import Counter
from copy import deepcopy
from hashlib import sha256
from math import ceil
from pathlib import Path
from statistics import median
import json

from s7_3_formations import enemy_speeds, lane_lengths

ROOT=Path(__file__).resolve().parents[1]
DATA=ROOT/'game'
WORLD=DATA/'data/campaign_s7/world.json'
WEIGHT={"slime":1.0,"armadillo":1.6,"shell_slime":2.6,"roller":1.6,"sprout_slime":2.2,
        "herb_snail":2.0,"burrow_mole":2.0,"slimelet":0.5,"wind_hare":1.7,"brass_beetle":2.4,
        "clover_medic":2.4,"frost_moth":2.2,"shell_thrower":2.1,"chestnut_slinger":2.4}
UNCHANGED_ROLES={"shell_thrower","chestnut_slinger","burrow_mole","herb_snail"}
SEASONS=("spring","summer","autumn","forest","snow","ancient")
FRACTIONS=(.30,.55,.78)
TICKS=20
WINDOW=85
CANDIDATE_IDS=("G044","G056","G059","G131")
CONTROLS=("G043","G055","G060","G130","G180","G183","G286","G287","G288")

def file_bytes(p):return p.read_bytes()
def read(p):return json.loads(file_bytes(p))
def h(b):return sha256(b).hexdigest()
def n(id):return int(id[1:])
def js(x):return json.dumps(x,sort_keys=True,ensure_ascii=False,separators=(',',':'))

def directory():
    index=read(WORLD)
    result={}
    for region in index["regions"]:
        for chapter in region["chapters"]:
            for e in chapter["levels"]:
                raw=file_bytes(DATA/e["path"].removeprefix("res://")); z=json.loads(raw)
                assert z["id"]==e["id"] and e["revision"]==z["content_revision"]
                result[z["id"]]=(e,z,raw)
    assert sorted(map(n,result))==list(range(1,301))
    return result

def pressure(q,lengths,speeds):
    bands=[]
    for frac in FRACTIONS:
        arrivals=[]
        for enemy in q:
            lane=enemy['lane']; distance=lengths[lane]*max(0,frac-enemy.get('ambush_progress',0))
            when=enemy['at_tick']+ceil(distance*TICKS/speeds[enemy['enemy']])
            cost=WEIGHT[enemy['enemy']]*(1.55 if enemy.get('elite') else 1.0)*(2.3 if enemy.get('boss') else 1.0)
            arrivals.append((when,lane,cost))
        windows=[]
        for when,_,_ in arrivals:
            counters=Counter()
            for x,l,z in arrivals:
                if when<=x<when+WINDOW:counters[l]+=z
            if counters:
                windows.append((sum(counters.values()),len(counters),max(counters.values())))
        a=max(windows); bands.append(tuple(round(x,3) for x in a))
    return dict(max_pack=max(v[0] for v in bands),sum_packs=round(sum(v[0] for v in bands),3),
                max_lane=max(v[2] for v in bands),band_peaks=bands)

def best_timer_shuffle(w,lengths,speeds):
    q=w['spawns']; original=pressure(q,lengths,speeds)
    def merit(s):return (s['max_pack'],s['sum_packs'])
    improvement=merit(original)
    chosen=None
    # Exchange only already-present slots. Park ranged and burrowing actors and lock the last/
    # first slot, so this neither redefines rare moves nor appends idle time.
    for i,s in enumerate(q):
        if i==0 or i==len(q)-1 or s['enemy'] in UNCHANGED_ROLES or s.get('elite') or s.get('boss') or s.get('cart_hunter'):continue
        for j,t in enumerate(q[i+1:],i+1):
            if j==len(q)-1 or t['enemy'] in UNCHANGED_ROLES or t.get('elite') or t.get('boss') or t.get('cart_hunter'):continue
            if t['at_tick']-s['at_tick'] not in range(13,65) or t['enemy']==s['enemy']:continue
            out=deepcopy(q);out[i]['at_tick'],out[j]['at_tick']=out[j]['at_tick'],out[i]['at_tick']
            out.sort(key=lambda r:r['at_tick'])
            # No new simultaneous births within a lane.
            old_slots=Counter((r['at_tick'],r['lane']) for r in q)
            slots=Counter((r['at_tick'],r['lane']) for r in out)
            if any(v>max(1,old_slots[k]) for k,v in slots.items()):continue
            trial=pressure(out,lengths,speeds)
            if trial['max_lane']>original['max_lane']+1e-8:continue
            if trial['max_pack']>=original['max_pack']-.45 or merit(trial)>=improvement:continue
            improvement=merit(trial)
            chosen=(out,trial,[(s['enemy'],s['lane'],s['at_tick'],t['at_tick']),(t['enemy'],t['lane'],t['at_tick'],s['at_tick'])])
    return chosen,original

def prototype(e,z,raw,speed):
    assert z['goal']=='survive' and not z.get('grain_pad_ids') and not z.get('mechanics',{}).get('rules')
    for key in ('counterraid','frontline_outpost','sluice_revision','teach','intro_course'):
        assert not z.get(key), (z['id'],key)
    lengths=lane_lengths(z); new=deepcopy(z); interventions=[]
    fronts=[(pressure(w['spawns'],lengths,speed)['max_pack'],i) for i,w in enumerate(z['waves']) if i>0 and len(w['spawns'])>=6]
    for _,i in sorted(fronts,reverse=True)[:2]:
        w=z['waves'][i]
        proposal,old=best_timer_shuffle(w,lengths,speed)
        if not proposal:continue
        out,new_pressure,moved=proposal
        assert sorted(y['at_tick'] for y in out)==sorted(y['at_tick'] for y in w['spawns'])
        sig=lambda r:js({k:v for k,v in r.items() if k!='at_tick'})
        assert Counter(map(sig,w['spawns']))==Counter(map(sig,out))
        new['waves'][i]['spawns']=out
        interventions.append({'wave':i+1,'swap_authored_ticks':moved,'estimated_before':old,'estimated_after':new_pressure})
    if not interventions:return None
    new['content_revision']+=1
    return {'id':z['id'],'mode':'peak','note':{'role':'relief','epoch':'repeat-window','interventions':interventions},
            'before':z,'after':new,'source':e['path'],'source_sha256':h(raw)}

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--out',type=Path,required=True,help='Output directory; use a dedicated tmp/checks folder')
    a=ap.parse_args()
    tmp=(ROOT/'tmp').resolve(); a.out=a.out.resolve()
    assert a.out.is_relative_to(tmp) and a.out!=tmp
    a.out.mkdir(parents=True,exist_ok=True)
    levels=directory(); speeds=enemy_speeds()
    rollout=read(ROOT/'design/garden-guard/special-campaign-rollout-20261219.json')
    bosses=set(rollout['immutable']['boss_ids'])
    reservations={name for family in rollout['families'].values() for name in family['candidates']}
    data=[]
    for key,(e,z,raw) in levels.items():
        lengths=lane_lengths(z)
        lanes_per_wave=[]
        for w in z['waves']:
            lanes_per_wave.append(sorted(Counter(x['lane'] for x in w['spawns']).items()))
        ps=[pressure(w['spawns'],lengths,speeds) for w in z['waves']]
        facts={'id':key,'revision':e['revision'],'goal':z['goal'],'source_hash':h(raw),
               'boss':key in bosses,'new_role_reserved':key in reservations,'lanes':len(lengths),
               'waves':len(ps),'food':z['initial_food'],'pace_rough':round(sum(w['spawns'][-1]['at_tick'] for w in z['waves'])/20,3),
               'worst_pack_estimate':max(x['max_pack'] for x in ps),'first_pack_estimate':ps[0]['max_pack'],
               'estimates_per_wave':ps,'lane_counts':lanes_per_wave,'season':SEASONS[((n(key)-1)//5)%6]}
        data.append(facts)
    plan=[]
    for lo in range(1,301,10):
        rows=[r for r in data if lo<=n(r['id'])<lo+10]
        normals=[r for r in rows if r['goal']=='survive' and not r['boss']]
        med=median(x['worst_pack_estimate'] for x in normals) if normals else 0
        plateau=sum(x['worst_pack_estimate']>=med*.88 for x in normals if med>0)
        plan.append({'from':lo,'to':lo+9,'ordinary_count':len(normals),'estimated_median_pack':med,
             'ordinary_near_or_above_median':plateau,'bosses':[x['id'] for x in rows if x['boss']],
             'ordinary_low_outliers':[x['id'] for x in normals if x['worst_pack_estimate']<=med*.8]})
    names=set(CANDIDATE_IDS)
    assert not names&reservations and not names&bosses
    candidates=[x for key in CANDIDATE_IDS if (x:=prototype(*levels[key],speeds))]
    for key in CONTROLS:
        e,z,raw=levels[key]
        candidates.append({'id':key,'mode':'peak','note':{'role':'unchanged natural context'},'before':z,'after':z,
                           'source':e['path'],'source_sha256':h(raw)})
    def dump(name,z):
        (a.out/name).write_text(json.dumps(z,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    dump('catalog-screen.json',{'source_sha256':h(file_bytes(WORLD)),'scope':'free-movement 4.25s pressure proxy, not battle results','levels':data,'blocks':plan})
    ordering=['G043','G044','G055','G056','G059','G060','G130','G131','G180','G183','G286','G287','G288']
    candidates.sort(key=lambda v:ordering.index(v['id']))
    dump('batch.json',{'purpose':'whole battle replay, exact local relief proposals + unchanged controls; not runtime gate','entries':candidates})
    print('Live chapters',len(plan),'levels',len(data),'wave total',sum(x['waves'] for x in data),'world SHA',h(file_bytes(WORLD)))
    for c in candidates:
        ev=c['note'].get('interventions')
        if ev:print(c['id'],[(x['wave'],x['estimated_before']['max_pack'],x['estimated_after']['max_pack'],x['swap_authored_ticks']) for x in ev])

if __name__=='__main__':main()
