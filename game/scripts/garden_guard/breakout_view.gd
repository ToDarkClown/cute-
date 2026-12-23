extends "res://scripts/garden_guard/breakout_art.gd"
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")

const Cabinet = preload("res://scripts/garden_guard/breakout_cabinet.gd")
const BrickArt = preload("res://scripts/garden_guard/breakout_art.gd")
const FX_CAP := 52
const PARTICLE_CAP := 160
## The bottom timber rail: serve button, help chip, live effects, cabinet tools.
const POWER_BAR := Rect2(152, 347, 112, 30)
const HELP_BAR := Rect2(112, 348, 28, 28)
const COIN_PLATE := Rect2(364, 11, 92, 38)
const POWER_COLUMNS := 4
const POWER_CELL := Vector2(28, 15)
const POWER_VISIBLE := 8
const REWARD := Vector2(405, 31)
const CAPSULE_TEX := {
	"triple": "scene/breakout/brk_capsule_triple",
	"storm": "scene/breakout/brk_capsule_storm",
	"fire": "scene/breakout/brk_capsule_fire",
	"blast": "scene/breakout/brk_capsule_blast",
	"wide": "scene/breakout/brk_capsule_wide",
	"slow": "scene/breakout/brk_capsule_slow",
	"magnet": "scene/breakout/brk_capsule_magnet",
	"net": "scene/breakout/brk_capsule_net",
	"gold": "scene/breakout/brk_capsule_gold",
	"rapid": "scene/breakout/brk_capsule_rapid",
}
const DEBRIS_TEX := [
	"scene/breakout/brk_debris_0",
	"scene/breakout/brk_debris_1",
	"scene/breakout/brk_debris_2",
	"scene/breakout/brk_debris_3",
]
var bold_font: Font
var overlay_styles: Dictionary = {}
var activity: Dictionary
var brick_layer: Control
var brick_nodes := {}
var bricks_dirty := true
var last_entry := 0.0
var reduced := false
var clock := 0.0
var projected := 0
var preview_drawn := 0.0
var previous_tier := 0
var payout_pulse := 0.0
var last_harvest := Vector2(240, 154)
var last_seq := 0
var effects: Array[Dictionary] = []
var brick_impacts := {}
var ball_impacts := {}
var tracks := {}
var paddle_width := 38.0
var paddle_hit := 0.0
var paddle_direction := 0.0
var shot_recoil := 0.0
var board_shake := 0.0
var particle_budget := PARTICLE_CAP
var score_pop := 0.0
var stage_pop := 0.0
var stage_name := ""
var stage_special := ""
var stage_card := -9.0
var stage_until := -9.0
var power_flash := {}
var notes: Array[Dictionary] = []
## Score gates and their payouts, handed over by the arcade view (economy lives
## in `s5_progress.gd`); the catalogue copy is only a fallback.
var tiers: Array = Data.TIERS
var tier_coins: Array = Data.TIER_COINS

func configure(a: Dictionary, typeface: Font, coins: int, economy: Dictionary = {}) -> void:
	activity = a
	font = typeface
	bold_font = Kit.font(typeface, 0.55)
	last_seq = a.breakout.seq
	previous_tier = coins
	preview_drawn = coins
	paddle_width = Rules.half_width(a)
	if economy.get("tiers") is Array and (economy.tiers as Array).size() == 2:
		tiers = economy.tiers
	if economy.get("coins") is Array and (economy.coins as Array).size() == 3:
		tier_coins = economy.coins
	stage_name = Rules.level_name(a)
	stage_special = str(Rules.level(a).get("special", ""))
	mouse_filter = MOUSE_FILTER_IGNORE
	var cabinet := Cabinet.new()
	cabinet.show_behind_parent = true
	add_child(cabinet)
	brick_layer = Control.new()
	brick_layer.mouse_filter = MOUSE_FILTER_IGNORE
	brick_layer.show_behind_parent = true
	add_child(brick_layer)
	update_bricks()
	# Reuse effect slots. No particles, labels or tweens become individual scene nodes.
	for i in range(FX_CAP):
		effects.append({"until": 0.0, "start": 0.0, "kind": "", "p": Vector2.ZERO,
			"tint": Color.WHITE, "v": Vector2.ZERO, "value": 0, "combo": 0, "priority": 0, "material": ""})

