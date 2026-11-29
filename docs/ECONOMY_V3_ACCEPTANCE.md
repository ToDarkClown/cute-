# Economy V3.0 最终验收与 V3.1 真人数据采集

2026-11-28 · Windows · Godot 4.7.2 Standard · S5 源码工程

本轮以正式经济配置和正式战斗模型进行验收。新功能使用开发模式和本地隔离档，验证使用自动化断言和脚本轨迹。正式价格、收益系数、卡包概率及战斗属性沿用本轮开始时的配置。未执行人工试玩、发布构建或打包。

## P0 遗留回归

同一台 Windows 机器用原生窗口运行 `s5_app_test --preview`。重构前基线为 Git `6418419` 的完整 `game/` 快照，独立导入并使用隔离用户目录。重构前和当前均为 **203 项中 151 项通过、52 项失败**，断言名和顺序完全相同。当前套件仍报告失败。 [重构前](../tmp/checks/economy_acceptance/baseline/s5_app_test.json) · [当前](../tmp/checks/economy_acceptance/native_final/s5_app_test.json)

- **49 项桌宠动画断言**。测试直接设置 `camp.life_clip` 后断言 `AnimatedSprite2D.animation` 同名。桌宠 V2 的 `sync_body()` 根据移动速度、自主状态、家具和拖拽姿态决定显示，拾取沿用静态轮廓，篮球鸡的进食还有专门分支。两次都复现，分类为重构前的过期期望，实际动作观感另留真人验收。
- **2 项篮球鸡帧资源和缩放断言**。同一旧快照复现，分类为重构前的美术期望差异。当前证据不能证明视觉是否达到原意。
- **1 项 HWND 原生边框断言**。桌宠窗口的 HWND 同批检查通过。小游戏代码明确启用无边框窗口及自绘缩放手柄，这一结果有程序行为解释。其他 DPI、驱动与缩放交互留待复核。
- **归因**。52 项中 Economy V3 新增失败为 0。三个行为类别都已进入基线。提交记录能定位桌宠 V2 和机台窗口的实现历史，无法把这 52 行可靠归给某一并行 Agent。暂未确认纯环境导致的失败。
- **本轮额外复现并修复**。小游戏结算和小院收获同帧时，动画增量原先读取全局钱包差值，现在使用本局已到账与上一检查点之差。打砖块延续使用正式经济时钟边界，存档按实际关卡／分数范围校验关卡和终局事件。发现后续工作树放宽快照水位检查后，恢复了陈旧快照拒写，并验证旧余额和旧所有权无法覆盖新交易。主线视图并行改造中另修复四处重复挂载标签、接回已有菜地控件，并修复 10 亿余额末位被裁切。

### 52 项原始名称

