"""M13 Windows serial live performance. Compare actual candidate A/B/BA; never re-run a failed arm."""
import argparse, collections, hashlib, json, math, os, subprocess, sys, time
from pathlib import Path
from run_m12_perf import environment
from run_m11_pressure_suite import CHECKS, ROOT, require_idle, engine_errors
from m12_effective import model_signature
from m13_generate_session import ensure
from m12_v2_asset_guard import verify as approved_art

def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def signature():
    extra=[ROOT/'game/scripts/garden_guard/m13',ROOT/'game/tests/m13_pressure_extra.gd',
           ROOT/'game/tests/m13_play.gd',ROOT/'game/tests/m8_pressure_probe.gd',ROOT/'game/tests/m12_forms_v2/manifest.json',
           ROOT/'tools/play_m13.py',ROOT/'tools/run_m13_perf.py']
    files=[f for e in extra for f in (list(e.rglob('*.gd')) if e.is_dir() else [e])]
    return {'model':model_signature(),'generated':ensure(),'files':{p.relative_to(ROOT).as_posix():digest(p) for p in sorted(files)}}

def quant(seq):
    a=sorted(seq)
    if not a:return {'n':0}
    return {**{k:round(a[math.ceil((len(a)-1)*v)],4) for k,v in [('p50',.5),('p95',.95),('p99',.99)]},'n':len(a),'max':round(a[-1],4),'mean':round(sum(a)/len(a),4)}

