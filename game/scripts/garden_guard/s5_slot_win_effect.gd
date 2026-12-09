extends Control
## One cabinet-local presentation clock. Inputs are a snapshot of a committed round.
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Profile = preload("res://scripts/garden_guard/s5_slot_win_profile.gd")
const TypeShader = preload("res://scripts/garden_guard/shaders/slot_win_type.gdshader")
const RewardText = preload("res://scripts/garden_guard/s5_reward_text.gd")
const GOLD = Color("ffd36d")
const COPPER = Color("d6a34c")
const WHITE_GOLD = Color("fff2c7")
const STAR = Color("fff9e9")
const FIRST_LINE = .055
const SWEEP = .10
const REWARD = Vector2(220, 265)
const HIT_FRACTIONS = [0.0, .5, 1.0]
const COIN_UVS = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
static var coin_texture: ImageTexture

var cabinet: Control
var profile: Dictionary
var paths: Array[PackedVector2Array] = []
var events: Array = []
var next_event := 0
var amount := 0
var count_from := 0
var count_to := 0
var changed_at := 0.0
var count_time := .10
var final_counts := PackedInt32Array()
var hit_counts := PackedInt32Array()
var hit_times := PackedFloat32Array()
var cell_rects: Array[Rect2] = []
var star_origins := PackedVector2Array()
var star_velocities := PackedVector2Array()
var star_times := PackedFloat32Array()
var coin_velocities := PackedVector2Array()
var coin_traits := PackedVector4Array()
var time := 0.0
var total := 0.0
var resonance := 0.0
var burst := 0.0
var collection := -1.0
var first_arrival := 0.0
var coins_collected := false
var active := false
var reduced_fx := false
var shake_enabled := true
var full_board := false
var net_positive := false
var reward_label: Label
var title_label: Label
var voices: Array[AudioStreamPlayer] = []
var fanfare: AudioStreamPlayer

func setup(view: Control) -> void:
	cabinet = view
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 2
	size = cabinet.size
	material = cabinet.reel_shell_mask(cabinet.REEL_SHIFT)
	if coin_texture == null:
		coin_texture = make_coin_texture()
	var rail_local := Rect2(cabinet.ReelCabinet.RAIL_INNER.position - cabinet.REEL_SHIFT + Vector2(0.0, -2.5),
		cabinet.ReelCabinet.RAIL_INNER.size)
	reward_label = make_label(rail_local, 18)
	reward_label.add_theme_color_override("font_color", Kit.COIN_LIGHT)
	var win_local := Rect2(cabinet.ReelCabinet.WINDOW.position - cabinet.REEL_SHIFT, cabinet.ReelCabinet.WINDOW.size)
	title_label = make_label(Rect2(win_local.get_center().x - 110.0, win_local.position.y - 18.0, 220.0, 34.0), 20)
	for i in range(3):
		var voice := AudioStreamPlayer.new()
		voice.bus = cabinet.app.audio.ARCADE_BUS
		add_child(voice)
		voices.append(voice)
	fanfare = voices[0]
	for name in ["reel_line_start", "reel_cell_hit", "reel_line_complete", "reel_intersection",
			"reel_coin_burst", "reel_coin_collect", "reel_confirm"]:
		cabinet.sounds.clip(name)
	for level in Profile.LEVELS:
		cabinet.sounds.clip(level.audio)
	for i in range(9):
		var origin: Vector2 = cabinet.REEL_ORIGIN
		var step: Vector2 = cabinet.REEL_STEP
		cell_rects.append(Rect2(origin + Vector2(i % 3, floori(i / 3.0)) * step, cabinet.REEL_TILE_SIZE))
	final_counts.resize(9)
	hit_counts.resize(9)
	hit_times.resize(9)
	visible = false

func make_label(rect: Rect2, points: int) -> Label:
	var label := Label.new()
	add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.pivot_offset = rect.size * .5
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", cabinet.app.ui_theme.default_font)
	label.add_theme_font_size_override("font_size", points + cabinet.font_size_bonus)
	label.add_theme_color_override("font_color", STAR)
	label.add_theme_color_override("font_outline_color", Color("51331d"))
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_shadow_color", Color(0.15, .08, .04, .75))
	label.add_theme_constant_override("shadow_offset_y", 3)
	var ink := ShaderMaterial.new()
	ink.shader = TypeShader
	ink.set_shader_parameter("baseline_height", rect.size.y)
	label.material = ink
	return label

