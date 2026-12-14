"""X03: Win10 S6 tests on our own private, non-switched desktop.
No live desktop or input hooks. Explicit --test-user, dummy sound and fresh profiles.
Do not retry a failure or timeout until the cause has been identified.
"""
from pathlib import Path
import ctypes as C
from ctypes import wintypes as W
import json, hashlib, os, time, sys, subprocess, secrets, shutil, msvcrt
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[3]
sys.path.insert(0,str(ROOT/'tools'))
from studio_guard import desktop_lock, native_engine, check_memory
sys.path.insert(0,str(HERE.parent/'W05'))
from run import idle

EXE=native_engine(os.environ.get('GODOT_BIN') or 'D:/godot/Godot_v4.7.2-stable_win64.exe')
BASE=ROOT/'tmp/checks'
PROFILE=Path('appdata/GardenGuardS1/test_garden_guard_s5/save.json')
D=W.DWORD
P=C.c_void_p
S=W.LPWSTR
B=W.BOOL
K=C.WinDLL("kernel32",use_last_error=True)
U=C.WinDLL("user32",use_last_error=True)
def api(lib,name,out,*args):
    fn=getattr(lib,name)
    fn.argtypes=args
    fn.restype=out
    return fn
class StartupInfo(C.Structure):
    _fields_=[("cb",D),("reserved",S),("desktop",S),("title",S),
              ("x",D),("y",D),("sx",D),("sy",D),("nx",D),("ny",D),("fill",D),("flags",D),
              ("show",W.WORD),("count",W.WORD),("bytes",P),("fin",P),("fout",P),("ferr",P)]
class ProcInfo(C.Structure):
    _fields_=[("process",P),("thread",P),("pid",D),("tid",D)]
create=api(U,'CreateDesktopW',P,S,P,P,D,D,P)
close_desktop=api(U,'CloseDesktop',B,P)
start=api(K,'CreateProcessW',B,S,S,P,P,B,D,P,S,C.POINTER(StartupInfo),C.POINTER(ProcInfo))
wait=api(K,'WaitForSingleObject',D,P,D)
query=api(K,'GetExitCodeProcess',B,P,C.POINTER(D))
kill_own=api(K,'TerminateProcess',B,P,D)
close=api(K,'CloseHandle',B,P)
def dump(path,data):
    path.write_bytes((json.dumps(data,ensure_ascii=False,indent=2)+'\n').encode('utf8'))
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def read(path):
    return json.loads(path.read_text('utf8'))

def launch(cmd,env,out,timeout):
    """Use explicit lpDesktop rather than an inherited/default desktop or --position."""
    assert Path(EXE).is_file() and '--test-user' in cmd and 0<timeout<=160
    name='S6_X03_'+secrets.token_hex(16)
    env['S6_PRIVATE_DESKTOP']=name
    env_block=C.create_unicode_buffer(''.join(k+'='+v+'\0' for k,v in sorted(env.items(),key=lambda kv:kv[0].upper()))+'\0')
    C.set_last_error(0)
    desk=create(name,None,None,0,0x83,None)
    code=C.get_last_error()
    if not desk or code==183:
        if desk:close_desktop(desk)
        raise OSError('cannot reserve private desk; no fallback',code)
    p=ProcInfo()
    evidence={'command':cmd,'explicit_private_desktop':True,'display_switched':False,
              'keys_connected':False,'real_user_save':False}
    try:
        with (out/'engine.log').open('wb') as log,open(os.devnull,'rb') as source:
            si=StartupInfo()
            si.cb=C.sizeof(si)
            si.desktop=name
            si.flags=0x100
            si.fin=msvcrt.get_osfhandle(source.fileno())
            si.ferr=si.fout=msvcrt.get_osfhandle(log.fileno())
            check_memory()
            for h in (si.fout,si.fin):os.set_handle_inheritable(h,True)
            if not start(EXE,C.create_unicode_buffer(subprocess.list2cmdline(cmd)),None,None,True,
                         0x08000400,env_block,str(ROOT),C.byref(si),C.byref(p)):
                raise C.WinError(C.get_last_error())
            try:
                evidence['engine_pid']=p.pid
                for h in (si.fout,si.fin):os.set_handle_inheritable(h,False)
                started=time.monotonic()
                while True:
                    ret=wait(p.process,1000)
                    if ret==0: break
                    if ret!=258:raise C.WinError(C.get_last_error())
                    check_memory()
                    if time.monotonic()-started>timeout:
                        raise TimeoutError('X03 exceeded guard; no retry')
                    log_text=(out/'engine.log').read_text('utf8',errors='replace')
                    if 'SCRIPT ERROR:' in log_text and time.monotonic()-started>6:
                        raise RuntimeError('GDScript error; evidence retained, stop')
                exit_code=D()
                if not query(p.process,C.byref(exit_code)):raise C.WinError(C.get_last_error())
                evidence.update(exit_code=exit_code.value,engine_exited=True,elapsed=round(time.monotonic()-started,3))
            except BaseException:
                if wait(p.process,0)==258:
                    if not kill_own(p.process,125) or wait(p.process,10000)!=0:
                        raise RuntimeError('STOP: test process did not exit')
                    evidence['stopped_only_own_child']=True
                raise
            finally:
                close(p.thread)
                close(p.process)
    finally:
        evidence['desktop_closed']=bool(close_desktop(desk))
        dump(out/'lifetime.json',evidence)
        if not evidence['desktop_closed']:raise RuntimeError('STOP: private desktop release failed')
    return exit_code.value

