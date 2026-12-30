"""M15 serialized engineering qualification. Does not package/export or touch any real saved game.
Run only in a reserved single-engine/noncompetitive performance slot. Never kills another process.
Each invocation has a unique log folder; failed/earlier passes are retained for analysis.
"""
from __future__ import annotations
import argparse,datetime,hashlib,json,os,re,subprocess,sys,time,uuid
from pathlib import Path
from play_m3 import idle
ROOT=Path(__file__).resolve().parents[1]
DEST=ROOT/'design/garden-guard/m15/evidence/engineering'
PY=[sys.executable,'-B','-X','utf8']
def sha(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def dump(p,v):
    p.write_text(json.dumps(v,indent=2,ensure_ascii=False)+'\n',encoding='utf8')
def source_tree(revision=False):
    names=(ROOT/'tools/policy_m15_player_inputs.txt').read_text('utf8').splitlines()
    if revision:
        from m16_player_delta import current_names
        names=current_names(ROOT)
    core=['game/'+s for s in names if Path(s).suffix in ('.gd','.tscn','.gdshader','.gdextension')] 
    core += ['game/project.godot','game/export_presets.cfg','game/data/m14/index.json','game/data/campaign/player_media.bin','tools/policy_m15_player_inputs.txt']
    if revision:core+=['tools/policy_m16r_player_delta.json','tools/policy_m16r_corgi_art.json','tools/policy_m16_player_delta.json']
    by_path={s:sha(ROOT/s) for s in sorted(core)}
    return hashlib.sha256(json.dumps(by_path,sort_keys=True,separators=(',',':')).encode()).hexdigest()
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('suite',choices=['native','python','static'])
    parser.add_argument('--m16r',action='store_true',help='Record final revision receipts separately; include all actual source members.')
    parser.add_argument('--only',help='Run one named gate only: the receipt exposes the subset; not a substitute for the full suite.')
    parser.add_argument('--godot',type=Path,default=Path('D:/godot/Godot_v4.7.2-stable_win64_console.exe'))
    a=parser.parse_args(); eng=a.godot.resolve()
    tag=datetime.datetime.now().strftime('%Y%m%d-%H%M%S-')+uuid.uuid4().hex[:10]
    tmp=ROOT/'tmp/checks'/('m15-engine-'+tag)
    d=(ROOT/'design/garden-guard/m16/revision/evidence/engineering' if a.m16r else DEST)/tag
    gates={
        'python':[('python-full',PY+['-m','unittest','discover','-s','tools/tests','-v'],10800)],
        'native':[('formal-default',PY+['tools/run_s5_runtime.py','m15_formal_entry_probe','--timeout','90'],125),
                  ('archived-s5',PY+['tools/run_s5_runtime.py','m45_v5_original_entry_probe','--timeout','65'],100),
                  ('v4-escort',PY+['tools/play_m45.py','Q18-A','--v4','--build','--qualify'],300),
                  ('v4-boss',PY+['tools/play_m45.py','Q08-A','--v4','--build'],120),
                  ('godot-fixture',PY+['tools/test_godot_checker.py','--godot',str(eng)],600),
                  ('project',['powershell','-NoProfile','-File','tools/check.ps1','-RequireGame','-Godot',str(eng),'-Python',sys.executable,'-Report',str(d/'asset_check.json')],660)],
        'static':[('strict-license',PY+['tools/check_licenses.py','--report',str(d/'license_check_strict.json')],180),
                  ('document',PY+['design/garden-guard/validate_plan.py'],120),
                  ('formal-source',PY+['tools/check_m15_formal.py','--evidence'],120),
                  ('positive-producer',PY+['tools/m15_export_policy.py'],120)]}
    chosen=[g for g in gates[a.suite] if not a.only or g[0]==a.only]
    if not chosen:parser.error('No such gate in this suite')
    if a.suite=='native' and not eng.is_file():parser.error('Missing project Godot')
    if not idle():parser.error('A Godot instance already exists; do not run a second instance or interrupt a person.')
    d.mkdir(exist_ok=False,parents=True);tmp.mkdir(exist_ok=False,parents=True)
    rows=[]
    summary=dict(schema='m15.engineering-receipt/1',suite=a.suite,subset=a.only or '',head=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),source_before=source_tree(a.m16r),gates=rows,category='developer-operated local engineering verification; not project-owner play or independent QA')
    summary_path=d/'engineering.json';dump(summary_path,summary)
    for name,cmd,timeout in chosen:
        if not idle():raise RuntimeError('intervening Godot process before '+name)
        env=dict(os.environ,GODOT_BIN=str(eng),PYTHONDONTWRITEBYTECODE='1',PYTHONIOENCODING='utf-8',GARDEN_GUARD_REPORT_DIR=str(d))
        for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
            p=tmp/name/key;p.mkdir(parents=True,exist_ok=False);env[key]=str(p)
        log=d/(name+'.log');start=time.monotonic()
        print('START',name,str(d),flush=True)
        with log.open('wb') as f:
            try:
                if a.m16r and name=='python-full':
                    # A full discovery is intentionally long, unlike a Godot soak.
                    # Check the same 512MiB machine safety floor while it runs and
                    # stop only this invocation's own child if pressure appears.
                    from studio_guard import check_memory
                    check_memory();deadline=time.monotonic()+timeout
                    owned=subprocess.Popen(cmd,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT)
                    try:
                        while owned.poll() is None:
                            check_memory()
                            if time.monotonic()>=deadline:raise subprocess.TimeoutExpired(cmd,timeout)
                            time.sleep(2.0)
                        exit_code=owned.returncode;aborted=''
                    except BaseException as err:
                        if owned.poll() is None:owned.kill();owned.wait(timeout=20)
                        if isinstance(err,(RuntimeError,subprocess.TimeoutExpired,OSError)):
                            exit_code=None;aborted=str(err)+'; stopped own discovery process, do not automatically retry'
                        else:raise
                else:
                    proc=subprocess.run(cmd,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=timeout)
                    exit_code=proc.returncode;aborted=''
            except subprocess.TimeoutExpired:
                exit_code=None;aborted='timeout; stopped; do not automatically retry'
            except OSError as e:
                exit_code=None;aborted=str(e)
        engine_exited=idle();out=log.read_text('utf8',errors='replace')
        row=dict(name=name,argv=cmd,exit=exit_code,aborted=aborted,engine_exited=engine_exited,seconds=round(time.monotonic()-start,3),log=log.relative_to(ROOT).as_posix(),log_sha256=sha(log))
        if name=='python-full':
            count=re.findall(r'(?m)^Ran (\d+) tests? in ',out);row['ran']=int(count[-1]) if count else 0
            row['failures']=re.findall(r'(?m)^(?:ERROR|FAIL): (.+)$',out)
            if not row['aborted'] and (not count or not re.search(r'(?m)^(?:OK|FAILED\b.*)$',out)):row['aborted']='full discovery did not report a result'
        rows.append(row);dump(summary_path,summary);print('END',name,exit_code,row['seconds'],flush=True)
        if row['aborted'] or not engine_exited:break
    summary['source_after']=source_tree(a.m16r);summary['same_source']=summary['source_before']==summary['source_after']
    summary['passed']=summary['same_source'] and len(rows)==len(chosen) and all(r['exit']==0 and not r['aborted'] and r['engine_exited'] for r in rows)
    dump(summary_path,summary);print('RECEIPT',summary_path,'PASS',summary['passed'],flush=True)
    return 0 if summary['passed'] else 1
if __name__=='__main__':raise SystemExit(main())

