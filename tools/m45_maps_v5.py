"""V5 isolated map resolver/reproducer. Does not change original Q entries, indexes, wallets or official levels."""
from __future__ import annotations
import copy, hashlib, json, math, os
from collections import Counter,defaultdict
from functools import lru_cache
from pathlib import Path
from m45_contract import FROZEN,ROOT,REFERENCE,canonical,digest,verify,validate_goal,box_cells,site_info,xy,d2,cell,frozen_index
from m45_map_routes_v5 import DEST,LONG,measures,read
from m45_effective import read_reference
from m45_escort_v4 import build_escort_v4_special
from m45_seal_v4 import evaluate_seal_candidates, v4_actor_radii, half_up
from m45_wave_capacity import paths
from m45_capacity import intervals

INDEX=DEST/'index.json'
SCHEMA='m45.map-v5.1'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()

def eligible_facts(c):
    base=read_reference(c); r=c['route']; g=c['goal'];sc=c['scene'];pp=paths(r)
    units=v4_actor_radii(base)
    ranged=[a for a in ('longneck','mushroom','deepseek','claude') if units[a]['unlocked'] and units[a]['cost']<=base['food']]
    # Real source wave mix by lane, with inverse speed: take time in the circle,
    # not a shared-trunk sum counted once for each inlet or a theoretical max-tier shot.
    seen=Counter(); delay=defaultdict(float)
    for w in c['wave']['waves']:
        for s in w['spawns']:
            lane=int(s.get('lane',0))%len(pp);speed=float(base['enemies'].get(s['enemy'],{}).get('speed',0))
            if speed>0:seen[lane]+=1;delay[lane]+=1/speed
    harmonic=[(seen[i]/delay[i] if delay[i] else 40) for i in range(len(pp))]
    share=[(seen[i] or 1)/sum((x or 1) for x in [seen[j] for j in range(len(pp))]) for i in range(len(pp))]
    visible,_=site_info(r,sc)
    exceptions={62} if c['id']=='Q13-A' else set()
    post=g.get('outpost',{}); exceptions.update(post.get('guard_feet',[]))
    # Do not remove the only known approach foot, even if the original outpost source
    # tagged it after legacy freeze. These are protected as *new* lock placements only.
    ep=(set(post.get('approach_feet',[])) & visible)-box_cells(g)-set(g['seals'])
    if ep:exceptions.add(min(ep))
    exceptions.update(sc.get('home_protected_cells',[]));exceptions.update(sc.get('home',{}).get('avoid_cells',[]))
    # Some low markers do not reserve land. Never put paid interaction under their click targets.
    for m in (g.get('special') or {}).get('markers',[]):
        if m.get('cell') is not None:exceptions.add(int(m['cell']))
    result=evaluate_seal_candidates(c,base,'trial_60')
    records={int(k):dict(v) for k,v in result['all_evaluated'].items()}
    rr=max([units[u]['radius'] for u in ranged] or [units['bigmouth']['radius']]);melee=units['bigmouth']['radius']
    by_lane={}
    for k,h in records.items():
        tier=[]
        for stage in (0,1,2):
            radius=half_up(rr*(1,1.12,1.25)[stage]) if ranged else melee+(0,4,8)[stage]
            iv=[intervals(p,k,radius) for p in pp]
            sec=[sum(y-x for x,y in vals)/st for vals,st in zip(iv,harmonic)]
            tier.append(round(sum(v*w for v,w in zip(sec,share)),3))
            if not stage:
                by_lane[k]=[round(sum(max(0,min(y, (len(p)-1)*56*.7)-x) for x,y in vals)/st,3) for p,vals,st in zip(pp,iv,harmonic)]
        h['exposure_s']=tier;h['base_score']=round(.78*h['worthiness']+.22*min(100,10*tier[0]),2)
    # Independent opening for each logical lane, including each sluice state. Protect an
    # already-free tile; don't count the very locked tile as its own free substitute.
    opening={}
    old=set(g['seals'])
    for li in range(len(pp)):
        choices=[k for k in records if k not in old and by_lane[k][li]>0]
        if choices:opening[str(li)]=max(choices,key=lambda k:(by_lane[k][li],records[k]['base_score'],-k))
    protected=set(result['protected_free'])|set(opening.values())|exceptions
    return result,records,protected,opening

