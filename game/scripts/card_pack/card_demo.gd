extends Control
## 开包 Demo：卡包货架 + 三种价位 + 调试按钮。
## 运行：godot --path game res://scenes/card_pack/card_pack_demo.tscn
## 演示数值只用于看效果，接正式入口时换成配置/存档。

const OpeningScript = preload("res://scripts/card_pack/card_pack_opening.gd")
const CardDataScript = preload("res://scripts/card_pack/card_data.gd")
const PayloadScript = preload("res://scripts/card_pack/pack_payload.gd")
const ArtLibraryScript = preload("res://scripts/garden_guard/art_library.gd")
const TearablePackScript = preload("res://scripts/card_pack/tearable_pack.gd")
const Collection = preload("res://scripts/garden_guard/s5_card_collection.gd")
const FONT_PATH := "res://assets/fonts/noto_sans_cjk_sc_regular.otf"

const PACK_TIERS = Collection.PACKS
## 复用工程里已有的音效，不新增素材
const SFX := {
	"tear_start": "res://assets/audio/s3/root_rustle.wav",
	"tear_done": "res://assets/audio/s3/pod_snap.wav",
	"flip": "res://assets/audio/s5/card_flip.wav",
	"reveal_normal": "res://assets/audio/s3/spore_pop.wav",
	"reveal_rare": "res://assets/audio/s5/tide.wav",
	"reveal_sr": "res://assets/audio/s3/bell_chime.wav",
	"reveal_ssr": "res://assets/audio/s5/bean_burst.wav",
	"results": "res://assets/audio/s5/cook_done.wav",
}
const SFX_SSR_EXTRA := "res://assets/audio/s5/new_friend.wav"
const CARDS_PER_PACK := Collection.CARDS_PER_PACK

var opening
var art
var pool: Array = []
var coins := 200
var collected := {}
var pity := {}
var font: Font
var coin_label: Label
var state_label: Label
var toast: Label
var shelf_root: Control
var shelf_packs: Array = []
var shelf_labels: Array = []
var shelf_visible := true

var frames := 0
var auto_shot := false
var shot_dir := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else null
	auto_shot = "--shot" in OS.get_cmdline_args()
	_stress = "--stress" in OS.get_cmdline_args()
	_click = "--click" in OS.get_cmdline_args()
	_hold = "--hold" in OS.get_cmdline_args()
	_pick = "--pick" in OS.get_cmdline_args()
	_dexshot = "--dex" in OS.get_cmdline_args()
	_stand = "--stand" in OS.get_cmdline_args()
	shot_dir = ProjectSettings.globalize_path("user://cardpack_shots")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	art = ArtLibraryScript.new()
	_load_pool()

	var bg := ColorRect.new()
	bg.color = Color("15161d")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	opening = OpeningScript.new()
	add_child(opening)
	opening.sound_hook = _play_sfx
	opening.cabinet_sound_hook = _play_cabinet_sound
	opening.set_coin_balance(coins)
	opening.settle_hook = _settle_payload
	if _stand:
		opening.buy_hook = func(style): return _stand_buy(style)
		call_deferred("_open_stand")
	opening.opening_closed.connect(_on_opening_closed)

	var bar := Panel.new()
	bar.visible = not auto_shot and not _stand
	bar.position = Vector2(0, 0)
	bar.size = Vector2(1280, 62)
	bar.z_index = 200
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.08, 0.07, 0.12, 0.92)
	bar_style.border_width_bottom = 2
	bar_style.border_color = Color("4a3f6b")
	bar.add_theme_stylebox_override("panel", bar_style)
	add_child(bar)

	coin_label = _label("金币 %d" % coins, 20, Color("ffe9a8"))
	coin_label.position = Vector2(20, 16)
	coin_label.size = Vector2(180, 30)
	coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bar.add_child(coin_label)

	_build_shelf()

	var auto_btn := _button("自动撕开", _auto_tear, Color("8fb4e8"))
	auto_btn.position = Vector2(790, 10)
	auto_btn.size = Vector2(110, 42)
	auto_btn.z_index = 201
	auto_btn.custom_minimum_size = Vector2(110, 42)
	bar.add_child(auto_btn)

	var skip_btn := _button("跳过", _skip, Color("c9a0e8"))
	skip_btn.position = Vector2(908, 10)
	skip_btn.size = Vector2(86, 42)
	bar.add_child(skip_btn)

	var reset_btn := _button("重置", _reset, Color("d89a8a"))
	reset_btn.position = Vector2(1002, 10)
	reset_btn.size = Vector2(86, 42)
	bar.add_child(reset_btn)

	state_label = _label("", 16, Color("9aa4bf"))
	state_label.position = Vector2(1102, 16)
	state_label.size = Vector2(170, 30)
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bar.add_child(state_label)

	toast = _label("", 17, Color("ffe9a8"))
	toast.position = Vector2(0, 76)
	toast.size = Vector2(1280, 26)
	toast.z_index = 210
	bar.add_child(toast)

	_update_ui()