func refresh(dt: float, a: Dictionary, quiet_motion: bool, coins: int, sound: Node) -> void:
	activity = a
	var motion_changed := quiet_motion != reduced
	var animating := not brick_impacts.is_empty() or board_shake > 0.0
	reduced = quiet_motion
	projected = coins
	if not a.paused:
		clock += minf(dt, .1)
		for event in a.breakout.events:
			if event.seq > last_seq:
				last_seq = int(event.seq)
				play_event(event)
				if sound != null:
					sound.cue(event)
		if projected != previous_tier:
			payout_pulse = .62
			previous_tier = projected
			if not reduced:
				spawn("coin", last_harvest, GOLD, .55, 3, Vector2.ZERO, 0, 0)
				spawn("coin", last_harvest + Vector2(9, 6), GOLD, .65, 3, Vector2.ZERO, 0, 0)
		var blend := 1.0 if reduced else 1.0 - exp(-21.0 * dt)
		paddle_width = lerpf(paddle_width, Rules.half_width(a), blend)
		preview_drawn = move_toward(preview_drawn, projected, dt * 16.0) if not reduced else projected
		payout_pulse = maxf(0.0, payout_pulse - dt)
		paddle_hit = maxf(0.0, paddle_hit - dt * 5.5)
		shot_recoil = maxf(0.0, shot_recoil - dt * 9.0)
		board_shake = maxf(0.0, board_shake - dt * 4.9)
		score_pop = maxf(0.0, score_pop - dt * 2.6)
		stage_pop = maxf(0.0, stage_pop - dt * 1.7)
		for source in [brick_impacts, ball_impacts]:
			for id in source.keys():
				if source[id] + .25 < clock:
					source.erase(id)
		for i in range(notes.size() - 1, -1, -1):
			if notes[i].until <= clock:
				notes.remove_at(i)
		update_tracks(a)
	var entry: float = a.breakout.entry
	if bricks_dirty or motion_changed or animating or (not reduced and last_entry < .45):
		update_bricks()
		bricks_dirty = false
	last_entry = entry
	queue_redraw()

func update_tracks(a: Dictionary) -> void:
	var present := {}
	for ball in a.breakout.balls:
		present[ball.id] = true
		if reduced or ball.hold > 0:
			tracks.erase(ball.id)
			continue
		var p := Vector2(ball.x, ball.y)
		var track: PackedVector2Array = tracks.get(ball.id, PackedVector2Array())
		if track.is_empty() or p.distance_squared_to(track[-1]) > 9:
			if track.size() >= 9:
				track.remove_at(0)
			track.append(p)
			tracks[ball.id] = track
	for id in tracks.keys():
		if not present.has(id):
			tracks.erase(id)

func power_tint(kind: String) -> Color:
	return Color(Data.POWERS[kind][3])

func ball_state(a: Dictionary) -> String:
	for kind in ["gold", "fire", "blast", "slow"]:
		if a.breakout.powers.has(kind):
			return kind
	return ""

func _overlay_box(id: String) -> StyleBoxTexture:
	if overlay_styles.has(id):
		return overlay_styles[id]
	var base := Journal.style(id)
	if base == null:
		return null
	var copy := base.duplicate() as StyleBoxTexture
	overlay_styles[id] = copy
	return copy

func play_event(e: Dictionary) -> void:
	var p := Vector2(e.x, e.y)
	var v := Vector2(e.dx, e.dy)
	var tint := Color(Data.BRICKS[e.type][2]) if Data.BRICKS.has(e.type) else GOLD
	match e.kind:
		"stage":
			bricks_dirty = true
			tracks.clear()
			brick_impacts.clear()
			ball_impacts.clear()
			notes.clear()
			for effect in effects:
				if effect.kind in ["clear", "finish"]:
					effect.until = minf(effect.until, clock)
			stage_pop = 1.0
			stage_name = Rules.level_name(activity)
			stage_special = str(Rules.level(activity).get("special", ""))
			stage_card = clock
			stage_until = clock + .96
		"hit", "break":
			bricks_dirty = true
			if e.kind == "hit" and not reduced:
				brick_impacts[e.id] = clock
				spawn("chip", p, tint, .22, 0, v, 0, 0, e.type)
			elif e.kind == "break":
				last_harvest = p
				score_pop = 1.0
				spawn("break", p, tint, .58, 1, v, e.value, e.combo, e.type)
				if e.type == "G":
					spawn("shard", p, GOLD, .62, 2, v, 0, 0, "G")
					spawn("coin", p, GOLD, .55, 2, v, 0, 0)
				elif e.type == "X":
					spawn("ember", p, GOLD.lightened(.2), .42, 2, v, 0, 0, "X")
				elif e.combo in [3, 6, 9, 12]:
					spawn("coin", p, GOLD, .55, 2, v, 0, 0)
		"rail", "launch", "paddle", "net", "magnet":
			ball_impacts[e.id] = clock
			if e.kind in ["launch", "magnet"]:
				tracks.erase(e.id)
			if e.kind == "paddle":
				paddle_hit = 1.0
				paddle_direction = clampf((e.x - activity.pet_x) / Rules.half_width(activity), -1, 1)
			if not reduced:
				spawn("chip", p, Color("a4e8bc") if e.kind == "net" else GOLD, .28, 0, v, 0, 0)
		"shot":
			shot_recoil = 1.0
		"burst":
			board_shake = 1.0
			bricks_dirty = true
			if not reduced:
				spawn("burst", p, Color("ffc47e"), .48, 3, v, e.value, 0)
		"power", "split":
			var ink := power_tint(e.type)
			if e.kind == "power":
				power_flash[e.type] = clock
				note(str(Data.POWERS[e.type][0]), p, ink, e.type)
			if not reduced:
				spawn(e.kind, p, ink, .49, 3, v, e.value, 0)
		"lost":
			if e.value == 1:
				spawn("lost", p, Color("f0a18b"), .57, 3, v, 0, 0)
		"combo", "clear", "finish":
			if e.kind == "clear":
				# The completion line replaces the board card, never shares it.
				stage_card = -9.0
				stage_until = -9.0
			spawn(e.kind, p, GOLD, .77, 4, v, e.value, 0)
		"assist":
			spawn("assist", p, Color("c9e3a6"), 1.4, 3, v, 0, 0)

