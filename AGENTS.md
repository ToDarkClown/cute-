# 守住萝卜田与桌边团子兔项目约定

## 测试安全约束（2026-11-30 封版起强制）

- 优先使用无窗口（`--headless`）测试；可见窗口测试只在必须验证原生窗口、输入或截图时进行。
- 可见窗口测试必须单实例串行执行，**不允许同时启动多个可见 Godot 实例**。
- 每项测试结束后必须确认对应 Godot 进程已退出，再开始下一项。
- 开发阶段默认只做短时性能测试；默认关闭持续 GPU 计数器采样。
- 不自动执行 30 分钟及以上的挂机测试；长测只在专门的测试机器上单独运行。
- 出现系统无响应、异常资源占用或进程无法退出时，立即终止本轮测试并保留最后一条日志，**不得连续自动重试**。
- 所有测试必须使用隔离存档（`--test-user` + 每次全新的 `APPDATA` / `LOCALAPPDATA` / `TEMP` 目录），禁止写入真实用户存档。

## 发布前验收事项（2026-11-30 登记；未修复或未测，不得记为通过）

1. `s5_app_test` 49 条角色帧断言：测试只调 `camp_goals.select_actor()` 不调 `app.commit()`，pet 模式视图不刷新导致精灵滞后一个角色；交桌宠阶段处理（改测试驱动，不改产品）。
2. `s5_app_test` 1 条街机 HWND 断言（原生可调整边框不可见）。
3. `s5_ui_redesign_test` 7 条既有失败（4 条街机分类数量、2 条最近游玩、1 条悬停）。
4. `s6_public_ui_test` 1 条押注徽标位置失败。
5. 30 分钟及以上长时间挂机测试（`tools/run_s6_garden_perf.py <证据目录> --soak`，1800 秒）。
6. 实际鼠标操作与透明窗口穿透测试（当前仅 `push_input` 脚本注入证据）。
7. 多显示器与不同 Windows DPI 测试（当前仅 1 屏 / 96 DPI）。
8. GPU 占用采样（当前仅引擎侧 FPS/帧时间与 CPU/内存低频采样）。
9. 4 项许可待复核（`check_licenses.py`：review 4、blockers 0）。

- 2026-12-01 跑灯水果机 V4.1 最终音画节奏精修（表现层，经济/存档/概率/音频素材未动）。**六个 P0**：(1) 三条冗余语音永久静音——`lucky_lamp` + `bonus_trigger` + `congratulations`，`fruit_v4.json` 给 `bonus_trigger` 补 `voice_enabled:false`，`s5_slot_voice.gd` 再加 `MUTED` 常量做播放层硬闸门（配置改回 true、录音在盘上都不出声），禁用后不产生任何等待尾巴。(2) 演出提前结束的真实根因三条：`draw_overlay()` 以 `motion` 为门（`duration` 到点整帧消失）、`cell_light()` 在 `duration` 之后才归零（玩家永远看不到）、`paid<=0` 时 `FruitWinEffect.begin()` 直接返回导致无收尾；统一改为「最后落点 + 0.60 s 完成保持 + 0.40 s 自然消散」，格子落地后只从 1.0 收到 `RESULT_GLOW=0.84` 就交给保持层。(3) 删除 `AWARD_PACE=2.0` 整体减速，改按真实格数计拍：普通 0.60 s/格、开火车与超级大奖 0.70 s/格、幸运彩金 3.0 s、复合奖段间 0.30 s 过渡；`train_landings(count)` 改为匀速落点并重生成 25 条 WAV（16.3→10.0 MiB），`audio_manifest_s5_fruit_generated.json` 重算 sha256。(4) 幸运送灯只保留跑灯：`SHOWS.lucky_lamp.engines` 由 `["ray"]` 改 `["lamp"]`，删掉横跨机台的连线光束，核心时长 2.664→1.865 s（70%）。(5) 扣款飘字单独走 0.40 s 时间轴（0.06+0.10+0.24，实测 432 ms 释放），只有 `cabinet_stake` 走这条短路径。(6) 新增开奖结果保持状态：`hold` 全部从已提交快照推导（灯格/主色/铭牌/派彩/净收益/余额/摘要），`hold_age` 独立循环时钟驱动呼吸与 24 颗灯珠奇偶交替（1.6 s 周期），重绘节流 24 Hz；有效改注立即清除（`reset_result()` → `hold_hidden`），无效改注/悬停/开面板不清，下一局与跳过都正确落到保持态，图鉴预览演完自动恢复真实结果。测试：新增 `s5_fruit_hold_test` 106/0、`s5_fruit_v41_capture` 54 图/0；`s5_fruit_pace_test` 重写 352/0、`s5_fruit_show_test` 247/0、`s5_slot_test` 1001/0（「空闲重绘」断言改为「保持态 ≤24 Hz、改注后 ≤2 次」）、`s6_fruit_v4_test` 622/0（旧「缺语音静默」断言随录音到位更新）、`s6_fruit_cabinet_ui_test` 258/0、`s5_fruit_window_test` 49/0、`economy_v3_test` 278/0、`s5_arcade_integration_test` 235/0，合计 3,148 断言 0 失败；`check.ps1 -RequireGame` PASS（12 组件 0 阻断 4 待复核）、平衡 2621、许可 0 阻断。性能（1600×900，每状态 2 s）：待机 144.0 / 跑灯 105.7 / 开火车 94.9 / 大满贯 95.6 / 九莲 95.4 / 超级大奖 96.9 / 结果保持 139.7 / 图鉴 143.4 FPS，P95 7.0–12.2 ms、>33 ms 帧 0。**未验证**：多显示器与非 96 DPI、手工鼠标冒烟、30 分钟长测、新音轨主观听感、保持态长时间录屏。测试环境：可见窗口测试曾触发 `accesskit_windows` 0x80070008 崩溃，`tools/run_s5_runtime.py` 统一加 `--accessibility disabled`（只影响测试进程）。报告与 54 张证据见 `design/garden-guard/V4.1-跑灯水果机最终音画节奏精修报告.md` 与 `design/garden-guard/s6-fruit-v41/`。

