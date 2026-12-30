extends Control
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const EconomyText = preload("res://scripts/garden_guard/s5_reward_text.gd")
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")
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

const PackReceipt = preload("res://scripts/card_pack/pack_receipt.gd")
const CardViewScript = preload("res://scripts/card_pack/card_view.gd")
const TearablePackScript = preload("res://scripts/card_pack/tearable_pack.gd")
const RarityRevealScript = preload("res://scripts/card_pack/rarity_reveal.gd")
const DexBook = preload("res://scripts/garden_guard/s5_card_dex_book.gd")
const M19Book = preload("res://scripts/garden_guard/m19/collection_book.gd")
const M19PackView = preload("res://scripts/card_pack/m19_pack_view.gd")
const M19Notes = preload("res://scripts/card_pack/m19_pack_notes.gd")
const AlbumEntry = preload("res://scripts/card_pack/m19_album_entry.gd")
const CardData = preload("res://scripts/card_pack/card_data.gd")
const CoinIcon = preload("res://scripts/card_pack/coin_icon.gd")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
const CabinetSounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const ResourceFloat = preload("res://scripts/garden_guard/s5_resource_float.gd")
const NoticeStyle = preload("res://scripts/garden_guard/s5_notice_style.gd")
const RewardStyle = preload("res://scripts/card_pack/reward_style.gd")
const RewardParticles = preload("res://scripts/card_pack/reward_particles.gd")
const PackAudioScript = preload("res://scripts/card_pack/pack_audio.gd")
const ResultLightShader = preload("res://scripts/card_pack/shaders/result_light.gdshader")
const FontUI = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")

const CARD_SIZE := Vector2(280, 392)
const PACK_SIZE := Vector2(240, 340)
const STAND_PACK_SCALE := 0.82
const STAND_PACK_RISE := 22.0
const STAND_TEXT_GAP := 14.0
const FAN_SCALE := 0.72
const FLY_STAGGER := 0.05
const FLY_TIME := 0.39
const TEAR_PROMPT := "按住鼠标左键，在任意位置向右拖动"
const TEAR_ACTION := "撕开卡包"
const RESULT_CUES := ["", "", "win", "jackpot", "fruit_win"]
static var _cabinet_sounds := CabinetSounds.new()
static var _pack_audio := PackAudioScript.new()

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
var _pack_coins_left := 0
var _reward_header: Control
var _reward_title: Label
var _reward_number: Label
var _reward_line: HBoxContainer
var _reward_details: Label
var _reward_fx: Control
var _value_queue: Array = []
var _price_tweens: Array[Tween] = []
var _value_tween: Tween
var _wallet_tween: Tween
var _result_light_tween: Tween
var _running_total := 0
var _pending_wallet := -1
var _best_value_index := -1
var _instant_rewards := false
var _last_value_sound_ms := -1000
var _flip_queue: Array = []
var _action: Button
var _exit_button: Button
## 选包台：三档 tab + 卡包下方的价格行
var _stand := false
var _transaction_in_flight := false
var _album_badge_seen := false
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

func _pack_sfx(clip_name: String, pitch: float = 1.0) -> void:
	if cabinet_sound_hook.is_valid():
		cabinet_sound_hook.call(_pack_audio.clip(clip_name), pitch)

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
## items 由购买方提供价格、概率、卡片价值和保底展示数据。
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
	_album_badge_seen = false
	_revealed = 0
	_selected = -1
	_reveal_card = null
	_focused = false
	_instant_rewards = false
	_running_total = 0
	_best_value_index = -1
	_last_value_sound_ms = -1000

func is_busy() -> bool:
	return state != State.IDLE

