extends RefCounted
const M13Id = preload("res://scripts/garden_guard/m13_identity.gd")
## S6 桌宠菜单（陪伴 / 打字共用）
##
## 设计边界：
## - 只做入口编排与表现，不碰经济、存档、角色行为与窗口底层。
## - 两种模式共用同一套纸面、按钮、图标与分组，各自维护入口配置。
## - 主菜单按内容定高，不放滚动条；二级面板才允许滚动。
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const FunShop18 = preload("res://scripts/garden_guard/m18_fun_shop.gd")
const AbstractSkins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const ShaderFinishes18 = preload("res://scripts/garden_guard/m18_shader_finishes.gd")
const TypingActors = preload("res://scripts/garden_guard/s6_typing_actors.gd")
const TYPING_PORTRAITS := {
	"claude": Rect2(3, 22, 122, 84),
	"fog": Rect2(2, 22, 125, 91),
	"deepseek": Rect2(19, 15, 89, 97),
}

const PET_WIDTH := 340
const TYPING_WIDTH := 336
const COMPANION_WIDTH := 368
const COSMETIC_WIDTH := 392
const FURNITURE_WIDTH := 344
const SETTINGS_WIDTH := 344

const CARD_BG := Color("fbf3e2")
const CARD_HOVER := Color("fffaf1")
const CARD_PRESS := Color("f0e2c6")
const CARD_EDGE := Color("e6d5b8")
const CARD_EDGE_HOVER := Color("cdb692")
const DANGER_BG := Color("faece6")
const DANGER_HOVER := Color("fff3ee")
const DANGER_PRESS := Color("f1d8ce")
const DANGER_EDGE := Color("e4bfb2")
const DANGER_INK := Color("8f3b28")
const CHIP_BG := Color("edf2df")
const CHIP_EDGE := Color("b6c79a")
const DISABLED_BG := Color("f1ece1")

var app: Node
var body: VBoxContainer

func _init(controller: Node) -> void:
	app = controller

# ------------------------------------------------------------------ 入口

func show_pet() -> void:
	var actor: String = app.model.state.camp.selected_companion_id
	body = app.open_compact_menu(PET_WIDTH, 372, false, true)
	body.add_theme_constant_override("separation", 0)
	_header(body, actor, _actor_name(actor), _pet_status())
	_gap(body, 10)
	var quick := _hbox(body, 6)
	_tile(quick, "color/paw", "摸摸", _care.bind("pet"))
	_tile(quick, "color/bowl", "喂食", _care.bind("feed"))
	var pet = app.desktop_view.pet_life
	var napping: bool = is_instance_valid(pet) and pet.desk_napping()
	var resting: bool = bool(app.model.state.camp.sleep) or _pet_mode() == "rest" or napping
	_tile(quick, "color/moon", "唤醒" if resting else "休息", _care.bind("desk_wake" if napping else "sleep"))
	_gap(body, 12)
	_section(body, "个性化")
	var personal := _hbox(body, 6)
	_tile(personal, "color/swap", "更换伙伴", companions)
	_tile(personal, "color/shirt", "更换装扮", func() -> void: cosmetics(""))
	_tile(personal, "color/chair", "桌面家具", furniture)
	_gap(body, 12)
	_section(body, "桌宠")
	var grid := _grid(body, 2, 6)
	_row(grid, "color/settings", "桌宠设置", settings)
	_row(grid, "color/keyboard", "切换打字模式", func() -> void: app.switch_mode("typing"))
	_row(grid, "color/house", "返回游戏", func() -> void: app.switch_mode("main"))
	_row(grid, "color/eye", "隐藏桌宠", app.hide_desktop)
	_gap(body, 6)
	_danger_row(body, "color/exit", "退出游戏", app.quit_game, "保存进度并退出游戏")
	app.fit_compact_menu(body)

func show_typing() -> void:
	body = app.open_compact_menu(TYPING_WIDTH, 310, false, true)
	body.add_theme_constant_override("separation", 0)
	var current := _typing_actor()
	_header(body, current, _actor_name(current), _typing_status())
	_gap(body, 10)
	app.build_window_size_control(body, "typing", 13, true)
	_gap(body, 8)
	_toggle_row(body, "静音", bool(app.model.state.settings.get("typing_mute", false)), _set_mute)
	_gap(body, 6)
	if _typing_choices().size() >= 2:
		_row(body, "color/swap", "更换伙伴", typing_companions)
		_gap(body, 6)
	var grid := _grid(body, 2, 6)
	_row(grid, "color/settings", "桌宠设置", settings)
	_row(grid, "color/paw", "切换陪伴模式", func() -> void: app.switch_mode("pet"))
	_row(grid, "color/house", "返回游戏", func() -> void: app.switch_mode("main"))
	_row(grid, "color/eye", "隐藏桌宠", app.hide_desktop)
	_gap(body, 6)
	_danger_row(body, "color/exit", "退出游戏", app.quit_game, "保存进度并退出游戏")
	app.fit_compact_menu(body)

