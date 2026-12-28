extends Control
## Generated M13 runtime projection; source of truth: tests/m45_boss_alert.gd
## Original orchard-style Boss Alert Plaque ("守仓警报牌") for isolated Q boss trials.
## Drawn 100% procedurally with existing theme font (zero external art copied).
## Fires twice per run (first prep + boss-wave prep; merged if boss_wave == 1),
## never re-fires on refresh/pause/speed/attributes/reward close, re-fires on full restart.

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")

var app: Node
var current_battle_id := ""
static var _fired_by_battle: Dictionary = {}
static var _history_by_battle: Dictionary = {}
static var _last_by_battle: Dictionary = {}
static var _active_by_battle: Dictionary = {}
var fired_keys: Dictionary = {} # "first" / "imminent" -> true
var active_alert: Dictionary = {} # {key, title, body, wave, lane, boss_name, urgent, timer, duration}
var dismissed_last: Dictionary = {}
var recall_btn: Button
var _info_source:Dictionary={}
var _info_cache:Dictionary={}
var alert_history: Array = [] # auditable receipt for probes

func setup(controller: Node) -> void:
	app = controller
	name = "BossAlertPlaque"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 140

	recall_btn = Button.new()
	recall_btn.name = "BossAlertRecall"
	recall_btn.text = "首领预警"
	recall_btn.focus_mode = Control.FOCUS_NONE
	recall_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	recall_btn.add_theme_font_size_override("font_size", 12)
	recall_btn.add_theme_stylebox_override("normal", Kit.paper(Color("7b2c23"), Color("e8b25a"), 8, 2))
	recall_btn.add_theme_stylebox_override("hover", Kit.paper(Color("94362b"), Color("f5c774"), 8, 2))
	recall_btn.add_theme_color_override("font_color", Color("fff3d9"))
	recall_btn.tooltip_text = "点击复看本关首领警报"
	recall_btn.pressed.connect(recall)
	recall_btn.hide()
	add_child(recall_btn)

func _boss_info(m) -> Dictionary:
	var lv: Dictionary = m.level()
	var mech: Dictionary = lv.get("mechanics", {})
	if not mech.has("boss"):
		return {}
	var boss_wave := -1
	var boss_lane := 0
	for wi in lv.waves.size():
		for ev: Dictionary in lv.waves[wi].spawns:
			if ev.get("boss", false):
				boss_wave = wi + 1
				boss_lane = int(ev.get("lane", 0))
				break
		if boss_wave > 0:
			break
	if boss_wave < 1:
		return {}
	var spec: Dictionary = Mechanics.boss_spec(mech.boss, m.Balance.regional_boss_block_mode(m.state.battle), lv.id)
	return {
		"wave": boss_wave,
		"lane": boss_lane,
		"entrance": boss_lane + 1,
		"name": str(spec.get("name", "区域首领")),
		"hp": int(mech.boss.get("hp", 590)),
	}

func _fold() -> void:
	if active_alert.is_empty():
		return
	dismissed_last = active_alert.duplicate(true)
	active_alert = {}
	_active_by_battle.erase(current_battle_id)

	queue_redraw()

func recall() -> void:
	if dismissed_last.is_empty():
		return
	active_alert = dismissed_last.duplicate(true)
	active_alert.timer = float(active_alert.duration)
	active_alert.recalled = true
	_active_by_battle[current_battle_id] = active_alert
	queue_redraw()

func _trigger(info: Dictionary, key: String, urgent: bool) -> void:
	var title: String
	var body: String
	if key == "merged":
		title = "BOSS 马上出现！"
		body = "第 1 波 BOSS「%s」将从 %d 号口来袭，请立即布防！" % [info.name, info.entrance]
	elif urgent:
		title = "BOSS 马上出现！"
		body = "本波 %d 号口来袭，BOSS「%s」即将登场，检查主路火力！" % [info.entrance, info.name]
	else:
		title = "首领预警"
		body = "第 %d 波将出现 BOSS「%s」（%d 号口），请提前布防！" % [info.wave, info.name, info.entrance]
	if app.model.has_method("m67_active") and app.model.m67_active():
		body="第%d波 · %d号口 · %s  %s"%[info.wave,info.entrance,info.name,app.model.m67_slot.boss_pattern[1]]
	if app.model.has_method("m11_active") and app.model.m11_active() and ("BOSS" in title):title="首领即将登场！"
	var dur := 3.2
	active_alert = {
		"key": key,
		"title": title,
		"body": body,
		"wave": info.wave,
		"entrance": info.entrance,
		"boss_name": info.name,
		"hp": info.hp,
		"urgent": urgent,
		"timer": dur,
		"duration": dur,
		"recalled": false,
	}
	dismissed_last = active_alert.duplicate(true)
	_last_by_battle[current_battle_id] = dismissed_last
	_active_by_battle[current_battle_id] = active_alert
	fired_keys[key] = true
	alert_history.append({"key": key, "title": title, "body": body, "wave": app.model.state.battle.wave + 1, "boss_wave": info.wave, "entrance": info.entrance, "boss_name": info.name, "urgent": urgent})
	queue_redraw()

