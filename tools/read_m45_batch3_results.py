"""Read exact matching, successful native records only, retaining failed and outdated tests.
No Godot. Not a publisher, optimizer, or difficulty model.
"""
from __future__ import annotations
import argparse, collections, hashlib, json, time
from pathlib import Path
from m45_contract import ROOT,FROZEN,frozen_index
from m45_effective import project_candidate
CHECKS=ROOT/'tmp/checks'
def read(p):return json.loads(p.read_bytes())
def write(p,r):p.write_text(json.dumps(r,ensure_ascii=False,indent=1),encoding='utf8')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def digest(obj):return hashlib.sha256(json.dumps(obj,sort_keys=True,ensure_ascii=False,separators=(',',':')).encode()).hexdigest()
def slim(r):
    d=r['details']
    return {'id':r['id'],'mode':r['mode'],'trace':r['trace'],'sha':r['source_sha256'],'assertions':r['assertions'],'runtime_s':r['runtime_s'],'scope':r.get('scope'),'errors':r['errors'],'kind':d.get('kind'),'region':d.get('region'),'waves':d.get('waves'),'direct':d.get('direct'),'same_tick':d.get('same_tick'),'unforced_pairs':d.get('unforced_pairs'),'external_frames':d.get('external_frames'),'actor_ranges':d.get('effective_guard_ranges'),'normal':d.get('normal'), 'home':len(d.get('home') or []),'screenshot_count':len(d.get('screenshots') or []),'screenshots':d.get('screenshots',[]),'pressure':d.get('pressure'),'native_actions':d.get('native_actions'),'large_treasure':d.get('large_treasure'),'protected_tries':d.get('tries')}
