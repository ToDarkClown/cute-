# 小院手账 UI 素材替换实施方案

2026-12-07。素材归档已完成，以下是后续 Godot 实现任务。每个模块从现有可操作入口接入，先让玩家读到当前值、可用动作及反馈，再应用纸、木、珐琅和图标。来源文件、98 款组件和 68 个图标见 [素材索引](小院手账-素材索引.md)，48 张参考稿见 [页面索引](../cute-ui-design-kit/04-screens/index.html)。

## 一、三段实施，按完整模块交付

**Codex 做完技术底座 → DeepSeek 4.1 1017 连续做各模块 UI → Codex 统一集成、复测和小修。** 常规流程只交接两次。第二段由 DeepSeek 连续负责，每完成一块留下可回退的提交和测试结果，接着做下一块。各模块的正式入口、数据和点击回调在第一段准备好。

### 第 1 段 · Codex 一次性交付技术底座

1. **定基线。** 在同一版本和隔离档案记录主线设置、小院设置、布阵和街机结算前图。核对 `s5_app.gd`、`s5_main_view.gd`、`s5_battle_fx.gd` 中正在进行的评审变更，交接时标明起点版本和已经存在的测试问题。
2. **完成公共组件 A。** 实现素材按 ID 加载与缓存、Theme 变体、设置行、按钮状态、纸面/滚动/通知、现有字体与大字号适配。用一个能从正式入口打开的设置样板验证开关、滑杆、焦点及长中文，给 DeepSeek 提供组件调用示例。样板用于压实接口，正式页面在第二段按模块完成。
3. **一次接好混合脚本的表现入口。** `s5_app.gd` 的主设置、主结算、图鉴和商城继续提供现有入口及回调。`s5_companion_view.gd` 的小院悬浮层、街机工具栏与结算继续提供当前数据、窗口尺寸及操作。`s5_arcade_view.gd` 保留活动输入和热区。布局与业务代码混在同一方法且影响后续替换时，先整理可独立编辑的视图部分。沿用现有节点、信号、业务模型和存档语义。
4. **交付可直接开工的包。** 一次给齐各模块的入口与可改函数、素材 ID、使用示例、已有状态回调、测试命令和证据位置。先登记组件实际使用的资源，再把同一增量素材登记流程交给 DeepSeek，供第二段自行添加模块用图。所有计划内模块能从正式入口运行，替换视觉时可以沿用已有数据和回调。共享加载、窗口、输入及事务代码随底座交付。

### 第 2 段 · DeepSeek 4.1 1017 连续完成四块界面

| 顺序 | 一块完成的范围 | 主要可改位置与交付证据 |
| --- | --- | --- |
| **1. 小院与小铺（C1–C3）** | 小院设置、管理中心其他页面、商城及小院悬浮 UI。用设置页确定组件密度，按现有路径完成种植、仓库、伙伴、心愿、图鉴和购买。 | `s6_manage_center.gd`、`s6_manage_pages.gd`、`s5_shop_view.gd`、底座交付的小院悬浮视图入口。以管理中心正常/大字号、种植收获、商城购买状态和悬浮层为一块交付。 |
| **2. 主线（B1–B2）** | 主线设置、布阵/交战 HUD、选关/出征、说明弹窗、战报、战斗结算及奖励选卡。按同一条出征路径把进关到结算走通。 | `s5_main_view.gd`、`s5_campaign_view.gd`、`s5_menus.gd` 的页面内容函数，以及底座交付的主设置和胜负视图入口。以设置、战斗两状态和胜负/选卡为一块交付。奖励卡展示由 DeepSeek 做完，沿用 `select_reward()`、`reward_key()`。 |
| **3. 游乐园（E、F）** | 先做公用结算和工具栏皮肤，再逐个做机台界面。优先泡泡龙、连珠小径、卡包。弹球消砖、萝卜空战、花园弹珠台、水果机及摇杆机只改已纳入本轮的纯显示层。 | `s5_arcade_result_panel.gd`、各专属 View、卡包的 `card_view.gd` 与 `result_panel.gd`，以及底座交付的工具栏皮肤入口。机台的分数、提示、外壳贴图和按钮状态跟随原数据。记录每台正式入口、最小窗状态和结算证据，公共钱包、窗口热区、物理及播放时序继续走底座。 |
| **4. 桌宠及封版界面复核（D、E/F 维护项）** | 复核桌宠、大厅及接种子。已有明确维护项时在同一块完成对应的菜单或 HUD 修正。 | 仅改已纳入维护项的 `s6_pet_menu.gd` 等局部视觉，实窗操作序列和需验证的 DPI、焦点、穿透在交付中列明。依据 [模块封版状态](模块封版状态.md) 与 [发行前统一验收清单](发行前统一验收清单.md)。 |