func point_for(cell: int) -> Vector2:
	return cell_rects[cell].get_center()

static func make_coin_texture() -> ImageTexture:
	var image := Image.create_empty(40, 40, false, Image.FORMAT_RGBA8)
	for y in range(40):
		for x in range(40):
			var point := Vector2(x - 19.5, y - 18.0)
			var face := 1.0 - smoothstep(15.2, 16.9, point.length())
			var thickness := 1.0 - smoothstep(16.0, 17.6, (point - Vector2(0, 2.5)).length())
			var rim := smoothstep(10.4, 12.0, point.length())
			var shine := .44 + .48 * (1.0 - smoothstep(-18.0, 11.0, point.x * .62 + point.y))
			var surface := COPPER.lerp(WHITE_GOLD, shine * (1.0 if rim > .5 else .67))
			var stamp := (1.0 - smoothstep(1.0, 2.4, absf(point.x))) * (1.0 - smoothstep(5.2, 6.6, absf(point.y)))
			surface = surface.lerp(Color("ac722a"), stamp * .65)
			var metal := Color("ad7134").lerp(surface, face)
			metal.a = maxf(face, thickness)
			image.set_pixel(x, y, metal)
	return ImageTexture.create_from_image(image)

func play(lines: Array, paid: int, stake: int, light_mode: bool, allow_shake: bool) -> void:
	clear()
	if lines.is_empty():
		return
	profile = Profile.for_lines(lines.size())
	reduced_fx = light_mode
	shake_enabled = allow_shake
	full_board = profile.get("full_board", false)
	net_positive = paid > stake
	amount = paid
	count_to = 0
	count_from = 0
	changed_at = 0.0
	time = 0.0
	total = profile.total
	title_label.text = tr(profile.title) if paid - stake >= int(profile.get("title_min_net", 1)) else ""
	title_label.hide()
	reward_label.text = tr("中奖") + " 0 " + cabinet.currency()
	reward_label.scale = Vector2.ONE
	count_time = minf(.16, profile.interval)
	var random := RandomNumberGenerator.new()
	random.seed = 94321 + lines.size()
	for index in range(lines.size()):
		var path := PackedVector2Array()
		var line: Array = lines[index]
		var start := FIRST_LINE + index * float(profile.interval)
		for step in range(3):
			var cell: int = line[step]
			path.append(point_for(cell))
			final_counts[cell] += 1
			events.append([start + HIT_FRACTIONS[step] * float(profile.extend), index, step, cell])
		paths.append(path)
	events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	resonance = FIRST_LINE + (lines.size() - 1) * float(profile.interval) + float(profile.extend) + SWEEP
	burst = resonance + (.135 if full_board else .025)
	first_arrival = INF
	var stars: int = int(profile.stars) / (2 if reduced_fx else 1)
	for i in range(stars):
		var event: Array = events[i * events.size() / stars]
		star_origins.append(point_for(event[3]))
		star_times.append(event[0])
		star_velocities.append(Vector2.from_angle(random.randf_range(-PI, PI)) * random.randf_range(32, 110))
	var coins: int = int(profile.coins) / (2 if reduced_fx else 1) if paid > 0 else 0
	for i in range(coins):
		coin_velocities.append(Vector2(random.randf_range(-300, 300), random.randf_range(-340, -125)))
		var delay := random.randf_range(0.0, .075) * minf(1.0, flight_end() / .40)
		coin_traits.append(Vector4(random.randf_range(4, 8), random.randf_range(0, TAU),
			random.randf_range(10, 22), delay))
		if i % 4 != 0:
			first_arrival = minf(first_arrival, delay + coin_life(i))
	active = true
	show()
	update_type()
	queue_redraw()

func clear() -> void:
	active = false
	hide()
	paths.clear()
	events.clear()
	next_event = 0
	final_counts.fill(0)
	hit_counts.fill(0)
	hit_times.fill(-1.0)
	star_origins.clear()
	star_velocities.clear()
	star_times.clear()
	coin_velocities.clear()
	coin_traits.clear()
	collection = -1.0
	coins_collected = false
	for voice in voices:
		voice.stop()

