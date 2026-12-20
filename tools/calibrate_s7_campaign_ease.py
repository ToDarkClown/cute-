"""Prepare or promote data-only matched candidate tests for the Godot campaign ease audit.

Candidates exist only under tmp/checks until SHA-matched trials and improvement over baseline
are both present. No global enemy nerfs/buffs, wave deletion, stage-specific talent cap or
change to range, unlocks, geometry, objective or spawn timing. Test with two legal loadouts.
"""
from pathlib import Path
from collections import Counter
from copy import deepcopy
import argparse, hashlib, json, os, re, shutil, statistics as st, subprocess, tempfile
from probe_s7_campaign_cadence import directory, ROOT, WORLD, WEIGHT
from audit_s7_campaign_ease import BASELINE,OUT, dump, dig, id_rows, annotate, roles, static_rows
GAME=ROOT/'game'
RECEIPTS=ROOT/'design/garden-guard/special-campaign-phase2-receipts-20261219.json'
ALLOW=GAME/'data/campaign_s7/auto_sluice_rollout.json'
SIMPLE={'slime','armadillo','shell_slime','roller'}
def canonical(x):return (json.dumps(x,ensure_ascii=False,indent=2)+'\n').encode('utf8')
def read(p):return json.loads(p.read_bytes())
def tag(s):
    assert re.fullmatch('[a-z][a-z0-9_-]{0,40}',s)
    return OUT/s
def exclusive(p,b):
    if p.exists():
        assert p.read_bytes()==b, f'existing evidence differs: {p}'
        return
    p.parent.mkdir(parents=True,exist_ok=True)
    with p.open('xb') as f:f.write(b)
