extends Control
## Generated M13 runtime projection; source of truth: tests/m45_outpost_banner.gd
## Outpost Protection Reward Banner & Live Status Pill for isolated Q outpost maps (Q02/Q25/etc.).
## Reads live reward amount, claim_key, claimed status, HP, and recovery from S5Combat.Outpost.
## Never hardcodes 180 and explicitly marks rewards as isolated simulation preview.

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Scout = preload("res://scripts/garden_guard/s7_frontline_outpost.gd")

const PlayerWords = preload("res://scripts/garden_guard/campaign_player_words.gd")

var app: Node
var current_battle_id := ""
var pinned := false
var fell_toast_shown := false
var fell_toast_timer := 0.0
var last_alive := true
var pill_btn: Button
var close_btn: Button
var history: Array = []

func setup(controller: Node) -> void:
	app = controller
	name = "OutpostRewardBanner"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 125

	pill_btn = Button.new()
	pill_btn.name = "OutpostRewardPill"
	pill_btn.focus_mode = Control.FOCUS_NONE
	pill_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pill_btn.add_theme_font_size_override("font_size", 12)
	pill_btn.add_theme_stylebox_override("normal", Kit.paper(Color("fff4d6"), Color("c9913b"), 10, 2))
	pill_btn.add_theme_stylebox_override("hover", Kit.paper(Color("ffebc0"), Color("d99b38"), 10, 2))
	pill_btn.add_theme_color_override("font_color", Color("5e3818"))
	pill_btn.tooltip_text = "点击展开或收起前哨保护奖励说明"
	pill_btn.pressed.connect(toggle_pinned)
	pill_btn.hide()
	add_child(pill_btn)

	close_btn = Button.new()
	close_btn.name = "OutpostRewardCollapse"
	close_btn.text = "收起"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.add_theme_font_size_override("font_size", 12)
	close_btn.add_theme_stylebox_override("normal", Kit.paper(Color("f8e9c6"), Color("b78c56"), 7, 1))
	close_btn.add_theme_stylebox_override("hover", Kit.paper(Color("f4dca7"), Color("c89347"), 7, 2))
	close_btn.add_theme_color_override("font_color", Color("5a3b22"))
	close_btn.pressed.connect(func():
		pinned = false
		_dismissed_first_prep = true
		queue_redraw()
	)
	close_btn.hide()
	add_child(close_btn)

var _dismissed_first_prep := false

func toggle_pinned() -> void:
	pinned = not pinned
	if not pinned:
		_dismissed_first_prep = true
	queue_redraw()

func open_pinned() -> void:
	pinned = true
	queue_redraw()

func status_snapshot() -> Dictionary:
	if not is_instance_valid(app) or app.model == null:
		return {}
	var m = app.model
	var b: Dictionary = m.state.battle
	if not b.has("outpost"):
		return {}
	if m.has_method("outpost_reward_status"):
		return m.outpost_reward_status()
	var s: Dictionary = b.outpost
	var key := Scout.claim_key(b)
	return {
		"has_outpost": true,
		"hp": int(s.hp),
		"max_hp": Scout.hp_limit(s),
		"alive": int(s.hp) > 0,
		"reward": Scout.reward(s),
		"claim_key": key,
		"claimed": bool(m.state.profile.get(key, false)),
		"award_now": Scout.award(b, m.state.profile),
		"settled_award": int(b.get("economy_quote", {}).get("outpost", 0)),
		"rest_hp": Scout.REST_HP,
		"isolated_preview": true,
	}

func _card_rect() -> Rect2:
	var large: bool = is_instance_valid(app) and app.model != null and bool(app.model.state.settings.large_text)
	return Rect2(20.0, 68.0, 488.0 if large else 452.0, 74.0 if large else 68.0)

func _pill_rect() -> Rect2:
	return Rect2(20.0, 72.0, 212.0, 28.0)

func _is_expanded(b: Dictionary, st: Dictionary) -> bool:
	if app.modal_open or app.small_mode():
		return false
	if pinned:
		return true
	var first_prep := (str(b.get("phase", "")) == "prep" and int(b.get("wave", 0)) == 0)
	if first_prep and not _dismissed_first_prep:
		return true
	if pill_btn.visible and pill_btn.get_global_rect().has_point(get_global_mouse_position()):
		return true
	return false

func _process(dt: float) -> void:
	if not is_instance_valid(app) or app.model == null:
		return
	var m = app.model
	if not m.has_method("is_q_candidate") or not m.is_q_candidate():
		hide()
		return
	var b: Dictionary = m.state.battle
	if not b.has("outpost"):
		hide()
		return
	show()
	var bid := str(b.get("id", ""))
	if bid != current_battle_id:
		current_battle_id = bid
		pinned = false
		_dismissed_first_prep = false
		fell_toast_shown = false
		fell_toast_timer = 0.0
		last_alive = int(b.outpost.hp) > 0
		history.append({"event": "init", "battle_id": bid, "status": status_snapshot()})

	var st := status_snapshot()
	var alive := bool(st.get("alive", false))
	if last_alive and not alive and not fell_toast_shown:
		fell_toast_shown = true
		fell_toast_timer = 3.6
		history.append({"event": "outpost_fell", "wave": int(b.get("wave", 0)) + 1, "tick": int(b.get("tick", 0)), "reward_forfeited": int(st.get("reward", 0))})
	last_alive = alive
	if fell_toast_timer > 0.0 and not app.paused:
		fell_toast_timer = maxf(0.0, fell_toast_timer - dt)

	if app.modal_open or app.small_mode():
		pill_btn.hide()
		close_btn.hide()
		queue_redraw()
		return

	var expanded := _is_expanded(b, st)
	if expanded:
		var cr := _card_rect()
		close_btn.size = Vector2(46, 22)
		close_btn.position = Vector2(cr.end.x - 54, cr.position.y + 7)
		close_btn.show()
		pill_btn.hide()
	else:
		close_btn.hide()
		var pr := _pill_rect()
		pill_btn.position = pr.position
		pill_btn.size = pr.size
		var reward := int(st.get("reward", 0))
		if m.has_method("m14_pending"):
			pill_btn.text = PlayerWords.outpost_banner(st)[0]
		elif not alive:
			pill_btn.text = "前哨已退场 · 守仓仍可通关"
		elif bool(st.get("claimed", false)):
			pill_btn.text = "前哨 %d/%d · 本档已领" % [int(st.hp), int(st.max_hp)]
		else:
			pill_btn.text = "前哨 %d/%d · 守住+%d模拟币" % [int(st.hp), int(st.max_hp), reward]
		pill_btn.show()
	queue_redraw()

