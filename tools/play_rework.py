"""Start the isolated T6–T9 Garden Guard campaign. No exported game or real save."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

from run_s5_runtime import ROOT, run
import run_s5_runtime as runtime

SHOWCASE = {
    "1": ("G017", "交汇布防 / 大嘴与医师"),
    "2": ("G037", "护送运菜车"),
    "3": ("G100", "首领"),
    "4": ("G134", "经营、蘑菇与多核心"),
    "5": ("G148", "换岸与远程来客"),
    "6": ("G278", "双终点分兵"),
    "7": ("G292", "后期高压换岸"),
}


T10_SHOWCASE = {
    "1": ("G134", "蘑菇小炸弹 / 多核心 / 六波"),
    "2": ("G017", "长颈叶箭 / 独养 II 对分养 I"),
    "3": ("G201", "七站护送 / 三路线窗口"),
    "4": ("G021", "烤栗鼠初遇与远投喘息"),
    "5": ("G200", "七波雾中首领"),
    "6": ("G278", "双筐联防 / 医师接力"),
    "7": ("G300", "七波古根首领"),
}


def level_id(value):
    result = value.upper()
    if not re.fullmatch(r"G\d{3}", result) or not 1 <= int(result[1:]) <= 300:
        raise argparse.ArgumentTypeError("请输入 G001 到 G300 之间的关号")
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description="守住萝卜田 · 新主线隔离试玩",
                                     epilog="手玩单次最多 25 分钟。关窗或超时后本次进度、模拟金币不保留。")
    parser.add_argument("level", nargs="?", type=level_id, default="G001",
                        help="默认新档 G001；指定其他关＝按正式前置解锁的独立试玩起点")
    parser.add_argument("--showcase", action="store_true", help="打开中文代表关列表")
    parser.add_argument("--original", action="store_true", help="原版对照：不安装路线、宝物和新界面")
    parser.add_argument("--t10", action="store_true", help="全部隔离样板，默认等总量替换远程")
    parser.add_argument("--t10-growth", action="store_true", help="只开启第二次每只4粮进化")
    parser.add_argument("--t10-waves", action="store_true", help="只开启代表关增波/成长窗口")
    parser.add_argument("--t10-fx", action="store_true", help="只开启八守卫新版弹道/传递")
    parser.add_argument("--r2", action="store_true", help="启用第二轮整改样板；不加则保留旧 T10 对照")
    for name, desc in {
        "density":"代表关波密度至少 8", "escort":"G201 七站路线样板", "food":"长波关备粮对照",
        "hunt":"八伙伴寻宝", "ui":"新的二进按钮", "fx":"第二轮命中反馈",
    }.items():
        parser.add_argument("--r2-" + name, action="store_true", help=desc)
    parser.add_argument("--ranged", choices=["base","replace","add"], help="远程对照：不改 / 等量替换 / 直接增量")
    parser.add_argument("--seed", type=int, choices=range(0, 1000001), metavar="0..1000000", help="固定战局和进化手牌种子，重复戏码可调用同值")
    parser.add_argument("--profile", choices=["A","B","C","D"], default="C", help="真实前置解锁：零/低/正常/较高养成（默认 C）")
    parser.add_argument("--early-third", action="store_true", help="G200/201 选牌时点对照 1/2/4")
    method = parser.add_mutually_exclusive_group()
    method.add_argument("--probe", action="store_true", help="无窗检查同一入口后退出，不开始手玩")
    method.add_argument("--screen-probe", action="store_true", help="单窗口实际界面检查、证据截图后退出")
    method.add_argument("--fx-gallery", action="store_true", help="Record deterministic G134 guardian effects in a real window")
    method.add_argument("--pressure-gallery", action="store_true", help="Record the natural G134 shell and chestnut attack sequence in the game window")
    method.add_argument("--fx-edges", action="store_true", help="Record native reduced-motion / pause / final-hit / treasure edge conditions")
    method.add_argument("--five-fx-gallery", action="store_true", help="Record five additional guardian families")
    args = parser.parse_args(argv)
    r2_parts = {key for key in ("density","escort","food","hunt","ui","fx") if args.r2 or getattr(args, "r2_"+key)}
    trial = bool(r2_parts) or args.t10 or args.t10_growth or args.t10_waves or args.t10_fx or args.ranged in ["replace","add"]
    if args.original and (trial or args.early_third):
        parser.error("原版与 T10 修改不能同时启用；不加 --original 和 T10 开关即 T9 对照。")
    if args.early_third and not (args.t10 or args.t10_waves or r2_parts.intersection({"density","escort","food"})):
        parser.error("--early-third 需要 --t10 或 --t10-waves")
    roster = T10_SHOWCASE if trial else SHOWCASE
    if args.showcase:
        if args.r2: print("第二轮隔离试玩：3 = G201 七站新路；1 = G134 群攻与成长。其他关号仍可进入，不是已平衡的正式关。")
        print("回车试玩 G201；也可输入序号或关号（都只在这次试玩有效）。" if args.r2 else "回车从新档开始；输入序号或关号可跳到对应进度（都只在这次试玩有效）。")
        for key, (level, title) in roster.items():
            print(f"{key}. {level}  {title}")
        picked = input("选关：").strip()
        try:
            args.level = roster[picked][0] if picked in roster else level_id(picked or ("G201" if args.r2 else "G001"))
        except argparse.ArgumentTypeError as exc:
            parser.error(str(exc))
    # Explorer may not inherit a terminal-only GODOT_BIN. Prefer the configured
    # engine, then the installed Standard console binary, never download or export.
    candidates = [runtime.GODOT, "D:/godot/Godot_v4.7.2-stable_win64_console.exe",
                  shutil.which("Godot_v4.7.2-stable_win64_console")]
    engine = next((Path(p) for p in candidates if p and Path(p).is_file()), None)
    if engine is None:
        print("找不到 Godot 4.7.2 Standard。请将 GODOT_BIN 指向本机引擎后再启动。", file=sys.stderr)
        return 2
    runtime.GODOT = str(engine)
    visible = not args.probe
    if visible and os.name == "nt":
        # The studio lock serializes this entry with other studio launchers. Also guard
        # against a separately started copy, without killing someone else's session.
        result = subprocess.run(["powershell", "-NoProfile", "-Command",
                                 "if (Get-Process -Name Godot* -ErrorAction SilentlyContinue) {exit 3}"],
                                check=False)
        if result.returncode:
            print("未启动，请先关闭已有的 Godot 进程，再双击试玩。", file=sys.stderr)
            return 2
    report_dir = ROOT / "tmp" / "checks" / f"rework-{'R2' if r2_parts else ('T10' if trial else 'T9')}-{args.level}-{time.time_ns()}"
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(report_dir)
    options = ["--preview", "--rework", "--rework-level=" + args.level]
    if args.original:
        options.append("--original")
    for key in ("growth", "waves", "fx"):
        r2_primary = (key == "growth" and "ui" in r2_parts) or (key == "waves" and bool(r2_parts.intersection({"density","escort","food"}))) or (key == "fx" and "fx" in r2_parts)
        if args.r2 or r2_primary or args.t10 or getattr(args, "t10_" + key):
            options.append("--t10-" + key)
    options.extend("--r2-" + name for name in sorted(r2_parts))
    options += ["--ranged=" + (args.ranged or ("replace" if args.r2 or args.t10 else "base")), "--growth-profile=" + args.profile]
    if args.early_third:
        options.append("--early-third")
    if args.seed is not None:
        options.append("--seed=" + str(args.seed))
    print("本局开关：", " ".join(options), flush=True)
    probe = args.probe or args.screen_probe or args.fx_gallery or args.five_fx_gallery or args.fx_edges
    if args.pressure_gallery:
        if args.level != "G134" or args.original or not args.t10 or args.ranged not in (None, "replace"):parser.error("Pressure gallery requires G134 --t10 --ranged replace")
        probe = True
        options.append("--pressure-gallery")
    if args.fx_edges:
        if args.level != "G134" or args.original or not (args.r2 or args.r2_fx or args.t10 or args.t10_fx):parser.error("FX edges requires G134 and --t10-fx")
        options.append("--fx-edges")
    if args.fx_gallery or args.five_fx_gallery:
        if args.level != "G134" or args.original:parser.error("FX gallery requires G134 rework")
        options.append("--fx-gallery" if args.fx_gallery else "--five-fx-gallery")
    if probe:
        options.append("--probe")
    print(f"{args.level} · {'原版对照' if args.original else '进化主线'} · "
          "隔离试玩，不读写正式档。关窗后本次进度与模拟金币清空。", flush=True)
    if not probe:
        print("本次手玩限时 25 分钟，到时会自动关闭；可用代表关入口直接体验中后期。", flush=True)
    print("证据目录：", report_dir, flush=True)
    run("rework_play", visible=visible, extra=options, timeout=150 if probe else 1500)
    if probe:
        report = json.loads((report_dir / "rework_play.json").read_text(encoding="utf-8"))
        if not report.get("complete"):
            raise RuntimeError("验证未完成")
    return 0


if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_rework')

if __name__ == "__main__":
    raise SystemExit(main())

