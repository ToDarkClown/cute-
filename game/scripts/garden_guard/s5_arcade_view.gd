extends Control
## The activity owns all gameplay. This view plays back its numbered effects.
const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const GardenBubbleView = preload("res://scripts/garden_guard/s5_bubble_view.gd")
const GardenBubbleAudio = preload("res://scripts/garden_guard/s5_bubble_audio.gd")
const GardenBubble = Arcade.Deluxe.Bubble
const NoticeStyle = preload("res://scripts/garden_guard/s5_notice_style.gd")
const BubbleFeedback = preload("res://scripts/garden_guard/s5_bubble_feedback.gd")
const Rules = Arcade.Deluxe
const PinballView = preload("res://scripts/garden_guard/s5_pinball_view.gd")
const PinballAudio = preload("res://scripts/garden_guard/s5_pinball_audio.gd")
const BreakoutView = preload("res://scripts/garden_guard/breakout_view.gd")
const BreakoutAudio = preload("res://scripts/garden_guard/breakout_audio.gd")
const MarbleView = preload("res://scripts/garden_guard/s5_marble_view.gd")
const MarbleAudio = preload("res://scripts/garden_guard/s5_marble_audio.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const Craft = preload("res://scripts/garden_guard/s8_craft_frame.gd")
const FooterSkin = preload("res://scripts/garden_guard/arcade_footer_skin.gd")
const SeedView = preload("res://scripts/garden_guard/s5_seed_view.gd")
const SeedAudio = preload("res://scripts/garden_guard/s5_seed_audio.gd")
const INK = Color("563a2c")
const SEED_COLORS = [Color("db594e"), Color("438747")]
const COLORS = [Color("ed9384"), Color("9ac47d"), Color("92bcd5"), Color("caa1d5")]
const FIELDS = {
	"play_bubble": Color("e8eed6"), "play_marble": Color("e1ead6"),
	"play_pea": Color("eef0d2"), "play_ball": Color("f3e6ce"),
	"play_pinball": Color("dcebe2")
}
const TIPS = {
	"play_marble": "左键发射 · X 换珠\n同色三连消 · 收拢连锁",
	"play_pea": "鼠标移动 · 左键换色 · 同色才接得住",
	"play_ball": "鼠标 / A D 移动 · 左键 / Enter 发球",
	"play_pinball": "长按蓄力发球\nA/D 挡板+切灯\nW/↑ 轻晃机台"
}
const ORIGIN = Vector2(240, 330)
const CONTROL_ROW := Vector2(342, 29)
const BUBBLE_CONTROL_ROW := Vector2(352, 34)
const TOOLBAR_RIGHT_WITH_RESIZE_GAP := 438.0
var app: Node
var owner_view: Control
var bound_activity: Dictionary
var status: Label
var title_label: Label
var score_label: Label
var detail: Label
var guide: Label
var bubble_feedback: BubbleFeedback
var action: Button
var seen_event := 0
var effects: Array = []
var bead_positions := {}
var trail: Array[Vector2] = []
var last_trail := Vector2.INF
var styles := {}
var clock := 0.0
var left_held := false
var right_held := false
var sound_after: Dictionary = {}
var pinball_view: PinballView
var pinball_audio: PinballAudio
var garden_bubble_view: GardenBubbleView
var garden_bubble_audio: GardenBubbleAudio
var bubble_swap: Button
var settings_button: Button
var settings_panel: Control
var settings_open := false
var craft_help: Control
var symbol_toggle: Button
var light_toggle: Button
var breakout_view: BreakoutView
var breakout_audio: BreakoutAudio
var marble_view: MarbleView
var marble_audio: MarbleAudio
var marble_swap: Button
var marble_help_button: Button
var marble_help_panel: Control
var marble_help_open := false
var seed_view: SeedView
var seed_audio: SeedAudio
var breakout_keys := {}
var seed_keys := {}
var bubble_keys := {}
var bubble_fire_buffer := 0.0
var bubble_fire_aim := Vector2.ZERO
var marble_fire_buffer := 0.0
var marble_fire_aim := Vector2.ZERO
var field_flipper := -1
var shown_score := 0.0
var charge_input := ""

func setup(controller: Node, parent_view: Control) -> void:
	app = controller
	owner_view = parent_view
	size = Vector2(480, 400)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bound_activity = app.model.state.camp.activity
	var a := bound_activity
	if a.kind == "play_pea":
		setup_seed(a)
		return
	if a.has("bubble"):
		setup_garden_bubble(a)
		return
	if a.kind == "play_marble" and a.has("marble"):
		setup_marble(a)
		return
	if a.kind == "play_ball" and a.has("breakout"):
		breakout_view = BreakoutView.new()
		breakout_view.configure(a, app.ui_theme.default_font, breakout_quote(a),
			{})
		add_child(breakout_view)
		breakout_audio = BreakoutAudio.new()
		breakout_audio.audio = app.audio
		add_child(breakout_audio)
		# 对齐 Demo 布局：左下为动态发球键（开球后隐去显露实时生命/球数仪），系统键与 ? 便签统一上移至顶栏右上。
		action = button("发球", 12, 118, activate, Vector2(347, 34))
		action.add_theme_font_size_override("font_size", 13)
		Craft.dress_button(action, "amber", 10)
		action.tooltip_text = "点击场地、左键或 Enter / 空格发球"
		var b_font: Font = app.ui_theme.default_font
		action.draw.connect(func():
			if action.text == "发球":
				Craft.draw_keycap(action, b_font, Vector2(action.size.x - 32.0, action.size.y * 0.5 - (0.0 if action.is_pressed() else 1.0)), "Space", 8, false))
		craft_help = Craft.make_help_popover(self, b_font, "弹球消砖 · 手账便签",
			"鼠标 / A D 移动挡板\n左键 / Enter / 空格 发球 · P 暂停\n击碎彩砖接取强化，底部木槽实时倒计时！", 468.0, 48.0, 224.0)
		var help := button("", 338, 24, func(): toggle_craft_help(), Vector2(18, 24))
		help.name = "BreakoutHelp"
		help.custom_minimum_size = Vector2(24, 24)
		help.size = Vector2(24, 24)
		Craft.dress_button(help, "ivory", 7)
		help.tooltip_text = "查看操作说明"
		help.accessibility_name = "操作说明"
		help.draw.connect(func():
			var dy := 0.5 if help.is_pressed() else -0.5
			var tw := b_font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var by := help.size.y * 0.5 + dy + (b_font.get_ascent(13) - b_font.get_descent(13)) * 0.48
			help.draw_string(b_font, Vector2((help.size.x - tw) * 0.5, by).round(), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Craft.INK))
		owner_view.add_arcade_toolbar(self, 468, 18, 24,
			[["Pause", "暂停或继续（P）", toggle_breakout_pause]], true, true)
		Craft.dress_compact_toolbar(get_node_or_null("ArcadeToolbar") as HBoxContainer, 468.0, 18.0, Vector2(24, 24), 3.0, "ivory")
		var vol_btn: Button = get_node_or_null("ArcadeToolbar/Volume")
		if vol_btn != null:
			vol_btn.pressed.connect(close_craft_help)
		get_window().focus_exited.connect(func(): clear_breakout_keys(); close_craft_help())
		refresh_hud(a)
		return
	if a.kind == "play_pinball":
		Rules.Pinball.prepare(a)
		a.pinball.charging = false
		a.pinball.charge = 0.0
		shown_score = a.score
		pinball_view = PinballView.new()
		pinball_view.font = app.ui_theme.default_font
		if app.get("art") != null and app.art.has_method("card_portrait"):
			pinball_view.portrait_fn = app.art.card_portrait
		add_child(pinball_view)
		pinball_view.refresh(a, 0.0, app.model.state.settings.reduced_motion)
		pinball_audio = PinballAudio.new()
		pinball_audio.audio = app.audio
		add_child(pinball_audio)
	seen_event = a.event_seq
	for key in ["outer", "field", "banner", "brick", "paddle"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(16 if key == "outer" else 7)
		style.set_border_width_all(2)
		style.border_color = Color("b28d6d")
		styles[key] = style
	title_label = app.label(self, Arcade.NAMES[a.kind], Vector2(17, 8), 19)
	status = app.label(self, "", Vector2(17, 33), 12)
	score_label = app.label(self, "", Vector2(251, 9), 19)
	score_label.size.x = 211
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail = app.label(self, "", Vector2(251, 34), 12)
	detail.size.x = 211
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if a.kind == "play_pinball":
		# 弹珠台的分数、球数、倍率与最高分都做在机台的仪表面板上，不再叠一行文字。
		for node in [title_label, status, score_label, detail]:
			node.visible = false
	var row := BUBBLE_CONTROL_ROW if a.kind == "play_bubble" else CONTROL_ROW
	if a.kind == "play_pinball":
		# 对齐 Demo 布局：系统键 + ? 便签上移至顶栏右上，底栏 100% 留给对称宽大的【左挡板 | 按住弹簧蓄力 | 右挡板】三键触控台！
		var fnt: Font = app.ui_theme.default_font
		var left := button("", 12, 118, func(): pass, Vector2(355, 32))
		left.name = "LeftFlipper"
		left.accessibility_name = "左挡板 A"
		left.tooltip_text = "左挡板（A / ←）"
		left.button_down.connect(func(): left_held = true; tap_flipper(true))
		left.button_up.connect(func(): left_held = false; release_flipper(true))
		Craft.dress_button(left, "ivory", 10)
		left.draw.connect(func():
			var dy := 0.0 if left.is_pressed() else -1.0
			var cy := left.size.y * 0.5 + dy
			var lbl := "左挡板"
			var tw := fnt.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var base_y := cy + (fnt.get_ascent(12) - fnt.get_descent(12)) * 0.48
			left.draw_string(fnt, Vector2((left.size.x - tw - 22.0) * 0.5, base_y).round(), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Craft.INK)
			Craft.draw_keycap(left, fnt, Vector2((left.size.x + tw + 4.0) * 0.5, cy), "A", 9, false))
		action = button("", 138, 170, func(): pass, Vector2(353, 36))
		action.name = "Plunger"
		action.accessibility_name = "按住弹簧蓄力 Space"
		action.tooltip_text = "按住蓄力发球（Space / Enter），松手发射"
		action.button_down.connect(charge_start.bind("button"))
		action.button_up.connect(charge_release.bind("button"))
		Craft.dress_button(action, "amber", 11)
		action.draw.connect(func():
			var dy := 0.5 if action.is_pressed() else -1.0
			var cy := 13.5 + dy
			var lbl := "按住弹簧蓄力"
			var tw := fnt.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var ink_c := Color("6e563a") if action.disabled else Color("422507")
			var base_y := cy + (fnt.get_ascent(12) - fnt.get_descent(12)) * 0.48
			action.draw_string(fnt, Vector2((action.size.x - tw - 40.0) * 0.5, base_y).round(), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_c)
			Craft.draw_keycap(action, fnt, Vector2((action.size.x + tw + 6.0) * 0.5, cy), "Space", 8, false)
			var cur := activity()
			var ch := float(cur.pinball.charge) if not cur.is_empty() and cur.has("pinball") else 0.0
			var track := Rect2(14.0, action.size.y - 9.5 + dy, action.size.x - 28.0, 4.5)
			Craft.draw_grad_round(action, track, 2.2, Color(0.28, 0.15, 0.04, 0.30), Color(0.28, 0.15, 0.04, 0.22), 3)
			if ch > 0.01:
				var fw := maxf(4.0, track.size.x * clampf(ch, 0.0, 1.0))
				Craft.draw_grad_round(action, Rect2(track.position, Vector2(fw, track.size.y)), 2.2, Color("fffbe0"), Color("ffe38a"), 3))
		var right := button("", 316, 118, func(): pass, Vector2(355, 32))
		right.name = "RightFlipper"
		right.accessibility_name = "右挡板 D"
		right.tooltip_text = "右挡板（D / →）"
		right.button_down.connect(func(): right_held = true; tap_flipper(false))
		right.button_up.connect(func(): right_held = false; release_flipper(false))
		Craft.dress_button(right, "ivory", 10)
		right.draw.connect(func():
			var dy := 0.0 if right.is_pressed() else -1.0
			var cy := right.size.y * 0.5 + dy
			var lbl := "右挡板"
			var tw := fnt.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var base_y := cy + (fnt.get_ascent(12) - fnt.get_descent(12)) * 0.48
			right.draw_string(fnt, Vector2((right.size.x - tw - 22.0) * 0.5, base_y).round(), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Craft.INK)
			Craft.draw_keycap(right, fnt, Vector2((right.size.x + tw + 4.0) * 0.5, cy), "D", 9, false))
		craft_help = Craft.make_help_popover(self, fnt, "花园弹珠台 · 手账便签",
			"长按底栏蓄力键 / Space 发球\nA / D 控制左右挡板并切换种灯\nW / ↑ 轻晃机台 · P 暂停", 468.0, 46.0, 224.0)
		var help_btn := button("", 334, 24, func(): toggle_craft_help(), Vector2(14, 24))
		help_btn.name = "PinballHelp"
		help_btn.custom_minimum_size = Vector2(24, 24)
		help_btn.size = Vector2(24, 24)
		Craft.dress_button(help_btn, "ivory", 7)
		help_btn.tooltip_text = "查看操作说明"
		help_btn.accessibility_name = "操作说明"
		help_btn.draw.connect(func():
			var dy := 0.5 if help_btn.is_pressed() else -0.5
			var tw := fnt.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var by := help_btn.size.y * 0.5 + dy + (fnt.get_ascent(13) - fnt.get_descent(13)) * 0.48
			help_btn.draw_string(fnt, Vector2((help_btn.size.x - tw) * 0.5, by).round(), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Craft.INK))
		owner_view.add_arcade_toolbar(self, 468, 14, 24, [["Pause", "暂停或继续（P）", toggle_pause]], true, true)
		Craft.dress_compact_toolbar(get_node_or_null("ArcadeToolbar") as HBoxContainer, 468.0, 14.0, Vector2(24, 24), 3.0, "ivory")
		var vol_btn: Button = get_node_or_null("ArcadeToolbar/Volume")
		if vol_btn != null:
			vol_btn.pressed.connect(close_craft_help)
	elif a.kind == "play_ball":
		action = button("发球 Enter", 12, 113, activate)
	elif a.kind in ["play_bubble", "play_marble"]:
		button("换色 X", 12, 92, swap_color, row)
		button("发射 Enter", 111, 113, activate, row)
	if a.kind != "play_pinball":
		var toolbar_right := 440.0 if a.kind == "play_bubble" else 468.0
		owner_view.add_arcade_toolbar(self, toolbar_right, row.x, row.y, [], true, false)
	get_window().focus_exited.connect(func():
		left_held = false
		right_held = false
		field_flipper = -1
		release_flipper(true)
		release_flipper(false)
		cancel_charge()
		close_craft_help())
	if a.kind == "play_bubble":
		guide = app.label(self, "同色三连可消除\n掉落泡泡得双倍分", Vector2(148, 6), 12)
		guide.name = "BubbleGuide"
		guide.size.x = 150
		guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		guide.add_theme_color_override("font_color", Color("6d5647"))
		bubble_feedback = BubbleFeedback.new()
		bubble_feedback.add_theme_font_size_override("font_size", 14 if app.model.state.settings.large_text else 12)
		add_child(bubble_feedback)
	elif a.kind == "play_pinball":
		setup_guide(Rect2(388, 224, 80, 56))
	else:
		setup_guide(Rect2(148, 5, 173, 47))
	refresh_hud(a)

func setup_marble(a: Dictionary) -> void:
	marble_view = MarbleView.new()
	marble_view.app_ref = app
	marble_view.configure(a, app.ui_theme.default_font, marble_quote(a))
	add_child(marble_view)
	marble_view.exit_cb = func(): owner_view.exit_activity()
	marble_audio = MarbleAudio.new()
	marble_audio.service = app.audio
	add_child(marble_audio)
	# Scheme A 顶栏整条可拖动（放在 ? 与右上表冠控制条之后方，按钮热区优先命中，左右边缘 (2,24)/(478,24) 无遮挡）。
	owner_view.add_window_drag_region(self, Rect2(0, 0, 480, 52), false)
	# 左：无重框蚀刻香槟金题名 + 柔绿关卡副标 + 细金 ? 说明微钮
	var bold_font: Font = preload("res://scripts/garden_guard/s5_ui_kit.gd").font(app.ui_theme.default_font, .45)
	title_label = app.label(self, Arcade.NAMES[a.kind], Vector2(30, 7), 15)
	title_label.size = Vector2(70, 21)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_override("font", bold_font)
	title_label.add_theme_color_override("font_color", Color("f1e4c0"))
	title_label.add_theme_color_override("font_shadow_color", Color(0.03, 0.05, 0.04, 0.85))
	title_label.add_theme_constant_override("shadow_offset_x", 0)
	title_label.add_theme_constant_override("shadow_offset_y", 1)
	marble_help_button = button("", 99, 17, toggle_marble_help, Vector2(9, 17))
	marble_help_button.name = "MarbleHelp"
	marble_help_button.z_index = 35
	marble_help_button.custom_minimum_size = Vector2(17, 17)
	marble_help_button.size = Vector2(17, 17)
	marble_help_button.tooltip_text = "玩法与操作说明"
	marble_help_button.accessibility_name = "操作说明"
	FooterSkin.dress(marble_help_button, "obsidian_help")
	var help_font: Font = bold_font
	marble_help_button.draw.connect(func():
		var q := "?"
		var sz := help_font.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var base_y := marble_help_button.size.y * 0.5 + (help_font.get_ascent(11) - help_font.get_descent(11)) * 0.45
		var off := Vector2(0.0, 1.0 if marble_help_button.is_pressed() else 0.0)
		marble_help_button.draw_string(help_font, Vector2((marble_help_button.size.x - sz.x) * 0.5, base_y) + off, q,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("e6d39f")))
	status = app.label(self, "", Vector2(30, 28), 11)
	status.size = Vector2(124, 15)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.clip_text = true
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.add_theme_color_override("font_color", Color("9eb09a"))
	# 右：无重框鎏金分值 + 金币/最高关副标
	score_label = app.label(self, "", Vector2(298, 6), 16)
	score_label.size = Vector2(64, 22)
	score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_label.add_theme_font_override("font", bold_font)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.add_theme_color_override("font_color", Color("edd18a"))
	score_label.add_theme_color_override("font_shadow_color", Color(0.03, 0.05, 0.04, 0.85))
	score_label.add_theme_constant_override("shadow_offset_x", 0)
	score_label.add_theme_constant_override("shadow_offset_y", 1)
	detail = app.label(self, "", Vector2(298, 27), 11)
	detail.size = Vector2(64, 15)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail.add_theme_color_override("font_color", Color("a8b89f"))
	# 右上：一体式玄岩怀表表冠系统条（暂停 / 最小化 / 音量 / 退出），右缘 466 留空 (478,24) 拖动热区
	owner_view.add_arcade_toolbar(self, 466.0, 14.0, 24.0,
		[["Pause", "暂停或继续（P）", toggle_pause]], true, true)
	var vol_btn: Button = get_node_or_null("ArcadeToolbar/Volume")
	if vol_btn != null:
		vol_btn.pressed.connect(close_marble_help)
	# 底栏左：黑玉镶金双区操作仪（左内置实时 3D 下一颗宝珠的换珠键 + 右深玉雕金发射键）
	var row := Vector2(MarbleView.FOOTER_Y, 30)
	marble_swap = button("换珠 X", 18, 86, swap_color, row)
	marble_swap.name = "MarbleSwap"
	marble_swap.z_index = 20
	marble_swap.add_theme_font_size_override("font_size", 12)
	marble_swap.tooltip_text = "点击或按 X / 右键交换下一颗珠"
	FooterSkin.dress(marble_swap, "obsidian_swap")
	action = button("发射 ↵", 109, 70, activate, row)
	action.z_index = 20
	action.add_theme_font_size_override("font_size", 12)
	action.tooltip_text = "左键 / Enter / 空格发射"
	FooterSkin.dress(action, "obsidian_fire")
	build_marble_help_panel()
	get_window().focus_exited.connect(close_marble_help)
	refresh_hud(a)

func build_marble_help_panel() -> void:
	marble_help_panel = Control.new()
	marble_help_panel.name = "MarbleHelpPopover"
	marble_help_panel.position = Vector2(19, 62)
	marble_help_panel.size = Vector2(226, 78)
	marble_help_panel.z_index = 38
	marble_help_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	marble_help_panel.visible = false
	add_child(marble_help_panel)
	var bg := Panel.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("16241c", 0.96)
	style.border_color = Color("dec484", 0.78)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.shadow_color = Color(0.02, 0.04, 0.03, 0.55)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 3)
	bg.add_theme_stylebox_override("panel", style)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marble_help_panel.add_child(bg)
	var head: Label = app.label(marble_help_panel, "✦ 古园连珠玩法", Vector2(11, 7), 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_color_override("font_color", Color("ebd294"))
	var close_btn: Button = app.button(marble_help_panel, "✕", Rect2(200, 4, 20, 20), close_marble_help)
	close_btn.flat = true
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.add_theme_color_override("font_color", Color("cbb88a"))
	var body: Label = app.label(marble_help_panel, "左键 / Enter 发射，右键 / X 换珠。\n同色三连消除，断口同色自动磁吸连锁！", Vector2(11, 27), 11)
	body.size = Vector2(204, 44)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_color_override("font_color", Color("c9d6c2"))

func toggle_marble_help() -> void:
	marble_help_open = not marble_help_open
	if marble_help_open:
		var volume: Control = get_node_or_null("ArcadeVolumeSettings")
		if volume != null:
			volume.visible = false
	if marble_help_panel != null:
		marble_help_panel.visible = marble_help_open

func close_marble_help() -> void:
	if not marble_help_open:
		return
	marble_help_open = false
	if marble_help_panel != null:
		marble_help_panel.visible = false

func dress_marble_button(control: Button, primary: bool) -> void:
	FooterSkin.dress(control, "primary" if primary else "secondary")

func marble_guide(target: Label, message: String, loud: bool) -> void:
	if target.text == message and target.get_meta("loud", not loud) == loud:
		return
	var key := "marble_notice_v2_loud" if loud else "marble_notice_v2_idle"
	var box: StyleBox = styles.get(key)
	if box == null:
		var flat := StyleBoxFlat.new()
		# Idle stays transparent so the baked emerald-glass reflection & brass frame show cleanly with zero double border!
		flat.bg_color = Color(0.46, 0.14, 0.10, 0.88) if loud else Color(0.0, 0.0, 0.0, 0.0)
		flat.border_color = Color("f2924c") if loud else Color(0.0, 0.0, 0.0, 0.0)
		flat.set_border_width_all(2 if loud else 0)
		flat.set_corner_radius_all(6)
		flat.content_margin_left = 4
		flat.content_margin_right = 4
		flat.content_margin_top = 1
		flat.content_margin_bottom = 1
		styles[key] = flat
		box = flat
	target.add_theme_stylebox_override("normal", box)
	target.add_theme_color_override("font_color", Color("ffefc8") if loud else Color("d6e3c6"))
	target.set_meta("loud", loud)
	target.text = message

func setup_seed(a: Dictionary) -> void:
	seed_view = SeedView.new()
	seed_view.position = Vector2.ZERO
	seed_view.size = Vector2(480, 400)
	# 接种子只有竹篮一个操作主体，不再叠桌宠序列帧。
	seed_view.configure(a, app.ui_theme.default_font, seed_quote(a))
	seed_view.set_best(int(app.model.state.camp.get("arcade_best", {}).get("play_pea", 0)))
	add_child(seed_view)
	seed_audio = SeedAudio.new()
	seed_audio.service = app.audio
	add_child(seed_audio)
	# 底部面板右侧给退出按钮留了凹槽，右缘收齐至 438 避开缩放手柄。
	owner_view.add_arcade_toolbar(self, TOOLBAR_RIGHT_WITH_RESIZE_GAP, 350, 32,
		[["Pause", "暂停或继续（P）", toggle_pause]], true, true)
	get_window().focus_exited.connect(clear_seed_keys)
	refresh_hud(a)

func seed_quote(a: Dictionary) -> int:
	return app.model.camp_goals.Registry.preview(a)

func setup_garden_bubble(a: Dictionary) -> void:
	garden_bubble_view = GardenBubbleView.new()
	garden_bubble_view.configure(a, app.ui_theme.default_font, bubble_quote(a))
	garden_bubble_view.symbols = owner_view.get("bubble_symbols") == true
	garden_bubble_view.light_fx = owner_view.get("bubble_light_fx") == true
	garden_bubble_view.text_scale = 1.15 if app.model.state.settings.large_text else 1.0
	add_child(garden_bubble_view)
	garden_bubble_audio = GardenBubbleAudio.new()
	garden_bubble_audio.service = app.audio
	add_child(garden_bubble_audio)
	# 底部不再有任何按钮栏：暂停、设置与窗口控制统一放在顶栏右侧。
	owner_view.add_arcade_toolbar(self, 470, 9, 26,
		[["Pause", "暂停或继续（P）", toggle_pause],
		["Settings", "小游戏设置（色弱符号 · 轻量特效）", toggle_settings]])
	dress_bubble_toolbar()
	var volume_button: Button = get_node_or_null("ArcadeToolbar/Volume")
	if volume_button != null:
		volume_button.pressed.connect(close_settings)
	var hit: Rect2 = GardenBubbleView.NEXT_HIT
	bubble_swap = button("", hit.position.x, hit.size.x, swap_color, Vector2(hit.position.y, hit.size.y))
	bubble_swap.name = "BubbleNextSwap"
	bubble_swap.flat = true
	bubble_swap.tooltip_text = "交换当前和下一颗泡泡（X）"
	bubble_swap.accessibility_name = "交换泡泡"
	bubble_swap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bubble_swap.mouse_entered.connect(func(): garden_bubble_view.hover_next = true)
	bubble_swap.mouse_exited.connect(func(): garden_bubble_view.hover_next = false)
	build_settings_panel()
	get_window().focus_exited.connect(close_settings)

## 泡泡龙的窗口控制键：浅木底 + 细边，按下时厚度换到上沿。
func dress_bubble_toolbar() -> void:
	var row := get_node_or_null("ArcadeToolbar") as HBoxContainer
	if row == null:
		return
	var count := 0
	for child in row.get_children():
		if not child is Button:
			continue
		count += 1
		child.custom_minimum_size = Vector2(30, 26)
		for kind in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("f8f0dc")
			if kind == "hover":
				style.bg_color = Color("fffaf0")
			elif kind == "pressed":
				style.bg_color = Color("e5d5b4")
			elif kind == "disabled":
				style.bg_color = Color("e8dcc4")
			style.border_color = Color("9a7b52")
			style.set_border_width_all(1)
			style.border_width_bottom = 2 if kind != "pressed" else 1
			style.border_width_top = 1 if kind != "pressed" else 2
			style.set_corner_radius_all(7)
			style.content_margin_left = 4
			style.content_margin_right = 4
			child.add_theme_stylebox_override(kind, style)
	row.add_theme_constant_override("separation", 4)
	if count > 0:
		row.position.x = 470.0 - (30.0 * float(count) + 4.0 * float(count - 1))

## Accessibility and comfort live behind one small gear, never removed.
func build_settings_panel() -> void:
	settings_panel = Control.new()
	settings_panel.name = "BubbleSettings"
	settings_panel.position = Vector2(264, 48)
	settings_panel.size = Vector2(206, 96)
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_panel.visible = false
	add_child(settings_panel)
	var backdrop := Panel.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper_style := Journal.style("panel_paper")
	if paper_style != null:
		backdrop.add_theme_stylebox_override("panel", paper_style)
	else:
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color("fdf3dd")
		paper.border_color = Color("b18650")
		paper.set_border_width_all(2)
		paper.set_corner_radius_all(10)
		paper.shadow_color = Color("3a342b30")
		paper.shadow_size = 6
		paper.shadow_offset = Vector2(0, 3)
		backdrop.add_theme_stylebox_override("panel", paper)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_panel.add_child(backdrop)
	var title: Label = app.label(settings_panel, "小游戏设置", Vector2(12, 5), 12)
	title.add_theme_color_override("font_color", Journal.INK)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	symbol_toggle = settings_toggle("色弱符号", 24, garden_bubble_view.symbols, func(enabled: bool):
		garden_bubble_view.symbols = enabled
		owner_view.bubble_symbols = enabled)
	light_toggle = settings_toggle("轻量特效", 50, garden_bubble_view.light_fx, func(enabled: bool):
		garden_bubble_view.light_fx = enabled
		owner_view.bubble_light_fx = enabled)
	var hint: Label = app.label(settings_panel, "点击场地关闭面板", Vector2(12, 75), 10)
	hint.add_theme_color_override("font_color", Color("8a755d"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

func settings_toggle(title: String, top: float, pressed: bool, handler: Callable) -> Button:
	var control: Button = app.button(settings_panel, "", Rect2(11, top, 184, 24), func(): pass)
	control.focus_mode = Control.FOCUS_NONE
	control.toggle_mode = true
	control.set_meta("label", title)
	control.set_pressed_no_signal(pressed)
	control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	dress_button(control, false, 12)
	paint_toggle(control, pressed)
	control.draw.connect(func():
		var tex := Journal.texture("toggle_on" if control.button_pressed else "toggle_off")
		if tex != null:
			var sz := Vector2(30, 17)
			control.draw_texture_rect(tex, Rect2(Vector2(control.size.x - sz.x - 6.0, (control.size.y - sz.y) * .5), sz), false))
	control.toggled.connect(func(enabled: bool):
		paint_toggle(control, enabled)
		control.queue_redraw()
		handler.call(enabled))
	return control

func paint_toggle(control: Button, on: bool) -> void:
	control.text = str(control.get_meta("label"))
	var fill := Color("e6f0d2") if on else Color("f7ecd6")
	var edge := Color("8fa86a") if on else Color("d3bd97")
	var ink := Color("47602c") if on else Journal.INK
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style: StyleBoxFlat = control.get_theme_stylebox(kind).duplicate()
		style.bg_color = fill.darkened(.06) if kind == "pressed" else fill
		style.border_color = edge
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		style.content_margin_left = 8
		style.content_margin_right = 40
		control.add_theme_stylebox_override(kind, style)
	for kind in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		control.add_theme_color_override(kind, ink)

func toggle_settings() -> void:
	settings_open = not settings_open
	if settings_open:
		var volume: Control = get_node_or_null("ArcadeVolumeSettings")
		if volume != null:
			volume.visible = false
	if settings_panel != null:
		settings_panel.visible = settings_open
	if garden_bubble_view != null and not settings_open:
		garden_bubble_view.hover_next = false

func close_settings() -> void:
	if not settings_open:
		return
	settings_open = false
	if settings_panel != null:
		settings_panel.visible = false

func dress_button(control: Button, primary: bool, font_size: int) -> void:
	# Primary action gets the warm accent; the optional toggles stay quiet.
	control.add_theme_font_size_override("font_size", font_size)
	var fill := Color("f6cb72") if primary else Color("f5e8cf")
	var edge := Color("9d7128") if primary else Color("d3bd97")
	var ink := Color("4e3310") if primary else Color("7d6a56")
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		var shade := fill.lightened(.35)
		if kind == "normal":
			shade = fill
		elif kind == "pressed":
			shade = fill.darkened(.14)
		elif kind == "hover":
			shade = fill.darkened(.05)
		style.bg_color = shade
		style.border_color = edge
		style.set_border_width_all(2 if primary else 1)
		style.set_corner_radius_all(9)
		style.content_margin_left = 6
		style.content_margin_right = 6
		control.add_theme_stylebox_override(kind, style)
	for kind in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		control.add_theme_color_override(kind, ink)

func dress_key(control: Button, primary: bool) -> void:
	FooterSkin.dress(control, "pin_gold" if primary else "pin_ivory")

func toggle_craft_help() -> void:
	if craft_help == null:
		return
	craft_help.visible = not craft_help.visible
	if craft_help.visible:
		craft_help.move_to_front()
		var vol: Control = get_node_or_null("ArcadeVolumeSettings")
		if vol != null:
			vol.visible = false

func close_craft_help() -> void:
	if craft_help != null:
		craft_help.visible = false

func pinball_guide(target: Label, message: String, loud: bool) -> void:
	# 常驻操作说明收进顶栏 ? 手账便签；仅局内即时事件反馈时以暖金胶囊浮现，平时保持右板纯仪表整洁。
	target.visible = loud and not message.is_empty()
	if target.text == message and target.get_meta("loud", not loud) == loud:
		return
	var style := StyleBoxFlat.new()
	if loud:
		style.bg_color = Color("fff3d0", 0.96)
		style.border_color = Color("cc8d28")
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
	else:
		style.bg_color = Color(0, 0, 0, 0)
		style.set_corner_radius_all(0)
		style.set_border_width_all(0)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	target.add_theme_stylebox_override("normal", style)
	target.add_theme_color_override("font_color", Color("5a320a") if loud else Color("6b5038"))
	target.add_theme_constant_override("line_spacing", -1)
	target.add_theme_font_size_override("font_size", 10 if app.model.state.settings.large_text else 9)
	target.set_meta("loud", loud)
	target.text = message

func setup_guide(bounds: Rect2) -> void:
	guide = app.label(self, "", bounds.position, 11)
	guide.name = "ArcadeGuide"
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	guide.size = bounds.size

func button(title: String, x: float, width: float, handler: Callable, row: Vector2 = CONTROL_ROW) -> Button:
	var control: Button = app.button(self, title, Rect2(x, row.x, width, row.y), handler)
	control.add_theme_font_size_override("font_size", 13)
	control.focus_mode = Control.FOCUS_NONE
	return control

func activity() -> Dictionary:
	var current: Dictionary = app.model.state.camp.activity
	return bound_activity if is_same(current, bound_activity) else {}

func activate() -> void:
	var a := activity()
	if a.is_empty():
		return
	if settings_open:
		# The first press only puts the gear away; it never costs a bubble.
		close_settings()
		return
	if breakout_view != null and a.paused:
		toggle_breakout_pause()
		return
	if a.kind in ["play_ball", "play_pinball"]:
		Rules.launch(a)
	else:
		fire(Vector2(a.aim[0], a.aim[1]))

func toggle_pause() -> void:
	var a := activity()
	if a.is_empty() or a.ended or bool(a.get("level_done", false)):
		return
	if breakout_view == null and seed_view == null and garden_bubble_view == null and marble_view == null and pinball_view == null:
		return
	a.paused = not a.paused
	clear_breakout_keys()
	clear_seed_keys()
	if a.paused:
		left_held = false
		right_held = false
		field_flipper = -1
		release_flipper(true)
		release_flipper(false)
		cancel_charge()
		close_settings()
		close_craft_help()

func toggle_breakout_pause() -> void:
	if breakout_view != null:
		toggle_pause()

func fire(p: Vector2) -> void:
	var a := activity()
	if not a.is_empty():
		Rules.input(a, p, true)

func tap_flipper(left: bool, fresh: bool = false) -> void:
	var a := activity()
	if a.is_empty() or a.await_launch or a.paused or a.ended:
		return
	var was_down := (float(a.left_for) <= 0.0) if left else (float(a.right_for) <= 0.0)
	if left:
		a.left_for = .12
	else:
		a.right_for = .12
	if (fresh or was_down) and pinball_view != null and not bool(a.pinball.get("tilted", false)):
		Rules.Pinball.lane_shift(a, not left)
		if pinball_audio != null:
			pinball_audio.mechanical("flipper_up", 1.04 if left else 0.96)

func release_flipper(left: bool) -> void:
	var a := activity()
	if not a.has("pinball"):
		return
	var was_up := (float(a.left_for) > 0.0) if left else (float(a.right_for) > 0.0)
	a["left_for" if left else "right_for"] = 0.0
	if was_up and pinball_audio != null and not a.paused and not a.ended:
		pinball_audio.mechanical("flipper_down", 0.98 if left else 0.92)

func swap_color() -> void:
	var a := activity()
	if not a.is_empty():
		Rules.input(a, Vector2(a.aim[0], a.aim[1]), false, true)

func charge_start(source: String) -> void:
	var a := activity()
	if a.is_empty() or not a.await_launch or a.ready_for > 0 or a.paused or a.ended or not charge_input.is_empty():
		return
	charge_input = source
	a.pinball.charging = true
	a.pinball.charge = 0.0

func charge_release(source: String) -> void:
	if source != charge_input:
		return
	charge_input = ""
	var a := activity()
	if not a.is_empty() and a.has("pinball"):
		a.pinball.charging = false
		if not Rules.launch(a):
			a.pinball.charge = 0.0

func cancel_charge() -> void:
	if charge_input.is_empty():
		return
	charge_input = ""
	var a := activity()
	if not a.is_empty() and a.has("pinball"):
		a.pinball.charging = false
		a.pinball.charge = 0.0

func _gui_input(event: InputEvent) -> void:
	var a := activity()
	if a.is_empty() or app.modal_open:
		return
	if garden_bubble_view != null:
		if not app.small_mode() or not is_visible_in_tree():
			return
		if settings_open:
			# A click on the field dismisses the panel and never fires a bubble.
			if event is InputEventMouseButton and event.pressed:
				close_settings()
			return
		var aim_area := Rect2(14, 52, 452, 316)
		if event is InputEventMouseMotion and aim_area.has_point(event.position):
			GardenBubble.input(a, event.position, false, false)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT and aim_area.has_point(event.position):
				swap_color()
			elif event.button_index == MOUSE_BUTTON_LEFT and GardenBubbleView.FIELD.has_point(event.position):
				if not GardenBubble.can_play(a) and not a.shot.is_empty():
					bubble_fire_buffer = 0.15
					bubble_fire_aim = event.position
				else:
					fire(event.position)
		return
	if breakout_view != null:
		if event is InputEventMouseMotion:
			Rules.input(a, event.position)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
				and Rules.Breakout.FIELD.has_point(event.position):
			fire(event.position)
		return
	if pinball_view != null:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and Rect2(90, 54, 300, 294).has_point(event.position):
				if a.await_launch:
					charge_start("field")
				else:
					field_flipper = 0 if event.position.x < 222.0 else 1
					tap_flipper(field_flipper == 0)
			elif not event.pressed:
				if field_flipper >= 0:
					var was_left := field_flipper == 0
					field_flipper = -1
					if not (left_held if was_left else right_held):
						release_flipper(was_left)
				charge_release("field")
		return
	if event is InputEventMouseMotion:
		Rules.input(a, event.position)
	elif event is InputEventMouseButton and event.pressed:
		if marble_help_open:
			close_marble_help()
			return
		var hit_rect := Rect2(10, 50, 460, 344) if seed_view != null else Rect2(12, 57, 456, 280)
		if hit_rect.has_point(event.position) and not (seed_view != null and event.position.x > 442.0 and event.position.y > 366.0):
			if event.button_index == MOUSE_BUTTON_RIGHT and a.kind in ["play_bubble", "play_marble"]:
				swap_color()
			elif event.button_index == MOUSE_BUTTON_RIGHT and seed_view != null:
				fire(event.position)
			elif event.button_index == MOUSE_BUTTON_LEFT:
				if marble_view != null and not a.shot.is_empty():
					marble_fire_buffer = 0.10
					marble_fire_aim = event.position
				else:
					fire(event.position)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or (event.pressed and owner_view.arcade_volume_has_focus()):
		return
	if breakout_view != null and event.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		if event.pressed and not app.modal_open:
			breakout_keys[event.keycode] = true
		else:
			breakout_keys.erase(event.keycode)
		if not app.modal_open:
			get_viewport().set_input_as_handled()
		return
	if seed_view != null and event.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		if event.pressed and not app.modal_open:
			seed_keys[event.keycode] = true
		else:
			seed_keys.erase(event.keycode)
		if not app.modal_open:
			get_viewport().set_input_as_handled()
		return
	if garden_bubble_view != null and event.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		if event.pressed and not app.modal_open and not settings_open:
			bubble_keys[event.keycode] = true
		else:
			bubble_keys.erase(event.keycode)
		if event.pressed and not event.echo and not app.modal_open and not settings_open:
			var ab := activity()
			if not ab.is_empty():
				var grid = GardenBubble.Grid
				var from := Vector2(ab.aim[0], ab.aim[1])
				var ang: float = Vector2.UP.angle_to(grid.direction(from))
				var left_k: bool = event.keycode in [KEY_A, KEY_LEFT]
				ang = clampf(ang + deg_to_rad(-2.6 if left_k else 2.6), -grid.MAX_AIM, grid.MAX_AIM)
				Rules.input(ab, grid.ORIGIN + Vector2.UP.rotated(ang) * 205.0)
		if not app.modal_open:
			get_viewport().set_input_as_handled()
		return
	if app.modal_open:
		return
	var a := activity()
	if a.is_empty():
		return
	if marble_view != null and marble_help_open and event.pressed and event.keycode == KEY_ESCAPE:
		close_marble_help()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_P and event.pressed and not event.echo and (breakout_view != null or seed_view != null or garden_bubble_view != null or marble_view != null or pinball_view != null):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if seed_view != null and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_X, KEY_ENTER, KEY_Z]:
		if not a.paused and not a.ended:
			Rules.input(a, Vector2(a.pet_x, 300.0), true)
		get_viewport().set_input_as_handled()
		return
	if garden_bubble_view != null and (not app.small_mode() or not is_visible_in_tree()):
		return
	if garden_bubble_view != null and settings_open:
		if event.pressed and event.keycode == KEY_ESCAPE:
			close_settings()
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_Z, KEY_X]:
			get_viewport().set_input_as_handled()
		return
	if garden_bubble_view != null and event.keycode == KEY_SPACE and event.pressed:
		if not event.echo:
			activate()
		get_viewport().set_input_as_handled()
		return
	if pinball_view != null and event.keycode in [KEY_ENTER, KEY_Z, KEY_SPACE]:
		if not event.echo:
			var key := str(event.keycode)
			if event.pressed:
				charge_start(key)
			else:
				charge_release(key)
		get_viewport().set_input_as_handled()
		return
	if pinball_view != null and event.keycode in [KEY_W, KEY_UP] and event.pressed and not event.echo:
		var nx := float(int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
			- int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)))
		Rules.Pinball.nudge(a, Vector2(nx * 0.65, -1.0))
		get_viewport().set_input_as_handled()
		return
	if pinball_view != null and event.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		if not event.echo:
			var left: bool = event.keycode in [KEY_A, KEY_LEFT]
			if event.pressed:
				tap_flipper(left, true)
			elif not (left_held if left else right_held):
				release_flipper(left)
		get_viewport().set_input_as_handled()
		return
	if not event.pressed:
		return
	if (breakout_view != null or marble_view != null) and event.keycode == KEY_SPACE and not event.echo:
		activate()
	elif a.kind != "play_pea" and event.keycode in [KEY_ENTER, KEY_Z] and not event.echo:
		activate()
	elif event.keycode == KEY_X and a.kind in ["play_bubble", "play_marble"] and not event.echo:
		swap_color()
	elif event.keycode in [KEY_LEFT, KEY_RIGHT] and garden_bubble_view != null:
		var grid = GardenBubble.Grid
		var from := Vector2(a.aim[0], a.aim[1])
		var angle: float = Vector2.UP.angle_to(grid.direction(from))
		angle = clampf(angle + deg_to_rad(-3.0 if event.keycode == KEY_LEFT else 3.0), -grid.MAX_AIM, grid.MAX_AIM)
		Rules.input(a, grid.ORIGIN + Vector2.UP.rotated(angle) * 205)
	elif event.keycode in [KEY_LEFT, KEY_RIGHT] and a.kind == "play_marble" and int(a.get("marble_cfg", {}).get("gen", 1)) >= 2:
		var angle := float(a.get("aim_target", a.get("aim_angle", -PI * 0.5))) + deg_to_rad(-5.0 if event.keycode == KEY_LEFT else 5.0)
		Rules.input(a, MarbleView.Rules.launcher(a) + Vector2.from_angle(angle) * 110.0)
	elif event.keycode in [KEY_LEFT, KEY_RIGHT] and a.kind in ["play_bubble", "play_marble"]:
		Rules.input(a, Vector2(a.aim[0] + (-17 if event.keycode == KEY_LEFT else 17), a.aim[1]))
	else:
		return
	get_viewport().set_input_as_handled()

