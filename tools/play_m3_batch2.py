"""Run one of twelve M3 batch-two prototypes; separate process/profile for each map."""
import argparse
import json
import os
from pathlib import Path
import shutil
import sys
import time

import play_m3
import run_s5_runtime as rt

ROWS = {
    "P01": ("秋垄回仓", "折返守仓 / 秋", 4), "P02": ("梨园内旋", "内旋 / 春", 4),
    "P03": ("柳湾前哨", "前哨守护 / 夏", 4), "P04": ("雪岭拆窝", "拆窝反攻 / 冬", 5),
    "P05": ("萤谷双卷", "内部入口 / 幽林", 6), "P06": ("双渠换水", "自动切闸 / 夏", 4),
    "P07": ("兔耳雪节", "兔耳双路 / 冬", 4), "P08": ("三叶交单", "菜地订单 / 古森", 4),
    "P09": ("古根三围", "三路围仓 / 古森", 6), "P10": ("梨坡双筐", "独立双筐 / 春", 6),
    "P11": ("七站运菜", "七站护送 / 秋", 7), "P12": ("灯林围仓", "灯笼首领 / 幽林", 7),
}
FLAGSET = ["--preview","--rework","--t10-growth","--t10-waves","--t10-fx","--r2-density","--r2-escort",
           "--r2-food","--r2-hunt","--r2-ui","--r2-fx","--ranged=replace"]

def parse_id(value):
    s=value.strip().upper().removeprefix("P")
    if s.isdecimal() and 1 <= int(s) <= 12:
        return f"P{int(s):02d}"
    raise argparse.ArgumentTypeError("请输入 1 至 12 或 P01 至 P12")

def menu(scenery):
    print("\n守住萝卜田 · M3 第二批 · 十二张独立样板\n")
    for k,(title,feature,n) in ROWS.items():
        print(f" {k}   {title:<6}  {feature:<13}  {n} 波")
    print(f"当前布景 {scenery}。直接输关号沿用；输入 B1 07 或 B2 07 可同图换景。B1 原景 / B2 景群。")
    print("\n推荐 P01 → P02 → P07 → P06 → P09 → P11 → P12。左键查真实射程，右键查属性；布阵后位置固定。")
    while True:
        try: answer=input("输入关号（回车 P01，Q 退出）：").strip()
        except (KeyboardInterrupt,EOFError):return None
        if answer.lower() in ("q","quit","exit"):return None
        try:
            bits=answer.upper().split()
            chosen=bits.pop(0) if bits and bits[0] in ("B1","B2") else scenery
            if len(bits)>1:raise argparse.ArgumentTypeError("例如：B1 07")
            return parse_id(bits[0] if bits else "1"),chosen
        except argparse.ArgumentTypeError as exc:print(exc)

