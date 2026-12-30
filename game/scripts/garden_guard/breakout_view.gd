extends "res://scripts/garden_guard/breakout_art.gd"
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Craft = preload("res://scripts/garden_guard/s8_craft_frame.gd")
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")

const Cabinet = preload("res://scripts/garden_guard/breakout_cabinet.gd")
const BrickArt = preload("res://scripts/garden_guard/breakout_art.gd")
const FX_CAP := 52
const PARTICLE_CAP := 160
## Bottom timber rail: dynamic serve/vital pod on left + spacious 296px buff bay on right; system keys moved to top-right.
const VITAL_POD := Rect2(12, 347, 118, 34)
const POWER_BAR := Rect2(143, 350, 286, 28)
const HELP_BAR := Rect2(338, 18, 24, 24)
const COIN_PLATE := Rect2(236, 10, 96, 42)
const POWER_VISIBLE := 8
const REWARD := Vector2(252, 31)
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
var stage_hint := ""
var stage_card := -9.0
var stage_until := -9.0
var hitstop_for := 0.0
var net_ripple := 0.0
var net_hit_x := 240.0
var fever_glow := 0.0
var clear_flash := 0.0
var delayed_bursts: Array[Dictionary] = []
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
	stage_hint = str(Rules.level(a).get("hint", ""))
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
		var step_dt := minf(dt, .1)
		if hitstop_for > 0.0 and not reduced:
			hitstop_for = maxf(0.0, hitstop_for - step_dt)
			step_dt *= 0.22
		clock += step_dt
		for event in a.breakout.events:
			if event.seq > last_seq:
				last_seq = int(event.seq)
				play_event(event)
				if sound != null:
					sound.cue(event)
		for i in range(delayed_bursts.size() - 1, -1, -1):
			var b_ev: Dictionary = delayed_bursts[i]
			if clock >= float(b_ev.fire_at):
				var bp: Vector2 = b_ev.p
				var bval: int = int(b_ev.value)
				delayed_bursts.remove_at(i)
				board_shake = maxf(board_shake, 0.92)
				hitstop_for = maxf(hitstop_for, 0.025)
				spawn("burst", bp, Color("ffc47e"), .52, 3, Vector2.ZERO, bval, 0, "X")
				spawn("ember", bp, GOLD.lightened(.25), .45, 2, Vector2.UP, 0, 0, "X")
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
		board_shake = maxf(0.0, board_shake - dt * 4.5)
		net_ripple = maxf(0.0, net_ripple - dt * 2.8)
		clear_flash = maxf(0.0, clear_flash - dt * 2.2)
		fever_glow = move_toward(fever_glow, 1.0 if int(a.combo) >= 8 else 0.0, dt * 3.5)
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
		if track.is_empty() or p.distance_squared_to(track[-1]) > 7:
			if track.size() >= 14:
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
			delayed_bursts.clear()
			notes.clear()
			for effect in effects:
				if effect.kind in ["clear", "finish"]:
					effect.until = minf(effect.until, clock)
			stage_pop = 1.0
			stage_name = Rules.level_name(activity)
			stage_special = str(Rules.level(activity).get("special", ""))
			stage_hint = str(Rules.level(activity).get("hint", ""))
			stage_card = clock
			stage_until = clock + (1.42 if not stage_hint.is_empty() else .96)
		"hit", "break":
			bricks_dirty = true
			if e.kind == "hit" and not reduced:
				brick_impacts[e.id] = clock
				var chip_tint := Color("eef6fa") if e.type == "#" else tint
				spawn("chip", p, chip_tint, .25, 0, v, 0, 0, e.type)
			elif e.kind == "break":
				last_harvest = p
				score_pop = 1.0
				spawn("break", p, tint, .58, 1, v, e.value, e.combo, e.type)
				if e.type == "G":
					spawn("shard", p, GOLD, .62, 2, v, 0, 0, "G")
					spawn("coin", p, GOLD, .55, 2, v, 0, 0)
				elif e.type == "X":
					spawn("ember", p, GOLD.lightened(.2), .45, 2, v, 0, 0, "X")
				elif e.combo in [3, 6, 9, 12]:
					spawn("coin", p, GOLD, .55, 2, v, 0, 0)
		"rail", "launch", "paddle", "net", "magnet":
			ball_impacts[e.id] = clock
			if e.kind in ["launch", "magnet"]:
				tracks.erase(e.id)
			if e.kind == "paddle":
				paddle_hit = 1.0
				paddle_direction = clampf((e.x - activity.pet_x) / Rules.half_width(activity), -1, 1)
			elif e.kind == "net":
				net_ripple = 1.0
				net_hit_x = p.x
			if not reduced:
				spawn("chip", p, Color("a4e8bc") if e.kind == "net" else GOLD, .28, 0, v, 0, 0)
		"shot":
			shot_recoil = 1.0
		"burst":
			bricks_dirty = true
			var wave := roundi(clampf(float(e.get("dx", 0.0)), 0.0, 1.0) * 10.0)
			if wave <= 0 or reduced:
				board_shake = 1.0
				if not reduced:
					hitstop_for = 0.035
					spawn("burst", p, Color("ffc47e"), .52, 3, Vector2.ZERO, e.value, 0, "X")
			else:
				delayed_bursts.append({"fire_at": clock + float(wave) * 0.06, "p": p, "value": int(e.value)})
		"power", "split":
			var ink := power_tint(e.type)
			if e.kind == "power":
				power_flash[e.type] = clock
				note(str(Data.POWERS[e.type][0]), p, ink, e.type)
			elif e.kind == "split" and int(e.value) >= 80:
				note("满球超载 +80 · 道具延长", p, GOLD, "overflow")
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
				clear_flash = 1.0
				if not reduced:
					hitstop_for = 0.16
					board_shake = maxf(board_shake, 0.78)
			spawn(e.kind, p, GOLD, .85 if e.kind == "clear" else .77, 4, v, e.value, 0)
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

