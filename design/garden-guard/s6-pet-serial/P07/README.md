# P07｜已拥有的旧小床可以点了

2026-12-13 · Win10 / Godot 4.7.2 · `b5cbafce` + P01–P06。实施者自测，非独立 QA。专项通过，整体部分通过。保留其他工作区变更；没有导出、提交、读玩家档、添加商品、改资产或动售价。

## 为什么可以适配

[旧阶段报告](../../S6-桌宠第二三阶段-桌面空间与自主生活系统重构报告.md)明确把旧小床、摇椅等保留作装饰。P01 已有复现；本轮又在正式修改前实测一份隔离旧档：仅拥有 `bed`，`placed="bed"`、`furniture_x=.75`，无 `desktop_furniture`。校验、保存、读盘、迁移独立窗、菜单收起／摆放均成功。正式菜单行是“小床 / 已摆放 / 收起”，原提示“桌面装饰”，没有小床的账号看不到它；点击原生子窗后始终待机。没有证据能断言某位玩家用的就是它。

- `s5_pet_profiles.gd` 保留了小床原图 `rest_mat`、动作 `sleep`、时长 10 秒及名义价格 35。历史 `offset=-42` 是旧单画布旁站位置，不是独立窗口床面。现有 `rest_mat.svg` 是 128×64 椭圆薄垫，床面圆心 (64,29)、内侧半径 (47,18)，底面最下缘 y=60。可以复用八位伙伴原睡姿和 `fit.rest`，把脚放在内圈略靠下方 (64,35)，保持原 82×45 逻辑窗口，并不冒充棉软垫。
- `s6_desktop_furniture.gd` 只允许**已拥有、已摆放、窗口可用**的旧床接收手动访问，仍不加入 `USE`。菜单用该表决定当前商品，不能把历史装饰重新上架。未拥有者仍不可见、不可买、不能绕过所有权摆放；它不进入自主队列，不使用软垫冷却。共用图标的摇椅仍仅装饰。
- `s5_pet_life.gd`：上床时检测真实锚点，左右按床底 y=60/64 设入口，底部保留第三入口；5 px 小弧线沿用同一预检和动态轨迹。落座后用薄垫接触影，不显示软垫前沿。复用 P06 两帧趴下、贴地呼吸、醒来与步行离开；按旧配置睡 10 秒，不增减资源、亲密或小院睡眠。手动跨附近圈的访问仍按原规则返回；移床、收起和换目标有各自清理。
- `s6_pet_menu.gd` 只更新已拥有小床的提示为“单击小床，让伙伴上床打个盹”。菜单顺序、名称、摆放、收起和原有购买白名单不变。新增 `game/tests/s6_pet_bed_test.gd`、UID，更新 `s6_pet_gesture_test.gd` 原本期待旧床零响应的断言并加入同图摇椅对照。回退仅限上述相对 P06 的差异。

## 实机与复测

[旧床原版](before-visit.png) · [修后同条件](after-visit.png) · [八位伙伴](after-owners.png) · [各组结果、旧档和门禁记录](comparison.json)

原生 Windows 定向 `WM_LBUTTONDOWN/UP` 只投递到当前隔离进程的家具 HWND，先核对父进程、窗口归属、可见与尺寸。没移动系统指针。两版均用默认萝卜猫，附近、未锁、允许动作，伙伴起点 (247,334)，小床左上 (318,217)、237×130。状态按 25 毫秒步长推进；截图按两扇游戏视口的实际位置合成，不读取桌面。从左到右、逐行：0 / 1.6 / 2.2 / 3.5 / 12.625 / 17.4 秒。原版始终待机；现在立即响应、上床、趴下、睡着、伸懒腰、离开后待机。首版接触影偏低，终版上移并收窄。八人按 claude、bigmouth、healer、fog、bell、longneck、deepseek、mushroom 排列。能看出原有的小床图较简单，未擅自换图。

- 旧档迁移落点相对原宠物窗口 (136,128)，**未重摆即能点、能睡、能离开**。验证收起再摆、存档读回保留同一 ID、持有列表及位置；未拥有不可见且购买被拒绝，金币不变。
- 八人 × 两档家具 DPI（96、192）× 三入口（左 1×、右 0.5×、下 2× 伙伴大小）共 48 组。1–3 px 微移仍响应；睡中连点不延时，10 秒自然醒，实际脚点误差 <0.65 px，最终位置误差 <1.75 px。包括移动中断、收起、菜单唤醒、锁定、占位、与软垫互换访问、窗口失去持有资格、切打字再恢复。
- 开发中两轮暴露并定位同 3 个半倍率右侧出口失败：萝卜猫两档和雾团 96。入口与障碍带只有 1 物理像素，行走结束误差和整窗取整可能把脚点留在边界上，回家误判被自身阻挡。小床入口改为至少 2 物理像素余量，不扩大活动范围、不挪用户家具。对应失败目录 `S6-P07-20261213-dev2`、`dev3` 留存，未计入终版通过数。
- 终版 P07 两轮各 **1,218/1,218**，逐项相同；旧回归 P06 1,999、P05 673、P04 335、P03 1,006、独立桌面 67、旧家具 371、生活 150、手势 579，共 **5,180** 条。原生基线 20、终版 70；均退出 0、逐次确认 Godot 退出。非真人鼠标、真实个人旧档、多屏系统点击穿透、主观连续动画或发包验收。
- 正式全检仍退出 1，仅旧雾团三份 SVG 尾换行哈希；独立隔离 `S5Checker.inspect_s3` 检查 387 动画、3,419 帧通过，无新增错误。正式门禁不得记作通过。

## 重现

工程根设置 `$env:GODOT_BIN='D:\godot\Godot_v4.7.2-stable_win64.exe'`，每次新设 `$env:GARDEN_GUARD_REPORT_DIR`，启动器自动隔离。原始目录见 comparison.json，相对 `tmp/checks/`。历史基线只在 P06 源码上以 `P07_RECORD_BASELINE=1` 做，不在修复后冒充复现。可见项仅当没有其他 Godot 进程时单独运行。

```powershell
python -B -X utf8 tools/run_s5_runtime.py s6_pet_bed_test --timeout 90
# 八项依次替换上一行的测试名；结束后再执行一次首行
# s6_pet_sleep_test, s6_pet_travel_test, s6_pet_routes_test, s6_pet_intent_test,
# s6_pet_desktop_test, s5_pet_furniture_test, s5_pet_life_test, s6_pet_gesture_test
$env:P01_POST_HELPER=(Resolve-Path 'design/garden-guard/s6-pet-serial/P01/post_p01.py').Path
$env:P01_PYTHON=(Get-Command python).Source
python -B -X utf8 tools/run_s5_runtime.py s6_pet_bed_test --visible --timeout 45
powershell -NoProfile -File tools/check.ps1 -Godot $env:GODOT_BIN -Report tmp/checks/S6-P07-gate-20261213-01/asset_check.json
python -B -X utf8 design/garden-guard/validate_plan.py
```

下一项 P08，分开家具功能、原生定向输入与真人鼠标指标。
