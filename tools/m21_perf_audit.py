"""M21 opt-in official G143 pressure audit. Eight actual stick wearers, identical M20 fight.
Run from the project, with the desktop QA slot reserved; never reads a personal profile.
'plain'=unadorned, 'before'=same owned sticks with pre-neon art, 'after'=M21 neon.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, os, re, tempfile, time, uuid
from pathlib import Path
import run_m20_battle as base
from check_assets import engine_errors
from m20_source_gate import preflight, verify_live
from studio_guard import desktop_lock, run_guarded

ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/'game'
OUT=ROOT/'design/garden-guard/m21/evidence/perf'
def write(path, obj):
    path.write_text(json.dumps(obj,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
def read(path):
    return json.loads(Path(path).read_bytes())
def signature():
    d=base.sources()
    extra=[GAME/'tests/m21_g143_probe.gd',Path(__file__)]
    scripts=GAME/'scripts/garden_guard'
    extra.extend(scripts.glob('m21*.*'))
    for p in (scripts/'m21',GAME/'data/m21'):
        if p.is_dir():extra.extend(v for v in p.rglob('*') if v.suffix in {'.gd','.gdshader','.json','.png','.webp'})
    extra.extend(scripts/name for name in ['m18_shader_finishes.gd','m18_abstract_skins.gd','s5_cosmetic_visuals.gd','m18_fun_shop.gd','s5_app.gd','actor_view.gd','m19/honor_model.gd'])
    extra.extend((scripts/'m19').glob('honor*.gd'))
    extra.extend((scripts/'m20').glob('*.gd'))
    # The SHA of a manifest is not the SHA of a rendered body. Read the exact
    # original and new battle sheets which this fixture can bind, not a thumbnail.
    manifest=ROOT/'design/garden-guard/m21/neon-assets-v1.json'
    if manifest.is_file():
        extra.append(manifest)
        for row in read(manifest).get('assets',[]):
            p=Path(row['path'])
            if p.name!='battle.png' and not (p.name.startswith('evo_claude_fold_') or p.name.startswith('evo_fog_corridor_')):continue
            for key,want in [('original','original_sha256'),('path','sha256')]:
                f=(ROOT/row[key]).resolve()
                if not f.is_relative_to(GAME/'assets') or not f.is_file() or hashlib.sha256(f.read_bytes()).hexdigest()!=row[want]:raise ValueError('unverified body sheet: '+str(f))
                extra.append(f)
    for p in extra:
        if p.is_file():d[p.relative_to(ROOT).as_posix()]=hashlib.sha256(p.read_bytes()).hexdigest()
    return d
def sample(case,style,metric='original'):
    if metric not in {'original','cache'}:raise ValueError('bad isolated metric')
    if not re.fullmatch(r'(18|24):[24]:[123]:[01]',case) or style not in {'plain','before','after'}:raise ValueError('bad controlled case')
    if not base.idle():raise RuntimeError('external Godot: do not start')
    preflight(GAME)
    cpu=base.idle_cpu()
    if cpu>65:raise RuntimeError(f'Busy before sample ({cpu}%); do not automatically retry')
    engine=Path(os.environ.get('GODOT_BIN',r'D:\godot\Godot_v4.7.2-stable_win64_console.exe'))
    if not engine.is_file():raise FileNotFoundError(engine)
    out=OUT/(datetime.datetime.now().strftime('%Y%m%d-%H%M%S')+'-'+style+'-'+metric+'-'+case.replace(':','-')+'-'+uuid.uuid4().hex[:8])
    out.mkdir(parents=True,exist_ok=False)
    # The inherited observer requires this exact, dedicated temp prefix and four isolated roots.
    (ROOT/'tmp').mkdir(exist_ok=True)
    run=Path(tempfile.mkdtemp(prefix='s5_m20_battle_probe_m21_',dir=ROOT/'tmp'))
    env={k:v for k,v in os.environ.items() if not k.startswith(('GG_M','M8_','M9_','M10_','M11_','M12_','M13_','M14_','M15_','M16_','M17_','M18_','M19_','M20_','M21_','M67_','M45_','GARDEN_GUARD_REPORT'))}
    for k in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
        p=run/k;p.mkdir();env[k]=str(p)
    env.update(M8_REAL_PRESSURE='1',M8_PRESSURE_DUAL=str(int(case.split(':')[1]=='4')),M67_FLOWER_BATCH='1',M45_PRESSURE_PROFILE='1',GG_M21_G143_LOADOUT=style,GG_M21_G143_GEOMETRY=metric)
    raw=out/'native.json';log=out/'engine.log'
    cmd=[str(engine),'--path',str(GAME),'--script','res://tests/m21_g143_probe.gd','--accessibility','disabled','--',str(raw),case,'--test-user']
    before=signature();write(out/'source-before.json',before)
    write(out/'session.json',{'cmd':cmd,'case':case,'style':style,'dirs':{k:env[k] for k in ['APPDATA','LOCALAPPDATA','TEMP','TMP']},'host_cpu_before':cpu})
    print(out,flush=True)
    with desktop_lock():
        if not base.idle():raise RuntimeError('Godot started externally; stop')
        code=run_guarded(cmd,env=env,logfile=log,timeout=160,cwd=GAME)
    exited=base.idle()
    if not exited:raise RuntimeError('process not gone; stop, do not retry')
    data=read(raw) if raw.is_file() else {}
    p=data.get('probe',{});q=data.get('host',{}).get('pressure',{})
    errs,notes=engine_errors(log.read_text(encoding='utf-8',errors='replace'))
    try:
        verify_live(data['host']['source_witness'],GAME);verify_live(p['provenance'],GAME);witness=True
    except (KeyError,ValueError,TypeError,OSError) as ex:
        witness=False;errs.append(str(ex))
    after=signature();drift=sorted(k for k in before.keys()|after.keys() if before.get(k)!=after.get(k))
    ok=code==0 and exited and not errs and not drift and witness and data.get('complete') and not data.get('failures') and p.get('same_rgba') and q.get('valid_pressure') and q.get('actual_skill_pressure') and q.get('captures_during_measurement')==0
    row={'complete':bool(ok),'scope':'controlled actual combat; not a natural victory, human QA or release build','case':case,'style':style,'source_drift':drift,'live_source_verified':witness,'exit':code,'isolated_process_exited':exited,'engine_errors':errs,'engine_notes':notes,'checks':len(data.get('checks',[])),'failures':data.get('failures',[]),'cpu_before':cpu}
    for k in ['wave','guards','queue','spawns','alive_min','peak_enemies','signed_switch_tick','outlet_live_frames','transactions','selected_routes_controlled','evolutions','renderer','viewport','p95_ms','advancing_p95_ms','within_threshold','live_frames','advancing_frames','actual_route_events','real_paid_effects','visual_activity']:
        row[k]=q.get(k)
    if style!='plain':
        worn=p.get('m21_wearers',[]);combat=p.get('m21_combat_wearers',[])
        count=int(case.split(':')[0]);required=1 if style=='after' else 0
        outfit_key=lambda x:(x['id'],x['actor'],x['skin'],x['tier'],x['form'],x['neon_version'],x['light_asset'])
        if len(worn)!=count or len(combat)!=count or len({x['actor'] for x in worn})!=8 or len({x['id'] for x in worn})!=count or {x['tier'] for x in worn}!={0,1,2} or p.get('m21_postfight_wearers')!=count or any(x['neon_version']!=required for x in worn+combat) or sorted(map(outfit_key,worn))!=sorted(map(outfit_key,combat)):
            ok=False;row['complete']=False;row['failures']=row['failures']+['incomplete actual 8-role / E0–2 stick coverage']
    row['metric']=p.get('m21_head_metric',{});row['ticks']=p.get('ticks',{});row['same_rgba']=p.get('same_rgba');row['monitors']=p.get('monitors',{});row['wearers']=p.get('m21_wearers',[]);row['combat_wearers']=p.get('m21_combat_wearers',[])
    row['cpu_bins_us']={k:base.quant([c[4].get(k,0) for c in q.get('profile_live_frames',[]) if c[3]]) for k in sorted({k for c in q.get('profile_live_frames',[]) for k in c[4]})}
    row['present_ms']=base.quant([c[3]*.001 for c in p.get('intervals',[]) if c[1]]);row['render_section_ms']=base.quant([c[4]*.001 for c in p.get('intervals',[]) if c[1]])
    row['frozen_physical_ms']=base.quant([c[0] for c in p.get('freeze',[])])
    row['draw_calls']=base.quant([c[6] for c in q.get('profile_live_frames',[])])
    write(out/'verdict.json',row)
    print({k:row[k] for k in ['complete','style','case','p95_ms','advancing_p95_ms','within_threshold','checks','failures','engine_errors','source_drift']},flush=True)
    if not ok:raise RuntimeError('incomplete/source mismatch; stopped without retry: '+str(out))
    return out
def pair(original,candidate):
    a,b=[read(p) for p in (original,candidate)]
    if not (a['complete'] and b['complete'] and a['live_source_verified'] and b['live_source_verified'] and a['same_rgba'] and b['same_rgba'] and not a['source_drift'] and not b['source_drift']):raise ValueError('Missing complete official evidence')
    for key in ('case','guards','wave','queue','spawns','alive_min','signed_switch_tick','transactions','selected_routes_controlled','evolutions','renderer','viewport'):
        if a[key]!=b[key]:raise ValueError('Not equivalent controlled inputs: '+key)
    if a['monitors']['vsync']!=b['monitors']['vsync'] or a['monitors']['logical']!=b['monitors']['logical']:raise ValueError('Changed presentation settings')
    sa,sb=[read(Path(p).parent/'source-before.json') for p in (original,candidate)]
    if sa!=sb:raise ValueError('Different compiled input scope (use pre/post-release report instead)')
    ticks=sorted(a['ticks'].keys()&b['ticks'].keys(),key=int)
    if not ticks or any(a['ticks'][k]!=b['ticks'][k] for k in ticks):raise ValueError('Different business state at common ticks')
    if a['style']!=b['style'] and ({a['style'],b['style']}!={'before','after'} or a['metric']['variant']!=b['metric']['variant']):raise ValueError('Unequal outfits or multiple independent variables')
    if a['style']!='plain':
        outfit=lambda r:sorted((x['id'],x['actor'],x['skin'],x['tier'],x['form']) for x in r['wearers'])
        if len(a['wearers'])!=a['guards'] or len(b['wearers'])!=b['guards'] or outfit(a)!=outfit(b):raise ValueError('Different actual combat outfits')
    if not a['metric'].get('unique_atlases_compared_after_sample') or not b['metric'].get('unique_atlases_compared_after_sample'):raise ValueError('Missing exact post-sample geometry evidence')
    return {'case':a['case'],'styles':[a['style'],b['style']],'matching_ticks':ticks,'queue':a['queue'],'p95_ms':[a['p95_ms'],b['p95_ms']],'advance_ms':[a['advancing_p95_ms'],b['advancing_p95_ms']],'delta_ms':round(b['advancing_p95_ms']-a['advancing_p95_ms'],3),'freeze_each':True,'cross_style_visual':'intentional new lit atlas, not asserted pixel-identical' if a['style']!=b['style'] else 'within each synchronous A/B/A verified; not between separate processes'}
if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__);sub=ap.add_subparsers(dest='op',required=True)
    s=sub.add_parser('sample');s.add_argument('style',choices=['plain','before','after']);s.add_argument('cases',nargs='+');s.add_argument('--metric',choices=['original','cache'],default='original')
    c=sub.add_parser('compare');c.add_argument('original');c.add_argument('candidate');args=ap.parse_args()
    if args.op=='compare':print(json.dumps(pair(args.original,args.candidate),indent=2))
    else:
        for case in args.cases:sample(case,args.style,args.metric)
