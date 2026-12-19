"""Serial, isolated old/current schedule comparison. Use only after reserving the Godot slot."""
from pathlib import Path
import argparse, json, os, sys, subprocess
from collections import Counter
import csv
import plan_s7_ranged_pressure as author
from run_s5_runtime import run

EVID=author.ROOT/'tmp/checks/ranged-coverage-20261218'
SETS={
    'tutorial':([2,3,4,5,8,9,10,11,15],'A','mixed_wall,mixed_story'),
    'convoy':([67],'A,C','mixed_story'),
    'mixed':([21,50,104,124,158,212,266,300],'C','mixed_story'),
    'peaks':([90,170,270],'C','mixed_story'),
}
def guard():
    out=subprocess.run(['powershell','-NoProfile','-Command',
        'Get-Process -ErrorAction SilentlyContinue | Where-Object {$_.ProcessName -match "godot|GardenGuard|game_workbench"} | Select-Object -ExpandProperty Id'],capture_output=True)
    if out.returncode or out.stdout.strip():raise SystemExit('Existing game/editor or preflight failure; do not launch.')

def prepare():
    original,world,todo,rows=author.plan()
    if not todo:raise SystemExit('Prepare old stage snapshots BEFORE install.')
    mapping={p:(raw,new) for p,h,raw,new in todo}
    by_id={e['id']:e for e in author.levels(world)}
    selected=sorted({i for batch,_,_ in SETS.values() for i in batch})
    for side in ('before','after'):
        folder=EVID/(side+'-catalog')
        folder.mkdir(parents=True,exist_ok=True)
        for i in selected:
            id=f'G{i:03d}';p=author.disk(by_id[id]['path']);raw=mapping.get(p,(p.read_bytes(),p.read_bytes()))[int(side=='after')]
            (folder/(id.lower()+'.json')).write_bytes(raw)
        (folder/'manifest.json').write_bytes(author.dump({"levels":[{"id":f'G{i:03d}',"candidate_prior_income_after_g100":0} for i in selected]}))
    (EVID/'catalog_delta.json').write_bytes(author.dump(rows))
    print('Prepared frozen before/after rows:',len(rows),'stages selected:',len(selected))

def audit_installed(ordinary_only=False):
    rows=json.loads((EVID/'catalog_delta.json').read_bytes())
    world=author.load(author.WORLD)
    live={e['id']:e for e in author.levels(world)}
    assert len(live)==len(rows)==300
    hist_count=0;changed=0
    for r in rows:
        e=live[r['level']];p=author.disk(e['path'])
        if ordinary_only and r['level']=='G021':
            assert author.digest(p.read_bytes())==r['prior_sha256'];continue
        refs=e.get('history',[]);revs=[ref['revision'] for ref in refs]
        # Follow the exact ranged-release bytes when a newer, indexed formation pilot exists.
        assert e['revision'] >= r['revision'],r['level']
        release=e if e['revision']==r['revision'] else next(ref for ref in refs if ref['revision']==r['revision'])
        released=author.disk(release['path'])
        assert r['new_sha256']==author.digest(released.read_bytes()),r['level']
        if release is not e:
            def ranged_rows(stage):
                return [(w['wave'],i,spawn) for w in stage['waves'] for i,spawn in enumerate(w['spawns']) if spawn['enemy'] in author.RANGED]
            expected = ranged_rows(author.load(released))
            # 2026-12-19 authored formation pilots: retain exact thrower stats/count;
            # only these specific route/time slots changed. Other levels keep the exact release.
            if r['level'] == 'G018':
                expected = [(wave, i, dict(spawn, lane=(wave-1) % 2)) for wave, i, spawn in expected]
            if r['level'] == 'G048':
                expected = [(wave, 12, dict(spawn, lane=2, at_tick=262))
                            if (wave, i, spawn['lane'], spawn['at_tick']) == (5, 4, 1, 101)
                            else (wave, i, spawn) for wave, i, spawn in expected]
            if r['level'] == 'G276':
                expected = [(3, 3, dict(spawn, lane=2, at_tick=39))
                            if (wave, i, spawn['lane'], spawn['at_tick']) == (3, 5, 1, 57)
                            else (wave, i, spawn) for wave, i, spawn in expected]
            trim_survivors = {
                'G024': (1, 2, 4, 5), 'G026': (1, 2, 4, 5), 'G031': (1, 2, 4, 5),
                'G073': (1, 2, 4, 6), 'G093': (1, 2, 4, 6),
            }
            if r['level'] in trim_survivors:
                # Entire surviving spawn records retain their original ticks, lanes and stats.
                keep_wave = {old: new for new, old in enumerate(trim_survivors[r['level']], 1)}
                expected = [(keep_wave[wave], i, spawn) for wave, i, spawn in expected if wave in keep_wave]
            assert ranged_rows(author.load(p)) == expected, r['level']+' changed ranged slots'
        assert len(revs)==len(set(revs)) and e['revision'] not in revs,r['level']
        for ref in refs:
            path=author.disk(ref['path'])
            old=author.load(path)
            # Earlier legacy JSONs sometimes omitted content_revision; base_level sets it
            # from the indexed revision (not a default of 1). No historical bytes are changed.
            assert old['id']==r['level'] and old.get('content_revision',ref['revision'])==ref['revision'],(r['level'],ref)
            hist_count+=1
        if r['changes']:
            previous=next(ref for ref in refs if ref['revision']==r['revision']-1)
            data=author.disk(previous['path']).read_bytes()
            assert author.digest(data)==r['prior_sha256'],r['level']
            author.validate_step(json.loads(data),author.load(released),r['changes'])
            changed+=1
    print("Exact schedule+repo snapshots:",len(rows),"changed archives:",changed,"all historical links:",hist_count)

