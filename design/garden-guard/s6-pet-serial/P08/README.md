# P08｜五件家具回归

2026-12-13，Win10 / Godot 4.7.2，`b5cbafce` 加 P01–P07 工作区。实施者自测，**功能和定向原生测试通过，真人鼠标与正式全检仍待验**。未动系统指针、个人档、其他程序窗口、第三方素材、素材登记、经济、菜单、全局移动参数或既有工作区改动。没有发布构建。

## 发现并修复的三处问题

P07 后第一轮 783 条中 4 条失败，定位为下列三件事。隔离窗口复现相同问题后才修改运行脚本，保留了[原始失败、前后数据和哈希](comparison.json)。

|情形|原来|现在|
|---|---|---|
|[食盆原图](before-repeated-meal.png) / [修复后](after-repeated-meal.png)|首餐结束后第 10 秒又点了一次，吃第二份时第一份的 14 秒补给到了，食物在进食中和吃完后仍留在碗里|到食盆时撤销旧计时。进食时清空，第二次结束后再等 14 秒补一份。金币、材料、亲密、照顾记录、奖励冷却均未改变|
|[铃球原图](before-reduced-ball.png) / [修复后](after-reduced-ball.png)|减少动作时铃球不动也无提示|点击时解释“已开启减少动作，铃球暂停滚动”；滚动中切换也就地停稳。正常单击仅拨球一次，保留原速度、减速和落点写入时机|
|[雾团原图](before-right-exit.png) / [修复后](after-right-exit.png)|0.5 倍雾团从右侧走下软垫，脚点离目标约 1 像素，恰好被自身软垫边界误挡，误报“路被挡住了”|软垫沿用 P07 小床的最小 2 物理像素入口余量，足够覆盖行走容差与窗口取整。终点 (943.5,539.5)，距原家点 1 像素。未挪家具、未放宽活动范围|

改动为 `game/scripts/garden_guard/s5_pet_life.gd` 的 `desk_entries`、`arrive_at_desk_piece`，及同目录 `s6_desktop_furniture.gd` 的 `finish_drag`、`advance`。新增 `game/tests/s6_pet_furniture_gate_test.gd` 和 UID。若需回退，仅撤上述相对 P07 的改动，勿整文件回退。

## 三类证据分开看

**一、函数及窗口信号。** 两轮 P08 各 **786/786**，报告逐项相同。测试 UID 校正后另复跑一次，结果相同。固定 25 ms 步进，直接访问与向家具窗口发出按下／释放信号，各 4 件 × 3 距离，均完成；软垫完整等待自然醒。另覆八伙伴 × 两档家具 DPI × 四件 × 半倍率右侧往返，共 64 组。铃球单击走独立拨球入口，两个方向均滚动后停稳；旧专项另检查伙伴到球旁轻推后最多追一次。音乐盒连续切十次，单次开、再点关，完整播放逻辑走 6 个音符后停止，收起即停。测试静音，未做听感判断。

**二、原生 Win32 定向测试。** 每轮 **150/150**，有效点击 **21/21**，另有 6 次限制提示。P01 的辅助脚本核对父进程、HWND 所属、窗口尺寸与可见性后，仅向隔离子窗中心投递 WM_LBUTTONDOWN / UP。使用游戏自己的视口按窗口相对坐标合成，不截用户桌面。默认萝卜猫、附近、未锁、允许动作、宠物 1 倍；工作区 3072×1824，家具实际系数 2.9。三次从真实应用处理循环开始计时，直至入睡；没有缩短行走时间。家点横坐标 263，出发脚点 (247,334)。

|入口距家点|放开到上垫开始 / 两轮|放开至入睡 / 两轮|唤醒后结果|
|---|---|---|---|
|[近 39 px](after-near-sleep.png)|1.615 / 1.614 s|2.731 / 2.731 s|回入口内侧，待机|
|[中 225 px](after-mid-sleep.png)|5.815 / 5.815 s|6.932 / 6.931 s|返回原家点附近，待机|
|[远 960 px](after-far-sleep.png)|22.531 / 22.548 s|23.665 / 23.664 s|返回原家点附近，待机|

