"""G134 M2 isolated player entry. A: original R2. B/C: M2 or explicit M1 control."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

import run_s5_runtime as runtime

ARMS = {"A": ("r2", "原 R2 · 原道路 / 固定守位"),
        "B": ("original-road", "原道路 / 自由布阵"),
        "C": ("new-road", "新道路 / 自由布阵")}

def main(argv=None):
    p = argparse.ArgumentParser(description="G134 地图重构 M2（隔离试玩，不会保存）")
    p.add_argument("arm", nargs="?", type=str.upper, choices=tuple(ARMS))
    p.add_argument("--seed", type=int, default=13402, choices=range(1000001), metavar="0..1000000")
    mode = p.add_mutually_exclusive_group()
    mode.add_argument("--probe", action="store_true", help="同一实际入口，无窗口运行输入/模型检查")
    mode.add_argument("--gallery", action="store_true", help="在单个真实窗口运行操作演示并保存证据")
    mode.add_argument("--model-test", action="store_true", help="隔离规则与战斗对照")
    mode.add_argument("--replay-test", action="store_true", help="领取后再开箱与失败回滚专项（B/C）")
    mode.add_argument("--dense", action="store_true", help="仅在单个原生窗口复验最大连片阵容的操作")
    mode.add_argument("--m2-lifecycle", action="store_true", help="横/纵/斜邻、撤回替补暂停重试原生实景")
    mode.add_argument("--m2-visual", action="store_true", help="原生密集布阵、指向与操作验收")
    p.add_argument("--m2-off", action="store_true", help="B/C使用原M1显示与输入；A始终保留原R2")
    a = p.parse_args(argv)
    if not a.arm:
        print("\nG134 · 密集布阵 M2　A 为原 R2，B/C 为自由布阵；固定 C 档 / 默认种子 13402")
        for key, (_, name) in ARMS.items():
            print(f"  {key}  {name}")
        selected = input("输入 A/B/C（回车试玩 C 新道路）：").strip().upper() or "C"
        if selected not in ARMS:
            p.error("请输入 A、B 或 C")
        a.arm = selected
    engine = next((Path(str(f)) for f in [runtime.GODOT,
        "D:/godot/Godot_v4.7.2-stable_win64_console.exe",
        shutil.which("Godot_v4.7.2-stable_win64_console")] if f and Path(str(f)).is_file()), None)
    if not engine:
        p.error("未找到 Godot 4.7.2 Standard；请设置 GODOT_BIN")
    runtime.GODOT = str(engine)
    def godot_idle():
        return os.name != "nt" or subprocess.run(["powershell", "-NoProfile", "-Command",
            "if (Get-Process -Name Godot* -ErrorAction SilentlyContinue) {exit 3}"], check=False).returncode == 0
    if not godot_idle():
        print("未启动：已有 Godot 进程。请先正常关闭其他试玩/编辑器；本入口不会结束它们。",file=sys.stderr)
        return 2
    directory = runtime.ROOT / "tmp" / "checks" / f"m1-G134-{a.arm}-{time.time_ns()}"
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(directory)
    r2 = ["--preview","--rework","--rework-level=G134","--t10-growth","--t10-waves","--t10-fx",
          "--r2-density","--r2-escort","--r2-food","--r2-hunt","--r2-ui","--r2-fx",
          "--ranged=replace","--growth-profile=C","--seed="+str(a.seed)]
    if a.arm != "A":
        r2.append("--m1="+ARMS[a.arm][0])
        if not a.m2_off: r2.append("--m2")
    if (a.m2_visual or a.m2_lifecycle) and a.arm == "A": p.error("密集布阵验收仅用于自由布阵版本 B/C")
    test = a.model_test or a.replay_test or a.probe or a.gallery or a.dense or a.m2_visual or a.m2_lifecycle
    script = "m1_g134_replay_test" if a.replay_test else ("m1_g134_rules_test" if a.model_test else "rework_play")
    if a.probe or a.gallery or a.dense:
        r2 += ["--probe","--m1-gallery"]
    if a.m2_lifecycle: r2 += ["--probe", "--m2-life"]
    if a.m2_visual: r2 += ["--probe", "--m2-gallery"]
    if a.dense:r2.append("--m1-dense")
    if a.arm != "A": print("旧 M1 显示与输入（对照）" if a.m2_off else "M2 密集布阵 · 独立试玩")
    print(f"正在启动 {a.arm} · {ARMS[a.arm][1]}。相同 C 档、6 波、种子 {a.seed}。")
    print("选择伙伴后出现格线；左键草地招募；封地先单击查看、同格双击用 2 粮开启。\n关窗不存档；每次启动最长 25 分钟。" if a.arm!="A" else "原 R2 固定守位保持不变。")
    print("隔离证据：", directory, flush=True)
    runtime.run(script, visible=not (a.probe or a.model_test or a.replay_test), extra=r2, timeout=160 if test else 1500)
    if not godot_idle():
        raise RuntimeError("Godot 尚未退出；请勿继续启动其他实例。")
    if test:
        data = json.loads((directory/(script+".json")).read_text(encoding="utf8"))
        if not data.get("complete") or data.get("failures"):
            raise RuntimeError("隔离验证未通过，请保留本次目录。")
    return 0

if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m1_g134')

if __name__ == "__main__":
    sys.exit(main())