1. `life rendered bigmouthwalk`。桌宠 V2 动作入口断言已过期。
2. `life rendered bigmouthplay`。桌宠 V2 动作入口断言已过期。
3. `life rendered bigmouthheld`。桌宠 V2 动作入口断言已过期。
4. `life rendered bigmouthland`。桌宠 V2 动作入口断言已过期。
5. `life rendered bigmouthdrowsy`。桌宠 V2 动作入口断言已过期。
6. `life rendered bigmouthcelebrate`。桌宠 V2 动作入口断言已过期。
7. `life rendered healerwalk`。桌宠 V2 动作入口断言已过期。
8. `life rendered healerplay`。桌宠 V2 动作入口断言已过期。
9. `life rendered healerheld`。桌宠 V2 动作入口断言已过期。
10. `life rendered healerland`。桌宠 V2 动作入口断言已过期。
11. `life rendered healerdrowsy`。桌宠 V2 动作入口断言已过期。
12. `life rendered healercelebrate`。桌宠 V2 动作入口断言已过期。
13. `life rendered longneckwalk`。桌宠 V2 动作入口断言已过期。
14. `life rendered longneckplay`。桌宠 V2 动作入口断言已过期。
15. `life rendered longneckheld`。桌宠 V2 动作入口断言已过期。
16. `life rendered longneckland`。桌宠 V2 动作入口断言已过期。
17. `life rendered longneckdrowsy`。桌宠 V2 动作入口断言已过期。
18. `life rendered longneckcelebrate`。桌宠 V2 动作入口断言已过期。
19. `life rendered fogwalk`。桌宠 V2 动作入口断言已过期。
20. `life rendered fogplay`。桌宠 V2 动作入口断言已过期。
21. `life rendered fogheld`。桌宠 V2 动作入口断言已过期。
22. `life rendered fogland`。桌宠 V2 动作入口断言已过期。
23. `life rendered fogdrowsy`。桌宠 V2 动作入口断言已过期。
24. `life rendered fogcelebrate`。桌宠 V2 动作入口断言已过期。
25. `life rendered mushroomwalk`。桌宠 V2 动作入口断言已过期。
26. `life rendered mushroomplay`。桌宠 V2 动作入口断言已过期。
27. `life rendered mushroomheld`。桌宠 V2 动作入口断言已过期。
28. `life rendered mushroomland`。桌宠 V2 动作入口断言已过期。
29. `life rendered mushroomdrowsy`。桌宠 V2 动作入口断言已过期。
30. `life rendered mushroomcelebrate`。桌宠 V2 动作入口断言已过期。
31. `life rendered bellwalk`。桌宠 V2 动作入口断言已过期。
32. `life rendered bellplay`。桌宠 V2 动作入口断言已过期。
33. `life rendered bellheld`。桌宠 V2 动作入口断言已过期。
34. `life rendered bellland`。桌宠 V2 动作入口断言已过期。
35. `life rendered belldrowsy`。桌宠 V2 动作入口断言已过期。
36. `life rendered bellcelebrate`。桌宠 V2 动作入口断言已过期。
37. `HD life frame deepseek`。重构前已存在的篮球鸡帧资源／渲染倍率期望差异。
38. `HD art preserves logical actor size deepseek`。重构前已存在的篮球鸡帧资源／渲染倍率期望差异。
39. `life rendered deepseekwalk`。桌宠 V2 动作入口断言已过期。
40. `life rendered deepseekeat`。桌宠 V2 对篮球鸡的进食使用独立表现。
41. `life rendered deepseekplay`。桌宠 V2 动作入口断言已过期。
42. `life rendered deepseekheld`。桌宠 V2 动作入口断言已过期。
43. `life rendered deepseekland`。桌宠 V2 动作入口断言已过期。
44. `life rendered deepseekdrowsy`。桌宠 V2 动作入口断言已过期。
45. `life rendered deepseekcelebrate`。桌宠 V2 动作入口断言已过期。
46. `life rendered claudewalk`。桌宠 V2 动作入口断言已过期。
47. `life rendered claudeplay`。桌宠 V2 动作入口断言已过期。
48. `life rendered claudeheld`。桌宠 V2 动作入口断言已过期。
49. `life rendered claudeland`。桌宠 V2 动作入口断言已过期。
50. `life rendered claudedrowsy`。桌宠 V2 动作入口断言已过期。
51. `life rendered claudecelebrate`。桌宠 V2 动作入口断言已过期。
52. `actual arcade HWND has visible native resizable frame`。小游戏已使用自绘无边框窗口与独立缩放手柄，原生标题栏样式期望已过期。

## P1 百关验证

30 个独立 Godot 进程按每章十关运行，每套天赋覆盖 100 关。每条轨迹从正常的备战入口进场，使用正式波次、粮食和布阵，记录逐波守卫生命、设施与战斗报告、仓库／萝卜筐／运菜车、粮食、模拟时间、运行耗时和技能次数。阶段树只购买进入该关前由累计首通金与关卡门槛可承担的指定九节点路线，满树购买全部 28 节点。三套均使用同一自动队伍策略且不使用外援。 [300 条逐关轨迹](../tmp/checks/economy_acceptance/campaign/campaign.json)

