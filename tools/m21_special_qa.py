"""New M21 receipts only, real default campaign; protect current workspace and production saves."""
import argparse, hashlib, json, os, shutil, time, uuid
from pathlib import Path
from check_assets import engine_errors
from studio_guard import desktop_lock,native_engine,run_guarded
from play_level import idle
from m20_source_gate import preflight,verify_live
ROOT=Path(__file__).resolve().parents[1];GAME=ROOT/'game';OUT=ROOT/'design/garden-guard/m21/evidence'
def run(kind,visible=True,seed=None):
    is_home=kind=='home'
    if is_home and not visible:raise ValueError('home is a real native-window art probe')
    pre=preflight(GAME);tag=uuid.uuid4().hex
    tmp=ROOT/'tmp'/('s5_m20_'+('home_edges_' if is_home else 'graduation_test_')+tag)
    dest=OUT/(kind+'-'+('native' if visible else 'headless')+'-'+tag[:8]);dest.mkdir(parents=True,exist_ok=False)
    env={k:v for k,v in os.environ.items() if not k.startswith(('GG_M','GARDEN_GUARD_REPORT','M8_','M9_','M10_','M11_','M12_','M13_','M14_','M15_','M16_','M17_','M18_','M19_','M20_','M21_'))}
    tmp.mkdir(parents=True,exist_ok=False)
    for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        f=tmp/k;f.mkdir();env[k]=str(f)
    user=tmp/'APPDATA'/'GardenGuard';user.mkdir()
    # Fictional previous-consent fixture in this fresh user dir only. No acceptance UI.
    terms=(GAME/'data/opentracks_terms.txt').read_text('utf-8-sig').strip()
    if not terms:raise ValueError('missing QA fixture terms')
    (user/'audio_terms.sha256').write_text(hashlib.sha256(terms.encode()).hexdigest(),'ascii')
    if kind=='cold':
        if not seed:raise ValueError('cold requires this run\'s previous isolated receipt')
        src=Path(seed).resolve()
        if src.name!='receipt.json' or src.parent.parent!=OUT or not src.parent.name.startswith('graduation-'):raise ValueError('not a narrowly scoped M21 fixture receipt')
        m=json.loads(src.read_bytes());prev=Path(m['isolation']).resolve()
        if not m['passed'] or prev.parent!=ROOT/'tmp' or not prev.name.startswith('s5_m20_graduation_test_'):raise ValueError('not passed synthetic bank')
        folder=prev/'APPDATA'/'GardenGuard'/'players'
        shutil.copytree(folder,user/'players');env['GG_M21_GRAD_COLD']='1'
    env['GARDEN_GUARD_REPORT_DIR']=str(dest)
    script='m21_home_test' if is_home else 'm21_graduation_test'
    game=native_engine(env.get('GODOT_BIN',r'D:\godot\Godot_v4.7.2-stable_win64_console.exe'))
    cmd=[game,'--path',str(GAME),'--script','res://tests/'+script+'.gd','--accessibility','disabled']
    if not visible:cmd+=['--headless']
    report=dest/'report.json';log=dest/'engine.log';t=time.monotonic()
    with desktop_lock():
        if not idle():raise RuntimeError('Godot already running, no start')
        rc=run_guarded(cmd+['--',str(report),'--test-user'],env=env,logfile=log,timeout=140)
        clean=idle()
    if not clean:raise RuntimeError('process did not exit cleanly; no retry')
    data=json.loads(report.read_bytes()) if report.exists() else {}
    fatal,notes=engine_errors(log.read_text('utf8'));fail=list(data.get('failures',[]));gates=[]
    if is_home:
        d=data.get('probe',{});gates=[r['gate'] for r in d.get('facings',[])]+[r['source'] for r in d.get('special_maps',[])]
        if len(gates)!=34:fail.append('not 32 real warehouse states plus two special targets')
        # No physical-door or footprint changes, nor larger geometry to pass art QA.
        ref=ROOT/'design/garden-guard/m20/evidence/battle-home-faces-final-459b0daf/m20_home_edges.json'
        historical={(a['gid'],a['sku'],a['variant']):a for a in json.loads(ref.read_bytes())['probe']['facings']}
        for a in d.get('facings',[]):
            prev=historical[(a['gid'],a['sku'],a['variant'])]
            if not a['same_footprint_and_door'] or a['road_arrival']!=prev['road_arrival'] or a['regional_slot']!=prev['regional_slot']:fail.append('changed physical layout: '+a['gid']+'/'+a['sku'])
            if a['sku']=='m18_home_neon' and a['uniform_fit_bounds']['ratio']>prev['uniform_fit_bounds']['ratio']+.0001:fail.append('warehouse enlarged: '+a['gid'])
            if a['road_cap_samples']!=33 or a['uncovered_m18']!=0:fail.append('unmasked actual road end: '+a['gid']+'/'+a['sku']+'/'+a['variant'])
            if a['uniform_fit_bounds'].get('protected_conflicts')!=0:fail.append('bad real-trace placement: '+a['gid'])

        if len(d.get('sampler',[]))!=36:fail.append('missing 32x33 global and 4x33 regional source sample lists')
    else:
        d=data.get('observed',{});gates=[v for v in d.values() if isinstance(v,dict) and v.get('schema')=='gg.formal-source/1']
        if len(gates)<(2 if kind=='cold' else 3):fail.append('missing formal G001/G300/replay or cold/second-win provenance')
        if kind=='cold':
            source_report=json.loads((src.parent/'report.json').read_bytes())
            expected=source_report.get('observed',{}).get('final_wallet')
            if expected is None or d.get('cold_wallet')!=expected:fail.append('cold wallet differs from preceding committed formal run')

    for gate in gates:
        try:verify_live(gate,GAME)
        except Exception as exc:fail.append(str(exc))
    passed=bool(data.get('complete') and rc==0 and clean and not fatal and not fail)
    result=dict(passed=passed,scope='controlled formal runtime; not a natural 300-level clear and not independent QA',kind=kind,native=visible,independent_live_gates=len(gates),preflight=pre,process_exit=rc,process_gone=clean,seconds=round(time.monotonic()-t,3),isolation=str(tmp),checks=len(data.get('checks',[])),errors=fatal,notes=notes,failures=fail,shots=sorted(p.name for p in dest.glob('*.png')))
    (dest/'receipt.json').write_text(json.dumps(result,indent=2,ensure_ascii=False),'utf8');print(dest,passed,len(fail),rc,flush=True);return dest,passed
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('case',choices=['home','graduation','cold']);p.add_argument('--headless',action='store_true');p.add_argument('--seed');a=p.parse_args()
    _,success=run(a.case,not a.headless,a.seed);raise SystemExit(0 if success else 1)