## A short local label at the pickup, merged when the same effect repeats and
## stacked at most three deep so a burst of pickups never becomes a wall of text.
func note(text: String, p: Vector2, tint: Color, kind: String) -> void:
	for other in notes:
		if other.kind == kind and other.until > clock:
			other.start = clock
			other.until = clock + .95
			return
	notes.append({"text": text, "p": p, "start": clock, "until": clock + .95,
		"tint": tint, "kind": kind, "lift": 0.0})
	while notes.size() > 3:
		notes.pop_front()
	# Newest on the bottom, older labels lift out of the way.
	var step := 0
	for i in range(notes.size() - 1, -1, -1):
		notes[i].lift = -17.0 * step
		step += 1

func spawn(kind: String, p: Vector2, tint: Color, lifetime: float, priority: int,
		v: Vector2, value: int, combo: int, material: String = "") -> void:
	var slot: Dictionary = {}
	for candidate in effects:
		if candidate.until <= clock:
			slot = candidate
			break
		if candidate.priority <= priority and (slot.is_empty() or candidate.priority < slot.priority
				or (candidate.priority == slot.priority and candidate.until < slot.until)):
			slot = candidate
	if slot.is_empty():
		return
	slot.start = clock
	slot.until = clock + lifetime
	slot.kind = kind
	slot.p = p
	slot.tint = tint
	slot.v = v
	slot.value = value
	slot.combo = combo
	slot.priority = priority
	slot.material = material

func update_bricks() -> void:
	var s: Dictionary = activity.breakout
	var offset := Vector2(sin(clock * 96.0), cos(clock * 118.0)) * 1.55 * board_shake if not reduced else Vector2.ZERO
	var drawn := {}
	for b in s.bricks:
		if b.hp <= 0 and b.type != "#":
			continue
		var cell := int(b.row) * 8 + int(b.col)
		if not brick_nodes.has(cell):
			var art := BrickArt.new()
			art.mouse_filter = MOUSE_FILTER_IGNORE
			brick_layer.add_child(art)
			brick_nodes[cell] = art
		var node: BrickArt = brick_nodes[cell]
		node.use_tile(b)
		node.show()
		var p := Rules.center(b)
		var entry := clampf((s.entry - b.row * .037) / .24, 0.0, 1.0)
		var p_scale := Vector2.ONE
		var flash := 0.0 if reduced else maxf(0, 1.0 - (clock - brick_impacts.get(b.id, -1.0)) * 6.0)
		if not reduced:
			var ease_in := 1.0 - pow(1.0 - entry, 3.0)
			p.y -= 12.0 * (1.0 - ease_in)
			p_scale = Vector2(1.0 + .075 * flash, maxf(.12, ease_in * (1.0 - .18 * flash)))
		node.position = p + offset
		node.scale = p_scale
		node.self_modulate = Color(1.0 + .44 * flash, 1.0 + .39 * flash, 1.0 + .27 * flash)
		drawn[cell] = true
	for cell in brick_nodes:
		if not drawn.has(cell):
			brick_nodes[cell].hide()

