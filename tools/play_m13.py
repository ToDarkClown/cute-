"""守住萝卜田 · 正式主线候选，仅在新建的隔离目录中运行。双击：首次新游戏，其后继续。"""
import argparse,json,os,re,shutil,subprocess,sys,time
from pathlib import Path
import play_m3, play_m3_batch2 as batch, run_s5_runtime as rt
from play_m67 import gid,prior_next
from m12_effective import write_packet
from m13_generate_session import ensure
R=Path(__file__).resolve().parents[1];STORE=R/'tmp/checks/m13-isolated-profiles';PTR=STORE/'current.json'
def read(p):return json.loads(p.read_bytes())
def atomic(p,data):
    p.parent.mkdir(parents=True,exist_ok=True)
    tmp=p.with_name(p.name+'.'+str(time.time_ns())+'.new');tmp.write_bytes(json.dumps(data,ensure_ascii=False,separators=(',',':')).encode());os.replace(tmp,p)
def safe_store():
    check=R/'tmp/checks'
    for p in (R/'tmp',check,STORE):
        if p.is_symlink() or p.resolve()!=p:raise ValueError("隔离目录不能重定向")
    STORE.mkdir(parents=True,exist_ok=True)
def slot(name):
    if not re.fullmatch('profile-[0-9]+',name):raise ValueError('隔离槽编号错误')
    p=STORE/name/'progress.json'
    if p.resolve()!=p:raise ValueError('隔离档路径不能重定向')
    return p
def current():
    if not PTR.exists():return None
    if PTR.resolve()!=PTR:raise ValueError('master pointer redirected')
    p=slot(read(PTR).get('name',''))
    if not p.is_file():raise ValueError('候选继续槽缺少有效记录；可显式 --new，原件保留')
    return p
def fresh():return slot('profile-'+str(time.time_ns()))
def engine():
    if not play_m3.idle():raise RuntimeError('检测到已有 Godot；未启动第二实例')
    rt.GODOT=next((str(p) for p in [rt.GODOT,'D:/godot/Godot_v4.7.2-stable_win64_console.exe',shutil.which('godot')] if p and Path(p).is_file()),None)
    if not rt.GODOT:raise RuntimeError('请设置 GODOT_BIN')
def main(argv=None):
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument('level',nargs='?',type=gid,help='直接进入指定 G 关（独立正常成长 C，不写回主进度）')
    g=a.add_mutually_exclusive_group()
    g.add_argument('--new',action='store_true');g.add_argument('--continue',dest='resume',action='store_true')
    g.add_argument('--migrate',choices=['new','tutorial','early','mid','late','cleared','legacy'])
    g.add_argument('--m12',action='store_true',help='旧 M12 隔离对照');g.add_argument('--original',action='store_true',help='正式旧主线隔离对照')
    a.add_argument('--build',action='store_true',help='无窗真实模型装配后退出')
    a.add_argument('--check',choices=['opening','m13-identity','m13-live-actions','m13-pressure18','m13-pressure24','m13-perf-sample'],help='串行原生窗口专项，仅验收')
    a.add_argument('--prepare-only',action='store_true',help='生成并核对签名，不启动引擎')
    q=a.parse_args(argv);modes=int(q.build)+int(bool(q.check))+int(q.prepare_only)
    if modes>1:a.error('验证模式互斥')
    if q.m12 or q.original:
        if modes:a.error('旧版对照不接受候选验证模式')
        engine();return subprocess.call([sys.executable,'-B','-X','utf8',('tools/play_m12.py' if q.m12 else 'tools/play_rework.py'),'--legacy-test',q.level or 'G001',*([] if q.m12 else ['--original'])],cwd=R)
    if q.level and (q.new or q.migrate):a.error('新档/迁移从对应实际进度开始')
    if not q.prepare_only:engine()
    if not (q.level and not q.resume):safe_store()
    ensure();dest=None;snap=None;migration=None
    if q.new:dest=fresh()
    elif q.migrate:
        from m13_migration import build_rehearsal
        snap,migration=build_rehearsal(q.migrate,profile_tag='m12');dest=fresh()
    elif q.resume or not q.level:
        dest=current()
        if dest:snap=read(dest)
        elif q.resume:raise ValueError('暂无 M13 隔离进度')
        else:dest=fresh()
    level=q.level or (prior_next(snap) if snap else 'G001')
    profile='live' if dest else 'C'
    catalog=read(R/'game/data/m13/catalog.json')['maps']
    while True:
        evidence=R/'tmp/checks'/('m13-live-'+level+'-'+str(time.time_ns()));evidence.mkdir(parents=True)
        if migration is not None:atomic(evidence/'migration.json',migration);migration=None
        c,p,cs,es=write_packet(level,evidence,profile,snap)
        if catalog[level]['map_sha256']!=cs or catalog[level]['candidate_id']!=c['candidate_id']:raise ValueError('M13运行地图和旧版签名来源不一致')
        meta={'schema':'m13.start/1','level':level,'mode':profile,'candidate_sha256':cs,'effective_sha256':es,'projection_sha256':ensure(),'scope':'synthetic-isolation'}
        atomic(evidence/'start.json',meta)
        print(level,catalog[level]['name'],profile,'|',evidence,flush=True)
        if q.prepare_only:return 0
        engine()
        os.environ['GARDEN_GUARD_REPORT_DIR']=str(evidence)
        flags=batch.FLAGSET+['--m67','--m45-v5','--m32-opt','--m32-timing','--m3-wave-floor','--scenery=B2','--qa-size','1280x720','--candidate-sha='+cs,'--effective-sha='+es,'--m8','--m9','--m10','--m11','--m12','--m13']
        if q.build:flags.append('--build')
        if q.check:flags.append('--check='+q.check)
        flower='M67_FLOWER_BATCH';own=(os.name=='nt' and not q.build and c['goal']['kind']=='sluice' and p['m67']['region_no']==2 and flower not in os.environ)
        if own:os.environ[flower]='1'
        try:rt.run('m13_play',visible=not q.build,extra=flags,timeout=210 if q.check or q.build else 1500)
        finally:
            if own:os.environ.pop(flower,None)
            if not play_m3.idle():raise RuntimeError('引擎未退出；已停止，不重试')
        receipt=read(evidence/'m13_play.json')
        if not receipt.get('complete'):raise ValueError('进程退出但缺少完成回执；保留原槽')
        if dest and not(q.build or q.check):
            saved=read(evidence/'progress.json')
            if saved.get('schema')!='m67.isolated-profile/1' or saved.get('current')!=level or saved.get('experiment')!='m12':raise ValueError('错误的档案身份，未发布')
            atomic(dest,saved);atomic(PTR,{'name':dest.parent.name,'schema':'m13.pointer/1'});snap=saved
        nxt=receipt['ready'].get('next_sample')
        if not nxt or q.check or q.build:return 0
        level=gid(nxt)
if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m13')

if __name__=='__main__':raise SystemExit(main())
