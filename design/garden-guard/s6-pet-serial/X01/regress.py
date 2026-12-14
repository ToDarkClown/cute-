"""X01 historical behavior gates; no source edits or policy overrides."""
from pathlib import Path
import json, os, sys, time, subprocess
from verify import ROOT, idle, desktop_lock
os.environ.setdefault('GODOT_BIN', 'D:/godot/Godot_v4.7.2-stable_win64.exe')
from run_s5_runtime import run
from check_s5 import S5Checker


# s5_pet_regression_test is a Windows-HWND-only gate, never run it headless.
TESTS = ('s6_typing_actors_test', 's5_audio_settings_test', 's5_pet_life_test', 's5_pet_furniture_test', 's6_pet_desktop_test',
         's6_pet_travel_test', 's6_pet_routes_test', 's6_pet_intent_test',
         's6_pet_furniture_gate_test')

def main():
    output = ROOT / 'tmp/checks' / ('S6-X01-regression-'+str(time.time_ns()))
    output.mkdir()
    print(output, flush=True)
    os.environ['P01_POST_HELPER'] = str(ROOT / 'design/garden-guard/s6-pet-serial/P01/post_p01.py')
    os.environ['P01_PYTHON'] = sys.executable
    outcomes = {}
    for test in TESTS:
        d = output / test
        os.environ['GARDEN_GUARD_REPORT_DIR'] = str(d)
        with desktop_lock():
            idle()
            run(test,timeout=110)
            idle()
        data = json.loads((d/(test+'.json')).read_text('utf8'))
        outcomes[test] = {'exit':0,'assertions':data.get('assertions',data.get('checks')),'failures':data.get('failures',[])}
        print(test,'exited', outcomes[test]['assertions'],flush=True)
    (output/'outcomes.json').write_text(json.dumps(outcomes,indent=2)+'\n','utf8')
    os.environ['GARDEN_GUARD_REPORT_DIR'] = str(output / 'plan')
    os.environ['PYTHON_BIN'] = sys.executable
    with desktop_lock():
        idle()
        result = subprocess.run(['powershell','-NoProfile','-File',str(ROOT/'tools/check.ps1'),
                                 '-Godot',os.environ['GODOT_BIN'],'-Report',str(output/'asset_check.json')],
                                cwd=ROOT, stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
        (output/'gate.log').write_bytes(result.stdout)
        print('check.ps1 exit',result.returncode,flush=True)
        idle()
        formal = json.loads((output/'asset_check.json').read_text('utf8'))
        print('formal issues',formal['errors'],flush=True)
        # Separate inspection only when the formal preflight is blocked.
        if not formal['ok']:
            if any(x['code'].startswith('godot') for x in formal['errors']):
                raise RuntimeError('engine gate error, no retry')
            inspector = S5Checker(ROOT)
            inspector.check_sources()
            inspector.check_document()
            inspector.check_profile()
            if not inspector.errors:
                idle()
                inspector.inspect_s3(os.environ['GODOT_BIN'], ROOT/'game')
                idle()
            (output/'isolated-assets.json').write_text(json.dumps({'stages':inspector.stages,'errors':inspector.errors},indent=2)+'\n','utf8')
            print('separate godot inspection',inspector.stages.get('godot'),inspector.errors,flush=True)
            if inspector.errors:
                raise RuntimeError('independent engine inspection failed')
    print('Godot stopped. Isolated regression finished; separate formal exit',result.returncode,flush=True)
    return result.returncode
if __name__=='__main__':
    raise SystemExit(main())