func _banner_rect() -> Rect2:
	var w := 612.0 if app.model.state.settings.large_text else 586.0
	var h := 84.0 if app.model.state.settings.large_text else 78.0
	# Center cleanly over the 960px battlefield (x=12..972, center=492) inside the top sky band (y=62..148)
	return Rect2(roundf(492.0 - w * 0.5), 64.0, roundf(w), h)

func _process(dt: float) -> void:
	if not is_instance_valid(app) or app.model == null:
		return
	var m = app.model
	if not m.has_method("is_q_candidate") or not m.is_q_candidate():
		hide()
		return
	var b: Dictionary = m.state.battle
	if not is_same(_info_source,b):
		_info_cache=_boss_info(m)
		_info_source=b
	var info := _info_cache
	if info.is_empty():
		hide()
		return
	show()
	var bid := str(b.get("id", ""))
	if bid != current_battle_id:
		current_battle_id = bid
		if not _fired_by_battle.has(bid):
			# Q trial only has one live battle. Drop previous runs rather than
			# retaining every restarted wave for the life of the game process.
			_fired_by_battle.clear();_history_by_battle.clear()
			_last_by_battle.clear();_active_by_battle.clear()
			_fired_by_battle[bid] = {}
			_history_by_battle[bid] = []
		fired_keys = _fired_by_battle[bid]
		alert_history = _history_by_battle[bid]
		active_alert = _active_by_battle.get(bid,{})
		dismissed_last = _last_by_battle.get(bid, {}).duplicate(true)

		recall_btn.hide()

	var phase := str(b.get("phase", ""))
	var wave_num := int(b.get("wave", 0)) + 1

	# Entering battle immediately clears the banner so the battlefield stays completely unobstructed.
	if phase != "prep":
		if not active_alert.is_empty():
			_fold()
		recall_btn.hide()
		return

	# Wait until any reward/intro modal closes so alerts never collide with popups.
	if app.modal_open or app.small_mode():

		recall_btn.hide()
		queue_redraw()
		return

	# Fire alerts at most once per run per milestone.
	if wave_num == 1 and info.wave == 1:
		if not fired_keys.has("merged"):_trigger(info, "merged", true)
	elif wave_num == 1 and not fired_keys.has("first"):
		_trigger(info, "first", false)
	elif wave_num == info.wave and not fired_keys.has("imminent"):
		_trigger(info, "imminent", true)

	# Countdown active banner (recalled notices use the same 3.2-second timer)
	if not active_alert.is_empty():
		if not app.paused:
			active_alert.timer = float(active_alert.timer) - dt
		if float(active_alert.timer) <= 0.0:
			_fold()
		else:
			recall_btn.hide()
			queue_redraw()
	else:

		if not dismissed_last.is_empty() and wave_num <= info.wave:
			recall_btn.size = Vector2(106, 26)
			recall_btn.position = Vector2(20, 72)
			recall_btn.text = ("首领 · 第%d波" if app.model.has_method("m11_active") and app.model.m11_active() else "BOSS 第%d波") % info.wave
			recall_btn.show()
		else:
			recall_btn.hide()

func _badge_rect(inner:Rect2)->Rect2:
	# Vertically centered; no abandoned button slot.
	return Rect2(inner.end.x-88.0,roundf(inner.get_center().y-17.0),78,34)

func _body_width(inner:Rect2,text_x:float)->float:
	return _badge_rect(inner).position.x-text_x-10.0