def trial(side,subsets):
    from run_s7_3a_campaign import revision
    folder=EVID/(('before' if side.startswith('before') else 'after')+'-catalog')
    # Excludes the stage files themselves; includes combat/config/reward dependencies and the new actor logic.
    def stamp():
        actor=next((author.GAME/'scripts').rglob('s7_chestnut_slinger.gd'))
        return {"simulation":revision(),"chestnut_logic":author.digest(actor.read_bytes())}
    version=stamp()
    if side in ('after','after-g021'):
        paired=EVID/('before-g021' if side=='after-g021' else 'before-integrated')/'engine_inputs.json'
        if paired.exists() and author.load(paired)!=version:raise RuntimeError("Integrated pre/post engine mismatch; do not mix results.")
    dest=EVID/side
    dest.mkdir(parents=True,exist_ok=True)
    existing=dest/'engine_inputs.json'
    if existing.exists() and author.load(existing)!=version:raise RuntimeError("Engine changed during these runs.")
    existing.write_bytes(author.dump(version))
    for key in subsets:
        batch,profiles,policies=SETS[key]
        guard()
        ids=','.join(f'G{i:03d}' for i in batch)
        os.environ['GARDEN_GUARD_REPORT_DIR']=str(EVID/side/key)
        run('s7_backline_pressure',extra=(str(folder),ids,profiles,policies,'--natural-seed','--formal-catalog'),timeout=190)
        guard()
        if stamp()!=version:raise RuntimeError("Engine changed during a paired run.")
def summarize():
    results=[]
    for k in SETS:
        for side in ('before','after'):
            p=EVID/side/k/'s7_backline_pressure.json'
            if side=='before' and (EVID/'before-integrated'/k/'s7_backline_pressure.json').is_file():p=EVID/'before-integrated'/k/'s7_backline_pressure.json'
            files=[p]
            if k=='mixed' and side=='after' and not p.is_file():
                files=[EVID/'after'/'mixed-rest'/'s7_backline_pressure.json',EVID/'after-g021'/'g021'/'s7_backline_pressure.json']
            combined=[]
            for file in files:
                if not file.is_file():continue
                d=json.loads(file.read_bytes())
                if d.get('failures') or not d.get('complete'):raise RuntimeError(f'Incomplete simulation: {file}')
                combined.extend(d['traces'])
            if k=='mixed' and side=='before':
                narrow=EVID/'before-g021'/'g021'/'s7_backline_pressure.json'
                if narrow.is_file():
                    narrow_report=json.loads(narrow.read_bytes())
                    if narrow_report.get('failures') or not narrow_report.get('complete'):raise RuntimeError('Invalid final G021 baseline')
                    combined=[r for r in combined if r['level']!='G021']+narrow_report['traces']
            for row in combined:
                hits=[q for q in row['ranged'] if q['type']=='hit']
                targets=Counter(q['target'].split('@')[0] for q in hits)
                results.append(dict(side=side,suite=k,id=row['level'],profile=row['profile'],lineup=row['requested_policy'],outcome=row['outcome'],leaks=row['leaks'],warehouse_hp=row.get('hp'),cart_hp=row['goal'].get('cart',{}).get('hp'),hits=len(hits),hp_loss=sum(q['loss'] for q in hits),hit_targets=dict(targets),deaths=row.get('deaths'),seconds=row['seconds']))
    if not results:return
    with (EVID/'battle_results.csv').open('w',encoding='utf-8-sig',newline='') as fp:
        wr=csv.DictWriter(fp,fieldnames=results[0].keys());wr.writeheader();wr.writerows(results)
    for row in results:
        if row['id']=='G067' or row['outcome']!='victory':print(row)
    for side in ('before','after'):
        rr=[v for v in results if v['side']==side];print(side,len(rr),'wins',sum(v['outcome']=='victory' for v in rr),'hits',sum(v['hits'] for v in rr))
if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode',choices=['prepare','before','before-integrated','after','before-g021','after-g021','history','summary','verify','verify-ordinary'])
    parser.add_argument('subsets',nargs='*')
    args=parser.parse_args()
    if args.mode=='prepare':prepare()
    elif args.mode in ('verify','verify-ordinary'):audit_installed(args.mode=='verify-ordinary')
    elif args.mode in ('before','before-integrated','after'):trial(args.mode,args.subsets or list(SETS))
    elif args.mode in ('before-g021','after-g021'):
        SETS['g021']=([21],'C','mixed_story');trial(args.mode,['g021'])
    elif args.mode=='history':
        guard();os.environ['GARDEN_GUARD_REPORT_DIR']=str(EVID/'archive')
        run('s7_backline_catalog_test',timeout=190);guard()
    else:summarize()

