# 小院手账第二段 UI 实施交接

DeepSeek 4.1 1017，请从当前工作区接续完成第二段。依次做小院与小铺、主线、游乐园、桌宠及封版界面复核。每块完成布局、切图、中文排版、真实状态和交互回归后，保留该块的可回退提交或补丁，接着做下一块。四块完成后统一交还 Codex 集成。

开始前读取根目录 `AGENTS.md`、[实施方案](小院手账-UI素材替换实施方案.md)、[素材索引](小院手账-素材索引.md)及 [48 张页面参考稿](../cute-ui-design-kit/04-screens/index.html)。界面稿里的名称、价格、头像和 P 编号占位以游戏当前数据和实际已登记素材为准。默认复用现有节点、信号、数据、回调和测试驱动。

## 工作区起点

起点是 `8867142d3b7f59cc0ade8ca731b21a2e4821f9cc` 加本地工作树。第一段改动随工作树交付。原有评审差异包括 `s5_app.gd::dispatch_battle_events()` 的哨击伤害去重、`s5_main_view.gd` 的命中/哨击表现路由和 `s5_battle_fx.gd` 的两种冲击样式。继续保留这些差异。归档的设计包、索引与方案也在当前工作树，请随工作区一起带上。

以下脚本名默认位于 `game/scripts/garden_guard/`。`s5_app.gd`、`s5_companion_view.gd`、`s5_arcade_view.gd` 中只编辑下文列出的表现入口。共享加载、窗口、输入、存档、钱包、关卡规则与奖励事务由现有实现负责。

## 共用组件

主线顶栏齿轮 → 设置是工作样板。样板使用实际 `Setting_<key>`、`BossKey`、`VolumeSlider` 和窗口大小滑杆，字体沿用项目既有思源黑体与大字号。复用输入和保存回调，按本模块密度调整样板布局。

```gdscript
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = Kit.Journal

# 主窗口共用弹窗，有纸面、木标题、正文滚动和固定底栏。
var body: VBoxContainer = app.s4_menu.page("设置", false, true, 800, true)
# 标题和说明按容器宽度自动换行。
var row := Journal.settings_row(body, "小院静音", "关闭小院的声音。", "mono/mute", "tile_leaf")
Journal.dress_toggle(existing_check_box)
existing_check_box.reparent(row) # 保持节点名、初始值和 toggled 的现有绑定
Journal.dress_slider(existing_hslider)
existing_button.theme_type_variation = "JournalSecondary"
```

- `Journal.texture(id)` 和 `Journal.style(id)` 返回缓存资源。查不到 ID 时返回 `null`。改边距或色调前先 `duplicate()`。可用 `apply_surface(control, id, theme_slot)` 覆盖特定样式槽，或用 `fixed_art(id)` 建透传鼠标的装饰。
- `JournalPrimaryAction`、`JournalArcadeCTA` 继承 `PrimaryAction`、`ArcadeCTA` 的字号与字体。另有 `JournalSecondary`、`JournalRound`、`JournalClose`、`JournalKeycap`。已设本地 StyleBox override 的按钮需清理对应 override 才能看到变体。圆钮与关闭钮按本体尺寸布点，投影走扩展边距。紧凑机台栏的实际热区请从控件测量。
- 设置行默认用横排，可传末参数 `true` 得到适合宽滑杆的纵排操作区。调整控件时从真实 `button_pressed`、`disabled` 和文本状态读取。皮肤函数只对同一节点调用一次。
- `open_content_modal(..., journal = true)` 管主窗口纸面与自适应。页级 `page(..., journal = true)` 转发给主窗口。桌宠紧凑菜单在已确认维护项中可显式试用 `open_compact_menu(width, height, scrollable, true)`，沿用 `fit_compact_menu()` 与当前窗口输入设计。小窗的旧普通弹窗仍走 `open_companion_menu()`。
- `s5_menus.gd::info_card(..., journal_id)` 可指定已登记的纸卡，旧参数默认沿用原风格。提示泡可用 `anchored_tooltip(content)`，主设置关闭键已用同套纸面加独立尾巴。通知仍由 `layout_notice()` 安排，结果面板只有设置 `journal_surface` 元数据才会启用纸质通知，启用后核对 HUD、金币与状态行的实际空间。

