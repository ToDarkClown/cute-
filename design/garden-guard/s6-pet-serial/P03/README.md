# P03｜点家具出去一趟，不改变附近活动

2026-12-13 · Win10，Godot 4.7.2，`b5cbafce` + P01/P02 的本地工作区。实施者自测，专项通过，整体部分通过。本卡获准仅对明确呼唤增加一次往返。保留既有改动及两份 S7 UID；未改素材、菜单、小院、经济、所有权、存档结构或自主默认值。未导出。

## 差异与反馈

- `game/scripts/garden_guard/s5_app.gd`：从可达判断提取“能活动且当前屏可用区能放下完整窗口”，仍检查落位误差小于 2；自主判断继续另查家点 155 × 宠物窗口倍率。位置记忆原来用家点而边距用临时位置，现两者用同一家点，字段未改。
- `s5_pet_life.gd`：手动意图仅留在本次访问，传经入口、角点、途中、坐点及离垫。离垫已经回到圈内就原地待机，否则按原路径算法走回原家点；全屏无需折返。原有自主候选 280 × 倍率不变。先确认新请求可执行再中断旧目标；同一目标按下、松开、睡着再点均不中断、不重置。真正拖动仍按 P02 阈值取消。收起、隐藏、切换、真实拖动、改变家点、失败及完成时清理临时路线与例外。不再写 `camp.sleep`，小院已睡时提示先唤醒。安静、专注不改模式和截止时间。
- `s6_desktop_furniture.gd`：有效请求原窗口提亮 0.24 秒再还原，无新增窗口、输入区、音效和持续动画。拒绝沿用普通通知，保留优先级更高的存档失败提示。锁定、固定、减少动作、已休息、落位失败、无路、缺步态分别给原因。
- 专项 `game/tests/s6_pet_intent_test.gd` 及引擎生成的 UID。测试用合成事件分发给真实 Window，不动系统指针。手动按放时长和生活时间为模拟；可见反馈另测。回退仅针对本卡三个脚本的对应差异及专项测试，保留 P02。

## 同条件对照

[全量聚合与装扮清单](comparison.json)。萝卜猫、宠物倍率 1，家点 (263,334)、起脚位置 (247,334)，模拟步长 25 ms。沿用 P01 的 1.45×、2.90× 两种家具几何，每组直调、按放、1 px、3 px 各三次。以下是 **附近** 五类入口：

|场景|P02 已入睡|P03 已入睡|从确认到模拟入睡（秒）|
|---|---:|---:|---|
|入口约 26|12/24|24/24|1.925|
|入口约 150|0/24|24/24|4.750|
|入口约 160|0/24|24/24|4.975|
|入口约 320|0/24|24/24|8.625|
|入口约 320，途中绕盆栽|0/24|24/24|9.075 / 9.175|

两组共 1,080 条，旧床、明确拖动与全屏对照合计 864 条逐字段不变。附近其余 96 条：移走家具仍中断；首入口被堵或贴底仍拒绝；超远对角线从入口被拒变为启动，仍在旧 16 秒上限停下。P01 报表的 `predicted_gate`、`chosen`、`seat_reachable` 按自主函数预测，不能据此认定手动入口仍受半径限制。贴底的旧 `entry_range` 标签实际为完整窗口放不下，已用 P03 专项提示核对。

两轮新专项各 1,004/1,004。九组往返含自由、安静、专注、全屏、圈外障碍拐点；入口 39、坐点距家 225.28 的 2.90× 软垫能上垫，醒后停回约 39；入口 160/320 时返回距家 1 像素。睡眠计时仅在测试中缩到临界点，实际 75–155 秒的整段体验未作真人复核。另测同目标按住一帧再松开、多个有效/无效目标、回程中拖宠物/收起、切打字再回来、隐藏、改变设置、原家点与隔离存盘。原手势 577、独立家具 67、旧家具 371、生活 150 条均过。