func _draw() -> void:
	if activity.is_empty() or font == null:
		return
	var a := activity
	var s: Dictionary = a.breakout
	draw_header(a)
	draw_power_bar(s)
	draw_net(s.net)
	for item in s.drops:
		draw_drop(item)
	var bullet_tex := Journal.texture("scene/breakout/brk_bullet")
	for bolt in s.bolts:
		var p := Vector2(bolt.x, bolt.y)
		if bullet_tex != null:
			draw_texture_rect(bullet_tex, Rect2(p.x - 3.0, p.y - 0.6, 6.0, 12.0), false)
		else:
			line(p, p + Vector2(0, 11), Color("bb83ce"), 3.5)
			line(p, p + Vector2(0, 8), Color("ffe0f8"), 1.4)
	particle_budget = PARTICLE_CAP
	for priority in range(4, -1, -1):
		for effect in effects:
			if effect.until > clock and effect.priority == priority:
				draw_effect(effect)
	var active_hold: bool = s.balls.any(func(ball): return ball.hold > 0.0)
	if not a.ended and not a.paused and a.stage_wait <= 0.0 and (a.await_launch or active_hold):
		draw_aim(a)
	var slant := clampf(s.paddle_v * .000024, -.02, .02) + .026 * paddle_hit * paddle_direction
	paddle(Vector2(a.pet_x, Rules.PADDLE_Y), paddle_width, paddle_hit if not reduced else 0.0,
		slant if not reduced else 0.0, s.powers, shot_recoil)
	for ball in s.balls:
		draw_ball(a, ball)
	if a.await_launch and not a.ended and a.stage_wait <= 0.0:
		var lift := 0.85 * sin(clock * 8.0) if not reduced else 0.0
		ball_sprite(Rules.serve_point(a) + Vector2(0, -1 + lift), ball_state(a), 1.0, 0.0)
	if not a.paused:
		for item in notes:
			draw_note(item)
		draw_stage_card(a)
	if a.paused and not a.ended:
		draw_pause(a)

func draw_header(a: Dictionary) -> void:
	text_at("弹球消砖", Vector2(25, 30.5), 21, Color("8a5530", 0.72), false, bold_font)
	text_at("弹球消砖", Vector2(24, 29), 21, Color("fff8e8"), false, bold_font)
	var step: int = int(a.stage)
	var headline := "第 %d 关 · %s" % [step, stage_name]
	# The board number gives a small hop when a new one opens.
	var score_text := str(a.score)
	var headline_px := roundi(11.0 * (1.0 + .22 * stage_pop))
	var score_px := roundi((16.0 if score_text.length() > 6 else 20.0) * (1.0 + .10 * score_pop))
	if font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, headline_px).x > 119.0:
		headline = "第 %d 关" % step
	text_at(headline, Vector2(26, 48), headline_px, Color("5b3d27", 0.55))
	text_at(headline, Vector2(25, 47), headline_px, Color("fff1d0"))
	text_at("分数", Vector2(206, 23), 9, MUTED, true)
	text_at(score_text, Vector2(206, 45), score_px, INK, true, bold_font)
	if a.combo >= 2:
		text_at("×%d" % mini(999, a.combo), Vector2(226, 24), 10, Color("c2704a"), false, bold_font)
	text_at("生命", Vector2(312, 23), 9, MUTED, true)
	var life_on := Journal.texture("scene/breakout/brk_life_on")
	var life_off := Journal.texture("scene/breakout/brk_life_off")
	for i in range(3):
		var p := Vector2(298 + i * 14, 37)
		var ltex := life_on if i < a.lives else life_off
		if ltex != null:
			draw_texture_rect(ltex, Rect2(p.x - 6.0, p.y - 6.0, 12.0, 12.0), false)
		else:
			draw_circle(p, 4.4, Color("ef9980") if i < a.lives else Color("574235"), true, -1, true)
	# The enamel coin plate carries the one number a run is paid on.
	var enamel_muted := Color("cfe0c8")
	text_at("预计金币", Vector2(372, 22), 8, enamel_muted)
	var coin_tex := Journal.texture("scene/breakout/brk_coin")
	if coin_tex != null:
		draw_texture_rect(coin_tex, Rect2(370, 29, 12, 12), false)
	else:
		glyph("gold", Vector2(376, 35), GOLD, 4.6)
	text_at("+" + CoinFormat.format(projected), Vector2(386, 41), 16, Kit.COIN_LIGHT, false, bold_font)
	var tier := "满档"
	if a.score < int(tiers[0]):
		tier = "%d/%d" % [a.score, int(tiers[0])]
	elif a.score < int(tiers[1]):
		tier = "%d/%d" % [a.score, int(tiers[1])]
	text_at_right(tier, 450, 41, 8, enamel_muted if a.score < int(tiers[1]) else GOLD.lightened(.2))
	if payout_pulse > 0.0 and not reduced:
		draw_arc(Vector2(376, 35), 7.0 + 5.0 * (1.0 - payout_pulse / .62), 0, TAU, 20,
			Color(GOLD, payout_pulse), 1, true)