func _draw() -> void:
	if active_alert.is_empty() or not is_instance_valid(app) or app.modal_open or app.small_mode():
		return
	var font: Font = app.ui_theme.default_font
	if font == null:
		return
	var r := _banner_rect()
	var urgent: bool = bool(active_alert.urgent)
	var reduced: bool = bool(app.model.state.settings.reduced_motion)
	var elapsed: float = float(active_alert.duration) - float(active_alert.timer)
	var scale_in := 1.0 if reduced else clampf(elapsed / 0.18, 0.0, 1.0)
	var pulse := 0.0 if reduced else 0.5 + 0.5 * sin(elapsed * 7.0)

	# Soft orchard storm backdrop shadow
	var box := Rect2(r.position + Vector2(0, (1.0 - scale_in) * -10.0), r.size)
	draw_rect(Rect2(box.position + Vector2(3, 5), box.size), Color(0.14, 0.07, 0.05, 0.42 * scale_in))

	# Outer dark chestnut wood plaque + amber/crimson glow border
	var wood_fill := Color("5a1f1b") if urgent else Color("533120")
	var banner_fill := Color("8d2720") if urgent else Color("8a4d1f")
	var rim_col := Color("ffbe55").lerp(Color("ff6f4c"), 0.45 * pulse if urgent else 0.15 * pulse)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(wood_fill, 0.96 * scale_in)
	sb.border_color = Color(rim_col, 0.95 * scale_in)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	draw_style_box(sb, box)

	# Inner orchard storm banner strip
	var inner := box.grow(-5)
	var inner_sb := StyleBoxFlat.new()
	inner_sb.bg_color = Color(banner_fill, 0.92 * scale_in)
	inner_sb.set_corner_radius_all(8)
	draw_style_box(inner_sb, inner)

	# Two original wheat-ear warning stripes along top and bottom rim
	var stripe_col := Color("f7c96e", 0.72 * scale_in)
	var x := inner.position.x + 14.0
	while x < inner.end.x - 18.0:
		# Top wheat-ear chevron
		draw_line(Vector2(x, inner.position.y + 3), Vector2(x + 7, inner.position.y + 7), stripe_col, 1.8, true)
		draw_line(Vector2(x + 7, inner.position.y + 7), Vector2(x + 14, inner.position.y + 3), stripe_col, 1.8, true)
		# Bottom wheat-ear chevron
		draw_line(Vector2(x, inner.end.y - 3), Vector2(x + 7, inner.end.y - 7), stripe_col, 1.8, true)
		draw_line(Vector2(x + 7, inner.end.y - 7), Vector2(x + 14, inner.end.y - 3), stripe_col, 1.8, true)
		x += 22.0

	# Left self-drawn carrot-leaf shield + exclamation mark emblem
	var cx := inner.position.x + 42.0
	var cy := inner.get_center().y
	var shield := PackedVector2Array([
		Vector2(cx - 21, cy - 18), Vector2(cx + 21, cy - 18),
		Vector2(cx + 19, cy + 5), Vector2(cx, cy + 22), Vector2(cx - 19, cy + 5)
	])
	draw_colored_polygon(shield, Color("3c1d14", scale_in))
	var shield_face := PackedVector2Array([
		Vector2(cx - 17, cy - 14), Vector2(cx + 17, cy - 14),
		Vector2(cx + 15, cy + 3), Vector2(cx, cy + 17), Vector2(cx - 15, cy + 3)
	])
	draw_colored_polygon(shield_face, Color("d9452e" if urgent else "cf7d2b", scale_in))
	shield.append(shield[0])
	draw_polyline(shield, Color("ffd782", scale_in), 2.0, true)
	# Twin carrot leaves crowning the shield
	var leaf_l := PackedVector2Array([Vector2(cx - 2, cy - 18), Vector2(cx - 12, cy - 28), Vector2(cx - 3, cy - 26), Vector2(cx, cy - 18)])
	var leaf_r := PackedVector2Array([Vector2(cx + 2, cy - 18), Vector2(cx + 12, cy - 28), Vector2(cx + 3, cy - 26), Vector2(cx, cy - 18)])
	draw_colored_polygon(leaf_l, Color("7eb85d", scale_in))
	draw_colored_polygon(leaf_r, Color("93cc6d", scale_in))
	# Exclamation mark inside shield
	draw_rect(Rect2(cx - 2.5, cy - 10, 5.0, 14.0), Color("fff6df", scale_in))
	draw_circle(Vector2(cx, cy + 9.5), 3.0, Color("fff6df", scale_in), true, -1, true)

	# Right-side wave receipt, from the actual queued boss.
	var badge_rect := _badge_rect(inner)
	var badge_x := badge_rect.position.x
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color("3d1b14", 0.92 * scale_in)
	badge_sb.border_color = Color("f6c366", 0.9 * scale_in)
	badge_sb.set_border_width_all(1.5)
	badge_sb.set_corner_radius_all(8)
	draw_style_box(badge_sb, badge_rect)
	draw_string(font, Vector2(badge_rect.position.x, badge_rect.get_center().y + 6), "第 %d 波" % int(active_alert.wave), HORIZONTAL_ALIGNMENT_CENTER, badge_rect.size.x, 16, Color("ffe29c", scale_in))

	# Main title & body text (high-contrast cream white)
	var text_x := inner.position.x + 76.0
	var text_w := badge_x - text_x - 8.0
	var title_sz := 23 if app.model.state.settings.large_text else 21
	var body_sz := 14 if app.model.state.settings.large_text else 13
	var title_str := str(active_alert.title)
	var body_str := str(active_alert.body)
	draw_string_outline(font, Vector2(text_x, inner.position.y + 34), title_str, HORIZONTAL_ALIGNMENT_LEFT, text_w, title_sz, 3, Color("381410", scale_in))
	draw_string(font, Vector2(text_x, inner.position.y + 34), title_str, HORIZONTAL_ALIGNMENT_LEFT, text_w, title_sz, Color("fff7e3", scale_in))
	draw_string_outline(font, Vector2(text_x, inner.position.y + 58), body_str, HORIZONTAL_ALIGNMENT_LEFT, _body_width(inner,text_x), body_sz, 2, Color("381410", scale_in))
	draw_string(font, Vector2(text_x, inner.position.y + 58), body_str, HORIZONTAL_ALIGNMENT_LEFT, _body_width(inner,text_x), body_sz, Color("ffecc6", scale_in))