## 模块 1 小院与小铺 C1–C3

- 玩家入口为主界面「小院」→ 悬浮窗「小院管理中心」→ 系统设置或其他导航。先做 900×640 管理中心的设置页，再接总览、种植、仓库、伙伴、心愿、图鉴和店铺。`s6_manage_center.gd::build_header()/build_nav()/build_content()/build_footer()` 是壳层。内容在 `s6_manage_pages.gd::settings()/overview()/planting()/storage()/companions()/wishes()/codex()/shop()`，现有 `settings_toggle()` 和 `app.bind_volume_slider()` 负责实际值。
- 独立小铺从主线「萝卜小铺」进入，走 `s5_app.gd::open_shop() → build_shop_modal() → s5_shop_view.gd::setup()`。小院入口走管理中心，复用同一个店铺 View。保留 `open_shop()` 的素材就绪门槛与模式路由，试穿、购买、应用和复位走店铺原回调。
- 悬浮层从 `s5_companion_view.gd::build_garden_overlay()` 布局，从 `dress_garden_round_button()/dress_garden_chip()` 换皮。管理中心、田地、访客和快捷切模式仍使用 `garden_round_button()/garden_chip()` 现有点击、焦点与快捷栏回调。小院 diorama 及拖动保持原路径。
- 本块验证管理中心正常及大字号、种植/浇水/收获、空库存、访客及领取状态、小铺试穿/购买/已使用和悬浮窗口。用 `s6_garden_ui_test --visible`、`s5_garden_test`、`s5_shop_test --visible`、`s5_audio_settings_test`。

## 模块 2 主线 B1–B2

- 顶栏齿轮调用 `open_settings() → build_settings_content()`，沿用 `settings_toggle()`、`bind_volume_slider()`、`build_window_size_control()`、`refresh_text_size()` 和老板键录入。现有样板可直接迭代。设置弹窗坐标单位是逻辑像素。
- 从 `s5_main_view.gd::build_global_navigation()/build_level_sign()/build_resource_chip()/build_battle_controls()/build_sidebar()` 及对应刷新函数处理布阵、交战 HUD。保留 `LevelPlaque`、`BattleSidebar` 和正式热键、拖放、招募与开战入口。章牌 → `s5_campaign_view.gd::show_levels()/show_chapter()/show_mechanics()`；确认出征走 `s5_menus.gd::mission()`。当前 `presets()` 只有定义和方法内回调，搜索未发现玩家可达入口，本轮按已可达的高级出征页实施。
- `s5_menus.gd::talents()/wave_details()/guardian()/reports()/guide()` 承载说明、战报和帮助。图鉴走 `s5_app.gd::show_codex() → build_codex_content()`，保留底部去向。主结算从 `play_battle_result()/finish_battle_result()` 进入 `show_result()`。版面改 `build_battle_result_content()/build_battle_result_actions()`，庆祝/失败演出看 `s5_battle_result_effect.gd`。奖励三选一改 `s5_menus.gd::reward()` 的画面部分，沿用 `select_reward()/reward_key()` 的防重和选择路径。
- 同一条出征链记录备战、交战、胜败及奖励选择。用 `s5_ui_redesign_test`、`s5_card_ui_test --visible`、`s7_2_ui_test`、`s7_campaign_core_test` 和下文已有基线。

## 模块 3 游乐园 E、F