func _typing_actor() -> String:
	var view: Control = app.desktop_view.typing_view
	return view.actor_id if is_instance_valid(view) and not view.actor_id.is_empty() else TypingActors.DEFAULT

func _typing_choices() -> Array[String]:
	var choices: Array[String] = []
	for id: String in TypingActors.roster:
		if TypingActors.available(app.art, TypingActors.spec(id)):
			choices.append(id)
	return choices

func typing_companions() -> void:
	var choices := _typing_choices()
	body = app.open_compact_menu(TYPING_WIDTH, 192, false, true)
	_back_header(body, "更换伙伴", show_typing)
	var grid := _grid(body, maxi(1, choices.size()), 10)
	var current := _typing_actor()
	for actor in choices:
		_companion_card(grid, actor, actor == current, true)
	app.fit_compact_menu(body)

func companions() -> void:
	body = app.open_compact_menu(COMPANION_WIDTH, 300, false, true)
	body.add_theme_constant_override("separation", 0)
	_back_header(body, "更换伙伴", show_pet_for_mode())
	_gap(body, 10)
	var current: String = app.model.state.camp.selected_companion_id
	var grid := _grid(body, 4, 8)
	for actor in app.model.guardian_ids_by_food():
		if actor not in app.model.s5.companions:
			continue
		_companion_card(grid, actor, actor == current)
	app.fit_compact_menu(body)

func cosmetics(slot: String) -> void:
	if slot.is_empty():
		slot = "skin"
	body = app.open_compact_menu(COSMETIC_WIDTH, 430, true, true)
	body.set_meta("pet_wardrobe", true)
	body.add_theme_constant_override("separation", 0)
	var actor: String = app.model.state.camp.selected_companion_id
	_back_header(body, _actor_name(actor) + " · 装扮", show_pet_for_mode())
	_gap(body, 8)
	var tabs := _hbox(body, 6)
	for entry in [["skin", "皮肤"], ["head", "头饰"], ["color", "涂装" if FunShop18.active() else "配色"], ["aura", "光效"]]:
		_tab(tabs, entry[1], slot == entry[0], func() -> void: cosmetics(entry[0]))
	if FunShop18.active():
		_gap(body, 4)
		var tabs2 := _hbox(body, 6)
		for entry in [["companion_fx", "随从"], ["wing_fx", "翅膀"], ["weather_fx", "飘落"], ["overhead_fx", "头顶"], ["backdrop_fx", "背板"]]:
			_tab(tabs2, entry[1], slot == entry[0], func() -> void: cosmetics(entry[0]))
	_gap(body, 8)
	var items := _cosmetic_items(actor, slot)
	if items.is_empty():
		_empty(body, "这一类还没有适合它的装扮")
	else:
		var grid := _grid(body, 3, 8)
		for item in items:
			_cosmetic_card(grid, actor, item)
	_gap(body, 12)
	app.fit_compact_menu(body, true)

func furniture() -> void:
	var pet = app.desktop_view.pet_life
	if not is_instance_valid(pet):
		return
	body = app.open_compact_menu(FURNITURE_WIDTH, 360, true, true)
	body.add_theme_constant_override("separation", 0)
	_back_header(body, "桌面家具", show_pet_for_mode())
	_gap(body, 8)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	body.add_child(list)
	for id in ["cushion", "bowl", "plant", "bell_ball", "music_box", "bed", "basket", "tea", "chair"]:
		if id in app.desk_furniture.USE or id in pet.life.furniture:
			_furniture_row(list, pet, id)
	_gap(body, 12)
	app.fit_compact_menu(body, true)