func _shake_offset() -> Vector2:
	if reduced or board_shake <= 0.001:
		return Vector2.ZERO
	return Vector2(sin(clock * 96.0), cos(clock * 118.0)) * 2.4 * board_shake

func update_bricks() -> void:
	var s: Dictionary = activity.breakout
	var offset := _shake_offset()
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
	draw_vital_pod(a, s)
	draw_power_bar(s)
	var danger_on: bool = int(a.lives) <= 1 and not a.ended
	var lit_jewels := clampi(int(floor(float(a.combo) / 2.0)), 0, 4)
	Craft.draw_side_jewels(self, 10.5, 112.0, 294.0, 4, lit_jewels, danger_on, 2.5, clock, reduced)
	Craft.draw_side_jewels(self, 469.5, 112.0, 294.0, 4, lit_jewels, danger_on, 2.5, clock, reduced)
	var shake := _shake_offset()
	if (fever_glow > 0.02 or danger_on) and not a.ended:
		Craft.draw_stage_well(self, Rules.FIELD, 7.0, fever_glow, 1.0 if danger_on else 0.0, clock, reduced)
	if clear_flash > 0.01 and not reduced:
		draw_rect(Rules.FIELD, Color("fff8dc", 0.18 * clear_flash))
	draw_set_transform(shake)
	draw_special_brick_fx(a, s)
	draw_net(s.net, s.powers)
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
	var pad_exp := 0.0
	if not reduced:
		for pk in ["wide", "rapid", "magnet"]:
			if s.powers.has(pk) and float(s.powers[pk]) <= 3.0:
				pad_exp = maxf(pad_exp, 0.5 + 0.5 * sin(clock * 14.0))
	paddle(Vector2(a.pet_x, Rules.PADDLE_Y), paddle_width, paddle_hit if not reduced else 0.0,
		slant if not reduced else 0.0, s.powers, shot_recoil, pad_exp)
	var focus_id := -1
	if s.balls.size() >= 2:
		var lowest_y := 165.0
		for b_cand in s.balls:
			if float(b_cand.hold) <= 0.0 and float(b_cand.vy) > 0.0 and float(b_cand.y) > lowest_y:
				lowest_y = float(b_cand.y)
				focus_id = int(b_cand.id)
	for ball in s.balls:
		draw_ball(a, ball, int(ball.id) == focus_id)
	if a.await_launch and not a.ended and a.stage_wait <= 0.0:
		var lift := 0.85 * sin(clock * 8.0) if not reduced else 0.0
		ball_sprite(Rules.serve_point(a) + Vector2(0, -1 + lift), ball_state(a), 1.0, 0.0)
	draw_set_transform(Vector2.ZERO)
	if not a.paused:
		for item in notes:
			draw_note(item)
		draw_stage_card(a)
	if a.paused and not a.ended:
		draw_pause(a)