def _detail(rec):
    return {k:rec.get(k) for k in ('cell','base_score','worthiness','exposure_s','melee_px','ranged_px','unlock_gain','best_free_substitute','reject_reasons')}
def evaluate_map(c):
    base=read_reference(c);source=list(c['goal']['seals']);cid=c['id'].upper()
    # Owner-approved overrides were projection-level in V4, not baked into old files.
    pinned=cid=='Q09-A' and c['route']['fingerprint']==read(FROZEN/'Q09-A.json')['route']['fingerprint']
    if pinned:c={**c,'goal':dict(c['goal'],seals=[39,78])}
    old=list(c['goal']['seals']); result,h,protected,opening=eligible_facts(c); new=old[:]
    status=[]
    for k in sorted(old,key=lambda k:h.get(k,{}).get('base_score',0)):
        row=h.get(k,{}); s=row.get('base_score',0.0); audit=next(x for x in result['current_seals_audit'] if x['cell']==k)
        weak=audit.get('flag')=='WEAK_OR_LOW_VALUE' or not row
        # Read the comparator as two checks, not 'take top N'. Current day-1 coverage
        # and disadvantage vs a genuinely free nearby substitute must support replacement.
        options=sorted((v for j,v in h.items() if j not in (set(new)|set(old)|protected)
                     and not any(a.startswith(('LOW_ROAD_CONTACT','OUTER_PERIPHERY_GRAZE','SUBSTITUTED_BY_FREE_NEIGHBOR','PROTECTED_FREE')) for a in v['reject_reasons'])
                     and all(d2(j,n)>=4 for n in new if n!=k)),key=lambda v:(-v['base_score'],v['cell']))
        chosen=next((v for v in options if v['base_score']>=s+12 and v['exposure_s'][0]>=max(.5,row.get('exposure_s',[0])[0]*.84)),None)
        reason=('owner_approved' if pinned else 'old_has_opening_value' if not weak else 'no_materially_better_legal_swap')
        if not pinned and weak and chosen:
            n=chosen['cell'];new[new.index(k)]=n;reason='confirmed_weak_plus_better_legal_base_coverage'
        else:n=k
        status.append(dict(old=k,new=n,before=_detail(row),after=_detail(h.get(n,{})),reason=reason))
    assert len(set(new))==len(old) and not (set(new)-set(old))&protected
    if set(new)&set(opening.values()):raise ValueError('V5_OPENING_LOCKED')
    if cid=='Q13-A' and 62 in new:raise ValueError('Q13_NATURAL_SEAT_BLOCKED')
    validate_goal(dict(c['goal'],seals=new),c['route'],c['scene'])
    open_now=set(h)-set(new)
    for swap in status:
        for tag in ('before','after'):
            detail=swap[tag]; k=swap['old' if tag=='before' else 'new']
            neighbors=sorted((o for o in open_now if o!=k and d2(o,k)<=5),key=lambda o:(-h[o]['base_score'],d2(k,o),o))
            detail['confirmed_free_alternative']=(dict(cell=neighbors[0],base_score=h[neighbors[0]]['base_score'],squared_cell_distance=d2(k,neighbors[0])) if neighbors else None)
    return dict(seals=new,original_frozen_seals=source,prior_effective_seals=old,price=2,changes=status,
                protected_opening_by_lane=opening,protected_free=sorted(protected),map_geometry_changed_by_seals=False)

def goal_metrics(c,locks):
    kind=c['goal']['kind']
    if kind not in ('escort','boss'):return None
    info=measures(c)
    if kind=='boss':
        if not 33<=info['steps']<=37:raise ValueError(f"V5_BOSS_STEPS {c['id']} {info}")
        info.update(boss_wave=c['goal']['special']['boss_wave'],cleanup_wave=c['goal']['special']['cleanup_wave'])
    else:
        if not 32<=info['steps']<=40:raise ValueError(f"V5_ESCORT_STEPS {c['id']} {info}")
        subj={**c,'goal':dict(c['goal'],seals=locks)}
        sp,_,amb=build_escort_v4_special(subj,read_reference(c)); stops=[s['step'] for s in sp['stations']]
        if any(a['tier']!=0 or a['unintervened_hit_seconds']<2.0 or not 4-1e-6<=a['clearance_cells']<=6+1e-6 or a['at_tick']-a['warning_tick']!=60 for a in amb):
            raise ValueError('V5_UNSAFE_CART_AMBUSH '+c['id'])
        info.update(stations=stops,segments=[b-a for a,b in zip([0]+stops,stops)],ambushes=len(amb),
          min_uncontrolled_hit_s=min(a['unintervened_hit_seconds'] for a in amb),min_spawn_world_px=min(a['world_clearance_min_warn_window_px'] for a in amb),
          road_gap_cells=[min(a['clearance_cells'] for a in amb),max(a['clearance_cells'] for a in amb)],
          waves=[(w['wave'],w['mode']) for w in sp['wave_plan']],warning_ticks=60)
    return info