**模块内完成，阶段末交接。** DeepSeek 每块跑与改动相关的隔离测试并记录状态，同一阶段的四块可以按顺序累积提交或补丁。新素材走第 1 段提供的增量流程。遇到公共层的轻微边距、样式或接线差异时，记录位置和复现步骤后继续模块工作。某个界面确实缺少可用的共享入口时，先完成同一模块的其他页面，将该缺口列入最终交接。依赖真实窗口才能取得的证据随交接列出操作路径，由 Codex 在第 3 段集中采集。

### 第 3 段 · Codex 一次性集成、验收和小修

1. 按小院、主线、游乐园、桌宠的顺序接收 DeepSeek 的阶段交付。逐块合入并复跑相关测试，以区分具体模块引入的问题。核对增量素材登记、真实引用和已知基线差异。
2. 集中处理跨模块的小问题，例如长中文裁切、字体缩放、提示遮挡、焦点、点击热区与窗口边缘。按玩家实际路径走跨模式、购买、结算和旧档回归。需要真实窗口、鼠标、透明或 DPI 验证的项目串行运行，确认一次运行退出再继续。
3. 汇总模块通过范围、实机证据和剩余验收项。若个别问题涉及新的玩法、窗口架构或封版内容调整，记录为独立事项。项目方依据同条件实机截图或录屏看整体效果。

### 按段管理文件修改范围

所有 Godot 脚本路径默认相对 `game/scripts/garden_guard/`。Codex 在第 1 段完成 `s5_app.gd`、`s5_ui_kit.gd`、`s5_companion_view.gd`、`s5_arcade_view.gd`、素材加载与登记规则、项目配置和公共测试的改动。第 2 段由 DeepSeek 负责方案列出的视图、专属控件、混合脚本中明确交接的表现函数及模块素材登记。`s5_menus.gd` 的公共 `page()`、`info_card()` 由 Codex 在第 1 段准备，主线页面和奖励卡表现一次性交给 DeepSeek。第 3 段回到 Codex 统一修改，不要求 DeepSeek 再接回小修。[项目试玩规范](ai-studio/playtest.md)

## 二、A 公共主题、素材与浮层