def stats(q):
    rows=q['profile_live_frames']
    ticks=collections.Counter();per=[];advance=[];zero=[]
    for a,b in zip(rows,rows[1:]):
        step=int(b[0]-a[0]);ticks[step]+=1
        if step>0:
            advance.append(b[2]);per.append(b[4].get('native_model',0)/1000/step)
        else:zero.append(b[2])
    return {'wall_ms':quant([r[2] for r in rows]),'advance_ms':quant([r[2] for r in rows if r[3]]),'zero_ms':quant(zero),'measured_ticks_per_frame':dict(ticks),
        'model_per_tick_ms':quant(per),'duration_method':'per advancing frame native_model/delta tick; first raw frame excluded if no previous tick',
        'cpu_frame_ms':{k:quant([r[4].get(k,0)/1000 for r in rows]) for k in sorted({k for r in rows for k in r[4]})},
        'engine_process_ms':quant([r[5] for r in rows]),'draw_calls':quant([r[6] for r in rows]),'primitives':quant([r[7] for r in rows])}

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--guards',type=int,nargs='+',choices=(18,24),default=[18,24])
    ap.add_argument('--waves',type=int,nargs='+',choices=(2,4),default=[2,4])
    ap.add_argument('--repeats',type=int,choices=(1,2),default=1)
    a=ap.parse_args();require_idle();approved_art();stable=signature()
    out=CHECKS/('m13-pressure-paired-'+str(time.time_ns()));out.mkdir()
    r={'schema':'m13-native-ab/1','version':stable,'environment':environment(),'completed':False,'runs':[],'pairs':[]}
    def save(): (out/'results.json').write_text(json.dumps(r,ensure_ascii=False,indent=2),'utf-8')
    save(); print(out,flush=True)
    for rep in range(a.repeats):
        for n in a.guards:
            for wave in a.waves:
                arms='AB' if (rep+(n==24)+(wave==4))%2==0 else 'BA'
                pair={}
                for arm in arms:
                    require_idle()
                    if signature()!=stable: raise RuntimeError('Changed sources before run; stop, no mixed claims')
                    env=os.environ.copy()
                    for key in ('M45_CACHE_ROAD','M8_LAYER_DIAG','M67_LAYER_DIAG','M8_NATIVE_ACTION','M8_PRESSURE_CENTER','M8_PRESSURE_DUAL','M8_PRESSURE_LEGACY_MATCH','M67_FLOWER_COMPARE','M12_PERF_COMPARE'):
                        env.pop(key,None)
                    env.update(PYTHONDONTWRITEBYTECODE='1',M8_REAL_PRESSURE='1',M45_PRESSURE_PROFILE='1',M67_FLOWER_BATCH='1',M13_PERF=str(int(arm=='B')))
                    if wave==4:env['M8_PRESSURE_DUAL']='1'
                    cmd=[sys.executable,'-B','-X','utf8','tools/play_m13.py','G143','--check','m13-pressure'+str(n)]
                    before=set(CHECKS.glob('m13-live-G143-*'))
                    print('START',rep+1,n,wave,arm,flush=True)
                    with (out/f'r{rep+1}-{n}-W{wave}-{arm}.log').open('wb') as fp:
                        try: p=subprocess.run(cmd,cwd=ROOT,env=env,stdout=fp,stderr=subprocess.STDOUT,timeout=255)
                        finally: require_idle()
                    dirs=set(CHECKS.glob('m13-live-G143-*'))-before
                    if len(dirs)!=1:raise RuntimeError('Ambiguous native output')
                    folder=dirs.pop();receipt=folder/'m13_play.json';eng=folder/'m13_play.engine.log'
                    raw=json.loads(receipt.read_bytes()) if receipt.exists() else {}
                    d=raw.get('ready',{});diag=d.get('m13_measure',{});q=d.get('pressure',{})
                    err=engine_errors(eng.read_text('utf8',errors='replace'))[0] if eng.exists() else ['missing engine log']
                    good=bool(not p.returncode and raw.get('complete') and not raw.get('failures') and not err and diag.get('optimized')==(arm=='B') and diag.get('same_rgba') and diag.get('model_path','').endswith('m13/generated/session.gd') and q.get('guards')==n and q.get('alive_min')==n and q.get('wave')==wave and q.get('valid_pressure') and q.get('actual_skill_pressure') and q.get('flower_batch_active') and q.get('spawns',0)>=15 and q.get('advancing_frames',0)>=12 and len(q.get('outlet_live_frames',{}))==2 and q.get('captures_during_measurement')==0 and signature()==stable)
                    budget=33.3 if n==18 else 41.7
                    keys=('candidate_id','renderer','viewport','wave','guards','queue','spawns','transactions','evolutions','selected_routes_controlled','p95_ms','advancing_p95_ms','live_frames','advancing_frames','actual_route_events','real_paid_effects','visual_activity')
                    row={k:q.get(k) for k in keys}
                    row.update(rep=rep+1,arm=arm,n=n,expected_wave=wave,valid=good,within_target=bool(good and q['advancing_p95_ms']<=budget),threshold_ms=budget,diag=diag,
                        native_evidence=folder.relative_to(ROOT).as_posix(),engine_errors=err,failures=raw.get('failures',[]),rc=p.returncode,stats=stats(q) if q.get('profile_live_frames') else {})
                    r['runs'].append(row);pair[arm]=row;save()
                    print('FINISH',n,wave,arm,good,row['p95_ms'],row['advancing_p95_ms'],row['native_evidence'],flush=True)
                    if not good:raise RuntimeError('Invalid trial; preserved logs, refusing further runs')
                A,B=pair['A'],pair['B']
                keys=('candidate_id','renderer','viewport','wave','guards','queue','spawns','transactions','evolutions','selected_routes_controlled')
                same=all(A[k]==B[k] for k in keys)
                x=A['diag']['state_signatures'];y=B['diag']['state_signatures'];common=sorted(x.keys()&y.keys(),key=int);mismatch=[t for t in common if x[t]!=y[t]]
                comp={'n':n,'wave':wave,'rep':rep+1,'same_inputs':same,'matched_ticks':common,'state_differences':mismatch,
                    'delta_advancing_p95_ms':round(B['advancing_p95_ms']-A['advancing_p95_ms'],4),'delta_model_mean_per_tick_ms':round(B['stats']['model_per_tick_ms']['mean']-A['stats']['model_per_tick_ms']['mean'],4)}
                r['pairs'].append(comp);save()
                if not same or len(common)<5 or mismatch:raise RuntimeError('Different inputs or trajectory; do not credit optimization')
    r['completed']=True;r['environment_end']=environment();save()
    return 0 if all(x['within_target'] for x in r['runs'] if x['arm']=='B') else 1
if __name__=='__main__': raise SystemExit(main())