def score_error(out,target):return (4 if out.get('C_wins',0)==0 else 0)+max(0,abs(out.get('C_ease',0)-target)-.30)
def candidate(levels,targets,key,mode,strength):
    row,base,raw=levels[key]; n=int(key[1:]); state=targets[key]
    # The original, low-stakes teaching always wins over numeric targets.
    if n<5:return None
    new=deepcopy(base); count=len(new['waves'])
    firsts={}
    for k,(_,doc,_)in levels.items():
        for w in doc['waves']:
            for e in w['spawns']:firsts.setdefault(e['enemy'],int(k[1:]))
    changes=[]; delta_total=0
    # Preserve both roster and count in the opening wave, and never touch tagged
    # mission reinforcements, ambushers, boss cohorts or authored ranged payload.
    windows=list(range(1,count))
    if not windows:return None
    role=state['role']; level_prevalence=Counter(e['enemy'] for w in new['waves'] for e in w['spawns'])
    group=[('shell_slime','wind_hare'),('roller','brass_beetle'),('sprout_slime','clover_medic'),
           ('armadillo','chestnut_slinger'),('shell_slime','burrow_mole'),('armadillo','frost_moth')]
    chosen_groups=[g for g in group if all(firsts.get(t,999)<n for t in g)]
    if n<=45: chosen_groups=[g for g in chosen_groups if 'chestnut_slinger' not in g]
    # One known tactical problem per candidate: pick a known family on an
    # existing approach; avoid adding the same effect to every road or wave.
    g=chosen_groups[(n//5+n//11)%len(chosen_groups)] if chosen_groups else ('armadillo','armadillo')
    kmax={1:1,2:2,3:3,4:4,5:5}[strength]
    local=id_rows(OUT/BASELINE,key)
    crows=[v for (p,_),v in local.items() if p=='C']
    def wave_burden(i):
        vals=[]
        for rr in crows:
            ww=next((x for x in rr['waves'] if x['wave']==i+1),None)
            if ww is None:continue
            loss=max(0,ww['hp_open']-ww['hp_end'],max((a-b for a,b in zip(ww['objective_open'],ww['objective_end'])),default=0))
            vals.append(2*loss+1.3*ww['deaths']+min(1.3,ww['danger_ticks']/180))
        return max(vals,default=0)
    if mode=='relief':
        windows=sorted((i for i in windows if wave_burden(i)>.12),key=lambda i:(-wave_burden(i),i))
    else:
        windows=list(reversed(windows))
    windows=windows[:min(len(windows),1 if strength==1 else 2 if strength<=3 else 3)]
    for wi in windows:
        w=new['waves'][wi];sp=w['spawns']
        origin=list(base['waves'][wi]['spawns'])
        lanes=Counter(x['lane'] for x in sp)
        amendable=SIMPLE|({'sprout_slime'} if mode=='relief' else set())
        mask=lambda s:set(s) <= {'lane','at_tick','enemy'} and s['enemy'] in amendable
        choices=[i for i,s in enumerate(sp) if mask(s) and i not in {0,len(sp)-1}]
        choices.sort(key=lambda j:(sp[j]['enemy']!='slime' if mode=='press' else sp[j]['enemy']=='slime',
            abs(j/(max(1,len(sp)-1))-.62),-lanes[sp[j]['lane']]))
        used=Counter(x['enemy']for x in sp)
        edited=0;lane=0;per_wave=1 if strength<=1 else 2 if strength<=3 else 3
        diff=0
        for j in choices:
            old=sp[j];actor=old['enemy']
            if mode=='press':
                if edited and old['lane']!=lane:continue
                target=g[edited%len(g)]
                if target==actor:continue
                # No new simultaneous long-range concentration and no arbitrary
                # armor/damage overrides for skills. Chestnut limits to one per wave.
                if target=='chestnut_slinger' and any(x['enemy'] in ('chestnut_slinger','shell_thrower') and x['lane']==old['lane'] for x in sp):continue
                if WEIGHT[target]<=WEIGHT[actor] and target not in {'roller','wind_hare','burrow_mole','chestnut_slinger','frost_moth'}:continue
            else:
                if actor=='slime' or level_prevalence[actor]<=1:continue
                target='slime' if actor!='shell_slime' or strength>=2 else 'armadillo'
            if firsts.get(target,999)>n or any(e.get('boss') for e in sp) and j>len(sp)-3:continue
            # Do not remove the last local example of an authored long-standing enemy.
            if level_prevalence[actor]<=1:continue
            level_prevalence[actor]-=1;level_prevalence[target]+=1
            diff+=WEIGHT[target]-WEIGHT[actor]
            changes.append(dict(wave=wi+1,tick=old['at_tick'],lane=old['lane'],old=actor,new=target))
            old['enemy']=target;edited+=1;lane=old['lane']
            if edited>=per_wave or len(changes)>=kmax:break
        if edited:
            if 'resolved_threat' in w:w['resolved_threat']=round(w['resolved_threat']+diff,2)
            new['threat_budget'][wi]=round(new['threat_budget'][wi]+diff,2)
            delta_total+=diff
        if len(changes)>=kmax:break
    if not changes:return None
    # Never compensate a too-simple layout by inflating every enemy's endurance.
    new['content_revision']+=1
    for a,b in zip(base['waves'],new['waves']):
        assert [(s['lane'],s['at_tick'])for s in a['spawns']]==[(s['lane'],s['at_tick'])for s in b['spawns']]
        assert [s for s in a['spawns'] if set(s)-{'enemy','lane','at_tick'}]==[s for s in b['spawns'] if set(s)-{'enemy','lane','at_tick'}]
    assert set(base)^set(new)==set()
    return new,changes,delta_total
def hand_candidate(levels,spec):
    id=spec['id'];row,base,raw=levels[id];new=deepcopy(base);changes=[];dtotal=0
    assert spec.get('base_sha')==dig(raw)
    assert int(id[1:])>3 and int(id[1:])not in {190,292}
    first={}
    for k,(_,z,_)in levels.items():
        for w in z['waves']:
            for foe in w['spawns']:first.setdefault(foe['enemy'],int(k[1:]))
    for sw in spec.get('slots',[]):
        wave,tick,lane,old,extra=sw
        w=new['waves'][wave-1]
        choices=[s for s in w['spawns'] if (s['at_tick'],s['lane'],s['enemy'])==(tick,lane,old)]
        assert len(choices)==1;f=choices[0];before=deepcopy(f)
        assert not({'cart_hunter','counterraid_group','boss','ambush_progress'}&f.keys())
        assert set(extra)<={'enemy','elite','throw_damage','throw_armor','at_tick','lane'}
        if 'lane'in extra:
            assert not new.get('sluice_revision') and not new.get('counterraid') and not new.get('frontline_outpost') and new['goal']=='survive'
            assert set(new.get('mechanics',{}).get('rules',[]))<={'market_crates'} and not new.get('mechanics',{}).get('boss')
            assert extra['lane'] in set(s['lane']for s in w['spawns'])
        if 'at_tick'in extra:
            assert not any(new.get(f)for f in ('auto_sluice','sluice_revision','counterraid','intro_course')) and not new.get('mechanics',{}).get('escort')
            assert 0<=extra['at_tick']<=max(s['at_tick']for s in base['waves'][wave-1]['spawns']) and abs(extra['at_tick']-tick)<=180
        assert first.get(extra.get('enemy',old),999)<int(id[1:])
        if extra.get('elite') and not before.get('elite'):assert int(id[1:])>=30, 'do not introduce elite variants before the authored G030 example'
        if 'throw_damage' in extra:assert extra.get('enemy',old)=='shell_thrower' and type(extra['throw_damage'])is int and 1<=extra['throw_damage']<=40
        if 'throw_armor' in extra:assert extra.get('enemy',old)=='shell_thrower' and type(extra['throw_armor'])is int and 0<=extra['throw_armor']<=50
        f.update(extra)
        assert f!=before
        if old=='shell_thrower':assert f['enemy']=='shell_thrower'
        threat=lambda s:WEIGHT.get(s['enemy'],2)*(1.6 if s.get('elite') else 1)
        delta=round(threat(f)-threat(before),3);dtotal+=delta
        if 'resolved_threat'in w:w['resolved_threat']=round(w['resolved_threat']+delta,3)
        new['threat_budget'][wave-1]=round(new['threat_budget'][wave-1]+delta,3)
        changes.append(dict(wave=wave,tick=tick,lane=lane,old=before,new=deepcopy(f)))
    from transfer_s7_campaign_encounter import apply as transfer
    dtotal+=transfer(base,new,spec,first,changes)
    extras=spec.get('add_slots',[])
    assert len(extras)<=2
    for wi,actor,lane,tick,extra in extras:
        assert new['goal']=='survive' and not any(new.get(k)for k in ('sluice_revision','counterraid','frontline_outpost','intro_course'))
        assert int(id[1:])>=5 and set(new.get('mechanics',{}).get('rules',[]))<={'market_crates'} and not new.get('mechanics',{}).get('boss')
        assert wi>=2 and first.get(actor,999)<int(id[1:]) and set(extra)<={'elite','throw_damage','throw_armor'}
        if extra.get('elite'):assert int(id[1:])>=30, 'do not introduce elite variants before the authored G030 example'
        w=new['waves'][wi-1];q=base['waves'][wi-1]
        assert 0<=tick<=max(s['at_tick'] for s in q['spawns']) and lane in set(s['lane']for s in q['spawns'])
        assert all(abs(s['at_tick']-tick)>=14 for s in w['spawns'] if s['lane']==lane)
        s=dict(enemy=actor,lane=lane,at_tick=tick,**extra);w['spawns'].append(s)
        cost=WEIGHT.get(actor,2)*(1.6 if extra.get('elite')else 1);dtotal+=cost
        if 'resolved_threat'in w:w['resolved_threat']=round(w['resolved_threat']+cost,3)
        new['threat_budget'][wi-1]=round(new['threat_budget'][wi-1]+cost,3)
        changes.append(dict(kind='cohort_member',wave=wi,lane=lane,tick=tick,new=s))
    if 'map_hp'in spec:
        old=float(base['hp_multiplier']);hp=float(spec['map_hp'])
        assert .8<=hp<=1.9 and .78<=hp/old<=1.35 and round(hp-old,3)!=0
        new['hp_multiplier']=round(hp,3);changes.append(dict(kind='local_enemy_hp',old=old,new=new['hp_multiplier']))
    if 'food_change'in spec:
        diff=int(spec['food_change']);assert -3<=diff<=2 and diff and 5<=new['initial_food']+diff<=20
        new['initial_food']+=diff;changes.append(dict(kind='opening_food',old=base['initial_food'],new=new['initial_food']))
    assert changes;new['content_revision']+=1
    for orig,w in zip(base['waves'],new['waves']):
        w['spawns'].sort(key=lambda s:s['at_tick'])
        wi=w['wave']
        moved=sum((c['wave']==wi)-(c['from_wave']==wi) for c in changes if c.get('kind')=='cohort_transfer')
        assert len(w['spawns'])==len(orig['spawns'])+sum(i==wi for i,*_ in extras)+moved
        assert set(s['lane']for s in orig['spawns'])==set(s['lane']for s in w['spawns'])
        a=Counter((s['at_tick'],s['lane'])for s in orig['spawns'])
        b=Counter((s['at_tick'],s['lane'])for s in w['spawns'])
        assert all(v<=max(1,a[key])for key,v in b.items())
    return new,changes,dtotal

def propose(args):
    d=directory(); targets={r['id']:r for r in static_rows(d,roles(d))};out=tag(args.output);out.mkdir(parents=True,exist_ok=True)
    manual={r['id']:r for r in read(Path(args.custom))}if args.custom else {}
    ids=(args.ids.split(',') if args.ids else sorted(manual)if manual else sorted(d));result=[]; skipped=[]
    for id in ids:
        r=targets[id];b=id_rows(OUT/BASELINE,id)
        if not all((p,str(s))in b for p in ('A','C')for s in (0,1)):skipped.append([id,'baseline incomplete']);continue
        if any(q.get('level_sha')!=r['sha'] or q.get('error') or q.get('assist') for q in b.values()):skipped.append([id,'not same formal baseline']);continue
        snap=annotate(r,b)
        if id in manual:mode=manual[id]['mode']
        elif args.direction:mode=args.direction
        elif snap['C_screen'] in ('too_easy',):mode='press'
        elif snap['C_screen'] in ('too_hard','blocked_both'):mode='relief'
        elif r['role'] in ('peak','boss_peak') and int(id[1:])>=100 and snap['A_wins']==2 and snap['A_ease']>=7.5 and snap['C_ease']>=snap['normal_target']:mode='press'
        else:skipped.append([id,'no repeatable miss / tactic-dependent']);continue
        strength=args.strength or min(5,max(1,round(2.4*abs(snap['C_ease']-snap['normal_target']))))
        built=hand_candidate(d,manual[id])if id in manual else candidate(d,targets,id,mode,strength)
        if not built:skipped.append([id,'no safe local edit']);continue
        q,changes,delta=built
        from catalog_s7_curve_legality import normalized
        q,changes,df=normalized(d[id][1],q,changes);delta+=df
        if not changes:skipped.append([id,'no valid effective change']);continue
        data=canonical(q);exclusive(out/'maps'/f'{id}.json',data)
        result.append(dict(id=id,mode=mode,strength=strength,target=r['normal_target'],before_sha=r['sha'],after_sha=dig(data),runtime_before={k:v for k,v in snap.items() if k.startswith(('C_','A_'))},changes=changes,threat_change=round(delta,2)))
    dump(out/'batch.json',dict(scope='candidates only, never a clearance claim',world=dig(WORLD.read_bytes()),stages=result,skipped=skipped))
    print(json.dumps(dict(candidate_count=len(result),ids=[e['id']for e in result],waiting_or_not_needed=len(skipped))))
def junction(path,src):
    if path.exists():
        assert path.resolve()==src.resolve(),str(path)
        return
    # Only immutable source art and imported assets are shared. Editor and imports
    # must not run in the overlay. All mutable campaign data & .godot state are copied.
    cmd="$ErrorActionPreference='Stop'; $null=New-Item -ItemType Junction -Path $env:CURVE_LINK -Target $env:CURVE_SOURCE"
    subprocess.run(['powershell','-NoProfile','-NonInteractive','-Command',cmd],env=dict(os.environ,CURVE_LINK=str(path),CURVE_SOURCE=str(src)),check=True)
    assert path.resolve()==src.resolve()
def shadow(args):
    path=tag(args.output)/'project';path.mkdir(parents=True,exist_ok=True)
    # Require destination root controlled by this audit. Never mutate a junction's children.
    assert path.resolve().is_relative_to(OUT.resolve()) and not path.is_symlink()
    dirs=('scenes','native','scripts','tests','data','tools')
    if not (path/'project.godot').exists():
        for name in dirs:shutil.copytree(GAME/name,path/name,dirs_exist_ok=True)
        (path/'.godot').mkdir(exist_ok=True)
        for f in (GAME/'.godot').iterdir():
            if f.is_file():shutil.copy2(f,path/'.godot'/f.name)
        for p,src in ((path/'assets',GAME/'assets'),(path/'.godot/imported',GAME/'.godot/imported')):junction(p,src)
        shutil.copy2(GAME/'project.godot',path/'project.godot')
    # The test runner may acquire correctness fixes before baseline is locked.
    shutil.copy2(GAME/'tests/s7_campaign_curve_audit.gd',path/'tests/s7_campaign_curve_audit.gd')
    plan=tag(args.output)/'batch.json'
    if not plan.exists():print(path);return
    records=read(plan); assert records['world']==dig(WORLD.read_bytes())
    world=read(WORLD); rows={e['id']:e for reg in world['regions'] for ch in reg['chapters'] for e in ch['levels']}
    allow=read(ALLOW)
    for spec in records['stages']:
        id=spec['id'];e=rows[id];old=e['revision'];source=GAME/e['path'].removeprefix('res://');raw=source.read_bytes()
        assert dig(raw)==spec['before_sha'];dest=path/source.relative_to(GAME)
        new=(tag(args.output)/'maps'/f'{id}.json').read_bytes();assert dig(new)==spec['after_sha']
        assert dest.resolve().is_relative_to((path/'data').resolve())
        archive=(path/'data/campaign_s7/history/curve-audit')/f'{id.lower()}-r{old}.json';exclusive(archive,raw)
        e['revision']=old+1;e['history'].insert(0,{'revision':old,'path':'res://'+archive.relative_to(path).as_posix()})
        if id in allow['official_revisions']:allow['official_revisions'][id]=old+1
        dest.write_bytes(new)
    (path/WORLD.relative_to(GAME)).write_bytes(canonical(world));(path/ALLOW.relative_to(GAME)).write_bytes(canonical(allow))
    print(json.dumps({'project':str(path),'candidates':len(records['stages']),'production_touched':False}))
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('action',choices=['propose','shadow']);ap.add_argument('--output',default='candidates-r1');ap.add_argument('--ids');ap.add_argument('--custom',help='specific data-only candidate JSONs pinned to baseline hashes, same audit contract');ap.add_argument('--direction',choices=['press','relief']);ap.add_argument('--strength',type=int,choices=range(1,6))
    args=ap.parse_args();(propose if args.action=='propose' else shadow)(args)
if __name__=='__main__':main()
