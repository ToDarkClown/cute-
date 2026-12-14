# P02｜轻点和家具拖动

2026-12-13 · Win10 / Godot 4.7.2 · 基线 `b5cbafce` + [P01 调查](../P01/README.md)。本卡手势已实现，专项通过，整体验收仅部分通过。已核对工作区，保留 P01 和原 S7 两份 UID。不修改宠物访问函数、活动范围、路线、睡姿、库存或定价，不导出。

## 修改与边界

- 独立家具窗口的 `game/scripts/garden_guard/s6_desktop_furniture.gd` 在左键按下时锁定阈值，取从起点到当前指针的最大直线距离，不累加抖动。半径 **4 个逻辑像素（含边界）**，按屏幕 DPI 除以 96 换算一次。缺失 DPI 回退 96。家具 1.45 倍美术比例、2 倍绘制封顶和宠物缩放都不进入手势阈值。
- 阈值内不移动、不写位置，只在确认释放时走一次原点击。越界后即使拖回起点或被工作区边界挡住也不触发点击。仅最终位置变化才保存。右键取消、取消事件、隐藏、失焦、弹窗、丢失左键捕获都会撤销临时移动；单独右键仍收起家具。
- `game/tests/s6_pet_gesture_test.gd` 及引擎生成的同名 UID：使用真实家具 Window，记录同步交给访问层、音乐盒和铃球的请求次数。模拟鼠标增量只调测试基线，不移动真实鼠标。**分发成功不等于已经上垫**，P01 观察到的范围、坐点和路线问题没有在此卡顺带修复。

## 复核证据

1. [聚合结果](comparison.json)：最终两轮各 **89 个手势，577/577 断言**，报告内容相同。96/120/144/168/192/240 DPI 对应 4/5/6/7/8/10 像素。覆盖 0、1、3、阈值及其两侧、负向、对角、抬起才收到位移、拖回、边界夹紧、跨 DPI 保持按下时阈值、10 连点、重复抬起、取消、隐藏及重新摆出。音乐盒开关只调用一次，真实拖动维持停止播放，铃球仍直接滚动。食盆、盆栽仍交给原访问入口。
2. 同一 P01 夹具两工作区重做 1,080 条。1/3 px 的软垫按放从 **0/216** 发起请求变为 **216/216**；旧小床 216/216 不再被轻点移位，仍为装饰。432 次微移除输入名称外均与相应无位移结果相同。另 648 条直调、零位移与明确拖动逐字段与修改前一致。对照的 2.90 倍为家具几何模拟，六档指针 DPI 由专项独立注入。
3. 本机主屏系统 DPI 192。最后一轮将同点 Win32 按下／抬起消息投递给本次隔离进程的家具 HWND，24/24 收到，结果与 P01 相同。无移动系统指针、无桌面采集。**不是人工鼠标验收**，没有验证硬件微移、透明区穿透、跨物理显示器 DPI、长期操作或肉眼手感。
4. 既有独立家具与旧画布 67 + 371 条断言均过。开发时的两个测试夹具问题（标签需显式类型、测试观察器缺音乐盒停止函数）已修；对应失败日志 `tmp/checks/S6-P02-20261213-gesture-01/` 和 `-02/` 不计通过。所有正式证据运行均单实例串行，各进程已退出。
5. **项目全检仍失败**：`tools/check.ps1` 返回 1。仅有既存的 `assets/garden_guard_s6_typing/fog_body.svg`、`fog_smile.svg`、`fog_sleep.svg` 三项静态哈希不一致。各文件仅含单个 LF，内存替换为 CRLF 后与对应策略 SHA-256 逐项一致，未写回或放宽检查。该错误先于统一流程的 Godot 检查，后续许可与平衡门禁不记通过。独立调用项目原有 `S5Checker.inspect_s3` 隔离导入、资源与启动复核，387 个动画、3,419 帧无新增错误。全检失败仍保留；见 `tmp/checks/S6-P02-gate-20261213-01/independent_resource_probe.json`。

## 命令及证据目录

在工程根目录指定 `$env:GODOT_BIN='D:\godot\Godot_v4.7.2-stable_win64.exe'`，各次先设新的 `$env:GARDEN_GUARD_REPORT_DIR`，每项结束确认进程退出后再继续。

```powershell
python -B -X utf8 tools/run_s5_runtime.py s6_pet_gesture_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s6_pet_desktop_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s5_pet_furniture_test --timeout 90
python -B -X utf8 design/garden-guard/s6-pet-serial/P01/run_p01.py
python -B -X utf8 design/garden-guard/s6-pet-serial/P01/run_p01.py --win10-geometry
python -B -X utf8 design/garden-guard/s6-pet-serial/P01/run_p01.py --native
powershell -NoProfile -File tools/check.ps1 -Godot $env:GODOT_BIN -Report tmp/checks/S6-P02-gate-20261213-01/asset_check.json
python -B -X utf8 design/garden-guard/validate_plan.py
```

以下相对于 `tmp/checks/`：最终手势 `S6-P02-s6_pet_gesture_test-1797172056589765600`、`S6-P02-s6_pet_gesture_test-1797172082288142800`；既有专项 `S6-P02-s6_pet_desktop_test-1797172062338403900`、`S6-P02-s5_pet_furniture_test-1797172066956512000`；复用 P01 夹具的前后目录见聚合结果，原生 `S6-P01-native-1797172100406452700`。测试退出均为 0，全检失败单列。回退限本卡家具入口和专项测试。下一项 P03 单独处理手动呼唤与自主活动范围。