func clear_breakout_keys() -> void:
	breakout_keys.clear()

func clear_seed_keys() -> void:
	seed_keys.clear()

func _physics_process(dt: float) -> void:
	if app.modal_open or not app.small_mode():
		return
	var a := activity()
	if a.is_empty() or a.paused or a.ended:
		return
	if not breakout_keys.is_empty():
		var axis := int(breakout_keys.has(KEY_RIGHT) or breakout_keys.has(KEY_D)) \
			- int(breakout_keys.has(KEY_LEFT) or breakout_keys.has(KEY_A))
		if axis != 0:
			Rules.input(a, Vector2(a.pet_x + axis * dt * 460.0, Rules.Breakout.PADDLE_Y))
	elif seed_view != null and not seed_keys.is_empty():
		var axis := int(seed_keys.has(KEY_RIGHT) or seed_keys.has(KEY_D)) \
			- int(seed_keys.has(KEY_LEFT) or seed_keys.has(KEY_A))
		if axis != 0:
			Rules.input(a, Vector2(a.pet_x + axis * dt * 380.0, 300.0))
	elif garden_bubble_view != null and not settings_open:
		if not bubble_keys.is_empty():
			var axis := int(bubble_keys.has(KEY_RIGHT) or bubble_keys.has(KEY_D)) \
				- int(bubble_keys.has(KEY_LEFT) or bubble_keys.has(KEY_A))
			if axis != 0:
				var grid = GardenBubble.Grid
				var from := Vector2(a.aim[0], a.aim[1])
				var ang: float = Vector2.UP.angle_to(grid.direction(from))
				ang = clampf(ang + float(axis) * dt * deg_to_rad(86.0), -grid.MAX_AIM, grid.MAX_AIM)
				Rules.input(a, grid.ORIGIN + Vector2.UP.rotated(ang) * 205.0)
		if bubble_fire_buffer > 0.0:
			bubble_fire_buffer = maxf(0.0, bubble_fire_buffer - dt)
			if GardenBubble.can_play(a):
				bubble_fire_buffer = 0.0
				fire(bubble_fire_aim)