func skip_to_results() -> void:
	if _payload == null:
		return
	if _revealed == _cards.size() and _finished_ids.has(_payload.pack_id):
		_stop_reward_motion()
		_cancel_reveal_effects()
		_snap_prices()
		_show_reward_summary(_received_value() - _pack_cost(), true)
		_action.hide()
		return
	if state == State.RESULTS:
		return
	_instant_rewards = true
	_kill_tweens()
	_stop_reward_motion()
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
	PackReceipt.place_mat(_world)
	_build_reward_header()

	if _stand:
		_build_stand_packs()
	else:
		_build_pack(_pack_style(), _pack_glow())

	_reveal = RarityRevealScript.new()
	_reveal.z_index = 60
	_world.add_child(_reveal)

	if _stand:
		_build_stand_bar()
		_set_prompt("选择一档卡包", "撕开卡包")
	else:
		_make_cards()
		_set_prompt("正在取出卡包…")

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
		pack.stand_selectable = true
		pack.glow_color = _style_glow(pack.style)
		pack.z_index = 5
		_world.add_child(pack)
		pack.pivot_offset = PACK_SIZE * 0.5
		pack.scale = Vector2.ONE * STAND_PACK_SCALE
		var cx: float = size.x * 0.5 + (float(i) - (float(n) - 1.0) * 0.5) * gap
		pack.position = Vector2(cx, cy) - PACK_SIZE * 0.5
		pack.clicked.connect(_pick_stand.bind(i))
		pack.stand_hovered.connect(_on_stand_hovered)
		pack.tear_started.connect(_on_tear_started)
		pack.tear_step.connect(_on_tear_step)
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
	if is_instance_valid(_dex_layer) or _transaction_in_flight:
		return
	if not _stand or _pack != null or state != State.WAIT_TEAR:
		return
	if index < 0 or index >= _stand_packs.size():
		return
	_stand_index = index
	_transaction_in_flight = true
	var result: Dictionary = buy_hook.call(_pack_style()) if buy_hook.is_valid() else {}
	_transaction_in_flight = false
	var payload: Resource = result.get("payload")
	if payload == null or not payload.is_valid():
		_stand_feedback(str(result.get("error", "暂时不能开包")))
		return
	_payload = payload
	_album_badge_seen = false
	state = State.PACK_ENTER
	_set_prompt("")
	# 包一放大就会压到价格牌上，选中瞬间就收掉，不等动画
	if _stand_bar != null:
		_stand_bar.hide()
	_kill_tweens()
	_kill_float()
	var chosen = _stand_packs[index]
	_pack = chosen
	chosen.stand_selectable = false
	# Keep theme glow only — never spoil best star before the player flips!
	_pack.set_glow_color(_style_glow(chosen.style))
	_make_cards()
	_show_pack_cost()
	for i in _stand_packs.size():
		var other = _stand_packs[i]
		if other == chosen:
			continue
		other.stand_selectable = false
		other.input_enabled = false
		var tw := create_tween()
		tw.tween_property(other, "modulate", Color(1, 1, 1, 0), 0.22)
		tw.parallel().tween_property(other, "scale", Vector2(0.55, 0.55), 0.22)
		tw.parallel().tween_property(other, "position:y", other.position.y + 70.0, 0.22)
		tw.tween_callback(other.hide)
	var home := _pack_home()
	var tw2 := _tw()
	tw2.tween_property(chosen, "position", home, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(chosen, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_callback(_on_stand_picked)

func _on_stand_picked() -> void:
	if _pack == null or state not in [State.PACK_ENTER, State.WAIT_TEAR]:
		return
	_pack.input_enabled = true
	_pack.drag_area = self
	_pack.drag_exclusions.assign([_action, _exit_button])
	# The embedded cabinet also owns a toolbar and a slider. The full-table
	# tear gesture runs before GUI picking, so yield to those controls too.
	for path in ["ArcadeToolbar", "ArcadeVolumeSettings"]:
		var overlay := get_parent().get_node_or_null(path) as Control
		if overlay != null:
			_pack.drag_exclusions.append(overlay)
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
	_pack.tear_step.connect(_on_tear_step)
	_pack.tear_cancelled.connect(_on_tear_cancelled)
	_pack.tear_completed.connect(_on_pack_torn)

func _make_cards() -> void:
	if _payload == null:
		return
	for old in _cards:
		if is_instance_valid(old):
			old.queue_free()
	_cards.clear()
	var new_ids: Array = _payload.meta.get("new_ids", [])
	for i in _payload.cards.size():
		var view = M19PackView.new() if M19Notes.current() else CardViewScript.new()
		view.visible = false
		view.z_index = 10 + i
		view.motion_enabled = not reduced_motion
		view.defer_price_reveal = true
		_world.add_child(view)
		view.configure(_payload.cards[i])
		view.set_new_copy(String(view.data.card_id) in new_ids)
		view.style_price(RewardStyle.CARD_FONT[RewardStyle.card_tier(view.data.coin_value, _pack_cost(), view.data.star)])
		view.clicked.connect(_on_card_clicked)
		view.card_hovered.connect(_on_card_hovered)
		view.flip_completed.connect(_on_flip_completed)
		view.charge_started.connect(_on_card_charge)
		_cards.append(view)

func _pack_style() -> String:
	if _stand and not _stand_items.is_empty():
		return str(_stand_items[clampi(_stand_index, 0, _stand_items.size() - 1)].get("style", "normal"))
	return _payload.pack_style if _payload != null else "normal"

func _pack_glow() -> Color:
	# Theme accent only; never reveal card rarity before flipping.
	return _style_glow(_pack_style())

func _style_glow(style: String) -> Color:
	var conf: Dictionary = TearablePackScript.PACK_STYLES.get(style, {})
	return conf.get("accent", Color("ffe08a"))

func set_coin_balance(coins: int) -> void:
	_coin_balance = coins
	var show_balance := coins >= 0 and not is_instance_valid(_dex_layer)
	if is_instance_valid(_balance_label):
		_balance_label.visible = show_balance
		var text := "金币 %s" % CoinFormat.format(coins - _coins_left_to_show - _pack_coins_left)
		if _balance_label.text != text:
			_balance_label.text = text
	var balance_icon := get_node_or_null("CardPackBalanceIcon")
	if balance_icon != null:
		balance_icon.visible = show_balance

func _build_backdrop() -> void:
	var gradient := Gradient.new()
	# 林中宝库暖褐底色，与 V2 手账卡包界面和主线木/麦色接上。
	gradient.set_color(0, Color("7a5a40"))
	gradient.set_color(1, Color("3b2a1f"))
	gradient.add_point(.56, Color("594030"))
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
	# 宝库的环境光：一盏暖灯从架子上方打下来，桌面下沿压暗，避免整片死色。
	var lamp := Gradient.new()
	lamp.set_color(0,Color(1, .82, .55, .16))
	lamp.set_color(1,Color(1, .82, .55, 0))
	var glow := GradientTexture2D.new()
	glow.width = 512
	glow.height = 256
	glow.gradient = lamp
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5,.18)
	glow.fill_to = Vector2(1,1)
	var light := TextureRect.new()
	light.name = "CardTableLight"
	light.texture = glow
	light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(light)
	var shelf := ColorRect.new()
	shelf.name = "CardTableShelf"
	shelf.color = Color(.05, .08, .07, .55)
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shelf.offset_top = -6
	shelf.offset_bottom = 0
	add_child(shelf)
	_name_label = _label(23,Color("f8dfaa"))
	_name_label.text = "萝卜卡包" if _stand or _payload == null else str(_payload.meta.get("title","萝卜卡包"))
	_name_label.position = Vector2(32,22)
	add_child(_name_label)
	_balance_label = _label(22 if _dex_large_text else 20, Kit.COIN_LIGHT)
	_balance_label.name = "CardPackBalance"
	var coin_icon_tex := Kit.Journal.texture("color/coin")
	if coin_icon_tex != null:
		var coin_badge := TextureRect.new()
		coin_badge.name = "CardPackBalanceIcon"
		coin_badge.texture = coin_icon_tex
		coin_badge.position = Vector2(32, 62)
		coin_badge.size = Vector2(20, 20)
		coin_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(coin_badge)
		_balance_label.position = Vector2(58, 60)
	else:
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
	_action = _button("撕开卡包", _advance, true)
	_action.name = "PackAction"
	_action.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_action.offset_left = -102
	_action.offset_top = -75
	_action.offset_right = 102
	_action.offset_bottom = -27
	_action.z_index = 75
	add_child(_action)

	_exit_button = _button("退出小游戏", close_opening, false, "color/exit")
	_exit_button.name = "CardPackExit"
	_exit_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_exit_button.offset_left = -166.0
	_exit_button.offset_right = -26.0
	_exit_button.offset_top = 22.0
	_exit_button.offset_bottom = 62.0
	add_child(_exit_button)

func _mount_album_entry(host:Control, key:String) -> void:
	var entry := AlbumEntry.new()
	entry.name = key
	host.add_child(entry)
	entry.setup(_profile_fn.call() if _profile_fn.is_valid() else {}, _dex_large_text)
	entry.pressed.connect(_on_dex)
	entry.dock(self)

## 卡包下方的文字可点击查看概率与卡片价值。
func _build_stand_bar() -> void:
	_stand_bar = Control.new()
	_stand_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stand_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stand_bar.z_index = 70
	add_child(_stand_bar)
	if M19Notes.current():
		_mount_album_entry(_stand_bar, "M19BrowseStandAlbum")

	_coin_tex = CoinIcon.texture()
	var n := _stand_items.size()
	var gap := 300.0
	var pack_bottom := _pack_home().y + PACK_SIZE.y * (1.0 + STAND_PACK_SCALE) * 0.5 - STAND_PACK_RISE
	for i in n:
		var item: Dictionary = _stand_items[i]
		var cx: float = size.x * 0.5 + (float(i) - (float(n) - 1.0) * 0.5) * gap
		var details_button := _button("", _show_pack_odds.bind(item))
		details_button.name = "PackOdds_" + str(item.style)
		details_button.tooltip_text = "查看%s的概率与卡片价值" % item.name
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

		var title := _label(18, Color("fbf0d6"))
		title.text = str(item.get("name", ""))
		box.add_child(title)

		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 7)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(line)

		var value := _label(34, Kit.COIN_LIGHT)
		value.text = CoinFormat.format(int(item.get("price", 0)))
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

		var rate := _label(13, Color("fff4d8"))
		rate.name = "PackRate"
		rate.text = "五星 %.1f%%/张 · 本包 %.1f%%" % [100.0 * item.card_five, 100.0 * item.next_five]
		box.add_child(rate)

		var pity_line := _label(13, Color("f8e7b8"))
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
	var paper_style := Kit.Journal.style("panel_paper")
	if paper_style != null:
		var copy := paper_style.duplicate() as StyleBoxTexture
		copy.content_margin_left = 26
		copy.content_margin_right = 26
		copy.content_margin_top = 20
		copy.content_margin_bottom = 22
		card.add_theme_stylebox_override("panel", copy)
	else:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color("f6eedc")
		panel.border_color = Color("b6955e")
		panel.set_border_width_all(2)
		panel.set_corner_radius_all(14)
		panel.set_content_margin_all(22)
		card.add_theme_stylebox_override("panel", panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)

	var plaque_wrap := PanelContainer.new()
	plaque_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var plaque_style := Kit.Journal.style("plaque_wood")
	if plaque_style != null:
		var pcopy := plaque_style.duplicate() as StyleBoxTexture
		pcopy.content_margin_left = 24
		pcopy.content_margin_right = 24
		pcopy.content_margin_top = 6
		pcopy.content_margin_bottom = 8
		plaque_wrap.add_theme_stylebox_override("panel", pcopy)
	box.add_child(plaque_wrap)
	var title := _label(22, Color("fff9ea"))
	title.text = "%s · %s 金币" % [item.name, CoinFormat.format(item.price)]
	plaque_wrap.add_child(title)

	var table_wrap := PanelContainer.new()
	var card_style := Kit.Journal.style("panel_card")
	if card_style != null:
		var tcopy := card_style.duplicate() as StyleBoxTexture
		tcopy.content_margin_left = 22
		tcopy.content_margin_right = 22
		tcopy.content_margin_top = 12
		tcopy.content_margin_bottom = 12
		table_wrap.add_theme_stylebox_override("panel", tcopy)
	box.add_child(table_wrap)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 42)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table_wrap.add_child(grid)
	for heading in ["星级", "基础抽取概率", "基础价值"]:
		var label := _label(15, Color("7d654b"))
		label.text = heading
		grid.add_child(label)
	for i in item.probabilities.size():
		var legendary: bool = i == item.probabilities.size() - 1
		for cell in ["%d★" % (i + 1), "%.1f%%" % (100.0 * item.probabilities[i]), "%s 金币" % CoinFormat.format(item.pay[i])]:
			var ink := Color("b45a28") if legendary else (Kit.COIN_INK if cell.ends_with("金币") else Kit.Journal.INK)
			var label := _label(16, ink)
			label.text = cell
			grid.add_child(label)

	var notes_wrap := PanelContainer.new()
	var well_style := Kit.Journal.style("panel_well")
	if well_style != null:
		var ncopy := well_style.duplicate() as StyleBoxTexture
		ncopy.content_margin_left = 18
		ncopy.content_margin_right = 18
		ncopy.content_margin_top = 12
		ncopy.content_margin_bottom = 12
		notes_wrap.add_theme_stylebox_override("panel", ncopy)
	box.add_child(notes_wrap)

	var notes := _label(15, Color("5a4432"))
	notes.name = "PackOddsNotes"
	notes.text = ("每包必出 %d 张不同角色；单包自然出五星概率 %.2f%%，计入保底综合约 %.2f%%。\n"
		+ "各档卡包独立计数：已连续 %d 包未出五星，最多再开 %d 包必出五星。\n"
		+ "若全为一星，会随机将其中 1 张升至 %d 星；首次收录的新卡价值 ×%s（向上取整）。\n"
		+ "重复卡长期回收率 %.2f%%（含升星与保底）；集齐图鉴每页额外奖励星级 × %s 金币。") % [
			item.card_count, 100.0 * item.pack_five, 100.0 * item.five_star, item.missed, item.pity - item.missed,
			item.floor_star, str(item.first_ratio), 100.0 * item.rtp, CoinFormat.format(item.page_reward)]

	notes_wrap.add_child(notes)
	var close := _button("关闭", close_pack_odds, false)
	close.name = "PackOddsClose"
	close.focus_next = NodePath(".")
	close.focus_previous = NodePath(".")
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size = Vector2(116, 40)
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
	_hint_timer.tween_interval(3.4)
	_hint_timer.tween_callback(func() -> void:
		_hint_timer = null
		if state == State.WAIT_TEAR and _payload == null:
			_set_prompt("点一个卡包")
		elif state == State.RESULTS:
			_set_prompt(""))

