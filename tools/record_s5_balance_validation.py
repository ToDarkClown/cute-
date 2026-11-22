"""Collect completed S5-2 source regressions; never run/export the game.

Run after the cases listed in tools/README.md, with their reports under the
given directory. Reject incomplete, duplicate or missing campaign coverage.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
from check_assets import engine_errors

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def collect(reports, destination):
    def read(relative):
        path=reports/relative
        result=json.loads(path.read_text('utf8'))
        assert not result.get('failures'), (relative,result.get('failures'))
        assert result.get('complete',True) is True, relative+' incomplete'
        if path.name.endswith('_test.json'):
            log=path.with_suffix('.engine.log')
            assert log.exists(), relative+' missing engine log'
            fatal,_=engine_errors(log.read_text('utf8'))
            assert not fatal,(relative,fatal)
        return result

    batches=['batch_'+letter for letter in 'abcd'] if (reports/'batch_a').exists() else ['strategy0','strategy1']
    results=[read(folder+'/s5_balance_campaign_test.json') for folder in batches]
    traces=[trace for result in results for trace in result['traces']]
    keys={(trace['level'],trace['strategy']) for trace in traces}
    assert len(traces)==200 and keys=={('G%03d'%n,s) for n in range(1,101) for s in (0,1)}, 'incomplete/duplicate 100 x 2 coverage'
    for trace in traces:
        assert trace['outcome']=='victory' and trace['balance_revision']=='S5-2',trace['level']
        assert not trace['supply_used'] and trace['talents']==[] and trace['tree']==[],trace['level']+' bonuses'
        assert trace['report']['commands']==[],trace['level']+' used an active tool'
    classic=read('classic/s5_campaign_test.json')
    assert len(classic['traces'])==131 and all(t['outcome']=='victory' for t in classic['traces'])
    cases={}
    for folder in ['unit','ui']:
        for path in sorted((reports/folder).glob('s5_*_test.json')):
            result=read(path.relative_to(reports).as_posix())
            cases[path.stem]={'assertions':result['assertions'],'failures':result.get('failures',[]),'report_sha256':sha(path)}
    required=['s5_balance_v2_test','s5_balance_skills_test','s5_model_test','s5_rules_test','s5_compatibility_test','s5_campaign100_test','s5_guardian_context_test','s5_combat_ui_feedback_test','s5_editor_test','s5_app_test']
    assert all(name in cases for name in required),'missing required regression'
    data=read('s5_balance_data.json');assets=read('asset_check.json')
    assert assets['ok'] is True and assets['stages']['godot']['status']=='checked'
    suite=(reports/'python_unittest.log').read_text('utf8')
    count=re.search(r'Ran (\d+) tests? in ',suite)
    assert count,'Python suite incomplete'
    errors=re.findall(r'^ERROR: (\w+) \(([^)]+)\)',suite,re.M)
    python={'tests':int(count[1]),'initial_fixture_errors':len(errors),'status':'passed'}
    if errors:
        assert errors==[('test_unregistered_image','test_garden_guard.GardenProfileTests.test_unregistered_image')]
        assert 'FAILED (errors=1)' in suite and 'shutil.Error' in suite and '.import' in suite and '[WinError 2]' in suite
        retry=(reports/'python_unregistered_retry.log').read_text('utf8')
        assert re.search(r'Ran 1 test in ',retry) and re.search(r'^OK\s*$',retry,re.M)
        python.update(status='passed_after_fixture_retry',retry_tests=1,reason='Godot import temporary files disappeared during source fixture copying; isolated repeat passed')
    else:
        assert re.search(r'^OK\s*$',suite,re.M),'Python suite failed'
    for name in ['godot_checker.log','godot_checker_s5.log']:
        log=(reports/name).read_text('utf8')
        assert 'PASS:' in log and 'Traceback' not in log and 'AssertionError' not in log
    synchronized=[]
    for path in sorted((ROOT/'game/data/campaign100').glob('g*.json')):
        level=json.loads(path.read_text('utf8'));roads=[]
        for waypoints in level['recipe']['variants'][0]['paths']:
            cells=[tuple(waypoints[0])]
            for start,end in zip(waypoints,waypoints[1:]):
                assert start[0]==end[0] or start[1]==end[1]
                x,y=start;dx=(end[0]>x)-(end[0]<x);dy=(end[1]>y)-(end[1]<y)
                while (x,y)!=tuple(end):x+=dx;y+=dy;cells.append((x,y))
            roads.append(cells)
        for wave in level['waves']:
            sync=wave.get('free_arrival_sync')
            if not sync:continue
            arrivals=[]
            for lane,road in enumerate(roads):
                first=min((s for s in wave['spawns'] if s['lane']==lane),key=lambda s:s['at_tick'])
                assert first['enemy']==sync['enemy']=='slime'
                arrivals.append(first['at_tick']+math.ceil(road.index(tuple(sync['cell']))*56/36*20))
            assert all(t==sync['arrival_tick'] for t in arrivals),(level['id'],wave['wave'],arrivals)
            synchronized.append({'level':level['id'],'wave':wave['wave'],'cell':sync['cell'],'arrival_ticks':arrivals})
    sources={}
    for pattern in ['game/project.godot','game/data/campaign100/g*.json','game/data/*.json','game/scripts/garden_guard/s5_*.gd','game/scripts/garden_guard/model.gd','game/scripts/garden_guard/save_store.gd','game/scripts/garden_guard/battle_clock.gd','game/tests/s5_balance*.gd','tools/check_s5_balance.py','tools/install_s5_balance_v2.py','tools/record_s5_balance_validation.py','tools/policy_garden_guard_s5*.json','design/garden-guard/balance_v2/balance_spec.json','design/garden-guard/balance_v2/campaign_proposal.json','design/garden-guard/balance_v2/baseline_inputs.json']:
        for path in ROOT.glob(pattern):sources[path.relative_to(ROOT).as_posix()]=sha(path)
    destination.mkdir(parents=True,exist_ok=True)
    evidence=destination/'s5_balance_v2';evidence.mkdir(exist_ok=True)
    for folder in ['unit','ui','classic']:
        for path in sorted((reports/folder).glob('s5_*_test.json')):
            shutil.copyfile(path,evidence/path.name)
            engine=path.with_suffix('.engine.log')
            shutil.copyfile(engine,evidence/engine.name)
            if path.stem in cases:cases[path.stem]['file']='s5_balance_v2/'+path.name
    campaigns=[]
    for strategy in [0,1]:
        selected=sorted((t for t in traces if t['strategy']==strategy),key=lambda t:t['level'])
        report={'complete':True,'strategy':strategy,'levels':100,'failures':[],'method':results[0]['method'],'traces':selected}
        path=destination/f's5_balance_v2_strategy{strategy}.json'
        path.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n','utf8')
        campaigns.append({'strategy':strategy,'victories':100,'total_leaks':sum(t['leaks'] for t in selected),'file':path.name,'sha256':sha(path)})
    logs={}
    for name in ['python_unittest.log','python_unregistered_retry.log','godot_checker.log','godot_checker_s5.log','project_check.log','plan_check.log']:
        if not (reports/name).exists():continue
        path=destination/('s5_balance_v2_'+name)
        shutil.copyfile(reports/name,path);logs[name]={'file':path.name,'sha256':sha(path)}
    record={'date':'2026-11-21','complete':True,'manual_play_performed':False,'export_or_package_performed':False,'campaigns':campaigns,'classic':{'trajectories':131,'assertions':classic['assertions'],'failures':[]},'cases':cases,'installed_data':{k:v for k,v in data.items() if k!='source_sha256'},'free_arrival_geometry_checks':synchronized,'project':assets,'python':python,'logs':logs,'source_sha256':sources,'limitations':['Automated solutions are not human difficulty or experience acceptance.','Active tools follow the current ACTIVE_SKILLS overlay; campaign trajectories never cast them.']}
    output=destination/'s5_balance_v2_checks.json'
    output.write_text(json.dumps(record,ensure_ascii=False,indent=2)+'\n','utf8')
    print(json.dumps({'complete':True,'campaign_victories':200,'classic_victories':131,'python':python,'receipt':str(output)},ensure_ascii=False))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reports',type=Path,default=ROOT/'tmp/checks/s5_balance_final')
    parser.add_argument('--destination',type=Path,default=ROOT/'design/garden-guard/validation')
    args=parser.parse_args();collect(args.reports,args.destination)