func _get_tooltip(at_position: Vector2) -> String:
	return breakout_view.describe_tooltip(at_position) if breakout_view != null else ""

func bubble_quote(a: Dictionary) -> int:
	return app.model.camp_goals.Registry.preview(a)

func marble_quote(a: Dictionary) -> int:
	return app.model.camp_goals.Registry.preview(a)

func breakout_quote(a: Dictionary) -> int:
	return app.model.camp_goals.Registry.preview(a)

func _process(dt: float) -> void:
	var a := activity()
	if a.is_empty() or a.get("version") != 4:
		return
	var reduced: bool = app.model.state.settings.reduced_motion
	if seed_view != null:
		seed_audio.set_muted(a.paused or app.modal_open or not app.small_mode()
			or app.minimized_to_tray or not is_visible_in_tree())
		seed_view.frame(a, dt, reduced, seed_quote(a), seed_audio)
		refresh_hud(a)
		return
	if marble_view != null:
		marble_audio.set_muted(a.paused or app.modal_open or not app.small_mode()
			or app.minimized_to_tray or not is_visible_in_tree())
		if marble_fire_buffer > 0.0 and not a.paused and not a.ended and not a.get("level_done", false):
			marble_fire_buffer = maxf(0.0, marble_fire_buffer - dt)
			if a.shot.is_empty() and a.cooldown <= 0.0 and a.ready_for <= 0.0 and a.stage_wait <= 0.0:
				marble_fire_buffer = 0.0
				fire(marble_fire_aim)
		marble_view.frame(a, dt, reduced, marble_quote(a), marble_audio)
		refresh_hud(a)
		return
	if garden_bubble_view != null:
		garden_bubble_audio.set_muted(a.paused or app.modal_open or not app.small_mode() or app.minimized_to_tray or not is_visible_in_tree())
		garden_bubble_view.frame(a, dt, reduced, bubble_quote(a), garden_bubble_audio)
		if bubble_swap != null:
			bubble_swap.disabled = not GardenBubble.can_play(a)
		return
	if breakout_view != null:
		breakout_view.refresh(dt, a, reduced, breakout_quote(a), breakout_audio)
		refresh_hud(a)
		return
	if pinball_view != null:
		if a.paused or app.modal_open:
			field_flipper = -1
			cancel_charge()
		elif app.small_mode() and not a.ended:
			if left_held or field_flipper == 0 or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
				tap_flipper(true)
			if right_held or field_flipper == 1 or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
				tap_flipper(false)
			if bool(a.pinball.charging) and pinball_audio != null:
				var notch := int(floor(float(a.pinball.charge) / 0.12))
				if notch != int(get_meta("plunger_notch", -1)):
					set_meta("plunger_notch", notch)
					if notch > 0:
						pinball_audio.mechanical("plunger_tick", 0.88 + float(notch) * 0.045)
			else:
				set_meta("plunger_notch", -1)
		pinball_audio.update(dt, a.pinball.multiball and not a.ended, a.paused or app.modal_open)
		if not a.paused:
			for event in a.events:
				if event.seq > seen_event:
					seen_event = event.seq
					pinball_view.event(event)
					pinball_audio.event(event)
		shown_score = a.score if reduced else move_toward(shown_score, a.score, dt * maxf(45.0, (a.score - shown_score) * 9))
		if action != null and (bool(a.pinball.charging) or float(a.pinball.charge) > 0.001):
			action.queue_redraw()
		pinball_view.refresh(a, dt, reduced)
		refresh_hud(a)
		return
	if not a.paused:
		clock += dt
		for effect in effects:
			effect.age += dt
		effects = effects.filter(func(effect): return effect.age < effect.lifetime)
		for event in a.events:
			if event.seq <= seen_event:
				continue
			seen_event = event.seq
			play_effect(event, reduced)
		if a.kind == "play_marble":
			var next_positions := {}
			for i in range(a.chain.size()):
				var key: int = a.chain_ids[i]
				var target := Rules.path_point(a.progress - i * 30)
				next_positions[key] = target if reduced else Vector2(bead_positions.get(key, target)).lerp(target, minf(1, dt * 15))
			bead_positions = next_positions
		var moving := Input.get_axis("ui_left", "ui_right")
		if Input.is_physical_key_pressed(KEY_A):
			moving = -1
		elif Input.is_physical_key_pressed(KEY_D):
			moving = 1
		if app.small_mode() and a.kind in ["play_pea", "play_ball"] and moving != 0:
			Rules.input(a, Vector2(a.pet_x + moving * dt * 370, 300))
		var point := Vector2.INF
		if a.has("ball") and not a.await_launch:
			point = Vector2(a.ball[0], a.ball[1])
		elif not a.shot.is_empty():
			point = Vector2(a.shot.x, a.shot.y)
		if reduced or not point.is_finite():
			trail.clear()
			last_trail = Vector2.INF
		elif not last_trail.is_finite() or last_trail.distance_to(point) > 5:
			trail.append(point)
			last_trail = point
			if trail.size() > 9:
				trail.pop_front()
	refresh_hud(a)
	queue_redraw()