func draw_power_bar(s: Dictionary) -> void:
	var index := 0
	var chip_tex := Journal.texture("scene/breakout/brk_tray_chip")
	for kind in Data.POWER_ORDER:
		if not s.powers.has(kind):
			continue
		if index >= POWER_VISIBLE:
			text_at("+%d" % (s.powers.size() - POWER_VISIBLE), POWER_BAR.end + Vector2(2, -4), 8, MUTED)
			break
		var left: float = s.powers[kind]
		var full: float = Data.POWERS[kind][1]
		var ratio := clampf(left / maxf(.001, full), 0.0, 1.0)
		var tint := power_tint(kind)
		var cell := Vector2(index % POWER_COLUMNS, floori(float(index) / POWER_COLUMNS))
		var p := POWER_BAR.position + cell * POWER_CELL
		var bounds := Rect2(p, POWER_CELL - Vector2.ONE)
		var flash := clampf(1.0 - (clock - float(power_flash.get(kind, -9.0))) * 2.2, 0.0, 1.0)
		var warning := left <= 3.0 and not reduced
		var pulse := .72 + .28 * absf(sin(clock * 5.0)) if warning else 1.0
		# The chip fades over its last third of a second instead of vanishing.
		var fade := clampf(left / .34, 0.0, 1.0)
		if chip_tex != null:
			draw_texture_rect(chip_tex, bounds, false, Color(1.0, 1.0, 1.0, .35 + .65 * fade))
		else:
			slab(bounds, Color(Color("fdf6e4"), .35 + .65 * fade), 4)
		if flash > 0.0:
			slab(bounds, Color(tint, .24 * flash), 4)
		power_icon(kind, p + Vector2(1.0, 0.0), Color(1.0, 1.0, 1.0, pulse * (.4 + .6 * fade)))
		var sec_ink := Color("c2704a") if left <= 3.0 else INK
		var sec_num := ceili(left)
		var sec_px := 8 if sec_num >= 10 else 9
		text_at(str(sec_num), p + Vector2(20.5, 10.0), sec_px, Color(sec_ink, pulse * (.4 + .6 * fade)), true, bold_font)
		draw_rect(Rect2(p + Vector2(15.6, 11.6), Vector2(9.2 * ratio, 1.4)), Color(tint.darkened(0.24), .92 * fade))
		index += 1
	if index == 0:
		text_at("强化道具会显示在这里", Vector2(POWER_BAR.position.x + POWER_BAR.size.x * .5, POWER_BAR.position.y + 18),
			10, Color(MUTED, .75), true)

func describe_tooltip(p: Vector2) -> String:
	var a := activity
	if a.is_empty():
		return ""
	if HELP_BAR.has_point(p):
		return "鼠标 / A D 移动挡板\n左键 / Enter / 空格 发球\nP 暂停 · 击碎全部目标进入下一关"
	if COIN_PLATE.has_point(p):
		return "当前预计可得 %s 金币（按有效得分与过关数结算，徽章条件单独计算）。" % CoinFormat.format(projected)
	if POWER_BAR.has_point(p):
		var cell := ((p - POWER_BAR.position) / POWER_CELL).floor()
		var index := int(cell.y) * POWER_COLUMNS + int(cell.x)
		for kind in Data.POWER_ORDER:
			if not a.breakout.powers.has(kind):
				continue
			if index == 0:
				var extra := (" · 余 %d 次" % a.breakout.net) if kind == "net" else ""
				return "%s · 剩 %.0f 秒%s\n%s" % [Data.POWERS[kind][0], ceil(a.breakout.powers[kind]),
					extra, Data.POWER_HELP.get(kind, "")]
			index -= 1
	for drop in a.breakout.drops:
		if p.distance_squared_to(Vector2(drop.x, drop.y)) <= 15.0 * 15.0:
			return "%s\n%s" % [Data.POWERS[drop.type][0], Data.POWER_HELP.get(drop.type, "")]
	if Rules.FIELD.has_point(p) and a.await_launch and a.stage_wait <= 0.0 and not a.paused and not a.ended:
		return "点击场地发球，弹球会沿虚线弹出"
	return ""

func draw_net(charges: int) -> void:
	if charges <= 0:
		return
	var tex := Journal.texture("scene/breakout/brk_net_2" if charges >= 2 else "scene/breakout/brk_net_1")
	if tex != null:
		draw_texture_rect(tex, Rect2(22, 322, 436, 10), false)
		return
	var tint := Color("a4dfb3")
	line(Vector2(23, Rules.NET_Y), Vector2(457, Rules.NET_Y), Color(tint, .48 + .18 * charges), 1)