- **零天赋** 100/100，同策略首次全部获胜。战斗耗时中位 170.55 秒，最长 266.50 秒。最后十关最低波末守卫合计生命比 76.2%。
- **阶段天赋** 100/100，同策略首次全部获胜。中位 153.88 秒，最长 224.00 秒。最后十关最低波末守卫合计生命比 80.2%。
- **满天赋** 100/100，同策略首次全部获胜。中位 152.55 秒，最长 227.30 秒。最后十关最低波末守卫合计生命比 78.0%。
- 三套 300 条轨迹的仓库最低 10/10、漏怪为 0、主动技能为 0。G097 运菜车以 6/6 到达，G100 双筐都是 6/6。G100 零／阶段／满树终局守卫生命比约 86.9%／92.4%／93.5%，剩粮 2／0／0，模拟耗时约 198／186／185 秒。最后十关三套策略剩粮都在 0–2，反映脚本的持续粮食投入。
- **边界压力复测**。G082、G092、G097、G100 每关追加两套四人简化布阵及一次完整策略对照。共 8 次失败、4 次胜利。四人无技能和四人哨声组均失败，哨声组共成功施放 10 次，仍有 6–10 个漏怪。G100 两组均损失至少一只萝卜筐。完整策略在同四关可恢复胜利。另用真实重试入口核对失败 0 金币、重试沿用种子并生成新出征 ID。 [压力样本](../tmp/checks/economy_acceptance/pressure_corrected/economy_v3_campaign_test.json)
- 逐关测试验证正式选关门槛、28 天赋购买与前置、100 关首通及重复结算。百关首通合计 337,500，重打每关 500–1,050，G001 为 500，G100 为 1,050。同一场出征重复调用结算会被拒绝。
- 脚本战斗时间从波次推进得出。选关、阅读、布阵等待、暂停和真人重试耗时需真人样本。结论是此布阵对后期守位与持续补位的利用明显，阵容合理性对难度的解释力大于这 300 条轨迹的胜率。

## P2 经济全链路

- 初始钱包、旧档 ×100、旧卡包与已付押分迁移、原始旧档字节备份、损坏主档恢复、写盘回滚和同档隔离均以专项验证。正式钱包只有一个永久余额，水果机和三轴机使用会话筹码。四地块自动起种、浇水、收获分别记账，后台推进和存档往返覆盖四地。退出之后没有离线补产。
- 动态商城、天赋、玩具、家具和扩建价格来自正式模型。原生 UI 用例覆盖小院扩建入口、主界面 10 亿金币显示、商城扣款、卡包买入与返还及两台免费机台。10 亿金币数字动画按 101 个时间点检查单调性、结束值和固定时长，普通和大字号均校验文本实际宽度。 [修复后截图](../tmp/checks/economy_acceptance/ui_final/economy_max_wallet.png)真实设备持续帧时间、系统休眠与唤醒仍待记录。
- 小游戏以现行代码和专项目标核对结束条件。接种子有效计时 120 秒，提前退出放弃未完成的一局。打砖块耗尽球命，清盘推进；泡泡龙触底失败，清盘推进；祖玛珠链到终点进入失败／重试，清关继续推进；弹珠台用尽可用球；空战摧毁 Boss 或机体生命耗尽。支持的主动退出由各玩法处理。旧轮次迁移保留旧机制相应边界。
- 六款技术小游戏的实际钱包结算专项通过。生成关卡、超长时钟和高分终局作了边界注入与真实写盘，覆盖打砖块第 50,000、泡泡龙第 500,000、祖玛第 400,000 及弹珠台的百万秒级时钟。该测试不能代替长时间连续前台运行。
- 奖励分解由正式登记器按检查点算常规额、有效时间安全上界和首次节点额。结果页取实际到账，钱包满额用例证明有 900 常规额度、仅到账 100，剩余 800 计入钱包上限差额。P5 的相同口径通过 208 个 Godot／Python 边界向量核对。
- 已以 `test_race` 接入样例验证独立策略回调、并入信用交易、防重、写盘与重读。新玩法可以复用现有核心钱包来源与协议。完整运行时接入仍需适配自己的入口、可恢复状态和界面，目前通用大厅分发及 S5 存档校验部分分支显式列举玩法。

## P3 开发统计

从仓库根目录启动。指定测试档及批次名后按 **F8**，主窗口、陪伴窗口及其菜单入口都支持。控制台会打印实际目录和导出路径。导出为本地 JSON，名称包含时间，同一进程可多次导出。记录使用固定规模的聚合字段，导出在后台线程完成。无联网遥测。

```powershell
$godot = 'E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
& $godot --path game -- --economy-dev --economy-profile=A --economy-run=case-01
```

