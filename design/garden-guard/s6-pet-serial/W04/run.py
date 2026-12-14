"""W04 geometry probe only. No game, Explorer, real desktop, menu or save IO."""
from pathlib import Path
import sys, time, os, json, hashlib
from reducer import synthetic

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[3]

def main():
    if sys.flags.optimize or sys.argv[1:] not in (['--synthetic','--test-user'],['--private','--test-user']):
        raise SystemExit('Choose --synthetic or --private and pass --test-user. Do not disable assertions.')
    out=ROOT/'tmp/checks'/('S6-W04-probe-'+str(time.time_ns()))
    out.mkdir(parents=True)
    print(out,flush=True)
    for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        (out/key.lower()).mkdir()
        os.environ[key]=str(out/key.lower())
    def write(name,value):
        (out/name).write_bytes((json.dumps(value,sort_keys=True,indent=2,allow_nan=False)+'\n').encode('utf8'))
    source=['run.py','reducer.py','private_list.py','../W02/lab.py','../W02/policy.py']
    write('sources.json',{k:hashlib.sha256((HERE/k).read_bytes()).hexdigest() for k in source})
    offline=synthetic()
    write('synthetic.json',offline)
    print('negative control, fail-closed cases:',len(offline['rejections']),flush=True)
    if sys.argv[1]=='--synthetic':
        return
    from private_list import probe
    result=probe()
    write('native.json',result)
    print('lab',result.get('dpi'),result.get('count'),result.get('timings'),'cleanup',result.get('desktop_closed'),
          result.get('thread_detached'),'reason',result.get('error'),result.get('unavailable'),flush=True)
    assert not result.get('error') and result.get('desktop_closed',True)
    if result.get('unavailable'):
        raise SystemExit(3)
    assert result['thread_detached'] and result['desktop_closed'] and result['dpi_restored']
    assert result['created']==result['destroyed'] and result['own_list_removed'] and result['blank_slot_freed']
    assert result['geometry_unchanged'] and result['focus_tests']>0
    print('own windows',result['created'],result['destroyed'],'private list removed; focus guards',result['focus_tests'])

if __name__=='__main__':
    main()
