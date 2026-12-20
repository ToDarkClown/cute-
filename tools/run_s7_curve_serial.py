"""Safely multiplexs small isolated curve batches and explicitly scheduled paired samples.
No game changes; no network; accepts only typed schema/campaign actions, not executable commands.
"""
from pathlib import Path
import argparse, json, os, re, subprocess, sys, time
from run_s7_campaign_curve_audit import ROOT, PROJECT, sha, check_empty, bundle
WORK=ROOT/'tmp/checks/campaign-curve-20261220'
QUEUE=WORK/'serial-jobs'
BASE=WORK/'baseline-v2'
RUNTIME=ROOT/'tools/run_s7_campaign_curve_audit.py'
CATALOG=ROOT/'tools/run_s7_curve_catalog_audit.py'
def read(p):return json.loads(p.read_text('utf-8-sig'))
def name(s):
    if not re.fullmatch('[a-zA-Z0-9-]{1,80}',s):raise ValueError('Invalid identifier')
    return s
def stage_id(s):
    if not re.fullmatch(r'G(?:00[1-9]|0[1-9][0-9]|[12][0-9]{2}|300)',s):raise ValueError('Invalid stage')
    return s
def command(args):
    check_empty();subprocess.run([sys.executable,'-B','-X','utf8',*map(str,args)],cwd=ROOT,check=True);check_empty()
def jobs():
    for path in sorted(QUEUE.glob('*.pending.json')):
        print('REQUEST',path.name,flush=True)
        j=read(path)
        if j['type']=='catalog':
            command([CATALOG,'--label',name(j['label']),'--groups',*[name(g) for g in j['groups']]])
        elif j['type']=='ui':
            command([ROOT/'tools/run_s7_curve_player_entry.py','--ids',','.join(map(stage_id,j['ids'])),'--label',name(j['label'])])
        elif j['type']=='battle':
            ids=list(map(stage_id,j['ids']));profiles=j['profiles'];styles=j['styles']
            assert all(x in ['A','C','D','E'] for x in profiles) and all(x in [0,1,2,3] for x in styles) and 1<=len(ids)<=100 and profiles and styles
            extra=[]
            if j.get('group'):
                from s7_curve_shadow_gate import require_catalog_for_shadow
                group=WORK/name(j['group'])/'project'
                world=read(group/'data/campaign_s7/world.json')
                files={e['id']:group/e['path'][6:] for r in world['regions'] for c in r['chapters'] for e in c['levels']}
                accepted=[];rejected=[]
                for k in ids:
                    try:require_catalog_for_shadow(group,[k],files,WORK,PROJECT)
                    except ValueError as exc:rejected.append({'id':k,'why':str(exc)})
                    else:accepted.append(k)
                if rejected:
                    path.with_name(path.name.replace('.pending.json','.rejections.json')).write_text(json.dumps(rejected,indent=2),encoding='utf8')
                ids=accepted
                extra+=['--project',group]
            if j.get('boss_trace'):extra+=['--boss-trace']
            if j.get('encounter_trace'):extra+=['--encounter-trace']
            if j.get('habit_trace'):extra+=['--habit-trace']
            if j.get('focus_trace'):extra+=['--focus-trace']
            if ids:command([RUNTIME,'--label',name(j['label']),'--ids',','.join(ids),'--profiles',','.join(profiles),'--styles',','.join(map(str,styles)),'--batch','8',*extra])
        else:raise ValueError('Unknown job type')
        path.rename(path.with_name(path.name.replace('.pending.json','.done.json')))
def completed():
    wp=PROJECT/'data/campaign_s7/world.json';w=read(wp)
    files={e['id']:PROJECT/e['path'][6:] for r in w['regions'] for c in r['chapters'] for e in c['levels']}
    raw=BASE/'raw';done=set()
    harness=sha(PROJECT/'tests/s7_campaign_curve_audit.gd');wd=sha(wp)
    gd=bundle((PROJECT/'scripts/garden_guard').glob('*.gd'))
    config=bundle([PROJECT/'data'/n for n in ['content.json','economy_v3.json','s4_rules.json','s5_balance_v2.json','s5_battle_support.json','s5_battle_tuning.json','s5_rules.json','s5_shell_thrower.json','s7_1c_growth.json','s7_chestnut_slinger.json','campaign_s7/progression.json','campaign_s7/auto_sluice_rollout.json']])
    legit={gd}
    eqp=WORK/'render-equivalence.json'
    if eqp.is_file():
        eq=read(eqp)
        if eq.get('current_guard_code')==gd and eq.get('config_sha')==config and eq.get('world_sha')==wd and len(eq.get('paired_identical_except_compute_ms',[]))==12:
            legit.add(eq['old_guard_code'])
    for p in (BASE/'batches').glob('*/verified.json'):
        inp=read(p.parent/'input.json')
        if inp['harness_sha']!=harness or inp['guard_code'] not in legit or inp['configuration_sha']!=config or inp['world_sha']!=wd or inp['profiles']!='C,A' or inp['policies']!='0,1':continue
        for k in read(p)['ids']:
            if sha(files[k])==inp['level_sha'][k] and all((raw/f'{k}-{pro}-{sty}.json').is_file() for pro in ['C','A'] for sty in [0,1]):done.add(k)
    return sorted(set(files)-done)
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--jobs-only',action='store_true');parser.add_argument('--batch',type=int,default=8);parser.add_argument('--max-chunks',type=int,default=40);p=parser.parse_args();assert 1<=p.batch<=12 and 1<=p.max_chunks<=40
    QUEUE.mkdir(parents=True,exist_ok=True)
    if p.jobs_only:jobs();return
    if sha(PROJECT/'data/campaign_s7/world.json')!='0ad0e3c01338593b461bed0ddda9f09f5146be05cba937a58daff26e799d1433':
        raise RuntimeError('Frozen original baseline; use --jobs-only to run the separately labelled follow-up.')
    for i in range(p.max_chunks):
        if (BASE/'PAUSE').exists():print('Manual pause',flush=True);return
        jobs()
        left=completed()
        print(f'BASELINE {300-len(left)}/300; {len(left)} remaining',flush=True)
        if not left:break
        command([RUNTIME,'--label','baseline-v2','--batch',str(p.batch),'--ids',','.join(left[:p.batch]),'--resume'])
    jobs()
if __name__=='__main__':main()