1. **选首批素材。** 从归档选择设置试点需要的 `panel_paper*`、`plaque_wood*`、`btn_close_*`、`rule_*`、`tile_*`、`toggle_*`、`slider_*`、`keycap*` 及对应 SVG 图标。建议运行时路径为 `res://assets/garden_guard/ui/cute_kit/parts/`、`icons/color/` 和 `icons/mono/`。保留文件名，每批只放实际接线的资源。游戏先用已有思源黑体。固有符号和纹理可进切图，中文名称、数值、价格与说明由现有控件排版。
2. **登记并集中加载。** 建独立增量 policy，逐项记录稳定 ID、来源相对路径、目标 `res://`、尺寸、SHA-256、来源说明及实际消费入口。维护单一运行时映射，由 `s5_ui_kit.gd` 或其专属资源模块查 ID、缓存 `Texture2D` 与 `StyleBox`。复用现有素材检查器接口校验白名单、哈希和资源引用。历史基线与已有素材登记保持可追溯。参照 [素材调用与登记规范](素材调用与登记规范.md)与 [工具入口](../../tools/README.md)。
3. **处理尺寸。** 首批用 `@1x` PNG 和 `StyleBoxTexture`。`slice` 划分纹理区域，`pad` 是投影向外扩展量，`content` 是正文内距。带烘焙阴影的固定尺寸按钮按 `visible_1x` 布置触点，纹理层以 `pad` 向外对齐并透传鼠标。24 像素 SVG 在所需逻辑尺寸渲染，使用 PNG 时也按逻辑尺寸展示。高倍皮肤另做对照，固定九宫格角和控件内容的逻辑尺寸，检查 1.25 倍、最小与常用大窗的锐度和接缝。
4. **复核原始参数。** 8 款切图的边距在一个或两个轴上吃满源图。横向轨道 `slider_track`、`slider_fill`、`bar_track` 与 `res_slot` 需要验证固定高度的横向绘制。`scroll_track`、`scroll_grabber`、`scroll_grabber_hover` 需要验证固定宽度的纵向绘制。`badge_count` 先保留固定图形，长数字另验扩大版式。`rule_dashed` 实际 `@1x` 高 3 像素，`visible_1x.h` 填 4，使用前校正派生参数。以实机绘制结果定适配方式，原始 manifest 供追溯。
5. **对接实际 Godot 状态。** `s5_ui_kit.gd::install()` 已有 Theme 变体和字体配置。复用 `PrimaryAction`、`ArcadeCTA` 等实际绑定，从显式变体或模块局部主题启用。按钮验证普通、悬停、按下、禁用及可见键盘焦点。滑杆验证拖动和键盘，开关的状态取真实布尔值。包里缺少某些原生状态贴图，例如 `btn_close` 禁用态，实现时用现有焦点或禁用覆盖补齐。形态、文案与颜色一起表达状态。
6. **外壳与反馈。** `s5_menus.gd::page()` 复用 `s5_app.gd::open_content_modal()`，头部木牌、纸面、正文滚动及底部固定动作分层。保留 `fit_content_modal()` 的自适应、模态关闭契约及返回焦点。紧凑 `open_compact_menu()` 单独适配留白与透明投影。提示框用 `panel_tooltip` 配独立尾巴，通知用 `panel_toast`，继续走 `measure_notice()`、`notice_around_modal()` 的布局，验证通知与结算读数同时出现。
7. **过关证据。** 从正常入口及样板页覆盖最小、常用、大窗口，检查禁用、键盘焦点、读数、滚动、贴图边角和投影点击范围。用组件总表定位像素差异，保留现有 Theme 生效的未迁移页面截图作为对照。

## 三、B 主线 16 张稿的接入

参考文件位于 `04-screens/main/`，下面每个文件名都对应同名 HTML 和 PNG。