def coverage_diff(doc,ef):
    """Static contact opportunity only; a melee block is proven separately by the live event log."""
    pads=ef['native']['free_cells']; high=doc['goal'].get('high_cell',-1)
    lanes=[]
    for route in doc['route']['expanded']:
        pts=[]
        for a,b in zip(route,route[1:]):
            for tick in range(4):
                pts.append((a[0]*56+(b[0]-a[0])*tick*14,a[1]*56+(b[1]-a[1])*tick*14))
        pts.append((route[-1][0]*56,route[-1][1]*56));lanes.append(pts)
    stats={}
    for actor in ('bigmouth','mushroom','longneck'):
        role=ef['native']['actors'][actor]
        if not role['unlocked']:continue
        pairs=[0,0];best=[(-1,-1),(-1,-1)]
        for k in pads:
            x,y=(k%15)*56,(k//15)*56
            radii=[role[('original_high_radius' if k==high else 'original_radius')],role['high_radius' if k==high else 'radius']]
            for i,r in enumerate(radii):
                count=sum((px-x)**2+(py-y)**2<=r*r for lane in lanes for px,py in lane)
                pairs[i]+=count;best[i]=max(best[i],(count,-k))
        stats[actor]={'old_to_test_eligible_pairs':pairs,'old_to_test_best_samples':[v[0] for v in best],'old_to_test_best_cells':[-v[1] for v in best],'opportunity_change_pct':round((pairs[1]/pairs[0]-1)*100,1) if pairs[0] else None}
    return stats
def defeat_reason(raw):
    if raw['phase']!='defeat':return raw['phase']
    goal=raw['waves'][-1].get('goal',{}) if raw.get('waves') else {}
    if goal.get('kind')=='dual':
        fallen=['upper' if i==0 else 'lower' for i,n in enumerate(goal.get('hp',[])) if n<=0]
        if fallen:return 'basket:'+','.join(fallen)
    if goal.get('kind')=='escort' and goal.get('cart',{}).get('hp',1)<=0:return 'escort_cart_destroyed'
    if raw['hp']<=0:return 'warehouse_hp_zero'
    status=goal.get('result')
    return status if status and status!='pending' else 'actual_defeat_other_not_attributed'
def wave_highlights(r):
    src=read(ROOT/r['trace']/'m45_battle.json')
    q=src['builds'][0]['qualification']; receipts={}
    for k,v in q.get('special_checks',{}).items():
        receipts[k]=v
    quals=[{'wave':e['wave'],'direct':e['actual'],'peak':e['peak'],'first_contact':e['first_contact'],'last_spawn':e['last_spawn'],'external_overlap_frames':e['external_frames'],'native_outpost_first_swing':e.get('real_outpost_swing')} for e in q['entries']]
    tactical=[]
    for n in src.get('natural',[]):
        threats=collections.Counter();cues=collections.Counter();winners=[]
        for w in n['waves']:
            for e in w['preview']:
                if e.get('enemy') in ('shell_thrower','ember_squirrel','burrow_mole') or 'chestnut' in e.get('enemy',''):threats[e['enemy']]+=1
            cues.update(w['ranged_phases'])
            winners.append({'wave':w['wave'],'footprints':w['guards'],'hp_before':w['hp0'],'hp_after':w['hp1'],'food_after':w['grain1'],'peak_live':w['max_enemies']})
        tactical.append({'policy':n['policy'],'phase':n['phase'],'high_threats_in_queues':dict(threats),'native_skill_cues':dict(cues),'formations':winners})
    return {'actual_entrances':quals,'native_mechanic_branch_receipts':receipts,'outpost_strategy':q.get('outpost_first_wave_comparison',[]),'policies':tactical}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--stage',type=Path);p.add_argument('--receipt',action='append',type=Path);p.add_argument('--write',action='store_true');opts=p.parse_args()
    stage=opts.stage.resolve() if opts.stage else FROZEN
    if opts.stage and CHECKS.resolve() not in stage.parents:raise ValueError('expected isolated stage')
    current={}
    for k in range(1,31):
        for suf in 'ABC':
            ident='Q%02d-%s'%(k,suf);doc=stage/(ident+'.json')
            if not doc.is_file() and opts.stage:doc=stage/ident[:3]/(ident+'.json')
            if doc.is_file():current[ident]=doc
    records=opts.receipt or sorted(CHECKS.glob('m45-batch3-*/index.json'),key=lambda p:p.stat().st_mtime_ns)
    chosen={};fail=[];old=[];opaque=[];cache={}
    for path in records:
        data=read(path)
        for r in data.get('runs',[]):
            phase=r.get('mode')
            if 'trace' not in r or not phase:continue
            pid=r['id'];doc=current.get(pid)
            if not doc or sha(doc)!=r['source_sha256']:
                old.append([pid,phase,r['trace'],'frozen SHA differs']);continue
            if r['errors']:
                fail.append([pid,phase,r['trace'],r['errors']]);continue
            run=ROOT/r['trace'];ef=run/'effective.json'
            if not ef.is_file():
                opaque.append([pid,phase,r['trace'],'no rule projection']);continue
            key=(pid,phase=='original-range')
            if key not in cache:cache[key]=project_candidate(read(doc),key[1])
            actual=read(ef);expected=cache[key]
            # Retain purely implementation-hash changes as aliases but distinguish them.
            if actual.get('native')!=expected.get('native') or actual.get('rules_sha256')!=expected.get('rules_sha256') or actual.get('source_candidate_digest')!=expected.get('source_candidate_digest'):
                old.append([pid,phase,r['trace'],'effective runtime rules differ']);continue
            v=slim(r);v['original_effective_id']=actual['effective_id'];v['latest_effective_id']=expected['effective_id']
            v['exact_projection']=actual['effective_id']==expected['effective_id'];v['public_menu']=bool(data.get('actual_menu_stdin'))
            chosen[(pid,phase)]=v
    models=[chosen[(ident,'models')] for ident in sorted(current) if int(ident[1:3])>=9 and (ident,'models') in chosen]
    counter=collections.Counter();region=collections.defaultdict(list);melee=collections.Counter();failure=collections.Counter();contrasts=[]
    for r in models:
        for k in ['waves','direct','same_tick','unforced_pairs','external_frames','assertions','home']:counter[k]+=r[k] or 0
        opening={}
        for n in r['normal']:
            counter[n['phase']]+=1
            if n['phase']=='defeat':
                raw=read(ROOT/r['trace']/'m45_battle.json')
                n['reason']=defeat_reason(next(x for x in raw['natural'] if x['policy']==n['policy']))
                failure[n['reason']]+=1
                if n['retry'].get('phase')=='prep':counter['retried']+=1
            elif n['phase']=='victory':
                g=n['guard_impact'].get('bigmouth',{})
                if g.get('block_events',0):melee['winning_policies_with_block']+=1
                for field in ['hit_events','hit_amount','block_events']:melee[field]+=g.get(field,0)
            opening[n['policy']]=[n['phase'],n['hp'],[(a[1],a[2]) for a in (n['actions'][0] if n['actions'] else []) if a[0]=='recruit']]
        region[r['region']].append(r['id'])
        contrasts.append({'id':r['id'],'opening':opening})
    coverage={v['id']:coverage_diff(read(current[v['id']]),read(ROOT/v['trace']/'effective.json')) for v in models}
    highlights={v['id']:wave_highlights(v) for v in models}
    out={'per_map_wave_and_mechanic_evidence':highlights,'coverage_geometry_only':coverage,'time_ns':time.time_ns(),'frozen_total':len(current),'native_qualified_new':len(models),'natural_totals':dict(counter),'true_bigmouth_effect_in_winning_policies':dict(melee),'failure_reasons':dict(failure),'maps_by_region':dict(region),'formation_comparisons':contrasts,'matching':list(chosen.values()),'failed_retained':fail,'old_or_unmatched':old,'unverified_or_no_sidecar':opaque,'missing_new':[i for i in sorted(current) if int(i[1:3])>=9 and (i,'models') not in chosen],'scope':'Self-checked native-model runs, ordinary economy, actual per-map isolated launcher; rich performance and native screenshots separate. Not project-owner play.'}
    if opts.write:
        target=CHECKS/('m45-batch3-readback-'+str(time.time_ns()));target.mkdir()
        write(target/'index.json',out);print(target)
    print(json.dumps({k:out[k] for k in ('frozen_total','native_qualified_new','natural_totals','true_bigmouth_effect_in_winning_policies','failure_reasons','missing_new')},ensure_ascii=False))
    return 0
if __name__=='__main__':raise SystemExit(main())

