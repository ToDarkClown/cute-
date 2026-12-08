# UI kit 接入 Godot 4

> **注意：** 下面的 Godot API 名称凭 Godot 4.x 的经验写成。制作本包时无法查询官方文档核对，接入前请对照你所用 Godot 版本的文档检查一遍。主要需要核对 StyleBoxTexture、Theme、CheckButton、HSlider 的属性名，以及 `RenderingServer.canvas_item_add_nine_patch` 的参数。

## 0. v2「萌芽版」直接替换（已接入 v1 的项目看这一节就够了）

v2 只换外观：98 张 v1 切图的**文件名、PNG 尺寸、pad、slice、content、拉伸方式全部不变**（逐项比对过 @1x / @2x / @3x），所以游戏里的 `game/data/s8_cute_ui.json` 和 `s8_journal_ui.gd` 都不用改。

1. **切图**：把 `02-ui-kit/png/@1x/` 里与 `game/assets/garden_guard/ui/cute_kit/parts/` 同名的 80 张 PNG 覆盖过去（只覆盖同名文件，`.import` 不要动，Godot 会自动重新导入）。
2. **图标**：`03-icons/svg/color/` 覆盖 `cute_kit/icons/color/` 的 38 个同名 SVG，`03-icons/svg/mono/` 覆盖 `cute_kit/icons/mono/` 的 10 个。v2 图标仍然只用纯色路径（没有滤镜、蒙版、渐变），ThorVG 可以正常导入。
3. **检查**：跑一遍 `game/tests/s8_cute_ui_test.gd`。它检查的是节点、尺寸和九宫格中心（例如 `rule_dashed` 高 3px），v2 都满足。
4. **可选的新零件**（v1 没有，不影响旧文件）：`ribbon_leaf / wheat / rose / sky`（关卡、连击飘字底）、`dropdown_normal / hover / open` + `dropdown_arrow`、`tape_leaf / rose / wheat`（和纸胶带贴角）、`bunting_strip`（平铺彩旗）、`sparkle_s`、`heart_s`。参数都在 `ui-kit-manifest.json` 里。
5. **场景素材**在 `../07-art/`：大厅、小院、连珠小径、花园弹珠台、弹球消砖、泡泡龙、接种子，每个目录都有自己的 README（接线方法和坐标）和 manifest.json。

## 1. 文件

```
02-ui-kit/
  png/@1x/  png/@2x/  png/@3x/   112 张切图（v1 的 98 张 + v2 新增 14 张），同名，三种倍率
  ui-kit-manifest.json           每张图的九宫格参数，单位是 @1x 像素
  ui-kit-sheet.html / .png       组件总表，带文字和状态的效果图
```

切图源文件是 `../src/kit-export.html`。改了样式后，用下面两条命令重新导出：

```
node src/render.js elements src/kit-export.html 02-ui-kit/png 1,2,3
node src/build-manifest.js 02-ui-kit/png
```

## 2. manifest 字段怎么用

每张图在 manifest 里有一条记录，例如 `panel_paper`：

| 字段 | 含义 | Godot |
|---|---|---|
| size_1x | PNG 实际尺寸，包含投影留白 | — |
| visible_1x | 面板本体尺寸 | — |
| pad | 四边留给投影的透明边 | `StyleBoxTexture.expand_margin_*` = pad。这样控件矩形等于面板本体，投影画在矩形外面 |
| slice | 不拉伸的角（已含 pad） | `StyleBoxTexture.texture_margin_*`，或 `NinePatchRect.patch_margin_*` |
| content | 文字和子控件的内边距 | `content_margin_*` |
| stretch | `tile`：中间是纸纹，要平铺，否则纹理会被拉糊。`stretch`：纯渐变，可以拉伸。`fixed`：固定尺寸 | tile 对应 `AXIS_STRETCH_MODE_TILE_FIT`，stretch 对应 `AXIS_STRETCH_MODE_STRETCH`，fixed 用 TextureRect 或主题图标 |

## 3. 清晰度：用 @1x 还是 @2x

主线窗口的逻辑画布是 1280×720，默认窗口是 1600×900，也就是 1.25 倍。拉伸模式是 canvas_items，2D 按窗口实际分辨率渲染，所以 @1x 切图会被放大 1.25 倍。

StyleBoxTexture 的 texture margin 既是纹理像素，也是画布上的绘制尺寸，没有单独的缩放参数。如果直接换成 @2x 图，四个角会大一倍。

- **方案 A：先用 @1x（推荐先上线）。**
  - 导入设置选 Filter = Linear，开 Mipmaps。
  - 在 1.25 倍下只是略软，纸纹不会出问题。
- **方案 B：要更锐利时，写一个自定义 StyleBox。**
  - 读 @2x 或 @3x 图，绘制前把变换缩到 1/scale，再按 scale 倍的矩形和 margin 画九宫格。
  - 下面是示意代码，未在引擎里验证：

