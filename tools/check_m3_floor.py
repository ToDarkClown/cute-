"""Check actual S/P spawn queues without a window, production profile or writes to game data."""
import argparse
import json
import os
import time
from pathlib import Path
import play_m3
import run_s5_runtime as rt

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('part',choices=('all','s','p','control','stress'),nargs='?',default='all')
    ap.add_argument('--timeout',type=int,default=180)
    a=ap.parse_args()
    if not 20 <= a.timeout <= 300: ap.error('bounded per-process timeout: 20..300s')
    exe=next((p for p in (Path(rt.GODOT),Path('D:/godot/Godot_v4.7.2-stable_win64_console.exe')) if p.is_file()),None)
    if exe is None: ap.error('set GODOT_BIN to Godot 4.7.2 console executable')
    rt.GODOT=str(exe)
    base=rt.ROOT/'tmp/checks'/('m3-floor-'+str(time.time_ns()));base.mkdir(parents=True)
    print(base,flush=True)
    summary={}
    for part in (('s','p','control','stress') if a.part=='all' else (a.part,)):
        if not play_m3.idle(): raise RuntimeError('Godot still running; no test started')
        out=base/part;os.environ['GARDEN_GUARD_REPORT_DIR']=str(out)
        try:
            rt.run('m3_floor_test',False,['--preview','--rework','--floor-part='+part],timeout=a.timeout)
        finally:
            if not play_m3.idle(): raise RuntimeError('Godot did not exit; stop')
        r=json.loads((out/'m3_floor_test.json').read_text(encoding='utf-8'))
        if not r['assertions'] or r['failures']: raise RuntimeError('assertions missing/failed')
        summary[part]={'models':r['models'],'assertions':r['assertions'],'comparisons':len(r['rows']),'stress':r['stress']}
        (base/'summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2),encoding='utf-8')
    return 0

if __name__=='__main__': raise SystemExit(main())