func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",FontUI)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	return label

func _button(title: String, handler: Callable, primary: bool = false, icon_id: String = "") -> Button:
	var button := Button.new()
	button.text = title
	button.z_index = 75
	button.add_theme_font_override("font", FontUI)
	button.add_theme_font_size_override("font_size", 17)
	var family := "btn_primary_" if primary else "btn_secondary_"
	var styled := false
	for state in Kit.Journal.STATES:
		var base := Kit.Journal.style(family + state)
		if base != null:
			styled = true
			var copy := base.duplicate() as StyleBoxTexture
			copy.content_margin_left = 14
			copy.content_margin_right = 14
			copy.content_margin_top = 4
			copy.content_margin_bottom = 6
			button.add_theme_stylebox_override(state, copy)
	if styled:
		if button.has_theme_stylebox_override("pressed"):
			button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
		button.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(10))
		var ink := Color("fffdf6") if primary else Kit.Journal.INK
		for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(slot, ink)
		button.add_theme_color_override("font_disabled_color", Color("8a7c6c"))
	else:
		for mode in ["normal", "hover", "pressed", "focus"]:
			var outline := StyleBoxFlat.new()
			outline.bg_color = Color.TRANSPARENT if mode == "focus" else Color("3e6559") if mode == "hover" else Color("263f3a")
			outline.border_color = Color("f8dfaa") if mode == "focus" else Color("83a594")
			outline.set_border_width_all(1)
			outline.set_corner_radius_all(8)
			button.add_theme_stylebox_override(mode, outline)
		button.add_theme_color_override("font_color", Color("f6ecd8"))
		button.add_theme_color_override("font_hover_color", Color("ffffff"))
		button.add_theme_color_override("font_pressed_color", Color("e8d8b0"))
		button.add_theme_color_override("font_disabled_color", Color("9aa89e"))
		button.add_theme_color_override("font_focus_color", Color("f6ecd8"))
	if not icon_id.is_empty():
		var icon_tex := Kit.Journal.texture(icon_id)
		if icon_tex != null:
			button.icon = icon_tex
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 18)
			button.add_theme_constant_override("h_separation", 6)
	button.pressed.connect(handler)
	return button

func _advance() -> void:
	if is_instance_valid(_dex_layer):
		return
	match state:
		State.WAIT_TEAR:
			if not is_instance_valid(_pack) or not _pack.input_enabled or _payload == null:
				return
			_pack.auto_tear()
		State.WAIT_SELECTION:
			_reveal_all()
		State.CARD_FLIPPING, State.RARITY_REVEAL:
			if _action.visible:
				skip_to_results()
		State.CARD_INSPECTION:
			if _focused and _revealed < _cards.size():
				_return_to_fan(_cards[_selected], true)
				_reveal_all()
		State.RESULTS:
			if _finished_ids.has(_payload.pack_id):
				skip_to_results()
			else:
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
func _reveal_all() -> void:
	_bulk = true
	_bulk_queue = _cards.filter(func(card): return not card.is_revealed)
	_bulk_step()

func _bulk_step() -> void:
	if _bulk_queue.is_empty():
		_bulk = false
		_show_results()
		return
	_flip_in_place(_bulk_queue.pop_front())

func _cancel_reveal_effects() -> void:
	_bulk = false
	_bulk_queue.clear()
	if is_instance_valid(_reveal):
		_reveal.cancel()

func _on_reveal_finished() -> void:
	if state != State.RARITY_REVEAL or not is_instance_valid(_reveal_card):
		return
	var view = _reveal_card
	_reveal_card = null
	_revealed += 1
	_finish_card_face(view)
	view.z_index = 10 + _selected
	_selected = -1
	_reveal_card_value(view)
	if _bulk:
		if reduced_motion:
			_bulk_step()
		else:
			_tw().tween_callback(_bulk_step).set_delay(RewardStyle.BULK_STEP_GAP)
	else:
		_on_fly_done()