- 每次远端入睡后，在自然帧循环下连续点击同一软垫 **10/10**，共用 3.68 / 3.65 秒。每次等待 0.29 秒让前一轮高亮消失，单次有 32,168 个像素变化，睡眠时钟一直向前。最慢从窗口收到释放至首次反馈帧 2.157 / 1.776 ms。含所有家具最慢 26.171 / 25.019 ms（铃球等到首个非原位帧）。不是物理鼠标到显示器亮起的端到端延时。
- 入睡后调用原唤醒逻辑并按 25 ms 步进离垫，近中远分别约 5.45 / 10.93 / 27.63 秒回到待机。其他物件也通过 Win32 点击，后续动画用同样逻辑步进：[进食](after-eat.png)、[观察](after-observe.png)、[音乐盒](after-listen.png)、[单击拨球](after-rolling.png)，球滚动约 108 px 停稳，未额外引发追逐。
- 受限时给出非模态原因：[位置锁定](after-restriction-locked.png)、[固定范围](after-restriction-fixed.png)、[减少动作](after-restriction-reduced.png)、[小院睡眠](after-restriction-sleep.png)、[被挡](after-restriction-blocked.png)，以及上表铃球限制。程序另查空间不足和造型无步态。

**三、真人鼠标。** 未做。投递只证明自有原生窗口能收到并执行，不等价于真实桌面命中、透明穿透、物理鼠标抖动、跨屏缩放、独立 QA 或人工听感验收。未读个人档。

## 复跑与门禁

旧回归共 **6,398** 条：P07 1,218、P06 1,999、P05 673、P04 335、P03 1,006、P02 579、独立桌面 67、旧家具 371、生活 150。上述通过项均退出 0，逐次确认 Godot 退出。开发中另有一次专项脚本类型推断错误，显式声明 bool 后再采集，未计为通过。原始测试目录名见 [comparison.json](comparison.json)，相对 `tmp/checks`。

```powershell
$env:GODOT_BIN='D:\godot\Godot_v4.7.2-stable_win64.exe'
# 每项重设 GARDEN_GUARD_REPORT_DIR 到新的子目录。一次一个，退出后继续。
python -B -X utf8 tools/run_s5_runtime.py s6_pet_furniture_gate_test --timeout 90
# 依次替换为 s6_pet_bed_test、s6_pet_sleep_test、s6_pet_travel_test、s6_pet_routes_test、
# s6_pet_intent_test、s6_pet_gesture_test、s6_pet_desktop_test、s5_pet_furniture_test、
# s5_pet_life_test，最后再跑一次首行
$env:P01_POST_HELPER=(Resolve-Path 'design/garden-guard/s6-pet-serial/P01/post_p01.py').Path
$env:P01_PYTHON=(Get-Command python).Source
python -B -X utf8 tools/run_s5_runtime.py s6_pet_furniture_gate_test --visible --timeout 80
powershell -NoProfile -File tools/check.ps1 -Godot $env:GODOT_BIN -Report tmp/checks/S6-P08-gate-20261213-01/asset_check.json
python -B -X utf8 design/garden-guard/validate_plan.py
```

可见项仅在无其他 Godot 时单实例运行。修前帧仅在旧源码上用 `P08_RECORD_BASELINE=1` 复现。全检仍退出 1：测试前后 `fog_body.svg`、`fog_smile.svg`、`fog_sleep.svg` 三份 SHA 与登记不符，文件均仅一个 LF，内存转为 CRLF 后完全匹配。原始值见 `tmp/checks/S6-P08-20261213-preflight/hashes.json` 和对照文件。未改素材或政策。单独隔离 Godot 资源复验 387 动画、3,419 帧通过，不替代全检。

下一卡 **T01**，同条件采集三位打字伙伴，先保护萝卜猫原姿和时序，不重画。
