# G250 拦截撞击反馈精修 · 2026-12-13

单人实施自审。仅修改 game/scripts/garden_guard/s7_5a_frost_ram.gd 与新增 game/tests/s7_5a_impact_test.gd。未改业务、守位、预警、血条和天气。工作区其他角色材质、粒子等并行变更原样保留。两次录制间共享角色着色器有外部修改，守卫材质可能略有不同。

## 优先看这里

[1.5× 持续阻挡后第二次施放](final/repeat.mp4) 在约 1.06 秒时命中。首领第一次施放在 tick 94，110 被大嘴拦住。保留同场战斗到 tick 252 开始采集，282 再施放，施放、拦截、冻结同 tick。头肩前顶回弹一次，局部蓝色碎冰和守卫两侧冰壳提示冻结。上次拦截没有重播。

| 场景 | 录屏 | 事件及实测 |
|---|---|---|
| 1.5× 已阻挡原地施放 | [前](before15/held.mp4) / [后](final/held.mp4) | tick 94 拦截并冻结，357 ms |
| 1.5× 普通拦截 | [前](before15/plain.mp4) / [后](final/plain.mp4) | tick 94，仅雪尘，359 ms |
| 1.5× 跑动后拦截 | [前](before15/frost.mp4) / [后](final/frost.mp4) | tick 110 冻结，355 ms |
| 1× 已阻挡 | [播放](final/one.mp4) | 342 ms |
| 3× 已阻挡 | [播放](final/instant.mp4) | 施放、拦截同 tick，仅一次，373 ms |
| 3× 首步拦截 | [播放](final/first_step.mp4) | 施放前没有目标，tick 94 起冲即拦截，367 ms |
| 3× 正常冲锋 | [播放](final/triple.mp4) | tick 110 拦截，351 ms |
| 低动态 1.5× | [播放](final/low.mp4) | 保留接触标记与冰壳，无大回弹及飞散颗粒 |
| 二阶段冻结尚未就绪 | [播放](final/immune.mp4) | 有拦截、无冻结，只出雪尘 |
| 非拦截 | [满员](final/full.mp4) / [控制打断](final/interrupt.mp4) / [自然结束](final/end.mp4) | 三组均为零次 |

## 方法与范围

G250 正式第三波，C 档，单大嘴守位 1，1280×720，固定天气种子。测试直接取正式首领出怪项，跳过其他出怪。普通样本保留满血，二阶段样本把当前生命设到阶段阈值。已阻挡样本初始距离 145，首步场景 68，满员加入占位甲壳史莱姆，自然结束换长颈，控制及冻结免疫以测试状态构造。所有技能、拦截和冻结由原战斗结算。真实应用时钟运行，逐帧采集 Godot 窗口并用单调时钟时间戳编码，无声、无慢放。15 段均用 ffprobe 核对分辨率和时长。触发从 boss_intercepted 读取，冰冻核对同 tick、同首领、同守卫的 boss_frost_hit。播放按 340 ms 真实时间，实测为首个可见反馈帧至首个结束帧，含采样间隔。

[改前记录](before15/s7_5a_impact_test.json) 与 [最终记录](final/s7_5a_impact_test.json) 同场景机制事件全等。held、plain、frost 分别有 66、68、76 个共同采样 tick，距离、目标、守卫 HP 一致。[摘要](comparison.json) 包含每种场景起播次数、帧号、实测时长及事件。samples 列为微秒、战斗 tick、距离、目标、守卫 HP，改后末列为表现剩余秒。旧 s7_5a_capture 直接写只读 speed 未生效，旧报告的 3× 及跨倍速结论不采用。本专项通过 main_speed_index 切换并断言真实倍速。

复测入口为 python -X utf8 tools/run_s5_runtime.py s7_5a_impact_test --timeout 120。原生采集另加 --visible，使用新 GARDEN_GUARD_REPORT_DIR 并确认无其他窗口。测试用隔离配置与 --test-user。原生 12 场共 1206 项断言通过，含文件写入。重建角色与替换战斗字典均未重播。未验证实际磁盘读档、完整通关、手动操作和其他分辨率。

首次可见启动未取得画面，已中止并保留 [日志](before/s7_5a_impact_test.engine.log)。初版无窗口驱动缺少不可见窗口角色同步，已补齐。[无窗口](headless/s7_5a_impact_test.json) 162 项断言零失败，但共享角色着色器触发 [引擎错误](headless/s7_5a_impact_test.engine.log)，该次运行不记为通过。着色器随后被外部更新，复核因可用内存低于 512 MiB 被安全运行器终止，[末条日志](last-headless.log) 已保留，未再次运行 Godot。[check.ps1](check.log) 仍有上轮五项静态阻断，两张护送车 SVG 未登记及三份数据基线差异，未进入 Godot 资源检查。未修改基线。