## 三档卡包直接摆成一排，点包即买即撕；不再用按钮。
func _build_shelf() -> void:
	shelf_root = Control.new()
	shelf_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shelf_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shelf_root)
	var keys := ["normal", "premium", "deluxe"]
	var start_x := 640.0 - (240.0 * 3.0 + 60.0 * 2.0) * 0.5
	for i in keys.size():
		var key: String = keys[i]
		var pack = TearablePackScript.new()
		pack.style = key
		pack.show_hint = false
		pack.input_enabled = false
		shelf_root.add_child(pack)
		var base_y := 236.0 + absf(float(i) - 1.0) * 10.0
		pack.position = Vector2(start_x + float(i) * 300.0, base_y)
		pack.pivot_offset = TearablePackScript.PACK_SIZE * 0.5
		pack.clicked.connect(_on_shelf_pick.bind(key, pack))
		shelf_packs.append(pack)
		var info: Dictionary = PACK_TIERS[key]
		var tag := _label("%s · %d 金币" % [info.name, info.price], 21, Color("f0e2c4"))
		tag.position = Vector2(pack.position.x - 60.0, base_y + 352.0)
		tag.size = Vector2(360, 32)
		shelf_root.add_child(tag)
		shelf_labels.append(tag)
		var tw := create_tween().set_loops()
		var period := 1.35 + float(i) * 0.18
		tw.tween_property(pack, "position:y", base_y - 12.0, period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(pack, "position:y", base_y, period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_shelf_pick(style: String, pack) -> void:
	if not shelf_visible or opening.is_busy():
		return
	_buy(style, pack.global_position + TearablePackScript.PACK_SIZE * 0.5)

func _set_shelf_visible(shown: bool) -> void:
	if shelf_root == null:
		return
	shelf_visible = shown
	shelf_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(shelf_root, "modulate", Color(1, 1, 1, 1 if shown else 0), 0.2)
	tw.parallel().tween_property(shelf_root, "position", Vector2(0, 0 if shown else 40), 0.2).set_trans(Tween.TRANS_CUBIC)
	if shown:
		shelf_root.visible = true
	else:
		# 淡出结束后真正隐藏，避免透明仍在接收点击
		var hide := create_tween()
		hide.tween_interval(0.24)
		hide.tween_callback(func() -> void:
			if not shelf_visible:
				shelf_root.visible = false)

func _play_sfx(alias: String) -> void:
	var path: String = SFX.get(alias, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	# 自动截图/压测/点击测试时不发声，避免一堆窗口连响
	if auto_shot or _stress or _click:
		return
	_play_one(path, 0.0, -3.0)
	if alias == "reveal_ssr" and ResourceLoader.exists(SFX_SSR_EXTRA):
		_play_one(SFX_SSR_EXTRA, 0.2, -1.0)

func _play_one(path: String, delay: float, volume_db: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	player.volume_db = volume_db
	add_child(player)
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		if not is_instance_valid(player):
			return
	player.play()
	player.finished.connect(player.queue_free)

func _play_cabinet_sound(stream: AudioStream, pitch: float) -> void:
	if auto_shot or _stress or _click or DisplayServer.get_name() == "headless":
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = -3.0
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func _load_pool() -> void:
	pool = Collection.catalog()

func _label(text: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = text
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font != null:
		node.add_theme_font_override("font", font)
	return node

func _button(text: String, action: Callable, tint: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 18)
	if font != null:
		btn.add_theme_font_override("font", font)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("2e2746")
	normal.set_corner_radius_all(9)
	normal.set_border_width_all(2)
	normal.border_color = tint
	btn.add_theme_stylebox_override("normal", normal)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("3d3358")
	hover.set_corner_radius_all(9)
	hover.set_border_width_all(2)
	hover.border_color = tint.lightened(0.25)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_color_override("font_color", Color("f4ead4"))
	btn.pressed.connect(action)
	return btn

func _buy(style: String, entry_from := Vector2.INF) -> void:
	if opening.is_busy():
		_flash("先看完当前这包")
		return
	var info: Dictionary = PACK_TIERS[style]
	var price: int = info.price
	if coins < price:
		_flash("金币不够，还差 %d" % (price - coins))
		return
	coins -= price
	var payload := _make_payload(style)
	if not opening.open_pack(payload, entry_from):
		coins += price
		_flash("开包忙，金币已退回")
		return
	_record_payload(payload)
	opening.set_coin_balance(coins)
	_set_shelf_visible(false)
	_update_ui()

func _make_payload(style: String) -> Resource:
	var info: Dictionary = PACK_TIERS[style]
	var payload = PayloadScript.new()
	payload.pack_id = StringName("demo_%s_%d" % [style, Time.get_ticks_msec()])
	payload.pack_style = style
	var stars := Collection.roll_pack(style, pity.get(style, 0))
	if auto_shot and stars.size() >= 3:
		stars[2] = 5
	var new_ids: Array = []
	var refund := 0
	var used: Array = []
	for s in stars:
		var entry := _pick_entry(used)
		used.append(entry.get("id", ""))
		var card = CardDataScript.new()
		card.card_id = StringName(entry.get("id", "unknown"))
		card.display_name = String(entry.get("name", "未知"))
		card.star = int(s)
		card.kind = String(entry.get("kind", "guard"))
		card.role_text = String(entry.get("role", ""))
		if not entry.is_empty():
			card.front_texture = art.card_portrait(entry.actor)
		card.accent_color = card.star_color()
		payload.cards.append(card)
		var first_copy: bool = not card.star in collected.get(card.card_id, [])
		card.coin_value = Collection.card_payout(info.pay[card.star - 1], first_copy)
		refund += card.coin_value
		if first_copy:
			new_ids.append(card.card_id)
	payload.meta = {
		"coin_total": refund,
		"new_ids": new_ids,
		"title": info.name,
		"price": info.price,
	}
	return payload

func _record_payload(payload: Resource) -> void:
	var stars: Array[int] = []
	for card in payload.cards:
		stars.append(card.star)
		if not collected.has(card.card_id):
			collected[card.card_id] = []
		if not card.star in collected[card.card_id]:
			collected[card.card_id].append(card.star)
	var style: String = payload.pack_style
	pity[style] = Collection.pity_after(pity.get(style, 0), stars)

func _settle_payload(payload: Resource) -> int:
	var amount := int(payload.meta.coin_total)
	coins += amount
	opening.set_coin_balance(coins)
	_update_ui()
	return amount

func _pick_entry(used: Array) -> Dictionary:
	if pool.is_empty():
		return {}
	var candidates: Array = []
	for e in pool:
		if not e.get("id", "") in used:
			candidates.append(e)
	if candidates.is_empty():
		candidates = pool
	return candidates[randi() % candidates.size()]

func _on_opening_closed() -> void:
	_set_shelf_visible(true)
	_update_ui()

func _auto_tear() -> void:
	if opening.state == opening.State.WAIT_TEAR and opening._pack != null:
		opening._pack.auto_tear()
	else:
		_flash("现在不能自动撕开")

func _skip() -> void:
	opening.skip_to_results()

func _reset() -> void:
	opening.close_opening()
	_set_shelf_visible(true)
	coins = 200
	opening.set_coin_balance(coins)
	collected.clear()
	pity.clear()
	toast.text = ""
	_update_ui()

func _flash(text: String) -> void:
	toast.text = text
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(func() -> void:
		if toast.text == text:
			toast.text = "")

func _update_ui() -> void:
	coin_label.text = "金币 %d" % coins
	if opening != null:
		state_label.text = "状态 %s" % opening.state_name()


func _process(delta: float) -> void:
	if opening != null:
		state_label.text = "状态 %s" % opening.state_name()
	if _stress:
		_stress_tick(delta)
		return
	if _click:
		_click_tick(delta)
		return
	if _hold:
		_hold_tick(delta)
		return
	if _pick:
		_pick_tick(delta)
		return
	if _dexshot:
		_dex_tick(delta)
		return
	if _stand:
		_stand_tick(delta)
		return
	if not auto_shot:
		return
	_auto_tick(delta)

var _stand := false
var _click := false
var _hold := false
var _pick := false
var _dexshot := false
var _click_step := 0
var _click_t := 0.0

func _click_tick(delta: float) -> void:
	_click_t += delta
	if _click_step == 0 and _click_t > 0.2:
		_click_step = 1
		_buy("deluxe")
	elif _click_step == 1 and _click_t > 1.7:
		_click_step = 2
		_auto_tear()
	elif _click_step >= 2 and _click_step <= 6:
		# 状态驱动：只有回到可选/检视态才点下一张，避免点击落在演出中间被忽略
		if _click_t > 0.3 and (opening.state == opening.State.WAIT_SELECTION or opening.state == opening.State.CARD_INSPECTION):
			_click_card(opening._cards[_click_step - 2])
			_click_step += 1
			_click_t = 0.0
	elif _click_step == 7:
		var revealed := 0
		for c in opening._cards:
			if c.is_revealed:
				revealed += 1
		if revealed==CARDS_PER_PACK and opening.state==opening.State.CARD_INSPECTION:
			_push_click(opening._action.get_global_rect().get_center())
		if opening.state==opening.State.RESULTS or _click_t > 4.0:
			print("CLICK_TEST revealed=", revealed, "/", opening._cards.size(), " state=", opening.state_name())
			get_tree().quit(0 if revealed==CARDS_PER_PACK and opening.state==opening.State.RESULTS else 1)

func _click_card(card) -> void:
	if card == null:
		return
	var pos: Vector2 = card.get_global_transform() * (card.size * 0.5)
	_push_click(pos)

var _hold_step := 0
var _dex_t := 0.0
var _dex_step := 0

func _dex_tick(delta: float) -> void:
	_dex_t += delta
	match _dex_step:
		0:
			if _dex_t > 0.3:
				_dex_step = 1
				_buy("deluxe")
		1:
			if _dex_t > 1.6:
				_dex_step = 2
				_auto_tear()
		2:
			if opening.state_name() == "WAIT_SELECTION":
				_dex_step = 3
				opening._advance()
		3:
			if opening.state_name() == "RESULTS":
				_dex_step = 4
				_dex_t = 0.0
		4:
			if _dex_t > 0.4:
				_dex_step = 5
				opening._on_dex()
		5:
			if _dex_t > 1.0:
				_dex_step = 6
				_save("dex_book")
		6:
			if _dex_t > 1.5:
				_dex_step = 7
				opening._dex_next()
		7:
			if _dex_t > 2.2:
				_dex_step = 8
				_save("dex_book2")
				print("PICK done state=", opening.state_name(), " layer=", opening._dex_layer != null)
				get_tree().quit()

var _pick_t := 0.0
var _pick_step := 0

func _pick_tick(delta: float) -> void:
	_pick_t += delta
	match _pick_step:
		0:
			if _pick_t > 0.4:
				_pick_step = 1
				_open_stand()
		1:
			if _pick_t > 1.6:
				_pick_step = 2
				print("PICK before state=", opening.state_name(), " packs=", opening._stand_packs.size())
				opening._pick_stand(1)
		2:
			if _pick_t > 2.6:
				_pick_step = 3
				var p = opening._pack
				print("PICK after state=", opening.state_name(), " payload=", opening._payload != null,
					" enabled=", p.input_enabled if p != null else "null",
					" pos=", p.position if p != null else Vector2.ZERO,
					" scale=", p.scale if p != null else Vector2.ZERO)
				opening._advance()
		3:
			if _pick_t > 4.4:
				_pick_step = 4
				print("PICK tear state=", opening.state_name(), " cards=", opening._cards.size(),
					" revealed=", opening._revealed, " payload=", opening._payload != null)
				opening._advance()
		4:
			if _pick_t > 5.35:
				_pick_step = 41
				_save("pick_burst")
		41:
			if _pick_t > 9.2:
				_pick_step = 5
				print("PICK all state=", opening.state_name(), " revealed=", opening._revealed,
					" finish_bar=", opening._finish_bar != null)
				_save("pick_all")
		5:
			if _pick_t > 9.8:
				_pick_step = 6
				opening._on_card_clicked(opening._cards[0])
		6:
			if _pick_t > 10.5:
				_pick_step = 7
				_save("pick_zoom")
				print("PICK zoom state=", opening.state_name(), " focused=", opening._focused)
		7:
			if _pick_t > 11.0:
				print("PICK done state=", opening.state_name())
				get_tree().quit()
var _hold_t := 0.0
var _hold_pos := Vector2.ZERO

func _hold_tick(delta: float) -> void:
	_hold_t += delta
	match _hold_step:
		0:
			if _hold_t > 0.2:
				_hold_step = 1
				_buy("normal")
		1:
			if _hold_t > 1.7:
				_hold_step = 2
				_auto_tear()
		2:
			if opening.state_name() == "WAIT_SELECTION":
				_hold_step = 3
				var card = opening._cards[2]
				_hold_pos = card.position + card.size * 0.5
				_push_down(_hold_pos)
				_push_up(_hold_pos)
		3:
			if opening.state_name() == "CARD_INSPECTION" and not opening._focused:
				_hold_step = 4
				_hold_t = 0.0
				_push_down(_hold_pos)
				_push_up(_hold_pos)
		4:
			if opening._focused and _hold_t > 0.45:
				_hold_step = 5
				_hold_t = 0.0
				var card = opening._cards[2]
				_hold_pos = card.position + card.size * 0.5
				_push_down(_hold_pos)
				_push_move(_hold_pos + Vector2(22, 6))
		5:
			if _hold_t > 0.7:
				_hold_step = 6
				_hold_t = 0.0
				_push_up(_hold_pos + Vector2(22, 6))
				print("HOLD_TEST long_press state=", opening.state_name(), " focused=", opening._focused)
		6:
			if _hold_t > 0.2:
				_hold_step = 7
				_hold_t = 0.0
				var card = opening._cards[2]
				_hold_pos = card.position + card.size * 0.5
				_push_down(_hold_pos)
				_push_up(_hold_pos)
		7:
			if _hold_t > 0.35:
				_hold_step = 8
				print("HOLD_TEST click state=", opening.state_name(), " focused=", opening._focused)
				get_tree().quit()

func _push_down(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev)

func _push_up(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev)

func _push_move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev)

func _push_click(pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	get_viewport().push_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	get_viewport().push_input(up)

var _stress := false
var _stress_runs := 0
var _stress_phase := 0
var _stress_clock := 0.0
var _stress_fps: Array = []
var _stress_nodes: Array = []
var _stress_mem: Array = []

func _stress_tick(delta: float) -> void:
	_stress_clock += delta
	if _stress_runs >= 20:
		if not opening.is_busy():
			var fps_min := 9999.0
			var fps_sum := 0.0
			var fresh: Array = _stress_fps.slice(1)
			if fresh.is_empty():
				fresh = _stress_fps
			for v in fresh:
				fps_min = minf(fps_min, v)
				fps_sum += v
			print("STRESS_DONE runs=", _stress_runs)
			print("  fps min=", fps_min, " avg=", snappedf(fps_sum / maxf(1.0, fresh.size()), 0.1))
			print("  nodes first=", _stress_nodes[0], " last=", _stress_nodes[_stress_nodes.size() - 1])
			print("  mem first=", _stress_mem[0], " last=", _stress_mem[_stress_mem.size() - 1])
			get_tree().quit(0 if _stress_nodes.min()==_stress_nodes.max() else 1)
		return
	if _stress_phase == 0 and _stress_clock > 0.1:
		_stress_phase = 1
		_stress_clock = 0.0
		coins = 9999
		_buy("normal")
	elif _stress_phase == 1 and _stress_clock > 0.28:
		_stress_phase = 0
		_stress_clock = 0.0
		opening.skip_to_results()
		_stress_fps.append(Engine.get_frames_per_second())
		_stress_nodes.append(get_tree().get_node_count())
		_stress_mem.append(OS.get_static_memory_usage())
		_stress_runs += 1
		opening.close_opening()

var _auto_t := 0.0
var _auto_step := 0
var _shelf_shot := false

func _auto_tick(delta: float) -> void:
	_auto_t += delta
	if not _shelf_shot and _auto_t > 0.3:
		_shelf_shot = true
		_save("pack_00_shelf")
	if _auto_step == 0 and _auto_t > 0.5:
		_auto_step = 1
		_buy("deluxe")
	elif _auto_step == 1 and _auto_t > 1.6:
		_auto_step = 2
		_save("pack_01_enter")
	elif _auto_step == 2 and _auto_t > 1.72:
		_auto_step = 3
		_auto_tear()
	elif _auto_step == 3 and _auto_t > 2.0:
		_auto_step = 4
		_save("pack_02_tearing")
	elif _auto_step == 4 and _auto_t > 2.4:
		_auto_step = 5
		_save("pack_03_torn")
	elif _auto_step == 5 and _auto_t > 3.7:
		_auto_step = 6
		_save("pack_04_fan")
	elif _auto_step == 6 and _auto_t > 3.85:
		# 点背面：原地翻面，不放大
		_auto_step = 7
		if opening._cards.size() >= 3:
			opening._handle_card_press(opening._cards[2])
	elif _auto_step == 7 and _auto_t > 4.35:
		_auto_step = 8
		_save("pack_05_charge")
	elif _auto_step == 8 and _auto_t > 4.85:
		_auto_step = 9
		_save("pack_06_burst")
	elif _auto_step == 9 and _auto_t > 5.7:
		# 点正面：放大到中间检视
		_auto_step = 10
		if opening._cards.size() >= 3:
			opening._handle_card_press(opening._cards[2])
	elif _auto_step == 10 and _auto_t > 6.5:
		_auto_step = 11
		_save("pack_07_reveal")
	elif _auto_step == 11 and _auto_t > 6.7:
		_auto_step = 12
		_skip()
	elif _auto_step == 12 and _auto_t > 7.1:
		_auto_step = 13
		_save("pack_08_result")
	elif _auto_step == 13 and _auto_t > 7.5:
		_auto_step = 14
		print("PACK_DEMO_OK")
		get_tree().quit()

func _open_stand() -> void:
	# 选包台自带选档，demo 自己的调试货架要让位
	_set_shelf_visible(false)
	var items: Array = []
	for style in PACK_TIERS:
		items.append(Collection.stand_item(style, pity.get(style, 0)))
	opening.buy_hook = func(style: String) -> Dictionary: return _stand_buy(style)
	opening.open_stand(items)

func _stand_buy(style: String) -> Dictionary:
	var info: Dictionary = PACK_TIERS[style]
	var price: int = int(info.price)
	if coins < price:
		return {"error": "金币不够，还差 %d" % (price - coins)}
	coins -= price
	var payload := _make_payload(style)
	_record_payload(payload)
	opening.set_coin_balance(coins)
	return {"payload": payload}

var _stand_step := 0
var _stand_t := 0.0

## 选包台回归：选档 → 换档 → 撕开 → 扇形，全程截图
func _stand_tick(delta: float) -> void:
	_stand_t += delta
	if _stand_step == 0 and _stand_t > 0.8:
		_stand_step = 1
		_save("stand_00_normal")
	elif _stand_step == 1 and _stand_t > 1.1:
		_stand_step = 2
		opening._pick_stand(2)
	elif _stand_step == 2 and _stand_t > 1.6:
		_stand_step = 3
		_save("stand_01_picked")
	elif _stand_step == 3 and _stand_t > 2.0:
		_stand_step = 4
		opening._advance()
	elif _stand_step == 4 and _stand_t > 2.5:
		_stand_step = 5
		_save("stand_02_torn")
	elif _stand_step == 5 and _stand_t > 3.4:
		_stand_step = 6
		_save("stand_03_fan")
	elif _stand_step == 6 and _stand_t > 3.8:
		print("PACK_STAND_OK")
		get_tree().quit()

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(shot_dir.path_join(name + ".png"))
	print("SHOT ", name, " err=", err)