func cue(event: String, pitch := 1.0, gain := .45, lead := false) -> void:
	if DisplayServer.get_name() == "headless" or cabinet.app.audio.volume <= 0:
		return
	for voice in voices:
		if (lead and voice == fanfare) or (voice != fanfare and not voice.playing):
			cabinet.app.audio.play_effect(voice, cabinet.sounds.clip(event), pitch, gain)
			return

func advance(delta: float) -> void:
	var old_time := time
	time += delta
	if time >= total:
		clear()
		return
	var accent := ""
	var pitch := 1.0
	while next_event < events.size() and events[next_event][0] <= time:
		var event: Array = events[next_event]
		var line: int = event[1]
		var step: int = event[2]
		var cell: int = event[3]
		hit_counts[cell] += 1
		hit_times[cell] = event[0]
		if step == 2:
			count_from = amount_at(event[0])
			# The paytable awards a single aggregate. Divide the display into beats.
			count_to = roundi(float(amount) * (line + 1) / paths.size())
			changed_at = event[0]
		var name := "reel_intersection" if hit_counts[cell] > 1 else (
			"reel_line_complete" if step == 2 else "reel_line_start" if step == 0 else "reel_cell_hit")
		if accent != "reel_intersection" or name == "reel_intersection":
			accent = name
			pitch = 1.0 + minf(line * .029 + step * .03, .25)
		next_event += 1
	if not accent.is_empty():
		cue(accent, pitch)
	if old_time < resonance and time >= resonance:
		cue(profile.audio if net_positive else "reel_win_small", 1.0, .68, true)
		cue("reel_confirm", 1.0, .32)
	if not coin_traits.is_empty() and old_time < burst and time >= burst:
		cue("reel_coin_burst", 1.0, .40)
	if not coins_collected and time >= burst + first_arrival:
		collection = time
		coins_collected = true
		cue("reel_coin_collect", 1.0, .45)
	update_type()
	queue_redraw()

func flight_end() -> float:
	return minf(.57, (total - burst) * .70)

func coin_life(index: int) -> float:
	return flight_end() * (1.0 + .07 * (index % 3))

func shown_amount() -> int:
	return amount_at(time)

func amount_at(at: float) -> int:
	return roundi(lerpf(count_from, count_to, smoothstep(0.0, count_time, at - changed_at)))

func finish_fade() -> float:
	return 1.0 - smoothstep(total - .20, total, time)

func dim_for(cell: int) -> float:
	if not active or final_counts[cell] > 0:
		return 0.0
	return .25 * smoothstep(0.0, .14, time) * finish_fade()

func rim_for(cell: int) -> float:
	if not active or hit_times[cell] < 0.0:
		return 0.0
	var pulse := 1.0 - smoothstep(.04, .26, time - hit_times[cell])
	var echo := 1.0 - smoothstep(0.0, .19, time - resonance) if time >= resonance else 0.0
	return minf(1.0, .32 + pulse * (.44 + hit_counts[cell] * .07) + echo * .45) * finish_fade()

func symbol_scale(cell: int) -> float:
	if not active or hit_times[cell] < 0.0:
		return 1.0
	var age := time - hit_times[cell]
	var maximum: float = 1.0 + (float(profile.scale) - 1.0) * minf(1.0, .73 + hit_counts[cell] * .14)
	if reduced_fx:
		maximum = lerpf(1.0, maximum, .52)
	var size_scale := lerpf(.984, 1.0, smoothstep(.21, .28, age))
	if age < .032:
		size_scale = lerpf(1.0, .965, smoothstep(0.0, .032, age))
	elif age < .105:
		size_scale = lerpf(.965, maximum, ease(clampf((age - .032) / .073, 0, 1), .45))
	elif age < .21:
		size_scale = lerpf(maximum, .984, smoothstep(.105, .21, age))
	var bounce := .045 * sin(PI * smoothstep(0.0, .19, time - resonance)) if time >= resonance else 0.0
	return minf(maximum, size_scale + bounce * (0.5 if reduced_fx else 1.0))

func shake_offset() -> Vector2:
	if not active or not shake_enabled or time < resonance:
		return Vector2.ZERO
	var age := time - resonance
	var decay := 1.0 - smoothstep(0.0, .16, age)
	return Vector2(sin(age * 105.0), sin(age * 78.0) * .38) * float(profile.shake) * decay * (.55 if reduced_fx else 1.0)

