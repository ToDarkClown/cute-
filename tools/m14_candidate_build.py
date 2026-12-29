"""Make an isolated LOCAL M14 candidate from an explicit positive selection. Never publishes.
Preflight is deliberately fail-closed on required/cannot-include license conflicts; don't fabricate a successful release."""
import argparse,gzip,hashlib,json,os,re,shutil,sys,uuid
from pathlib import Path
import play_m14 as play
import license_registry as licenses
import opentracks_release as music
from studio_guard import desktop_lock,run_guarded
from check_assets import engine_errors
from m14_pck_inventory import audit,forbidden
R=play.R;GAME=play.PROJECT;D=R/'design/garden-guard/m14/evidence';OLD=Path('D:/GG-Candidate-20261215-2221')
TEMPLATE=OLD/'template-inputs';PRESET='Windows M14 Local'
def sh(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def rj(p):return json.loads(p.read_bytes())
def preflight():
    risk=[];proof={}
    lic=licenses.validate_manifest(); manifest=licenses.load_manifest()
    if not lic.get('ok') or manifest.get('blockers'):risk.append('third-party source license check failed')
    proof['licenses']={k:lic.get(k) for k in ('ok','components','cleared','blockers','warnings','errors')};proof['review_items']=len(manifest.get('review_items',[]))
    excluded=set()
    for rule in re.findall(r'(?m)^exclude_filter="([^"]*)"',(GAME/'export_presets.cfg').read_text('utf8')):
        excluded.update(x.strip() for x in rule.split(',') if '*' not in x)
    risk.extend(music.problems(manifest, required=True))
    proof['source_exclusions']=sorted(excluded)
    proof['rights_primary']=dict(policy=music.POLICY, tracks=music.tracks(),
        terms_sha256=sh(GAME/music.TERMS), preset_sha256=sh(GAME/'export_presets.cfg'))
    registry=rj(GAME/'data/m14/index.json');required_bgm={};actual_gids=[]
    for gid,row in sorted(registry['maps'].items()):
        mp=GAME/row['map']['path'][6:]
        if mp.stat().st_size!=row['map']['bytes'] or sh(mp)!=row['map']['sha256']:raise ValueError('required map: '+gid)
        c=json.loads(gzip.decompress(mp.read_bytes())); track=c['brief']['bgm']
        if track!=row['bgm'] or c['id']!=gid or not track.startswith('res://'):raise ValueError('map music/identity drift: '+gid)
        actual_gids.append(gid);required_bgm.setdefault(track[6:],[]).append(gid)
    if actual_gids!=['G%03d'%i for i in range(1,301)]:risk.append('effective 300-map roster incomplete')
    conflicts={k:v for k,v in required_bgm.items() if k in excluded}
    proof['actual_bgm_from_gzipped_maps']={k:len(v) for k,v in required_bgm.items()}
    if set(required_bgm)-{t['file'][6:] for t in music.tracks()}:risk.append('unregistered map soundtrack')
    proof['rights_conflicts']=conflicts
    if conflicts:risk.append('required current map BGM intersects standing Windows license exclusions; no silent fallback or unauthorized inclusion')
    missing_bgm=[k for k in required_bgm if not (GAME/k).is_file()]
    if missing_bgm:risk.append('source music missing: '+str(missing_bgm))
    # Verify installed template files against the already verified publisher receipt, not an obsolete E: preset.
    record=rj(TEMPLATE/'receipt-full-verified.json');verified={}
    for machine in ('release','debug'):
        fn='windows_'+machine+'_x86_64.exe';row=next(x for x in record['members'] if x['path']=='templates/'+fn)
        p=TEMPLATE/fn; verified[fn]=p.is_file() and p.stat().st_size==row['member_bytes'] and sh(p)==row['sha256']
        if not verified[fn]:risk.append('template mismatch: '+fn)
    if (TEMPLATE/'version.txt').read_text().strip()!='4.7.2.stable' or not record['full_archive_publisher_sha512_verified']:risk.append('template release identity')
    proof['template_receipt']=dict(version='4.7.2.stable',receipt=str(TEMPLATE/'receipt-full-verified.json'),member_sha256_verified=verified)
    return {'schema':'m14.candidate-preflight/1','can_build_complete':not risk,'blocking':risk,'evidence':proof,'scope':'verified local inputs only; no distribution, export or real-player save'}
def select():
    """Historical *pack* positives only for shared legacy art; new production registries/closure supply current additions."""
    old=rj(OLD/'evidence/b/candidate-pck-directory.json')
    prior=set(old['entries'])
    music.require_inputs()
    approved={t['file'][6:] for t in music.tracks()}
    negatives=set(old['logical_exclusions_checked'])-approved
    rs=rj(D/'M14-resource-allowlist.json');items={};pending=[];scanned=set()
    def add(path,why):
        s=path.replace('res://','',1)
        if not s or s.startswith('/') or '..' in Path(s).parts or re.search(r'[:*?%{}]',s):return False
        f=GAME/s
        if forbidden(s) or s in negatives or not f.is_file():return False
        if s not in items:items[s]=why;pending.append(s)
        return True
    for path in sorted(approved | {music.TERMS, music.GATE}):
        if not add(path,'current OpenTracks agreement and approved BGM'):raise ValueError('blocked music input '+path)
    for row in rs['files']:
        if not add(row['path'],'M14 approved resource registry') or sh(GAME/row['path'][6:])!=row['sha256']:raise ValueError('approved resource missing/blocked '+row['path'])
    add(play.SCENE,'normal candidate entry')
    for p in [GAME/'native/windows/typing_capture.gdextension',GAME/'native/windows/typing_capture.dll']:
        add(p.relative_to(GAME).as_posix(),'required typing native extension')
    for c in licenses.load_manifest()['components']:
        if c.get('pck_path') and not add(c['pck_path'],'license manifest'):raise ValueError('missing PCK license '+c['pck_path'])
    # Restore the genuine previous shared game art and data, never tests or retired inputs.
    for s in prior:
        if not s.startswith(('assets/','data/')):continue
        logical=s.removesuffix('.import').removesuffix('.remap')
        add(logical,'validated earlier production PCK, currently present original visual/data')
    for p in (GAME/'data').glob('*.json'):add(p.relative_to(GAME).as_posix(),'shared current active game registry')
    add('assets/garden_guard_s5_sky/LICENSES.md','additional actual preset notice')
    # Explicit file paths in scripts, scenes, registries and resources; no directory or source worktree fallback in runtime.
    while pending:
        s=pending.pop();f=GAME/s
        if s in scanned or f.suffix not in ('.gd','.gdshader','.tres','.tscn','.json','.gdextension'):continue
        scanned.add(s)
        data=f.read_text('utf8',errors='strict')
        for logical in re.findall(r'res://([^"\x27\s]+)',data):
            add(logical,'transitive dependency: '+s)
    # M14 generated pieces are signed for current release; dynamic views used by tier/scene recreation.
    while True:
        fresh=[p for p in (GAME/'scripts/garden_guard/m14').rglob('*.gd') if p.relative_to(GAME).as_posix() not in items]
        if not fresh:break
        for p in fresh:add(p.relative_to(GAME).as_posix(),'current M14 runtime projection')
        while pending:
            s=pending.pop();p=GAME/s
            if p.suffix in ('.gd','.tscn','.json','.tres','.gdextension') and s not in scanned:
                scanned.add(s)
                for ref in re.findall(r'res://([^"\x27\s]+)',p.read_text('utf8')):add(ref,'transitive dependency: '+s)
    for s in list(items):
        src=GAME/s
        for end in ('.import','.uid'):
            if (GAME/(s+end)).is_file():add(s+end,'Godot import/UID input for '+s)
    return [{'path':s,'sha256':sh(GAME/s),'origin':why} for s,why in sorted(items.items())]
def run(case,logs,e,ops,timeout):
    d=logs/case;d.mkdir()
    env=play.isolated(d);env['GG_M14_EVIDENCE']=str(d)
    with desktop_lock():
        if not play.idle():raise RuntimeError('Another game or editor is active. No second instance.')
        code=run_guarded([e,'--headless','--log-file',str(d/'godot.log'),*ops,'--','--test-user'],env=env,logfile=d/'stdout.log',cwd=logs.parent,timeout=timeout,import_idle=120 if '--import' in ops else None)
        if not play.idle():raise RuntimeError('Godot did not exit')
    output='\n'.join(p.read_text('utf8',errors='replace') for p in d.glob('*.log'))
    errors,notes=engine_errors(output);play.write_json(d/'verification.json',dict(code=code,errors=errors,environment_notes=notes))
    if code or errors:raise RuntimeError('Godot '+case+' failed; no retry: '+str(d))
def build(root,report):
    if not report['can_build_complete']:raise RuntimeError('BLOCKED before creating any export: '+str(report['blocking']))
    root=play.clean(root)
    if root.exists() or root.is_relative_to(R) or root==root.parent:raise ValueError('Use new OUTSIDE working tree path, not a history directory')
    root.mkdir(parents=False); proj=root/'cold project';proj.mkdir();output=root/'萝卜田 M14 & 本地候选';output.mkdir();logs=root/'evidence';logs.mkdir()
    wh=select()
    for row in wh:
        src=play.clean(GAME/row['path']);dest=proj/row['path'];dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(src,dest)
        if sh(dest)!=row['sha256']:raise ValueError('dirty copy drift '+row['path'])
    # Historical candidate comparison only: stage its OWN scene and save namespace.
    ps=(GAME/'project.godot').read_text('utf8')
    ps=re.sub(r'(?m)^run/main_scene="[^"]+"$',lambda _:f'run/main_scene="{play.SCENE}"',ps,count=1)
    ps=re.sub(r'(?m)^config/custom_user_dir_name="[^"]+"$',lambda _:f'config/custom_user_dir_name="{play.NAMESPACE}"',ps,count=1)
    if play.SCENE not in ps or 'GardenGuardS1' in ps or 'config/use_custom_user_dir=true' not in ps:raise ValueError('wrong candidate startup/namespace')
    (proj/'project.godot').write_text(ps,'utf8')
    p=(GAME/'export_presets.cfg').read_text('utf8')
    p=re.sub(r'(?m)^name=".*"',f'name="{PRESET}"',p,count=1)
    p=re.sub(r'(?m)^custom_template/(release|debug)="[^"]*"',lambda m:'custom_template/'+m[1]+'="'+(TEMPLATE/('windows_'+m[1]+'_x86_64.exe')).as_posix()+'"',p)
    # This deliberately historical staging tree has its own positively selected
    # contents. It must not reuse the canonical player's scene selection.
    p=re.sub(r'(?m)^export_filter=.*$', 'export_filter="all_resources"',p)
    p=re.sub(r'(?m)^export_files=.*\n?', '',p)
    p=re.sub(r'(?m)^exclude_filter="([^"]*)"',lambda m:'exclude_filter="'+','.join(x for x in m[1].split(',') if x.strip()!=play.SCENE[6:])+'"',p)
    # Cold tree contains only the validated positive input set; include non-ResourceLoader data as exact classes.
    p=re.sub(r'(?m)^include_filter=.*','include_filter="*.json,*.bin,*.txt,*.md"',p)
    p=re.sub(r'(?m)^export_path=.*','export_path=""',p)
    (proj/'export_presets.cfg').write_text(p,'utf8')
    play.write_json(logs/'selected-inputs.json',wh)
    e=play.engine()
    run('cold-import',logs,e,['--path',str(proj),'--import'],690)
    import subprocess
    subprocess.run([sys.executable,'-B','-X','utf8',str(R/'tools/m14_deployment_stamp.py'),'--stage',str(proj),'--write'],check=True)
    dep='data/m14/deployed.json';wh.append(dict(path=dep,sha256=sh(proj/dep),origin='actual imported stage files'))
    for row in wh:
        if row['path']=='scripts/garden_guard/m14/deployment_stamp.gd':row['sha256']=sh(proj/row['path'])
    exe=output/'GardenGuardCandidateM14.exe'
    run('export',logs,e,['--path',str(proj),'--export-release',PRESET,str(exe)],660)
    licenses.stage_licenses(output);lr=licenses.check_staged(output)
    if not lr['ok']:raise ValueError(lr)
    pack=audit(exe.with_suffix('.pck'),wh)
    music.check_pack(exe.with_suffix('.pck'),pack['entries'])
    pack['exe_sha256']=sh(exe);pack['pck_sha256']=sh(exe.with_suffix('.pck'))
    dll=output/'typing_capture.dll'
    if not dll.is_file() or sh(dll)!=sh(GAME/'native/windows/typing_capture.dll'):pack['ok']=False;pack['missing'].append('separate typing_capture.dll')
    play.write_json(logs/'actual-packed-files.json',pack)
    if not pack['ok']:raise RuntimeError('actual output audit failed; quarantine local build, do not offer as complete')
    print(output)
def main():
    a=argparse.ArgumentParser(description=__doc__);a.add_argument('--record',type=Path,help='new real local preflight receipt');a.add_argument('--build',type=Path,help='new outside-working-tree path; FULL clearance required')
    q=a.parse_args();v=preflight()
    if q.record:
        if q.record.exists():raise FileExistsError('retain earlier receipts')
        play.write_json(q.record,v)
    print('complete-build-ready:',v['can_build_complete'],'blocking:',v['blocking'])
    if q.build:build(q.build,v)
    return 0 if v['can_build_complete'] else 2
if __name__=='__main__':raise SystemExit(main())
