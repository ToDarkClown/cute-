"""M19 bounded formal-source acceptance. No packaging, production saves or real consent.
The project owner's coordinator schedules probes serially. Only test files with M19 names
can be selected; cannot start an arbitrary script or an existing player's account.
"""
from __future__ import annotations
import argparse,datetime,hashlib,json,os,re,subprocess,sys,time,uuid
from pathlib import Path
from studio_guard import desktop_lock,run_guarded,native_engine
from play_level import idle
from play_m14 import engine
from check_assets import engine_errors

ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/'game'
DOC=ROOT/'design/garden-guard/m19'
EVIDENCE=DOC/'evidence/integrity'
FIRST=EVIDENCE/'worktree-first-observation.json'
NAMESPACE='GardenGuard'
PY=[sys.executable,'-B','-X','utf8']
def sha(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def sig(value):
    return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()).hexdigest()
def write(p,obj):
    p.write_text(json.dumps(obj,indent=2,ensure_ascii=False)+'\n','utf8')
def stamp():
    return datetime.datetime.now(datetime.timezone.utc).isoformat()
def git(*args):
    return subprocess.check_output(['git','--no-optional-locks',*args],cwd=ROOT)
def checked(p):
    p=p.absolute()
    if p!=p.resolve() or not p.is_relative_to(ROOT):raise ValueError(f'Unexpected redirected/output path {p}')
    return p
def new_run(name):
    tag=datetime.datetime.now().strftime('%Y%m%d-%H%M%S-')+uuid.uuid4().hex[:10]
    p=checked(EVIDENCE/(name+'-'+tag))
    p.mkdir(parents=True,exist_ok=False)
    return p
def identity():
    # All actual formal source scripts, including concurrent M18 and untracked
    # additions; test drivers and raw import seals are additionally identified.
    files=[p for directory in ('scripts','scenes','data/campaign','data/m14','assets/garden_guard/m19_album') for p in (GAME/directory).rglob('*') if p.is_file() and (p.suffix.lower() in {'.gd','.gdshader','.tscn','.tres','.svg'} or p.name in {'index.json','player_media.bin'})]
    files.extend(p for p in (GAME/'assets/garden_guard/m19r_album').glob('*.webp*') if p.is_file())
    files.extend([GAME/'project.godot',GAME/'export_presets.cfg'])
    files.extend((GAME/'tests').glob('m19*.gd'))
    files.extend(p for p in (ROOT/'tools').glob('*m19*') if p.is_file())
    files.extend(p for p in (GAME/'data').glob('*.json') if p.is_file())
    rows={p.relative_to(ROOT).as_posix():sha(p) for p in sorted(set(files))}
    return dict(head=git('rev-parse','HEAD').decode().strip(),file_count=len(rows),source=sig(rows),m18=sig({k:v for k,v in rows.items() if 'm18' in k.lower()}),files=rows)
def isolation(run):
    tmp=checked(ROOT/'tmp/checks'/('m19-'+uuid.uuid4().hex))
    tmp.mkdir(parents=True,exist_ok=False)
    env=dict(os.environ,PYTHONDONTWRITEBYTECODE='1',PYTHONIOENCODING='utf-8',GARDEN_GUARD_REPORT_DIR=str(run))
    for key in tuple(env):
        if key.startswith(('GG_M','M8_','M9_','M10_','M11_','M12_','M13_','M14_','M15_','M16_','M17_','M18_','M19_')):del env[key]
    dirs={}
    for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        p=checked(tmp/key);p.mkdir(exist_ok=False);env[key]=str(p);dirs[key]=str(p)
    return env,dirs
def static(args):
    dest=new_run('engineering-static');before=identity();write(dest/'before.json',before)
    allg={'m13':PY+['tools/m13_core_projection.py'],'m14':PY+['tools/m14_runtime_projection.py','--check'],
          'formal':PY+['tools/check_m15_formal.py'],'positive':PY+['tools/m15_export_policy.py'],
          'license':PY+['tools/check_licenses.py','--report',str(dest/'license.json')],
          'docs':PY+['design/garden-guard/validate_plan.py'],'protected':PY+['tools/m19_acceptance.py','protect']}
    rows=[]
    for name,cmd in allg.items():
        if args.only and name not in args.only:continue
        t=time.monotonic();env,siblings=isolation(dest)
        log=dest/(name+'.log')
        with log.open('wb') as f:
            code=subprocess.run(cmd,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=300).returncode
        rows.append(dict(gate=name,exit=code,seconds=round(time.monotonic()-t,3),log=log.name,log_sha256=sha(log),isolation=siblings,argv=cmd))
        write(dest/'gates.json',rows); print(name,code,flush=True)
    after=identity();write(dest/'after.json',after); same=before['source']==after['source'];ok=same and bool(rows) and all(x['exit']==0 for x in rows)
    write(dest/'receipt.json',dict(ok=ok,same_source=same,pre=before['source'],post=after['source'],gates=rows,scope='Offline source + document checks, not native or release approval'))
    print(dest,ok);return 0 if ok else 1
