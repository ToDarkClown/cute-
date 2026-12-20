"""Select reproducible, scoped battle candidates from the corrected 300-map census, with a local mechanism plan.

Run at any time to prepare drafts; only complete, certified A/C pairs are considered. Separate
candidate-only directory. An empty batch is not evidence all stages pass. No Godot or production writes.
"""
import argparse,json
from pathlib import Path
from statistics import median
from audit_s7_campaign_ease import OUT,BASELINE,roles,directory,static_rows,annotate,id_rows,dig,dump
from observed_s7_campaign_peaks import match
from ensemble_s7_campaign_ease import ensemble
from formation_s7_campaign_ease import formation
from calibrate_s7_campaign_ease import candidate,canonical,exclusive,tag
KEEP={'G001':'teaching','G002':'teaching','G003':'teaching','G010':'separate optional outpost goal','G190':'known lane-switch alternatives','G270':'player approved raid','G292':'zero cultivation / lane coverage anchor'}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',required=True);p.add_argument('--from-stage',type=int,default=1);p.add_argument('--to-stage',type=int,default=300);p.add_argument('--limit',type=int,default=300);p.add_argument('--exclude',default='');p.add_argument('--variant',type=int,choices=(1,2,3),default=1);a=p.parse_args()
    db=directory();r=roles(db);tg={t['id']:t for t in static_rows(db,r)};folder=tag(a.output);folder.mkdir(parents=True,exist_ok=True)
    debut=set();seen=set()
    for k,(_,z,_)in db.items():
        tags={('goal',z['goal'])}|{('actor',a['enemy'])for w in z['waves']for a in w['spawns']}
        if tags-seen:debut.add(k)
        seen.update(tags)
    catalog_observed={k:annotate(t,id_rows(OUT/BASELINE,k))for k,t in tg.items()}
    natural=match(list(catalog_observed.values()))
    selected=[];defer=[];standby=[];excluded=set(a.exclude.split(','))
    for key,t in tg.items():
        n=int(key[1:])
        if not a.from_stage<=n<=a.to_stage:continue
        obs=catalog_observed[key]; el=db[key][1]
        if 'A_ease'not in obs or 'C_ease'not in obs:standby.append(key);continue
        guard_reason=''
        if key in KEEP:guard_reason=KEEP[key]
        elif key in debut:guard_reason='hold first appearance of objective or enemy: never harden a tutorial to manufacture a beat'
        elif natural.get(n,{}).get('observed') and natural[n]['observed']!=key:guard_reason='existing nearby natural challenge followed by relief; do not create a second adjacent wall'
        elif key in excluded:guard_reason='already queued/reviewed'
        elif obs.get('C_outpost_saved')==0 and obs['C_ease']>t['normal_target']:guard_reason='extra objective already difficult'
        elif obs['C_wins']==2 and obs['A_wins']==0 and obs['C_sensitivity']>=1.5:guard_reason='clear return on growth and sharply tactic-sensitive; stronger line alone is not a universal easy shelf'
        elif obs['C_wins']==1:guard_reason='tactic-dependent: cross-check independently'
        elif not obs['C_wins'] and t['mode']=='harvest':guard_reason='verify order fulfillment before tuning combat'
        elif obs['C_wins'] and any(v.get('goal_result')=='failed_harvest' for v in id_rows(OUT/BASELINE,key).values()):guard_reason='check mixed farm priorities'
        err=obs['C_ease']-t['normal_target'];peak='peak'in t['role'];mid=n>=100
        if guard_reason:defer.append([key,guard_reason]);continue
        # A small miss on one isolated map is not enough to change how a player is made to play.
        if not obs['C_wins']:direction='relief';priority=4.6
        elif err< -1.10:direction='relief';priority=abs(err)+.4
        elif peak and err>.80:direction='press';priority=err+1.0
        elif mid and err>.95 and obs['A_wins']==2 and obs['A_ease']>=6:
            direction='press';priority=err+.7
        elif err>1.35 and t['role']not in ('tutorial','introduction','recovery'):
            direction='press';priority=err
        elif abs(err)<=1.15:defer.append([key,'in band or low-margin discrepancy']);continue
        else:defer.append([key,'recovery / near-target / contested zero result']);continue
        selected.append((priority,key,direction,obs))
    results=[]
    for priority,key,direction,x in sorted(selected,key=lambda v:(-v[0],v[1]))[:a.limit]:
        dist=abs(x['C_ease']-x['normal_target']);power=min(5,max(1,round(dist*2)+(a.variant-1)*2))
        if x['role'] in ('tutorial','introduction','recovery'):power=min(power,2)
        elif x['role']=='normal':power=min(power,4)
        proposed=({1:candidate,2:ensemble,3:formation}[a.variant])(db,tg,key,direction,power)
        if not proposed:defer.append([key,'no safe authored slot or factual relief window']);continue
        obj,changes,th=proposed
        from catalog_s7_curve_legality import normalized
        obj,changes,df=normalized(db[key][1],obj,changes);th+=df
        if not changes:continue
        data=canonical(obj);exclusive(folder/'maps'/f'{key}.json',data)
        results.append(dict(id=key,mode=direction,strength=power,target=x['normal_target'],before_sha=x['sha'],after_sha=dig(data),
            runtime_before={k:v for k,v in x.items()if k.startswith(('C_','A_'))},changes=changes,threat_change=round(th,2),priority=round(priority,2)))
    from audit_s7_campaign_ease import WORLD,HARNESS
    dump(folder/'batch.json',dict(scope='V2 matched gameplay candidates only; never a test pass or clearance claim',world=dig(WORLD.read_bytes()),harness=HARNESS,stages=results,skipped=defer,pending_baseline=standby))
    print(json.dumps(dict(candidates=len(results),ids=[v['id']for v in results],waiting=len(standby),held_or_close=len(defer))))
if __name__=='__main__':main()