- 2026-12-01 跑灯水果机 V4 第四阶段（封版）：体验精修、音频预生成与性能优化（经济/存档/概率/其它小游戏未动）。**三个 P0**：(1) 幸运送灯永久禁用专属语音——`fruit_v4.json` 加 `voice_enabled:false`，`s5_slot_voice.stream()` 统一过滤（判定不看文件是否存在），独立触发与复合子奖都不播、不留语音尾巴，旧「随机大图」录音没有任何奖项注册。(2) S3～S5 大奖演出整体放慢到 50%——新增 `AWARD_PACE=2.0` / `award_pace` / `pace_scale`，只作用于 S3 及以上的揭晓停留、逐格节奏、完成留白、彩金到账与开火车步长；S1/S2 与普通跑灯保持原速；复合奖按父级只乘一次（子奖不会变成 ×4）；`s5_fruit_show` 的余辉窗口同步放大，格子不会比灯路先熄；开火车落点抽成 `train_landings()` 由灯位与音轨共用一份数据，音轨里的「啪」仍用原始采样 1.0 速率（不降调）。(3) 首次胜利曲卡顿——根因是 `synthesize()` 逐样本合成（实测 660 ms/次；开火车 24 格 233 ms，减速后约 470 ms）；新增 `game/tools/build_fruit_audio.gd`，用同一份合成代码预生成 25 个 WAV（胜利曲 + 开火车 2～24 格 + 超级大奖整圈，16.3 MiB），运行期只读文件并保留合成兜底，`s5_fruit_pace_test` 逐字节比对确认与实时合成一致。性能：`draw_circle` 换成缓存圆盘纹理（136 µs→6 µs/个）、下注台拆成按需重绘的独立层 `ConsoleLayer`（2.2 ms→0）、灯格椭圆改纹理；1600×900 实测 待机 138.9 / 跑灯 81.8 / 开火车 79.5 / 大满贯 81.7 / 九莲 75.9 / 超级大奖 79.5 / 图鉴 142.0 FPS（原 134.7 / 54.1 / 48.9 / 47.2 / 45.3 / 45.6 / 131.3），P95 8.5–15.3 ms，>33 ms 帧 0。测试：新增 `s5_fruit_pace_test` 238/0、`s5_fruit_pace_profile`（4000 局：减速后平均整局 5.038→5.067 s、每分钟净产出 305→303，−0.7%）；`s5_slot_test` 1000/0（开火车节拍断言改为按 `award_pace` 取期望）、`s5_fruit_show_test` 247/0、`s6_fruit_v4_test` 622/0、`s6_fruit_cabinet_ui_test` 258/0、`s5_fruit_window_test` 49/0、`economy_v3_test` 278/0、`s5_arcade_integration_test` 235/0；`check.ps1 -RequireGame` PASS（12 组件 0 阻断 4 待复核）、平衡 2621、许可 0 阻断；截图 11 张机台 + 65 张演出。**未验证**：多显示器与非 96 DPI、手工鼠标冒烟、30 分钟长测、主观听感（19 条正式语音未到）。已知取舍：24 格开火车单局 25.4 s、音轨 1.2 MiB/条（原样预生成的代价）；`tools/tests` 单元测试在本机被批量删除确认钩子阻断，改用真实工程直接复现该用例的判定路径（音频清单 0 错误 + 变异后恰好报 `audio_hash`/`audio_inventory`）。报告与证据见 `design/garden-guard/V4-跑灯水果机最终精修与封版验收报告.md` 与 `design/garden-guard/s6-fruit-v4-final/`，语音清单已把幸运送灯标为永久禁用（19 条待制作 + 4 条可复用）。