def probe(args):
    name=args.name
    if not re.fullmatch(r'm19_[a-z0-9_]{1,56}',name) or not (GAME/'tests'/(name+'.gd')).is_file():raise ValueError('Missing or invalid M19 acceptance driver')
    config=(GAME/'project.godot').read_text('utf-8-sig')
    from m20_source_gate import preflight
    preflight(GAME) # Current source preflight, never a substitute for per-component evidence.
    if 'run/main_scene="res://scenes/garden_guard/campaign.tscn"' not in config or 'config/custom_user_dir_name="GardenGuard"' not in config:raise ValueError('Formal host/namespace mismatch')
    if args.case and not re.fullmatch(r'[a-zA-Z0-9_-]{1,48}',args.case):raise ValueError('Invalid controlled case')
    with desktop_lock():
        if not idle():raise RuntimeError('External Godot open: did not start or stop any process')
        dest=new_run(name); report=dest/(name+'.json');log=dest/'engine.log';env,dirs=isolation(dest)
        if args.fixture_terms:
            if name not in {'m19_pack_flow_test','m19_cross_probe','m19_album_test','m19_navigation_test'}:raise ValueError('Only approved isolated fixture consumers may request a synthetic prior agreement')
            terms=(GAME/'data/opentracks_terms.txt').read_text('utf-8-sig').strip()
            if not terms:raise ValueError('Missing terms fixture source')
            account=checked(Path(dirs['APPDATA'])/NAMESPACE);account.mkdir()
            (account/'audio_terms.sha256').write_text(hashlib.sha256(terms.encode()).hexdigest(),'ascii')
        args.produced=dest
        prior=getattr(args,'prior',None)
        if prior is not None:
            if name!='m19_cross_probe' or args.case!='read':raise ValueError('Only independent cross-process reader can clone isolated banks')
            prior=checked(Path(prior))
            if prior.parent!=EVIDENCE or not prior.name.startswith('m19_cross_probe-'):raise ValueError('Foreign seed evidence')
            previous=json.loads((prior/'receipt.json').read_bytes())
            proof=json.loads((prior/'m19_cross_probe.json').read_bytes())
            if not previous['ok'] or proof['kind']!='write':raise ValueError('No successful isolated producer')
            ap=checked(Path(previous['isolation']['APPDATA']))
            if ap.name!='APPDATA' or ap.parent.parent!=ROOT/'tmp/checks' or not ap.parent.name.startswith('m19-'):raise ValueError('Foreign profile rejected')
            folder=Path('GardenGuard/players/slot-main')
            before=checked(ap/folder);after=checked(Path(dirs['APPDATA'])/folder);after.mkdir(parents=True,exist_ok=False)
            copies={}
            for bank in ('state.a','state.b'):
                origin=checked(before/bank)
                if not origin.is_file():raise ValueError('Missing authorized test-bank '+bank)
                data=origin.read_bytes()
                with checked(after/bank).open('xb') as out:out.write(data)
                copies[bank]=hashlib.sha256(data).hexdigest()
            write(dest/'isolated-copy.json',dict(prior=prior.name,banks=copies))
        cmd=[native_engine(engine()),'--path',str(GAME),'--accessibility','disabled','--log-file',str(dest/'godot.log'),'--script','res://tests/'+name+'.gd']
        if not args.visible:cmd+=['--headless']
        cmd+=['--',str(report),'--test-user']
        if args.capture:cmd+=['--m19-capture']
        if args.case:cmd+=['--case='+args.case]
        pre=identity();write(dest/'before.json',pre)
        meta=dict(qualification='M19 component / isolated model and UI per fixture; never an M20 whole-game pass',scope='Developer-operated native window' if args.visible else 'Headless model/integration',isolation=dirs,fixture_terms=args.fixture_terms,command=cmd,start_utc=stamp())
        write(dest/'session.json',meta);print(dest,flush=True)
        start=time.monotonic();err='';rc=None;data={}
        try:
            rc=run_guarded(cmd,env=env,logfile=log,timeout=args.timeout,cwd=GAME)
            if report.exists():data=json.loads(report.read_text('utf8'))
        except Exception as e:err=str(e)
        fatal,notes=engine_errors(log.read_text('utf-8',errors='replace')) if log.exists() else (['No engine log'],[])
        exited=idle();post=identity();same=pre['source']==post['source'];write(dest/'after.json',post)
        checks=data.get('checks',data.get('assertions',0));n=len(checks) if isinstance(checks,(dict,list)) else checks
        has_checks=isinstance(n,int) and n>0
        ok=(rc==0 and not err and not fatal and exited and same and has_checks and 'failures' in data and not data['failures'] and data.get('ok',True) and data.get('complete',True))
        write(dest/'receipt.json',dict(**meta,ok=bool(ok),end_utc=stamp(),seconds=round(time.monotonic()-start,3),exit=rc,interruption=err,engine_exited=exited,
                           same_source=same,pre=pre['source'],post=post['source'],fatal=fatal,notes=notes,checks=n,report_sha256=sha(report) if report.exists() else '',failures=data.get('failures',None)))
        print('PASS' if ok else 'INCOMPLETE/FAIL',dest);return 0 if ok else 1
