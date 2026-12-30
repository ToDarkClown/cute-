"""M14 source developer launcher. The distributable's native player entry never runs Python."""
import argparse, json, os, re, shutil, subprocess, sys, time, uuid
from pathlib import Path
from studio_guard import desktop_lock, run_guarded
R=Path(__file__).resolve().parents[1]
PROJECT=R/'game'; STORE=R/'tmp/m14-profiles'; SCENE='res://scenes/garden_guard/m14_candidate.tscn'
QA_SCENE='res://tests/m14_developer_host.tscn'
NAMESPACE='GardenGuardCandidateM14'; MARK='.m14-isolated-profile-root'
def clean(path):
    path=Path(path).absolute()
    for p in [path,*path.parents]:
        if p.is_symlink() or (getattr(p,'is_junction',lambda:False)()):raise ValueError('目录存在重定向：'+str(p))
    if path.resolve()!=path:raise ValueError('拒绝重定向目录：'+str(path))
    return path
def write_json(path,obj):
    p=clean(path);temp=p.with_name(p.name+'.'+uuid.uuid4().hex+'.new')
    with temp.open('x',encoding='utf8') as f:json.dump(obj,f,ensure_ascii=False,indent=2)
    os.replace(temp,p)
def normal_exit(code,errors):
    return code==0 and not errors
def read(path):return json.loads(clean(path).read_bytes())
def new_slot(base=STORE):
    clean(base).mkdir(parents=True,exist_ok=True)
    p=clean(base/('profile-'+uuid.uuid4().hex));p.mkdir()
    (p/MARK).write_bytes(NAMESPACE.encode('ascii'));return p
def current(base=STORE):
    ptr=clean(base/'current.json')
    if not ptr.exists():return None
    row=read(ptr);name=row.get('profile','')
    if row.get('schema')!='gg.m14.dev-pointer/1' or not re.fullmatch(r'profile-[a-f0-9]{32}',name):raise ValueError('候选档指针无效；可另开新档，原槽不会删除。')
    p=clean(base/name)
    if clean(p/MARK).read_bytes()!=NAMESPACE.encode('ascii'):raise ValueError('候选档标记缺失')
    return p
def gid(s):
    t=str(s).upper().strip().removeprefix('G')
    if not re.fullmatch('[0-9]{1,3}',t) or not 1<=int(t)<=300:raise argparse.ArgumentTypeError('输入1至300或G001至G300')
    return 'G%03d'%int(t)
def isolated(root):
    env=os.environ.copy()
    # Never allow an inherited fixture/snapshot or actual profile root into this run.
    for k in list(env):
        if k.startswith(('GG_M14_','GARDEN_GUARD_REPORT','M67_','M45_','M13_','M14_')):env.pop(k,None)
    for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        p=root/k.lower();p.mkdir(exist_ok=False);env[k]=str(p)
    return env
def idle():
    return os.name!='nt' or subprocess.run(['powershell','-NoProfile','-Command','if(Get-Process -Name Godot*,GardenGuardCandidateM14*,GardenGuardM14* -ErrorAction SilentlyContinue){exit 3}'],capture_output=True).returncode==0
def engine():
    for s in [os.getenv('GODOT_BIN'),'D:/godot/Godot_v4.7.2-stable_win64_console.exe',shutil.which('godot')]:
        if s and Path(s).is_file():return str(Path(s).resolve())
    raise FileNotFoundError('未找到 Godot 4.7.2 Standard；可设置 GODOT_BIN。')
def menu():
    print('守住萝卜田 · M14 开发试玩（非玩家界面）\n1 继续上次 / 首次新建\n2 另开新档（保留旧槽）\n3 指定关卡（独立 C 档）\n4 实验呈现缓存 B 对照（独立 C 档）\n5 M13 隔离旧版\n0 退出')
    pick=input('选择 [1]：').strip() or '1'
    if pick=='1':return ['--continue']
    if pick=='2':return ['--new']
    if pick in ('3','4'):return [gid(input('关号 [G143]：').strip() or 'G143')]+(['--perf-render'] if pick=='4' else [])
    if pick=='5':return ['--m13',gid(input('M13 对照关号 [G001]：').strip() or 'G001')]
    if pick=='0':return None
    raise ValueError('无效选择')