- 2026-12-01 跑灯水果机 V4 第三阶段：22 种奖励独立演出、灯光与结算反馈精修（表现层，经济/存档/概率/音频素材未动）。**三个 P0**：(1) 格子选中只有边框和灯珠变化——新增独立背光层（内部透光 + 顶部受光 + 椭圆亮斑 + 内沿亮线），跑灯青绿 1.0 / 余辉 `0.26×trail^2.4`（第 9 格起为 0）/ 停灯暖金 / 派奖格青金 / 奖项主色 / 零派彩 0.30，角色与倍率画在背光之上保持清晰。(2) 数码管 `999,999` 显示成 `999 999`——根因是 `SEGMENTS[","]` 为空且 `digits()` 给每个字符都按一整位数字宽度排版；改为按真实字宽累加（逗号 0.26h、小数点 0.20h、画不出的字符 0 宽）并真的画出逗号/小数点，新增 `measure()`；10 档金额 + 彩金 0100/0500 全部验证。(3) 派奖完成后没有结束感——建立「揭晓 → 执行 → 派奖完成 → 实际结算」四段式：完成时全部中奖格保持柔和亮灯、金额脉冲 13%、脚注换成「派奖完成·投入·净赚/净亏」、播一次收尾音（新增合成音 `award_done` / `award_done_big`）。新增 `s5_fruit_show.gd` 演出导演（RefCounted，无节点/Tween/回调，13 套灯语引擎：ray/ray2/hop/chain/arc/link/pair/petal/edges/ribbon/lotus/sweep/console/train/column/badge/ring/stage/plate），22 个奖项各自「引擎组合 + 主色 + 节奏」，开火车沿灯区外侧导轨连续运行（车头灯/探照锥/烟/车厢余辉），超级大奖整圈 24 格，幸运彩金走机台右侧光路。庆祝分级改为只看真实派彩与净收益（`FruitWinEffect.grade()`），修掉「普通停灯命中 120 倍却完全不庆祝」与「特殊奖收尾固定 level=0 不飞金币」；`begin_special()` 接受等级并允许金币飞入钱包（不重复计数）。中央奖盘：铭牌默认可读（文字 `#e6d0a4`/14px）、点亮加内部透光、命中铭牌拉灯路；加黄铜连桥/导光槽/芽纹。图鉴与记录加可拖拽滚动条；`preview_award()` 用「铺满最低注」的只读样本让 22 个奖项预览都有真实金额。顺带修掉 `lamp_power()` 在特殊收尾对空数组取值、每帧抛 24 条 `Out of bounds`（首版采样 1381 ms 长帧的真因）与九莲宝灯退化多边形。测试：新增 `s5_fruit_show_test` 247/0、`s5_fruit_show_capture` 65 图；`s5_slot_test` 1000/0（三条断言跟随新规则更新）、`s6_fruit_v4_test` 622/0（含 50,000 局同种子对照）、`s6_fruit_cabinet_ui_test` 258/0、`s5_fruit_window_test` 49/0、`economy_v3_test` 278/0、`s5_arcade_integration_test` 235/0，合计 2,689 断言 0 失败；`check.ps1 -RequireGame` PASS（12 组件 0 阻断 4 待复核）、平衡 2621、许可 0 阻断。性能（1600×900，每状态 2 s）：待机 132.9 / 跑灯 51.8 / 开火车 49.3 / 大满贯 48.9 / 九莲 47.7 / 超级大奖 45.1 FPS，P95 8.9–24.0 ms，>33 ms 帧 0；灯层 A/B 成本约 1.5 FPS。**未验证**：多显示器与非 96 DPI、手工鼠标拖拽冒烟、实际听音（语音仍缺 20 条，静默跳过已覆盖）；首次触发胜利曲仍有一次约 1.2 s 的合成停顿（V3.3 起既有，未改音频生成路径）。报告与 65 张证据见 `design/garden-guard/V4-跑灯水果机22种奖励演出与反馈精修报告.md` 与 `design/garden-guard/s6-fruit-v4-show/`，语音清单已按实际注册重写。

