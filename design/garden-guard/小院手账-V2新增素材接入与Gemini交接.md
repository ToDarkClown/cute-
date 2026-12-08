# 小院手账 V2 新增素材接入与 Gemini 交接

2026-12-08。Codex 已完成 V2 原件归档、现用公共素材替换和场景素材登记基座。Gemini 负责修图与界面接线，回交后由 Codex 复跑测试并核对实机画面。当前场景模块均待接线与复查。素材、图层及页面稿从 [V2 素材索引](小院手账-素材索引.md)进入。

## Codex 已交付的基座

- 公共素材沿用现有 ID、纹理目录及映射。场景素材按 `scene/<模块>/<文件名去掉.png>` 登记，部署到 `game/assets/garden_guard/ui/cute_kit/scene/<模块>/`。来源分辨率、画布、用途脚本、哈希写入同一份素材登记。入口见 [登记工具](../../tools/cute_ui_assets.py) · [素材登记](../../tools/policy_garden_guard_cute_ui.json) · [运行时映射](../../game/data/s8_cute_ui.json)。
- `Journal.texture(id)` 取部署纹理，`Journal.visible_size(id)` 取逻辑尺寸。固定场景层用当前视图的逻辑 `Rect2` 绘制。例如 1200×1000 的 2.5 倍机壳仍画在 480×400 逻辑画布。窗洞、边距、锚点和图层顺序从该模块的原件清单核对，再与现有绘制和真实点击位置叠图比对。需拉伸的场景九宫格登记 1 倍切图，再用 `Journal.style(id)`。入口见 [Journal UI](../../game/scripts/garden_guard/s8_journal_ui.gd)。
- 大厅少数切图的 PNG 画布比清单的 `size_1x` 多 1 个逻辑像素宽，例如 `lobby_chip_recent`。保留原图边缘，以清单的可见框和现有按钮热区对齐。原包旧规格里引用的弹珠台几何 PNG 用新版 [几何图](../cute-ui-design-kit/05-asset-specs/pinball-layout-guide.html)查看。
- Gemini 的改图放到 `design/garden-guard/cute-ui-v2-revisions/<模块>/png/@<倍率>/<原文件名>.png`。同名改图沿用原件像素画布，用 `--revision` 登记。源包留作对照。增加原包没有的切图时，在回交记录给出来源、尺寸与用途，交给 Codex 核对新增登记。

下例用于接种子。先在正式绘制脚本中加入实际消费的 ID，再从项目根目录执行命令。使用同名修订 PNG 时加 `--revision`。登记工具拒绝直接覆盖已登记资产，需调整已登记来源时在回交记录逐项列出。

```powershell
python -X utf8 tools/cute_ui_assets.py scene/seed/seed_frame --scale 2.5x --consumer game/scripts/garden_guard/s5_seed_paint.gd
```

## Gemini 实施范围

开始前读 [项目约定](../../AGENTS.md)，以当前分支运行时坐标、状态及节点为准。原件、图层表与页面图用来决定视觉用法。文案、计时、分数、钱包、纪录与操作提示由 Godot 实时绘制。保留已有模式 ID、按钮回调、存档、奖励时机、玩法、物理、音频触发和窗口输入。若稿件与现有互动位置冲突，先将图层适配到现有位置，并在回交里写清差异。

可从随包任务书第 0 节查看视觉分阶段和对照图。随包 README 的 Godot API 是原作者的接线示意，实施时逐处以本项目使用的 Godot 4.7.2 API 为准。原反馈列了 38 个彩色和 10 个单色图标，按当前工作区的实际登记替换了 44 个彩色、12 个单色和 80 张组件。公共素材可原位换图，`07-art` 逐模块按清单接入实际绘制。[随包任务书](../cute-ui-design-kit/06-codex-handoff.md)

### 小院与游乐园大厅