func draw_drop(item: Dictionary) -> void:
	if item.y > Rules.FIELD.end.y - 10:
		return
	var p := Vector2(item.x, item.y)
	var kind: String = item.type
	var bob := sin(clock * 7.0 + item.id) if not reduced else 0.0
	p.x += bob
	var id := str(CAPSULE_TEX.get(kind, ""))
	var tex := Journal.texture(id) if not id.is_empty() else null
	if tex != null:
		draw_texture_rect(tex, Rect2(p.x - 16.0, p.y - 9.0, 32.0, 20.0), false)
		return
	var tint := power_tint(kind)
	draw_circle(p, 8.8, Color("33402f"), true, -1, true)
	glyph(kind, p, tint, 6.6)

func draw_aim(a: Dictionary) -> void:
	var p := Rules.serve_point(a)
	var v := Rules.serve_direction(a)
	var alpha := 1.0 if a.shots < 2 else .74
	if not reduced:
		alpha *= .92 + .08 * sin(clock * 2.4)
	for i in range(5):
		var dot := p + v * (13 + i * 7.5)
		draw_circle(dot, 2.3 - .23 * i, Color(INK, (.42 - .06 * i) * alpha), true, -1, true)
		draw_circle(dot, 1.8 - .20 * i, Color(CREAM, (.92 - .12 * i) * alpha), true, -1, true)
	draw_serve_prompt(a, alpha)

## A small annotation beside the paddle: never over the ball, never over the aim.
func draw_serve_prompt(a: Dictionary, alpha: float) -> void:
	var first: bool = a.shots == 0 and a.stage <= 1
	var head := "移动挡板接住弹球" if first else ""
	var tail := "点击发球 · Enter"
	var head_width: float = font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x if first else 0.0
	var tail_width: float = font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var width: float = maxf(head_width, tail_width) + 22.0
	var height: float = 36.0 if first else 24.0
	var top: float = 264.0 if first else 274.0
	var half: float = paddle_width + 12.0
	var x: float = a.pet_x + half
	if x + width > 452.0:
		x = a.pet_x - half - width
	x = clampf(x, 26.0, 452.0 - width)
	var pill := _overlay_box("pill_wheat")
	if pill != null:
		pill.modulate_color = Color(1.0, 1.0, 1.0, alpha)
		draw_style_box(pill, Rect2(x, top, width, height))
	else:
		slab(Rect2(x, top, width, height), Color(Color("fff8e8"), .92 * alpha), 9)
	if first:
		text_at(head, Vector2(x + 11, top + 14), 9, Color(INK_SOFT, alpha))
		text_at(tail, Vector2(x + 11, top + 29), 11, Color(INK, alpha), false, bold_font)
	else:
		text_at(tail, Vector2(x + 11, top + 16), 11, Color(INK, alpha), false, bold_font)

func draw_ball(a: Dictionary, ball: Dictionary) -> void:
	var p := Vector2(ball.x, ball.y)
	if p.y > Rules.FIELD.end.y:
		return
	var state := ball_state(a)
	var tint := power_tint(state) if not state.is_empty() else Color("fff8e8")
	var v := Vector2(ball.vx, ball.vy)
	var power: Dictionary = a.breakout.powers
	var rate: float = Data.POWERS.slow[2] if a.breakout.powers.has("slow") else 1.0
	var stretch := 1.0
	if not reduced and ball.hold <= 0:
		var strength := clampf((v.length() * rate - 235) / 295.0, .12, 1.0)
		var track: PackedVector2Array = tracks.get(ball.id, PackedVector2Array())
		var max_length := 15.0 + strength * 24.0 + minf(9.0, a.combo * 1.5)
		if not state.is_empty():
			max_length += 8.0
		var from := p
		for i in range(track.size() - 1, -1, -1):
			var q := track[i]
			var t := clampf(1.0 - p.distance_to(q) / max_length, 0, 1)
			if t <= 0.0:
				break
			var trail_tint := power_tint("fire") if power.has("fire") else tint
			line(from, q, Color(trail_tint, t * .38), 1.0 + t * 4.8)
			from = q
		var impact := clampf(1.0 - (clock - ball_impacts.get(ball.id, -1.0)) * 7.0, 0, 1)
		stretch = 1.0 + .13 * strength - impact * .24
	ball_sprite(p, state, stretch, v.angle())
	if power.has("blast") or ball.hold > 0:
		var rim := power_tint("magnet") if ball.hold > 0 else power_tint("blast")
		draw_arc(p, Rules.RADIUS + 2.6, .3, TAU - .3, 21, Color(rim, .66), 1.2, true)