func wallet_pulse() -> float:
	if not active or collection < 0.0:
		return 0.0
	return sin(PI * clampf((time - collection) / .15, 0, 1)) * (.5 if reduced_fx else 1.0)

func update_type() -> void:
	var confirmation := sin(PI * clampf((time - resonance) / .21, 0, 1))
	var opening := sin(PI * clampf((time - FIRST_LINE) / .18, 0, 1))
	var motion_scale := .55 if reduced_fx else 1.0
	reward_label.text = "获得 %s 金币" % RewardText.CoinFormat.format(shown_amount())
	reward_label.scale = Vector2.ONE * (1.0 + (opening * .07 + confirmation * .12) * motion_scale)
	var scan := (time - burst) / .32
	reward_label.material.set_shader_parameter("gleam", lerpf(200.0, 420.0, scan)
		if profile.rays > 0 and scan >= 0.0 and scan <= 1.0 else -100.0)
	if not title_label.text.is_empty() and time >= burst:
		var entrance := clampf((time - burst) / .16, 0.0, 1.0)
		var pop: float = Tween.interpolate_value(.82, .18, entrance, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT)
		title_label.scale = Vector2.ONE * lerpf(1.0, pop, motion_scale)
		title_label.modulate.a = smoothstep(0.0, .08, time - burst) * finish_fade()
		title_label.material.set_shader_parameter("gleam", lerpf(35.0, 190.0, scan) if scan <= 1.0 else -100.0)
		title_label.show()

static func point_on(path: PackedVector2Array, progress: float) -> Vector2:
	return path[0].lerp(path[1], progress * 2) if progress <= .5 else path[1].lerp(path[2], progress * 2 - 1)

func stroke(target: Control, path: PackedVector2Array, from: float, to: float, color: Color, width: float) -> void:
	var head := point_on(path, to)
	var tail := point_on(path, from)
	if from < .5 and to > .5:
		target.draw_polyline(PackedVector2Array([tail, path[1], head]), color, width, true)
		target.draw_circle(path[1], width * .48, color, true, -1, true)
	else:
		target.draw_line(tail, head, color, width, true)

func draw_paths(target: Control) -> void:
	var echo := 1.0 - smoothstep(0.0, .30, time - resonance) if time >= resonance else 0.0
	for index in range(paths.size()):
		var age := time - FIRST_LINE - index * float(profile.interval)
		if age <= 0.0:
			break
		var path := paths[index]
		var extend: float = profile.extend
		var front := minf(1.0, age / extend)
		var power := float(profile.light) * finish_fade() * (
			.88 - .41 * smoothstep(extend + SWEEP, extend + SWEEP + .24, age) + echo * .52)
		if reduced_fx:
			power *= .72
		stroke(target, path, 0.0, front, Color(GOLD, power * .18), 10.0 + 2 * echo)
		stroke(target, path, 0.0, front, Color(Color("b78438"), power * .87), 5.0)
		stroke(target, path, 0.0, front, Color(WHITE_GOLD, minf(1.0, power * 1.3)), 2.0)
		var scan := age / extend if age < extend else (age - extend) / SWEEP
		if scan < 1.0:
			var head := point_on(path, scan)
			for trail in range(1, 5):
				var end := maxf(0.0, scan - (trail - 1) * .045)
				var start := maxf(0.0, end - .045)
				if end > start:
					stroke(target, path, start, end, Color(STAR, .68 - trail * .13), 4.5 - trail * .55)
			target.draw_circle(head, 3.0, Color(STAR, .86), true, -1, true)
			if not reduced_fx:
				for spark in range(1, 4):
					var tail := point_on(path, maxf(0.0, scan - spark * .038))
					target.draw_circle(tail + Vector2(0, sin(scan * 15.0 + spark) * (2 + spark)), 1.2,
						Color(STAR, .55 - spark * .12), true, -1, true)