| 稿件 | 接入点 | 用图和交互验收 |
| --- | --- | --- |
| `settings` | `s5_app.gd::open_settings()`、`settings_toggle()`、`build_window_size_control()`、`refresh_text_size()` | 设置行使用 `tile_*`、对应图标、`toggle_*`、`slider_*`、`keycap*`。参数仍由设置模型和现有回调读写。保留 `Setting_<key>`、`BossKey`、`VolumeSlider`。测试改值、恢复、快捷键取消与重录、大字号后滚动恢复。 |
| `battle-prep`、`battle-wave` | `s5_main_view.gd::build_global_navigation()`、`build_level_sign()`、`build_resource_chip()`、`build_battle_controls()`、`build_sidebar()` 与相应刷新函数 | `plaque_wood`、`panel_hud`、`res_slot`、`bar_*`、`btn_cta_*`、`keycap`。第一眼能看到仓库与当前波次，再读资源及可用技能。保留 `LevelPlaque`、`BattleSidebar`、`PrimaryAction` 和 `ArcadeCTA` 现有绑定。用同一存档核对拖放、招募、开战、暂停、波次变化及主线快捷键。 |
| `chapter-select`、`briefing` | `s5_campaign_view.gd::show_levels()`、`show_chapter()`、`show_mechanics()` | 用木牌、章节与关卡状态卡、锁/地图/旗图标。核对未解锁、已通关、继续出征、回章节和 300 关导航。 |
| `advanced-deploy` | `s5_menus.gd::mission()` | 用纸卡、分隔线、按钮状态与补给标识。分别验无补给、带补给、可选词条、返回天赋与确认出征。草案页面 `presets()` 的正式可达性先从当前入口核实。 |
| `talents`、`wave-details`、`guardian-info` | `s5_menus.gd::talents()`、`wave_details()`、`guardian()` 以及其现有子视图 | 复用 `info_card()`、`card_section()`、`card_grid()` 扫读名称、费用、状态、条件。守卫与来客头像取现有美术库。验解锁门槛、技能文案、波次精英和拖放中的详情。 |
| `reports`、`codex`、`help-confirm` | `s5_menus.gd::reports()`、`guide()`，`s5_app.gd::show_codex()` 及现有确认弹窗分支 | 统一纸面和分隔。用 `report/book/help` 等语义图标。核对空战报、长战报、锁定图鉴、帮助和取消确认的原有去向。 |
| `result-win`、`result-modal-win`、`result-modal-lose` | `s5_app.gd::play_battle_result()`、`show_result()`，`s5_battle_result_effect.gd` | 将胜负标题、金币、关卡目标、下一步按层级排好。配 `pill_*` 与适量 `trophy/coin`。核对胜利、失败、无奖励、减少动作、提前跳过和长数字。 |
| `reward-cards` | `s5_menus.gd::reward()`、`select_reward()`、`reward_key()` | 用 `panel_card*`、`badge_check`、现有角色/奖励素材。核对三选一、快捷键、选中反馈、满额与重复点击。 |

DeepSeek 在同一个主线任务内先完成设置，用布阵与交战两种状态确认 HUD 信息层级，再按选关 → 出征 → 战报/图鉴 → 结算/选卡推进。战场 PNG 中 `P-BTL`、`P-ENM` 规格走后续美术任务，当前继续读取实际道路、守位、作物和角色资源。工程回归优先选 `s5_ui_redesign_test`、`s5_combat_ui_feedback_test`、`s5_card_ui_test`、`s7_2_ui_test`、`s7_campaign_core_test`。

## 四、C 小院 10 张稿的接入

参考文件位于 `04-screens/garden/`。管理中心为 900×640 逻辑画布，小院悬浮场景按当前窗口规格验证。

1. **C1 `manage-settings`**。`s6_manage_center.gd::build_header()`、`build_nav()`、`build_content()`、`build_footer()` 及 `s6_manage_pages.gd::settings()`。以设置行代替逐项围框，图标、当前值、开关、滑杆及实际动作对齐，底部返回保持可见。与 B1 对齐同一设置的语义，核对即时生效、重开、跨模式读值及透明兼容底板。
2. **C2 `manage-overview`、`manage-planting`、`manage-storage`**。`s6_manage_pages.gd::overview()`、`planting()`、`storage()`。用 `res_slot` 和 `panel_well` 给资源与库存连续底面，用 `bar_track`、`bar_fill_leaf` 明示生长，用 `seed/water/sickle` 指示实际操作。验空地、待收获、自动种植锁定、库存为零及领取/收获后的更新。
3. **C2 `manage-companions`、`manage-wishes`、`manage-codex`**。对应 `companions()`、`wishes()`、`codex()`。卡片取实际 `actor_id` 和头像，叠锁定/已完成角标与状态文字。核对空、锁定、可领取及长列表，稿件里的访客、心愿和图鉴内容按当前数据填充。
4. **C2 `manage-shop` 与 `shop-modal`**。前者接 `s6_manage_pages.gd::shop()`，后者走 `s5_app.gd::open_shop()` 和 `s5_shop_view.gd`。换纸面、商品卡、标签与主操作皮肤。核对试穿、购买并应用、已有/使用中、金币不足、装扮复位与读档。推荐使用实际商品图与价格。
5. **C3 `island`**。`s5_companion_view.gd::build_garden()`、`build_garden_overlay()`、`garden_round_button()` 是入口。小木牌、圆形按钮和简短状态提示先行，图标 `house/seed/water/settings` 对应真实入口。装饰层透传鼠标，真实点击区域跟随原模式的穿透与缩放。先保留已有岛屿、作物和伙伴美术，`P-GDN` 按缺口另审。