func _finish_card_face(view) -> void:
	view.set_live(not reduced_motion)
	if view.data.tier() >= 3:
		view.set_gold_frame(true)

func _update_fan_hover() -> void:
	var enabled := state in [State.WAIT_SELECTION, State.RESULTS] and not is_instance_valid(_dex_layer)
	for card in _cards:
		card.set_fan_hover_enabled(enabled and (card.is_revealed or state == State.WAIT_SELECTION))

func _return_to_fan(view, instant: bool = false) -> void:
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	view.set_price_visible(true)
	view.end_inspection()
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
		if _pending_wallet >= 0 or _wallet_tween != null:
			_set_prompt("", "跳过动画")
		_update_fan_hover()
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
		card.set_fan_hover_enabled(false)
		if not card.is_revealed:
			card.set_live(true)
			card.show_back_immediately()
			card.reveal(false)
		card.show()
		card.set_dimmed(false)
		card.end_inspection()
		_finish_card_face(card)
		if _instant_rewards:
			card.set_price_amount(card.data.coin_value)
			card.set_price_emphasis(1.0)
			card.set_price_visible(true)
		var target := _fan_target(i, _cards.size())
		card.position = target.pos
		card.scale = Vector2.ONE * FAN_SCALE
		card.rotation = target.rot
		card.z_index = 10 + i
		_world.move_child(card, _world.get_child_count() - 1)
	_highlight_best_value()
	_reward_header.show()
	_pack.input_enabled = false
	_pack.hide()
	_action.hide()
	_hint.hide()
	_update_fan_hover()
	_finish_opening()

func _finish_opening() -> void:
	if _payload == null or state != State.RESULTS or _transaction_in_flight:
		return
	if _finished_ids.has(_payload.pack_id):
		_stop_reward_motion()
		_snap_prices()
		_show_reward_summary(_received_value() - _pack_cost(), true)
		_show_finish_bar()
		return
	var amount := int(_payload.meta.get("coins_awarded", _pack_value()))
	if settle_hook.is_valid():
		# The hook may refresh the real wallet synchronously while saving.
		_pack_coins_left = _pack_value() if not _instant_rewards and not reduced_motion else 0
		_transaction_in_flight = true
		amount = settle_hook.call(_payload)
		_transaction_in_flight = false
		if amount < 0:
			_pack_coins_left = 0
			set_coin_balance(_coin_balance)
			_set_prompt("金币尚未入账，请重试保存", "重试结算", true)
			if _value_queue.is_empty() and _value_tween == null:
				_show_reward_summary(_pack_value(), false)
			return
		_payload.meta.coins_awarded = amount
	_finished_ids[_payload.pack_id] = true
	_pending_wallet = amount
	if _instant_rewards or reduced_motion:
		_pack_coins_left = 0
	else:
		_pack_coins_left = amount if _coin_balance >= 0 else 0
	set_coin_balance(_coin_balance)
	_hint.hide()
	_action.hide()
	_show_finish_bar()
	if _value_queue.is_empty() and _value_tween == null:
		_present_final_rewards()
	if not _instant_rewards and not reduced_motion:
		_set_prompt("", "跳过动画")
	opening_finished.emit(_payload.pack_id, _payload.cards)

func _pack_cost() -> int:
	return int(_payload.meta.get("price", 0))

func _pack_value() -> int:
	var total := 0
	for card in _payload.cards:
		total += int(card.coin_value)
	return total

func _received_value() -> int:
	return int(_payload.meta.get("coins_awarded", _pack_value()))

func _build_reward_header() -> void:
	_reward_header = VBoxContainer.new()
	_reward_header.name = "CardPackValue"
	_reward_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_header.z_index = 64
	_reward_header.add_theme_constant_override("separation", -1)
	add_child(_reward_header)
	_reward_header.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	# 结算明细有三段数字，440 宽塞不下；给足宽度并允许换行。
	_reward_header.offset_left = -300.0
	_reward_header.offset_right = 300.0
	_reward_header.offset_top = 8.0
	_reward_header.hide()

	_reward_title = _label(19 if _dex_large_text else 17, Color("f2dfb5"))
	_reward_title.name = "ValueTitle"
	_reward_header.add_child(_reward_title)
	_reward_line = HBoxContainer.new()
	_reward_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_line.alignment = BoxContainer.ALIGNMENT_CENTER
	_reward_line.add_theme_constant_override("separation", 8)
	_reward_header.add_child(_reward_line)
	_reward_number = _label(35, Kit.COIN_LIGHT)
	_reward_number.name = "ValueAmount"
	var bold := FontVariation.new()
	bold.base_font = FontUI
	bold.variation_embolden = 0.75
	_reward_number.add_theme_font_override("font", bold)
	_reward_number.add_theme_constant_override("outline_size", 6)
	_reward_number.add_theme_color_override("font_outline_color", Color("352410"))
	_reward_line.add_child(_reward_number)
	var coin := CoinIcon.make(24)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reward_line.add_child(coin)
	_reward_details = _label(16 if _dex_large_text else 14, Kit.COIN_LIGHT)
	_reward_details.name = "ValueDetails"
	_reward_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_header.add_child(_reward_details)
	_reward_fx = RewardParticles.new()
	_reward_fx.name = "CardPackCoins"
	_reward_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_fx.z_index = 63
	add_child(_reward_fx)

func _show_reward_summary(amount: int, final: bool) -> void:
	if final:
		if not _reward_header is PackReceipt:
			var receipt := PackReceipt.new()
			_reward_header.name = "PackRunningValue"
			add_child(receipt)
			receipt.mount(_reward_title, _reward_line, _reward_number, _reward_details, _dex_large_text)
			remove_child(_reward_header)
			_reward_header.queue_free()
			_reward_header = receipt
		var new_count: int = _payload.meta.get("new_ids", []).size() if _payload != null else 0
		var best_star := _best_star()
		(_reward_header as PackReceipt).present(amount, EconomyText.net_title(amount, "金币"), _signed(amount),
			CoinFormat.format(_received_value()), CoinFormat.format(_pack_value()), CoinFormat.format(_pack_cost()),
			CoinFormat.format(_coin_balance) if _coin_balance >= 0 else "", new_count, best_star)
		return
	var net := amount - _pack_cost()
	var details := "开包花费 %s   ·   预计净收益 %s" % [CoinFormat.format(_pack_cost()), _signed(net)]
	_reward_number.text = CoinFormat.format(amount)
	_reward_title.text = "卡片总价值"
	# 明细每帧都要跟上计数，否则滚动过程中金额会停在旧值上。
	if _reward_details.text != details:
		_reward_details.text = details

func _signed(amount: int) -> String:
	return ("+" if amount > 0 else "") + CoinFormat.format(amount)

