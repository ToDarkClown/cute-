"""M16 revision retail input/geometry proof: one guarded formal window, fresh user paths. No export."""
import argparse, ctypes as C, hashlib, json, os, shutil, threading, time, uuid
from ctypes import wintypes as W
from pathlib import Path
import play_m14 as legacy
from play_level import idle
from studio_guard import desktop_lock, run_guarded, native_engine
from check_assets import engine_errors
from m20_source_gate import preflight, verify_live
from m16_native_click import owner_parent
from m14_pack_window import Window
ROOT=Path(__file__).resolve().parents[1]
CASES=('before','after','trade','reopen','matrix','extra')
def available_mib():
    class M(C.Structure):
        _fields_=[('length',W.DWORD),('load',W.DWORD),('total',C.c_uint64),('avail',C.c_uint64),('more',C.c_uint64*5)]
    m=M();m.length=C.sizeof(m)
    if not C.windll.kernel32.GlobalMemoryStatusEx(C.byref(m)):raise C.WinError()
    return m.avail//1048576
def io_worker(run,stop):
    win=Window();u=win.u
    u.ClientToScreen.argtypes=[W.HWND,C.POINTER(W.POINT)]
    for i in range(512):
        req=run/f'input-{i:03}.json';reply=run/f'ack-{i:03}.json'
        while not req.is_file():
            if stop.wait(.02):return
        try:
            d=json.loads(req.read_text('utf-8'));pid=d['pid'];h=d['hwnd'];kind=d['action']
            if (kind not in ('click','up','down') or owner_parent(pid)!=os.getpid() or not isinstance(d.get('label'),str)):
                raise ValueError('refused non-QA child or action')
            x,y=d['xy'];pt=(y<<16)|(x&0xffff)
            def send(mid,wp,lp):
                rect=W.RECT();wid=W.DWORD();title=C.create_unicode_buffer(1024)
                u.GetWindowThreadProcessId(h,C.byref(wid));u.GetWindowTextW(h,title,1024)
                if wid.value!=pid or not u.IsWindowVisible(h) or not u.GetClientRect(h,C.byref(rect)) or title.value!=d['title'] or [rect.right,rect.bottom]!=d['size'] or not (0<x<rect.right and 0<y<rect.bottom):raise RuntimeError('child HWND/PID/client guard rejected')
                if not u.PostMessageW(h,mid,wp,lp):raise C.WinError()
            send(0x200,0,pt)
            if kind=='click':
                send(0x201,1,pt);time.sleep(.035);send(0x202,0,pt)
            else:
                pp=W.POINT(x,y)
                if not u.ClientToScreen(h,C.byref(pp)):raise C.WinError()
                send(0x20a,((120 if kind=='up' else -120)&0xffff)<<16,((pp.y&0xffff)<<16)|(pp.x&0xffff))
            out={'ok':True,'action':kind,'label':d['label'],'xy':[x,y]}
        except Exception as e:out={'ok':False,'error':str(e)}
        tmp=reply.with_suffix('.partial');tmp.write_text(json.dumps(out),'utf8');tmp.replace(reply)
def execute(case,from_run=None):
    preflight(ROOT/'game')
    if case not in CASES:raise ValueError(case)
    if (case in ('reopen','matrix'))!=(from_run is not None):raise ValueError('reopen requires only a successful isolated trade evidence directory')
    prev=None
    if from_run:
        prev=(ROOT/'tmp/checks'/from_run).resolve()
        if prev.parent!=(ROOT/'tmp/checks').resolve() or not prev.name.startswith('m16r-shop-trade-') or not legacy.read(prev/'verdict.json').get('ok'):raise ValueError('not completed isolated trade')
    with desktop_lock():
        if not idle():raise RuntimeError('Other window open; not started.')
        startfree=available_mib()
        if startfree<1900:raise RuntimeError(f'Only {startfree} MiB free before native shop QA: need 1900 MiB; not started.')
        run=ROOT/'tmp/checks'/('m16r-shop-'+case+'-'+uuid.uuid4().hex);run.mkdir()
        env=legacy.isolated(run);env['GG_M16R_SHOP']=str(run)
        if case=='extra':env['GG_M16_QA']=str(run) # strict affordability fixture uses the same bound QA directory
        p=Path(env['APPDATA'])/'GardenGuard';p.mkdir()
        (p/'audio_terms.sha256').write_text(hashlib.sha256((ROOT/'game/data/opentracks_terms.txt').read_text('utf-8-sig').strip().encode()).hexdigest(),'ascii')
        if prev:
            src=prev/'appdata/GardenGuard'
            slot=Path('players/slot-main')
            (p/slot).mkdir(parents=True,exist_ok=True)
            for name in ('state.a','state.b'):
                if (src/slot/name).is_file():shutil.copyfile(src/slot/name,p/slot/name)
        stop=threading.Event();bridge=threading.Thread(target=io_worker,args=(run,stop),daemon=True);bridge.start()
        cmd=[native_engine(legacy.engine()),'--path',str(ROOT/'game'),'--log-file',str(run/'godot.log'),'--script','res://tests/m16r_shop_input.gd','--','--test-user','--qa='+case]
        legacy.write_json(run/'launch.json',dict(start_available_mib=startfree,case=case,command=cmd,resume_source=(prev.name if prev else None)))
        print(run,flush=True)
        try:code=run_guarded(cmd,env=env,logfile=run/'engine.log',timeout=185,cwd=ROOT/'game')
        except Exception as e:
            legacy.write_json(run/'stopped.json',dict(reason=str(e),idle=idle(),ok=False));raise
        finally:stop.set();bridge.join(2)
        d=legacy.read(run/'native.json') if (run/'native.json').is_file() else {}
        fatal,notes=engine_errors('\n'.join(p.read_text('utf8',errors='replace') for p in run.glob('*.log')))
        source_error=""
        try:verify_live(d.get("entry",{}).get("source_witness"),ROOT/"game")
        except (ValueError,KeyError,TypeError,OSError) as e:source_error=str(e)
        d=dict(source_error=source_error,ok=not source_error and code==0 and idle() and not fatal and d.get('complete',False) and not d.get('failures'),code=code,idle=idle(),checks=len(d.get('checks',[])),failures=d.get('failures',[]),fatal=fatal,notes=notes)
        legacy.write_json(run/'verdict.json',d);print(d,flush=True);return int(not d['ok'])
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('case',choices=CASES);p.add_argument('--from-run');a=p.parse_args();raise SystemExit(execute(a.case,a.from_run))