小院验收覆盖 `s6_garden_ui_test`、`s5_garden_test`、`s5_shop_test`、`s5_polish_test`，补拍管理窗和悬浮窗大字号。管理窗、商店、真实桌面穿透等依赖原生环境的内容安排单实例实窗取证。

## 五、D 桌宠 7 张稿的接入

参考文件位于 `04-screens/pet/`。S6 桌宠源码功能已封版。后续落地以确认过的缺陷、兼容性或性能改进为范围。资料里的新增入口、价格和伙伴形象只是设计参考。

- `pet-menu`、`pet-settings` 对应 `s6_pet_menu.gd::show_pet()`、`show_typing()`、`settings()`。紧凑纸面配 `toggle_*`、`seg_*`、`slider_*`、`paw/bowl/moon`。保留主菜单内容自适应和二级菜单滚动。验证高频照料、切模式、静音、置顶及尺寸即时反馈。
- `pet-roster`、`pet-outfit`、`pet-furniture` 对应 `companions()`、`typing_companions()`、`cosmetics()`、`furniture()`，使用卡片状态、价格槽及相应图标。保留陪伴八位伙伴、打字三位伙伴和已有装扮/家具约束。验切换、已穿戴、锁定和真实商品反馈。
- `pet-window`、`typing-mode` 对应 `s5_companion_view.gd` 的宠物/打字窗口分支、`s5_typing_view.gd` 与 `s5_app.gd` 的菜单定位。先核对真实 HWND、透明边界、鼠标命中、焦点和全局按键行为。角色源帧、家具锚点及键盘和鼠标动作继续从现有资源取用。独立验证合成底板、边缘翻转、置顶/隐藏与老板键返回。

轮测 `s6_pet_desktop_test`、`s5_pet_life_test`、`s5_typing_test`、`s6_typing_actors_test`，按 `s6_pet_menu_capture` 和 `s6_typing_capture` 补真实窗口证据。输入、透明区和 DPI 按 [S6 桌宠发布前实机验收清单](S6-桌宠发布前实机验收清单.md)。

## 六、E 游乐园 4 张公共稿的接入

参考文件位于 `04-screens/arcade/`。活动 ID 和窗口尺寸从 `s5_arcade_registry.gd`、`s5_app.gd` 与各正式机台 View 取值。

- **`lobby`。** `s7_arcade_lobby.gd`、`s7_lobby_cards.gd` 和 `game/data/s7_arcade_lobby.json`。大厅 A 级封版，预览作为对照。批准的缺陷或发行修正分别核对九个入口、真实最近游玩、余额、封面状态及离开时的悬停动画。维持 `Arcade_<id>` 等节点和原注册表 ID。
- **`result-page`、`result-popup`。** 五款分数挑战继续走 `s5_arcade_result_panel.gd`，`s5_companion_view.gd::arcade_result_payload()` 继续提供真实结果。优先对照 `pill_*`、`bar_*`、按钮和图标，再决定纸面局部替换。保留 `SheetBackdrop`、`SheetPaper`、`SheetContent` 裁切关系及静止停止重绘。验 0 金币、长数字、新纪录、失败安慰、退出/再玩、已到账与减少动作，另验弹窗按钮单击与连击均只触发对应事务。
- **`toolbar-sheet`。** `s5_companion_view.gd::add_arcade_toolbar()`、`build_arcade_volume_panel()` 和 `s5_arcade_view.gd::dress_toolbar()`。适配圆形木钮与 `sound/mute/minimize/exit/settings` 图标，机台自己的动作用真实回调。保留 `ArcadeToolbar`、`ArcadeResizeGrip`。逐台测设置开合、音量焦点、暂停/退出和手柄不抢按钮。尤其核对弹球消砖道具栏与萝卜空战的暂停区，稿件里的重叠按当前实机测量确认。

