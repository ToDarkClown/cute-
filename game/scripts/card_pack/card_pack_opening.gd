extends Control
## 开包演出控制器。只播放调用方传入的 PackPayload，不抽卡、不扣费、不结算奖励。
## 状态机集中在这一处，单卡动画由 CardView 自己防重入，避免多套异步动画互相抢。
signal opening_finished(pack_id: StringName, cards: Array)
signal opening_closed
signal dex_requested()
signal replay_requested(pack_style: String)

enum State {
	IDLE, PACK_ENTER, WAIT_TEAR, TEARING, PACK_OPENED,
	CARDS_FLY_OUT, WAIT_SELECTION, CARD_FLIPPING, RARITY_REVEAL,
	CARD_INSPECTION, RESULTS,
}

const CardViewScript = preload("res://scripts/card_pack/card_view.gd")
const TearablePackScript = preload("res://scripts/card_pack/tearable_pack.gd")
const RarityRevealScript = preload("res://scripts/card_pack/rarity_reveal.gd")
const DexBook = preload("res://scripts/garden_guard/s5_card_dex_book.gd")
const CardData = preload("res://scripts/card_pack/card_data.gd")
const CoinIcon = preload("res://scripts/card_pack/coin_icon.gd")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
const CabinetSounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const ResultLight = preload("res://scripts/garden_guard/s5_result_light.gd")
const ResourceFloat = preload("res://scripts/garden_guard/s5_resource_float.gd")
const NoticeStyle = preload("res://scripts/garden_guard/s5_notice_style.gd")
const FontUI = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")

const CARD_SIZE := Vector2(280, 392)
const PACK_SIZE := Vector2(240, 340)
const STAND_PACK_SCALE := 0.82
const STAND_PACK_RISE := 22.0
const STAND_TEXT_GAP := 14.0
const FAN_SCALE := 0.72
const FOCUS_SCALE := 1.15
const FLY_STAGGER := 0.05
const FLY_TIME := 0.39
const TEAR_PROMPT := "按住鼠标左键，在任意位置向右拖动"
const TEAR_ACTION := "撕开卡包"
const RESULT_CUES := ["", "fruit_win", "fruit_jackpot_25", "fruit_jackpot"]
static var _cabinet_sounds := CabinetSounds.new()

var state := State.IDLE
## 可选：外部注入音效播放器，收到的是别名（"flip" / "reveal_ssr" 等），模块不直接依赖音频资源。
var sound_hook: Callable
## 可选：复用机台音效，接收 AudioStream 和音高。
var cabinet_sound_hook: Callable
var reduced_motion := false
## 选包台的购买回调：func(style) -> Dictionary {"payload": Resource, "error": String}
## 扣费、抽卡、存档都由调用方负责，这里只负责"选包 → 撕包 → 翻卡"的演出。
var buy_hook: Callable
## 翻牌完成后由调用方入账，返回实收金币。返回 -1 时允许重试。
var settle_hook: Callable

var _payload: Resource
var _pack
var _cards: Array = []
var _reveal
var _finish_bar: Control
var _selected := -1
var _revealed := 0
var _finished_ids := {}
var _reveal_card
var _entry_from := Vector2.INF
var _tweens: Array = []
var _float_tween: Tween
var _focus_tween: Tween
var _focused := false
var _world: Control
var _hint: Label
var _name_label: Label
var _balance_label: Label
var _coin_balance := -1
var _coins_left_to_show := 0
var _last_coin_tick := -1.0
var _action: Button
var _exit_button: Button
## 选包台：三档 tab + 卡包下方的价格行
var _stand := false
var _stand_items: Array = []
var _stand_index := 0
var _stand_bar: Control
var _stand_tabs: Array = []
var _stand_packs: Array = []
var _price_name: Label
var _price_value: Label
var _price_rate: Label
var _hint_timer: Tween
var _coin_tex: Texture2D

static func opening_texture_paths() -> Array:
	return TearablePackScript.PACK_ART.values()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func state_name() -> String:
	return State.keys()[state]

func _sfx(alias: String) -> void:
	if sound_hook.is_valid():
		sound_hook.call(alias)

func _cabinet_sfx(alias: String, pitch: float = 1.0) -> void:
	if cabinet_sound_hook.is_valid():
		cabinet_sound_hook.call(_cabinet_sounds.clip(alias), pitch)

## entry_from：卡包在屏幕上的起始中心点（货架位置）。传 Vector2.INF 则从下方飞入。
func open_pack(payload: Resource, entry_from: Vector2 = Vector2.INF) -> bool:
	if state != State.IDLE:
		return false
	if payload == null or not payload.is_valid():
		return false
	_stand = false
	_stand_items = []
	_payload = payload
	_entry_from = entry_from
	_reset_round()
	state = State.PACK_ENTER
	_build_stage()
	call_deferred("_enter_pack")
	return true

## 选包台：同一个界面里选档位、撕包、翻卡，不再有单独的货架页。
## items 由购买方提供价格、概率、返币和保底展示数据。
func open_stand(items: Array, entry_from: Vector2 = Vector2.INF) -> bool:
	if state != State.IDLE or items.is_empty():
		return false
	_stand = true
	_stand_items = items
	_stand_index = 0
	_payload = null
	_entry_from = entry_from
	_reset_round()
	state = State.PACK_ENTER
	_build_stage()
	call_deferred("_enter_pack")
	return true

func _reset_round() -> void:
	_revealed = 0
	_selected = -1
	_reveal_card = null
	_focused = false

func is_busy() -> bool:
	return state != State.IDLE

func skip_to_results() -> void:
	if _payload == null or state == State.RESULTS:
		return
	_kill_tweens()
	_kill_float()
	_cancel_reveal_effects()
	_world.scale = Vector2.ONE
	_reveal_card = null
	_show_results()