func settings() -> void:
	var pet = app.desktop_view.pet_life
	body = app.open_compact_menu(SETTINGS_WIDTH, 612 if app.typing_mode() else 565, true, true)
	body.add_theme_constant_override("separation", 0)
	_back_header(body, "桌宠设置", show_pet_for_mode())
	_gap(body, 8)
	var size_mode := "typing" if app.typing_mode() else "pet"
	app.build_window_size_control(body, size_mode, 14, true)
	var reset := Button.new()
	reset.text = "恢复默认大小"
	reset.alignment = HORIZONTAL_ALIGNMENT_LEFT
	reset.focus_mode = Control.FOCUS_NONE
	reset.custom_minimum_size = Vector2(0, 26)
	reset.add_theme_font_size_override("font_size", 11 + (2 if app.model.state.settings.large_text else 0))
	_style(reset, Color.TRANSPARENT, Color("f3e6cd"), Color("ead8b8"), Color.TRANSPARENT, 8)
	reset.pressed.connect(func() -> void:
		app.reset_window_size(size_mode)
		settings())
	var shortcuts := _hbox(body, 6)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shortcuts.add_child(reset)
	var shortcut := _segment(shortcuts, "查看计时" if app.desktop_view.focus_session.active() else "专注计时", app.desktop_view.focus_session.active(), focus_panel)
	shortcut.name = "FocusOpen"
	shortcut.custom_minimum_size.y = 26
	_gap(body, 8)
	var settings: Dictionary = app.model.state.settings
	var lock_key := size_mode + "_locked"
	_toggle_row(body, "锁定位置", bool(settings.get(lock_key, false)), func(on: bool) -> void:
		settings[lock_key] = on
		if is_instance_valid(pet):
			pet.interrupt()
		app.commit("", "")
		settings())
	if app.boss_key.ready:
		_toggle_row(body, "全屏时自动隐藏", bool(settings.get("pet_fullscreen_hide", false)), func(on: bool) -> void:
			settings.pet_fullscreen_hide = on
			app.commit("", "")
			settings())
	_toggle_row(body, "闲时省电", bool(settings.get("pet_low_power", true)), func(on: bool) -> void:
		settings.pet_low_power = on
		app.commit("", "")
		settings())
	_toggle_row(body, "始终置顶", bool(settings.topmost), func(on: bool) -> void:
		settings.topmost = on
		app.apply_mode()
		app.commit("", "")
		settings())
	var caption := _label(body, "", 13, Kit.INK)
	var volume := HSlider.new()
	volume.name = "PetVolumeSlider"
	volume.theme_type_variation = "CompanionMenuSlider"
	volume.custom_minimum_size.y = 26
	body.add_child(volume)
	app.bind_volume_slider(volume, caption, size_mode, "打字模式音量" if app.typing_mode() else "桌宠音量")
	Kit.Journal.dress_slider(volume)
	var mute_key := "typing_mute" if app.typing_mode() else "pet_mute"
	_toggle_row(body, "静音", bool(settings.get(mute_key, not app.typing_mode())), func(on: bool) -> void:
		app.set_audio_mute(mute_key, on)
		settings())
	_toggle_row(body, "减少动作", bool(settings.reduced_motion), func(on: bool) -> void:
		settings.reduced_motion = on
		app.commit("", "")
		app.desktop_view.refresh()
		settings())
	if app.typing_mode():
		_toggle_row(body, "键位反馈", bool(settings.typing_key_feedback), func(on: bool) -> void:
			app.set_typing_key_feedback(on)
			settings())
		_gap(body, 8)
		var feedback_row := _hbox(body, 5)
		feedback_row.name = "TypingFeedbackLevel"
		var caption_level := _label(feedback_row, "反馈程度", 12, Kit.INK)
		caption_level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for choice in [["simple", "简洁", "保留按键和鼠标动作，收起按键气泡和额外动作。"],
				["standard", "标准", "保留完整的打字节奏、快捷动作和待机伸展。"],
				["rich", "丰富", "敲键、点击或滚轮时会轻闪提示（不需要额外系统权限）。"]]:
			var id: String = choice[0]
			var selected: bool = settings.get("typing_feedback_level", "standard") == id
			var button := _segment(feedback_row, choice[1], selected, func() -> void:
				if app.set_typing_feedback_level(id):
					settings())
			button.name = "Feedback_" + id
			button.tooltip_text = choice[2]
			button.accessibility_name = choice[1] + ("，已选" if selected else "")
		_gap(body, 8)
		var desk_row := _hbox(body, 5)
		desk_row.name = "TypingDeskTheme"
		var caption_desk := _label(desk_row, "桌面主题", 12, Kit.INK)
		caption_desk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for finish in [["wood", "原木萝卜"], ["cloud", "浅蓝云端"], ["sport", "橙灰运动"]]:
			var theme_id: String = finish[0]
			var chosen: bool = settings.get("typing_desk_theme", "wood") == theme_id
			var option := _segment(desk_row, finish[1], chosen, func() -> void:
				if app.set_typing_desk_theme(theme_id):
					settings())
			option.name = "Desk_" + theme_id
			option.accessibility_name = finish[1] + ("，已选" if chosen else "")
		_gap(body, 8)
		_section(body, "敲键音色 · 跟随打字音量和静音")
		var tone_row := _hbox(body, 4)
		tone_row.name = "TypingTone"
		for entry in [["off", "关闭"], ["keyboard", "机械键盘"], ["paw", "肉垫"], ["bubble", "泡泡"], ["feather", "羽毛"]]:
			var tone: String = entry[0]
			var current: bool = settings.get("typing_tone", "keyboard") == tone
			var sound := _segment(tone_row, entry[1], current, func() -> void:
				if app.set_typing_tone(tone):
					settings())
			sound.name = "Tone_" + tone
			sound.accessibility_name = "敲键音色：" + entry[1] + ("，已选" if current else "")
		_gap(body, 12)
		app.fit_compact_menu(body, true)
		return
	_gap(body, 10)
	_section(body, "活动范围")
	var ranges := _hbox(body, 5)
	for option in [["fixed", "固定位置"], ["nearby", "附近活动"], ["screen", "全屏活动"]]:
		_segment(ranges, option[1], settings.get("pet_range", "nearby") == option[0], func() -> void:
			settings.pet_range = option[0]
			if is_instance_valid(pet):
				pet.interrupt()
			app.commit("", "")
			settings())
	_gap(body, 10)
	_section(body, "陪伴方式")
	var modes := _hbox(body, 5)
	var pet_life = app.desktop_view.pet_life
	var current_mode: String = pet_life.life.mode if is_instance_valid(pet_life) else "free"
	var labels := {"free": "自由活动", "quiet": "安静陪伴", "focus": "专注陪伴", "rest": "休息"}
	for id in ["free", "quiet", "focus", "rest"]:
		_segment(modes, labels[id], current_mode == id, func() -> void: _set_mode(id))
	_gap(body, 10)
	_section(body, "活跃程度")
	var levels := _hbox(body, 5)
	var current_level: String = pet_life.life.activity if is_instance_valid(pet_life) else "natural"
	for entry in [["quiet", "安静"], ["natural", "自然"], ["lively", "活泼"]]:
		_segment(levels, entry[1], current_level == entry[0], func() -> void: _set_activity(entry[0]))
	_gap(body, 12)
	app.fit_compact_menu(body, true)

