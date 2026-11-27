extends "res://scripts/garden_guard/breakout_art.gd"

const Cabinet = preload("res://scripts/garden_guard/breakout_cabinet.gd")
const BrickArt = preload("res://scripts/garden_guard/breakout_art.gd")
const FX_CAP := 52
const PARTICLE_CAP := 160
const EFFECT_BAR := Rect2(115, 350, 308, 22)
const REWARD := Vector2(405, 31)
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
var pickup_notice := ""
var pickup_until := 0.0

func configure(a: Dictionary, typeface: Font, coins: int) -> void:
	activity = a
	font = typeface
	last_seq = a.breakout.seq
	previous_tier = coins
	preview_drawn = coins
	paddle_width = Rules.half_width(a)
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
		for source in [brick_impacts, ball_impacts]:
			for id in source.keys():
				if source[id] + .25 < clock:
					source.erase(id)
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

func ball_tint(a: Dictionary) -> Color:
	for kind in ["gold", "fire", "blast", "slow"]:
		if a.breakout.powers.has(kind):
			return power_tint(kind)
	return Color("fff5c9")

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
		"hit", "break":
			bricks_dirty = true
			if e.kind == "hit" and not reduced:
				brick_impacts[e.id] = clock
				spawn("chip", p, tint, .22, 0, v, 0, 0, e.type)
			elif e.kind == "break":
				last_harvest = p
				spawn("break", p, tint, .58, 1, v, e.value, e.combo, e.type)
				if e.type == "G" or e.combo in [3, 6, 9, 12]:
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
				pickup_notice = Data.POWERS[e.type][0]
				pickup_until = clock + .82
			if not reduced:
				spawn(e.kind, p, ink, .49, 3, v, e.value, 0)
		"lost":
			if e.value == 1:
				spawn("lost", p, Color("f0a18b"), .57, 3, v, 0, 0)
		"combo", "clear", "finish":
			spawn(e.kind, p, GOLD, .77, 4, v, e.value, 0)
		"assist":
			spawn("assist", p, Color("c9e3a6"), 1.0, 3, v, 0, 0)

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
	for bolt in s.bolts:
		var p := Vector2(bolt.x, bolt.y)
		line(p, p + Vector2(0, 11), Color("bb83ce"), 3.5)
		line(p, p + Vector2(0, 8), Color("ffe0f8"), 1.4)
	particle_budget = PARTICLE_CAP
	for priority in range(4, -1, -1):
		for effect in effects:
			if effect.until > clock and effect.priority == priority:
				draw_effect(effect)
	var active_hold: bool = s.balls.any(func(ball): return ball.hold > 0.0)
	if not a.ended and a.stage_wait <= 0.0 and (a.await_launch or active_hold):
		draw_aim(a)
	var slant := clampf(s.paddle_v * .000024, -.02, .02) + .026 * paddle_hit * paddle_direction
	paddle(Vector2(a.pet_x, Rules.PADDLE_Y), paddle_width, paddle_hit if not reduced else 0.0,
		slant if not reduced else 0.0, s.powers, shot_recoil)
	for ball in s.balls:
		draw_ball(a, ball)
	if a.await_launch and not a.ended and a.stage_wait <= 0.0:
		var lift := 0.85 * sin(clock * 8.0) if not reduced else 0.0
		sphere(Rules.serve_point(a) + Vector2(0, -1 + lift), Rules.RADIUS, ball_tint(a), 1.0, 0.0)

func draw_header(a: Dictionary) -> void:
	text_at("田园弹球", Vector2(24, 28), 22)
	text_at("%02d / %02d  %s" % [a.stage, Data.LEVELS.size(), Data.LEVELS[int(a.stage) - 1][0]], Vector2(25, 45), 11, MUTED)
	text_at("分数", Vector2(199, 24), 10, MUTED, true)
	text_at(str(a.score), Vector2(199, 43), 19, CREAM, true)
	if a.combo >= 2:
		text_at("×%d" % a.combo, Vector2(230, 42), 10, GOLD, true)
	var seconds := maxi(0, ceili(a.duration - a.elapsed))
	text_at("时间", Vector2(270, 24), 10, MUTED, true)
	text_at("%d" % seconds, Vector2(270, 43), 18, GOLD if seconds <= 15 else CREAM, true)
	text_at("生命", Vector2(326, 24), 10, MUTED, true)
	for i in range(3):
		var r := 4.0
		var p := Vector2(315 + i * 11, 37)
		draw_circle(p, r, Color("ef9980") if i < a.lives else Color("574235"), true, -1, true)
		if i < a.lives:
			draw_circle(p + Vector2(-1, -1), 1.3, Color("ffc3a2"), true, -1, true)
	text_at("已到账 0", Vector2(410, 24), 10, MUTED, true)
	glyph("gold", Vector2(377, 38), GOLD, 5)
	text_at("预计 +%d" % roundi(preview_drawn), Vector2(418, 42), 13, GOLD, true)
	if payout_pulse > 0.0 and not reduced:
		draw_arc(Vector2(377, 38), 8.0 + 6.0 * (1.0 - payout_pulse / .62), 0, TAU, 24,
			Color(GOLD, payout_pulse), 1, true)