- 2026-12-01 跑灯水果机 V4 第二阶段：实体机台 UI 全面重构（表现层，经济/存档/概率/音频未动）。逻辑画布 680×552 → 760×720，整机改为木壳 + 黄铜 + 玻璃灯箱 + 八角大奖盘 + 七段数码管 + 机械下注台。新增 `s5_fruit_cabinet.gd`（纯绘制材质库：木纹/黄铜/玻璃/灯泡/七段数字/铭牌/按键/藤蔓）、`s5_fruit_codex.gd`（奖项图鉴，S1–S5 分类、22 条正式奖项、规则、触发次数、只读预览）、`s5_fruit_ledger.gd`（机台记录：投入/派彩/净收益/峰值/22 项次数/最近大奖/彩金历史）；重写 `s5_slot_view.gd` 与 `s5_slot_panel.gd`；`s5_fruit_win_effect.gd` 跟随新中央窗坐标；`s6_fruit_rules.gd` 的 `preview()` 只增加可选 `pool` 参数用于彩金预览显示真实池额（默认行为与结算路径不变）。性能关键：静态背景（木壳/招牌/数码窗框/灯区内腔/八角盘/铭牌暗版/下注台底座）放进 `CabinetBackdrop` 子节点只画一次，每帧只重绘灯格、数字与按钮——演出帧率 31–33 → 59.6–61.5 FPS，空转 144 FPS，P95 18.5–19.1ms，>33ms 帧 0。测试：新增 `s6_fruit_cabinet_ui_test` 258/0（布局不重叠、锚点、图鉴/历史、预览隔离、重进无泄漏）、`s5_fruit_window_test` 49/0（0.85/1.05/1.35 三档窗口，含 3 张截图）、`s5_fruit_perf_test`（5 状态短时采样）、`s5_fruit_v4_capture`（11 张验收图）；`s5_slot_test` 990/0（可见窗口，坐标与退出键改为节点触发、resize 后等 0.4s 守卫）、`s6_fruit_v4_test` 622/0（含 50,000 局同种子对照）、`economy_v3_test` 278/0、`s5_arcade_integration_test` 235/0。合计 2,432 断言 0 失败。**未验证**：多显示器与非 96 DPI、手工鼠标/触控板冒烟、30 分钟长测（按约定未做）；图鉴与历史只支持滚轮滚动。22 种独立演出、正式配音、彩金揭晓专属表现留给第三阶段，节点与锚点已备齐（见交接文档）。报告与 14 张证据见 `design/garden-guard/V4-跑灯水果机实体机台UI重构报告.md`、`design/garden-guard/V4-跑灯水果机奖励演出开发交接.md` 与 `design/garden-guard/s6-fruit-v4-ui/`。

- 2026-11-30 S6 第三阶段 B 验收（小院最终品质与性能，经济/存档/素材登记未动）。**真实缺陷 2 个**：(1) 命中轮廓缓存别名——`s6_garden_scene.input_polygon()` 直接返回缓存的 `native_outline`，而 `s5_companion_view.input_polygon()` 拿到后原地 `*= window_factor()`，等于每帧把缓存再乘一次缩放（960×600 窗口 6 帧即 2^6=64 倍，即此前「Windows 轮廓放大 64 倍」）；改为两处都返回/缩放 `duplicate()`。(2) 快捷栏收起 Tween 的 `tween_callback` 在小院重建后写已释放的 `garden_quick_bar.visible`，`clear_view()` 现先 `kill()`，回调与页签悬停都加 `is_instance_valid`。测试同步：`s5_app_test` 小院拖动断言改为「木牌可拖 + 三个桌面空隙穿透」（旧「整块背景可拖」与穿透标准冲突）；`s5_polish_test` 地块卡断言从旧弹窗迁移到管理中心「种植与托管」页（524/0）；`s5_shop_test` 场景商城改用 `active_shop()`（中心宿主优先，172/0，修掉 2 处空引用）；`s5_garden_test` 自动种植组改 `camp_tick(.01)` 并新增六作物/四块扩建田/独立托管/零时间步断言（140/0）；`s6_garden_ui_test` 新增最小/默认/最大三档原生命中轮廓边界断言（113/0）。无窗口：命中轮廓 11、`s5_garden_test` 126、`economy_v3_test` 278、`economy_v3_acceptance_test` 892、`s5_compatibility_test` 307、`s5_arcade_integration_test` 235，`check.ps1 -RequireGame` PASS（12 组件 0 阻断 4 待复核）、平衡 2621、`validate_plan.py` 21。可见：`s5_window_test` 151/0、`s5_polish_test` 524/0、`s5_shop_test` 172/0；既有失败与基线逐条一致（`s6_public_ui_test` 1、`s5_ui_redesign_test` 7、`s5_app_test` 50，其中角色帧 49 条的根因是测试只调 `select_actor` 不调 `commit`，真实菜单路径实测正常）。性能短测：最小/默认 30 FPS（P95 33.4ms，>50ms 0 帧）、60 档四块田/管理中心/商城 60 FPS（P95 16.7ms）、管理中心首绘 166ms、商城可交互 49.5ms、工作集 389–419MB。**30 分钟长测与手工鼠标冒烟未做**（本机两次卡死，需另一台机器）。报告与 43 张证据见 `design/garden-guard/S6-第三阶段B-萝卜小院最终品质与性能验收报告.md` 与 `design/garden-guard/s6-phase3b/`。