func focus_panel() -> void:
	var timer = app.desktop_view.focus_session
	body = app.open_compact_menu(SETTINGS_WIDTH, 218, false, true)
	_back_header(body, "专注计时", settings)
	_gap(body, 6)
	if timer.active():
		var caption := _label(body, "", 16, Kit.LEAF_DARK, true)
		caption.name = "FocusRemaining"
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var actions := _hbox(body,6)
		var pause := _segment(actions, "继续" if timer.paused_ms > 0 else "暂停", false, func() -> void:
			if timer.paused_ms > 0:
				timer.resume()
			else:
				timer.pause()
			focus_panel())
		pause.name = "FocusPause"
		_segment(actions, "取消计时",false,func() -> void:
			timer.cancel()
			focus_panel()).name = "FocusCancel"
		# This refresh belongs to the open panel only. It never counts down
		# or settles a session independently of the shared absolute deadline.
		var refresh := func() -> void:
			var left := ceili(timer.remaining_ms() / 1000.0)
			caption.text = ("已暂停 · " if timer.paused_ms > 0 else "还剩 ") + "%02d:%02d" % [floori(left / 60.0), left % 60] if left > 0 else "计时结束"
			pause.disabled = left == 0
		refresh.call()
		if timer.deadline > 0:
			var display := Timer.new()
			display.wait_time = .5
			display.timeout.connect(refresh)
			caption.add_child(display)
			display.start()
	else:
		_label(body, "选好时长就开始", 13, Kit.INK)
		var choices := _hbox(body,6)
		for minutes: int in [15,25,45]:
			_segment(choices, str(minutes) + " 分钟", false, func() -> void:
				if timer.start(minutes):
					app.close_modal()).name = "FocusStart" + str(minutes)
	_gap(body, 8)
	var prefs: Dictionary = app.model.state.settings
	_toggle_row(body, "到时轻提醒", prefs.get("focus_reminder", true), func(on: bool) -> void:
		# Changing this option cannot revive an already expired reminder.
		timer.take_due(false)
		prefs.focus_reminder = on
		app.commit("", "", false)
		focus_panel()).name = "FocusReminder"
	_gap(body, 6)
	_label(body, "切换或隐藏桌宠时继续计时。", 12, Kit.INK_MUTED)
	_label(body, "返回游戏或退出时结束。", 12, Kit.INK_MUTED)
	app.fit_compact_menu(body)

func show_pet_for_mode() -> Callable:
	return show_typing if app.typing_mode() else show_pet

# ------------------------------------------------------------------ 头部

