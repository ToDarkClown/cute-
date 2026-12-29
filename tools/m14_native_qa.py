"""Developer-only real candidate observer; every process gets fresh four-way isolation."""
import argparse, os, sys, uuid, time
from pathlib import Path
import play_m14 as P
from studio_guard import desktop_lock,run_guarded
from check_assets import engine_errors
def once(task,count,render,slot,timeout,expected=None):
    if not P.idle():raise RuntimeError('运行中有Godot；本次不开第二个进程')
    root=P.clean(P.R/'tmp/checks'/('m14-native-'+task+'-'+uuid.uuid4().hex));root.mkdir(parents=True)
    env=P.isolated(root)
    env.update(GG_M14_PROFILE_ROOT=str(slot),GG_M14_SLOT='main',GG_M14_EVIDENCE=str(root))
    if render is not None:env['M14_PERF_RENDER']=str(render)
    pressure=task=='pressure'
    if expected:
        e=P.clean(expected)
        if e.name!='native.json' or not e.parent.name.startswith('m14-native-') or e.parent.parent!=P.R/'tmp/checks' or not e.is_file():raise ValueError('prior real QA receipt only')
        env['GG_M14_EXPECTED']=str(e)
    if pressure:env.update(GG_M14_DEV_LEVEL='G143',M8_REAL_PRESSURE='1',M45_PRESSURE_PROFILE='1',M67_FLOWER_BATCH='1',M13_PERF='1')
    report_name='pressure'+str(count) if pressure else task
    script='res://tests/m14_native_driver.gd' if pressure or task=='opening' else 'res://tests/m14_journey.gd'
    cmd=[P.engine(),'--path',str(P.PROJECT),'--log-file',str(root/'godot.log'),'--script',script,'--','--test-user','--qa='+report_name]
    P.write_json(root/'input.json',{'argv':cmd,'scope':'synthetic-rich-pressure' if pressure else 'natural-isolated','slot':str(slot),'render':render,'four_dirs':{k:env[k] for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP')}})
    print(root,flush=True)
    with desktop_lock():
        if not P.idle():raise RuntimeError('Godot running')
        rc=run_guarded(cmd,env=env,logfile=root/'engine.log',timeout=timeout,cwd=P.PROJECT)
        if not P.idle():raise RuntimeError('Godot did not exit')
    errors,notes=engine_errors((root/'engine.log').read_text('utf8',errors='replace')+'\n'+((root/'godot.log').read_text('utf8',errors='replace') if (root/'godot.log').is_file() else ''))
    result=P.read(root/'native.json') if (root/'native.json').is_file() else {}
    P.write_json(root/'verdict.json',dict(exit_code=rc,engine_errors=errors,environment_notes=notes,observer_complete=result.get('complete',False),failures=result.get('failures',['no receipt'])))
    return (0 if rc==0 and not errors and result.get('complete') and not result.get('failures') else 1,root)
def main(argv=None):
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument('task',choices=('pressure','opening','course','resume','loss','assets'))
    a.add_argument('--count',type=int,choices=(18,24),default=18);a.add_argument('--render',type=int,choices=(0,1),default=None)
    a.add_argument('--slot',help='existing generated profile-<uuid> under tmp/m14-profiles; never points to user files')
    a.add_argument('--expected',type=Path,help='prior native.json for assets/reopen proof; never drives a player save')
    a.add_argument('--timeout',type=int,default=290)
    q=a.parse_args(argv)
    if not 1<=q.timeout<=900:a.error('short tests only')
    if q.slot:
        import re
        if not re.fullmatch('profile-[a-f0-9]{32}',q.slot):a.error('invalid slot')
        slot=P.clean(P.STORE/q.slot)
        if P.clean(slot/P.MARK).read_bytes()!=P.NAMESPACE.encode('ascii'):a.error('missing slot marker')
    else:slot=P.new_slot()
    return once(q.task,q.count,q.render,slot,q.timeout,q.expected)[0]
if __name__=='__main__':raise SystemExit(main())