- **小院 `garden`**。以 `s6_garden_scene.gd`、`s5_companion_view.gd` 为入口，接草地、麦田和湿地小岛、苗床、坐垫、配套摆件和小院悬浮控件。对照 `04-screens/garden` 的小窗、管理中心和小铺稿。复核各地貌透明轮廓和脚点，田格、家具、伙伴和拖曳入口视觉应与触点对齐。专项为 `s5_garden_test`、`s6_garden_ui_test`。
- **大厅 `lobby`**。以 `s5_arcade_hub.gd`、`s7_lobby_cards.gd` 和 `game/data/s7_arcade_lobby.json` 为入口，接背景、悬挂招牌、摊位遮阳篷、门票卡、锁罩和状态图。逐项核对九款入口、最近游玩、主推位、锁定与悬停；封面沿用项目已登记来源。专项为 `s7_lobby_test`、`s5_arcade_hub_test`。

### 有独立切图的五款小游戏

- **连珠小径 `play_marble`**。以 `s5_marble_view.gd` 为入口，分层接机框、底图、小径、六色珠及符号、炮台、终点洞、危险反馈和底栏。轨道中心、入洞点和插球位置对照现有轨迹；覆盖换色、向前射击、危险、续关和结算。专项为 `s5_marble_test`、`marble_campaign_test`。
- **花园弹珠台 `play_pinball`**。以 `s5_pinball_view.gd`、`s5_pinball_cabinet.gd` 为入口，用 `s5_pinball_layout.gd` 的高低轨、转轴、球道和发射位置对齐切图。继续使用仪表实时文字、静态烘焙和缩放防抖。复核控制台手柄 `Rect2(442,358,26,26)` 与退出键间距以及回收口、光效遮挡。专项为 `s5_pinball_test`、`s5_pinball_shots`。
- **弹球消砖 `play_ball`**。以 `breakout_view.gd`、`breakout_cabinet.gd` 为入口，接木壳、砖块阶段、球和挡板、增强状态与读数。复核球与砖边接触、底栏对齐、暂停和重开。专项为 `s5_breakout_test`、`s5_breakout_levels_test`。
- **泡泡龙 `play_bubble`**。以 `s5_bubble_view.gd`、`s5_bubble_cabinet.gd` 为入口，接池塘、普通泡和特殊泡、符号、炮台、预览、危险线和底栏。对照连锁落点、发射转轴、危险态和缩放手柄 `Rect2(444,366,26,26)`。专项为 `s5_bubble_test`、`s5_bubble_shots`。
- **接种子 `play_pea`**。以 `s5_seed_view.gd`、`s5_seed_paint.gd` 为入口，接外壳、读数板、底栏与丰收缎带，沿用果园、篮子、种子美术及已经验收的交互。复核四角透明、篮边接取、丰收提示、失误反馈和结算入口。专项为 `s5_seed_test`、`seed_frame_shot`。

### 有 V2 界面稿的剩余入口和公共界面

- **萝卜空战 `play_sky`** 以 `sky_view.gd` 为入口，处理 HUD、提示和按钮。**跑灯水果机 `play_fruit` 与摇杆老虎机 `play_slots`** 以 `s5_slot_view.gd`、`s5_fruit_cabinet.gd`、`s5_reel_cabinet.gd` 为入口，处理实际适配的读数和工具条，沿用已登记的专用机台美术。**卡包 `play_pack`** 以 `game/scripts/card_pack/card_pack_opening.gd` 为入口，参考选择与揭牌两张稿，核对价格、选中、翻牌与开奖状态。专项为 `s5_sky_test`、`s5_slot_test`、`s5_card_pack_test`。
- **公共工具条与结算**。继续由 `s5_companion_view.gd` 和 `s5_arcade_result_panel.gd` 承载。使用工具条和两种结算稿核对标题、金额、纪录、按钮、可操作状态和动画收尾。复查重新开局、零金币、跳过动画和重复点击。专项为 `s7_3_result_panel_test`、`s5_arcade_integration_test`。

## 生成反馈中的坐标与遮挡

以下按当前源码核对了位置。括号内的偏移量与新坐标来自供包反馈，接入后按实机状态复查。

