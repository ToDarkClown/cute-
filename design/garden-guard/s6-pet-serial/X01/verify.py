"""X01 boot/restart, fresh four-directory sandbox per child. No native input broker."""
from pathlib import Path
import os,sys,shutil,json,time,hashlib
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[3]
sys.path.insert(0,str(ROOT/'tools'))
from studio_guard import desktop_lock,run_guarded
sys.path.insert(0,str(HERE.parent/'W05'))
from run import idle
CHECKS=ROOT/'tmp/checks'
PROFILE=Path('appdata/GardenGuardS1/test_garden_guard_s5/save.json')
SOURCES=['s5_app','s6_pet_menu','s5_companion_view','s5_model','s5_save_store','s5_typing_input','s5_typing_view','s5_pet_life','s6_window_glance','s6_icon_visit']
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def write(p,x):p.write_bytes((json.dumps(x,indent=2,ensure_ascii=False)+'\n').encode('utf8'))
def read(p):return json.loads(p.read_text('utf8'))
def stage(parent,mode,seed=None):
    out=parent/mode
    out.mkdir()
    env=dict(os.environ,GARDEN_GUARD_REPORT_DIR=str(out))
    for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        (out/key.lower()).mkdir()
        env[key]=str(out/key.lower())
    path=out/PROFILE
    if seed is not None:
        assert seed.is_file() and seed.resolve().is_relative_to(CHECKS.resolve()) and seed.relative_to(CHECKS).parts[0].startswith('S6-X01-')
        path.parent.mkdir(parents=True)
        if mode=='legacy':
            old=read(seed)
            s=old['settings']
            s['companion_window']=dict(s['pet_window'])
            for k in ['pet_window','typing_window','typing_scale','typing_companion_id','typing_key_feedback','typing_desk_theme','typing_feedback_level','typing_tone','typing_mute','typing_volume']:
                s.pop(k,None)
            s['typing_actor']='deepseek'
            write(path,old)
        else:
            shutil.copyfile(seed,path)
            assert sha(path)==sha(seed)
        write(out/'input.json',{'origin':seed.relative_to(CHECKS).as_posix(),'source':sha(seed),'isolated_input':sha(path)})
    target=out/'result.json'
    flags=['--position','-4096,-4096'] if mode.startswith('native') else ['--headless']
    cmd=[env.get('GODOT_BIN') or 'D:/godot/Godot_v4.7.2-stable_win64.exe','--path',str(ROOT/'game'),
         *flags,'--audio-driver','Dummy','--accessibility','disabled','--script',str(HERE/'observe.gd'),
         '--',str(target),mode,'--test-user']
    diagnostic=env.get('X01_ENGINE_TRACE')=='1'
    if diagnostic:cmd.insert(1,'--verbose')
    print('start',mode,flush=True)
    with desktop_lock():
        idle()
        code=run_guarded(cmd,env=env,logfile=out/'engine.log',timeout=90,cwd=ROOT)
        idle()
    log=(out/'engine.log').read_text('utf8',errors='replace')
    if diagnostic:
        print('\n'.join(x for x in log.splitlines() if any(k in x for k in ('X01 native','ERROR:', 'Leaked instance:', 'still in use','WARNING:')))[-1500:],flush=True)
    else:print(log[:1430], 'exit',code,'stopped',flush=True)
    if code or 'ERROR:' in log or 'WARNING:' in log or not target.exists() or read(target)['failures']:
        raise SystemExit('Inspect '+str(out))
    if mode!='probe':
        state=read(path)
        write(out/'output.json',{'profile_sha256':sha(path),'mode':state['mode'],'sequence':state['save_sequence']})
    return path

def main():
    assert sys.flags.optimize==0 and sys.argv[1] in ['probe','logic','native','matrix']
    job=sys.argv[1]
    out=CHECKS/('S6-X01-'+job+'-'+str(time.time_ns()))
    out.mkdir(parents=True)
    print(out,flush=True)
    write(out/'sources.json',{f:sha(ROOT/'game/scripts/garden_guard'/(f+'.gd')) for f in SOURCES}|{'observe':sha(HERE/'observe.gd'),'runner':sha(Path(__file__))})
    if job=='probe':
        stage(out,'probe')
    elif job=='logic':
        saved=stage(out,'write')
        typed=stage(out,'from_pet',saved)
        stage(out,'from_typing',typed)
        stage(out,'matrix',saved)
        old=stage(out,'legacy',saved)
        stage(out,'legacy_reboot',old)
    else:
        name=sys.argv[2]
        assert name.startswith('S6-X01-logic-') and name.rsplit('-',1)[-1].isdigit() and Path(name).name==name
        seed=CHECKS/name/'write'/PROFILE
        if job=='matrix':
            stage(out,'matrix',seed)
            return
        saved=stage(out,'native_pet',seed)
        stage(out,'native_typing',saved)
if __name__=='__main__':
    main()