- 从主线「游乐园」经 `s5_arcade_registry.gd` 正式机台 ID 进入。先做共用结算和工具栏。五款共用 `s5_arcade_result_panel.gd`，沿用 `s5_companion_view.gd::arcade_result_payload()` 和连珠小径局内弹窗数据。保留 `SheetBackdrop/SheetPaper/SheetContent` 裁切与演出结束停绘。验证零金币、长数值、新纪录、失败反馈、再玩、减少动作、弹窗连击以及钱包到账。
- `s5_companion_view.gd::dress_arcade_toolbar_button()` 是公共按钮表现入口。 `build_arcade_volume_panel()` 内只调整皮肤及布局。保留 `add_arcade_toolbar()` 组装和绑定的窗口、音量、退出及各机台附加动作。弹珠台单独走 `s5_arcade_view.gd::dress_toolbar()/dress_pinball_toolbar_button()`。保留 `ArcadeToolbar`、`ArcadeResizeGrip` 及现有活动输入。验证最小窗中道具栏、暂停和右下角缩放都可操作。
- 优先泡泡龙 `play_bubble` 的 `s5_bubble_view.gd`、连珠小径 `play_marble` 的 `s5_marble_view.gd`、卡包 `play_pack` 的 `game/scripts/card_pack/card_view.gd` 与 `result_panel.gd`。接着处理弹球 `play_ball` 的 `breakout_view.gd/breakout_cabinet.gd`、空战 `play_sky` 的 `sky_view.gd`、弹珠 `play_pinball` 的专属 View/机柜、`play_fruit` 和 `play_slots` 的 `s5_slot_view.gd` 与各自机柜。活动规则、派彩、输入/碰撞、卡包一次性派发与续开沿用原流程。
- 先跑 `s7_3_result_panel_test --visible`、`s5_arcade_integration_test` 和 `s5_arcade_deluxe_test --visible`，逐台测试与截图命令见实施方案 F。留每台正常、最小窗、关键状态和局末证据。弹珠台按 V2/V2.1 报告检查烘焙锐度、退出键、缩放手柄及发球动作。

## 模块 4 桌宠及封版维护 D、E/F

- 查看 [模块封版状态](模块封版状态.md) 与 [发行前统一验收清单](发行前统一验收清单.md)。桌宠、游乐园大厅、接种子按已确认的维护事项落地，其他已封版画面用于核对。陪伴和打字从主导航或现有切换入口启动。桌宠菜单局部设计在 `s6_pet_menu.gd`，沿用陪伴八位、打字三位伙伴和现有高频互动。
- 大厅维护项对应 `s7_arcade_lobby.gd/s7_lobby_cards.gd` 与配置。接种子 `play_pea` 仅处理已确认的 HUD 或公共缺陷。记录焦点、穿透、多屏、DPI、隐藏和托盘恢复的实机复验路径，统一交 Codex 采集。测试见实施方案 D 和 E/F，并参考 `s6_pet_desktop_test --visible`、`s7_lobby_test`、`s5_seed_test`。

## 增量素材登记

运行时唯一映射是 `game/data/s8_cute_ui.json`。出处、尺寸、SHA-256 和实际消费脚本见 `tools/policy_garden_guard_cute_ui.json`。设计源图留在 `design/cute-ui-design-kit/`。实际落地首批 54 项，切图用原名，图标 ID 带 `mono/` 或 `color/`。先把稳定 ID 接到目标脚本，再从项目根目录登记单个已用部件。

```powershell
python -X utf8 tools/cute_ui_assets.py panel_card --consumer game/scripts/garden_guard/s6_manage_pages.gd
python -X utf8 tools/cute_ui_assets.py color/seed --consumer game/scripts/garden_guard/s6_manage_pages.gd
```

动态状态允许用 `--token` 指向消费脚本内真实的家族词干。工具复制原字节并增量写映射及 policy，已存在的 ID 需复核原记录。切片按 `slice` 分割，`pad` 控制阴影外扩，`content` 是正文内距。当前滑轨高 12、滚动轨道宽 8、虚线高 3。边距吃满纹理的轴已经预留 1 源像素中心。后续新接 `bar_track`、`res_slot` 在固定逻辑厚度下截图复验，`badge_count` 先作固定图形。高倍率图继续按同逻辑边角与内容尺寸对照。

## 如何运行与回交

从仓库根目录运行。每次通过 Python 运行器生成全新的隔离环境并显式传 `--test-user`。以下举例可替换测试名。需要截图、前台或原生尺寸的测试才用 `True`。各次 Godot 串行运行，结束后核对对应进程已退出。

```powershell
$env:GARDEN_GUARD_REPORT_DIR = 'tmp/checks/journal-module'
python -X utf8 -c "import sys; sys.path.insert(0,'tools'); from run_s5_runtime import run; run('s8_cute_ui_test', False, ('--test-user',), 60)"
python -X utf8 -c "import sys; sys.path.insert(0,'tools'); from run_s5_runtime import run; run('s6_garden_ui_test', True, ('--test-user',), 90)"
python -X utf8 -c "import sys; sys.path.insert(0,'tools'); from run_s5_runtime import run; run('s7_2_ui_test', True, ('--test-user','--preview','--campaign-level=S7M04'), 75)"
python -X utf8 tools/tests/test_cute_ui_assets.py
python -X utf8 design/garden-guard/validate_plan.py
powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot 'E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
```

