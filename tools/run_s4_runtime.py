"""Run S4 tests in isolated user directories, reject engine script errors and stale reports."""
import argparse,json,os,subprocess,time
from pathlib import Path
from check_assets import engine_errors
ROOT=Path(__file__).resolve().parents[1]
GODOT='E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
def run(name,visible=False,extra=(),timeout=240,project=None):
    runtime=ROOT/'tmp'/('s4_'+name+'_'+str(time.time_ns()));runtime.mkdir(parents=True)
    env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
        d=runtime/key.lower();d.mkdir();env[key]=str(d)
    report=ROOT/'tmp/checks'/(name+'.json');report.parent.mkdir(exist_ok=True);report.unlink(missing_ok=True)
    cmd=[GODOT,'--path',str(project or ROOT/'game'),'--script','res://tests/'+name+'.gd']
    if not visible:cmd.append('--headless')
    cmd+=['--',str(report),*extra]
    result=subprocess.run(cmd,env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
    output=result.stdout+result.stderr;(runtime/'engine.log').write_text(output,'utf8');fatal,notes=engine_errors(output)
    if result.returncode or fatal:raise RuntimeError(output[-6000:])
    print(output[-5000:],flush=True)
    if report.exists():
        data=json.loads(report.read_text('utf8'))
        if data.get('failures'):raise RuntimeError(str(data['failures']))
    return runtime
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('name',nargs='?',default='s4_smoke');p.add_argument('--visible',action='store_true');p.add_argument('--timeout',type=int,default=240);a=p.parse_args();run(a.name,a.visible,timeout=a.timeout)