func _header(parent: Container, actor: String, title: String, subtitle: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size.y = 46
	parent.add_child(row)
	var chip := Kit.Journal.fixed_art("res_icon_ring", Vector2(50, 52))
	row.add_child(chip)
	var frame := TextureRect.new()
	frame.texture = app.art.portrait(actor)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 7
	frame.offset_right = -7
	frame.offset_top = 6
	frame.offset_bottom = -9
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(box)
	var name_label := _label(box, title, 16, Kit.INK, true)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var status := _label(box, subtitle, 11, Kit.INK_MUTED)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _back_header(parent: Container, title: String, back: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size.y = 30
	parent.add_child(row)
	var button := Button.new()
	button.custom_minimum_size = Vector2(28, 28)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "返回"
	_style(button, Color.TRANSPARENT, Color("f3e6cd"), Color("ead8b8"), Color.TRANSPARENT, 9)
	button.draw.connect(func() -> void:
		var center := (button.size * .5).floor()
		button.draw_polyline(PackedVector2Array([
			center + Vector2(2, -5), center + Vector2(-3, 0), center + Vector2(2, 5)]),
			Kit.INK_SOFT, 1.8, true))
	button.pressed.connect(back)
	row.add_child(button)
	var label := _label(row, title, 15, Kit.INK, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

# ------------------------------------------------------------------ 基础控件

func _label(parent: Container, value: String, size: int, color: Color, bold: bool = false) -> Label:
	var node := Label.new()
	node.text = value
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_color_override("font_color", color)
	if bold:
		node.add_theme_font_override("font", Kit.font(app.ui_theme.default_font, .42))
	node.add_theme_font_size_override("font_size", size + (2 if app.model.state.settings.large_text else 0))
	parent.add_child(node)
	return node

func _style(button: Button, fill: Color, hover: Color, pressed: Color, edge: Color, radius: int = 9,
		disabled_fill: Color = DISABLED_BG) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var color := fill
		var border := edge
		if state == "hover":
			color = hover
		elif state == "pressed" or state == "hover_pressed":
			color = pressed
		elif state == "disabled":
			color = disabled_fill
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.border_color = border
		style.set_border_width_all(1 if border.a > 0.0 else 0)
		style.set_corner_radius_all(radius)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 3
		style.content_margin_bottom = 3
		style.anti_aliasing = true
		button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override("focus", Kit.outline(Kit.LEAF, radius, 1))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Kit.INK)
	button.add_theme_color_override("font_disabled_color", Color("a2967f"))

func _selected_style(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = CHIP_BG if state != "hover" else Color("f3f7ea")
		style.border_color = CHIP_EDGE
		style.set_border_width_all(1)
		style.set_corner_radius_all(9)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 3
		style.content_margin_bottom = 3
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Kit.LEAF_DARK)
	button.add_theme_color_override("font_hover_color", Kit.LEAF_DARK)
	button.add_theme_color_override("font_pressed_color", Kit.LEAF_DARK)
	button.add_theme_color_override("font_hover_pressed_color", Kit.LEAF_DARK)

func _hbox(parent: Container, separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	return row

func _grid(parent: Container, columns: int, separation: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", separation)
	grid.add_theme_constant_override("v_separation", separation)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(grid)
	return grid

func _gap(parent: Container, height: int) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)

func _section(parent: Container, title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var line := Panel.new()
	line.custom_minimum_size = Vector2(12, 3)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_stylebox_override("panel", Kit.Journal.style("rule_dotted"))
	row.add_child(line)
	_label(row, title, 11, Kit.INK_MUTED)
	var rest := Panel.new()
	rest.custom_minimum_size = Vector2(0, 3)
	rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rest.add_theme_stylebox_override("panel", Kit.Journal.style("rule_dotted"))
	row.add_child(rest)
	_gap(parent, 4)

func _empty(parent: Container, value: String) -> void:
	var card := PanelContainer.new()
	var well := Kit.Journal.style("panel_well")
	if well != null:
		var copy := well.duplicate() as StyleBoxTexture
		copy.set_content_margin_all(10)
		card.add_theme_stylebox_override("panel", copy)
	else:
		card.add_theme_stylebox_override("panel", Kit.paper(Color("f8f1e1"), Color("e6d5b8"), 10, 1))
	parent.add_child(card)
	var label := _label(card, value, 12, Kit.INK_MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# ------------------------------------------------------------------ 项目

func _tile(parent: Container, alias: String, title: String, action: Callable, height: float = 54.0) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, height)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = title
	_style(button, CARD_BG, CARD_HOVER, CARD_PRESS, CARD_EDGE, 10)
	parent.add_child(button)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 1)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 2
	box.offset_right = -2
	box.offset_top = 5
	box.offset_bottom = -4
	button.add_child(box)
	var icon := TextureRect.new()
	icon.texture = Kit.Journal.texture(alias) if alias.begins_with("color/") else app.art.texture(alias)
	icon.custom_minimum_size = Vector2(23, 23)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)
	var label := _label(box, title, 12, Kit.INK_SOFT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.pressed.connect(action)
	return button

func _row(parent: Container, alias: String, title: String, action: Callable, disabled: bool = false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(0, 34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = disabled
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.tooltip_text = title
	button.add_theme_font_size_override("font_size", 13 + (2 if app.model.state.settings.large_text else 0))
	_style(button, CARD_BG, CARD_HOVER, CARD_PRESS, CARD_EDGE, 9)
	button.icon = Kit.Journal.texture(alias) if alias.begins_with("color/") else app.art.texture(alias)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 18)
	parent.add_child(button)
	button.pressed.connect(action)
	return button

func _danger_row(parent: Container, alias: String, title: String, action: Callable, tooltip: String = "") -> Button:
	var button := _row(parent, "", title, action)
	button.name = "QuitGameButton"
	button.tooltip_text = title if tooltip.is_empty() else tooltip
	button.accessibility_name = button.tooltip_text
	_style(button, DANGER_BG, DANGER_HOVER, DANGER_PRESS, DANGER_EDGE, 9)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := button.get_theme_stylebox(state) as StyleBoxFlat
		if box != null:
			box.content_margin_left = 8 + 18 + 6
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, DANGER_INK)
	Kit.Journal.attach_centered_icon(button, alias, 18, 6, Color.WHITE)
	return button

func _toggle_row(parent: Container, title: String, on: bool, action: Callable) -> Button:
	var button := _row(parent, "", title, func() -> void: action.call(not on))
	button.icon = null
	var knob := HBoxContainer.new()
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knob.add_theme_constant_override("separation", 6)
	button.add_child(knob)
	knob.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	knob.offset_left = -62
	knob.offset_right = -10
	knob.offset_top = -12
	knob.offset_bottom = 12
	var state := _label(knob, "开" if on else "关", 11, Kit.LEAF_DARK if on else Kit.INK_MUTED)
	state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var toggle_id := "toggle_on" if on else "toggle_off"
	var toggle_skin := Kit.Journal.style(toggle_id)
	if toggle_skin != null:
		var sw := Panel.new()
		sw.custom_minimum_size = Vector2(36, 21)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sw.add_theme_stylebox_override("panel", toggle_skin)
		knob.add_child(sw)
	else:
		var track := Panel.new()
		track.custom_minimum_size = Vector2(30, 17)
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var track_style := Kit.paper(Color("9fb584") if on else Color("e0d7c5"), Color("8fa676") if on else Color("d3c8b4"), 9, 1)
		track.add_theme_stylebox_override("panel", track_style)
		knob.add_child(track)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(13, 13)
		dot.position = Vector2(14, 2) if on else Vector2(2, 2)
		dot.size = Vector2(13, 13)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot_style := Kit.paper(Color("fffdf6"), Color("fffdf6"), 7, 0)
		dot.add_theme_stylebox_override("panel", dot_style)
		track.add_child(dot)
	return button

func _segment(parent: Container, title: String, selected: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(0, 30)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 12 + (2 if app.model.state.settings.large_text else 0))
	_style(button, CARD_BG, CARD_HOVER, CARD_PRESS, CARD_EDGE, 9)
	if selected:
		_selected_style(button)
	parent.add_child(button)
	button.pressed.connect(action)
	return button

func _tab(parent: Container, title: String, selected: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(0, 28)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 12 + (2 if app.model.state.settings.large_text else 0))
	_style(button, Color("f8f1e1"), CARD_HOVER, CARD_PRESS, Color("e6d5b8"), 8)
	if selected:
		_selected_style(button)
	parent.add_child(button)
	button.pressed.connect(action)
	return button

# ------------------------------------------------------------------ 卡牌

func _companion_card(parent: Container, actor: String, current: bool, typing := false) -> void:
	var unlocked: bool = TypingActors.selectable(app.model.state, actor) if typing else actor in app.model.state.profile.unlocked
	var button := Button.new()
	button.custom_minimum_size = Vector2(80, 110 if typing else 100)
	if typing:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = not unlocked
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if unlocked or not typing else Control.CURSOR_ARROW
	var shown_name := _actor_name(actor)
	button.tooltip_text = shown_name if unlocked else shown_name + " · " + app.model.companion_unlock_hint(actor)
	_style(button, CARD_BG, CARD_HOVER, CARD_PRESS, CARD_EDGE, 10)
	if current:
		_selected_style(button)
	parent.add_child(button)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 3 if typing else 1)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 3
	box.offset_right = -3
	box.offset_top = 6
	box.offset_bottom = -5
	button.add_child(box)
	var frame := TextureRect.new()
	frame.texture = _typing_portrait(actor) if typing else app.art.portrait(actor)
	frame.custom_minimum_size = Vector2(76, 58) if typing else Vector2(48, 48)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not unlocked:
		frame.modulate = Color(1, 1, 1, .62 if typing else .38)
	box.add_child(frame)
	var name_label := _label(box, shown_name, 13 if typing else 12, Kit.INK if unlocked else Kit.INK_MUTED, typing)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var state := ("使用中" if typing else "当前") if current else "已解锁" if unlocked else "未解锁"
	var color := Kit.LEAF_DARK if current else Kit.INK_MUTED
	var state_label := _label(box, state, 11 if typing else 10, color, current and typing)
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.pressed.connect(func() -> void:
		if not unlocked:
			app.notify(shown_name + " · " + app.model.companion_unlock_hint(actor))
			return
		if typing:
			if app.select_typing_companion(actor):
				app.close_modal()
			return
		if actor != app.model.state.camp.selected_companion_id:
			app.model.camp_goals.select_actor(actor)
			app.commit("换上了 " + shown_name, "click")
		app.close_modal())

func _typing_portrait(actor: String) -> Texture2D:
	var source: Texture2D = app.art.portrait(actor)
	if not TYPING_PORTRAITS.has(actor):
		return source
	# Frame coordinates refer to the first idle cel for Fog and the approved
	# portrait canvases for the Cat and Chicken. Preserve the full silhouette.
	var crop := AtlasTexture.new()
	crop.region = TYPING_PORTRAITS[actor]
	if source is AtlasTexture:
		crop.atlas = source.atlas
		crop.region.position += source.region.position
	else:
		crop.atlas = source
	crop.filter_clip = true
	return crop

func _cosmetic_items(actor: String, slot: String) -> Array:
	var result: Array = []
	for item in app.model.cosmetic_shop.items:
		if item.get("slot", "") == slot and actor in item.targets:
			result.append(item)
	var owned: Array = app.model.state.profile.cosmetics.owned
	result.sort_custom(func(a, b) -> bool:
		var a_owned: bool = a.id in owned
		var b_owned: bool = b.id in owned
		if a_owned != b_owned:
			return a_owned
		return int(a.get("price", 0)) < int(b.get("price", 0)))
	return result

func _cosmetic_card(parent: Container, actor: String, item: Dictionary) -> void:
	var profile: Dictionary = app.model.state.profile
	var shop = app.model.cosmetic_shop
	var outfit: Dictionary = shop.outfit(profile, actor)
	var worn: bool = String(outfit.get(item.get("slot", ""), "")) == String(item.id)
	var owned: bool = item.id in profile.cosmetics.owned
	var button := Button.new()
	button.custom_minimum_size = Vector2(108, 112)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = String(item.name)
	_style(button, CARD_BG, CARD_HOVER, CARD_PRESS, CARD_EDGE, 10)
	if worn:
		_selected_style(button)
	parent.add_child(button)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 1)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 4
	box.offset_right = -4
	box.offset_top = 5
	box.offset_bottom = -5
	button.add_child(box)
	var preview := TextureRect.new()
	preview.texture = app.cosmetic_visuals.item_texture(String(item.id))
	if String(item.id) in AbstractSkins18.NEON_SHADER_SKUS and AbstractSkins18.tube_revision():
		preview.material = ShaderFinishes18.neon_material("default", 1.0, app.model.state.settings.reduced_motion, 1.0)
	preview.custom_minimum_size = Vector2(58, 58)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not owned:
		preview.modulate = Color(1, 1, 1, .72)
	box.add_child(preview)
	var name_label := _label(box, String(item.name), 11, Kit.INK)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var detail: String = "使用中" if worn else "已拥有" if owned else str(shop.price_text(item))
	var color := Kit.LEAF_DARK if worn else Kit.INK_MUTED
	_label(box, detail, 10, color).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.pressed.connect(func() -> void: _wear_or_buy(actor, item, worn, owned))

func _wear_or_buy(actor: String, item: Dictionary, worn: bool, owned: bool) -> void:
	if app.save_failure or app.store.blocked:
		app.notify("存档暂时不可写，先处理保存问题")
		return
	var profile: Dictionary = app.model.state.profile
	var shop = app.model.cosmetic_shop
	var outfit: Dictionary = shop.outfit(profile, actor)
	if worn:
		outfit.erase(String(item.slot))
		var problem: String = shop.apply_outfit(profile, actor, outfit)
		if not problem.is_empty():
			app.notify(problem)
			return
		app.commit("已取下 " + String(item.name), "")
	else:
		outfit[String(item.slot)] = String(item.id)
		if owned:
			var problem: String = shop.apply_outfit(profile, actor, outfit)
			if not problem.is_empty():
				app.notify(problem)
				return
			app.commit("已换上 " + String(item.name), "")
		else:
			var shortfall: String = shop.cost_problem(profile, item, app.model.state.camp.materials)
			if not shortfall.is_empty():
				app.notify(shortfall)
				return
			if not app.flush_save():
				app.notify("存档尚未写入，稍后再试")
				return
			var problem: String = app.model.buy_and_equip_cosmetic(String(item.id), actor, outfit)
			if not problem.is_empty():
				app.notify(problem)
				return
			app.commit("已购买并换上 " + String(item.name), "coin")
		app.desktop_view.refresh()
	cosmetics(String(item.slot))

func _furniture_row(parent: Container, pet, id: String) -> void:
	var spec: Dictionary = pet.Profiles.FURNITURE[id]
	var owned: bool = id in pet.life.furniture or (id == "bell_ball" and id in app.model.state.camp.companion_affection.toys)
	var placed: bool = app.desk_furniture.placed(id)
	var base_price: int = app.model.camp_goals.TOYS[id].price if id == "bell_ball" else spec.price
	var price: int = app.model.Economy.shop_price(base_price)
	var action := ""
	if placed:
		action = "收起"
	elif owned:
		action = "摆放"
	else:
		action = "购买"
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = String(spec.hint) if id in app.desk_furniture.USE else "桌面装饰"
	if id == "bed" and owned:
		button.tooltip_text = "单击小床，让伙伴上床打个盹"
	_style(button, CARD_BG, CARD_HOVER, CARD_PRESS, CARD_EDGE, 10)
	if placed:
		_selected_style(button)
	parent.add_child(button)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 9)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	button.add_child(row)
	var icon := TextureRect.new()
	icon.texture = app.art.texture(spec.icon)
	icon.custom_minimum_size = Vector2(34, 34)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if id == "bell_ball":
		var ball: Control = app.desk_furniture.Toy.new()
		ball.kind = id
		ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = null
		icon.add_child(ball)
		ball.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not owned:
		icon.modulate = Color(1, 1, 1, .55)
	row.add_child(icon)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	row.add_child(box)
	_label(box, String(spec.name), 13, Kit.INK, true)
	var detail: String = "已摆放" if placed else "已拥有" if owned else "%s 金币" % app.model.Economy.format(price)
	_label(box, detail, 10, Kit.LEAF_DARK if placed else Kit.INK_MUTED)
	var action_label := _label(row, action, 11, Kit.LEAF_DARK if owned else Kit.COIN_INK)
	action_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: _use_furniture(id, owned, placed))