回归入口为 `s7_lobby_test`、`s5_arcade_hub_test`、`s7_3_result_panel_test`、`s5_arcade_integration_test`、`s5_arcade_deluxe_test`，按改动覆盖面选用。公共结算用 `s7_3_result_shot` 覆盖常规和大字号两种页面形式。[公共结算报告](S7-3-小游戏公共结算组件与纸面美术报告.md)

## 七、F 各机台 11 张稿的接入

| 参考稿 | 活动及专属文件 | 实施和专项检查 |
| --- | --- | --- |
| `seed` | `play_pea`，`s5_seed_view.gd`、同活动专属绘制 | A 级封版。已确认的显示缺陷针对对应 HUD 或公共组件修。保留藤编篮分层、阶段读数、边界和接取判定。`s5_seed_test`、`seed_app_probe`。 |
| `bubble` | `play_bubble`，`s5_bubble_view.gd` | 先换分数/关卡/提示的外壳，核对球色、下一球与换色反馈。`P-BUB` 待出图部分独立提案。`s5_bubble_test`、`s5_bubble_shots`。 |
| `marble` | `play_marble`，`s5_marble_view.gd` | 对局工具条和提示先用统一语义。保持轨道和珠链状态、发射位置及支援提示。`s5_marble_test`、`marble_app_smoke`。 |
| `breakout` | `play_ball`，`breakout_view.gd`、`breakout_cabinet.gd` | 先处理 HUD、道具与工具栏的状态和位置，测最小窗运动区域与功能键。验暂停、道具栏点击、续关和弹窗。`s5_breakout_test`、`s5_breakout_levels_test`。 |
| `sky` | 萝卜空战，`sky_view.gd` | 选航线、暂停、继续和失败读数分别核对，不同窗口使用现有画布。验暂停控件对工具栏的空间、焦点及旧航线存档。`s5_sky_test`、`sky_shots`。 |
| `pinball`、`pinball-layers` | `play_pinball`，`s5_pinball_view.gd`、`s5_pinball_cabinet.gd` | 先对照 V2/V2.1 实机。新 UI 只选适配的珐琅仪表、侧牌或提示，维持任务及得分随屏幕栅格化。18 项 `P-PIN` 是分层场景/物件规格，正式素材按现行 `s5_pinball_layout.gd` 对齐挡板轴心、碰撞器、轨道和进出球区域后另批验收。保持设备像素烘焙和缩放防抖，检查 0.6/1/1.5/2/2.5 倍、右角手柄与退出按钮、同序列发球和回收。`s5_pinball_test`、`s5_pinball_shots`。 |
| `fruit`、`slots` | 跑灯水果机与摇杆老虎机，`s5_slot_view.gd`、各自 `_cabinet.gd` | 两台各跑局内、押注、中奖和退出。优先查功能键和数码窗可读性，场景用已登记的机台素材。验摇杆、转轮边界、跑灯派彩、黄金档位及牌面遮挡。`s5_slot_test`、`s5_fruit_window_test`、`s6_fruit_cabinet_ui_test`。 |
| `card-pack`、`card-pack-reveal` | `play_pack`，`game/scripts/card_pack/` 下 `card_pack_opening.gd`、`card_view.gd`、`result_panel.gd` | 用切图更新明确的卡框、角标、按钮等表现。保留撕包手势、光效层级、星级、五张发放、续开和已购一次性派发。验普通/高级/豪华、已付续开、低动态与稀有卡预览。`s5_card_pack_test`、`s6_pack_capture`。 |

弹珠台重点以 [V2 高清返修](S7-花园弹珠台V2-高清渲染、素材精绘与整体美术融合返修报告.md)和 [V2.1 右下角修复](S7-花园弹珠台V2.1-底栏接缝与右下角交互修复报告.md)的实际坐标和证据为基线。机台改动每次选一个可独立回退的界面或活动，保留状态 ID、碰撞/输入、音效触发、结算、赔率及存档语义。所用 P 编号按实际成品、来源及验收状态回填素材索引。

## 八、验收与交接清单