func refresh_hud(a: Dictionary) -> void:
	if seed_view != null:
		# 接种子自己画完整 HUD：不再常驻一条操作提示压在场地上。
		if guide != null:
			guide.visible = false
		return
	if marble_view != null:
		var m: Dictionary = a.marble
		var best: int = app.model.camp_goals.Levels.progress(app.model.state.camp, a.kind).best
		var cfg := Rules.Marble.level_config(a)
		var level_num := int(a.get("level", 1))
		var coin_now := int(round(marble_view.shown_coin))
		status.text = "第%d关 · %s" % [level_num, str(cfg.get("name", "小径"))]
		score_label.text = "%d" % a.score
		detail.text = ("+%d币" % coin_now) if coin_now > 0 else ("最高%d关" % best)
		var short_hints := {"plain":"同色三连 · 收拢连锁", "pairs":"先打成对珠 · 借力消除", "screen":"穿隙打内圈 · 把握节奏", "tide":"急流加速 · 稳守前排" if fmod(float(m.clock),7.0)>4.5 else "缓流窗口 · 蓄势清链", "frost":"击中冰纹珠可冻链", "bomb":"击爆栗纹珠清扫弯道", "relay":"三段接力 · 提前蓄势", "retro":"击中回溯珠可退链", "palette":"右键 / X 换色连消", "mix":"三机关轮换 · 巧用连锁"}
		var whisper: String = short_hints.get(str(cfg.get("challenge", "plain")), "同色三连 · 收拢连锁")
		var loud: bool = a.feedback_for > 0.0 and not a.feedback.is_empty()
		if a.get("level_done", false):
			whisper = "第 %d 关珠链已清空" % level_num
		elif a.ended:
			whisper = "本关失守 · 可重试"
		elif a.stage_wait > 0.0:
			whisper = "波次清空 · 准备迎战下一波"
		elif loud:
			whisper = a.feedback
		elif float(m.danger) > 0.80:
			whisper = "危险！珠链已贴近石口"
		marble_view.hud_whisper = whisper
		marble_view.hud_whisper_loud = loud or (float(m.danger) > 0.80 and not a.ended)
		var busy: bool = bool(a.paused) or bool(a.ended) or bool(a.get("level_done", false))
		action.disabled = busy or not a.shot.is_empty() or a.cooldown > 0.0
		if marble_swap != null:
			marble_swap.disabled = busy
		return
	if breakout_view != null:
		# The cabinet owns the whole HUD; when balls are live, hide serve button to reveal the live Hearts+Balls vital pod!
		if guide != null:
			guide.visible = false
		if action != null:
			var holding: bool = a.breakout.balls.any(func(ball): return ball.hold > 0.0)
			var ready: bool = not a.ended and a.ready_for <= 0 and a.stage_wait <= 0 \
				and a.breakout.serve_in <= 0 and (a.await_launch or holding)
			action.disabled = not (ready or a.paused) or a.ended
			action.visible = (ready or a.paused) and not a.ended
			var next_lbl := "继续" if a.paused else "发球"
			if action.get_meta("btn_lbl", "") != next_lbl:
				action.set_meta("btn_lbl", next_lbl)
				action.text = next_lbl
				action.alignment = HORIZONTAL_ALIGNMENT_LEFT if next_lbl == "发球" else HORIZONTAL_ALIGNMENT_CENTER
				for st in ["normal", "hover", "pressed"]:
					var sb := action.get_theme_stylebox(st)
					if sb is StyleBoxFlat:
						var cp := sb.duplicate() as StyleBoxFlat
						cp.content_margin_left = 20 if next_lbl == "发球" else 6
						action.add_theme_stylebox_override(st, cp)
		return
	var tier: Array = Arcade.GOALS[a.kind]
	var best: int = app.model.state.camp.get("arcade_best", {}).get(a.kind, 0)
	if pinball_view != null:
		pinball_view.best = best
		pinball_view.projected_coins = app.model.camp_goals.Registry.preview(a)
		pinball_view.text_scale = 1.15 if app.model.state.settings.large_text else 1.0
		status.text = "余 %d 球     ×%d" % [a.lives, a.multiplier]
		score_label.text = "%d 分" % roundi(shown_score)
		detail.text = "最高 %d" % best
		var message: String = TIPS[a.kind]
		if a.ended:
			message = "本局结束"
		elif a.pinball.charging:
			message = "对准绿刻度\n松手可获\n精准奖励"
		elif a.feedback_for > 0 and not a.feedback.is_empty():
			message = a.feedback
		elif a.ready_for > 0:
			message = "准备发球"
		pinball_guide(guide, message, a.feedback_for > 0 and not a.feedback.is_empty() and not a.ended)
		action.disabled = not a.await_launch or a.ready_for > 0 or a.paused or a.ended
		return
	status.text = "第%d关" % a.stage
	if a.kind in ["play_ball", "play_pinball"]:
		status.text += "   ♥ %d" % a.lives
	score_label.text = "%d 分" % a.score
	detail.text = "最高 %d   目标 %d / %d" % [best, tier[0], tier[1]]
	if bubble_feedback != null:
		bubble_feedback.show_feedback(a.feedback, a.feedback_for, app.model.state.settings.reduced_motion)
		guide.visible = not bubble_feedback.visible
	else:
		var has_feedback: bool = a.feedback_for > 0 and not a.feedback.is_empty()
		var tip: String = "鼠标 / A D 移动\n左键 / Enter 发球" if a.kind == "play_ball" else TIPS[a.kind]
		NoticeStyle.arcade_guide(guide, a.kind, a.feedback if has_feedback else tip, has_feedback)
	if action != null:
		action.disabled = not a.await_launch or a.ready_for > 0 or a.paused or a.ended