func _use_furniture(id: String, owned: bool, placed: bool) -> void:
	if placed:
		app.desk_furniture.store_piece(id)
		app.commit("已收起家具", "")
		furniture()
		return
	if owned:
		app.close_modal()
		if id == "bell_ball":
			app.model.camp_goals.place_owned_ball()
		app.desk_furniture.place(id)
		app.commit("家具摆好了", "")
		return
	if app.save_failure or app.store.blocked:
		app.notify("存档暂时不可写，先处理保存问题")
		return
	var problem: String = app.model.camp_goals.buy_toy(id) if id == "bell_ball" else app.model.camp_goals.buy_furniture(id)
	if not problem.is_empty():
		app.notify(problem)
		return
	app.close_modal()
	if id == "bell_ball":
		app.model.camp_goals.place_owned_ball()
	app.desk_furniture.place(id)
	app.commit("买下并摆好了", "coin")

# ------------------------------------------------------------------ 行为

func _care(kind: String) -> void:
	var view = app.desktop_view
	app.close_modal()
	if kind == "feed":
		view.feed_selected("snack")
		return
	view.interact(kind)

func _set_mute(on: bool) -> void:
	app.set_audio_mute("typing_mute", on)
	show_typing()

func _set_mode(id: String) -> void:
	var pet = app.desktop_view.pet_life
	if not is_instance_valid(pet):
		return
	pet.set_mode(id)
	if id == "rest":
		app.model.state.camp.sleep = true
	else:
		app.model.state.camp.sleep = false
	app.commit("", "")
	settings()