```gdscript
class_name KitStyleBox
extends StyleBox
## Nine-patch drawn from a @Nx texture at 1/N scale, so corners stay crisp when the window is scaled up.

@export var texture: Texture2D
@export var scale_factor := 2
@export var slice := Rect2()      # position = left/top, size = right/bottom, in @1x px
@export var pad := Rect2()        # same layout, @1x px
@export var tile := false

func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var k := float(scale_factor)
	var outer := rect.grow_individual(pad.position.x, pad.position.y, pad.size.x, pad.size.y)
	var mode := RenderingServer.NINE_PATCH_TILE_FIT if tile else RenderingServer.NINE_PATCH_STRETCH
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D().scaled(Vector2.ONE / k))
	RenderingServer.canvas_item_add_nine_patch(to_canvas_item,
		Rect2(outer.position * k, outer.size * k), Rect2(), texture.get_rid(),
		slice.position * k, slice.size * k, mode, mode, true, Color.WHITE)
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D())
```

## 4. 主题映射

| 控件 / 主题项 | 切图 |
|---|---|
| PanelContainer `panel`（一般面板） | panel_paper |
| 弹窗面板 | panel_paper_stitch，加 plaque_wood 标题牌和 btn_close_* |
| 列表 / 滚动区底 | panel_well |
| 可点卡片（普通 / 悬停 / 选中 / 锁定） | panel_card、panel_card_hover、panel_card_selected、panel_card_locked |
| 战场 HUD 浮层 | panel_hud |
| Button `normal / hover / pressed / disabled` | btn_secondary_*（默认），focus 用 StyleBoxEmpty |
| 类型变体 PrimaryButton / AccentButton / DangerButton | btn_primary_* / btn_accent_* / btn_danger_* |
| 类型变体 CtaButton（开始守护、进入布阵） | btn_cta_* |
| 圆形图标按钮、关闭钮 | btn_round_*、btn_close_*（TextureButton 的 normal / hover / pressed / disabled） |
| CheckButton 图标 `checked / unchecked / checked_disabled / unchecked_disabled` | toggle_on / toggle_off / toggle_on_disabled / toggle_off_disabled |
| CheckBox 图标 `checked / unchecked` | check_on / check_off |
| HSlider `slider / grabber_area / grabber_area_highlight`；图标 `grabber / grabber_highlight` | slider_track / slider_fill / slider_fill；slider_knob / slider_knob_hover |
| ProgressBar `background / fill` | bar_track / bar_fill_leaf（金币用 gold，危险用 clay，能量用 sky，生命用 rose） |
| TabBar `tab_unselected / tab_hovered / tab_selected` | tab_inactive / tab_hover / tab_active |
| LineEdit `normal / focus` | input_normal / input_focus |
| VScrollBar `scroll / grabber / grabber_highlight` | scroll_track / scroll_grabber / scroll_grabber_hover |
| Tooltip（s5_tooltip.gd） | panel_tooltip，加 tooltip_tail_down |
| Toast（notify / show_notice） | panel_toast |
| 资源计数（筹备粮、金币） | res_slot，加 res_icon_ring |
| 键位提示（Q、W、Alt+Q） | keycap / keycap_recording |
| 状态胶囊、角标 | pill_*、badge_* |
| 设置行左侧的图标块 | tile_leaf / sky / wheat / rose / clay |

**文字颜色：**

- 默认和次按钮用 ink #4a3221。
- 主按钮和陶土按钮用 #fffdf3，配 1px 深色文字阴影。
- 禁用态用 ink-faint #b39f84。

**图标：**

- 用 `03-icons/svg/mono/*.svg`，SVG 导入时设好缩放。
- 按钮上用单色版，用 Button 的 `icon_normal_color` 等主题颜色，或 `modulate` 着色。
- 彩色版用在行图标块、资源槽和卡片里。

## 5. 主题生成脚本（示意）

把 `ui-kit-manifest.json` 和 `png/@1x/` 复制到 `res://ui/kit/`，然后在脚本编辑器里运行（File → Run）。项目里已经有 `s5_ui_kit.gd` 在构建主题，更推荐把下面的 `_box()` 逻辑并进去。