func play_effect(event: Dictionary, reduced: bool) -> void:
	var lifetime := .42
	match event.kind:
		"score", "stage", "clear", "finish", "jackpot": lifetime = 1.0
		"fall": lifetime = .9
		"chain": lifetime = .42 + .15 * mini(4, event.value - 1)
		"descend": lifetime = .27
		"launch", "hurt": trail.clear()
	var sound: String = {
		"pop": "aid_pop", "chain": "spore_pop", "fall": "root_rustle",
		"clear": "wish_complete", "bumper": "bell_chime", "brick": "pod_snap",
		"catch": "s5_pet_play", "power": "wish_complete", "jackpot": "wish_complete",
		"launch": "order", "shoot": "click", "hurt": "dig_soft",
		"paddle": "pod_snap", "swap": "click", "target": "heal_blossom",
		"flipper": "pod_snap", "bounce": "click", "shield": "aid_pop",
		"finish": "wish_complete", "miss": "dig_soft"
	}.get(event.kind, "")
	if not sound.is_empty() and clock >= sound_after.get(sound, 0.0):
		sound_after[sound] = clock + .09
		app.audio.sound(sound)
	if reduced and event.kind not in ["score", "stage", "clear", "finish"]:
		return
	var effect := event.duplicate()
	effect.age = 0.0
	effect.lifetime = lifetime
	effects.append(effect)
	if effects.size() > 54:
		effects.pop_front()