func draw_hits(target: Control) -> void:
	for cell in range(9):
		if hit_counts[cell] == 0:
			continue
		var age := time - hit_times[cell]
		var hit := hit_counts[cell]
		var rect := cell_rects[cell]
		if age < .16:
			var flash := 1.0 - smoothstep(0.0, .16, age)
			target.draw_rect(rect.grow(-4), Color(GOLD, flash * .085))
			var y := rect.position.y + 8 + age / .16 * (rect.size.y - 16)
			target.draw_line(Vector2(rect.position.x + 7, y), Vector2(rect.end.x - 7, y),
				Color(WHITE_GOLD, flash * .34), 2.0, true)
			draw_star(target, point_for(cell), 3.0 + 1.7 * hit, flash)
		if hit >= 2:
			draw_rings(target, point_for(cell), age, mini(hit - 1, 1 if reduced_fx else 3), 25.0)
			draw_rings(target, point_for(cell), time - resonance, mini(hit - 1, 1 if reduced_fx else 2), 33.0)
			if age < .20 and not reduced_fx:
				for i in range(hit + 1):
					var direction := Vector2.from_angle(TAU * i / (hit + 1) + cell)
					draw_star(target, point_for(cell) + direction * (6.0 + age * 140.0), 2.4, 1.0 - age / .20)
		if hit >= 4 and age < .19 and not reduced_fx:
			draw_rays(target, point_for(cell), 8, 7, 30, (1.0 - age / .19) * .32)
	for i in range(star_times.size()):
		var age := time - star_times[i]
		if age >= 0.0 and age < .27:
			draw_star(target, star_origins[i] + star_velocities[i] * age, 1.7 + i % 3, 1.0 - age / .27)

func draw_rings(target: Control, center: Vector2, age: float, layers: int, radius: float) -> void:
	for layer in range(layers):
		var p := (age - layer * .038) / .25
		if p >= 0.0 and p < 1.0:
			target.draw_arc(center, lerpf(7.0, radius, p), 0, TAU, 24,
				Color(WHITE_GOLD if layer == 0 else GOLD, (1.0 - p) * .78), 1.8, true)

func draw_star(target: Control, point: Vector2, radius: float, alpha: float) -> void:
	target.draw_line(point - Vector2(radius, 0), point + Vector2(radius, 0), Color(STAR, alpha), 1.3, true)
	target.draw_line(point - Vector2(0, radius), point + Vector2(0, radius), Color(STAR, alpha), 1.3, true)

func draw_rays(target: Control, center: Vector2, count: int, inner: float, outer: float, alpha: float, aspect := 1.0) -> void:
	for i in range(count):
		var angle := TAU * i / count - time * .3
		var axis := Vector2.from_angle(angle)
		var spread := axis.orthogonal() * 4.3
		var stretch := Vector2(1.0, aspect)
		var tip := center + axis * stretch * (outer - 8.0 * (i % 3))
		target.draw_polygon(PackedVector2Array([center + (axis * inner + spread) * stretch,
			tip, center + (axis * inner - spread) * stretch]),
			PackedColorArray([Color(GOLD, alpha), Color(GOLD, 0), Color(GOLD, alpha)]))

func board_center() -> Vector2:
	return cabinet.ReelCabinet.GLASS.get_center() - position

func draw_cabinet() -> void:
	var age := time - resonance
	if profile.bulbs == 0 or age < 0.0:
		return
	var fade := finish_fade()
	var frame := Rect2(cabinet.ReelCabinet.WINDOW.position - position, cabinet.ReelCabinet.WINDOW.size).grow(-7.0)
	var c := 8.0
	var perimeter := PackedVector2Array([
		Vector2(frame.position.x + c, frame.position.y), Vector2(frame.end.x - c, frame.position.y),
		Vector2(frame.end.x, frame.position.y + c), Vector2(frame.end.x, frame.end.y - c),
		Vector2(frame.end.x - c, frame.end.y), Vector2(frame.position.x + c, frame.end.y),
		Vector2(frame.position.x, frame.end.y - c), Vector2(frame.position.x, frame.position.y + c),
		Vector2(frame.position.x + c, frame.position.y)])
	var bulbs: int = int(profile.bulbs) / (2 if reduced_fx else 1)
	for i in range(bulbs):
		var fraction := float(i) / bulbs
		var point := perimeter_point(perimeter, fraction)
		var chase := pow(.5 + .5 * cos(TAU * (fraction * (3 if full_board else 2) - age * 1.45)), 4)
		var alpha := (.14 + chase * .75) * fade * (.62 if reduced_fx else 1.0)
		draw_circle(point, 4.5, Color(GOLD, alpha * .28), true, -1, true)
		draw_circle(point, 1.9, Color(WHITE_GOLD, alpha), true, -1, true)
	var warmth := sin(PI * clampf(age / .57, 0, 1)) * fade
	draw_arc(cabinet.ReelCabinet.BASE - position, 44.0, 0, TAU, 48, Color(GOLD, warmth * .65), 3.0, true)
	var rail := reward_label.get_rect()
	draw_line(Vector2(rail.position.x + 8, rail.end.y), Vector2(rail.end.x - 8, rail.end.y),
		Color(GOLD, warmth * .34), 1.5, true)
	if time >= burst:
		draw_rays(self, board_center(), profile.rays / (2 if reduced_fx else 1), 97.0, 204.0,
			(1.0 - smoothstep(.05, .60, time - burst)) * .65 * fade, .17)
	if title_label.visible:
		var at := title_label.get_rect().get_center()
		draw_star(self, at + Vector2(-76, 0), 5.0, title_label.modulate.a)
		draw_star(self, at + Vector2(76, 0), 5.0, title_label.modulate.a)