def main(argv=None):
    argv=sys.argv[1:] if argv is None else argv
    if not argv:
        argv=menu()
        if argv is None:return 0
    a=argparse.ArgumentParser(description=__doc__);a.add_argument('level',nargs='?',type=gid)
    g=a.add_mutually_exclusive_group()
    for flag in ('new','continue','m13'):g.add_argument('--'+flag,action='store_true',dest='resume' if flag=='continue' else flag)
    perf=a.add_mutually_exclusive_group();perf.add_argument('--perf-original',action='store_true',help='明确使用默认保守A（兼容旧参数）');perf.add_argument('--perf-render',action='store_true',help='明确启用M14实验缓存B');a.add_argument('--prepare-only',action='store_true',help='只检查入口、独立档与命令，不开游戏或替换继续档指针')
    q=a.parse_args(argv)
    if q.level and (q.new or q.resume):a.error('指定关卡是独立 C 档，不写入连续进度')
    if (q.perf_original or q.perf_render) and (not q.level or q.m13):a.error('性能对照只支持 M14 独立 C 档关号')
    if q.m13:return subprocess.call([sys.executable,'-B','-X','utf8',str(R/'tools/play_m13.py'),'--legacy-test',q.level or 'G001',*(['--prepare-only'] if q.prepare_only else [])],cwd=R)
    if not q.prepare_only and not idle():raise RuntimeError('已有游戏或 Godot 在运行，未启动第二个窗口。')
    root=clean(R/'tmp/checks'/('m14-play-'+uuid.uuid4().hex));root.mkdir(parents=True)
    env=isolated(root)
    slot=new_slot() if q.level or q.new else current() or new_slot()
    env.update(GG_M14_PROFILE_ROOT=str(slot),GG_M14_SLOT='main',GG_M14_EVIDENCE=str(root))
    if q.level:env['GG_M14_DEV_LEVEL']=q.level
    if q.perf_original or q.perf_render:env['M14_PERF_RENDER']='1' if q.perf_render else '0'
    scene=QA_SCENE if q.level else SCENE
    if not (PROJECT/scene[6:]).is_file():raise FileNotFoundError('候选入口尚未生成：'+scene)
    logfile=root/'engine.log'
    cmd=[engine(),'--path',str(PROJECT),'--log-file',str(root/'godot.log'),scene,'--','--test-user']
    write_json(root/'launch.json',dict(schema='gg.m14.launch/1',scene=scene,scope='synthetic-C' if q.level else 'natural-isolated',level=q.level,slot=str(slot),profile_slot='main',old_performance=not q.perf_render,render_arm='B' if q.perf_render else 'A',environment={k:env[k] for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP')},argv=cmd))
    print('隔离开发入口：',scene,'\n候选档：',slot,'\n日志：',root,flush=True)
    if q.prepare_only:return 0
    with desktop_lock():
        if not idle():raise RuntimeError('启动前发现游戏已运行，本次不启动。')
        code=run_guarded(cmd,env=env,logfile=logfile,timeout=1500,cwd=PROJECT)
        if not idle():raise RuntimeError('子进程未退出，停止后续运行。')
    from check_assets import engine_errors
    errors,notes=engine_errors(logfile.read_text('utf8',errors='replace')+'\n'+((root/'godot.log').read_text('utf8',errors='replace') if (root/'godot.log').exists() else ''))
    write_json(root/'exit.json',dict(exit_code=code,engine_errors=errors,environment_notes=notes))
    if not normal_exit(code,errors):print('未更新继续指针；详见日志。',file=sys.stderr);return 1
    if not q.level:write_json(STORE/'current.json',dict(schema='gg.m14.dev-pointer/1',profile=slot.name))
    return 0
if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m14')

if __name__=='__main__':
    try:raise SystemExit(main())
    except (OSError,RuntimeError,ValueError) as exc:print('M14：'+str(exc),file=sys.stderr);raise SystemExit(1)
