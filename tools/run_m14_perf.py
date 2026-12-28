"""M14 native render-only paired sample. Failures and failed budgets are evidence, not auto-retried."""
import argparse, ctypes, hashlib, json, math, os, sys, time
from pathlib import Path
import m14_native_qa as native
import play_m14 as launch
from run_m13_perf import quant, stats
from run_m12_perf import environment

ROOT=Path(__file__).resolve().parents[1]
def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def tested_signature():
    # Include every M14 runtime source, all shared immediate scene/actor logic, the fixture and probes.
    paths=set((ROOT/'game/scripts/garden_guard/m14').rglob('*.gd'))
    paths.update((ROOT/'game/scripts/garden_guard').glob('*.gd'))
    for f in ('game/tests/m8_pressure_probe.gd','game/tests/m14_pressure_probe.gd','game/tests/m14_native_driver.gd','game/tests/m14_developer_host.gd','game/tests/m14_developer_host.tscn','tools/m14_native_qa.py','tools/run_m14_perf.py','tools/play_m14.py'):
        paths.add(ROOT/f)
    hashes={p.relative_to(ROOT).as_posix():digest(p) for p in sorted(paths) if p.is_file()}
    return {'files':hashes,'sha256':hashlib.sha256(json.dumps(hashes,sort_keys=True).encode()).hexdigest()}
def idle_cpu():
    from ctypes import wintypes as w
    def read():
        data=[w.FILETIME() for _ in range(3)]
        if not ctypes.windll.kernel32.GetSystemTimes(*(ctypes.byref(x) for x in data)):raise OSError('GetSystemTimes')
        return [x.dwHighDateTime*(1<<32)+x.dwLowDateTime for x in data]
    a=read();time.sleep(1.3);b=read()
    i,k,u=[y-x for x,y in zip(a,b)]
    return round(100*(1-i/max(1,k+u)),1)