def stage(parent,mode,script,seed=None):
    out=parent/mode
    out.mkdir()
    print(out,flush=True)
    env=dict(os.environ,GARDEN_GUARD_REPORT_DIR=str(out))
    for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        (out/k.lower()).mkdir()
        env[k]=str(out/k.lower())
    if seed:
        assert seed.is_relative_to(BASE) and seed.resolve().is_relative_to(BASE.resolve()) and seed.is_file()
        dst=out/PROFILE
        dst.parent.mkdir(parents=True)
        shutil.copyfile(seed,dst)
        assert sha(dst)==sha(seed)
        dump(out/'seed.json',{'from':seed.relative_to(BASE).as_posix(),'sha256':sha(dst)})
        settings=read(seed)['settings']
        env['S6_DROP']=','.join(str(int(x)) for x in settings['pet_window']['position'])
    target=out/'result.json'
    cmd=[EXE,'--path',str(ROOT/'game'),'--audio-driver','Dummy','--accessibility','disabled',
         '--script',str(script),'--',str(target),mode,'--test-user']
    with desktop_lock():
        idle()
        try:
            code=launch(cmd,env,out,90)
        finally:
            idle()
    log=(out/'engine.log').read_text('utf8',errors='replace')
    print(log[-1900:],'exit', code, 'engine stopped', flush=True)
    if code or 'ERROR:' in log or 'WARNING:' in log or not target.exists() or read(target)['failures']:
        raise SystemExit('STOP inspect '+str(out))
    return out/PROFILE

def main():
    assert sys.flags.optimize==0 and sys.argv[-1]=='--test-user'
    job=sys.argv[1]
    assert job in ('probe','regression','X01','X02')
    tag='X03' if job in ('probe','regression') else job
    out=BASE/('S6-'+tag+'-accept-'+job+'-'+str(time.time_ns()))
    out.mkdir(parents=True)
    if job=='probe':
        stage(out,'probe',HERE/'probe.gd')
    elif job=='regression':
        script='res://tests/s5_pet_regression_test.gd'
        saved=stage(out,'write',script)
        stage(out,'reboot',script,saved)
    else:
        name=sys.argv[2]
        assert name.startswith('S6-'+job+'-logic-') and name.rsplit('-',1)[-1].isdigit() and Path(name).name==name
        seed=BASE/name/'write'/PROFILE
        obs=HERE.parent/job/'observe.gd'
        saved=stage(out,'native_pet',obs,seed)
        stage(out,'native_typing',obs,saved)
        if job=='X02':stage(out,'native_menu',obs.with_name('menu.gd'))

if __name__=='__main__':main()