def protected_inventory(paths):
    out={}
    for name in paths:
        f=ROOT/name
        out[name]=[f.stat().st_size,sha(f)] if f.is_file() else None
    return out
def protected():
    # Data bytes, not merely the authored count. Never read players' files.
    old=json.loads(FIRST.read_bytes())['files'];categories={
      'all_frozen_map_and_packet_files':lambda n:n.startswith('game/data/m14/levels/'),
      'hard_economy_catalog':lambda n:n in {'game/data/economy_v3.json','game/data/s5_rules.json'},
      'historical_positive_inputs':lambda n:n in {'tools/policy_m15_player_inputs.txt','tools/policy_m16_player_delta.json','tools/policy_m16r_player_delta.json'},
      'historical_policy_and_qa':lambda n:n.startswith(('design/garden-guard/m14/evidence/','design/garden-guard/m15/evidence/','design/garden-guard/m16/revision/evidence/')) and n.endswith(('.csv','.json'))}
    result={};errors=[]
    for label,rule in categories.items():
        paths=[n for n in old if rule(n)]
        if not paths:errors.append(label+' empty baseline')
        snapshots=protected_inventory(paths)
        changes=[n for n in paths if snapshots[n]!=old[n]]
        result[label]=dict(count=len(paths),changed=changes,signature=sig(snapshots));errors+=changes
    index=json.loads((GAME/'data/m14/index.json').read_bytes())['maps']
    maps=len(index);waves=sum(x['waves'] for x in index.values());enemies=sum(x['direct_before_choices'] for x in index.values())
    if (maps,waves,enemies)!=(300,2651,52413):errors.append('unapproved campaign baseline')
    print(json.dumps(dict(ok=not errors,scope='original protected files; excludes parallel M18 mutable shop, game logic and user profiles',maps=maps,waves=waves,enemy_count=enemies,groups=result,errors=errors),ensure_ascii=True));return 1 if errors else 0
def diff():
    baseline=json.loads(FIRST.read_bytes());old=baseline['files']
    files=sorted({n for n in git('ls-files','-co','--exclude-standard','-z').decode().split(chr(0)) if n and not n.startswith('design/garden-guard/m19/')})
    inventory=protected_inventory(files);changes=[dict(path=n,before=old.get(n),after=inventory.get(n)) for n in sorted(old.keys()|inventory.keys()) if old.get(n)!=inventory.get(n)]
    p=new_run('worktree-compare')
    write(p/'delta.json',dict(first_sha256=sha(FIRST),first_utc=baseline['began_utc'],utc=stamp(),head=git('rev-parse','HEAD').decode().strip(),count=len(changes),current_files=len(inventory),source_sha256=sig(inventory),changes=changes))
    print(p,len(changes));return 0
def main():
    ap=argparse.ArgumentParser(description=__doc__);s=ap.add_subparsers(dest='verb',required=True)
    p=s.add_parser('static');p.add_argument('--only',nargs='+',choices=['m13','m14','formal','positive','license','docs','protected'])
    p=s.add_parser('probe');p.add_argument('name');p.add_argument('--case');p.add_argument('--visible',action='store_true');p.add_argument('--capture',action='store_true');p.add_argument('--fixture-terms',action='store_true')
    p.add_argument('--timeout',type=int,default=110,choices=range(15,301),metavar='15..300')
    s.add_parser('protect');s.add_parser('diff');a=ap.parse_args()
    if a.verb=='static':return static(a)
    if a.verb=='probe':
        if a.capture and not a.visible:ap.error('--capture must use --visible')
        return probe(a)
    if a.verb=='protect':return protected()
    return diff()
if __name__=='__main__':raise SystemExit(main())