func close_opening() -> void:
	if state == State.IDLE:
		return
	_clear_stage()
	opening_closed.emit()

func _build_stage() -> void:
	_clear_children()
	_build_backdrop()
	_world = Control.new()
	_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)

	if _stand:
		_build_stand_packs()
	else:
		_build_pack(_pack_style(), _pack_glow())

	_reveal = RarityRevealScript.new()
	_reveal.z_index = 60
	_world.add_child(_reveal)
	_reveal.finished.connect(_on_reveal_finished)

	if _stand:
		_build_stand_bar()
		_set_prompt("选择一档卡包", "撕开卡包")
	else:
		_make_cards()
		_set_prompt("正在送上卡包")

## 选包台：三个卡包并排摆开，点哪个哪个飞到中间，其余淡出
func _build_stand_packs() -> void:
	_stand_packs.clear()
	var n := _stand_items.size()
	var gap := 300.0
	var cy: float = _pack_home().y + PACK_SIZE.y * 0.5 - STAND_PACK_RISE
	for i in n:
		var item: Dictionary = _stand_items[i]
		var pack = TearablePackScript.new()
		pack.name = "PackCard_" + str(item.get("style", "normal"))
		pack.style = str(item.get("style", "normal"))
		pack.reduced_motion = reduced_motion
		pack.show_hint = false
		pack.input_enabled = false
		pack.glow_color = _style_glow(pack.style)
		pack.z_index = 5
		_world.add_child(pack)
		pack.pivot_offset = PACK_SIZE * 0.5
		pack.scale = Vector2.ONE * STAND_PACK_SCALE
		var cx: float = size.x * 0.5 + (float(i) - (float(n) - 1.0) * 0.5) * gap
		pack.position = Vector2(cx, cy) - PACK_SIZE * 0.5
		pack.clicked.connect(_pick_stand.bind(i))
		pack.tear_started.connect(_on_tear_started)
		pack.tear_cancelled.connect(_on_tear_cancelled)
		pack.tear_completed.connect(_on_pack_torn)
		_stand_packs.append(pack)
		var base_y: float = pack.position.y
		var tw := _tw().set_loops()
		var period := 1.3 + float(i) * 0.16
		tw.tween_property(pack, "position:y", base_y - 10.0, period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(pack, "position:y", base_y, period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _enter_pack() -> void:
	if state != State.PACK_ENTER:
		return
	if _stand:
		_enter_stand()
		return
	var home := _pack_home()
	if reduced_motion:
		_on_stand_picked()
		return
	_pack.position = _entry_from - PACK_SIZE * 0.5 if _entry_from != Vector2.INF else home + Vector2(0, size.y * 0.65)
	var arrival := _tw()
	arrival.tween_property(_pack, "position", home, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	arrival.tween_callback(func() -> void:
		_on_stand_picked()
		_start_float())

func _enter_stand() -> void:
	state = State.WAIT_TEAR
	for i in _stand_packs.size():
		var pack = _stand_packs[i]
		pack.modulate = Color(1, 1, 1, 0)
		var tw := _tw()
		tw.tween_interval(0.05 * float(i))
		tw.tween_property(pack, "modulate", Color.WHITE, 0.26)
	_set_prompt("点一个卡包", "")

func _pick_stand(index: int) -> void:
	if not _stand or _pack != null or state != State.WAIT_TEAR:
		return
	if index < 0 or index >= _stand_packs.size():
		return
	_stand_index = index
	var result: Dictionary = buy_hook.call(_pack_style()) if buy_hook.is_valid() else {}
	var payload: Resource = result.get("payload")
	if payload == null or not payload.is_valid():
		_stand_feedback(str(result.get("error", "暂时不能开包")))
		return
	_payload = payload
	state = State.PACK_ENTER
	_set_prompt("")
	# 包一放大就会压到价格牌上，选中瞬间就收掉，不等动画
	if _stand_bar != null:
		_stand_bar.hide()
	_kill_tweens()
	_kill_float()
	var chosen = _stand_packs[index]
	_pack = chosen
	_pack.set_glow_color(_best_color())
	_make_cards()
	_show_coin_change(-int(_payload.meta.get("price", 0)), "CardPackCoinCost", Control.PRESET_TOP_LEFT)
	for i in _stand_packs.size():
		var other = _stand_packs[i]
		if other == chosen:
			continue
		other.input_enabled = false
		var tw := create_tween()
		tw.tween_property(other, "modulate", Color(1, 1, 1, 0), 0.22)
		tw.parallel().tween_property(other, "scale", Vector2(0.55, 0.55), 0.22)
		tw.parallel().tween_property(other, "position:y", other.position.y + 70.0, 0.22)
		tw.tween_callback(other.hide)
	var home := _pack_home()
	var tw2 := create_tween()
	tw2.tween_property(chosen, "position", home, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(chosen, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_callback(_on_stand_picked)

func _on_stand_picked() -> void:
	if _pack == null:
		return
	_pack.input_enabled = true
	_pack.drag_area = self
	_pack.drag_exclusions.assign([_action, _exit_button])
	state = State.WAIT_TEAR
	_update_price()
	_set_prompt(TEAR_PROMPT, TEAR_ACTION)

func _build_pack(style: String, glow: Color) -> void:
	_pack = TearablePackScript.new()
	_pack.style = style
	_pack.reduced_motion = reduced_motion
	_pack.show_hint = false
	_pack.input_enabled = false
	_pack.glow_color = glow
	_pack.position = _pack_home()
	_pack.z_index = 5
	_world.add_child(_pack)
	_pack.tear_started.connect(_on_tear_started)
	_pack.tear_cancelled.connect(_on_tear_cancelled)
	_pack.tear_completed.connect(_on_pack_torn)

func _make_cards() -> void:
	if _payload == null:
		return
	for old in _cards:
		if is_instance_valid(old):
			old.queue_free()
	_cards.clear()
	for i in _payload.cards.size():
		var view = CardViewScript.new()
		view.visible = false
		view.z_index = 10 + i
		view.motion_enabled = not reduced_motion
		_world.add_child(view)
		view.configure(_payload.cards[i])
		view.clicked.connect(_on_card_clicked)
		view.flip_completed.connect(_on_flip_completed)
		view.charge_started.connect(_on_card_charge)
		_cards.append(view)

func _pack_style() -> String:
	if _stand and not _stand_items.is_empty():
		return str(_stand_items[clampi(_stand_index, 0, _stand_items.size() - 1)].get("style", "normal"))
	return _payload.pack_style if _payload != null else "normal"

func _pack_glow() -> Color:
	if _payload != null:
		return _best_color()
	if _stand and not _stand_items.is_empty():
		return _style_glow(_pack_style())
	return Color("ffe08a")

func _style_glow(style: String) -> Color:
	var conf: Dictionary = TearablePackScript.PACK_STYLES.get(style, {})
	return conf.get("accent", Color("ffe08a"))

func set_coin_balance(coins: int) -> void:
	_coin_balance = coins
	if is_instance_valid(_balance_label):
		_balance_label.visible = coins >= 0 and not is_instance_valid(_dex_layer)
		var text := "金币 %d" % (coins - _coins_left_to_show)
		if _balance_label.text != text:
			_balance_label.text = text

func _build_backdrop() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0,Color("344c43"))
	gradient.set_color(1,Color("0d181d"))
	gradient.add_point(.56,Color("202f2e"))
	var texture := GradientTexture2D.new()
	texture.width = 768
	texture.height = 432
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.48)
	texture.fill_to = Vector2(1,.92)
	var backdrop := TextureRect.new()
	backdrop.name = "CardTable"
	backdrop.texture = texture
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_name_label = _label(23,Color("f8dfaa"))
	_name_label.text = "萝卜卡包" if _stand or _payload == null else str(_payload.meta.get("title","萝卜卡包"))
	_name_label.position = Vector2(32,22)
	add_child(_name_label)
	_balance_label = _label(22 if _dex_large_text else 20, Color("ffd35f"))
	_balance_label.name = "CardPackBalance"
	_balance_label.position = Vector2(32, 60)
	add_child(_balance_label)
	var balance := _coin_balance if _coin_balance >= 0 else int(_payload.meta.get("balance", -1)) if _payload != null else -1
	set_coin_balance(balance)
	_hint = _label(21 if _dex_large_text else 19, Color("f8e8c4"))
	_hint.name = "CardPackPrompt"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_left = -242
	_hint.offset_right = 242
	_hint.offset_top = -126
	_hint.offset_bottom = -82
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.z_index = 75
	add_child(_hint)
	_action = _button("撕开卡包",_advance)
	_action.name = "PackAction"
	_action.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_action.offset_left = -102
	_action.offset_top = -75
	_action.offset_right = 102
	_action.offset_bottom = -27
	_action.z_index = 75
	add_child(_action)

	_exit_button = _button("退出小游戏", close_opening)
	_exit_button.name = "CardPackExit"
	_exit_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_exit_button.offset_left = -166.0
	_exit_button.offset_right = -26.0
	_exit_button.offset_top = 22.0
	_exit_button.offset_bottom = 62.0
	add_child(_exit_button)

## 卡包下方的文字可点击查看概率与返币详情。
func _build_stand_bar() -> void:
	_stand_bar = Control.new()
	_stand_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stand_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stand_bar.z_index = 70
	add_child(_stand_bar)

	_coin_tex = CoinIcon.texture()
	var n := _stand_items.size()
	var gap := 300.0
	var pack_bottom := _pack_home().y + PACK_SIZE.y * (1.0 + STAND_PACK_SCALE) * 0.5 - STAND_PACK_RISE
	for i in n:
		var item: Dictionary = _stand_items[i]
		var cx: float = size.x * 0.5 + (float(i) - (float(n) - 1.0) * 0.5) * gap
		var details_button := _button("", _show_pack_odds.bind(item))
		details_button.name = "PackOdds_" + str(item.style)
		details_button.tooltip_text = "查看%s的概率与返币" % item.name
		for mode in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			details_button.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
		details_button.z_index = 0
		details_button.position = Vector2(cx - 130.0, pack_bottom + STAND_TEXT_GAP)
		details_button.size = Vector2(260, 100)
		_stand_bar.add_child(details_button)

		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details_button.add_child(box)

		var title := _label(18, Color("cdbfa2"))
		title.text = str(item.get("name", ""))
		box.add_child(title)

		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 7)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(line)

		var value := _label(34, Color("ffd35f"))
		value.text = str(int(item.get("price", 0)))
		value.add_theme_constant_override("outline_size", 9)
		value.add_theme_color_override("font_outline_color", Color("3a2205"))
		line.add_child(value)

		var coin := TextureRect.new()
		coin.texture = _coin_tex
		coin.custom_minimum_size = Vector2(24, 24)
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(coin)

		var rate := _label(12, Color("f0e2bb"))
		rate.name = "PackRate"
		rate.text = "五星 %.1f%%/张 · 每包 %.1f%%" % [100.0 * item.card_five, 100.0 * item.pack_five]
		box.add_child(rate)

		var pity_line := _label(12, Color("e2cf9c"))
		pity_line.name = "PackPity"
		pity_line.text = "保底 %d/%d 包" % [item.missed, item.pity]
		box.add_child(pity_line)

func _show_pack_odds(item: Dictionary) -> void:
	if _stand_bar.has_node("PackOddsDetails"):
		return
	var popup := ColorRect.new()
	popup.name = "PackOddsDetails"
	popup.color = Color(0.04, 0.055, 0.045, 0.76)
	popup.z_index = 10
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_stand_bar.add_child(popup)
	popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	center.add_child(card)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("172f2b")
	panel.border_color = Color("b6955e")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(10)
	panel.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var title := _label(24, Color("ffe9ad"))
	title.text = "%s · %d 金币" % [item.name, item.price]
	box.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	for heading in ["星级", "单张概率", "基础返币"]:
		var label := _label(16, Color("ffe9ad"))
		label.text = heading
		grid.add_child(label)
	for i in item.probabilities.size():
		for cell in ["%d★" % (i + 1), "%.1f%%" % (100.0 * item.probabilities[i]), "%d 金币" % item.pay[i]]:
			var label := _label(16, Color("f6ecd8"))
			label.text = cell
			grid.add_child(label)

	var notes := _label(16, Color("f0e2bb"))
	notes.name = "PackOddsNotes"
	notes.text = ("每组五张。自然出五星 %.1f%%，兑付保底后每包 %.1f%%。\n"
		+ "五星返币 %d，是售价的 %.1f 倍。\n"
		+ "同档已连续 %d 包无五星，最多再开 %d 包必出；各档独立，出五星清零。\n"
		+ "五张全是一星时升一张为二星；首获该卡位返币 ×1.5 向上取整。\n"
		+ "长期单包返还率 %.1f%%，含升星与保底，首获和图鉴奖励另计。") % [
			100.0 * item.pack_five, 100.0 * item.five_star, item.pay[4],
			float(item.pay[4]) / float(item.price), item.missed, item.pity - item.missed, 100.0 * item.rtp]
	box.add_child(notes)
	var close := _button("关闭", close_pack_odds)
	close.name = "PackOddsClose"
	close.focus_next = NodePath(".")
	close.focus_previous = NodePath(".")
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size = Vector2(108, 38)
	box.add_child(close)
	close.grab_focus()

func close_pack_odds() -> bool:
	if not is_instance_valid(_stand_bar):
		return false
	var popup := _stand_bar.get_node_or_null("PackOddsDetails")
	if popup == null:
		return false
	_stand_bar.remove_child(popup)
	popup.queue_free()
	return true

func _update_tabs() -> void:
	for i in _stand_tabs.size():
		var tab: Button = _stand_tabs[i]
		var on: bool = i == _stand_index
		tab.button_pressed = on
		for mode in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var box := StyleBoxFlat.new()
			box.set_corner_radius_all(10)
			box.set_border_width_all(2 if on else 1)
			box.bg_color = Color("4a3d1c") if on else Color("1e2b27")
			box.border_color = Color("f5cf6e") if on else Color("40564e")
			if mode != "normal":
				box.bg_color = box.bg_color.lightened(0.07)
			tab.add_theme_stylebox_override(mode, box)
		tab.add_theme_color_override("font_color", Color("ffe9ad") if on else Color("a3b3aa"))
		tab.add_theme_color_override("font_hover_color", Color("fff4d4"))
		tab.add_theme_color_override("font_pressed_color", Color("fff0c2"))
		tab.add_theme_color_override("font_focus_color", Color("ffe9ad"))

func _update_price() -> void:
	pass

func _set_stand_style(index: int) -> void:
	if not _stand or _payload != null:
		return
	index = clampi(index, 0, _stand_items.size() - 1)
	if index == _stand_index:
		return
	_stand_index = index
	_rebuild_pack()
	_update_tabs()
	_update_price()

## 换档位要换包装纹理与配色，直接重建卡包节点最干净
func _rebuild_pack() -> void:
	var home := _pack_home()
	_kill_float()
	if _pack != null and is_instance_valid(_pack):
		_world.remove_child(_pack)
		_pack.queue_free()
	_pack = null
	_build_pack(_pack_style(), _pack_glow())
	_pack.position = home
	if state == State.WAIT_TEAR:
		_on_stand_picked()
		if not reduced_motion:
			_start_float()

func _stand_feedback(message: String) -> void:
	_set_prompt(message, "", true)
	_hint_timer = create_tween()
	_hint_timer.tween_interval(4.0)
	_hint_timer.tween_callback(func() -> void:
		_hint_timer = null
		if state == State.WAIT_TEAR and _payload == null:
			_set_prompt("点一个卡包"))

func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",FontUI)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	return label

func _button(title: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.z_index = 75
	button.add_theme_font_override("font",FontUI)
	button.add_theme_font_size_override("font_size",17)
	for mode in ["normal","hover","pressed","focus"]:
		var outline := StyleBoxFlat.new()
		outline.bg_color = Color.TRANSPARENT if mode=="focus" else Color("3e6559") if mode=="hover" else Color("263f3a")
		outline.border_color = Color("f8dfaa") if mode=="focus" else Color("83a594")
		outline.set_border_width_all(1)
		outline.set_corner_radius_all(8)
		button.add_theme_stylebox_override(mode,outline)
	button.add_theme_color_override("font_color", Color("f6ecd8"))
	button.add_theme_color_override("font_hover_color", Color("ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("e8d8b0"))
	button.add_theme_color_override("font_disabled_color", Color("9aa89e"))
	button.add_theme_color_override("font_focus_color", Color("f6ecd8"))
	button.pressed.connect(handler)
	return button

func _advance() -> void:
	match state:
		State.WAIT_TEAR:
			if not is_instance_valid(_pack) or not _pack.input_enabled or _payload == null:
				return
			_pack.auto_tear()
		State.WAIT_SELECTION:
			_reveal_all()
		State.CARD_INSPECTION:
			if _focused and _revealed < _cards.size():
				_return_to_fan(_cards[_selected], true)
				_reveal_all()
		State.RESULTS:
			_finish_opening()

func _set_prompt(message: String, action := "", warning := false) -> void:
	if _hint_timer != null:
		_hint_timer.kill()
		_hint_timer = null
	_hint.text = message
	_hint.visible = not message.is_empty()
	if _stand and _payload == null:
		_hint.remove_theme_stylebox_override("normal")
		_hint.add_theme_color_override("font_color", Color("f4ae78") if warning else Color("ffedc6"))
	elif warning:
		NoticeStyle.label_plate(_hint, Color("54352b"), Color("f4ae78"), Color("fff1da"), Vector2(16, 6))
	else:
		NoticeStyle.label_plate(_hint, Color("172f2b"), Color("b6955e"), Color("ffedc6"), Vector2(16, 6))
	_action.text = action
	_action.visible = not action.is_empty()

var _bulk := false
var _bulk_queue: Array = []
var _bulk_effects: Array[Control] = []

## 一键翻开：同时翻面，最高星卡播放完整演出，其余播放局部特效
func _reveal_all() -> void:
	state = State.CARD_INSPECTION
	_set_prompt("正在翻开全部卡牌", "")
	_bulk = true
	var pending: Array = []
	for card in _cards:
		if not is_instance_valid(card) or card.is_revealed:
			continue
		# 扇形里的卡背为了省性能是 UPDATE_ONCE，不打开实时刷新就永远停在背面那一帧
		card.set_live(true)
		card.show_back_immediately()
		card.reveal(not reduced_motion)
		pending.append(card)
	pending.sort_custom(func(a, b) -> bool: return a.data.tier() > b.data.tier())
	_bulk_queue = pending
	if reduced_motion:
		_bulk = false
		_show_results()
		return
	var tw := _tw()
	tw.tween_interval(0.62)
	tw.tween_callback(_bulk_step)

func _bulk_step() -> void:
	# 一次性给所有卡同时播特效：最高星那张用全屏版，其余只播局部，避免五层闪白叠在一起
	var first := true
	for card in _bulk_queue:
		var center: Vector2 = card.position + CARD_SIZE * 0.5
		if first:
			match card.data.tier():
				0: _sfx("reveal_normal")
				1: _sfx("reveal_rare")
				2: _sfx("reveal_sr")
				_: _sfx("reveal_ssr")
		if card.data.tier() >= 3:
			card.set_gold_frame(true)
		var rev = RarityRevealScript.new()
		rev.z_index = 60
		_world.add_child(rev)
		_bulk_effects.append(rev)
		rev.finished.connect(_on_bulk_effect_finished.bind(rev))
		rev.play(center, card.data.tier(), card.data.star_color(), card, _world if first else null, not first)
		first = false
	_bulk_queue.clear()
	if _bulk_effects.is_empty():
		_bulk = false
		_show_results()

func _on_bulk_effect_finished(effect: Control) -> void:
	_bulk_effects.erase(effect)
	effect.queue_free()
	if _bulk_effects.is_empty():
		_bulk = false
		_show_results()

func _cancel_reveal_effects() -> void:
	_bulk = false
	_bulk_queue.clear()
	if is_instance_valid(_reveal):
		_reveal.cancel()
	for effect in _bulk_effects:
		effect.cancel()
		effect.queue_free()
	_bulk_effects.clear()

func _on_reveal_finished() -> void:
	var view = _reveal_card
	_reveal_card = null
	if is_instance_valid(view):
		_revealed += 1
		_enable_card_inspection(view)
		view.z_index = 10 + _selected
	_selected = -1
	_on_fly_done()

func _enable_card_inspection(view) -> void:
	view.begin_inspection()
	view.set_live(not reduced_motion)
	view.set_glow(view.data.star_color(), 0.42 if view.data.tier() >= 2 else 0.18)
	if view.data.tier() >= 3:
		view.set_gold_frame(true)

func _return_to_fan(view, instant: bool = false) -> void:
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	view.set_price_visible(true)
	for i in _cards.size():
		var card = _cards[i]
		card.set_dimmed(false)
		card.z_index = 10 + i
		_world.move_child(card, _world.get_child_count() - 1)
	var target := _fan_target(_cards.find(view), _cards.size())
	_selected = -1
	_focused = false
	if instant:
		view.position = target.pos
		view.scale = Vector2.ONE * FAN_SCALE
		view.rotation = target.rot
		_restore_fan_controls()
		return
	state = State.CARD_FLIPPING
	var tw := _tw()
	var duration := 0.08 if reduced_motion else 0.16
	tw.tween_property(view, "position", target.pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(view, "scale", Vector2.ONE * FAN_SCALE, duration)
	tw.parallel().tween_property(view, "rotation", target.rot, duration)
	tw.tween_callback(_restore_fan_controls)

func _restore_fan_controls() -> void:
	if _revealed == _cards.size():
		state = State.RESULTS
		if _finish_bar != null:
			_finish_bar.show()
	else:
		_on_fly_done()

func _show_results() -> void:
	if _payload == null or state == State.RESULTS:
		return
	state = State.RESULTS
	_revealed = _cards.size()
	_focused = false
	_selected = -1
	for i in _cards.size():
		var card = _cards[i]
		if not card.is_revealed:
			card.set_live(true)
			card.show_back_immediately()
			card.reveal(false)
		card.show()
		card.set_dimmed(false)
		_enable_card_inspection(card)
		card.set_price_visible(true)
		var target := _fan_target(i, _cards.size())
		card.position = target.pos
		card.scale = Vector2.ONE * FAN_SCALE
		card.rotation = target.rot
		card.z_index = 10 + i
		_world.move_child(card, _world.get_child_count() - 1)
	_pack.input_enabled = false
	_pack.hide()
	_action.hide()
	_hint.hide()
	_finish_opening()

func _finish_opening() -> void:
	if _finished_ids.has(_payload.pack_id):
		_show_finish_bar()
		return
	var amount := int(_payload.meta.get("coins_awarded", _payload.meta.get("coin_total", 0)))
	if settle_hook.is_valid():
		amount = settle_hook.call(_payload)
		if amount < 0:
			_set_prompt("金币尚未入账，请重试保存", "重试结算", true)
			return
		_payload.meta.coins_awarded = amount
	_finished_ids[_payload.pack_id] = true
	_hint.hide()
	_action.hide()
	_show_finish_bar()
	_play_result_feedback(int(_payload.meta.get("coin_total", amount)))
	var payout := _show_coin_change(amount, "CardPackCoinReward", Control.PRESET_CENTER_TOP)
	if payout != null and not reduced_motion:
		_start_coin_count(amount, payout)
	opening_finished.emit(_payload.pack_id, _payload.cards)

func _play_result_feedback(card_value: int) -> void:
	var tier := 0
	if card_value > 200:
		tier = ResultLight.RAINBOW
	elif card_value >= 100:
		tier = 2
	elif card_value > 0:
		tier = 1
	var light := ResultLight.new()
	light.name = "CardPackResultLight"
	light.z_index = 7
	add_child(light)
	light.play(tier, reduced_motion)
	if tier == 0 or not cabinet_sound_hook.is_valid():
		_sfx("results")
	else:
		_cabinet_sfx(RESULT_CUES[tier])

func _start_coin_count(amount: int, payout: Label) -> void:
	_coins_left_to_show = amount
	_last_coin_tick = -1.0
	payout.text = "+0金币"
	set_coin_balance(_coin_balance)
	_tw().tween_method(_update_coin_count.bind(amount, payout), 0.0, CoinCount.DURATION, CoinCount.DURATION)

func _update_coin_count(elapsed: float, amount: int, payout: Label) -> void:
	var shown := CoinCount.amount_at(amount, elapsed)
	if amount - shown == _coins_left_to_show:
		return
	_coins_left_to_show = amount - shown
	payout.text = "+%d金币" % shown
	set_coin_balance(_coin_balance)
	if elapsed - _last_coin_tick >= CoinCount.TICK_INTERVAL:
		_last_coin_tick = elapsed
		_cabinet_sfx("coin_count", CoinCount.tick_pitch(shown, amount))

func _show_coin_change(amount: int, anchor_name: String, preset: int) -> Label:
	if amount == 0:
		return null
	var anchor := Control.new()
	anchor.name = anchor_name
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.z_index = 76
	add_child(anchor)
	anchor.set_anchors_and_offsets_preset(preset)
	if preset == Control.PRESET_TOP_LEFT:
		anchor.offset_left = 150.0
		anchor.offset_right = 150.0
	anchor.offset_top = 182.0
	anchor.offset_bottom = 182.0
	var reward := ResourceFloat.new()
	anchor.add_child(reward)
	reward.setup(FontUI, "金币", amount, false, _dex_large_text, reduced_motion, true)
	reward.tree_exited.connect(anchor.queue_free, CONNECT_ONE_SHOT)
	return reward.get_node("Value") as Label

## 全部翻完后的两个出口，放在扇形卡片下方
func _show_finish_bar() -> void:
	if _finish_bar != null and is_instance_valid(_finish_bar):
		return
	_finish_bar = Control.new()
	_finish_bar.name = "CardPackFinish"
	_finish_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_finish_bar.offset_left = -196
	_finish_bar.offset_right = 196
	_finish_bar.offset_top = -150
	_finish_bar.offset_bottom = -96
	_finish_bar.z_index = 80
	add_child(_finish_bar)

	var again := _button("再来一包", _on_replay)
	again.name = "CardPackAgain"
	again.position = Vector2(0, 0)
	again.size = Vector2(184, 54)
	_finish_bar.add_child(again)

	var dex := _button("卡牌图鉴", _on_dex)
	dex.name = "CardPackDex"
	dex.position = Vector2(208, 0)
	dex.size = Vector2(184, 54)
	dex.clip_text = true
	dex.add_theme_font_size_override("font_size", 17)
	_finish_bar.add_child(dex)


func _on_dex() -> void:
	_open_dex()

var _dex_layer: Control
var _dex_book: VBoxContainer
var _dex_spread := 0
var _profile_fn: Callable
var _portrait_fn: Callable
var _dex_large_text := false
var guardian_order: Array = []
signal dex_pages_viewed(indices: Array[int])

func set_dex_context(profile_fn: Callable, portrait_fn: Callable, large_text: bool = false) -> void:
	_profile_fn = profile_fn
	_portrait_fn = portrait_fn
	_dex_large_text = large_text

func _open_dex() -> void:
	if state != State.RESULTS or is_instance_valid(_dex_layer):
		return
	_finish_bar.hide()
	_exit_button.hide()
	_balance_label.hide()
	_dex_layer = ColorRect.new()
	_dex_layer.color = Color(0.04, 0.055, 0.045, 0.94)
	_dex_layer.z_index = 140
	add_child(_dex_layer)
	_dex_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	_dex_layer.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 148
	layout.offset_right = -148
	layout.offset_top = 30
	layout.offset_bottom = -30
	var title := _label(26, Color("f8dfaa"))
	title.text = "卡牌图鉴"
	layout.add_child(title)

	var book := DexBook.new()
	book.skin = "arcade"
	book.reduced_motion = reduced_motion
	book.large_text = _dex_large_text
	book.profile = _profile_fn.call() if _profile_fn.is_valid() else {}
	book.guardian_order = guardian_order
	book.portrait = _portrait_fn
	book.spread = _dex_spread
	book.spread_changed.connect(func(index: int) -> void: _dex_spread = index)
	if _profile_fn.is_valid():
		book.completed_pages_viewed.connect(dex_pages_viewed.emit)
	book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(book)
	_dex_book = book

	var close := _button("返回卡包", close_dex)
	close.name = "CardDexClose"
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size = Vector2(138, 40)
	layout.add_child(close)
	dex_requested.emit()

func close_dex() -> bool:
	if not is_instance_valid(_dex_layer):
		return false
	remove_child(_dex_layer)
	_dex_layer.queue_free()
	_dex_layer = null
	_dex_book = null
	_exit_button.show()
	set_coin_balance(_coin_balance)
	_finish_bar.show()
	return true

func _dex_next() -> void:
	if is_instance_valid(_dex_book):
		_dex_book.turn(1)

## 本包最高星的颜色：卡包从"还没撕"就透这个色光
func _best_color() -> Color:
	var best := 0
	var tint := Color("ffe08a")
	if _payload == null:
		return tint
	for card in _payload.cards:
		if card == null:
			continue
		if card.star > best:
			best = card.star
			tint = card.star_color()
	return tint

func _selection_prompt() -> String:
	return "选择一张卡翻开  ·  %d / %d" % [_revealed, _cards.size()]

func _on_fly_done() -> void:
	if _revealed >= _cards.size():
		_show_results()
		return
	state = State.WAIT_SELECTION
	_set_prompt(_selection_prompt(), "一键翻开")

func _on_card_clicked(view) -> void:
	match state:
		State.WAIT_SELECTION:
			_handle_card_press(view)
		State.RESULTS:
			if is_instance_valid(_finish_bar):
				_handle_card_press(view)
		State.CARD_INSPECTION:
			if _bulk or not _focused:
				return
			var focused_view = _cards[_selected]
			_return_to_fan(focused_view, view != focused_view)
			if view != focused_view:
				_handle_card_press(view)

## 背面点击只翻面，正面点击才放大
func _handle_card_press(view) -> void:
	if view == null or not is_instance_valid(view):
		return
	if view.is_revealed:
		_focus_card(view)
	else:
		_flip_in_place(view)

## 原地翻面：位置、大小、扇形排布都不动
func _flip_in_place(view) -> void:
	var idx := _cards.find(view)
	if idx < 0:
		return
	_selected = idx
	_focused = false
	view.set_live(true)
	for i in _cards.size():
		var other = _cards[i]
		other.set_dimmed(false)
		other.z_index = 10 + i
	view.z_index = 40
	state = State.CARD_FLIPPING
	_set_prompt("")
	_sfx("flip")
	var slow: bool = view.data != null and view.data.tier() >= 2
	if not reduced_motion and view.data != null and view.data.tier() >= 2:
		view.aura_tween(view.data.star_color(), 0.55, 0.18)
	view.reveal(not reduced_motion, 1.45 if slow else 1.0)

## 放大到中央检视（只有点已翻开的正面才会走到这）
func _focus_card(view) -> void:
	if view == null:
		return
	var idx := _cards.find(view)
	if idx < 0:
		return
	_selected = idx
	_focused = true
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	view.z_index = 40
	_world.move_child(view, _world.get_child_count() - 1)
	for i in _cards.size():
		var other = _cards[i]
		if other == view:
			continue
		other.set_dimmed(true)
		other.z_index = 10 + i
	state = State.CARD_INSPECTION
	_set_prompt("")
	if _finish_bar != null:
		_finish_bar.hide()
	var duration := 0.08 if reduced_motion else 0.19
	_focus_tween = _tw()
	_focus_tween.tween_property(view, "position", _focus_pos(), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_focus_tween.parallel().tween_property(view, "scale", Vector2.ONE * FOCUS_SCALE, duration)
	_focus_tween.parallel().tween_property(view, "rotation", 0.0, duration)
	_focus_tween.tween_callback(func() -> void:
		var bottom: float = _focus_pos().y + CARD_SIZE.y * FOCUS_SCALE
		view.set_price_visible(bottom + 52.0 < size.y)
		var remaining := _cards.size() - _revealed
		if remaining > 0:
			_set_prompt("还剩 %d 张未翻开" % remaining, "一键翻开"))

func _on_flip_completed(data) -> void:
	if state != State.CARD_FLIPPING:
		return
	if _selected < 0 or _selected >= _cards.size():
		return
	var view = _cards[_selected]
	if view == null or view.data != data:
		return
	state = State.RARITY_REVEAL
	_reveal_card = view
	var center: Vector2 = view.position + CARD_SIZE * 0.5
	match view.data.tier():
		0: _sfx("reveal_normal")
		1: _sfx("reveal_rare")
		2: _sfx("reveal_sr")
		_: _sfx("reveal_ssr")
	if view.data.tier() == 3:
		view.set_gold_frame(true)
	if reduced_motion:
		_on_reveal_finished()
		return
	_reveal.play(center, view.data.tier(), view.data.star_color(), view, _world)
	if view.data.tier() >= 2:
		_world.pivot_offset = center
		var zoom := _tw()
		zoom.tween_property(_world, "scale", Vector2.ONE * (1.055 if view.data.tier() == 3 else 1.025), 0.14)
		zoom.tween_property(_world, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _on_card_charge(data: Resource) -> void:
	if state != State.CARD_FLIPPING or _selected < 0 or _selected >= _cards.size():
		return
	var card = _cards[_selected]
	if card.data == data and data.tier() >= 3:
		_reveal.flash_charge(card.position + CARD_SIZE * 0.5, data.star_color())

func _on_tear_started() -> void:
	if state == State.WAIT_TEAR:
		state = State.TEARING
		_kill_float()
		_set_prompt("继续向右拖动，撕开卡包")
		_sfx("tear_start")

func _on_tear_cancelled() -> void:
	if state == State.TEARING:
		state = State.WAIT_TEAR
		if _hint_timer == null:
			_set_prompt(TEAR_PROMPT, TEAR_ACTION)

func _on_pack_torn() -> void:
	if state != State.TEARING and state != State.WAIT_TEAR:
		return
	state = State.PACK_OPENED
	_kill_float()
	_sfx("tear_done")
	_set_prompt("")
	if not reduced_motion:
		_tear_flare()
	var tw := _tw()
	tw.tween_interval(0.04)
	tw.tween_callback(_fly_cards)

func _tear_flare() -> void:
	if _pack == null:
		return
	var rev = RarityRevealScript.new()
	rev.z_index = 55
	_world.add_child(rev)
	rev.play(_pack.position + PACK_SIZE * 0.5, 2, _best_color(), null, _world, true)
	rev.finished.connect(rev.queue_free)

func _fly_cards() -> void:
	var from: Vector2 = _pack.position + PACK_SIZE * 0.5 if _pack != null else size * 0.5
	if _pack != null:
		_pack.hide()
	for i in _cards.size():
		var card = _cards[i]
		card.visible = true
		card.show_back_immediately()
		card.position = from - CARD_SIZE * 0.5
		card.scale = Vector2(0.4, 0.4)
		card.rotation = 0.0
		card.modulate = Color(1, 1, 1, 0)
		card.set_live(false)
		_card_puff(from + Vector2(randf_range(-34.0, 34.0), randf_range(-26.0, 26.0)), card.data.star_color() if card.data != null else Color.WHITE)
		var target := _fan_target(i, _cards.size())
		var tw := _tw()
		tw.tween_interval(0.07 * float(i))
		tw.tween_property(card, "position", target.pos, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "scale", Vector2(FAN_SCALE, FAN_SCALE), 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "rotation", target.rot, 0.42)
		tw.parallel().tween_property(card, "modulate", Color.WHITE, 0.22)
		if i == _cards.size() - 1:
			tw.tween_callback(_on_fly_done)

func _card_puff(at: Vector2, tint: Color) -> void:
	for i in 5:
		var dot := Panel.new()
		var sz := randf_range(6.0, 15.0)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(1.0, 0.98, 0.92, 1.0)
		st.set_corner_radius_all(int(sz * 0.5))
		st.shadow_color = Color(tint.r, tint.g, tint.b, 0.95)
		st.shadow_size = int(sz * 1.1)
		dot.add_theme_stylebox_override("panel", st)
		dot.size = Vector2(sz, sz)
		dot.position = at - Vector2(sz, sz) * 0.5
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.z_index = 6
		add_child(dot)
		var dir := Vector2(randf_range(-1.0, 1.0), randf_range(-0.4, 1.0)) * randf_range(34.0, 96.0)
		var tw := create_tween()
		tw.tween_property(dot, "position", dot.position + dir, 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(dot, "modulate", Color(1, 1, 1, 0.0), 0.42)
		tw.chain().tween_callback(dot.queue_free)

func _clear_children() -> void:
	_kill_tweens()
	_coins_left_to_show = 0
	_kill_float()
	if _hint_timer != null and _hint_timer.is_valid():
		_hint_timer.kill()
	_hint_timer = null
	_cancel_reveal_effects()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_cards.clear()
	_pack = null
	_reveal = null
	_finish_bar = null
	_stand_packs.clear()
	_dex_layer = null
	_dex_book = null
	_stand_bar = null
	_world = null
	_hint = null
	_action = null
	_exit_button = null
	_name_label = null
	_balance_label = null

func _clear_stage() -> void:
	_clear_children()
	state = State.IDLE
	_payload = null
	_stand = false
	_bulk = false
	_bulk_queue.clear()

func _on_replay() -> void:
	var style: String = _payload.pack_style if _payload != null else "normal"
	_clear_stage()
	opening_closed.emit()
	replay_requested.emit(style)

func _pack_home() -> Vector2:
	return size * 0.5 - PACK_SIZE * 0.5 + Vector2(0, -12)

func _focus_pos() -> Vector2:
	return size * 0.5 - CARD_SIZE * 0.5 - Vector2(0, 23)

func _fan_target(i: int, n: int) -> Dictionary:
	var center := size * 0.5 + Vector2(0, 6)
	var span := 210.0
	if n > 1:
		span = minf(210.0, (size.x * 0.9) / float(n - 1))
		span = maxf(span, 104.0)
	var ci := float(n - 1) * 0.5
	var dx := (float(i) - ci) * span
	var dy := absf(float(i) - ci) * 15.0
	var rot := deg_to_rad((float(i) - ci) * 4.0)
	return {
		"pos": center + Vector2(dx, dy) - CARD_SIZE * 0.5,
		"rot": rot,
	}

func _start_float() -> void:
	_kill_float()
	if _pack == null:
		return
	var home := _pack_home()
	_float_tween = create_tween().set_loops()
	_float_tween.tween_property(_pack, "position", home - Vector2(0, 5), 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_float_tween.tween_property(_pack, "position", home, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _kill_float() -> void:
	if _float_tween != null and _float_tween.is_valid():
		_float_tween.kill()
	_float_tween = null

func _tw() -> Tween:
	var t := create_tween()
	_tweens.append(t)
	return t

func _kill_tweens() -> void:
	for t in _tweens:
		if t != null and t.is_valid():
			t.kill()
	_tweens.clear()
	_focus_tween = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_relayout()

func _relayout() -> void:
	if state in [State.WAIT_SELECTION, State.CARD_INSPECTION, State.RESULTS]:
		if _focused and _selected >= 0 and _selected < _cards.size():
			var focus = _cards[_selected]
			focus.position = _focus_pos()
			for i in _cards.size():
				if i == _selected:
					continue
				var target := _fan_target(i, _cards.size())
				_cards[i].position = target.pos
		else:
			for i in _cards.size():
				var target := _fan_target(i, _cards.size())
				_cards[i].position = target.pos

func _exit_tree() -> void:
	_kill_tweens()
	_kill_float()
