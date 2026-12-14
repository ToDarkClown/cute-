# P04｜先确认能坐下，再选择走得到的入口

2026-12-13 · Win10 / Godot 4.7.2 · `b5cbafce` 及 P01–P03 本地工作区。实施者自测，专项部分通过。保留既有改动和两份 S7 UID。未更改自主半径、手势边界、计时策略、存档、素材、奖励或其他模式；未导出。

## 判定顺序

- `game/scripts/garden_guard/s5_pet_life.gd`：先验证伙伴整窗放得下、坐点符合当前手动或自主权限且未被其他家具脚部遮挡。检查各入口、路径拐点和到坐点的实际 9 像素弧线；弧线分 12 段采样并查相交。沿用原有底部 24% 障碍带及伙伴脚底余量，不将整张家具图片视作实墙。比较左、右、下三个有效入口的 A* 折线路长，复用选中的路线。全堵时不替换上一个有效请求。
- 途中核对实际目标矩形、工作区、窗口大小和布局版本。改变时先从当前脚点重算再移动，不继续走旧坐标。无关的变化不重置有效上垫动作。实际拖动按 P02 立即取消；已在垫上睡着时若软垫被外部移位，停止并提示，不追到新坐标。离开时只允许跨过正在使用的软垫自身前缘，其他障碍仍有效。回家与普通散步不误选新的家具入口。
- `game/tests/s6_pet_intent_test.gd` 仅更正两处“挡住左入口即无解”的旧夹具，改为坐点被占，三个入口均无法落座。新增 `game/tests/s6_pet_routes_test.gd` 及引擎 UID，另测坐点清空而三个入口全封、保留上一有效访问。
- 回退仅限本卡相对 P03 的上述差异和新专项，不整文件回退 P03。

## 复核结果

[逐场景路线、拒绝原因与证据目录](comparison.json)。默认萝卜猫，宠物倍率 1，测试脚点、模拟窗口和家具均来自真实应用场景。无窗口派发家具 Window 的输入信号，按 25 ms 模拟步长推进。

|同条件复现|P03|P04|
|---|---|---|
|最近入口被盆栽占用，家具 1.45×|0/24 入睡|24/24 入睡，走下方 229.46 像素（绕右侧 353.11）；5.75 秒到达、6.40 秒睡着|
|同场景，家具 2.90×|0/24 入睡|24/24 入睡，走下方 310.54 像素（绕右侧 517.66）；7.55 秒到达、8.20 秒睡着|
|左、下均被占，仅右侧可走|原夹具未覆盖|经右侧到达并上垫|
|左入口直线更近但要绕行|原夹具未覆盖|左路 162.81、右路 219.96、下路 95.71，选下方|
|有余量的双家具夹道／收窄夹道|原夹具未覆盖|前者直行，后者经两拐点绕过|
|负坐标与主屏左右贴边、靠任务栏、顶部、工作区小于窗口|原夹具部分覆盖|能落座则选内侧入口；坐点或整窗无法容纳则留在原位并提示往里挪|
|在途改位置、改工作区、增加障碍、上垫中改位、醒来原出口被占|原算法沿用旧目标|测试记录实际新入口；无解时停止并提示，不向旧目标补走|

两轮各 **334/334**，各检查 5,561 个模拟步的实际整数窗口落位与障碍余量，报告逐项一致。首轮开发夹具 `S6-P04-20261213-routes-01` 退出 1，发现 2.90× 从下方离垫时绕自己的前缘，随后改为上述离垫专属放行并断言直接走出；没有延长正式 16 秒时限。P03 1,004、独立家具 67、旧家具 371、生活 150、手势 577 条回归通过。

P01 同设备两套共 1,080 条，与 P03 对比，最近入口被堵的 48 条由无路变为入睡，其他 1,032 条结局不变。含附近与全屏、直接访问与窗口按放、1/3 像素轻微位移各三次。贴底无法安全落位仍拒绝。远端对角线 **48 条仍超时**，留给 P05。P01 的 `predicted_gate`、`chosen` 为自主预测，不代表实际手动选择。

体验判断限于脚点和窗口轨迹：实际靠内侧靠近、改位后停用旧入口，未做真人鼠标或肉眼连续动画验收。负坐标、工作区变化与 DPI 是合成几何，不等于双实体显示器、真实任务栏变动、穿透或原生长测。未修改或验收 P06 睡姿。

## 命令和未通过项

从工程根目录设置 `$env:GODOT_BIN='D:\godot\Godot_v4.7.2-stable_win64.exe'`；每次用新 `$env:GARDEN_GUARD_REPORT_DIR`，各自使用全新临时目录与测试档。单实例逐项运行确认退出。原始目录相对于 `tmp/checks/`。

```powershell
python -B -X utf8 tools/run_s5_runtime.py s6_pet_routes_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s6_pet_intent_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s6_pet_desktop_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s5_pet_furniture_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s5_pet_life_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s6_pet_gesture_test --timeout 90
python -B -X utf8 design/garden-guard/s6-pet-serial/P01/run_p01.py
python -B -X utf8 design/garden-guard/s6-pet-serial/P01/run_p01.py --win10-geometry
powershell -NoProfile -File tools/check.ps1 -Godot $env:GODOT_BIN -Report tmp/checks/S6-P04-gate-20261213-01/asset_check.json
python -B -X utf8 design/garden-guard/validate_plan.py
```

正式专项均退出 0，**全检退出 1**，仍为旧打字雾团三份 SVG 末尾换行差异。原文件不动，内存模拟 CRLF 后才与登记哈希相同。单独调用原项目 `S5Checker.inspect_s3` 复核 Godot 隔离导入和资源检查，387 动画、3,419 帧无新增问题。详见 `S6-P04-gate-20261213-01/{asset_check.json,independent_resource_probe.json}`。未把整体验收和后续未跑门禁记为通过。

下一项 P05，先复用远端对角线、确认实际速度、路径长度和有效路程变化，再区分走得慢和卡住。