- **归档当日记录。** 838 张切图和图标通过隔离工程的 Godot 4.7.2 导入与加载检查。正式工程的综合检查报告 `guardian_refresh_data`，对应已有 `game/data/s5_balance_v2.json` 与 policy 的哈希差异。独立执行正式工程的无窗口导入、资源检查与启动，核对 387 条动画、3419 帧通过。之后各模块基线按实际开工版本重新采集。
- **基线。** 以相同版本、隔离档、设备和窗口尺寸保存前图。记录已有失败，按具体测试、断言及报告原样比对。项目已登记的原生窗口、性能、许可和通知待验事项见 [发行前统一验收清单](发行前统一验收清单.md)。
- **工程。** 跑 `python design/garden-guard/validate_plan.py`。运行 `powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot <引擎路径>` 检查资源和启动。修改素材检查器时补跑项目规定的故障回归。如果当前基线也报错，在同一条记录里写前后差异、受影响验证和实际能取得的独立证据。
- **隔离与进程。** 默认 `--headless`。每次运行都传 `--test-user`，并使用全新的 `APPDATA`、`LOCALAPPDATA`、`TEMP`。现有 `tools/run_s5_runtime.py::run()` 会建隔离目录，调用时把 `--test-user` 放进 `extra` 并遵循各脚本的取证参数。需要原生窗口、实鼠标或截图时，全队串行开单实例，每项确认对应 PID 退出。异常响应、资源或退出按项目约定立即终止并保留末条日志。
- **视图。** 每个模块至少保留同尺寸前后截图，覆盖正常、大字号、长中文、滚动尽头、焦点、禁用/锁定和缩放。检测按钮命中、投影截断和通知遮挡。涉及透明窗口时验证内容可点击、留白可穿透、焦点可恢复。涉及动画时验证减少动作仍能读到结果。
- **性能和事务。** 对新增纹理记录冷首绘与短时稳定帧时间，机台和结算分别检查稳定时重绘。快捷键、开关、拖动及重入页面走原回调。通过同一操作前后的状态差验证扣费、发奖、领取、暂停与读档。多屏、非 96 DPI、长测及 GPU 验收仍按统一清单安排对应环境。
- **交接内容。** 第一段提交公共组件示例、可改入口、测试基线及增量登记流程。第二段每块留下任务编号、起点版本、玩家实际入口、变更提交或补丁、素材 ID 与 `res://` 路径、测试结果和证据，阶段结束时汇总一次。需 Codex 补的接线按「调用位置 → 缺口 → 可观察结果」附在汇总。第三段回填资产索引的消费脚本、控件状态、policy 条目和验收记录。工程通过、视觉评审和发行验收分别记录。

### 各段可直接派发的任务说明

**给 Codex｜第 1 段，完成技术底座**

> 以当前工程和本方案为依据，固定前图与测试基线，完成公共 Theme、素材加载和增量登记、弹窗和设置行，并在一轮内准备小院、主线和游乐园的正式视图接入方式。用设置样板验普通、大字号、滑杆、开关和键盘焦点。完成后一次交付起点版本、公共接口用法、可改函数范围、素材登记方法和测试命令。

**给 DeepSeek 4.1 1017｜第 2 段，连续完成整批界面**

> 从 Codex 交付的版本开始，读取 `AGENTS.md`、本方案、素材索引及各模块参考稿。依次完成小院与小铺、主线、游乐园，再处理桌宠和其它封版维护项。每块完成布局、切图、文字、状态反馈和本块可跑的专项测试，沿用现有数据与回调。每块留一组可独立回退的提交或补丁，四块结束后统一交付。共享接线的小问题和需实窗验证的操作路径一并记录，交给 Codex 收尾。

**给 Codex｜第 3 段，统一集成和小修**

> 接收 DeepSeek 的整批交付，按模块合入和回归。集中解决字号、边距、遮挡、焦点、热区和必要的接线小问题。按项目约定串行采集真实窗口证据，检查钱包、旧档、结算和跨模式路径，回填已采用素材的引用和验收结果。
