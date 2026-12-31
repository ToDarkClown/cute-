"""Exact final-M21 cross-mode checks, from the formal source. No personal save or release build.
Safe batches can be run separately around other agents' single native-window reservation.
"""
from __future__ import annotations
import argparse, datetime, json, os, sys, time, uuid
from pathlib import Path
import m20_experience_qa as m20
import m16r_shop_qa as shop
import m15_player_qa as journey
from check_assets import engine_errors
from m20_source_gate import preflight,verify_live
from studio_guard import desktop_lock,run_guarded
from play_level import idle
ROOT=m20.ROOT
OUT=ROOT/'design/garden-guard/m21/evidence/cross'
def write(p,o):p.write_text(json.dumps(o,ensure_ascii=False,indent=2)+'\n','utf8')
def read(p):return json.loads(p.read_bytes())
def native_life():
    env,d=m20.fresh('life')
    output=d/'m21_life.json';log=d/'engine.log'
    cmd=[m20.engine(),'--path',str(m20.GAME),'--script','res://tests/m21_crossmode_audio.gd','--accessibility','disabled','--log-file',str(d/'godot.log'),'--',str(output),'--test-user','--case=life']
    write(d/'session.json',{'cmd':cmd,'dirs':{k:env[k] for k in ['APPDATA','LOCALAPPDATA','TEMP','TMP']}})
    with desktop_lock():
        if not idle():raise RuntimeError('external Godot; stop before launch')
        print(d,flush=True)
        code=run_guarded(cmd,env=env,logfile=log,timeout=90,cwd=m20.GAME)
    raw=read(output) if output.is_file() else {}
    err,notes=engine_errors(log.read_text('utf-8',errors='replace'))
    try: source=verify_live(raw.get('source',{}),m20.GAME)
    except (ValueError,KeyError,TypeError,OSError) as e:err.append(str(e));source=False
    stopped=idle()
    ok=bool(code==0 and stopped and source and not err and raw.get('evidence_complete') and raw.get('product_pass') and not raw.get('failures'))
    write(d/'receipt.json',{'checks':len(raw.get('checks',[])),'case':'life-audio','source_verified':source,'ok':ok,'exit':code,'exited':stopped,'errors':err,'notes':notes,'failures':raw.get('failures',[])})
    if not ok:raise RuntimeError('failed cross-mode audio/life case: '+str(d))
    return d
def capture(case,pattern,invoke):
    start={p.name for p in m20.TMP.glob(pattern) if p.is_dir()}
    code=invoke()
    rows=[p for p in m20.TMP.glob(pattern) if p.is_dir() and p.name not in start]
    if len(rows)!=1:raise RuntimeError('one actual evidence directory required for '+case)
    p=rows[0]
    st=read(p/'verdict.json') if (p/'verdict.json').is_file() else {}
    if code or not st.get('ok') or not idle():raise RuntimeError(f'{case} failed at {p}')
    return p
def run(batch):
    preflight(m20.GAME)
    if not idle():raise RuntimeError('Another Godot active; no launch')
    if not os.environ.get('GODOT_BIN') and Path(r'D:\godot\Godot_v4.7.2-stable_win64_console.exe').is_file():
        os.environ['GODOT_BIN']=r'D:\godot\Godot_v4.7.2-stable_win64_console.exe'
    out=OUT/(datetime.datetime.now().strftime('%Y%m%d-%H%M%S')+'-'+batch+'-'+uuid.uuid4().hex[:8]);out.mkdir(parents=True)
    m20.EVIDENCE=out
    paths=[];ok=False;reason=''
    try:
        if batch in ('arcade','wallet','collection'):
            # Redirect only the receipt root, not the formal scene, its expectations or input.
            old=list(sys.argv)
            try:
                sys.argv=['m20_experience_qa.py',batch]
                if m20.main()!=0:raise RuntimeError(batch+' incomplete')
            finally:sys.argv=old
            for d in sorted(out.iterdir()):
                if not d.is_dir():continue
                receipt=read(d/'receipt.json')
                if not receipt['product_pass'] or not receipt['exited']:raise RuntimeError('actual product failure '+str(d))
                paths.append(d/'receipt.json')
        elif batch=='life':
            paths.append(native_life()/'receipt.json')
        elif batch=='shop':
            p=capture('trade','m16r-shop-trade-*',lambda:shop.execute('trade'));paths.append(p/'verdict.json')
            p=capture('cold wear','m16r-shop-reopen-*',lambda:shop.execute('reopen',p.name));paths.append(p/'verdict.json')
        else:
            # Start with an actual new game; no progression copied from previous M20 evidence.
            os.environ['GG_M16R_COURSE_ONLY']='1'
            p=capture('G001–004','m15-player-course-*',lambda:journey.run('course'));paths.append(p/'verdict.json')
            p2=capture('live loss/retry','m15-player-loss-*',lambda:journey.run('loss',p.name));paths.append(p2/'verdict.json')
        ok=True
    except Exception as ex:
        reason=repr(ex);raise
    finally:
        write(out/'summary.json',{'ok':ok,'batch':batch,'reason':reason,'receipts':[p.relative_to(ROOT).as_posix() for p in paths],'exited':idle()})
        print(out/'summary.json',flush=True)
if __name__=='__main__':
    pa=argparse.ArgumentParser(description=__doc__);pa.add_argument('batches',nargs='+',choices=['arcade','life','wallet','collection','shop','tutorial']);args=pa.parse_args()
    for b in args.batches:run(b)