func draw_special_brick_fx(a: Dictionary, s: Dictionary) -> void:
	if reduced:
		return
	var endgame_reticle: bool = int(s.left) > 0 and int(s.left) <= 3 and not a.ended and a.stage_wait <= 0.0
	for b in s.bricks:
		if int(b.hp) <= 0:
			continue
		var p := Rules.center(b)
		var bt: String = str(b.type)
		if bt == "X":
			var fuse := 0.55 + 0.45 * sin(clock * 11.0 + float(b.id))
			var sp := p + Vector2(18.0, -7.5)
			draw_circle(sp, 3.4 * fuse + 1.0, Color("ff9d42", 0.36 * fuse), true, -1, true)
			sparkle(sp, 2.8 * fuse + 0.9, Color("fff3a8", 0.90))
		elif bt == "G":
			var sweep := fmod(clock * 1.15 + float(b.col) * 0.27 + float(b.row) * 0.19, 2.4)
			if sweep < 0.7:
				var u := sweep / 0.7
				var gx := lerpf(-18.0, 18.0, u)
				line(p + Vector2(gx - 3.5, -7.0), p + Vector2(gx + 3.5, 7.0), Color("fffbe0", 0.58 * sin(PI * u)), 2.4)
		elif bt == "L":
			var halo := 0.5 + 0.5 * sin(clock * 3.8 + float(b.id))
			draw_rect(Rect2(p - Vector2(23.5, 9.5), Vector2(47.0, 19.0)), Color("d6b8ff", 0.22 + 0.28 * halo), false, 1.5)
		if endgame_reticle:
			var pulse := 0.55 + 0.45 * sin(clock * (8.5 if bool(s.assist) else 5.2))
			var col := Color("ffdf76", 0.62 + 0.35 * pulse) if bool(s.assist) else Color("fff4c2", 0.42 + 0.32 * pulse)
			var r := Rect2(p - Vector2(25.0, 11.0), Vector2(50.0, 22.0))
			for corner in [[r.position, Vector2(6, 0), Vector2(0, 5)],
					[Vector2(r.end.x, r.position.y), Vector2(-6, 0), Vector2(0, 5)],
					[Vector2(r.position.x, r.end.y), Vector2(6, 0), Vector2(0, -5)],
					[r.end, Vector2(-6, 0), Vector2(0, -5)]]:
				var c: Vector2 = corner[0]
				line(c, c + Vector2(corner[1]), col, 1.8)
				line(c, c + Vector2(corner[2]), col, 1.8)