func draw_note(item: Dictionary) -> void:
	var t := clampf((clock - float(item.start)) / maxf(.001, float(item.until) - float(item.start)), 0.0, 1.0)
	var alpha := 1.0 - smoothstep(.55, 1.0, t)
	var p: Vector2 = item.p + Vector2(0, -34.0 - 14.0 * t + float(item.get("lift", 0.0)))
	p.x = clampf(p.x, 70, 410)
	p.y = clampf(p.y, 84, 288)
	var text: String = item.text
	var size_px := 11
	var width := (bold_font if bold_font != null else font).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var rect := Rect2(p + Vector2(-width * .5 - 14, -12), Vector2(width + 30, 22))
	var pill := _overlay_box("pill_leaf")
	if pill != null:
		pill.modulate_color = Color(1.0, 1.0, 1.0, alpha)
		draw_style_box(pill, rect)
	else:
		slab(rect, Color(Color("edf3de"), .94 * alpha), 10)
	power_icon(str(item.kind), rect.position + Vector2(6.0, 4.0), Color(1.0, 1.0, 1.0, alpha))
	text_at(text, rect.position + Vector2(23.0, 15.0), size_px, Color(INK, alpha), false, bold_font)

func draw_stage_card(a: Dictionary) -> void:
	var t := (clock - stage_card) / .96
	if t < 0.0 or t > 1.0:
		return
	var alpha := smoothstep(0.0, .16, t) * (1.0 - smoothstep(.68, 1.0, t))
	var special := not stage_special.is_empty()
	var centre := Vector2(240, 142)
	var width := 136.0 if not special else 172.0
	var card := Rect2(centre - Vector2(width * .5, 0), Vector2(width, 62))
	if special:
		for i in range(12):
			var q := centre + Vector2(0, 31) + Vector2.from_angle(i * TAU / 12.0 + t * 2.0) * (62 + 30 * t)
			sparkle(q, 3.2 * (1.0 - t) + 1.0, Color(GOLD, alpha * .85))
	var panel := _overlay_box("panel_card")
	if panel != null:
		panel.modulate_color = Color(1.0, 1.0, 1.0, alpha)
		draw_style_box(panel, card)
	else:
		slab(card, Color(Color("fff8e9"), .94 * alpha), 12)
	text_at("第 %d 关" % a.stage, centre + Vector2(0, 32), 20, Color(INK, alpha), true, bold_font)
	text_at(stage_name, centre + Vector2(0, 50), 12, Color(Color("c2704a") if special else Color("6f8f4f"), alpha), true, bold_font)

func draw_pause(a: Dictionary) -> void:
	var field := Rules.FIELD
	draw_rect(field, Color(Color("241c13"), .42))
	var card := Rect2(120, 174, 240, 92)
	var panel := _overlay_box("panel_paper")
	if panel != null:
		panel.modulate_color = Color.WHITE
		draw_style_box(panel, card)
	else:
		slab(card, Color("fff8e9"), 12)
	text_at("暂停", Vector2(240, 206), 22, INK, true, bold_font)
	text_at("按 P 或点击暂停键继续", Vector2(240, 229), 11, INK_SOFT, true)
	text_at("第 %d 关 · %s" % [a.stage, stage_name], Vector2(240, 250), 11, Color("6f8f4f"), true, bold_font)