func draw_power_bar(s: Dictionary) -> void:
	var index := 0
	for kind in Data.POWERS:
		if not s.powers.has(kind):
			continue
		var p := Vector2(EFFECT_BAR.position.x + index * 38, EFFECT_BAR.position.y)
		var tint := power_tint(kind)
		slab(Rect2(p, Vector2(36, 21)), Color("473830"), 4)
		glyph(kind, p + Vector2(8, 9), tint, 5.2)
		text_at(str(ceili(s.powers[kind])), p + Vector2(25, 13), 11, tint, true)
		line(p + Vector2(3, 18), p + Vector2(3 + 30.0 * s.powers[kind] / Data.POWERS[kind][1], 18), tint, 1)
		index += 1
	if index == 0:
		text_at("强化道具", Vector2(135, 365), 11, MUTED)
		line(Vector2(193, 361), Vector2(403, 361), Color("745840"))

func describe_tooltip(p: Vector2) -> String:
	if EFFECT_BAR.has_point(p):
		var index := floori((p.x - EFFECT_BAR.position.x) / 38)
		for kind in Data.POWERS:
			if activity.breakout.powers.has(kind):
				if index == 0:
					return "%s  %.1f 秒%s" % [Data.POWERS[kind][0], activity.breakout.powers[kind],
						(" · 余 %d 次" % activity.breakout.net) if kind == "net" else ""]
				index -= 1
	for drop in activity.breakout.drops:
		if p.distance_squared_to(Vector2(drop.x, drop.y)) <= 14.0 * 14.0:
			return Data.POWERS[drop.type][0]
	return ""

func draw_net(charges: int) -> void:
	if charges == 0:
		return
	var tint := Color("a4dfb3")
	for i in range(31):
		var p := Vector2(23 + i * 14.4, Rules.NET_Y)
		line(p + Vector2(0, -3), p + Vector2(10, 3), Color(tint, .58))
		line(p + Vector2(0, 3), p + Vector2(10, -3), Color(tint, .38))
	line(Vector2(23, Rules.NET_Y), Vector2(457, Rules.NET_Y), Color(tint, .48 + .18 * charges), 1)

func draw_drop(item: Dictionary) -> void:
	if item.y > Rules.FIELD.end.y - 10:
		return
	var p := Vector2(item.x, item.y)
	var kind: String = item.type
	var tint := power_tint(kind)
	var bob := sin(clock * 7.0 + item.id) if not reduced else 0.0
	p.x += bob
	draw_circle(p + Vector2(0, 2), 11.3, SHADOW, true, -1, true)
	draw_circle(p, 10.4 + bob * .4, Color(tint, .30), true, -1, true)
	draw_circle(p, 8.2, Color("344236"), true, -1, true)
	draw_arc(p, 8.9, 0, TAU, 24, tint, 1.3, true)
	glyph(kind, p, tint, 6)
	if not reduced:
		sparkle(p + Vector2(-9, -8), 2.5 + bob, Color(tint, .82))

func draw_aim(a: Dictionary) -> void:
	var p := Rules.serve_point(a)
	var v := Rules.serve_direction(a)
	for i in range(5):
		var dot := p + v * (13 + i * 7.5)
		draw_circle(dot, 2.0 - .23 * i, Color(CREAM, .86 - .13 * i), true, -1, true)
	if not reduced:
		draw_arc(p, 9 + sin(clock * 7) * 1.4, PI + .2, TAU - .2, 17, Color(GOLD, .55), 1, true)