- **弹球消砖**。当前发球和「?」顶边是 y=344，稿件标出它们压入木横档 4 px。接新机壳后，在 `s5_arcade_view.gd` 将两键移到 y=348，工具栏沿用右缘 x=438、建议移到 y=350。在 `breakout_view.gd` 同步 `HELP_BAR` 和提示触点，强化槽 `POWER_BAR` 从 `(146,348,112,30)` 调到 `(152,347,112,30)`。四组控件对齐 y=362 中线，复核「?」到强化槽外框、强化槽外框到工具栏、退出键到缩放手柄三处的净距均至少 8 px。[机台底栏方案](../cute-ui-design-kit/07-art/breakout/README.md)
- **接种子**。`setup_seed()` 当前传入工具栏右缘 468，最后一键与默认手柄 `(446,370,24,22)` 的逻辑矩形相交 22×12 px。将右缘调为 438，验证距手柄 8 px，实点退出并实拖手柄。将丰收彩带和当次横幅文字画到 `_draw_seeds()` 前，种子在 y=76 出生时仍在彩带前方；保留机框、其他状态提示和结算的原有层级。[接种子图层方案](../cute-ui-design-kit/07-art/seed/README.md)
- **小院**。`s6_garden_scene.gd` 当前在 `(22,256)` 放灌木、在 `(214,70)` 放草丛，稿件测得约 4 px 和 5 px 被窗口轮廓裁掉。建议分别移到 `(26,256)` 与 `(214,76)`，用三种地貌复核脚点和透明边。整岛底图注册为新的场景 ID，现有 `s5_scene_base_*` 继续作为草地网格的平铺纹理。[小院轮廓说明](../cute-ui-design-kit/07-art/garden/README.md)
- **花园弹珠台**。当前标题起点为 `plate.position.x + 12`。采用带徽章的新铭牌时改到 `+36`，文本宽度目标 80 px，实测大字号。奶油纸侧板和对应徽章、分隔线均接好后，再移除 `side_panels()` 等重复的底板绘制，保留动态文字、亮灯和球的图层。用 `s5_pinball_layout.gd` 与新图叠查碰撞线和挡板转轴。[弹珠台接入要点](../cute-ui-design-kit/07-art/pinball/README.md)
- **连珠小径**。`s5_marble_view.gd` 的 `draw_bead()` 默认绘制尺寸为 31 px，与切图稿一致。底栏 `hud_progress` 放波次及剩余珠数，从同一局内状态实时取值。顶栏继续读分数与状态，检查大字号下及临近危险时的信息层级。[连珠小径图层说明](../cute-ui-design-kit/07-art/marble/README.md)

## Gemini 回交与 Codex 复查

1. 每个模块交回实际修改文件、采用的 ID 和倍率、改图与原件的差异、仍缺的切图，以及同尺寸的前后截图。建议先回交小院和连珠小径，确认小窗透明、脚点及游戏几何接得正确后再接剩余模块。
2. Codex 核对正式入口、运行时登记、透明边和锚点，检查普通、大字号、最小及常用窗口、关键动态状态和低动态模式。机台复核盘面、按钮、缩放手柄与实际热区，结算复核钱包只到账一次。按项目规则串行做短时实机取证，逐项关闭 Godot；用 `--test-user` 与全新的 `APPDATA`、`LOCALAPPDATA`、`TEMP`。
3. Codex 跑 `tools/check.ps1` 和模块专项，记录基线失败、回归结果、截图路径和待验事项。发行级多屏、DPI 及长测仍由 [发行前统一验收清单](发行前统一验收清单.md) 追踪。

当前接线前基线中，`s8_cute_ui_test` 无窗口模式 188 条断言通过，单独运行的 Godot 资源检查通过。`tools/check.ps1` 已通过 136 项公共素材登记，现有工作区的 `content.json`、`s5_rules.json`、`s5_balance_v2.json` 与批准哈希有差异，全项目检查仍报这三项。
