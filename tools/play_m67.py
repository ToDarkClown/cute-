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
def select():
    print("\nM6/M7 新主线 · 隔离模拟档 · 正式资料不受影响")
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
        return select()
    if x=="7":
        import subprocess
        level=gid(input("历史关号："))
        subprocess.run([sys.executable,"-B","-X","utf8","tools/play_rework.py",level,"--original"],cwd=ROOT,check=True)
        return select()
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
def main():
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument("level",nargs="?",type=gid);a.add_argument("--profile",choices=["A","C","D"],default="C")
    a.add_argument("--continue",dest="resume",action="store_true");a.add_argument("--new",action="store_true")
    a.add_argument("--build",action="store_true");a.add_argument("--check",choices=["world","tour","teaching","guard-size","pressure18","pressure24"])
    a.add_argument("--candidate-file")
    q=a.parse_args()
    if q.new and q.resume:raise ValueError("新档和继续不可同时使用")
    if q.new:
        selection=("G001","live",new_slot())
    elif q.resume:
        p=current()
        if p is None or not p.is_file():raise ValueError("暂无隔离档案")
        selection=(q.level or prior_next(read(p)),"live",p)
    else:selection=(q.level,q.profile,None) if q.level else select()
    while selection:
        level,profile,slot=selection
        snap=read(slot) if slot and slot.is_file() else None
        if not play_m3.idle():raise RuntimeError("已有Godot实例，未启动")
        rt.GODOT=next((str(x) for x in [rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")] if x and Path(x).is_file()),None)
        if not rt.GODOT:raise RuntimeError("请设置 G O D O T _ B I N")
        evidence=ROOT/"tmp/checks"/("m67-"+level+"-"+str(time.time_ns()));evidence.mkdir(parents=True)
        override=candidate_file(q.candidate_file,level)
        if override and slot:raise ValueError("局部候选只允许快速试玩")
        c,p,cs,es=write_packet(level,evidence,profile,snap,candidate=override)
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(evidence)
        flags=batch.FLAGSET+["--m67","--m45-v5","--m32-opt","--m32-timing","--m3-wave-floor","--scenery=B2","--qa-size","1280x720","--candidate-sha="+cs,"--effective-sha="+es]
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
            atomic(slot,progress)
        next_id=receipt.get("ready",{}).get("next_sample")
        if q.build or q.check:break
        if next_id=="MENU":
            selection=select();q.candidate_file=None
        elif next_id:
            selection=(gid(next_id),profile,slot);q.candidate_file=None
        else:
            if q.level or q.new or q.resume:break
            selection=select()
if __name__=="__main__":main()