def run_one(a,code):
    if not play_m3.idle():
        raise RuntimeError("已有 Godot 进程：为保护正在游玩的窗口，本次未启动。")
    engine=next((str(x) for x in (rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not engine:raise RuntimeError("未找到 Godot 4.7.2，请设置 GODOT_BIN。")
    rt.GODOT=engine
    evidence=rt.ROOT/"tmp"/"checks"/f"{'m32b2' if a.scenery=='B2' else 'm32'}-{code}-{time.time_ns()}"
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(evidence)
    extra=FLAGSET+[f"--sample={code}",f"--scenery={a.scenery}",f"--band={a.band}",f"--seed={a.seed}",f"--size={a.size}","--qa-size",a.size]
    extra+=["--m32-opt"]
    if a.old_timing:extra+=["--old-timing"]
    else:extra+=["--m32-timing"]
    if a.probe or a.gallery or a.look:extra+=["--probe"]
    if a.look:extra+=["--scene-look"]
    if a.home_skin:extra+=["--home-skin="+a.home_skin]
    if a.home_shop:
        extra+=["--probe","--home-shop-qa"]
    script="m32_battle" if a.battle or a.build else "m32_play"
    if a.build:extra+=["--pass=build"]
    if a.battle and code in ("P04","P07","P08","P12") and a.scenery=="B2":extra+=["--bay-receipts"]
    if a.stress:extra+=["--stress"]
    print(f"{code} {ROWS[code][0]} | {a.scenery} | {a.band} | 种子 {a.seed} | {'人工压力' if a.stress else '自然粮'}；本局隔离，不写正式档。")
    print("证据：",evidence,flush=True)
    try:
        rt.run(script, visible=not (a.probe or a.battle or a.build or (a.home_shop and not a.look)), extra=extra,
               timeout=240 if a.battle or a.stress else 180 if a.build or "--probe" in extra else 1500)
    finally:
        if not play_m3.idle():raise RuntimeError("Godot 尚未退出，停止，不自动重试。")
    result=json.loads((evidence/(script+".json")).read_text("utf-8"))
    if a.probe or a.gallery or a.look or a.battle or a.build or a.home_shop:
        if not result["complete"] or result["failures"]:raise RuntimeError("该项未通过，见本轮证据。")
        return None
    jump=result["ready"].get("next_sample")
    return jump if jump in ROWS or jump=="MENU" else None

def main(argv=None):
    p=argparse.ArgumentParser(description="第二批独立试玩；全新测试用户，不改正式主线。")
    p.add_argument("sample",type=parse_id,nargs="?")
    p.add_argument("--scenery","--scene",type=str.upper,choices=["B1","B2"],default="B2",help="B2 景群（默认）/ B1 原版场景；不改变原关卡怪量")
    p.add_argument("--band",type=str.upper,choices=["L","N","H"],default="N")
    p.add_argument("--seed",type=int,default=13402)
    p.add_argument("--size",choices=["1280x720","1600x900","1920x1080"],default="1280x720")
    p.add_argument("--old-timing",action="store_true",help="相同构筑下的旧出怪时序对照")
    g=p.add_mutually_exclusive_group()
    g.add_argument("--battle",action="store_true",help="正常经济模型逐波全局及失守、重试；不是人工试玩")
    g.add_argument("--build",action="store_true",help="L/N/H 独立构建和新局重试检查")
    g.add_argument("--probe",action="store_true",help="无窗真实输入路径检查")
    g.add_argument("--look",action="store_true",help="原生短测：实景、目标头顶血条与真实点击、邻格招募和解析")
    g.add_argument("--gallery",action="store_true",help="单个实际 Godot 窗口收集连续帧")
    p.add_argument("--home-skin",default="",help="隔离试玩指定本区仓皮（商品短名或完整 ID）；测试钱包购买并应用，不碰正式档")
    p.add_argument("--home-shop",action="store_true",help="专项：逐个实际购买/换装本区仓库，检查当前地图生效。配合 --look 记录实窗")
    p.add_argument("--stress",action="store_true",help="人工富粮填位截图/操作，不作自然通关证据")
    a=p.parse_args(argv)
    if a.home_shop and (a.scenery!="B2" or a.battle or a.build or a.gallery or a.stress or a.home_skin):p.error("--home-shop 只能用于 B2 仓库美术专项")
    if a.home_skin and (a.scenery!="B2" or a.battle or a.build):p.error("--home-skin 仅用于 B2 试玩或场景预览")
    if a.stress and not (a.probe or a.gallery):p.error("--stress 仅用于隔离取证")
    if not 0<=a.seed<=1000000:p.error("种子范围 0–1000000")
    picked=(a.sample,a.scenery) if a.sample else menu(a.scenery)
    while picked:
        code,a.scenery=picked
        jump=run_one(a,code)
        if jump=="MENU":picked=menu(a.scenery)
        elif jump:picked=(jump,a.scenery)
        else:break
    return 0
if __name__=="__main__":
    raise SystemExit(main())
