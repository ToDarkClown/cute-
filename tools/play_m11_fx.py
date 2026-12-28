"""M11 native attack gallery. No campaign profile and no writes to production saves."""
import argparse
import os
from pathlib import Path
import shutil
import time

import play_m3
import run_s5_runtime as rt


def main():
    parser = argparse.ArgumentParser(description="八守卫真实表现共用画册（受控展示，不是自然战斗）")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--capture", action="store_true", help="原生窗口输出八张攻击联系表后自动退出")
    group.add_argument("--contract", action="store_true", help="无窗口检查40组素材与事件")
    opts = parser.parse_args()
    if not play_m3.idle():
        raise RuntimeError("已有 Godot 在运行，请先退出后再打开。")
    rt.GODOT = next((str(x) for x in [rt.GODOT, "D:/godot/Godot_v4.7.2-stable_win64_console.exe", shutil.which("godot")] if x and Path(x).is_file()), None)
    if not rt.GODOT:
        raise RuntimeError("未找到本地 Godot，请检查 GODOT_BIN。")
    evidence = rt.ROOT / "tmp/checks" / ("m11-fx-" + str(time.time_ns()))
    evidence.mkdir(parents=True)
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(evidence)
    extra = ["--capture"] if opts.capture else ["--contract"] if opts.contract else []
    try:
        rt.run("m11_attack_gallery", visible=not opts.contract, extra=extra, timeout=140 if extra else 1500)
    finally:
        if not play_m3.idle():
            raise RuntimeError("展示窗口未正常退出，不自动重试。")
    print("M11 受控展示完成：" + str(evidence))


if __name__ == "__main__":
    main()