- 2026-11-30 S6 第三阶段 A：萝卜小院场景与管理中心重构（表现层，经济/存档/数值未动）。小院 garden 分支重写为 `s6_garden_scene.gd` 微缩岛屿：轮廓/草地/土层用小路都用已登记贴图做纹理网格（透明窗口，无整块底板），15 丛草沿 + 顶部受光边 + 贴地投影 + 车辙踏石；木牌为程序绘制并挂真实 A/B/C 挂饰；伙伴站草垫，沿用原动作与换装管线。四块真实田独立为 `s6_plot_bed.gd`：已装备田地外观、真实作物三阶段、成熟闪光与金色进度、浇水水滴、收获弹动、扩建尘土；左键执行该田唯一有效操作，右键保留旧田地详情面板。挂机界面只留木牌/田地/伙伴/田地芯片/管理入口，其余模式移入悬停展开的快捷栏（2.2s 自动收起）。新增独立 900×640 管理中心 `s6_manage_center.gd` + `s6_manage_pages.gd`（8 页：总览/种植/仓库料理/伙伴访客/心愿收藏/商城/图鉴成就/系统设置；仅内容滚动；底部模式导航；退出只在设置），与挂机窗口尺寸位置互不影响，打开时小院继续生长。商城以宽版复用 `s5_shop_view`（新增 `force_wide`/`close_hook`）。素材零新增。测试：新增 `s6_garden_ui_test` 51 断言 0 失败、`s6_garden_capture` 27 图；`s5_window_test` 151、`s5_polish_test` 519、`s5_shop_test` 184、`economy_v3_test` 278、`s5_arcade_integration_test` 235 全通过；`check.ps1 -RequireGame` PASS、许可 0 阻断、平衡 2621。遗留：`s5_garden_test` 14 条模型断言（`camp_tick(0)` 在 `dt<=0` 直接返回，HEAD 同样失败）、`s6_public_ui_test` 押注飘字阈值 1 条、`s5_ui_redesign_test` 7 条与 `s5_app_test` 52 条既有失败。报告与验收图见 `design/garden-guard/S6-第三阶段A-萝卜小院视觉与管理中心重构交付报告.md` 与 `design/garden-guard/s6-phase3a/`。

- 2026-11-30 萝卜空战「画面显示不全 + 全程无声」修复。显示：`s5_app.apply_mode` 的小游戏分支改为 `anchor_canvas()` 硬写锚点与偏移（原来只在 `anchor_left` 变化时调 `set_anchors_and_offsets_preset(PRESET_CENTER, KEEP_SIZE)`，而 `content_scale_size` 改动要下一帧才更新可视矩形，连续切换模式会留下旧偏移，画布整体偏出窗口被裁）；新增 `guard_arcade_geometry()`（`_process` 里 0.4s 一次）兜底：比例偏离画布 >2% 或缩放模式不是 EXPAND 时强制纠正，窗口被系统吸附/DPI 切换改坏能自愈；抽出 `arcade_target_extent()` 统一 apply_mode 与守卫的尺寸计算。音频：`sky_view.muted()` 不再读 `camp_mute`——那是「桌边环境静音」，只关小院/桌宠环境声，原来会连带把玩家主动打开的小游戏一起变哑（`camp_mute=true` 的用户进空战一点声音都没有）；菜单/待出发界面补低音量航线音乐（`step_music` 的 paused 语义收窄为仅暂停与弹窗，菜单用 0.55 音量），进飞行抬到 1.0。实测：`s5_sky_test` 2340 断言仅剩「score challenge route visible / portrait source window and view」两条既有失败（HEAD 版本同样失败，modal 按钮时序问题）；`s5_arcade_integration_test` 235 断言 0 失败；`check.ps1 -RequireGame` PASS、许可 0 阻断、平衡 2621 断言。修前/修后截图见 `design/garden-guard/s6-sky-fix/`。未改经济、存档结构、概率与小游戏规则。

- 2026-11-29 跑灯水果机 V3.3 街机品质与视听精修（表现层，Economy V3.2 未动）。九个已知问题全修：扣款飘字去掉 14px 覆盖并移到顶部状态条；中央主数字一律改为真实派彩 `paid`，投入/净盈亏下沉明细，倍率降为标题右端辅助；新增表现层 `display_balance() = 真钱包 − 未演出派彩`（不写存档、不参与判定）；`show_net` 改名 `show_payout(paid, gold, …)`，亏损与持平用中性色且不播中奖乐；3/4 级庆祝拆成 1.35s 单脉冲与 2.10s 双脉冲 + 黄铜环扫。新增 `s5_slot_panel.gd`（中央屏 6 状态：待机/跑灯/确认/累计派奖/单次结算/多次结算，五类特殊构图，累计金额逐笔累加且结算不重数）与 `s5_slot_voice.gd`（机械语音，时间轴排队，缺资源自动降级），机台加木纹/黄铜/内腔/玻璃与灯格四态（未点亮/主灯/余辉/已确认），投入键改实体按压反馈。调试样本扩到 15 个合法固定结果（F1–F8、Shift+F1–F8、F9 回放），全部过 `Rules.valid()`。`s5_slot_test` 927 断言 0 失败（常规 731），`s5_arcade_hub_test` 136、`s5_arcade_integration_test` 235、`s5_card_pack_test` 549、`s5_shop_test` 184、`economy_v3_acceptance_test` 892 全通过；`check_assets --stage S5 --require-game` PASS、许可 0 阻断、平衡 2621 断言。**真实机械语音未随包启用**：本机只有 Windows 内置 zh-CN 音色，输出商用授权未明确，按规则不擅自引入；接口/时间轴/5 条参考试听（`design/garden-guard/s5-fruit-v33/voice-audition/`）与 `tools/build_slot_voice.py` 已交付，确认授权后 `--install --confirm-license` 即可启用。`s5_ui_redesign_test` 7 条街机中枢分类/最近游玩/悬停失败与 `s5_app_test` 52 条角色帧失败均为既有问题。报告与 31 张验收图见 `design/garden-guard/S5-跑灯水果机V3.3-街机品质与视听精修交付报告.md` 与 `design/garden-guard/s5-fruit-v33/`。

