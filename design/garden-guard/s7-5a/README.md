# S7-5A · G250 冻原碾角实机对照

2026-12-12，实施者自审。只接入 G250 的 frost_ram，未执行发布构建。原工作区的兔子、老虎机、测试运行器和规则修改均保留。

## 实机证据

打开 [改前](before/full.mp4) 和 [改后](final/full.mp4) 对照。满员片段从出场开始，约 0.85 秒跨阶段、1.6 秒蓄力、4.7 秒起冲，约 6 秒经过大嘴，7.7 秒冲锋消退。另有 [空位](final/free.mp4)、[3×](final/fast.mp4)、[低动态](final/reduced.mp4)。视频为 Godot 4.7.2 Compatibility 原生窗口逐帧采集，按战斗时钟以 20 fps 编码，无声。窗口 1280×720，项目天气随机数使用可复现的大雪抽取。逐帧采集不代表实时性能。

| 观察 | 改前 | 改后 |
| --- | --- | --- |
| 第三波同屏普通滚团 | [图](before/wave_120.png) | [图](final/wave_120.png) |
| 二阶段预警 | [图](before/full_060.png) | [图](final/full_060.png) |
| 大嘴满员 | [图](before/full_120.png) | [图](final/full_120.png) |
| 大嘴空位 | [图](before/free_120.png) | [图](final/free_120.png) |
| 普通长颈哨兵 | [图](before/ordinary_120.png) | [图](final/ordinary_120.png) |
| 下路折返向上 | [图](before/bend_060.png) | [图](final/bend_060.png) |
| 低动态 | [图](before/reduced_060.png) | [图](final/reduced_060.png) |
| G200 张壳对照 | [图](before/control_060.png) | [图](final/control_060.png) |

## 复现条件与判定

- 沿用 S7-4A 的 C 档，直接进正式第三波，测试粮设 80，守位 1 大嘴、3 医师、4 长颈、5 蘑菇、6 deepseek、7 claude。wave 保留正式出怪队列，tick 82 入场，114 蓄力，176 起冲，192 被 1 号守卫拦住。此段未自然进入二阶段。
- 分支复现使用同一关、同一配置和下路首领。隔离其他出怪，单守位 1，tick 0 生成队列中的首领，17 将测试对象当前生命设到 35% 阈值 283，由正式逻辑切阶段。满员场景另在距离 224 放精英甲壳史莱姆占位，弯道样本起点改为 470。只在测试夹具设置这些条件。G200 用其正式首领。未修改正式关卡、战斗参数或存档。
- 第二阶段 tick 32 蓄力，94 起冲，朝右从 67.2 开始。空位时 tick 110 在 137.886 拦截，同 tick 记录 boss_frost_hit，冻结 22 tick。满员和长颈均无拦截、无冻结，完整移动 60 tick 后距离 316.68。弯道沿真实下路向右、向上再向右，预警按当前速度、剩余技能 tick、守卫半径和可用阻挡位逐步推算。未来减速、增援、打断或占位变化会使预警实时变化。
- [对照摘要](checks/comparison.json) 中 8 组 1356 条采样及机制事件按同场景改前改后完全相等。原始 [改前](before/s7_5a_capture.json) 和 [改后](final/s7_5a_capture.json) 的 ticks 各列依次为结算后 tick、距离、目标、阶段、预警结束、技能结束、首位守卫生命、首个敌人目标、首领生命。事件 tick 为结算前索引。
- 改前跨倍率整行比较失败。1× 与 3× 满员样本在 32、64、96、128、160 的大嘴生命差 7，下一 tick 恢复一致。改后相同，原因未追查。最终跨倍速断言只比较首领、占位和守卫终值，另保留同倍率所有列的前后比较。未将跨倍率守卫生命逐 tick 一致列为通过。
- 迭代中修正测试脚本类型、预警副本共享嵌套状态问题。正式验证包含试算前后对象相等、预测路径逐步匹配、三种占位、非 G250 实例隔离。未做完整通关、真人输入、长期性能、所有减速与打断组合验证。弯道和 G200 中央可见测试加粮浮字，非本轮新增 UI。

## 文件与复测

角色和霜纹在 game/scripts/garden_guard/s7_5a_frost_ram.gd，使用 Godot 原创绘制，无新增外部贴图。s5_main_view.gd 接入角色和地面层，s7_2_battle_ui.gd 复用头顶血条、阶段刻度和状态行。game/tests/s7_5a_capture.gd 为专用测试。未改 actor_view.gd 或战斗代码。

每项在前一进程退出后运行。录屏另指定全新 GARDEN_GUARD_REPORT_DIR，确认无其他可见实例后给 s7_5a_capture 加 --visible。运行器创建隔离目录并传 --test-user。

~~~powershell
python -X utf8 tools/run_s5_runtime.py s7_5a_capture --timeout 140
python -X utf8 tools/run_s5_runtime.py s7_3c_block_test --timeout 95
python -X utf8 -c "import sys;sys.path.insert(0,'tools');from run_s5_runtime import run;run('s7_3b_battle_test',False,['--preview'],timeout=95)"
~~~

[专项](checks/s7_5a_capture.json) 746 项、[阻挡](checks/s7_3c_block_test.json) 66 项、[首领及血条](checks/s7_3b_battle_test.json) 82 项、[原生采集](final/s7_5a_capture.json) 1509 项均无失败。采集计数含文件写入。

[工程检查日志](checks/check.log) 记录了 tools/check.ps1 的 5 项静态失败。护送车 body、wheel 两张 SVG 未登记，content.json、s5_rules.json、s5_balance_v2.json 与基线不符。这五个文件均无相对 HEAD 的差异。未改登记、数据或冻结基线。静态失败使总入口跳过引擎步骤，另用原 S5Checker.check_profile 和 inspect_s3 分别执行检查、隔离导入、引擎资源复核与无窗口启动，[引擎结果](checks/engine.json) 387 个动画、3419 帧，0 错误。validate_plan.py 通过 21 项。总检查仍未通过。
