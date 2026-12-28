"""Serial real-window G017, G299, G200 and G201 short observations; no Godot processes in parallel."""
import argparse,os,sys,time,uuid,json
import play_m14 as P
from studio_guard import desktop_lock, run_guarded
from check_assets import engine_errors
def run(gid,arm):
    if not P.idle():raise RuntimeError('Another Godot instance: do not start.')
    root=P.clean(P.R/'tmp/checks'/('m14-scene-'+gid+'-'+uuid.uuid4().hex));root.mkdir(parents=True)
    env=P.isolated(root);env.update(GG_M14_DEV_LEVEL=gid,GG_M14_PROFILE_ROOT=str(P.new_slot()),GG_M14_SLOT='main',GG_M14_EVIDENCE=str(root),M14_PERF_RENDER=arm)
    cmd=[P.engine(),'--path',str(P.PROJECT),'--log-file',str(root/'godot.log'),'--script','res://tests/m14_scene_perf.gd','--','--test-user','--qa=scene-perf']
    P.write_json(root/'input.json',{'argv':cmd,'scope':'source native candidate, normal C budget, controlled wave; not human or victory','render':arm,'four_dirs':{k:env[k] for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP')}})
    with desktop_lock():
        if not P.idle():raise RuntimeError('Godot running')
        rc=run_guarded(cmd,env=env,logfile=root/'engine.log',timeout=110,cwd=P.PROJECT)
        if not P.idle():raise RuntimeError('Godot did not exit')
    err,notes=engine_errors((root/'engine.log').read_text('utf8',errors='replace')+'\n'+(root/'godot.log').read_text('utf8',errors='replace'))
    r=P.read(root/'native.json') if (root/'native.json').exists() else {}
    ok=not rc and not err and r.get('complete') and not r.get('failures')
    verdict={'valid':bool(ok),'rc':rc,'engine_errors':err,'environment_notes':notes,'failures':r.get('failures',['missing receipt'])}
    P.write_json(root/'verdict.json',verdict)
    print(gid,arm,root,verdict,'advancing',r.get('ready',{}).get('advancing',{}).get('p95'),flush=True)
    if not ok:raise RuntimeError('Stop on failed native arm; see verdict and logs.')
def main():
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument('--maps',nargs='+',choices=['G017','G299','G200','G201'],default=['G017','G299','G200','G201'])
    a.add_argument('--paired',action='store_true')
    q=a.parse_args()
    for i,gid in enumerate(q.maps):
        for arm in (('01' if i%2==0 else '10') if q.paired else '1'):run(gid,arm)
if __name__=='__main__':main()