func draw_effect(fx: Dictionary) -> void:
	var p: Vector2 = fx.p
	var t := clampf((clock - fx.start) / (fx.until - fx.start), 0, 1)
	var tint: Color = fx.tint
	var opacity := 1.0 - smoothstep(.47, 1.0, t)
	var drift := 0.0 if reduced else t
	match fx.kind:
		"chip", "break", "burst", "shard", "ember":
			if not reduced:
				var size_px := 44.0 if fx.kind == "burst" else 19.0 if fx.kind == "break" else 11.0
				var count := 12 if fx.kind == "burst" else 4 + mini(4, int(fx.combo)) if fx.kind == "break" else 3
				if fx.kind == "shard":
					count = 7
				var radius := minf(size_px * (.23 + t * .77), minf(absf(p.x - 22.0), absf(458.0 - p.x)))
				if fx.kind == "break":
					var d_tex := Journal.texture(DEBRIS_TEX[mini(3, int(floor(t * 4.0)))])
					if d_tex != null:
						draw_texture_rect(d_tex, Rect2(p.x - 12.0, p.y - 12.0, 24.0, 24.0), false,
							Color(1.0, 1.0, 1.0, 1.0 - smoothstep(.65, 1.0, t)))
				elif radius > 3 and p.y > 73:
					draw_arc(p, radius, .18, TAU + .18, 21, Color(tint, (1 - t) * .62), 2 if fx.kind == "burst" else 1, true)
					if fx.kind == "burst":
						draw_arc(p, radius * .72, -2.8, 2.8, 23, Color(GOLD, (1 - t) * .44), 1, true)
				crumbs(p, tint, fx.v, count, t, size_px, fx.material)
				if fx.kind == "break":
					var glint := p + Vector2(8 + 7 * t, -6 - 15 * t)
					draw_circle(glint, (1.0 - t) * 2.8, Color(GOLD, opacity * .78), true, -1, true)
				if fx.kind == "ember":
					for i in range(5):
						var q := p + Vector2.from_angle(i * 1.7 + t * 4.0) * (6 + 18 * t)
						line(q, q + Vector2(0, -5 * (1.0 - t)), Color(GOLD, (1 - t) * .7), 1.5)
			if fx.kind == "break" and (fx.combo <= 4 or fx.combo % 4 == 0):
				floating("+%d" % fx.value, p + Vector2(0, -6 - 16 * drift), 12, tint, opacity)
		"coin":
			if not reduced and t > .09:
				var k := t * t
				var q := p.lerp(REWARD, k) - Vector2(0, 27 * sin(PI * t))
				draw_circle(q, 3.2 + (1 - t), Color(GOLD, minf(1.0, (1 - t) * 4)), true, -1, true)
				line(q + Vector2(0, -2), q + Vector2(0, 2), Color("bb793d"))
		"power", "split":
			crumbs(p, tint, Vector2.UP, 10 if fx.kind == "split" else 6, t, 28)
		"clear":
			floating("第 %d 关 完成" % fx.value, Vector2(240, 148 - 7 * drift), 18, GOLD, opacity)
			if not reduced:
				for i in range(6):
					var q := Vector2(240, 138) + Vector2.from_angle(i * TAU / 6) * 42
					crumbs(q, GOLD, Vector2.UP, 4, t, 36)
		"finish":
			floating("收成结算", Vector2(240, 211 - 7 * drift), 20, GOLD, opacity)
			if not reduced:
				for i in range(6):
					var q := Vector2(240, 200) + Vector2.from_angle(i * TAU / 6) * 42
					crumbs(q, GOLD, Vector2.UP, 4, t, 36)
		"combo":
			floating("%d 连击" % fx.value, p + Vector2(0, -8 - drift * 12), 16, GOLD, opacity)
		"lost":
			floating("落球  ·  余 %d 条生命" % activity.lives, Vector2(240, 275), 14, tint, opacity)
		"assist":
			floating("球路微调 · 指向剩余砖块", p, 11, tint, opacity)

func floating(note: String, p: Vector2, px: int, tint: Color, opacity: float) -> void:
	p.x = clampf(p.x, 71, 409)
	p.y = clampf(p.y, 80, 305)
	text_at(note, p + Vector2(0, 1.2), px, Color(INK, opacity * .85), true, bold_font)
	text_at(note, p, px, Color(tint, opacity), true, bold_font)

func crumbs(p: Vector2, tint: Color, direction: Vector2, count: int, t: float, spread: float, material: String = "") -> void:
	for i in range(count):
		var ray := Vector2.from_angle(float(i) * TAU / count + .37)
		var q := p + (ray * (7 + spread * t) + direction * (spread * .4 * t)) * (.65 + (i % 3) * .17)
		q.y += t * t * 11
		if Rules.FIELD.grow(-5).has_point(q):
			if particle_budget <= 0:
				return
			particle_budget -= 1
			var alpha := (1.0 - t) * .82
			if material == "F":
				var radius := (2.5 if i % 2 == 0 else 1.4) * (1.0 - t)
				draw_circle(q, radius, Color(tint, alpha), true, -1, true)
				if radius > 1:
					draw_circle(q - Vector2(.6, .8), radius * .32, Color(tint.lightened(.48), alpha), true, -1, true)
			elif material in ["W", "S", "#"] and t < .75:
				var tangent := ray.rotated(PI * .5)
				var size_px := (1.0 - t) * (3.6 if material == "W" else 2.3)
				shape([q + ray * size_px, q + tangent * size_px * .55, q - ray * size_px * .6,
					q - tangent * size_px * .35], Color(tint, alpha))
			elif material == "G" and t < .82:
				var tangent := ray.rotated(PI * .5)
				var size_px := (1.0 - t) * 3.4
				shape([q + Vector2(0, -size_px), q + Vector2(size_px, 0),
					q + Vector2(0, size_px), q + Vector2(-size_px, 0)],
					Color(tint.lightened(.35), alpha))
				line(q + tangent * size_px * .2, q - tangent * size_px * .2, Color("fff8dd", alpha), 1)
			elif material == "X":
				line(q, q + ray * (3.4 + spread * .05) * (1.0 - t), Color(GOLD, alpha), 2.0)
			elif i % 3 == 0:
				sparkle(q, (1.0 - t) * 3.7, Color(tint.lightened(.28), alpha))
			else:
				line(q, q + ray * (2.8 + spread * .07) * (1.0 - t), Color(tint, alpha), 1.6)