def write(path,data):
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2),'utf-8')
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--pairs',nargs='+',choices=['18:2','18:4','24:2','24:4'],default=['18:2','24:4','18:4','24:2'])
    ap.add_argument('--repeat',choices=[1,2],default=1,type=int)
    ap.add_argument('--order',choices=['balanced','AB','BA'],default='balanced')
    args=ap.parse_args()
    if not launch.idle():raise RuntimeError('Godot already running; no launch.')
    out=ROOT/'tmp/checks'/('m14-perf-'+str(time.time_ns()));out.mkdir()
    full=tested_signature();write(out/'signature.json',full)
    result={'complete':False,'schema':'m14-render-native-ab/1','render_only':True,'root':str(out.relative_to(ROOT)),'signature':full['sha256'],'environment':environment(),'runs':[],'pairs':[]}
    write(out/'summary.json',result);print(out,flush=True)
    for rep in range(args.repeat):
        for k in args.pairs:
            n,wave=map(int,k.split(':'))
            order=(('AB' if (rep+int(n==24)+int(wave==4))%2==0 else 'BA') if args.order=='balanced' else args.order)
            pair={}
            for mode in order:
                if not launch.idle():raise RuntimeError('Another Godot instance detected')
                now=tested_signature()
                if now['sha256']!=full['sha256']:
                    change=[k for k in now['files'].keys()|full['files'].keys() if now['files'].get(k)!=full['files'].get(k)]
                    write(out/'source-drift.json',change)
                    raise RuntimeError('Source drift; preserve completed arms separately: '+repr(change))
                cpu=idle_cpu()
                if cpu>65:
                    write(out/'load-blocker.json',dict(cpu_percent=cpu,n=n,wave=wave,mode=mode))
                    raise RuntimeError('Machine not idle; no further samples.')
                os.environ['M8_PRESSURE_DUAL']=str(int(wave==4))
                # The real QA launcher deliberately sanitizes the rest (profiling, native flowers) for BOTH arms.
                print(f'START {n=} {wave=} {mode=} host_idle_cpu={cpu}',flush=True)
                rc,folder=native.once('pressure',n,int(mode=='B'),launch.new_slot(),220)
                verdict=launch.read(folder/'verdict.json') if (folder/'verdict.json').is_file() else {}
                raw=launch.read(folder/'native.json') if (folder/'native.json').is_file() else {}
                v=raw.get('ready',{});q=v.get('pressure',{});d=v.get('m14_measure',{});frames=q.get('profile_live_frames',[])
                valid=(rc==0 and raw.get('complete') and not raw.get('failures') and not verdict.get('engine_errors') and d.get('same_rgba') and d.get('arm')==mode and q.get('guards')==n and q.get('alive_min')==n and q.get('wave')==wave and q.get('valid_pressure') and q.get('actual_skill_pressure') and q.get('flower_batch_active') and q.get('spawns',0)>=15 and q.get('advancing_frames',0)>=12 and set(q.get('outlet_live_frames',{}))=={'0','1'} and q.get('captures_during_measurement')==0 and frames)
                row={'rep':rep+1,'mode':mode,'n':n,'wave':wave,'valid':bool(valid),'evidence':folder.relative_to(ROOT).as_posix(),'idle_cpu_before':cpu,'returncode':rc,'engine_errors':verdict.get('engine_errors'),'observer_failures':raw.get('failures'),'same_rgba':d.get('same_rgba'),'render_counters':d.get('render_counters'),'phase_columns':d.get('live_phase_columns'),'phase_us':{},'mem_pre':d.get('memory_pre_fixture'),'mem_post':d.get('memory_post_fixture')}
                for key in ('candidate_id','renderer','viewport','wave','guards','queue','spawns','transactions','evolutions','selected_routes_controlled','p95_ms','advancing_p95_ms','actual_route_events','real_paid_effects','visual_activity','last_sample_tick'):row[key]=q.get(key)
                if frames:row['stats']=stats(q)
                phase=d.get('live_phase_rows',[])
                for step,name in [(0,'zero'),(1,'advance')]:
                    rows=[r for r in phase if r[1]==bool(step)]
                    row['phase_us'][name]={name_:quant([r[index] for r in rows]) for name_,index in [('pre_to_pre',2),('last_post_to_pre',3),('pre_to_post',4)]}
                frozen=d.get('frozen_twelve',[])
                row['frozen_ms']={k:quant([r[i] for r in frozen]) for i,k in enumerate(d.get('frozen_columns',[]))}
                row['budget']=33.3 if n==18 else 41.7
                row['advancing_budget_pass']=bool(valid and q['advancing_p95_ms']<=row['budget'])
                row['total_and_advancing_pass']=bool(valid and max(q['p95_ms'],q['advancing_p95_ms'])<=row['budget'])
                result['runs'].append(row);pair[mode]=(row,d);write(out/'summary.json',result)
                print('FINISH',n,wave,mode,row['valid'],row['p95_ms'],row['advancing_p95_ms'],row['evidence'],flush=True)
                if not valid:raise RuntimeError('Native fixture/visual/engine failure. Receipt retained; no automatic repeat.')
                if tested_signature()['sha256']!=full['sha256']:raise RuntimeError('Sources changed during measurement; do not compare/sign this arm.')
            (a,da),(b,db)=pair['A'],pair['B']
            keys=('candidate_id','renderer','viewport','queue','spawns','transactions','evolutions','selected_routes_controlled')
            diff=[k for k in keys if a[k]!=b[k]]
            x=da['runtime_state_signatures'];y=db['runtime_state_signatures'];common=sorted(set(x)&set(y),key=int);mismatch=[t for t in common if x[t]!=y[t]]
            comp={'n':n,'wave':wave,'rep':rep+1,'identical_inputs':not diff,'different_inputs':diff,'matched_ticks':common,'different_ticks':mismatch,'wall_delta_ms':round(b['p95_ms']-a['p95_ms'],3),'advance_p95_delta_ms':round(b['advancing_p95_ms']-a['advancing_p95_ms'],3)}
            result['pairs'].append(comp);write(out/'summary.json',result)
            if diff or len(common)<5 or mismatch:raise RuntimeError('A/B model inputs or trajectories mismatch; no performance claim.')
    result['complete']=True;result['environment_end']=environment();write(out/'summary.json',result)
    return 0 if all(row['total_and_advancing_pass'] for row in result['runs'] if row['mode']=='B') else 3
if __name__=='__main__':raise SystemExit(main())