func _set_activity(id: String) -> void:
	var pet = app.desktop_view.pet_life
	if not is_instance_valid(pet):
		return
	pet.set_activity(id)
	app.commit("", "")
	settings()

func _pet_mode() -> String:
	var pet = app.desktop_view.pet_life
	return pet.life.mode if is_instance_valid(pet) else ""

func _actor_name(actor: String) -> String:
	var info: Dictionary = app.model.lookup(app.model.data.guardians, actor)
	return M13Id.shown(app.model, actor, String(info.get("name", actor)))

func _pet_status() -> String:
	var camp: Dictionary = app.model.state.camp
	var pet = app.desktop_view.pet_life
	if not is_instance_valid(pet):
		return "休息中" if camp.sleep else "安静地待着"
	var mode: String = pet.life.mode
	if mode == "rest":
		return "休息中"
	if mode == "focus":
		return "专注陪伴中"
	if mode == "quiet":
		return "安静陪伴中"
	match String(pet.state):
		"sleep":
			return "睡着啦"
		"walk":
			return "散步中"
		"play":
			return "玩耍中"
		"stroke":
			return "被摸得很舒服"
		"approach_food":
			return "有点饿了"
		"approach_toy":
			return "想找玩具"
		"approach_furniture", "desk_travel", "desk_observe", "desk_board":
			return "在摆弄家具"
		"desk_bowl_look", "desk_eat":
			return "在食盆边"
		"desk_ball":
			return "在玩铃球"
		"desk_settle":
			return "正在趴下"
		"desk_sleep":
			return "睡着了"
		"desk_wake":
			return "刚睡醒"
		"special":
			return "出神中"
		"surprise":
			return "好奇中"
		"rest":
			return "休息中"
	return "发呆中"

func _typing_status() -> String:
	if app.effective_volume("typing") <= 0.0:
		return "安静地陪你敲键盘 · 已静音"
	return "跟着你的节奏敲键盘"