func box(key: String, rect: Rect2, fill: Color) -> void:
	var style: StyleBoxFlat = styles[key]
	style.bg_color = fill
	draw_style_box(style, rect)

func copy(text: String, at: Vector2, font_size: int, ink: Color = INK) -> void:
	draw_string(app.ui_theme.default_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)

func centered(text: String, at: Vector2, font_size: int, ink: Color = INK) -> void:
	var width: float = app.ui_theme.default_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	copy(text, at - Vector2(width * .5, 0), font_size, ink)

func orb(p: Vector2, color: int, radius: float = 15, alpha: float = 1.0, stretch: float = 1.0) -> void:
	var tint: Color = COLORS[color]
	draw_set_transform(p, 0.0, Vector2(1.0, stretch))
	draw_circle(Vector2(0, 2), radius, Color(INK, .16 * alpha), true, -1, true)
	draw_circle(Vector2.ZERO, radius, Color(tint, alpha), true, -1, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color(INK, alpha), 1.4, true)
	draw_arc(Vector2.ZERO, radius - 3.3, 3.45, 5.35, 12, Color(1, 1, 1, .62 * alpha), 2, true)
	centered(str(color + 1), Vector2(0, 4), maxi(8, roundi(radius * .79)), Color(INK, alpha))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if app == null or breakout_view != null or garden_bubble_view != null or marble_view != null or seed_view != null:
		return
	var a := activity()
	if a.is_empty() or a.get("version") != 4:
		return
	box("outer", Rect2(2, 2, 476, 396), Color("fff3db"))
	if pinball_view != null:
		return
	box("field", Rect2(12, 55, 456, 284), FIELDS[a.kind])
	draw_field_trim(a.kind)
	draw_foliage()
	for i in range(trail.size()):
		var p := trail[i]
		draw_circle(p, 1.5 + i * .48, Color(.98, .98, .83, float(i + 1) / 24), true, -1, true)
	match a.kind:
		"play_bubble": draw_bubble_board(a)
		"play_marble": draw_marble_board(a)
		"play_ball": draw_brick_board(a)
	if a.kind in ["play_bubble", "play_marble"]:
		draw_shooter(a)
	for effect in effects:
		draw_effect(effect)
	if a.ended:
		banner("本局结束", "%d 分" % a.score)
	elif a.ready_for > 0:
		banner("准备好了吗", str(ceili(a.ready_for)))
	elif a.stage_wait > 0:
		banner("好极了！", "下一关即将开始")
	elif a.await_launch:
		banner("准备发球", "点击场地或按 Enter")

