"""Standalone M3 first-batch menu. Normal play never grants extra food or clears."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

import run_s5_runtime as runtime

ROWS = {
    "S0": ("原图对照", "G134", "西/西 → 东", "20/17"),
    "S1": ("折返谷", "G105", "西 → 东", "35"),
    "S2": ("双湾回仓", "G134", "北/南 → 西", "22/17"),
    "S3": ("四面护仓", "G134", "西/东/北/南 → 中央", "9/9/8/9"),
    "S3i": ("地洞护仓", "G134", "内点/东/北/南 → 中央", "8/9/8/9"),
}

TECH = {"TN": ("北仓技术件","G134","南 → 北","14"), "TS": ("南仓技术件","G134","北 → 南","14"), "TW": ("西侧折返技术件","G134","西 → 西","23")}

def sample(s):
    for key in ROWS:
        if key.lower() == s.lower():
            return key
    raise argparse.ArgumentTypeError("请选择 S0/S1/S2/S3/S3i")

def idle():
    return os.name != "nt" or subprocess.run(
        ["powershell", "-NoProfile", "-Command",
         "if (Get-Process -Name Godot* -ErrorAction SilentlyContinue) {exit 3}"],
        check=False).returncode == 0

def main(argv=None):
    p = argparse.ArgumentParser(description="主线多向地图 M3 · 独立试玩，不保存")
    p.add_argument("sample", type=sample, nargs="?")
    p.add_argument("--band", type=str.upper, choices=("L","N","H"), default="N", help="低/自然/高压：当前三档均至少15只；历史数量另传--legacy-waves")
    p.add_argument("--mix", choices=("base","shell","chestnut","mixed"), default="base")
    p.add_argument("--pattern", choices=("standard","alternate","simultaneous"), default="standard")
    p.add_argument("--legacy-waves",action="store_true",help="历史首批出怪数量及节奏对照")
    p.add_argument("--finite", action="store_true", help="按原人数上限作对照")
    p.add_argument("--seed", type=int, default=13402)
    probes = p.add_mutually_exclusive_group()
    probes.add_argument("--probe", action="store_true", help="无窗真实入口与输入验证")
    probes.add_argument("--gallery", action="store_true", help="原生窗口截图与连续帧，不给额外粮")
    probes.add_argument("--stress", choices=("mixed","same"), help="独立富粮原生压力夹具，不代表自然局")
    probes.add_argument("--late-pressure",choices=("mixed","same"),help="仅测试：富粮实战至 H 后波再测帧耗")
    p.add_argument("--pressure-size",type=int,choices=(17,24,63),default=24)
    probes.add_argument("--natural-pressure",action="store_true",help="N 的自然扩军实战采样（不赠粮）")
    p.add_argument("--technical", choices=tuple(TECH), help="仅 QA，无窗或原生窗口方向验证（L）")
    p.add_argument("--range-check",action="store_true",help="隔离守卫左键射程回归；加 --probe 用无窗")
    a=p.parse_args(argv)
    if a.technical:
        if not (a.probe or a.gallery) or a.sample or a.stress or a.band!="L" or a.mix!="base" or a.pattern!="standard":p.error("技术用例仅 --band L --probe 或 --gallery，不属于菜单样板")
        a.sample=a.technical
    if not 0 <= a.seed <= 1000000: p.error("种子须在 0–1000000")
    if a.mix!="base" and a.band!="N": p.error("远程专项固定 N 组总数")
    if a.natural_pressure and (a.sample!="S3" or a.band!="N" or a.finite or a.mix!="base"):p.error("自然扩军对照使用 S3 N base")
    if a.late_pressure and (a.band!="H" or a.finite):p.error("--late-pressure 须 --band H 且自由扩军")
    if not a.sample:
        print("守住萝卜田 · M3 第一批  |  关窗不保存\n")
        for i,(k,(title,level,route,length)) in enumerate(ROWS.items(),1):
            print(f" {i}  {k:<4} {title}   {route}   路长 {length} 格")
        print("默认：自由扩军 · N 怪潮 · 自然粮。当前各波至少15只，旧数量用 --legacy-waves。按数字或输入样板代号，回车默认 S1。")
        v=input("选择：").strip() or "2"
        a.sample=list(ROWS)[int(v)-1] if v in "12345" and len(v)==1 else sample(v)
    if a.pattern!="standard" and a.sample!="S2": p.error("分路节奏对照仅开放 S2")
    if a.stress and a.finite:p.error("富粮扩军证据需要使用自由扩军")
    engine=next((str(f) for f in [runtime.GODOT, "D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("Godot_v4.7.2-stable_win64_console")] if f and Path(f).is_file()),None)
    if not engine:p.error("找不到 Godot 4.7.2 Standard，请设置 GODOT_BIN。")
    if not idle():
        print("已有 Godot 进程。为保护运行中的游戏，本次未启动。",file=sys.stderr)
        return 2
    runtime.GODOT=engine
    report=runtime.ROOT/"tmp"/"checks"/f"m3-{a.sample}-{time.time_ns()}"
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(report)
    args=["--preview","--rework","--t10-growth","--t10-waves","--t10-fx","--r2-density","--r2-escort","--r2-food","--r2-hunt","--r2-ui","--r2-fx","--ranged=replace",
          "--m3="+a.sample,"--m3-band="+a.band,"--m3-mix="+a.mix,"--m3-pattern="+a.pattern,"--seed="+str(a.seed)]
    if not a.technical and not a.legacy_waves:args.append("--m3-wave-floor")
    if a.technical:args.append("--m3-technical")
    if a.finite:args.append("--m3-finite")
    if a.probe or a.gallery or a.stress or a.late_pressure or a.natural_pressure or a.range_check:args.append("--probe")
    if a.range_check:args.append("--range-click-qa")
    if a.stress:args.append("--stress="+a.stress)
    if a.late_pressure:args+=["--stress="+a.late_pressure,"--late-pressure","--pressure-size="+str(a.pressure_size)]
    if a.natural_pressure:args.append("--natural-pressure")
    print(f"{a.sample} · {(TECH if a.technical else ROWS)[a.sample][0]} | {'人数有限（旧对照）' if a.finite else '自由扩军'} | {a.band}/{a.mix} | 种子 {a.seed}")
    print("选伙伴再点空地；右键脚格查属性和进化；落地固定。预览按钮可看路线、占格和射程。")
    print("独立富粮验证（不代表自然局）" if (a.stress or a.late_pressure) else "自然经济，不写正式档。")
    print("证据：",report,flush=True)
    try:
        runtime.run("m3_play", visible=not a.probe, extra=args, timeout=240 if "--probe" in args else 1500)
    finally:
        if not idle():raise RuntimeError("本轮结束后 Godot 未退出，停止后续测试。")
    if "--probe" in args:
        result=json.loads((report/"m3_play.json").read_text(encoding="utf-8"))
        if not result["complete"] or result["failures"]:raise RuntimeError("未通过；保留运行记录。")
    return 0
if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m3')

if __name__=="__main__":
    raise SystemExit(main())