- `wallet` 为当前永久余额。毛收入、消耗、净收入从本进程成功提交的交易累计，测试档初始化本金与已有进度在采集开始前建立。
- `channels` 分列主线首通与重打、四地块、各小游戏、天赋、商城、玩具、家具、扩建和卡包扣款、返还、完页等奖励。小游戏记录常规奖励、首通额、实得、两类上限截留、总分、最高分、清关、失败与结算次数。失败记录同时含重复、余额不足、购买门槛阻止和存档提交失败。
- `real_seconds` 为进程经过时间。主线有效时间是可操作战斗的真实时间；技术小游戏按正式有效模拟时间记录，等待、暂停及纯演出不计入该时钟。免费机台和打字记录可见时段，卡包记录台面活动时间。`garden_production_seconds` 为模型生产时间，`parallel_seconds` 为两种活动的重叠时间。同一段墙钟不因并行而累计两次。每分钟／小时收益按相应通道的有效时间计算，地块以小院生产时间为分母。
- 目前不记录真人在主线选关及筹备中的有效操作细分。真人表单补记选关、布阵、阅读、等待和失败重试时长。局中尚未提交的成绩需要结束／到达检查点后进入奖励统计。

## P4 独立测试档

持久路径为 `user://economy_dev/<档位>/<批次>/`，通常由 Godot 解析到 Windows `%APPDATA%/GardenGuardS1/economy_dev/`。同档位和批次续用，换一个字母数字、连字符或下划线批次名即可开新档。只有 Godot 编辑器引擎运行源码时接受开发参数。

- **A** 新玩家，6,000 金币，G001，空天赋树。
- **B** G001–G010 已清，默认进 G011。
- **C** G001–G050 已清，默认进 G051。
- **D** 100 关已清，默认进 G100 重打。
- **E** 四块生产地、四地托管，默认进小院。
- **F** 永久钱包 1,000,000,000，可从商城、天赋和大额表现开始测试。
- B–D 复现关卡和解锁进度，测试本金统一为 6,000，没有预买天赋、商城外观或虚构历史收入。开发模式下普通玩家的档案目录不会被测试档初始化触碰。

## P5 仿真

仿真从实际 Godot 导出商品价格、适用守卫、天赋、卡册名单及奖励测试向量。依付费预算、余额、关卡前置、物品所有权及卡册收集推进；使用独立的行为和购物随机流。卡包预算由赚到的非卡包收入分配，在可负担事件触发购买。五随机种子衡量样本离散性，并输出常规奖励和含首通的独立每分钟结果。 [完整仿真 JSON](../tmp/checks/economy_acceptance/simulation.json) · [旧仿真快照](../tmp/checks/economy_v3_simulation.json)

100 小时从五次结果中取钱包中位的那一次。金币净收入为毛收入扣除支出，钱包再加 6,000 初始金。

- 主线。无消费钱包 1,050,150。正常消费样本的毛收入 1,051,500、支出 1,046,800、净收入 4,700、钱包 10,700。
- 小院。无消费钱包 355,120。正常消费样本的毛收入 1,039,840、支出 301,000、净收入 738,840、钱包 744,840。
- 小游戏并行小院。无消费钱包 2,846,078.0。正常消费样本的毛收入 4,115,698.0、支出 1,423,200、净收入 2,692,498.0、钱包 2,698,498.0。
- 综合。无消费钱包 1,056,098.0。正常消费样本的毛收入 1,194,147.0、支出 1,161,200、净收入 32,947.0、钱包 38,947.0。
- 收藏。无消费钱包 1,664,470.0。正常消费样本的毛收入 3,032,940.0、支出 1,956,700、净收入 1,076,240.0、钱包 1,082,240.0。

- 小游戏样本使用合成分数、时长和清关数。失败／普通／高分权重采用 25／60／15。常规与含首次路线奖励分开，首奖只在进度推进到合格节点时给一次。主线战斗时间取逐关阶段树轨迹，消费策略共用轨迹以比较钱包。选关、布阵、波间等待和 25% 失败率为单独假设。技术小游戏样本按续玩下一关估计阶段推进，另列同路线的常规重玩时薪。打完百关后循环重打 G100。
- 小院使用托管并模拟已浇水的 180 秒作物周期。从小院启动小游戏时允许并行。主线片段里没有附加小院收入。100 小时为仿真地平线。
- 正常消费场景记录天赋、商城、玩具、家具、扩建、卡包扣款、首次收藏溢价、重复卡基础返还和完页奖励。输出保留各支出来源及资产 ID。脚本按角色使用不同预算和购买概率。概率、分数分布、选择界面耗时和长时间习惯待真人估计，避免用仿真样本调整正式经济。