func draw_foliage() -> void:
	for i in range(18):
		var x := 21.0 + i * 26.0
		var y := 58.0 + 4.0 * sin(i * 1.9)
		draw_line(Vector2(x, y), Vector2(x + 11, y + 6), Color("a4aa7b"), 2, true)
		draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + 9, y - 4), Vector2(x + 12, y + 1), Vector2(x + 6, y + 5)]), Color("b6bf8d"))

func draw_field_trim(kind: String) -> void:
	var field: Color = FIELDS[kind]
	var pale := field.lightened(.27)
	var dark := field.darkened(.10)
	for row in range(5):
		for column in range(10):
			var p := Vector2(36 + column * 45 + (row % 2) * 8, 90 + row * 48)
			draw_circle(p, 1.5, dark, true, -1, true)
			draw_circle(p + Vector2(9, 11), 1, pale, true, -1, true)
	draw_line(Vector2(22, 333), Vector2(458, 333), pale, 2, true)
	if kind == "play_ball":
		for x in [25.0, 455.0]:
			draw_line(Vector2(x, 72), Vector2(x, 286), Color("d7ba8c"), 3, true)
			for y in [83.0, 181.0, 281.0]:
				draw_circle(Vector2(x, y), 3.2, Color("ad865e"), true, -1, true)

