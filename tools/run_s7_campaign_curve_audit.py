"""Repeatable formal campaign balance evidence, single isolated Godot at a time. No saves/exports."""
import argparse, hashlib, json, os, subprocess, sys, time
from pathlib import Path
from run_s5_runtime import run
from studio_guard import desktop_lock
ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT/"game"
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def bundle(paths): return hashlib.sha256("\n".join(f"{p.name} {sha(p)}" for p in sorted(paths)).encode()).hexdigest()
def check_empty():
    listing=subprocess.run(["tasklist","/FO","CSV","/NH"],capture_output=True,creationflags=subprocess.CREATE_NO_WINDOW,check=True)
    offenders=[x for x in listing.stdout.splitlines() if x.lower().startswith((b'"godot', b'"gardenguard',b'"garden_guard'))]
    if offenders:raise RuntimeError("An existing game/Godot is running; no automatic stop: "+repr(offenders))
def main():
    p=argparse.ArgumentParser()
    p.add_argument('--label',required=True);p.add_argument('--ids');p.add_argument('--start',type=int,default=1);p.add_argument('--end',type=int,default=300);p.add_argument('--batch',type=int,default=10);p.add_argument('--profiles',default='C,A');p.add_argument('--styles',default='0,1');p.add_argument('--static',action='store_true');p.add_argument('--resume',action='store_true');p.add_argument('--allwave-pairs',action='store_true');p.add_argument('--pair-fronts-trace',action='store_true');p.add_argument('--departures-trace',action='store_true');p.add_argument('--fronts-trace',action='store_true');p.add_argument('--prep-contrast',action='store_true');p.add_argument('--skill-contrast',action='store_true');p.add_argument('--escort-counter',action='store_true');p.add_argument('--escort-reserve',action='store_true');p.add_argument('--escort-station',action='store_true');p.add_argument('--boss-trace',action='store_true');p.add_argument('--encounter-trace',action='store_true');p.add_argument('--habit-trace',action='store_true');p.add_argument('--focus-trace',action='store_true');p.add_argument('--project',type=Path,default=PROJECT)
    a=p.parse_args(); project=a.project.resolve()
    ids=[f'G{n:03}' for n in range(a.start,a.end+1)] if not a.ids else a.ids.split(',')
    assert 1<=a.batch<=30 and all(x in ['A','B','C','C-field','C-guard','C-tools','D','E'] for x in a.profiles.split(',')) and all(x in ['0','1','2','3'] for x in a.styles.split(','))
    wp=project/'data/campaign_s7/world.json';world=json.loads(wp.read_text(encoding='utf-8-sig'))
    official={entry['id']:entry for r in world['regions'] for c in r['chapters'] for entry in c['levels']}
    assert set(official)=={f'G{n:03}' for n in range(1,301)} and all(k in official for k in ids)
    files={k:project/official[k]['path'].removeprefix('res://') for k in official}
    data={k:sha(v) for k,v in files.items()}
    code=sorted((project/'scripts/garden_guard').glob('*.gd'))
    suite='s7_campaign_curve_alt' if any(x in ['2','3'] for x in a.styles.split(',')) else 's7_campaign_curve_audit'
    if a.allwave_pairs:
        if a.fronts_trace or a.pair_fronts_trace or a.departures_trace or a.skill_contrast or a.prep_contrast or a.encounter_trace or suite.endswith('_alt'):raise ValueError('All-wave geometry runs independently')
        suite='s7_campaign_curve_pair_allwaves'
    if a.pair_fronts_trace:
        if a.fronts_trace or a.departures_trace or a.skill_contrast or a.prep_contrast or a.encounter_trace or suite.endswith('_alt'):raise ValueError('Pair front observer independent from other suites')
        suite='s7_campaign_curve_pair_fronts'
    if a.departures_trace:
        if a.fronts_trace or a.prep_contrast or a.skill_contrast or a.encounter_trace or suite.endswith('_alt'):raise ValueError('Departure trace is an independent base-lineup observer')
        suite='s7_campaign_curve_departures'
    if a.fronts_trace:
        if a.prep_contrast or a.skill_contrast or a.encounter_trace or a.habit_trace or a.focus_trace or a.boss_trace or suite.endswith('_alt'):raise ValueError('Front tracing on base tactics only')
        suite='s7_campaign_curve_fronts'
    if a.prep_contrast:
        if a.skill_contrast or a.habit_trace or a.boss_trace or a.encounter_trace or a.focus_trace or a.escort_counter or a.escort_reserve or a.escort_station:raise ValueError('Only one independent player-choice intervention')
        suite='s7_campaign_curve_prep_choices'
    if a.skill_contrast:
        if any(x in ['3'] for x in a.styles.split(',')) or a.escort_counter or a.escort_reserve or a.escort_station or a.focus_trace or a.habit_trace or a.boss_trace or a.encounter_trace:raise ValueError('Skill contrast is a separate 0/1/2 decision arm, not the base or an alternative lineup')
        suite='s7_campaign_curve_skill_choice'
    if a.escort_counter or a.escort_reserve or a.escort_station:
        if suite.endswith('_alt') or a.boss_trace or a.focus_trace or a.encounter_trace or a.habit_trace:raise ValueError('Run escort witness independently')
        suite='s7_campaign_curve_escort_station' if a.escort_station else ('s7_campaign_curve_escort_reserve' if a.escort_reserve else 's7_campaign_curve_escort_guard')
    if a.focus_trace:
        if suite.endswith('_alt') or a.boss_trace or a.encounter_trace or a.habit_trace:raise ValueError('Use one independent focus result')
        suite='s7_campaign_curve_focus'
    if a.habit_trace:
        if suite.endswith('_alt') or a.boss_trace or a.encounter_trace:raise ValueError('Use one independent habit result')
        suite='s7_campaign_curve_habit'
    if a.encounter_trace:
        if suite.endswith('_alt') or a.boss_trace:raise ValueError('Use one independent witness per suite')
        suite='s7_campaign_curve_encounter'
    if a.boss_trace:
        if suite.endswith('_alt'):raise ValueError('Run boss trace on base policies')
        suite='s7_campaign_curve_boss'
    if suite.endswith('_alt') and any(x in ['0','1'] for x in a.styles.split(',')):raise ValueError('Keep alternate arms in a separate labelled suite')
    manifest={'world_sha':sha(wp),'levels':data,'guard_code':bundle(code),'harness_sha':sha(project/'tests/s7_campaign_curve_audit.gd'),'profiles':a.profiles,'policies':a.styles}
    manifest['suite']=suite
    manifest['suite_sha']=sha(project/'tests'/(suite+'.gd'))
    configuration=[project/'data'/name for name in ['content.json','economy_v3.json','s4_rules.json','s5_balance_v2.json','s5_battle_support.json','s5_battle_tuning.json','s5_rules.json','s5_shell_thrower.json','s7_1c_growth.json','s7_chestnut_slinger.json','campaign_s7/progression.json','campaign_s7/auto_sluice_rollout.json']]
    manifest['configuration_sha']=bundle(configuration)
    print(f'300 official entries, source world {manifest["world_sha"]}, harness {manifest["harness_sha"]}',flush=True)
    if a.label=='baseline-v2' and manifest['world_sha']!='0ad0e3c01338593b461bed0ddda9f09f5146be05cba937a58daff26e799d1433':
        raise RuntimeError('The original 300-stage baseline is frozen; choose a distinct final/candidate label.')
    if a.static:return
    from s7_curve_shadow_gate import require_catalog_for_shadow
    catalog_sources=require_catalog_for_shadow(project,ids,files,ROOT/'tmp/checks/campaign-curve-20261220',PROJECT)
    if catalog_sources:manifest['catalog_sha_validation_receipts']=catalog_sources
    dest=ROOT/'tmp/checks/campaign-curve-20261220'/a.label;raw=dest/'raw';raw.mkdir(parents=True,exist_ok=True)
    if a.resume:
        done=set()
        for check in (dest/'batches').glob('*/verified.json'):
            inp=json.loads((check.parent/'input.json').read_text(encoding='utf8'))
            cert=json.loads(check.read_text(encoding='utf8'))
            if inp['guard_code']!=manifest['guard_code'] or inp.get('configuration_sha',manifest['configuration_sha'])!=manifest['configuration_sha'] or inp['harness_sha']!=manifest['harness_sha'] or inp['world_sha']!=manifest['world_sha'] or inp['profiles']!=a.profiles or inp['policies']!=a.styles:continue
            for k in cert['ids']:
                if inp['level_sha'][k]!=data[k]:continue
                if all((raw/f'{k}-{pro}-{sty}.json').is_file() for pro in a.profiles.split(',') for sty in a.styles.split(',')):done.add(k)
        ids=[k for k in ids if k not in done]
        print('Reusing previously certified unchanged cases:',len(done),'; pending this run:',len(ids),flush=True)
    for j in range(0,len(ids),a.batch):
        chunk=ids[j:j+a.batch]; tag=f'{chunk[0]}-{chunk[-1]}-{time.time_ns()}'
        d=dest/'batches'/tag;d.mkdir(parents=True)
        meta={**manifest,'ids':chunk,'time_start':time.time(),'project':str(project),'level_sha':{k:data[k] for k in chunk}}
        (d/'input.json').write_text(json.dumps(meta,ensure_ascii=False,indent=2),encoding='utf8')
        os.environ['GARDEN_GUARD_REPORT_DIR']=str(d)
        if (dest/'PAUSE').exists():print('Paused by coordinator');return
        with desktop_lock():
            check_empty()
            run(suite,extra=[','.join(chunk),a.profiles,str(raw),a.styles],project=project,timeout=360)
            check_empty()
        if bundle(code)!=manifest['guard_code'] or bundle(configuration)!=manifest['configuration_sha']:raise RuntimeError('Runtime source changed during batch; evidence not certified')
        for i in chunk:
            for pro in a.profiles.split(','):
                for sty in a.styles.split(','):
                    rec=json.loads((raw/f'{i}-{pro}-{sty}.json').read_text(encoding='utf-8-sig'))
                    assert rec['level']==i and rec['profile']==pro and int(rec['style'])==int(sty) and rec['level_sha']==data[i] and rec['phase'] in ['victory','defeat'] and not rec['error'] and not rec['assist']
                    assert rec['growth']['spent']<=rec['growth']['budget'] and rec['growth']['future_income']==0 and (pro!='A' or (rec['growth']['spent']==0 and not rec['growth']['purchases']))
                    if (a.prep_contrast or a.skill_contrast) and sty=='0':
                        ref=None
                        for previous in ('recheck-v4','recheck-v3','recheck-v2','baseline-v2'):
                            refpath=ROOT/'tmp/checks/campaign-curve-20261220'/previous/'raw'/f'{i}-{pro}-0.json'
                            if refpath.is_file():
                                candidate=json.loads(refpath.read_text('utf-8-sig'))
                                if candidate['level_sha']==data[i]:ref=candidate;break
                        assert ref is not None and all(rec.get(k)==v for k,v in ref.items() if k!='compute_ms'),('ordinary control diverged from an exact official same-source replay',i)
                    assert sha(files[i])==data[i],('source changed mid-run',i)
        (d/'verified.json').write_text(json.dumps({'ids':chunk,'matches':len(chunk)*len(a.styles.split(','))*len(a.profiles.split(',')),'seconds':time.time()-meta['time_start']}),encoding='utf8')
        print('verified',tag,flush=True)
if __name__=='__main__':main()