def installed(c,slot):
    if slot=='Q18-A':p=LONG
    else:
        p=DEST/(slot+'.json')
        if not p.is_file():return c,None
    alt=read(p);verify(alt);alt['id']=slot
    return alt,p
def assemble():
    idx=frozen_index(FROZEN);names=idx['files'];order=sorted(names,key=lambda k:(k[-1]!='A',k))
    maps={};originals={str(p.relative_to(ROOT).as_posix()):sha(p) for p in [*FROZEN.glob('*.json'),LONG]}
    for slot in order:
        p=FROZEN/names[slot];raw=read(p);verify(raw);c,path=installed(raw,slot)
        meta=evaluate_map(c);metrics=goal_metrics(c,meta['seals'])
        meta.update(parent_frozen_seals=list(raw['goal']['seals']),parent_v4_effective_seals=[39,78] if slot=='Q09-A' else list(raw['goal']['seals']),
            seal_comparison_basis='same_playable_geometry_before_and_after_locks',slot=slot,original_candidate_id=raw['candidate_id'],candidate_id=c['candidate_id'],raw_sha256=sha(p),playable_sha256=sha(path or p),
            route_path=(path or p).relative_to(ROOT).as_posix(),geometry_changed=c['route']['fingerprint']!=raw['route']['fingerprint'],
            old_route_metrics=measures(raw) if metrics else None,route_metrics=metrics,
            original_route_fingerprint=raw['route']['fingerprint'],route_fingerprint=c['route']['fingerprint'],
            reward_identity=slot,kind=c['goal']['kind'],scene_same_as_v4=c['scene']==raw['scene'])
        maps[slot]=meta;print(slot,'seals',meta['prior_effective_seals'],'->',meta['seals'],flush=True)
    assert len(maps)==90 and all(sha(ROOT/k)==v for k,v in originals.items())
    out={'schema':SCHEMA,'source_files':originals,'order':order,'maps':maps}
    DEST.mkdir(exist_ok=True);tmp=INDEX.with_suffix('.new');tmp.write_bytes(canonical(out));os.replace(tmp,INDEX)
    return out
@lru_cache(maxsize=2)
def _index_by_stamp(stamp):return read(INDEX)
def resolve_v5_map(candidate):
    """Returns canonical geometry input (Q18-A uses LONG) and independent 2-food seal overlay.
    Unregistered raw maps are re-evaluated, never given another candidate's decisions."""
    verify(candidate)  # fail closed on edited geometry carrying an obsolete source ID
    id_=candidate['id'].upper(); slot='Q18-A' if id_=='Q18-A-LONG' else id_
    idx=_index_by_stamp(INDEX.stat().st_mtime_ns)['maps'] if INDEX.is_file() else {}
    meta=idx.get(slot)
    if meta and candidate['candidate_id'] in {meta['original_candidate_id'],meta['candidate_id']}:
        p=ROOT/meta['route_path']; c=read(p)
        if sha(p)!=meta['playable_sha256'] or c['candidate_id']!=meta['candidate_id']:raise ValueError('V5_MAP_DRIFT '+slot)
        c['id']=slot;return c,copy.deepcopy(meta)
    if not INDEX.is_file() and slot in frozen_index(FROZEN)['files']:raise ValueError('V5_MAP_REGISTRY_NOT_BUILT')
    verify(candidate);meta=evaluate_map(candidate);metrics=goal_metrics(candidate,meta['seals'])
    meta.update(slot=id_,candidate_id=candidate['candidate_id'],original_candidate_id=candidate['candidate_id'],geometry_changed=False,route_metrics=metrics,reward_identity=id_,external_unfrozen=True)
    return copy.deepcopy(candidate),meta
if __name__=='__main__':
    assemble()