八位默认及可用单件装扮共 112 组。13 组缺步态均为篮球鸡 `deepseek` 穿戴单件：`deepseek_fieldwear`、`dew_charms`、`seed_sparks`、`petal_drift`、`oat_bucket`、`orchard_cap`、`tulip_hat`、`winter_beanie`、`clover_pin`、`berry_pin`、`moon_barrette`、`deepseek_gamini`、`deepseek_gqt`。均确认保留原装扮且给出提示。未穷举多件叠穿，不提供替换帧。

## 本机可见证据

[点击前](cushion.png) · [确认帧](acknowledged.png) · [锁定提示](locked.png)。实看原软垫原位变亮，轮廓不动；锁定提示在伙伴上方，不遮脸。Win10 自身窗口，304×142，2.90×，三次有效、一次锁定，12/12 条。定向 Win32 PostMessage 仅送给隔离进程自己的 HWND，未使用 SendInput、未动系统指针、未取桌面。有效请求从 Window 抬起监听回调到首个引擎绘制完毕为 1.665、1.525、1.429 ms，每次 32,168 像素变化；锁定 2.465 ms。上述为引擎端反馈，低于 150 ms 目标，不含物理输入、桌面合成或显示器延迟。真实鼠标、双屏、原生穿透、完整原生睡醒和独立 QA 待验。

## 可重跑命令与退出状态

工程根目录设置 `$env:GODOT_BIN='D:\godot\Godot_v4.7.2-stable_win64.exe'`，每次换新的 `$env:GARDEN_GUARD_REPORT_DIR`，确认无其他 Godot 进程。均由隔离入口逐项运行，全部进程已退出。

```powershell
python -B -X utf8 tools/run_s5_runtime.py s6_pet_intent_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s6_pet_gesture_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s6_pet_desktop_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s5_pet_furniture_test --timeout 90
python -B -X utf8 tools/run_s5_runtime.py s5_pet_life_test --timeout 90
python -B -X utf8 design/garden-guard/s6-pet-serial/P01/run_p01.py
python -B -X utf8 design/garden-guard/s6-pet-serial/P01/run_p01.py --win10-geometry
# 可见证据仅限确认空闲且允许的 Windows 机器；读取本工程已有 P01 工具。
$env:P01_POST_HELPER=(Resolve-Path 'design/garden-guard/s6-pet-serial/P01/post_p01.py').Path
$env:P01_PYTHON = (python -c "import sys;print(sys.executable)")
python -B -X utf8 tools/run_s5_runtime.py s6_pet_intent_test --visible --timeout 45
powershell -NoProfile -File tools/check.ps1 -Godot $env:GODOT_BIN -Report tmp/checks/S6-P03-gate-20261213-01/asset_check.json
python -B -X utf8 design/garden-guard/validate_plan.py
```

各项正式专项均退出 0，见聚合文件内原始报告路径（相对 `tmp/checks/`）。首版夹具 `S6-P03-20261213-intent-01` 退出 1：只核了首个拐点、未归一化 JSON 数值类型；最终版遍历实际中间节点，归一化后比较、另查坐标与原始摆放。该轮不计通过。

**全检退出 1**：P02 同样的雾团三份 SVG（body、smile、sleep）仅尾换行不同，原始 SHA 不匹配，内存中 LF 换 CRLF 后才完全匹配登记值。保留正式失败，不写回或放宽登记。独立调用项目 `S5Checker.inspect_s3` 隔离导入和资源验证，退出 0，387 动画、3,419 帧，无新增错误；分别见 `S6-P03-gate-20261213-01/{asset_check.json,independent_resource_probe.json}`。不将后续未执行的统一门禁记通过。

下一项 P04：先复现首选入口被盆栽堵住、备用入口可达的场景，保留本卡手动与自主限制，实测边界、障碍与入口代价；P05 另查时限。本卡未改变入口顺序、障碍算法和行走时限。