func draw_ball(a: Dictionary, ball: Dictionary) -> void:
	var p := Vector2(ball.x, ball.y)
	if p.y > Rules.FIELD.end.y:
		return
	var tint := ball_tint(a)
	var v := Vector2(ball.vx, ball.vy)
	var power: Dictionary = a.breakout.powers
	var rate: float = Data.POWERS.slow[2] if a.breakout.powers.has("slow") else 1.0
	var stretch := 1.0
	if not reduced and ball.hold <= 0:
		var strength := clampf((v.length() * rate - 235) / 295.0, .12, 1.0)
		var track: PackedVector2Array = tracks.get(ball.id, PackedVector2Array())
		var max_length := 15.0 + strength * 24.0 + minf(9.0, a.combo * 1.5)
		if tint != Color("fff5c9"):
			max_length += 8.0
		var from := p
		for i in range(track.size() - 1, -1, -1):
			var q := track[i]
			var t := clampf(1.0 - p.distance_to(q) / max_length, 0, 1)
			if t <= 0.0:
				break
			var trail_tint := power_tint("fire") if power.has("fire") else tint
			line(from, q, Color(trail_tint, t * .35), 1.0 + t * 4.8)
			from = q
		var impact := clampf(1.0 - (clock - ball_impacts.get(ball.id, -1.0)) * 7.0, 0, 1)
		stretch = 1.0 + .13 * strength - impact * .24
	sphere(p, Rules.RADIUS, tint, stretch, v.angle())
	if power.has("blast") or ball.hold > 0:
		var rim := power_tint("magnet") if ball.hold > 0 else power_tint("blast")
		draw_arc(p, Rules.RADIUS + 2.6, .3, TAU - .3, 21, Color(rim, .66), 1, true)

func draw_effect(fx: Dictionary) -> void:
	var p: Vector2 = fx.p
	var t := clampf((clock - fx.start) / (fx.until - fx.start), 0, 1)
	var tint: Color = fx.tint
	var opacity := 1.0 - smoothstep(.47, 1.0, t)
	var drift := 0.0 if reduced else t
	match fx.kind:
		"chip", "break", "burst":
			if not reduced:
				var size_px := 44.0 if fx.kind == "burst" else 19.0 if fx.kind == "break" else 11.0
				var count := 12 if fx.kind == "burst" else 4 + mini(4, int(fx.combo)) if fx.kind == "break" else 3
				var radius := minf(size_px * (.23 + t * .77), minf(absf(p.x - 22.0), absf(458.0 - p.x)))
				if radius > 3 and p.y > 73:
					draw_arc(p, radius, .18, TAU + .18, 21, Color(tint, (1 - t) * .62), 2 if fx.kind == "burst" else 1, true)
					if fx.kind == "burst":
						draw_arc(p, radius * .72, -2.8, 2.8, 23, Color(GOLD, (1 - t) * .44), 1, true)
				crumbs(p, tint, fx.v, count, t, size_px, fx.material)
				if fx.kind == "break":
					var glint := p + Vector2(8 + 7 * t, -6 - 15 * t)
					draw_circle(glint, (1.0 - t) * 2.8, Color(GOLD, opacity * .78), true, -1, true)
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
		"clear", "finish":
			if fx.kind == "clear" or not activity.won:
				floating("清场  ·  第 %d 关" % fx.value if fx.kind == "clear" else "收成结算",
					Vector2(240, 211 - 7 * drift), 20, GOLD, opacity)
			if not reduced:
				for i in range(6):
					var q := Vector2(240, 200) + Vector2.from_angle(i * TAU / 6) * 42
					crumbs(q, GOLD, Vector2.UP, 4, t, 36)
		"combo":
			floating("%d 连击" % fx.value, p + Vector2(0, -8 - drift * 12), 16, GOLD, opacity)
		"lost":
			floating("落球  ·  余 %d 条生命" % activity.lives, Vector2(240, 275), 14, tint, opacity)
		"assist":
			floating("接球时轻微引导至剩余目标", p, 12, tint, opacity)

func floating(note: String, p: Vector2, px: int, tint: Color, opacity: float) -> void:
	p.x = clampf(p.x, 71, 409)
	p.y = clampf(p.y, 80, 305)
	text_at(note, p + Vector2(0, 1.5), px, Color(Color("16241e"), opacity), true)
	text_at(note, p, px, Color(tint, opacity), true)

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
			elif i % 3 == 0:
				sparkle(q, (1.0 - t) * 3.7, Color(tint.lightened(.28), alpha))
			else:
				line(q, q + ray * (2.8 + spread * .07) * (1.0 - t), Color(tint, alpha), 1.6)