func _draw_coin_badge(center: Vector2, radius: float, active: bool) -> void:
	draw_circle(center, radius, Color("7d4c16" if active else "6a5c52"), true, -1, true)
	draw_circle(center, radius - 2.0, Color("f6bf49" if active else "b9aca0"), true, -1, true)
	draw_arc(center, radius - 4.5, 0.0, TAU, 24, Color("fff0b4" if active else "dcd3c9"), 1.5, true)
	draw_rect(Rect2(center - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color("8f5818" if active else "71645a"))

func _draw() -> void:
	if not is_instance_valid(app) or app.model == null or app.modal_open or app.small_mode():
		return
	var b: Dictionary = app.model.state.battle
	if not b.has("outpost"):
		return
	var st := status_snapshot()
	var font: Font = app.ui_theme.default_font
	if font == null:
		return
	var large: bool = bool(app.model.state.settings.large_text)

	# 1. Expanded protection reward card
	if _is_expanded(b, st):
		var r := _card_rect()
		var alive := bool(st.get("alive", false))
		var claimed := bool(st.get("claimed", false))
		var reward := int(st.get("reward", 0))
		var rest_hp := int(st.get("rest_hp", 9))

		draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0.16, 0.10, 0.05, 0.28))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("fff6df", 0.96) if alive else Color("f6eae2", 0.96)
		sb.border_color = Color("cf9238" if alive else "b05b47")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		draw_style_box(sb, r)

		_draw_coin_badge(Vector2(r.position.x + 26, r.get_center().y), 16.0, alive and not claimed)

		var tx := r.position.x + 50.0
		var tw := r.size.x - 110.0
		var title: String
		var line1: String
		var line2: String
		if app.model.has_method("m14_pending"):
			var live:=PlayerWords.outpost_banner(st)
			title=live[1];line1=live[2];line2=live[3]
		elif not alive:
			title = "前哨已退场 · 本局无前哨保护奖励"
			line1 = "本局通关不再额外发放 +%d 模拟金币；守住仓库仍可通关" % reward
			line2 = "隔离试玩预览（不影响正式钱包）· 重开可再次尝试保全前哨"
		elif claimed:
			title = "前哨守田 %d/%d · 本档谢礼已领" % [int(st.hp), int(st.max_hp)]
			line1 = "本测试档已领过本关 +%d 模拟金币谢礼，不会重复发放" % reward
			line2 = "每波存活自回 %d 血（不可被治疗）· 隔离试玩预览" % rest_hp
		else:
			title = "前哨保护奖励  +%d 模拟金币（当前 %d/%d 血）" % [reward, int(st.hp), int(st.max_hp)]
			line1 = "通关时前哨存活即额外获得 +%d 模拟金币；每波后自回 %d 血（不受治疗）" % [reward, rest_hp]
			line2 = "前哨失守仍可守住仓库通关 · 隔离试玩模拟奖励，不计入正式钱包"

		draw_string(font, Vector2(tx, r.position.y + 22), title, HORIZONTAL_ALIGNMENT_LEFT, tw, 15 if large else 14, Color("6d3b14" if alive else "8b362a"))
		draw_string(font, Vector2(tx, r.position.y + 42), line1, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 60, 12 if large else 11, Color("4c3727"))
		draw_string(font, Vector2(tx, r.position.y + 59), line2, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 60, 11 if large else 10, Color("775c46"))

	# 2. One-shot loss toast when outpost falls mid-battle
	if fell_toast_timer > 0.0:
		var tr := Rect2(260.0, 108.0, 440.0, 36.0)
		var alpha := clampf(fell_toast_timer / 0.5, 0.0, 1.0)
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color("7b2a22", 0.94 * alpha)
		tsb.border_color = Color("f2b363", 0.92 * alpha)
		tsb.set_border_width_all(2)
		tsb.set_corner_radius_all(8)
		draw_style_box(tsb, tr)
		var msg := "前哨已倒下 · 本局不再发放 +%d 前哨奖励，守住仓库仍可通关" % int(st.get("reward", 0))
		draw_string(font, Vector2(tr.position.x + 12, tr.position.y + 23), msg, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x - 24, 13, Color("fff2d8", alpha))

func state_receipt() -> Dictionary:
	var b: Dictionary = app.model.state.battle if is_instance_valid(app) and app.model != null else {}
	var st := status_snapshot()
	return {
		"visible": visible,
		"expanded": _is_expanded(b, st) if visible and not st.is_empty() else false,
		"pinned": pinned,
		"pill_visible": pill_btn.visible if is_instance_valid(pill_btn) else false,
		"pill_text": pill_btn.text if is_instance_valid(pill_btn) else "",
		"card_rect": str(_card_rect()),
		"fell_toast_shown": fell_toast_shown,
		"status": st,
		"history": history.duplicate(true),
	}
