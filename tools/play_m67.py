"""Real 300-stage M6/M7 isolation launcher. Every Godot generation has fresh user directories."""
import argparse, json, os, re, shutil, sys, time
from pathlib import Path
import run_s5_runtime as rt
import play_m3, play_m3_batch2 as batch
from m67_effective import FROZEN, ROOT, write_packet
PROFILES=ROOT/"tmp/checks/m67-isolated-profiles"; POINTER=PROFILES/"current.json"
REVIEW=ROOT/"tmp/checks/m67-reviewed"
def read(p):return json.loads(p.read_bytes())
def atomic(p,d):
    temp=p.with_name(p.name+".new")
    with temp.open("w",encoding="utf-8") as f:json.dump(d,f,ensure_ascii=False,separators=(",",":"))
    os.replace(temp,p)
def current():
    if not POINTER.is_file():return None
    name=str(read(POINTER).get("name",""))
    if not re.fullmatch(r"profile-\d+",name):raise ValueError("非法隔离档案名")
    path=PROFILES/name/"progress.json"
    return path
def new_slot():
    PROFILES.mkdir(parents=True,exist_ok=True)
    p=PROFILES/("profile-"+str(time.time_ns()));p.mkdir()
    atomic(POINTER,{"name":p.name})
    return p/"progress.json"
def gid(s):
    s=s.upper().strip()
    if s.isdigit():s="G%03d"%int(s)
    if not re.fullmatch(r"G\d{3}",s) or not 1<=int(s[1:])<=300:raise ValueError("请输入 G001–G300")
    return s
def prior_next(snap):
    cleared=set(snap.get("profile",{}).get("cleared",[]))
    return next(("G%03d"%n for n in range(1,301) if "G%03d"%n not in cleared),"G300")
def select(m8=False,m9=False,m10=False,m11=False,m12=False):
    heading=("M12 角色品质与主线" if m12 else "M11 战斗体验 · 完整攻击" if m11 else "M10 战斗体验"+(" · 旧间距对照" if "-old-spacing-" in PROFILES.name else "")+(" · G031起双核心实验" if "-early-dual-" in PROFILES.name else "") if m10 else "M9 进化成长"+(" · G031起双核心实验" if PROFILES.name=="m9-early-dual-isolated-profiles" else "") if m9 else "M8 八守卫进化" if m8 else "M6/M7 新主线")
    print("\n"+heading+" · 隔离模拟档 · 正式资料不受影响")
    print("1 从第一关开始新主线\n2 继续隔离进度\n3 指定G号（零养成 A）\n4 正常养成模拟指定关（C）\n5 高成长模拟（D）\n6 历史Q图 V4/V5\n7 正式旧地图隔离对照\n0 退出")
    x=input("选择（也可直接输入G号，正常成长快速试玩）：").strip().upper()
    if x=="0":return None
    if x=="1":return "G001","live",new_slot()
    if x=="2":
        p=current()
        if not p or not p.is_file():print("暂无隔离进度");return ("G001","live",new_slot())
        return prior_next(read(p)),"live",p
    if x in ("3","4","5"):return gid(input("关卡：")),{"3":"A","4":"C","5":"D"}[x],None
    if x=="6":
        import play_m45
        play_m45.main([])
        return select(m8,m9,m10,m11,m12)
    if x=="7":
        import subprocess
        level=gid(input("历史关号："))
        subprocess.run([sys.executable,"-B","-X","utf8","tools/play_rework.py","--legacy-test",level,"--original"],cwd=ROOT,check=True)
        return select(m8,m9,m10,m11,m12)
    return gid(x),"C",None
def candidate_file(value,level):
    if not value:return None
    p=Path(value)
    if not p.is_absolute():p=ROOT/p
    if p.is_symlink() or p.parent.resolve()!=REVIEW.resolve() or not re.fullmatch(level+r"-[0-9a-f]{16,64}\.json",p.name) or p.stat().st_size>4*1024*1024:raise ValueError("只接受审核器本地通过签名的单G候选")
    doc=read(p)
    from m45_contract import digest
    suffix=p.stem.split("-",1)[1]
    if doc["id"]!=level or not digest(doc).startswith(suffix):raise ValueError("审核候选签名不同")
    return doc
