"""W02 only. Independent geometry probe, no application entry or native bridge."""
from pathlib import Path
import json, hashlib, time, sys, os
from policy import run_pure

HERE=Path(__file__).resolve().parent
BASE=HERE.parents[3]
def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def report(out,name,payload):
    (out/name).write_bytes((json.dumps(payload,indent=2,sort_keys=True,allow_nan=False)+'\n').encode('utf8'))

def main():
    out=BASE/'tmp/checks'/('S6-W02-probe-'+str(time.time_ns()))
    out.mkdir(parents=True)
    print(out,flush=True)
    for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        (out/key.lower()).mkdir()
        os.environ[key]=str(out/key.lower())
    report(out,'sources.json',{name:sha(HERE/name) for name in ('run.py','policy.py','lab.py')})
    simulated=run_pure()
    report(out,'synthetic.json',simulated)
    print('filter, lifecycle, DPI fixtures:',len(simulated['filters']),len(simulated['invalidation']),len(simulated['coordinate_fixtures']),flush=True)
    if sys.argv[1:]==['--synthetic','--test-user']:
        return
    assert sys.argv[1:]==['--private','--test-user'] and sys.flags.optimize==0
    import lab
    native=lab.run()
    report(out,'native.json',native)
    print('own windows created / removed:',native.get('created'),native.get('destroyed'),'desktop closed:',native.get('desktop_closed'),'cleanup_error',native.get('close_error'),'detached',native.get('thread_detached'),'unaware',native.get('samples',{}).get('unaware_control'),flush=True)
    print('skips',native.get('skipped'),'blocked',native.get('unavailable'),'error',native.get('error'),'cost',native.get('timings'))
    assert not native.get('error') and native.get('desktop_closed', True)
    assert native.get('created')==native.get('destroyed')
    if native.get('unavailable'):
        raise SystemExit(3)
    assert native['thread_detached'] and native['dpi_restored'] and native['focus_tests']>0 and native['closed']=='gone'

if __name__=='__main__':
    main()