```gdscript
@tool
extends EditorScript
## Builds res://ui/kit/kit_theme.tres from ui-kit-manifest.json (@1x textures, option A).

const KIT := "res://ui/kit/"
const SIDES := ["left", "top", "right", "bottom"]
const INK := Color("4a3221")

var items: Dictionary

func _run() -> void:
	items = JSON.parse_string(FileAccess.get_file_as_string(KIT + "ui-kit-manifest.json"))["items"]
	var theme := Theme.new()
	theme.set_stylebox("panel", "PanelContainer", _box("panel_paper"))
	_button(theme, "Button", "btn_secondary_", INK)
	for v in [["PrimaryButton", "btn_primary_", Color("fffdf3")], ["AccentButton", "btn_accent_", Color("fff8ef")],
			["DangerButton", "btn_danger_", Color("b4553c")], ["CtaButton", "btn_cta_", Color("fffdf3")]]:
		theme.set_type_variation(v[0], "Button")
		_button(theme, v[0], v[1], v[2])
	theme.set_icon("checked", "CheckButton", _tex("toggle_on"))
	theme.set_icon("unchecked", "CheckButton", _tex("toggle_off"))
	theme.set_icon("checked_disabled", "CheckButton", _tex("toggle_on_disabled"))
	theme.set_icon("unchecked_disabled", "CheckButton", _tex("toggle_off_disabled"))
	theme.set_icon("checked", "CheckBox", _tex("check_on"))
	theme.set_icon("unchecked", "CheckBox", _tex("check_off"))
	theme.set_stylebox("slider", "HSlider", _box("slider_track"))
	theme.set_stylebox("grabber_area", "HSlider", _box("slider_fill"))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _box("slider_fill"))
	theme.set_icon("grabber", "HSlider", _tex("slider_knob"))
	theme.set_icon("grabber_highlight", "HSlider", _tex("slider_knob_hover"))
	theme.set_stylebox("background", "ProgressBar", _box("bar_track"))
	theme.set_stylebox("fill", "ProgressBar", _box("bar_fill_leaf"))
	theme.set_stylebox("tab_unselected", "TabBar", _box("tab_inactive"))
	theme.set_stylebox("tab_hovered", "TabBar", _box("tab_hover"))
	theme.set_stylebox("tab_selected", "TabBar", _box("tab_active"))
	theme.set_stylebox("normal", "LineEdit", _box("input_normal"))
	theme.set_stylebox("focus", "LineEdit", _box("input_focus"))
	theme.set_stylebox("scroll", "VScrollBar", _box("scroll_track"))
	theme.set_stylebox("grabber", "VScrollBar", _box("scroll_grabber"))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _box("scroll_grabber_hover"))
	ResourceSaver.save(theme, KIT + "kit_theme.tres")

func _button(theme: Theme, type: String, prefix: String, font: Color) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(state, type, _box(prefix + state))
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	theme.set_color("font_color", type, font)
	theme.set_color("font_hover_color", type, font)
	theme.set_color("font_pressed_color", type, font)
	theme.set_color("font_disabled_color", type, Color("b39f84"))

func _tex(name: String) -> Texture2D:
	return load(KIT + "png/@1x/" + items[name]["file"])

func _box(name: String) -> StyleBoxTexture:
	var it: Dictionary = items[name]
	var box := StyleBoxTexture.new()
	box.texture = _tex(name)
	for side in SIDES:
		box.set("texture_margin_" + side, it["slice"][side])
		box.set("expand_margin_" + side, it["pad"][side])
		if it["content"] != null:
			box.set("content_margin_" + side, it["content"][side])
	var mode := StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT if it["stretch"] == "tile" else StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	box.axis_stretch_horizontal = mode
	box.axis_stretch_vertical = mode
	return box
```

## 6. 现有代码的替换点

以下位置来自仓库阅读（main 分支），行号是大约值。

| 位置 | 现状 | 改成 |
|---|---|---|
| `s5_ui_kit.gd` 的 `Kit.paper(fill, edge, radius, border, shadow)` | StyleBoxFlat | 按用途返回 StyleBoxTexture（面板、卡片、HUD）；保留函数签名，逐页替换 |
| `s5_ui_kit.gd` 字体 `variation_embolden = .55` | 合成粗体 | 随包带 Noto Sans SC Medium 和 Bold 字体文件；标题用站酷快乐体 |
| `s5_app.gd:2980` `settings_toggle` | CheckBox，文字写「已开启 / 已关闭」 | CheckButton 加 toggle 图标，名称放左边，说明放在下一行 |
| `s5_app.gd:3006` `open_settings()` | 一个设置一张卡 | 设置行布局，见 `04-screens/main/settings.html` |
| `s6_manage_pages.gd:1061` `settings()` | 同上 | 同上，见 `04-screens/garden/manage-settings.html` |
| `s5_menus.page()` / `open_content_modal` | #fff3db 纯色面板，标题是文字 | panel_paper_stitch，加木牌标题和木质关闭钮，底部用虚线分隔动作栏 |
| `notify` / `show_notice` 的 toast | StyleBoxFlat | panel_toast；失败提示用 #ffe4ce 底色的变体 |
| `s5_tooltip.gd` | StyleBoxFlat | panel_tooltip，加 tooltip_tail_down |
| `s5_pinball_cabinet.gd` 和其他 `draw_*` 场景 | 程序绘制 | 换成底图加精灵，碰撞常量不动，见 `05-asset-specs/prompts/pinball.md` |

## 7. 字体

- 需要的字体文件：
  - Noto Sans SC Regular、Medium、Bold（OFL）
  - ZCOOL KuaiLe Regular（OFL）
- 授权文件放进 `licenses/`，并按项目里的 `素材调用与登记规范.md` 登记。
- 导入设置：
  - 中文正文：Antialiasing 选 Grayscale，Hinting 选 Light。
  - 大标题：可以开 MSDF，缩放时更清晰。