- 2026-11-29 S6 第一阶段全局美术与奖励反馈精修。主线地图：道路首尾按车道几何延伸到棋盘边框（`s5_route_surface._extend_ends/_border_reach`），地面底图改为严格贴边并加 11px 渐隐收边，仓库接触影按绘制足迹反算、补地坪与散石、血条 144×44→118×36；装饰新增 `structure_rect` 排除仓库占位，消除树冠压屋顶遮血条。草垫改为有轮廓的踩踏地 + 内收断环，已驻守草垫不再显示部署提示。游乐园卡片用四角补色实现圆角裁切（不新增节点/Shader），悬停 Tween 改为单卡唯一并在新动画前 kill。全小游戏奖励文案去"返还"（新增 `s5_reward_text.gd`），机台结算改为「本轮净赚/净亏损/持平 + 中奖/投入/当前」三层，中央大数字改为净收益；卡包结算改为「本次获得/卡片总价值/开包花费/当前金币」并自动换行。新增 `s5_tooltip.gd` 统一提示条字体/换行/皮肤（游戏内提示是嵌入子窗口，须在 `node_added` 同步处理），`ui_theme` 补 VScrollBar/HScrollBar 样式。检查 `check.ps1 -RequireGame` PASS；`s5_slot_test` 709、`s5_card_pack_test` 556、`s5_arcade_hub_test` 136、`s5_arcade_integration_test` 235 断言全通过（须加 `--test-user` 并清空测试自建 `user://` 目录）。`s5_app_test`（52 条角色帧/原生窗口）与 `s5_polish_test`（5 条亲密度）既有失败与本阶段无关。报告与 17 张证据见 `design/garden-guard/S6-第一阶段全局美术与奖励反馈精修交付报告.md` 与 `design/garden-guard/s6-phase1/`。未改经济、存档、概率、寻路与商城规则。

- 只有用户在当前任务中明确要求构建、导出或打包发布版时，才运行发布构建。日常修改和任务收尾使用 `game/` 源码工程运行及既有检查，对话结束本身不触发构建。默认不执行 Godot `--export-*`、`tools/export_*.py` 或 `tools/package_*.py`，不生成 EXE、PCK、发布 ZIP 或独立运行副本。Godot 资源导入、无界面检查和源码测试照常执行。此约定优先于下方历史阶段的打包交付描述。

- 2026-11-29 第六阶段主线美术与商城体验精修（第一轮）。新增地图落地锚点表 `game/data/s5_scene_anchors.json`（`tools/build_s5_anchors.py` 实测逐图脚点）与 `s5_scene_anchor.gd`；装饰改为成簇布置与轮廓投影阴影，阴影并入主画布绘制以脱离地面层遮挡；防御位重绘为「柔边踩踏地 + 断续青环 + 冷光粒子」，战斗中隐藏提示。游乐园整页重写为乡村集市：木梁布棚、木牌招牌、3×3 摊位墙，删除主推大区；九张封面由一张九宫格插画切分（`tools/build_s5_arcade_covers.py` + `policy_garden_guard_s5_arcade_covers.json`）。商城改为右下单一主按钮「购买并应用 / 应用装扮 / 使用中 / 金币不足 / 恢复默认」，新增 `s5_model.buy_and_equip_cosmetic()` 单事务；场景皮肤修正落点、补接触阴影、统一色调，仓库六色重绘。检查 `check_assets.py --stage S5 --require-game` PASS；`s5_arcade_hub_test` / `s5_ui_redesign_test` / `s5_shop_test` / `s5_phase6_capture` 全通过（`s5_shop_test` 需 `--visible`）。报告与 34 张验收图见 `design/garden-guard/S5-第六阶段主线美术与商城体验精修交付报告.md` 与 `design/garden-guard/s5-phase6/`。未改动价格、商品 ID、存档结构、小游戏规则与战斗数值。