func draw_header(a: Dictionary) -> void:
	# 左上标题刻在蜂蜜柚木顶框上，紧挨金色砖块徽章
	text_at("弹球消砖", Vector2(47, 28), 14, Craft.INK, false, bold_font)
	var step: int = int(a.stage)
	var headline := "第 %d 关 · %s" % [step, stage_name]
	var headline_px := roundi(9.5 * (1.0 + .16 * stage_pop))
	if font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, headline_px).x > 86.0:
		headline = "第 %d 关" % step
	text_at(headline, Vector2(47, 43), headline_px, Craft.INK_SOFT)
	# 居中左：暖羊皮纸凹槽得分表 + 鲜明连击胶囊
	var sw := Cabinet.SCORE_WELL
	var score_text := str(a.score)
	var score_px := roundi((15.0 if score_text.length() > 5 else 18.0) * (1.0 + .10 * score_pop))
	if a.combo >= 2:
		text_at("得分", Vector2(sw.position.x + 10.0, 22.0), 9, Craft.INK_SOFT)
		var c_str := "×%d" % mini(999, a.combo)
		var cw := (bold_font if bold_font != null else font).get_string_size(c_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 10.0
		var pill := Rect2(sw.end.x - cw - 6.0, 13.0, cw, 13.0)
		var c_top := Color("ff9a44") if a.combo >= 8 else (Color("ffcf5c") if a.combo >= 5 else Color("fce6ad"))
		var c_bot := Color("d94f2b") if a.combo >= 8 else (Color("e69a24") if a.combo >= 5 else Color("ecc878"))
		var c_ink := Color("fffdf6") if a.combo >= 8 else Color("4a2606")
		Craft.draw_grad_round(self, pill, 5.0, c_top, c_bot, 4)
		text_at(c_str, Vector2(pill.get_center().x, pill.position.y + 10.0), 9, c_ink, true, bold_font)
	else:
		text_at("得分", Vector2(sw.get_center().x, 22.0), 9, Craft.INK_SOFT, true)
	text_at(score_text, Vector2(sw.get_center().x, 44.0), score_px, Craft.INK, true, bold_font)
	# 居中右：暖羊皮纸凹槽预计金币窗 + 档位进度金条
	var cw_rect := Cabinet.COIN_WELL
	var coin_tex := Journal.texture("scene/breakout/brk_coin")
	if coin_tex != null:
		draw_texture_rect(coin_tex, Rect2(cw_rect.position.x + 8.0, 17.0, 14.0, 14.0), false)
	else:
		glyph("gold", Vector2(cw_rect.position.x + 15.0, 24.0), GOLD, 5.0)
	text_at("+" + CoinFormat.format(projected), Vector2(cw_rect.position.x + 25.0, 29.0), 14, Craft.NUM_CARAMEL, false, bold_font)
	var tier := "满档"
	var tier_ratio := 1.0
	if a.score < int(tiers[0]):
		tier = "%d/%d" % [a.score, int(tiers[0])]
		tier_ratio = clampf(float(a.score) / maxf(1.0, float(tiers[0])), 0.0, 1.0)
	elif a.score < int(tiers[1]):
		tier = "%d/%d" % [a.score, int(tiers[1])]
		tier_ratio = clampf(float(a.score - int(tiers[0])) / maxf(1.0, float(int(tiers[1]) - int(tiers[0]))), 0.0, 1.0)
	text_at_right(tier, cw_rect.end.x - 8.0, 28.0, 8.5, Craft.INK_SOFT if a.score < int(tiers[1]) else Craft.SAGE_GOOD)
	Craft.draw_gold_bar(self, Rect2(cw_rect.position.x + 9.0, 39.0, cw_rect.size.x - 18.0, 4.5), tier_ratio, a.score >= int(tiers[1]), false)
	if payout_pulse > 0.0 and not reduced:
		draw_arc(Vector2(cw_rect.position.x + 15.0, 24.0), 7.5 + 5.0 * (1.0 - payout_pulse / .62), 0, TAU, 20,
			Color(GOLD, payout_pulse), 1.5, true)

## 底栏左侧动态位：开球飞行期间平滑化为【生命爱心 + 活跃球数】实时仪（告别发球中灰置废键）！
func draw_vital_pod(a: Dictionary, s: Dictionary) -> void:
	var holding: bool = s.balls.any(func(ball): return ball.hold > 0.0)
	var ready: bool = not a.ended and a.ready_for <= 0 and a.stage_wait <= 0 \
		and s.serve_in <= 0 and (a.await_launch or holding)
	if ready or a.paused:
		return
	Craft.draw_enamel_well(self, VITAL_POD, 9.0, "parchment", 0.25 if int(a.lives) <= 1 else 0.0)
	var life_on := Journal.texture("scene/breakout/brk_life_on")
	var life_off := Journal.texture("scene/breakout/brk_life_off")
	var danger_hop := 0.0 if (reduced or int(a.lives) > 1) else absf(sin(clock * 8.0)) * 2.0
	for i in range(3):
		var p := Vector2(VITAL_POD.position.x + 16.0 + float(i) * 16.0, VITAL_POD.get_center().y - (danger_hop if i == 0 else 0.0))
		var ltex := life_on if i < a.lives else life_off
		if ltex != null:
			draw_texture_rect(ltex, Rect2(p.x - 6.5, p.y - 6.5, 13.0, 13.0), false)
		else:
			draw_circle(p, 4.8, Color("e6634c") if i < a.lives else Color("cbb79b"), true, -1, true)
	var div_x := VITAL_POD.position.x + 68.0
	draw_line(Vector2(div_x, VITAL_POD.position.y + 7.0), Vector2(div_x, VITAL_POD.end.y - 7.0), Color("c4a06d", 0.72), 1.1, true)
	var ball_p := Vector2(div_x + 14.0, VITAL_POD.get_center().y)
	draw_circle(ball_p, 5.2, Color("9a6212"), true, -1, true)
	draw_circle(ball_p, 4.2, Color("f6c544"), true, -1, true)
	draw_circle(ball_p - Vector2(1.3, 1.3), 1.4, Color("fffbe0"), true, -1, true)
	var active_n := maxi(1, s.balls.size())
	text_at("×%d" % active_n, Vector2(div_x + 23.0, VITAL_POD.get_center().y + 4.5), 12, Craft.INK, false, bold_font)

func draw_power_bar(s: Dictionary) -> void:
	var active: Array[String] = []
	for kind in Data.POWER_ORDER:
		if s.powers.has(kind):
			active.append(kind)
	if active.is_empty():
		text_at("击碎彩砖掉落强化道具 · 实时倒计时",
			Vector2(POWER_BAR.get_center().x, POWER_BAR.get_center().y + 4.0),
			10, Color("fff6e0", 0.86), true)
		return
	var shown := mini(active.size(), POWER_VISIBLE)
	var gap := 4.0 if shown <= 5 else 2.5
	var max_w := 54.0 if shown <= 5 else floorf((POWER_BAR.size.x - gap * float(shown - 1)) / float(shown))
	var card_w := minf(max_w, floorf((POWER_BAR.size.x - gap * float(shown - 1)) / float(shown)))
	var card_h := POWER_BAR.size.y
	for i in range(shown):
		var kind := active[i]
		var left: float = s.powers[kind]
		var full: float = Data.POWERS[kind][1]
		var ratio := clampf(left / maxf(.001, full), 0.0, 1.0)
		var tint := power_tint(kind)
		var bounds := Rect2(POWER_BAR.position.x + float(i) * (card_w + gap), POWER_BAR.position.y, card_w, card_h)
		var flash := clampf(1.0 - (clock - float(power_flash.get(kind, -9.0))) * 2.2, 0.0, 1.0)
		var warning := left <= 3.0 and not reduced
		var pulse := .66 + .34 * absf(sin(clock * 7.5)) if warning else 1.0
		var fade := clampf(left / .34, 0.0, 1.0)
		var bg_top := Color("fff0ec") if warning else Color("fffcf4")
		var bg_bot := Color("fad8ce") if warning else Color("f3e2c2")
		var rim_c := Color("d94c36") if warning else Color("b38348")
		Craft.draw_grad_round(self, bounds, 6.0, Color(bg_top, (.4 + .6 * fade) * pulse), Color(bg_bot, (.4 + .6 * fade) * pulse), 4)
		Craft.draw_round_stroke(self, bounds, 6.0, Color(rim_c, .92 * fade), 1.3 if warning else 1.1, 4)
		if flash > 0.0:
			Craft.draw_grad_round(self, bounds, 6.0, Color(tint, .26 * flash), Color(tint, .14 * flash), 4)
		var compact := card_w < 42.0
		power_icon(kind, bounds.position + Vector2(2.0 if compact else 4.0, 2.0), Color(1.0, 1.0, 1.0, pulse * (.45 + .55 * fade)))
		var sec_ink := Color("c43822") if left <= 3.0 else Craft.INK
		var sec_num := ceili(left)
		var sec_txt := "%ds" % sec_num if not compact else str(sec_num)
		var sec_px := 8 if (compact and sec_num >= 10) else (9 if compact else 10)
		text_at_right(sec_txt, bounds.end.x - (3.0 if compact else 5.0), bounds.position.y + 14.5, sec_px,
			Color(sec_ink, pulse * (.45 + .55 * fade)), bold_font)
		# 底部高对比倒计时条
		var bar_r := Rect2(bounds.position.x + 4.0, bounds.end.y - 6.5, bounds.size.x - 8.0, 3.2)
		Craft.draw_grad_round(self, bar_r, 1.6, Color(0.32, 0.20, 0.09, 0.22 * fade), Color(0.32, 0.20, 0.09, 0.18 * fade), 3)
		var fw := bar_r.size.x * ratio
		if fw >= 2.0:
			var bar_col := Color("e04a34") if warning else tint.darkened(0.08)
			Craft.draw_grad_round(self, Rect2(bar_r.position, Vector2(fw, bar_r.size.y)), 1.6, Color(bar_col, .95 * fade), Color(bar_col.darkened(0.14), .95 * fade), 3)

func describe_tooltip(p: Vector2) -> String:
	var a := activity
	if a.is_empty():
		return ""
	if HELP_BAR.has_point(p):
		return "鼠标 / A D 移动挡板\n左键 / Enter / 空格 发球\nP 暂停 · 击碎全部目标进入下一关"
	if COIN_PLATE.has_point(p):
		return "当前预计可得 %s 金币（按有效得分与过关数结算，徽章条件单独计算）。" % CoinFormat.format(projected)
	if POWER_BAR.has_point(p):
		var active: Array[String] = []
		for kind in Data.POWER_ORDER:
			if a.breakout.powers.has(kind):
				active.append(kind)
		var shown := mini(active.size(), POWER_VISIBLE)
		if shown > 0:
			var gap := 4.0 if shown <= 5 else 2.5
			var max_w := 54.0 if shown <= 5 else floorf((POWER_BAR.size.x - gap * float(shown - 1)) / float(shown))
			var card_w := minf(max_w, floorf((POWER_BAR.size.x - gap * float(shown - 1)) / float(shown)))
			var idx := int(floorf((p.x - POWER_BAR.position.x) / maxf(1.0, card_w + gap)))
			if idx >= 0 and idx < shown:
				var kind := active[idx]
				var extra := (" · 余 %d 次" % a.breakout.net) if kind == "net" else ""
				return "%s · 剩 %.0f 秒%s\n%s" % [Data.POWERS[kind][0], ceil(a.breakout.powers[kind]),
					extra, Data.POWER_HELP.get(kind, "")]
	for drop in a.breakout.drops:
		if p.distance_squared_to(Vector2(drop.x, drop.y)) <= 15.0 * 15.0:
			return "%s\n%s" % [Data.POWERS[drop.type][0], Data.POWER_HELP.get(drop.type, "")]
	if Rules.FIELD.has_point(p) and a.await_launch and a.stage_wait <= 0.0 and not a.paused and not a.ended:
		return "点击场地发球，弹球会沿虚线弹出"
	return ""

func draw_net(charges: int, powers: Dictionary = {}) -> void:
	if charges <= 0:
		return
	var exp_alpha := 1.0
	if not reduced and powers.has("net") and float(powers["net"]) <= 3.0:
		exp_alpha = 0.52 + 0.48 * absf(sin(clock * 11.0))
	var tex := Journal.texture("scene/breakout/brk_net_2" if charges >= 2 else "scene/breakout/brk_net_1")
	if tex != null:
		draw_texture_rect(tex, Rect2(22, 322, 436, 10), false, Color(1.0, 1.0, 1.0, exp_alpha))
	else:
		var tint := Color("a4dfb3")
		line(Vector2(23, Rules.NET_Y), Vector2(457, Rules.NET_Y), Color(tint, (.48 + .18 * charges) * exp_alpha), 1.5)
	if net_ripple > 0.01 and not reduced:
		var pts := PackedVector2Array()
		for i in range(25):
			var u := float(i) / 24.0
			var nx := lerpf(24.0, 456.0, u)
			var dist := absf(nx - net_hit_x)
			var env := exp(-dist * 0.016) * net_ripple
			var ny := Rules.NET_Y + sin(clock * 38.0 - dist * 0.08) * 5.2 * env
			pts.append(Vector2(nx, ny))
		draw_polyline(pts, Color("d8ffdf", 0.85 * net_ripple), 2.2, true)

func draw_drop(item: Dictionary) -> void:
	if item.y > Rules.FIELD.end.y:
		return
	var p := Vector2(item.x, item.y)
	var kind: String = item.type
	var bob := sin(clock * 7.0 + item.id) if not reduced else 0.0
	p.x += bob
	var tint := power_tint(kind)
	if not reduced:
		var glow := 0.65 + 0.35 * sin(clock * 8.0 + float(item.id))
		draw_circle(p, 13.5, Color(tint, 0.22 * glow), true, -1, true)
	var id := str(CAPSULE_TEX.get(kind, ""))
	var tex := Journal.texture(id) if not id.is_empty() else null
	if tex != null:
		draw_texture_rect(tex, Rect2(p.x - 16.0, p.y - 9.0, 32.0, 20.0), false)
		return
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

func draw_ball(a: Dictionary, ball: Dictionary, danger_focus: bool = false) -> void:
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
		var strength := clampf((v.length() * rate - 235) / 295.0, .14, 1.0)
		var track: PackedVector2Array = tracks.get(ball.id, PackedVector2Array())
		var max_length := 22.0 + strength * 30.0 + minf(14.0, a.combo * 1.8)
		if not state.is_empty():
			max_length += 10.0
		var from := p
		var trail_tint := power_tint("fire") if power.has("fire") else tint
		for i in range(track.size() - 1, -1, -1):
			var q := track[i]
			var t := clampf(1.0 - p.distance_to(q) / max_length, 0, 1)
			if t <= 0.0:
				break
			line(from, q, Color(trail_tint, t * .28), 2.0 + t * 6.8)
			line(from, q, Color("fffbe6", t * .52), 0.9 + t * 2.8)
			if (power.has("fire") or a.combo >= 8) and i % 3 == 0:
				draw_circle(q, 1.4 * t + 0.5, Color(GOLD, t * 0.68), true, -1, true)
			from = q
		var impact := clampf(1.0 - (clock - ball_impacts.get(ball.id, -1.0)) * 7.0, 0, 1)
		stretch = 1.0 + .15 * strength - impact * .24
	if danger_focus and not reduced:
		var dp := 0.55 + 0.45 * sin(clock * 14.0)
		draw_arc(p, Rules.RADIUS + 5.2 + dp * 1.6, 0.0, TAU, 24, Color("ffba49", 0.72 * dp), 1.8, true)
	ball_sprite(p, state, stretch, v.angle())
	var ball_exp_blink := not state.is_empty() and power.has(state) and float(power[state]) <= 3.0 and not reduced
	if power.has("blast") or ball.hold > 0 or ball_exp_blink:
		var rim := power_tint("magnet") if ball.hold > 0 else (power_tint("blast") if power.has("blast") else tint)
		var rim_a := (0.35 + 0.65 * absf(sin(clock * 14.0))) if ball_exp_blink else 0.70
		draw_arc(p, Rules.RADIUS + 2.6, .3, TAU - .3, 21, Color(rim, rim_a), 1.3, true)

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
	var span := 1.42 if not stage_hint.is_empty() else .96
	var t := (clock - stage_card) / span
	if t < 0.0 or t > 1.0:
		return
	var alpha := smoothstep(0.0, .14, t) * (1.0 - smoothstep(.74, 1.0, t))
	var special := not stage_special.is_empty()
	var has_hint := not stage_hint.is_empty()
	var centre := Vector2(240, 136 if has_hint else 142)
	var hint_w := font.get_string_size(stage_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 28.0 if has_hint else 0.0
	var width := maxf(136.0 if not special else 172.0, hint_w)
	var height := 76.0 if has_hint else 62.0
	var card := Rect2(centre - Vector2(width * .5, 0), Vector2(width, height))
	if special:
		for i in range(12):
			var q := centre + Vector2(0, height * .5) + Vector2.from_angle(i * TAU / 12.0 + t * 2.0) * (62 + 30 * t)
			sparkle(q, 3.2 * (1.0 - t) + 1.0, Color(GOLD, alpha * .85))
	var panel := _overlay_box("panel_card")
	if panel != null:
		panel.modulate_color = Color(1.0, 1.0, 1.0, alpha)
		draw_style_box(panel, card)
	else:
		slab(card, Color(Color("fff8e9"), .94 * alpha), 12)
	text_at("第 %d 关" % a.stage, centre + Vector2(0, 30), 20, Color(INK, alpha), true, bold_font)
	text_at(stage_name, centre + Vector2(0, 48), 12, Color(Color("c2704a") if special else Color("6f8f4f"), alpha), true, bold_font)
	if has_hint:
		text_at(stage_hint, centre + Vector2(0, 65), 10, Color(INK_SOFT, alpha), true)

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
				var ring_r := 18.0 + t * 116.0
				draw_arc(Vector2(240, 142), ring_r, 0.0, TAU, 36, Color("ffe792", (1.0 - t) * 0.72), 3.0 * (1.0 - t) + 0.8, true)
				draw_arc(Vector2(240, 142), ring_r * 0.72, 0.0, TAU, 32, Color("fffbe0", (1.0 - t) * 0.55), 1.6, true)
				for i in range(8):
					var q := Vector2(240, 142) + Vector2.from_angle(i * TAU / 8.0 + t * 0.6) * (36.0 + 18.0 * t)
					crumbs(q, GOLD if i % 2 == 0 else Color("a8e89e"), Vector2.UP, 4, t, 42)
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
			elif material == "#" and t < .70:
				# Metallic granite anvil sparks: sharp white-silver radial streaks!
				var spark_len := (4.8 + spread * 0.12) * (1.0 - t)
				line(q, q + ray * spark_len, Color("e6f4ff", alpha), 2.1)
				line(q, q + ray * (spark_len * 0.65), Color("ffffff", minf(1.0, alpha * 1.18)), 1.1)
			elif material in ["W", "S"] and t < .75:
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