static func perimeter_point(points: PackedVector2Array, progress: float) -> Vector2:
	var total := 0.0
	for i in range(points.size() - 1):
		total += points[i].distance_to(points[i + 1])
	var distance := progress * total
	for i in range(points.size() - 1):
		var length := points[i].distance_to(points[i + 1])
		if distance <= length:
			return points[i].lerp(points[i + 1], distance / length)
		distance -= length
	return points[-1]

func draw_coins() -> void:
	var age := time - burst
	if age < 0.0:
		return
	var origin := board_center()
	var shell_local := Rect2(cabinet.ReelCabinet.SHELL.grow(-8.0).position - position,
		cabinet.ReelCabinet.SHELL.grow(-8.0).size)
	var destination: Vector2 = cabinet.counter.get_rect().get_center() - position
	for i in range(coin_traits.size()):
		var traits := coin_traits[i]
		var local_time := age - traits.w
		var life := coin_life(i)
		if local_time < 0.0 or local_time >= life:
			continue
		var t := local_time / life
		var velocity := coin_velocities[i]
		var point := origin + velocity * local_time + Vector2(0, 420.0 * local_time * local_time)
		if i % 4 != 0:
			var pull := pow(clampf((t - .30) / .70, 0, 1), 2.3)
			point = point.lerp(destination, pull) + Vector2(36.0 * sin(traits.y), -37.0) * sin(PI * pull)
		if not shell_local.has_point(point):
			continue
		var spin := cos(traits.y + local_time * traits.z)
		var alpha := (1.0 - smoothstep(.83, 1.0, t)) * .95
		var horizontal := maxf(.18, absf(spin)) * signf(spin) if not is_zero_approx(spin) else .18
		var axis := Vector2.from_angle(.44 * sin(traits.y + local_time * 6.0)) * (traits.x + .9)
		var right := axis * horizontal
		var down := axis.orthogonal()
		var shine := lerpf(.76, 1.0, absf(horizontal))
		draw_colored_polygon(PackedVector2Array([point - right - down, point + right - down,
			point + right + down, point - right + down]), Color(1.0, shine, shine, alpha), COIN_UVS, coin_texture)
	var pulse := wallet_pulse()
	if pulse > 0.0:
		draw_rings(self, destination, time - collection, 1, 29.0)
		draw_star(self, destination + Vector2(28, 0), 7.0, pulse)

func draw_reel_light(target: Control) -> void:
	if not active:
		return
	target.draw_set_transform(shake_offset())
	draw_paths(target)
	draw_hits(target)
	var age := time - resonance
	var fade := finish_fade()
	if age >= 0.0:
		if full_board:
			var wave := clampf(age / .48, 0, 1)
			var glass_local := Rect2(cabinet.ReelCabinet.GLASS.position - cabinet.REEL_SHIFT,
				cabinet.ReelCabinet.GLASS.size)
			for layer in range(2 if reduced_fx else 3):
				var radius := lerpf(35.0, 245.0 - 21.0 * layer, ease(wave, .53))
				target.draw_arc(glass_local.get_center(), radius, 0, TAU, 48,
					Color(GOLD, (1.0 - wave) * (.52 - layer * .12)), 2.3, true)
			if wave < 1.0:
				target.draw_rect(glass_local, Color(GOLD, sin(PI * wave) * .10))
	target.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not active:
		return
	draw_set_transform(shake_offset())
	draw_cabinet()
	draw_set_transform(Vector2.ZERO)
	draw_coins()