func draw_bubble_board(a: Dictionary) -> void:
	var descend := 0.0
	for effect in effects:
		if effect.kind == "descend":
			descend = 1.0 - smoothstep(0.0, effect.lifetime, effect.age)
	draw_dashed_line(Vector2(22, 286), Vector2(458, 286), Color("a76555"), 1.5, 6)
	copy("警戒线", Vector2(24, 306), 11)
	for b in a.grid:
		var even := -18.0 if b.row % 2 == 1 else 18.0
		orb(Rules.bubble_position(b) + (Vector2(even, -31) if b.row > 0 else Vector2(0, -22)) * descend, b.color)
	for i in range(4):
		draw_circle(Vector2(388 + i * 17, 307), 5, Color("c47c69") if i < a.misses else Color("e3cbae"), true, -1, true)
	copy("下压", Vector2(354, 311), 11)

func draw_marble_board(a: Dictionary) -> void:
	var path := PackedVector2Array(Rules.PATH)
	draw_polyline(path, Color("ab9f76"), 35, true)
	draw_polyline(path, Color("d8c693"), 30, true)
	draw_polyline(path, Color("eedbad"), 19, true)
	var finish: Vector2 = Rules.PATH[-1]
	draw_circle(finish, 20, Color("79564a"), true, -1, true)
	draw_circle(finish, 15, Color("41362f"), true, -1, true)
	draw_arc(finish, 21, 0, TAU, 32, Color("b58761"), 2, true)
	for i in range(a.chain.size() - 1, -1, -1):
		orb(bead_positions.get(a.chain_ids[i], Rules.path_point(a.progress - i * 30)), a.chain[i], 14)

func draw_shooter(a: Dictionary) -> void:
	if a.shot.is_empty() and not a.ended and not a.paused:
		var direction := (Vector2(a.aim[0], a.aim[1]) - ORIGIN).normalized()
		if direction.y > -.15:
			direction = Vector2(direction.x, -.15).normalized()
		var p := ORIGIN
		for i in range(48):
			p += direction * 7
			if p.x < 23 or p.x > 457:
				p.x = clampf(p.x, 23, 457)
				direction.x = -direction.x
			if p.y < (84 if a.kind == "play_bubble" else 58):
				break
			var hit := false
			if a.kind == "play_bubble":
				hit = a.grid.any(func(b): return Rules.bubble_position(b).distance_to(p) < 33)
			else:
				for index in range(a.chain.size()):
					if Rules.path_point(a.progress - index * 30).distance_to(p) < 29:
						hit = true
						break
			draw_circle(p, 3 if hit else 1.5, Color("76836b"))
			if hit:
				break
	var recoil := maxf(0.0, a.cooldown - .1) * 48
	draw_arc(ORIGIN + Vector2(0, recoil), 19, PI, TAU, 24, Color("ab795b"), 5, true)
	orb(ORIGIN + Vector2(0, recoil), a.color, 12)
	orb(Vector2(293, 328), a.next, 10)
	copy("下一颗", Vector2(309, 332), 11)
	if not a.shot.is_empty():
		orb(Vector2(a.shot.x, a.shot.y), a.shot.color, 14)

func draw_brick_board(a: Dictionary) -> void:
	for b in a.bricks:
		if b.hp <= 0:
			continue
		var p := Vector2(b.x, b.y)
		var tint: Color = COLORS[b.color]
		box("brick", Rect2(p, Vector2(54, 19)), tint.lerp(Color("fff1d5"), .19))
		draw_line(p + Vector2(8, 5), p + Vector2(43, 5), Color(tint.lightened(.45)), 2, true)
		if b.max_hp > 1:
			for i in range(b.hp):
				draw_circle(p + Vector2(22 + i * 6, 12), 2, INK)
	for item in a.powerups:
		var p := Vector2(item.x, item.y)
		orb(p, item.kind + 1, 11)
		centered(["宽", "慢", "盾"][item.kind], p + Vector2(0, 20), 10)
	var half := 57 if a.wide_for > 0 else 47 if a.easy else 37
	box("paddle", Rect2(a.pet_x - half, 306, half * 2, 12), Color("92ad72"))
	draw_line(Vector2(a.pet_x - half + 8, 309), Vector2(a.pet_x + half - 8, 309), Color("cad9a4"), 2, true)
	if a.shield > 0:
		draw_line(Vector2(22, 329), Vector2(458, 329), Color("81aaad"), 3, true)
	steel(Vector2(a.pet_x, 296) if a.await_launch else Vector2(a.ball[0], a.ball[1]))

func steel(p: Vector2) -> void:
	draw_circle(p + Vector2(2, 2), 8, Color("#4d433751"), true, -1, true)
	draw_circle(p, 8, Color("ddebe6"), true, -1, true)
	draw_arc(p, 8, 0, TAU, 24, Color("66544b"), 1.5, true)
	draw_circle(p - Vector2(2, 2), 2.4, Color("fff8e1"), true, -1, true)

func banner(title: String, sub: String) -> void:
	box("banner", Rect2(118, 154, 244, 70), Color("fff7df"))
	centered(title, Vector2(240, 180), 20)
	centered(sub, Vector2(240, 207), 13, Color("6d6148"))

func draw_effect(e: Dictionary) -> void:
	var p := Vector2(e.x, e.y)
	var age: float = e.age
	var t := clampf(age / e.lifetime, 0, 1)
	var tint: Color = COLORS[e.color]
	match e.kind:
		"pop", "chain":
			var delay := .15 * mini(4, int(e.value) - 1) if e.kind == "chain" else 0.0
			for b in e.balls:
				var bp := Vector2(b.x, b.y)
				var fade := clampf((age - delay) / .35, 0, 1)
				# Adapted scale and fade timing from Civax's MIT Bubble Shooter.
				orb(bp, b.color, 14 * lerpf(1, 1.5, 1 - pow(1 - fade, 3)), 1 - fade)
				sparks(bp, COLORS[b.color], fade, 6)
		"fall":
			for i in range(e.balls.size()):
				var b: Dictionary = e.balls[i]
				var fall := maxf(0.0, age - .09 - fmod(i * .03, .15))
				var q := Vector2(b.x + (i % 3 - 1) * 28 * fall, b.y + 315 * fall * fall)
				if q.y < 330:
					orb(q, b.color, 14, 1 - smoothstep(.48, .8, fall), 1 + minf(.18, fall * .35))
		"score":
			var q := Vector2(clampf(p.x, 41, 445), clampf(p.y - (1 - pow(1 - t, 2)) * 34, 78, 322))
			var alpha := 1 - smoothstep(.45, 1.0, t)
			var points := "%+d" % e.value
			centered(points, q + Vector2(0, 1), 16, Color(INK, alpha))
			centered(points, q, 16, Color(Color("ffd8ce") if e.value < 0 else Color("fff3b8"), alpha))
		"clear", "jackpot":
			for i in range(10):
				sparks(p + Vector2.from_angle(TAU * i / 10.0) * 52, COLORS[i % 4], t, 4)
		"brick", "bumper", "target", "catch", "power", "shield", "launch", "attach", "bounce", "paddle", "flipper", "hurt", "miss":
			if e.kind == "hurt" or e.kind == "miss":
				tint = Color("ce7b67")
			var radius := lerpf(6, 26, t)
			draw_arc(p, radius, 0, TAU, 24, Color(tint, (1 - t) * .85), 2, true)
			sparks(p, tint, t, 6 if e.kind in ["brick", "catch", "power", "bumper"] else 3)

func sparks(p: Vector2, tint: Color, t: float, count: int) -> void:
	for i in range(count):
		var direction := Vector2.from_angle(TAU * i / count + .36)
		var q := p + direction * (9 + 26 * t) + Vector2(0, 6 * t * t)
		if Rect2(18, 60, 444, 272).has_point(q):
			draw_line(q, q + direction * (6 * (1 - t)), Color(tint, 1 - t), 2, true)