每块交付记录任务号、起点、玩家入口、提交或补丁、采用的 ID 与路径、专项测试和同尺寸截图。对小范围公共接线问题记录位置、缺口和可观察结果，继续完成块内其他页面。需真实窗口补验的条目集中给第三段。已知基线、运行日志与截图见下节。

## 第一段验证与证据

证据根目录是 `tmp/checks/s8-cute-ui/`。前图在 `before/`，后图在 `after/`。Godot 4.7.2、Windows 96 DPI。主线设置三档为 960×540、1280×720、1600×900，小院设置为 1215×864，泡泡龙结算为 720×600。使用独立测试档，泡泡龙固定随机种子和得分，结算走正式规则后再取图。输入契约使用实窗和 `push_input` 自动化，工程和体验由实施者自审。

- 主线设置末轮同尺寸冷首绘约 142 ms，基线约 54 ms。后续打开的界面构建约 27–30 ms，30 帧短采样 p50/p95 为 9.1/12.4 ms。后台队列预热试验未改善这段短路径，交付采用按需加载与缓存。第三段继续跟踪模块冷首绘。[样板实窗报告](../../tmp/checks/s8-cute-ui/after/s8_cute_ui_test.json)
- 通过的相关专项包括 `s5_audio_settings_test` 24 条、`s7_2_ui_test` 39 条、`s7_campaign_core_test` 540 条、`s7_3_result_panel_test` 101 条、`s5_arcade_integration_test` 235 条、`s5_card_pack_test` 531 条和 `s7_lobby_test` 74 条。计划校验 21 条、素材登记故障回归 4 项、数值静态校验 2626 条通过。
- `s8_cute_ui_test` 无窗口 94 条、实窗 107 条均通过。实窗记录 6 张前图和 13 张后图，包含关闭禁用、焦点、大字号长中文、键盘和拖动滑杆、老板键取消、缩放、通知与金币共存、紧凑纸面。摇杆、接种子和其他机台的真实玩法证据沿用各自专项。
- `s5_ui_redesign_test` 前后同为 120 条中 2 条技能文案失败。`s5_arcade_deluxe_test` 前后同为 287 条中 13 条失败，包括接种子局内透明角 12 条及水果机旧窗口比例 1 条。`s5_result_dialog_test` 前后皆在旧 G050 双筐夹具出现空血量数组并失败 3 条，新样板专项单独验证了含两路血量的双筐结算显示及钱包读数。
- 可见窗口版 `s5_shop_test` 前后同为 175 条中 1 条兑换帮助悬停失败。 `s6_garden_ui_test` 前后同为 204 条中 2 条切回桌宠与打字时的帧率上限断言失败。 `s6_pet_desktop_test` 前后同为 67 条中 8 条家具、桌面活动和位置恢复失败。具体断言见前后的对应 JSON。
- `s5_card_ui_test` 原工作树复测 644 条中 20 条失败，改后 645 条中 13 条失败。改后的失败都能在改前列表中找到，涉及旧播种卡、沃土读数及关联流程。原工作树副本另有窗口取图与存档时序波动。
- `s5_combat_ui_feedback_test` 在改前遇到守卫数组索引错误，超时退出，见 `before/s5_combat_ui_feedback_test.engine.log`。
- 完整素材检查验证 54 个新增 ID、1201 张登记图及运行时路径，仅报 `guardian_refresh_data` 旧哈希差异。涉及 `game/data/s5_balance_v2.json`，当前与开工前相同 Git blob，原始 SHA 对照见 `before/guardian_refresh_data.json`。独立的 Godot 导入、资源检查和启动通过，核对 387 条动画、3419 帧。许可检查 0 项阻断、4 项待复核。
- 多屏、非 96 DPI、真实桌面穿透与人手拖动、持续 GPU 采样、30 分钟长测及整体视觉意见分别按统一验收清单推进。