def main(m8=False,m9=False,m10=False,m11=False,m12=False):
    m11=m11 or m12
    m10=m10 or m11
    m9=m9 or m10
    m8=m8 or m9
    global PROFILES,POINTER
    PROFILES=ROOT/"tmp/checks"/("m12-isolated-profiles" if m12 else "m11-isolated-profiles" if m11 else "m10-isolated-profiles" if m10 else "m9-isolated-profiles" if m9 else "m8-isolated-profiles" if m8 else "m67-isolated-profiles")
    POINTER=PROFILES/"current.json"
    a=argparse.ArgumentParser(description="M8 八守卫隔离开发版" if m8 else __doc__)
    if m8 and not m9:
        a.add_argument("--rules",choices=["full","cards-only","skills-only","legacy"],default="full")
        a.add_argument("--no-fx",action="store_true")
        a.add_argument("--mat-limit",choices=[1,2],type=int,default=2)
    a.add_argument("level",nargs="?",type=gid);a.add_argument("--profile",choices=["A","C","D"],default="C")
    a.add_argument("--continue",dest="resume",action="store_true");a.add_argument("--new",action="store_true")
    a.add_argument("--build",action="store_true");a.add_argument("--check",choices=["world","leak","spacing","tour","teaching","guard-size","pressure18","pressure24","m9-teaching","m9-card","m9-fire","m9-evolution","m10-teaching","m10-card","m10-fire","m10-marks","m10-spacing","m11-unlock","m11-talent","m11-codex","m11-skills","m12-theme","m12-corgi","m12-corgi-live","m12-forms-a","m12-forms-b","m12-v2-live-a","m12-v2-live-b"])
    a.add_argument("--candidate-file",help=argparse.SUPPRESS if m9 else None)
    if m9:
        a.description="M9 isolated main campaign; growth experiment has a separate save namespace."
        a.add_argument("--early-dual",action="store_true",help="独立试验：G031–099 同一局允许第二种伙伴方向")
        a.set_defaults(rules="full",no_fx=False,mat_limit=2)
    if m10:
        a.description="M10 isolated combat experience and stable mainline."
        a.add_argument("--m10-old-spacing","--old-spacing",action="store_true",help="仅对照旧怪距：其他M10体验保留，进度独立")
    if m11:
        a.description="M11 isolated attack and battle integration."
        a.add_argument("--m11-m10-waves",action="store_true",help="诊断：旧M10波表")
        a.add_argument("--m11-no-fx",action="store_true",help="诊断：禁用新增攻击效果，仅用于测试")
    if m12:
        a.description="M12 isolated character and campaign presentation."
        a.add_argument("--m12-art-v1",action="store_true",help="Art-only comparison: historical M12 forms")
        a.add_argument("--m12-no-perf",action="store_true",help="诊断：同M12素材、仅关闭可逆性能优化")
    q=a.parse_args()
    if m12 and (q.m11_m10_waves or q.m11_no_fx or (q.m12_no_perf and not (q.check or q.build))):raise ValueError("M12须保留M11战斗及表现；性能对照只用于检查")
    if m11 and (q.m10_old_spacing or ((q.m11_m10_waves or q.m11_no_fx) and not (q.check or q.build))):raise ValueError("M11诊断只能在检查入口使用")
    if m9:
        if q.rules!="full" or q.no_fx or q.mat_limit!=2 or q.candidate_file:raise ValueError("M9使用完整M8基座；旧版本或局部对照请使用独立M8/M67入口")
        if q.early_dual:
            PROFILES=ROOT/"tmp/checks/m9-early-dual-isolated-profiles";POINTER=PROFILES/"current.json"
    if m10:
        from m10_effective import profile_tag
        PROFILES=ROOT/"tmp/checks"/(profile_tag(q.early_dual,q.m10_old_spacing)+"-isolated-profiles");POINTER=PROFILES/"current.json"
    if m11:
        from m11_effective import profile_tag
        PROFILES=ROOT/"tmp/checks"/(profile_tag(q.early_dual,q.m11_m10_waves,q.m11_no_fx)+"-isolated-profiles");POINTER=PROFILES/"current.json"
    if m12:
        from m12_effective import profile_tag
        PROFILES=ROOT/"tmp/checks"/(profile_tag(q.early_dual,q.m12_no_perf)+"-isolated-profiles");POINTER=PROFILES/"current.json"
    if q.new and q.resume:raise ValueError("新档和继续不可同时使用")
    if q.new:
        selection=("G001","live",new_slot())
    elif q.resume:
        p=current()
        if p is None or not p.is_file():raise ValueError("暂无隔离档案")
        selection=(q.level or prior_next(read(p)),"live",p)
    else:selection=(q.level,q.profile,None) if q.level else select(m8,m9,m10,m11,m12)
    while selection:
        level,profile,slot=selection
        snap=read(slot) if slot and slot.is_file() else None
        if not play_m3.idle():raise RuntimeError("已有Godot实例，未启动")
        rt.GODOT=next((str(x) for x in [rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")] if x and Path(x).is_file()),None)
        if not rt.GODOT:raise RuntimeError("请设置 G O D O T _ B I N")
        evidence=ROOT/"tmp/checks"/(("m67-m12-" if m12 else "m67-m11-" if m11 else "m67-m10-" if m10 else "m67-m9-" if m9 else "m67-m8-" if m8 else "m67-")+level+"-"+str(time.time_ns()));evidence.mkdir(parents=True)
        override=candidate_file(q.candidate_file,level)
        if override and slot:raise ValueError("局部候选只允许快速试玩")
        if m12:
            from m12_effective import write_packet as write_m12
            c,p,cs,es=write_m12(level,evidence,profile,snap,early_dual=q.early_dual,no_perf=q.m12_no_perf)
        elif m11:
            from m11_effective import write_packet as write_m11
            c,p,cs,es=write_m11(level,evidence,profile,snap,early_dual=q.early_dual,m10_waves=q.m11_m10_waves,no_fx=q.m11_no_fx)
        elif m10:
            from m10_effective import write_packet as write_m10
            c,p,cs,es=write_m10(level,evidence,profile,snap,early_dual=q.early_dual,old_spacing=q.m10_old_spacing)
        elif m9:
            from m9_effective import write_packet as write_m9
            c,p,cs,es=write_m9(level,evidence,profile,snap,early_dual=q.early_dual)
        elif m8:
            from m8_effective import write_packet as write_m8
            c,p,cs,es=write_m8(level,evidence,profile,snap,candidate=override,rules=q.rules,fx=not q.no_fx,mat_limit=q.mat_limit)
        else:
            c,p,cs,es=write_packet(level,evidence,profile,snap,candidate=override)
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(evidence)
        flags=batch.FLAGSET+["--m67","--m45-v5","--m32-opt","--m32-timing","--m3-wave-floor","--scenery=B2","--qa-size","1280x720","--candidate-sha="+cs,"--effective-sha="+es]
        if m8:flags+=["--m8"]
        if m9:flags+=["--m9"]
        if m10:
            flags+=["--m10"]
            if q.m10_old_spacing:flags+=["--m10-old-spacing"]
        if m11:
            flags+=["--m11"]
            if q.m11_m10_waves:flags+=["--m11-m10-waves"]
            if q.m11_no_fx:flags+=["--m11-no-fx"]
        if m12:
            flags+=["--m12"]
            if q.m12_art_v1:flags+=["--m12-art-v1"]
            if q.m12_no_perf:flags+=["--m12-no-perf"]
        if q.build:flags+=["--build"]
        if q.check:flags+=["--probe","--check="+q.check]
        print(level,profile,p["candidate_id"],p["effective_id"],flush=True)
        # Pixel-identical in native Q13/G143, both guard loads faster; still not an FPS guarantee.
        # This child process only. Explicit 0 (legacy) and 1 (batch) always take priority.
        tested_summer_gate=(os.name=="nt" and not q.build and c["goal"]["kind"]=="sluice" and p["m67"]["region_no"]==2)
        own_flower_env=tested_summer_gate and "M67_FLOWER_BATCH" not in os.environ
        if own_flower_env: os.environ["M67_FLOWER_BATCH"]="1"
        try:rt.run("m67_play",visible=not q.build,extra=flags,timeout=210 if q.check or q.build else 1500)
        finally:
            if own_flower_env: os.environ.pop("M67_FLOWER_BATCH",None)
            if not play_m3.idle():raise RuntimeError("引擎未正常退场，禁止继续")
        receipt=read(evidence/"m67_play.json")
        saved=evidence/"progress.json"
        if slot and saved.is_file():
            progress=read(saved)
            if progress.get("schema")!="m67.isolated-profile/1" or progress.get("current")!=level:raise RuntimeError("隔离回执身份不符")
            expected_tag=p["m12"]["profile_tag"] if m12 else p["m11"]["profile_tag"] if m11 else p["m10"]["profile_tag"] if m10 else ("m9-early-dual" if q.early_dual else "m9") if m9 else "m8" if m8 else ""
            if progress.get("experiment","")!=expected_tag:raise RuntimeError("隔离版本不符，未写回成长进度")
            atomic(slot,progress)
        next_id=receipt.get("ready",{}).get("next_sample")
        if q.build or q.check:break
        if next_id=="MENU":
            selection=select(m8,m9,m10,m11,m12);q.candidate_file=None
        elif next_id:
            selection=(gid(next_id),profile,slot);q.candidate_file=None
        else:
            if q.level or q.new or q.resume:break
            selection=select(m8,m9,m10,m11,m12)
if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m67')

if __name__=="__main__":main()
