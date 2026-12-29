"""M15 controlled Win10 G143 measurement; held on the real campaign (test-level fixture).
No display/VSync overrides, retry loops, release export, real saves or automatic quality changes.
"""
import argparse, hashlib, json, os, time, uuid, subprocess
from pathlib import Path
import play_m14 as P
from run_m14_perf import idle_cpu
from run_m13_perf import quant, stats
from run_m12_perf import environment
from studio_guard import desktop_lock,run_guarded
from check_assets import engine_errors
ROOT=P.R
KEYS=('APPDATA','LOCALAPPDATA','TEMP','TMP')

def signature():
    paths={p for base in ['game/scripts/garden_guard','game/scenes/garden_guard'] for p in (ROOT/base).rglob('*') if p.suffix in ('.gd','.tscn','.gdshader')}
    paths.update(ROOT/p for p in ('game/project.godot','game/data/opentracks_terms.txt','game/tests/campaign_level_host.tscn','game/tests/campaign_level_host.gd','game/tests/campaign_level_fixture.gd','game/tests/m15_performance_driver.gd','game/tests/m15_performance_tracer.gd','game/tests/m14_pressure_probe.gd','game/tests/m14_native_driver.gd','game/tests/m8_pressure_probe.gd','tools/run_m15_performance.py'))
    paths.update(ROOT/p for p in ('game/data/m14/index.json','game/data/m14/levels/G143.map.bin','game/data/m14/levels/G143.packet.bin','game/tests/m67_growth.json','game/data/m14/runtime/m8_forms/manifest.json','game/data/m14/runtime/m12_forms/manifest.json','game/data/m14/runtime/m12_forms_v2/manifest.json'))
    m={p.relative_to(ROOT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(paths)}
    return dict(sha256=hashlib.sha256(json.dumps(m,sort_keys=True).encode()).hexdigest(),files=m)

def arm(n,w,mode,parent,trace=False,lean=False):
    if not P.idle():raise RuntimeError('another Godot instance exists')
    out=P.clean(parent/f'G143-W{w}-{n}-{mode}-{uuid.uuid4().hex[:10]}');out.mkdir()
    env=P.isolated(out)
    for k in list(env):
        if k.startswith(('GG_M','M8_','M9_','M10_','M11_','M12_','M13_','M14_','M15_','GARDEN_GUARD_REPORT')):env.pop(k,None)
    env.update(GG_M15_EVIDENCE=str(out),GG_M15_DEV_LEVEL='G143',GG_M15_GEOMETRY=mode,GG_M15_TIMING='1',M8_REAL_PRESSURE='1',M8_PRESSURE_DUAL=str(int(w==4)),GG_M15_TRACE=str(int(trace)),GG_M15_LEAN=str(int(lean)),M45_PRESSURE_PROFILE=str(int(not lean)),M67_FLOWER_BATCH='1',PYTHONDONTWRITEBYTECODE='1')
    synthetic_user=Path(env['APPDATA'])/'GardenGuard';synthetic_user.mkdir()
    receipt=(ROOT/'game/data/opentracks_terms.txt').read_text(encoding='utf8').strip().encode()
    (synthetic_user/'audio_terms.sha256').write_text(hashlib.sha256(receipt).hexdigest(),encoding='ascii')
    cmd=[P.engine(),'--path',str(P.PROJECT),'--log-file',str(out/'godot.log'),'--script','res://tests/m15_performance_driver.gd','--','--test-user','--qa=pressure'+str(n)]
    P.write_json(out/'input.json',dict(argv=cmd,arm=mode,wave=w,population=n,source='controlled C-growth and actual legal purchases on the player host',fresh={k:env[k] for k in KEYS}))
    with desktop_lock():
        if not P.idle():raise RuntimeError('another Godot instance detected just before launch')
        rc=run_guarded(cmd,env=env,logfile=out/'engine.log',timeout=200,cwd=P.PROJECT)
        if not P.idle():raise RuntimeError('Godot did not terminate')
    log='\n'.join(p.read_text(encoding='utf8',errors='replace') for p in (out/'engine.log',out/'godot.log') if p.exists())
    errors,notes=engine_errors(log)
    r=P.read(out/'native.json') if (out/'native.json').exists() else {}
    data=r.get('ready',{});q=data.get('pressure',{});d=data.get('measure',{})
    # Original gate requirements: actual both open states, fire/rain, fully living
    # dense team, real paid effects, no intra-recording GPU readbacks or layer probes.
    ok=bool(rc==0 and not errors and r.get('complete') and not r.get('failures') and d.get('same_rgba')
            and data.get('mode')==mode and q.get('wave')==w and q.get('guards')==q.get('alive_min')==n
            and set(q.get('outlet_live_frames',{}))=={'0','1'} and q.get('spawns',0)>=15
            and q.get('valid_pressure') and q.get('actual_skill_pressure') and q.get('flower_batch_active')
            and q.get('captures_during_measurement')==0 and (not q.get('profile_live_frames') if lean else q.get('profile_live_frames')) and q.get('advancing_frames',0)>=12
            and Path(data['actual_user_dir']).resolve()==synthetic_user.resolve())
    row=dict(evidence=out.relative_to(ROOT).as_posix(),n=n,wave=w,mode=mode,rc=rc,engine_errors=errors,environment_notes=notes,checks=len(r.get('checks',[])),failures=r.get('failures',['no native receipt']),valid=ok)
    row.update({k:q.get(k) for k in ['candidate_id','queue','renderer','viewport','transactions','evolutions','selected_routes_controlled','spawns','peak_enemies','live_frames','advancing_frames','p95_ms','advancing_p95_ms','signed_switch_tick','actual_route_events','real_paid_effects','visual_activity','last_sample_tick']})
    row.update({k:d.get(k) for k in ['same_rgba','geometry','geometry_check','larger_window','size','logical','vsync','before','after']})
    if d.get('trace_rows'):
        rows=[x[2] for x in d['trace_rows'] if x[1]>0]
        row['fine_trace']={k:{'calls':sum(x.get(k,[0,0])[0] for x in rows),'tick_us':quant([x.get(k,[0,0])[1] for x in rows]),'total_us':sum(x.get(k,[0,0])[1] for x in rows)} for k in sorted({key for x in rows for key in x})} if rows else {}
    if q.get('profile_live_frames'):row['stats']=stats(q)
    row['split_ms']={}
    for adv in (False,True):
        phase=[x for x in d.get('live_phase_rows',[]) if bool(x[1])==adv]
        row['split_ms'][str(adv)]={title:quant([x[i]*.001 for x in phase]) for i,title in enumerate(d.get('live_phase_columns',[])) if i>=2 and phase}
    row['freeze_ms']={title:quant([x[i] for x in d['frozen']]) for i,title in enumerate(d.get('frozen_columns',[])) if d.get('frozen')}
    row['budget']=33.3 if n==18 else 41.7
    row['within_budget']=ok and max(q['p95_ms'],q['advancing_p95_ms'])<=row['budget']
    P.write_json(out/'verdict.json',row)
    return row,d.get('runtime_state_signatures',{})

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--groups',nargs='+',choices=['18:2','18:4','24:2','24:4'],default=['18:2','24:4','18:4','24:2'])
    ap.add_argument('--rounds',type=int,choices=[1,2],default=2)
    ap.add_argument('--order',choices=['balanced','AB','BA'],default='balanced')
    ap.add_argument('--diagnose',action='store_true',help='two unscored diagnostics after scoring: 24/W4 call trace and 18/W2 light observer')
    a=ap.parse_args()
    if not P.idle():raise RuntimeError('Godot is in use; no launch')
    root=P.clean(ROOT/'tmp/checks'/('m15-performance-'+uuid.uuid4().hex));root.mkdir()
    sig=signature();P.write_json(root/'signature.json',sig);print(root,flush=True)
    out=dict(schema='m15-g143-native-ab/1',complete=False,scope='controlled dense battle, not natural/human QA',signature=sig['sha256'],environment=environment(),runs=[],pairs=[])
    def save():P.write_json(root/'summary.json',out)
    def stable():
        s=signature()
        if s['sha256']!=sig['sha256']:
            changed=[k for k in s['files'].keys()|sig['files'].keys() if s['files'].get(k)!=sig['files'].get(k)]
            out['drift']=changed;save();raise RuntimeError('Working tree changed while measuring: '+repr(changed))
    save()
    for rep in range(a.rounds):
        for group in a.groups:
            n,w=map(int,group.split(':'))
            order=('BA' if (rep+int(n==24)+int(w==4))%2 else 'AB') if a.order=='balanced' else (a.order if rep==0 else a.order[::-1])
            pair={}
            for mode in order:
                stable();cpu=idle_cpu()
                if cpu>65:
                    out['load_blocker']=cpu;save();raise RuntimeError('External load; stopping before launching')
                print(f'R{rep+1} W{w} {n} {mode} idle CPU {cpu}',flush=True)
                row,ticks=arm(n,w,mode,root);row['round']=rep+1;row['host_cpu_before']=cpu
                out['runs'].append(row);save();stable()
                print(row['valid'],row['p95_ms'],row['advancing_p95_ms'],row['evidence'],flush=True)
                if not row['valid']:raise RuntimeError('Invalid native measurement, NOT retried: '+repr(row['engine_errors']+row['failures']))
                pair[mode]=(row,ticks)
            (x,xa),(y,ya)=pair['A'],pair['B']
            fields=['candidate_id','queue','spawns','renderer','viewport','vsync','size','logical','transactions','evolutions','selected_routes_controlled','signed_switch_tick']
            diffs=[k for k in fields if x[k]!=y[k]];ticks=sorted(set(xa)&set(ya),key=int);bad=[k for k in ticks if xa[k]!=ya[k]]
            diff=dict(n=n,wave=w,order=order,round=rep+1,wall_delta_ms=round(y['p95_ms']-x['p95_ms'],3),advancing_delta_ms=round(y['advancing_p95_ms']-x['advancing_p95_ms'],3),matched_ticks=ticks,unequal_ticks=bad,unequal_conditions=diffs)
            out['pairs'].append(diff);save()
            if diffs or len(ticks)<5 or bad:raise RuntimeError('Non-equivalent inputs or business result; cannot compare')
    if a.diagnose:
        stable();cpu=idle_cpu()
        if cpu>65:raise RuntimeError('machine busy before fine tracer')
        trace,tt=arm(24,4,'A',root,trace=True)
        trace['host_cpu_before']=cpu
        trace['unscored']=True;out['fine_diagnostic']=trace;save();stable()
        if not trace['valid'] or not trace.get('fine_trace'):raise RuntimeError('Incomplete separate trace')
        if idle_cpu()>65:raise RuntimeError('machine busy before lean diagnostic')
        lean,_=arm(18,2,'A',root,lean=True);lean['unscored']=True
        lean['scope']='same full rich pressure and engine; no per-frame CPU bins, model hash or render-clock observer; not organic normal play'
        out['lean_diagnostic']=lean;save();stable()
        if not lean['valid']:raise RuntimeError('Incomplete separate lean observer')
    out['complete']=True;out['environment_end']=environment();save()
    return 0 if all(x['within_budget'] for x in out['runs'] if x['mode']=='B') else 3

if __name__=='__main__':raise SystemExit(main())