func _reveal_card_value(card) -> void:
	var value: int = card.data.coin_value
	var tier := RewardStyle.card_tier(value, _pack_cost(), card.data.star)
	var roll: float = RewardStyle.CARD_ROLL[tier]
	card.set_price_amount(0 if roll > 0.0 and not reduced_motion else value)
	card.set_price_visible(true)
	if reduced_motion:
		_running_total += value
		_show_reward_summary(_running_total, false)
		return
	card.set_price_emphasis(0.8)
	var item := {"card": card, "value": value, "tier": tier, "ready": false, "fast": _bulk and tier < 2}
	_value_queue.append(item)
	var pop := create_tween()
	_price_tweens.append(pop)
	if roll > 0.0:
		pop.tween_method(func(shown: float) -> void: card.set_price_amount(roundi(shown)), 0.0, float(value), roll).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		pop.parallel().tween_method(card.set_price_emphasis, 0.8, 1.0, roll)
	pop.tween_method(card.set_price_emphasis, 1.0 if roll > 0.0 else 0.8, RewardStyle.CARD_PEAK[tier], RewardStyle.CARD_POP_UP)
	pop.tween_callback(func() -> void:
		_value_sound(tier)
		item.ready = true
		if _value_tween == null:
			_transfer_next_value())
	pop.tween_method(card.set_price_emphasis, RewardStyle.CARD_PEAK[tier], 1.0, RewardStyle.CARD_POP_DOWN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _value_sound(tier: int) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_value_sound_ms >= 145 or tier == 2:
		_cabinet_sfx("coin_count", 1.08 + tier * 0.12)
		_last_value_sound_ms = now

func _transfer_next_value() -> void:
	_value_tween = null
	if _value_queue.is_empty():
		if _pending_wallet >= 0:
			_present_final_rewards()
		elif state == State.RESULTS:
			if _finished_ids.has(_payload.pack_id):
				_show_reward_summary(_received_value() - _pack_cost(), true)
			else:
				_show_reward_summary(_pack_value(), false)
		return
	if not _value_queue.front().ready:
		return
	var item: Dictionary = _value_queue.pop_front()
	var tier: int = item.tier
	var from := func() -> Vector2: return _to_reward_space(item.card.price_center())
	var to := _reward_target.bind(_reward_number)
	var speed := 0.78 if item.fast else 1.0
	var duration: float = RewardStyle.TRANSFER_TIME[tier] * speed
	var count_time: float = RewardStyle.COUNT_TIME[tier] * speed
	var tw := create_tween()
	_value_tween = tw
	tw.tween_callback(func() -> void: _reward_fx.fly(from, to, RewardStyle.CARD_SPARKS[tier], false))
	tw.tween_method(_reward_fx.flight_progress, 0.0, 1.0, duration)
	if tier > 0:
		tw.parallel().tween_callback(_reward_fx.halo.bind(from, 0.38 + tier * 0.15))
		tw.parallel().tween_method(_reward_fx.halo_progress, 0.0, 1.0, duration)
	var total := _running_total + int(item.value)
	tw.tween_method(func(n: float) -> void: _show_reward_summary(roundi(n), false), float(_running_total), float(total), count_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if tier == 2:
		tw.parallel().tween_callback(_reward_fx.halo.bind(to, 0.36))
		tw.parallel().tween_method(_reward_fx.halo_progress, 0.0, 1.0, count_time)
	var peak := 1.04 + tier * 0.035
	tw.parallel().tween_method(_pulse_reward_number, 1.0, peak, count_time)
	tw.tween_method(_pulse_reward_number, peak, 1.0, 0.09)
	tw.tween_callback(func() -> void:
		_running_total = total
		_transfer_next_value())

func _pulse_reward_number(factor: float) -> void:
	_reward_number.pivot_offset = _reward_number.size * 0.5
	_reward_number.scale = Vector2.ONE * factor
	var color := _reward_number.get_theme_color("font_color")
	_reward_number.modulate = Color.WHITE if factor <= 1.0 else Color.WHITE.lerp(color.lightened(0.75), 0.35)

func _present_final_rewards() -> void:
	var amount := _pending_wallet
	_pending_wallet = -1
	var net := amount - _pack_cost()
	var tier := RewardStyle.profit_tier(net, _pack_cost())
	_show_reward_summary(net, true)
	if _instant_rewards or reduced_motion:
		if tier >= RewardStyle.Profit.SMALL:
			_sfx("results")
		return

	_reward_header.modulate.a = 0.65
	var tw := create_tween()
	_wallet_tween = tw
	tw.tween_property(_reward_header, "modulate:a", 1.0, 0.15)
	var net_roll: float = RewardStyle.NET_ROLL[tier]
	if net_roll > 0.0:
		_reward_number.text = "0"
		tw.parallel().tween_method(func(shown: float) -> void: _reward_number.text = _signed(roundi(shown)), 0.0, float(net), net_roll).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if tier >= RewardStyle.Profit.EVEN:
		var peak := 1.04 + (tier - RewardStyle.Profit.EVEN) * 0.045
		tw.parallel().tween_method(_pulse_reward_number, peak, 1.0, 0.19).set_delay(net_roll)
	if tier >= RewardStyle.Profit.SMALL:
		tw.tween_callback(_play_profit_sound.bind(tier))
		tw.parallel().tween_callback(_spawn_result_light.bind(tier))
	else:
		tw.tween_callback(_pack_sfx.bind("receipt_soft", 1.0))
		if _best_star() >= 5:
			tw.parallel().tween_callback(_spawn_result_light.bind(RewardStyle.Profit.HIGH))
	if tier >= RewardStyle.Profit.HIGH:
		tw.parallel().tween_callback(_reward_fx.halo.bind(_reward_target.bind(_reward_number), 0.75 if tier == RewardStyle.Profit.EXCEPTIONAL else 0.35))
		tw.parallel().tween_method(_reward_fx.halo_progress, 0.0, 1.0, 0.30)
	if amount <= 0 or _coin_balance < 0:
		tw.tween_callback(_finish_reward_motion)
		return
	var source := _reward_target.bind(_reward_number)
	var target := _reward_target.bind(_balance_label)
	tw.tween_callback(_reward_fx.fly.bind(source, target, RewardStyle.WALLET_COINS[tier], true))
	var count_time: float = RewardStyle.WALLET_TIME[tier]
	var previous := {"shown": 0, "time": -1.0}
	tw.tween_method(func(progress: float) -> void:
		_reward_fx.flight_progress(progress)
		var arriving: float = _reward_fx.arriving_fraction(progress)
		var shown := roundi(amount * arriving)
		var elapsed := progress * count_time
		if CoinCount.should_tick(previous.shown, shown, amount, elapsed - previous.time):
			_cabinet_sfx("coin_count", CoinCount.tick_pitch(shown, amount))
			previous.time = elapsed
		previous.shown = shown
		_pack_coins_left = amount - shown
		set_coin_balance(_coin_balance)
	, 0.0, 1.0, count_time)
	tw.tween_callback(func() -> void:
		_pack_coins_left = 0
		set_coin_balance(_coin_balance)
		_reward_fx.halo(target, 0.28 if tier == RewardStyle.Profit.LOSS else 0.52)
		_balance_label.pivot_offset = _balance_label.size * 0.5)
	tw.tween_method(_reward_fx.halo_progress, 0.0, 1.0, 0.23)
	tw.parallel().tween_property(_balance_label, "scale", Vector2.ONE, 0.23).from(Vector2.ONE * 1.08)
	tw.parallel().tween_property(_balance_label, "modulate", Color.WHITE, 0.23).from(Color("ffe7a5"))
	tw.tween_callback(_finish_reward_motion)

func _finish_reward_motion() -> void:
	_wallet_tween = null
	if state == State.RESULTS:
		_action.hide()

func _play_profit_sound(tier: int) -> void:
	if cabinet_sound_hook.is_valid():
		_cabinet_sfx(RESULT_CUES[tier])
	else:
		_sfx("results")

func _to_reward_space(point: Vector2) -> Vector2:
	return _reward_fx.get_global_transform().affine_inverse() * point

func _reward_target(control: Control) -> Vector2:
	return _to_reward_space(control.get_global_transform() * (control.size * 0.5))

func _highlight_best_value() -> void:
	var best := 0
	var best_star := 1
	for i in _cards.size():
		var value: int = _cards[i].data.coin_value
		if value > best:
			best = value
			best_star = _cards[i].data.star
			_best_value_index = i
	if RewardStyle.card_tier(best, _pack_cost(), best_star) == 0:
		_best_value_index = -1
	if _best_value_index >= 0:
		var card = _cards[_best_value_index]
		card.position = _fan_target(_best_value_index, _cards.size()).pos
		card.style_price(RewardStyle.CARD_FONT[RewardStyle.card_tier(best, _pack_cost(), best_star)], true)
		card.set_aura(RewardStyle.GOLD, 0.32)

func _spawn_result_light(profit_tier: int) -> void:
	if reduced_motion or _instant_rewards or not is_inside_tree():
		return
	var existing := get_node_or_null("CardPackResultLight")
	if existing != null:
		remove_child(existing)
		existing.queue_free()
	var fx := ColorRect.new()
	fx.name = "CardPackResultLight"
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 62
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = ResultLightShader
	var shader_tier := 3 if profit_tier >= RewardStyle.Profit.EXCEPTIONAL else (2 if profit_tier >= RewardStyle.Profit.HIGH else 1)
	mat.set_shader_parameter("tier", shader_tier)
	mat.set_shader_parameter("reduced_motion", reduced_motion)
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("ray_opacity", 0.55 if shader_tier == 3 else 0.75)
	mat.set_shader_parameter("panel_aspect", size.x / maxf(1.0, size.y))
	fx.material = mat
	add_child(fx)
	if _result_light_tween != null and _result_light_tween.is_valid():
		_result_light_tween.kill()
	_result_light_tween = create_tween()
	_result_light_tween.tween_method(func(p: float) -> void:
		if is_instance_valid(fx):
			mat.set_shader_parameter("progress", p), 0.0, 1.0, 1.35 if shader_tier >= 3 else 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_result_light_tween.tween_callback(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free())

func _best_star() -> int:
	var top := 1
	if _payload == null:
		return top
	for card in _payload.cards:
		if card != null:
			top = maxi(top, card.star)
	return top

func _stop_reward_motion() -> void:
	for tw in _price_tweens:
		if tw.is_valid():
			tw.kill()
	_price_tweens.clear()
	for tw in [_value_tween, _wallet_tween, _result_light_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	_value_tween = null
	_wallet_tween = null
	_result_light_tween = null
	var light := get_node_or_null("CardPackResultLight")
	if light != null:
		remove_child(light)
		light.queue_free()
	_pending_wallet = -1
	_value_queue.clear()
	_pack_coins_left = 0
	if is_instance_valid(_reward_fx):
		_reward_fx.clear()
		_reward_header.modulate = Color.WHITE
		_pulse_reward_number(1.0)
	if is_instance_valid(_balance_label):
		_balance_label.scale = Vector2.ONE
		_balance_label.modulate = Color.WHITE
		set_coin_balance(_coin_balance)

func _snap_prices() -> void:
	for card in _cards:
		card.set_price_amount(card.data.coin_value)
		card.set_price_emphasis(1.0)
		card.set_price_visible(true)

func _show_pack_cost() -> void:
	var cost := _pack_cost()
	if cost <= 0:
		return
	var label := _label(15, Kit.COIN_LIGHT)
	label.name = "CardPackCoinCost"
	label.position = _balance_label.position + Vector2(2.0, 32.0)
	label.text = "−"+CoinFormat.format(cost)
	add_child(label)
	var tw := label.create_tween()
	if reduced_motion:
		tw.tween_interval(0.26)
	else:
		tw.tween_property(label, "modulate:a", 0.0, 0.16).set_delay(0.14)
	tw.tween_callback(label.queue_free)

func show_coin_reward(amount: int) -> void:
	if amount <= 0:
		return
	var payout := _show_coin_change(amount, "CardPackCoinReward", Control.PRESET_CENTER_TOP)
	_coins_left_to_show += amount
	var tween := CoinCount.animate(payout, amount, reduced_motion, func(shown: int, previous: int) -> void:
		_coins_left_to_show -= shown - previous
		payout.text = "+" + CoinFormat.format(shown) + "金币"
		set_coin_balance(_coin_balance)
	, func(pitch: float) -> void: _cabinet_sfx("coin_count", pitch))
	if tween != null:
		_tweens.append(tween)

func _show_coin_change(amount: int, anchor_name: String, preset: int) -> Label:
	if amount == 0:
		return null
	var anchor := Control.new()
	anchor.name = anchor_name
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.z_index = _dex_layer.z_index + 1 if is_instance_valid(_dex_layer) else 76
	add_child(anchor)
	anchor.set_anchors_and_offsets_preset(preset)
	if preset == Control.PRESET_CENTER_TOP:
		anchor.offset_top = 132.0
		anchor.offset_bottom = 132.0
	var reward := ResourceFloat.new()
	anchor.add_child(reward)
	reward.setup(FontUI, "金币", amount, false, _dex_large_text, reduced_motion, true)
	reward.tree_exited.connect(anchor.queue_free, CONNECT_ONE_SHOT)
	return reward.get_node("Value") as Label

## 全部翻完后的出口，放在扇形卡片下方
func _show_finish_bar() -> void:
	if _finish_bar != null and is_instance_valid(_finish_bar):
		return
	var can_quick := buy_hook.is_valid() and _payload != null
	_finish_bar = Control.new()
	_finish_bar.name = "CardPackFinish"
	_finish_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	var current := M19Notes.current()
	var half_w := (188.0 if can_quick else 92.0) if current else (286.0 if can_quick else 196.0)
	_finish_bar.offset_left = -half_w
	_finish_bar.offset_right = half_w
	_finish_bar.offset_top = -104
	_finish_bar.offset_bottom = -50
	_finish_bar.z_index = 80
	add_child(_finish_bar)
	PackReceipt.place_mat(_world)
	PackReceipt.place_caption(_finish_bar, _payload, _dex_large_text)
	if M19Notes.current() and _profile_fn.is_valid():
		M19Notes.mount(_finish_bar, M19Notes.summarize(_profile_fn.call(), _payload), _dex_large_text, reduced_motion or _instant_rewards)
	# Only the short, skippable wallet animation uses this extra button; keep cleanly outside _finish_bar.
	_action.position = Vector2(size.x * .5 + half_w + 20.0, size.y - 101)
	_action.size = Vector2(148, 48)

	var btn_font := 19 if _dex_large_text else 17
	if can_quick:
		var quick := _button("再撕同档 · %s" % CoinFormat.format(_pack_cost()), _on_quick_replay, true)
		quick.name = "CardPackQuickReplay"
		quick.position = Vector2(0, 0)
		quick.size = Vector2(182, 54)
		quick.clip_text = true
		quick.add_theme_font_size_override("font_size", btn_font)
		_finish_bar.add_child(quick)

		var again := _button("换包选档", _on_replay, false)
		again.name = "CardPackAgain"
		again.position = Vector2(196, 0)
		again.size = Vector2(180, 54)
		again.add_theme_font_size_override("font_size", btn_font)
		_finish_bar.add_child(again)

		if current:
			_mount_album_entry(_finish_bar, "CardPackDex")
			return
		var dex := _button("卡牌图鉴", _on_dex, false, "color/book")
		dex.name = "CardPackDex"
		dex.position = Vector2(390, 0)
		dex.size = Vector2(182, 54)
		dex.clip_text = true
		dex.add_theme_font_size_override("font_size", btn_font)
		_finish_bar.add_child(dex)
		_decorate_dex_button(dex)
	else:
		var again := _button("再来一包", _on_replay, true)
		again.name = "CardPackAgain"
		again.position = Vector2(0, 0)
		again.size = Vector2(184, 54)
		again.add_theme_font_size_override("font_size", 20 if _dex_large_text else 18)
		_finish_bar.add_child(again)

		if current:
			_mount_album_entry(_finish_bar, "CardPackDex")
			return
		var dex := _button("卡牌图鉴", _on_dex, false, "color/book")
		dex.name = "CardPackDex"
		dex.position = Vector2(208, 0)
		dex.size = Vector2(184, 54)
		dex.clip_text = true
		dex.add_theme_font_size_override("font_size", 20 if _dex_large_text else 18)
		_finish_bar.add_child(dex)
		_decorate_dex_button(dex)

func _decorate_dex_button(dex: Button) -> void:
	var badge_text := ""
	var badge_bg := Color("c74330")
	if _profile_fn.is_valid():
		var profile: Dictionary = _profile_fn.call()
		var dex_data: Dictionary = profile.get("card_dex", {})
		var seen: Array = profile.get("card_dex_completed_seen", [])
		var pages := DexBook.Collection.dex_pages()
		for idx in pages.size():
			if idx not in seen and DexBook.Collection.page_complete(pages[idx], dex_data):
				badge_text = "可领奖!"
				badge_bg = Color("c57a1c")
				break
	if badge_text.is_empty() and _payload != null and not _album_badge_seen:
		var fresh_count: int = _payload.meta.get("new_ids", []).size()
		if fresh_count > 0:
			badge_text = "+%d 新" % fresh_count
	if badge_text.is_empty():
		return
	var pill := PanelContainer.new()
	pill.name = "DexBadge"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.position = Vector2(dex.size.x - 66.0, -10.0)
	pill.size = Vector2(72.0, 22.0)
	var st := StyleBoxFlat.new()
	st.bg_color = badge_bg
	st.border_color = Color("fff2c6")
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.content_margin_left = 6
	st.content_margin_right = 6
	pill.add_theme_stylebox_override("panel", st)
	var lbl := _label(11, Color("fff9ea"))
	lbl.text = badge_text
	pill.add_child(lbl)
	dex.add_child(pill)

func _on_quick_replay() -> void:
	if _transaction_in_flight or state != State.RESULTS or is_instance_valid(_dex_layer) or _payload == null or not _finished_ids.has(_payload.pack_id):
		return
	if not buy_hook.is_valid() or _payload == null:
		_on_replay()
		return
	var style: String = _payload.pack_style
	_transaction_in_flight = true
	var result: Dictionary = buy_hook.call(style)
	_transaction_in_flight = false
	var next_payload: Resource = result.get("payload")
	if next_payload == null or not next_payload.is_valid():
		_stand_feedback(str(result.get("error", "暂时不能开包")))
		return
	_clear_stage()
	if open_pack(next_payload):
		_show_pack_cost()


func _on_dex() -> void:
	_open_dex()

var _dex_layer: Control
var _dex_book: VBoxContainer
var _dex_spread := 0
var _m19_bookmark: Dictionary = {}
var _profile_fn: Callable
var _m19_cells_seen: Callable
var _portrait_fn: Callable
var _art_ref: RefCounted
var _dex_large_text := false
var guardian_order: Array = []
signal dex_pages_viewed(indices: Array[int])

func set_dex_context(profile_fn: Callable, portrait_fn: Callable, large_text: bool = false, art_ref: RefCounted = null, seen_cells: Callable = Callable()) -> void:
	_m19_cells_seen = seen_cells
	_profile_fn = profile_fn
	_portrait_fn = portrait_fn
	_dex_large_text = large_text
	_art_ref = art_ref

func _open_dex() -> void:
	var on_stand := M19Notes.current() and _stand and _payload == null and state == State.WAIT_TEAR
	var on_receipt := state == State.RESULTS and is_instance_valid(_finish_bar) and _payload != null and _finished_ids.has(_payload.pack_id)
	if not (on_receipt or on_stand) or _transaction_in_flight or is_instance_valid(_dex_layer):
		return
	if on_receipt: _finish_bar.hide()
	if on_stand: _stand_bar.hide()
	_exit_button.hide()
	_balance_label.hide()
	var balance_icon := get_node_or_null("CardPackBalanceIcon")
	if balance_icon != null:
		balance_icon.hide()
	_dex_layer = ColorRect.new()
	_dex_layer.color = Color(0.04, 0.055, 0.045, 0.94)
	_dex_layer.name = "M19PackAlbum" if M19Notes.current() else "CardDexLayer"
	_dex_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_dex_layer.z_index = 140
	add_child(_dex_layer)
	_dex_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_update_fan_hover()
	for card in _cards:
		card.set_live(false)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	_dex_layer.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 42 if M19Notes.current() else 148
	layout.offset_right = -layout.offset_left
	layout.offset_top = 18 if M19Notes.current() else 30
	layout.offset_bottom = -layout.offset_top
	var title := _label(26, Color("f8dfaa"))
	title.text = "卡牌图鉴"
	layout.add_child(title)
	title.visible = not M19Notes.current()
	var book = M19Book.new() if M19Notes.current() else DexBook.new()
	book.skin = "arcade"
	book.inspection_enabled = true
	book.reduced_motion = reduced_motion
	book.large_text = _dex_large_text
	book.profile = _profile_fn.call() if _profile_fn.is_valid() else {}
	book.guardian_order = guardian_order
	book.portrait = _portrait_fn
	book.art_ref = _art_ref
	book.spread = _dex_spread
	if M19Notes.current():
		book.recent_ids = book.profile.get("card_dex_new", []).duplicate()
		book.recent_cells = preload("res://scripts/garden_guard/m19/album_marks.gd").read(book.profile)
		if not _album_badge_seen:
			for cell in M19Notes.cells(_payload):
				if cell not in book.recent_cells: book.recent_cells.append(cell)
		if _m19_cells_seen.is_valid(): book.cells_viewed.connect(_m19_cells_seen)
	book.spread_changed.connect(func(index: int) -> void: _dex_spread = index)
	if _profile_fn.is_valid():
		book.completed_pages_viewed.connect(dex_pages_viewed.emit)
	book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(book)
	_dex_book = book
	if M19Notes.current():
		# On a purchase, take the player straight to the best new card, not
		# to three unseen card backs. Never redirect while they are browsing.
		var candidates: Array = []
		if not _album_badge_seen:
			candidates = M19Notes.cells(_payload) if on_receipt else book.recent_cells
		var lead: Dictionary = {}
		for cell in candidates:
			if int(cell.star) > int(lead.get("star",0)): lead=cell
		if not lead.is_empty():
			book.focus_recent_cell(str(lead.id),int(lead.star))
		elif not _m19_bookmark.is_empty() and book.has_method("restore_bookmark"):
			book.restore_bookmark(_m19_bookmark)

	var close := _button("返回选包台" if on_stand else "返回开包结果", close_dex) if M19Notes.current() else _button("返回卡包", close_dex)
	close.name = "CardDexClose"
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size = Vector2(138, 40)
	layout.add_child(close)
	if on_receipt and M19Notes.current() and not _album_badge_seen:
		M19Notes.tuck_into_book(_dex_layer, _payload, reduced_motion or _instant_rewards)
	dex_requested.emit()
	_album_badge_seen = M19Notes.current()

func close_dex() -> bool:
	if not is_instance_valid(_dex_layer):
		return false
	if is_instance_valid(_dex_book) and _dex_book.dismiss_inspection():
		return true
	if M19Notes.current() and is_instance_valid(_dex_book) and _dex_book.has_method("get_bookmark"):
		_m19_bookmark = _dex_book.call("get_bookmark")
	remove_child(_dex_layer)
	_dex_layer.queue_free()
	_dex_layer = null
	_dex_book = null
	_exit_button.show()
	set_coin_balance(_coin_balance)
	if is_instance_valid(_finish_bar):
		_finish_bar.show()
		if M19Notes.current():
			var receipt_entry := _finish_bar.get_node_or_null("CardPackDex")
			if receipt_entry != null and _profile_fn.is_valid(): receipt_entry.refresh(_profile_fn.call())
	elif is_instance_valid(_stand_bar):
		_stand_bar.show()
		var stand_entry := _stand_bar.get_node_or_null("M19BrowseStandAlbum")
		if stand_entry != null and _profile_fn.is_valid(): stand_entry.refresh(_profile_fn.call())
	for card in _cards:
		card.set_live(not reduced_motion)
	_update_fan_hover()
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
	if not _flip_queue.is_empty():
		_flip_in_place(_flip_queue.pop_front())
		return
	state = State.WAIT_SELECTION
	_update_fan_hover()
	_set_prompt(_selection_prompt(), "一键翻开")

func _on_card_clicked(view) -> void:
	if is_instance_valid(_dex_layer): return
	match state:
		State.WAIT_SELECTION:
			_handle_card_press(view)
		State.CARD_FLIPPING, State.RARITY_REVEAL:
			if not _bulk and not _focused and _selected >= 0 and view != _cards[_selected] and not view.is_revealed and view not in _flip_queue:
				_flip_queue.append(view)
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
	state = State.CARD_FLIPPING
	_update_fan_hover()
	view.set_live(true)
	for i in _cards.size():
		var other = _cards[i]
		other.set_dimmed(false)
		other.z_index = 10 + i
	view.z_index = 40
	var skippable: bool = _bulk or view.data.tier() >= 2
	_set_prompt("", "跳过动画" if skippable else "")
	if not _bulk or view.data.tier() >= 2 or _bulk_queue.size() % 2 == 0:
		_sfx("flip")
		_pack_sfx("flip", 0.92 if view.data.tier() >= 2 else 1.0 + randf_range(-0.04, 0.05))
	view.reveal(not reduced_motion, RewardStyle.BULK_FLIP_SPEED if _bulk and view.data.tier() < 2 else 1.0)

## 放大到中央检视（只有点已翻开的正面才会走到这）
func _focus_card(view) -> void:
	if view == null:
		return
	var idx := _cards.find(view)
	if idx < 0:
		return
	_selected = idx
	_focused = true
	state = State.CARD_INSPECTION
	_update_fan_hover()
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
	_set_prompt("")
	if _finish_bar != null:
		_finish_bar.hide()
	_focus_tween = _tw()
	view.animate_inspection(_focus_tween, _focus_pos(), CardViewScript.FOCUS_SCALE, reduced_motion)
	_focus_tween.tween_callback(func() -> void:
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
	var rarity: int = view.data.tier()
	if not _bulk or rarity >= 2:
		_sfx(["reveal_normal", "reveal_rare", "reveal_sr", "reveal_ssr"][rarity])
		_pack_sfx("reveal_%d" % clampi(view.data.star, 1, 5))
	elif view.data.star >= 2:
		_pack_sfx("reveal_%d" % clampi(view.data.star, 1, 5), 1.05)
	if reduced_motion:
		_on_reveal_finished()
		return
	var upgrades: Dictionary = _payload.meta.get("upgrades", {}) if _payload != null else {}
	if upgrades.has(_selected):
		var up: Dictionary = upgrades[_selected]
		var from_idx := clampi(int(up.get("from", 1)) - 1, 0, CardData.STAR_COLORS.size() - 1)
		var up_text := "★ 保底破格升金！" if str(up.get("reason", "")) == "pity" else "✨ 保底升星！"
		_reveal.play_upgrade_crack(center, CardData.STAR_COLORS[from_idx], view.data.star_color(), up_text, _world)
		_pack_sfx("crack_upgrade")
	if view.is_new_copy and (not _bulk or rarity >= 2):
		_tw().tween_callback(_pack_sfx.bind("new_stamp", 1.0)).set_delay(0.08)
	_reveal.play(center, rarity, view.data.star_color(), view if rarity >= 2 else null, _world if rarity >= 2 else null)
	var delay: float = [RewardStyle.CARD_DELAY, RewardStyle.CARD_DELAY, RewardStyle.EPIC_VALUE_DELAY, RewardStyle.LEGENDARY_VALUE_DELAY][rarity]
	_tw().tween_callback(_on_reveal_finished).set_delay(delay)

func _on_card_charge(data: Resource) -> void:
	if state != State.CARD_FLIPPING or _selected < 0 or _selected >= _cards.size():
		return
	var card = _cards[_selected]
	if card.data == data and data.tier() >= 3:
		_pack_sfx("charge_ssr")
		_reveal.flash_charge(card.position + CARD_SIZE * 0.5, data.star_color())

func _on_stand_hovered(hovered: bool) -> void:
	if hovered:
		_pack_sfx("hover", 0.96)

func _on_card_hovered(_view) -> void:
	_pack_sfx("hover", 1.08)

func _on_tear_started() -> void:
	if state == State.WAIT_TEAR:
		state = State.TEARING
		_kill_float()
		_set_prompt("继续向右拖动，撕开卡包")
		_sfx("tear_start")
		_pack_sfx("tear_start")

func _on_tear_step(p: float) -> void:
	_pack_sfx("foil_step", 0.88 + p * 0.45)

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
	_pack_sfx("tear_snap")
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
	# Foil tier burst only — never spoil card rarity on pack tear.
	rev.play(_pack.position + PACK_SIZE * 0.5, 2, _style_glow(_pack_style()), null, _world, true)
	rev.finished.connect(rev.queue_free)

func _fly_cards() -> void:
	_show_reward_summary(0, false)
	_reward_header.show()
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
		# Neutral warm parchment dust — no per-card star color spoiler before flip!
		_card_puff(from + Vector2(randf_range(-34.0, 34.0), randf_range(-26.0, 26.0)), Color("ffe4a8"))
		var target := _fan_target(i, _cards.size())
		var tw := _tw()
		tw.tween_interval(0.07 * float(i))
		if not reduced_motion:
			tw.tween_callback(_pack_sfx.bind("deal", 0.94 + float(i) * 0.055))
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
	_stop_reward_motion()
	_kill_tweens()
	_coins_left_to_show = 0
	_flip_queue.clear()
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
	_reward_header = null
	_reward_fx = null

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
	return size * 0.5 - CARD_SIZE * 0.5 - Vector2(0, 5)

func _fan_target(i: int, n: int) -> Dictionary:
	var center := size * 0.5 + Vector2(0, 6)
	var span := 210.0
	if n > 1:
		span = minf(210.0, (size.x * 0.9) / float(n - 1))
		span = maxf(span, 104.0)
	var ci := float(n - 1) * 0.5
	var dx := (float(i) - ci) * span
	var dy := absf(float(i) - ci) * 15.0 - (8.0 if i == _best_value_index else 0.0)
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
	_stop_reward_motion()
	_kill_tweens()
	_kill_float()