## P6 最新测试结果

- **经济专项 285/285，新增验收 892/892**。新增专项包含逐关解锁、首通／重打、陈旧快照、目标压力的重试入口和超长存档。 [经济专项](../tmp/checks/economy_acceptance/final_regression/economy_v3_test.json) · [新增验收](../tmp/checks/economy_acceptance/final_regression/economy_v3_acceptance_test.json)
- **开发档 193/193，经济原生 UI 9/9**。A 档含同帧到账，F 档含钱包封顶和计数动画。 [A 档](../tmp/checks/economy_acceptance/fixtures/A/economy_v3_acceptance_test.json) · [F 档](../tmp/checks/economy_acceptance/fixtures/F/economy_v3_acceptance_test.json) · [原生 UI](../tmp/checks/economy_acceptance/ui_final/economy_v3_test.json)
- **原生与小游戏专项**。商城 184、免费机台 709、卡包 556、小游戏大厅 135、技术机台 287、综合细节 513 项均通过。技术机台四条旧奖励断言已更新为检查泡泡龙格式化前后余额、祖玛即时检查点和弹珠台实际到账，保留原 UI 位置、时间和玩法状态检查。该次原生弹珠台样本帧耗时 p50 12.71 ms、p95 15.08 ms，采样仅覆盖单机单次专项。 [原生机台](../tmp/checks/economy_acceptance/native/s5_arcade_deluxe_test.json)
- **模型与战斗**。S5 模型 974、战斗 V2 1,337、技能 420、旧档兼容 307、泡泡龙 1,013、空战 1,181、打砖块 137、打砖块生成关 6,256 项通过。正式资源检查 992 张图、387 条动画与 3,419 帧通过。主线静态规则 2,621 项及方案校验 21 项通过。 [资源检查](../tmp/checks/asset_check.json)
- **综合应用**。203 项中 52 项与重构前一致，分类见 P0。当前合入源码的经济验收通过；设备休眠、跨 DPI 和真人收益习惯仍需实测。

## 本轮文件

- 运行时。`game/scripts/garden_guard/economy/dev_statistics.gd` 与 UID、`economy/wallet.gd`、`economy/arcade_registry.gd`、`s5_app.gd`、`s5_model.gd`、`s5_companion.gd`、`s5_save_store.gd`、`s5_main_view.gd`、`sky_view.gd`、`sky_progress.gd`、`breakout_rules.gd`。同一组运行时代码中已有并行改动。
- 验证。`game/tests/s5_campaign_test.gd`、`economy_v3_acceptance_test.gd`、`economy_v3_campaign_test.gd`、`economy_v3_simulation_data.gd` 与三个新专项的 UID、`economy_v3_test.gd`、`s5_arcade_deluxe_test.gd`。
- 工具和文档。`tools/run_economy_v3_campaign.py`、`tools/simulate_economy_v3.py`、本报告。

## 复验命令

```powershell
python -X utf8 tools/run_s5_runtime.py economy_v3_test
python -X utf8 tools/run_s5_runtime.py economy_v3_acceptance_test
python -X utf8 tools/run_economy_v3_campaign.py --output tmp/checks/economy_acceptance/campaign
python -X utf8 tools/simulate_economy_v3.py --campaign-report tmp/checks/economy_acceptance/campaign/campaign.json --output tmp/checks/economy_acceptance/simulation.json
python design/garden-guard/validate_plan.py
```

## 真人验证与剩余风险

1. A–D 分别测选关、布阵、休整和重试的时间。记录失败原因、放置人数、后期守卫与目标生命，配合 F8 统计核对首通与重打购买力。
2. E 测一段前台小院、最小化、从小院开小游戏和退出后的差异。加测 Windows 睡眠／唤醒和不同 DPI，查看每块地收益和并行时间。
3. F 在余额上限附近分别完成常规奖励、首通节点、卡包返还及多地同时收获。对照钱包、每条汇总和视觉读数。
4. 六款技术局采样分数、失败与清关耗时，单独记录继续、主动退出、暂停和重试。优先补实测的小游戏高分尾部和长时间连续运行。
5. 52 条综合套件遗留断言需要用真实桌宠动作及自绘窗口的功能性证据复核。当前工程验收为本次实现者自审，缺真人体验和独立观察者证据。