- 2026-11-28 接种子「丰收果园」V2.2 可玩性修复。`play_pea` 删除桌宠守卫角色，竹篮成为唯一操作主体；颜色状态改为「布料内衬 + 口沿发光 + 吊牌图标 + 前侧布带」四重同源提示；彩虹种子改为被轮廓裁切的水滴形镀膜籽粒（几何静态缓存）。规则层修复伪交替、新增分流可选种子（漏接不断连击）、荆棘占中路；丰收改为 9 颗触发 + 0.36 生成间隔 + 7 秒。报告与实测见 `design/garden-guard/S5-接种子V2.2可玩性修复.md`。金币档位、存档结构、其它小游戏未改。

- 2026-11-28 萝卜空战 V2 重构。战斗数值集中在 `game/scripts/garden_guard/sky_tuning.gd`，编队与关卡计划在 `sky_routes.gd`，模拟在 `sky_battle.gd`，表现与音频在 `sky_art.gd` / `sky_audio.gd` / `sky_view.gd`。玩家耐久 3 点；敌机进入可见战斗区前不参与任何伤害与奖励；Boss 入场后才开放伤害。经济、存档、结算接口未改，`sky_progress.gd` 与 `VERSION=1` 保持原样。实测数据与未完成项见 `design/garden-guard/S5-萝卜空战V2-重构报告.md`。

- 2026-11-28 主线地图环境美术重构。新增 41 张原创环境图（地面/道路/植被/道具/萝卜仓/落点），独立审批在 `tools/policy_garden_guard_s5_scene_art.json`，不自动刷新；地面与道路改为 `s5_route_surface.gd` 程序化渲染，装饰系统在 `s5_main_view.gd`，主题配置 `game/data/s5_scene_themes.json`。实际交付、截图、性能与未完成项见 `design/garden-guard/S5-主线地图美术重构报告.md`。路线、数值、存档结构与编辑器逻辑未改。M01 为视觉标杆，M02/M03 待人工验收后再决定是否全量推广。

- 2026-11-16用户明确授权完整实现S5，并要求不试玩、不逐阶段询问。随后提供Claude、DeepSeek动漫参考，要求保留特征并按游戏风格重做；该美术修订覆盖原规划鲸帽/短发设定，见`research/garden-guard/s5/art_direction.md`。当前活动工程为S5，实际交付见`design/garden-guard/S5-交付报告.md`。交付后等反馈，不自行扩展S6。
- 默认审核S5：400图、35资源、191动画689帧、34 WAV。独立基线`tools/policy_garden_guard_s5.json`与对应S5实际登记冻结，不自动刷新。真实S4全工作区归档`backup/s4-before-s5-20261116`，旧现场使用`s4_frozen`闭包，隔离回归`tools/tests/s4_runtime_fixture.zip`；原S1–S4基线和发布包不改。以下旧阶段当前状态描述为历史上下文。

- 2026-11-12用户明确授权完整实现S4 PDF。当前工程为S4，范围见`design/garden-guard/S4-完整设计与开发文档.md`与`s4_plan.json`，实际交付见`S4-交付报告.md`。完整S4交付后等待实际反馈，不自行扩展S5。下文S3当前状态描述作为历史上下文保留。
- S4独立审核为`tools/policy_garden_guard_s4.json`及`research/garden-guard/*_s4.json`；默认检查S4。旧S3实际工作区完整归档`backup/s3-before-s4-20261112`，活动旧现场使用`s3_frozen`依赖闭包，隔离回归`tools/tests/s3_runtime_fixture.zip`。S1/S2/S3基线、包和原备份分支全部冻结。

- 开发依据：`design/garden-guard/执行入口.md`、同目录开发总纲、素材调用手册、`content_plan.json` 与 `asset_plan.json`。
- 当前工作区为 S3 扩展工程 `game/`，范围见 `design/garden-guard/S3-扩展设计与素材制作文档.md`，实际交付与验证见 `design/garden-guard/S3-交付报告.md`；S1／S2 报告、发布包与审核基线冻结保留。复用输入在 `research/shared-assets/`。不要把资源检查通过描述为游戏已完成。
- 用户于2026-11-09授权S2，2026-11-10明确要求完整实现S3 PDF，已授权S3全部范围；S3交付后等待实际反馈，不自行扩展。每阶段的逻辑、美术、桌边窗口、保存和发布包都须完整交付。
- 原游戏、旧设计与发布包已完整保存到 `backup/pre-garden-guard-cleanup-20261109`，快照提交 `8973c45`；不把旧代码和教程重新混入 main，不改写备份分支。
- 修改素材登记、Godot 工程、资源或导入流程前，阅读 `.cursor/rules/art-assets.mdc` 和 `tools/README.md`。
- 新用途以 `design/garden-guard/asset_plan.json` 为方案依据；状态为 proposed 的计划不是导入许可。S1 须建立独立的实际登记、审核基线与新增美术清单。
- `research/brown-bunny/legacy-baseline/` 和 `tools/asset_policy.json` 只保留历史素材审核事实；不能为消除报错而自动重建。S1／S2基线冻结；S3独立基线为 `tools/policy_garden_guard_s3.json`，实际登记在 `research/garden-guard/` 对应 s3 文件；默认检查 garden_guard/S3。旧现场通过 `game/scripts/garden_guard/s2_frozen/` 与 `game/data/s2_frozen/` 保留原规则。
- 每次涉及素材或工程的修改后，运行 `powershell -NoProfile -File tools/check.ps1`；存在工程时必须包含 Godot 资源检查。
- 新建工程或交付可玩版本时运行 `tools/check.ps1 -RequireGame`；缺少工程或引擎检查失败都不得作为通过。
- 修改检查器后运行 `python -m unittest discover -s tools/tests -v`，并用本机 Godot 运行 `tools/test_godot_checker.py --godot <引擎路径>`。
- 源素材与 ZIP 保持不变。不要混入其他作者素材，不把备用、预览或排除文件直接复制进工程；按新方案逐项审核。
- 业务状态先提交再播放表现；任何动画、粒子或跳过动画都不得重复扣粮、入库、结算伤害、发奖或推进种植。
- 默认 Godot Standard、GDScript、Compatibility，工程放 `game/`。本方案已授权布阵守护与桌边陪伴；不扩展到探索、繁殖、联网或未列出的内容。
- 修改文档、方案数据或素材路径后运行 `python design/garden-guard/validate_plan.py`；重新生成 PDF 时逐页检查。

## 第三方版权与开源许可证（永久规则）

- 任何 Agent 在引入第三方代码、插件、Shader、字体、音频、图像、模型、动画或数据表之前，必须先核查授权。公开 GitHub 仓库、公开 itch.io 页面或“网上能下载”都不等于允许商业使用。
- 优先选择适合商业闭源发行的许可证（MIT、BSD、Apache-2.0、SIL OFL、CC0 等）。GPL、AGPL、LGPL、MPL、CC BY-NC、CC BY-NC-SA、自定义非商业许可或授权不明确的内容，未经用户单独批准不得引入。
- 代码和素材的许可必须分别检查。MIT 代码许可不自动授予其仓库内美术、音频、字体、商标或角色形象的权利；素材许可也不自动覆盖代码。
- 实际复制、改写、翻译、移植或作为插件引入第三方内容时，必须遵守原始许可证：保留版权行、许可全文和免责声明，标注本项目做了哪些修改，不删除原作者信息。
- 每次新增或变更第三方内容，必须同步更新根目录 `THIRD-PARTY-NOTICES.txt`、`licenses/manifest.json` 和 `licenses/` 下的完整许可文本。只写文件名或 GitHub 链接不算完成。
- 仅参考玩法、算法原理或交互设计、没有复制受保护表达的项目，登记到 `THIRD-PARTY-REFERENCES.md`，不得冒充实际依赖，也不得把其许可证写成随包义务。
- 禁止用 AI 改写、换语言、改变量名或调整参数来规避版权和许可证义务。改写后的代码仍可能构成衍生作品。
- 新增第三方内容时同步检查 `game/export_presets.cfg` 的 `include_filter` 和 `tools/package_*.py` 的许可收集逻辑，确保正式发行目录包含声明、完整许可和引擎/字体/音乐所需文本。
- 修改第三方内容或许可登记后运行 `python -X utf8 tools/check_licenses.py`。日常检查用 `--allow-blocked` 只报告已知阻断项；商业打包必须使用严格模式，存在未决权利项时 `tools/license_registry.py` 会拒绝暂存。
- 授权无法确定时，必须报告证据、影响范围和建议处理方案，不得擅自宣称合法，不得擅自删除、替换或重构游戏功能来“消除”风险。
- 不得修改或覆盖历史发行包、历史备份和历史许可记录；旧版本的义务单独记录，不混入当前依赖清单。
- 商业发行前必须逐项确认：实际引用有许可记录、声明的许可文件真实存在、完整许可证随包、导出/打包清单无遗漏、没有未解决的高风险依赖。审计报告见 `docs/third-party-license-audit.md`。

## AI Game Studio 任务路由

- 游戏体验类任务默认由主 Agent 担任游戏总监，按需读取 `.agents/skills/garden-guard-studio/SKILL.md`。简单且明确的局部问题走快速模式。玩法体验、UI、动效和音效走标准模式。核心循环、跨模式经济、整体美术和复杂系统走深度模式。
- 收到“不好玩、太简陋、动作机械、帮我完善”等反馈时，先定位目标体验，核对 S5 和相关专项，按当前任务授权复现并找根因。低风险、可逆的局部表现可自主迭代。重大方向、正式经济／概率、存档、架构或玩法范围变更先请用户确认。当前任务禁止试玩时遵守该限制。
- 调用专业 Agent 依宿主能力和任务授权，单 Agent 可按 Skill 承担对应职责。共享系统单一负责人，实际 Windows 前台交互串行。体验工作同时提交工程与体验证据，缺失的证据明确标注。入口见 `design/garden-guard/ai-studio/README.md`。

