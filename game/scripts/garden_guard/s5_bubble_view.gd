extends Control
## Presentation for the garden bubble shooter. The activity owns every rule;
## this view only plays back numbered events with a shared bubble material.

const Rules = preload("res://scripts/garden_guard/s5_bubble_rules.gd")
const Grid = Rules.Grid
const Glass = preload("res://scripts/garden_guard/shaders/s5_bubble_glass.gdshader")
const Special = preload("res://scripts/garden_guard/shaders/s5_bubble_special.gdshader")
const FIELD := Rect2(38, 53, 404, 250)
const NEXT := Vector2(365, 328)
const NEXT_HIT := Rect2(338, 308, 94, 39)
const INK := Color("33443a")
const MUTED := Color("5f7059")
const GOLD := Color("f7c359")
const COLORS := [Color("f56c76"), Color("83d16a"), Color("55bcf2"),
	Color("b28af2"), Color("f7ce5b"), Color("f0863f")]
const BOMB_BODY := Color("4a525e")
const RAINBOW_BODY := Color("f4eee2")
const LOW_PARTICLES := 36
const FULL_PARTICLES := 112
const FX_LIMIT := 96
const COIN_LIMIT := 8

var font: Font
var activity: Dictionary
var reduced := false
var symbols := false
var light_fx := false
var route := {}
var last_aim := Vector2.INF
var revision := -1
var seen := 0
var shown_reward := 2.0
var reward_target := 2
var reward_start := 2
var reward_anim := 1.0
var reward_bump := 0
var coin_origin := Vector2.INF
var coin_pulse := 0.0
var coin_flight := 0.0
var coin_delta := 0
var recoil := 0.0
var swap_time := 0.0
var reload_time := 0.0
var shake := 0.0
var banner := ""
var banner_time := 0.0
var notice_kind := ""
var impact := Vector2.INF
var impact_time := 0.0
var impact_start := Vector2.INF
var last_second := -1
var last_modes := -1
var last_preview := false
var effects: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var effect_index := 0
var particle_index := 0
var coin_index := 0
var drop_pitch := 0
var audio_ref: Node
var backdrop := Node2D.new()
var moving_layer := Node2D.new()
var glass_layer := Node2D.new()
var bomb_layer: Node2D
var rainbow_layer: Node2D
var gold_layer: Node2D
var foreground := Node2D.new()
var white: ImageTexture
var panels := {}

func configure(a: Dictionary, face: Font, reward: int) -> void:
	activity = a
	font = face
	seen = a.event_seq
	reward_target = reward
	reward_start = reward
	shown_reward = reward

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.draw.connect(draw_cabinet)
	add_child(moving_layer)
	moving_layer.draw.connect(draw_aim_and_launcher)
	add_child(glass_layer)
	glass_layer.material = bubble_material(Glass)
	bomb_layer = special_layer(0)
	rainbow_layer = special_layer(1)
	gold_layer = special_layer(2)
	var tex := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	tex.fill(Color.WHITE)
	white = ImageTexture.create_from_image(tex)
	glass_layer.draw.connect(draw_bubbles.bind(glass_layer, -1))
	bomb_layer.draw.connect(draw_bubbles.bind(bomb_layer, Rules.BOMB))
	rainbow_layer.draw.connect(draw_bubbles.bind(rainbow_layer, Rules.RAINBOW))
	gold_layer.draw.connect(draw_bubbles.bind(gold_layer, Rules.GOLD))
	add_child(foreground)
	foreground.draw.connect(draw_foreground)
	for i in range(FX_LIMIT):
		effects.append({"kind": "", "age": 0.0, "life": 0.0, "at": Vector2.ZERO, "delay": 0.0,
			"color": 0, "value": 0, "tier": 0, "text": "", "gold": false, "variant": 0.0, "fired": false})
	for i in range(FULL_PARTICLES):
		particles.append({"kind": 0, "age": 0.0, "life": 0.0, "at": Vector2.ZERO,
			"velocity": Vector2.ZERO, "spin": 0.0, "size": 0.0, "tint": Color.WHITE})
	for i in range(COIN_LIMIT):
		coins.append({"age": 0.0, "life": 0.0, "delay": 0.0, "from": Vector2.ZERO})

func bubble_material(source: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = source
	return material

func special_layer(kind: int) -> Node2D:
	var node := Node2D.new()
	var material := bubble_material(Special)
	material.set_shader_parameter("kind", kind)
	node.material = material
	add_child(node)
	return node

func tint(color: int) -> Color:
	match color:
		Rules.BOMB: return BOMB_BODY
		Rules.RAINBOW: return RAINBOW_BODY
		Rules.GOLD: return Color("f8c34c")
	if color >= 0 and color < COLORS.size():
		return COLORS[color]
	return COLORS[0]

func aim_shade(color: int) -> Color:
	match color:
		Rules.BOMB: return Color("76808d")
		Rules.RAINBOW: return Color("c76ba0")
		Rules.GOLD: return GOLD
	return tint(color)

func panel(canvas: CanvasItem, rect: Rect2, fill: Color, border: Color, radius: int, depth: int = 0) -> void:
	var key := "%s|%s|%d|%d" % [fill.to_html(), border.to_html(), radius, depth]
	var style: StyleBoxFlat = panels.get(key)
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(1)
		style.set_corner_radius_all(radius)
		if depth > 0:
			style.shadow_color = Color("3a342b38")
			style.shadow_size = depth
			style.shadow_offset = Vector2(0, depth * 0.5)
		panels[key] = style
	canvas.draw_style_box(style, rect)

func copy(canvas: CanvasItem, message: String, at: Vector2, px: int, color: Color, center: bool = false) -> void:
	var text_x := at.x - (font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * .5 if center else 0.0)
	canvas.draw_string(font, Vector2(text_x, at.y), message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func ellipse(canvas: CanvasItem, center: Vector2, rx: float, ry: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(20):
		var angle := TAU * i / 20.0
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	canvas.draw_colored_polygon(points, color)

func draw_cabinet() -> void:
	# Paper card and wooden cabinet, deliberately calmer than the play field.
	panel(backdrop, Rect2(2, 2, 476, 396), Color("f7efdb"), Color("bb9265"), 17, 2)
	panel(backdrop, Rect2(32, 49, 416, 300), Color("ab8355"), Color("7f5f3d"), 15, 3)
	panel(backdrop, Rect2(35, 50, 410, 295), Color("f0d5a6"), Color("ffeeaf"), 12)
	panel(backdrop, Rect2(41, 55, 398, 251), Color("eaeddf"), Color("7f8d63"), 9)
	backdrop.draw_rect(Rect2(42, 56, 396, 249), Color("e6e9d8"))
	# Three quiet rule lines instead of a full grid.
	for i in range(3):
		var y := 92.0 + i * 62.0
		backdrop.draw_line(Vector2(46, y), Vector2(434, y), Color("dfe4d0"), 1)
	# Inner shadow that seats the field inside the frame.
	for i in range(4):
		var shade := Color("6d7a55", .16 - i * .035)
		backdrop.draw_line(Vector2(44, 57 + i), Vector2(436, 57 + i), shade, 1)
		backdrop.draw_line(Vector2(44, 303 - i), Vector2(436, 303 - i), shade, 1)
	for i in range(3):
		var shade := Color("6d7a55", .13 - i * .04)
		backdrop.draw_line(Vector2(43 + i, 59), Vector2(43 + i, 301), shade, 1)
		backdrop.draw_line(Vector2(437 - i, 59), Vector2(437 - i, 301), shade, 1)
	# Wood grain on the frame rails.
	for i in range(5):
		var y := 75.0 + 45 * i
		backdrop.draw_line(Vector2(37, y), Vector2(38, y + 23), Color("c09565"), 1, true)
		backdrop.draw_line(Vector2(442, y + 12), Vector2(443, y + 32), Color("c09565"), 1, true)
	for x in [16.0, 464.0]:
		var sign_x := 1.0 if x < 100 else -1.0
		var vine := PackedVector2Array()
		for i in range(12):
			vine.append(Vector2(x + sin(i * .55) * 5.0, 232 + i * 9))
		backdrop.draw_polyline(vine, Color("96a173"), 1.5, true)
		for i in range(5):
			var p := vine[i * 2 + 1]
			var side := sign_x * (1 if i % 2 == 0 else -1)
			backdrop.draw_colored_polygon(PackedVector2Array([p, p + Vector2(6 * side, -10),
				p + Vector2(11 * side, -12), p + Vector2(8 * side, -4)]), Color("aabf8d"))

func draw_coin(canvas: CanvasItem, at: Vector2, radius: float, opacity: float = 1.0, tilt: float = 1.0) -> void:
	canvas.draw_circle(at + Vector2(0, radius * .12), radius, Color("9a621d", opacity), true, -1, true)
	canvas.draw_circle(at, radius * .96, Color("dca63c", opacity), true, -1, true)
	canvas.draw_circle(at - Vector2(0, radius * .09), radius * .80, Color(GOLD, opacity), true, -1, true)
	canvas.draw_arc(at - Vector2(0, radius * .09), radius * .60, PI * .95, PI * 1.95, 12,
		Color("ffeead", opacity * .9), maxf(1.0, radius * .14), true)
	canvas.draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -radius * .44),
		at + Vector2(radius * .32, 0),
		at + Vector2(0, radius * .44),
		at + Vector2(-radius * .32, 0)]), Color("9c6021", opacity))
	canvas.draw_circle(at - Vector2(radius * .30, radius * .34), maxf(1.0, radius * .14),
		Color("fff4c8", opacity * .85), true, -1, true)

func press_offset() -> float:
	return -Grid.ROW_HEIGHT * clampf(float(activity.bubble.press) / Rules.PRESS_TIME, 0.0, 1.0) \
		if activity.bubble.press <= Rules.PRESS_TIME and not reduced else 0.0

func frame(a: Dictionary, dt: float, quiet_motion: bool, quote: int, audio: Node) -> void:
	reduced = quiet_motion
	audio_ref = audio
	var step := 0.0 if a.paused else dt
	var second := ceili(a.duration - a.elapsed)
	var modes := int(symbols) + 2 * int(light_fx) + 4 * int(reduced) + 8 * int(a.paused)
	var has_preview := Rules.can_play(a)
	var needs_redraw: bool = second != last_second or modes != last_modes or has_preview != last_preview \
		or not a.shot.is_empty() or a.bubble.press > 0.0 or reward_anim < 1.0 or banner_time > 0.0 \
		or recoil > 0.0 or swap_time > 0.0 or reload_time > 0.0 or shake > 0.0 or impact_time > 0.0 \
		or coin_pulse > 0.0 or coin_flight > 0.0
	last_second = second
	last_modes = modes
	last_preview = has_preview
	for effect in effects:
		if effect.life <= 0.0:
			continue
		needs_redraw = true
		var previous: float = effect.age
		effect.age += step
		if effect.kind == "pop" and not effect.fired and effect.age - effect.delay >= .10:
			effect.fired = true
			burst(effect)
		if effect.kind == "drop" and previous < effect.life and effect.age >= effect.life:
			drop_lands(effect, audio)
		if effect.age >= effect.life:
			effect.life = 0.0
	for particle in particles:
		if particle.life > 0.0:
			needs_redraw = true
			particle.age += step
			if particle.age >= particle.life:
				particle.life = 0.0
	for coin in coins:
		if coin.life > 0.0:
			needs_redraw = true
			coin.age += step
			if coin.age >= coin.life:
				coin.life = 0.0
	if not a.paused:
		for event in a.events:
			if event.seq > seen:
				needs_redraw = true
				seen = event.seq
				receive(event, audio)
	if quote != reward_target:
		needs_redraw = true
		var gained := quote - reward_target
		reward_start = roundi(shown_reward)
		reward_bump = gained
		reward_target = quote
		reward_anim = 0.0
		if gained > 0:
			award_coins(gained)
	reward_anim = minf(1.0, reward_anim + step / .52)
	shown_reward = float(reward_target) if reduced else lerpf(reward_start, reward_target, smoothstep(.30, 1.0, reward_anim))
	recoil = maxf(0.0, recoil - step)
	swap_time = maxf(0.0, swap_time - step)
	reload_time = maxf(0.0, reload_time - step)
	shake = maxf(0.0, shake - step)
	banner_time = maxf(0.0, banner_time - step)
	impact_time = maxf(0.0, impact_time - step)
	coin_pulse = maxf(0.0, coin_pulse - step)
	coin_flight = maxf(0.0, coin_flight - step)
	var aim := Vector2(a.aim[0], a.aim[1])
	if aim != last_aim or a.bubble.revision != revision:
		needs_redraw = true
		if has_preview:
			route = Rules.preview(a)
			last_aim = aim
			revision = a.bubble.revision
	if needs_redraw:
		glass_layer.queue_redraw()
		bomb_layer.queue_redraw()
		rainbow_layer.queue_redraw()
		gold_layer.queue_redraw()
		foreground.queue_redraw()
		moving_layer.queue_redraw()

func award_coins(amount: int) -> void:
	coin_delta = amount
	coin_pulse = .52
	coin_flight = .72
	var origin := coin_origin if coin_origin.is_finite() else Vector2(240, 210)
	var count := mini(COIN_LIMIT, 3 + amount)
	for i in range(count):
		var coin := coins[coin_index % COIN_LIMIT]
		coin_index += 1
		coin.age = 0.0
		coin.delay = i * .045
		coin.life = .54 + coin.delay
		coin.from = origin
	if audio_ref != null:
		audio_ref.cue("coin", amount)

func draw_aim_and_launcher() -> void:
	launcher(moving_layer)
	aim_marks(moving_layer)

func aim_marks(canvas: CanvasItem) -> void:
	if not Rules.can_play(activity) or route.is_empty():
		return
	var points: PackedVector2Array = route.points
	var spacing := 10.5
	var path_length := 0.0
	for i in range(1, points.size()):
		path_length += points[i - 1].distance_to(points[i])
	if path_length <= 0.0:
		return
	var traveled := 0.0
	var offset := 26.0
	var shade := aim_shade(activity.color)
	for i in range(1, points.size()):
		var span := points[i - 1].distance_to(points[i])
		while offset < span:
			var fade := 1.0 - (traveled + offset) / path_length
			var p := points[i - 1].lerp(points[i], offset / span)
			# Dark seat under a bright core: readable on wood, jelly and grass.
			canvas.draw_circle(p, 1.7 + fade * 1.5, Color(shade.darkened(.72), .13 + fade * .17), true, -1, true)
			canvas.draw_circle(p, 1.5 + fade * 1.4, Color(shade.lightened(.12), .68 + fade * .32), true, -1, true)
			offset += spacing
		offset -= span
		traveled += span
	# Bounce contacts get a clear break so the ricochet reads instantly.
	for i in range(1, points.size() - 1):
		var p := points[i]
		canvas.draw_circle(p, 4.2, Color(shade.darkened(.5), .30), true, -1, true)
		canvas.draw_arc(p, 4.2, 0.0, TAU, 12, Color(shade.lightened(.55), .95), 1.4, true)
	if route.cell == Grid.INVALID:
		var p := points[-1]
		canvas.draw_line(p - Vector2(4, 4), p + Vector2(4, 4), Color("a35a4a"), 2, true)
		canvas.draw_line(p - Vector2(4, -4), p + Vector2(4, -4), Color("a35a4a"), 2, true)

func launcher(canvas: CanvasItem) -> void:
	var direction := Grid.direction(Vector2(activity.aim[0], activity.aim[1]))
	if not activity.shot.is_empty():
		var target: Array = activity.shot.points[1]
		direction = (Vector2(target[0], target[1]) - Grid.ORIGIN).normalized()
	var force := 0.0 if reduced else sin(PI * recoil / .24) * 6.0
	var pivot := Grid.ORIGIN - direction * force
	# Carriage: a weighted wooden block with a brass seat and two screws.
	ellipse(canvas, Vector2(240, 356), 44, 6, Color("6c5334", .16))
	panel(canvas, Rect2(203, 334, 74, 21), Color("8b6135"), Color("5d3d1e"), 8, 2)
	panel(canvas, Rect2(207, 331, 66, 17), Color("cd9d63"), Color("956a3c"), 6)
	canvas.draw_line(Vector2(212, 334), Vector2(268, 334), Color("ecc79a", .85), 1, true)
	canvas.draw_line(Vector2(212, 345), Vector2(268, 345), Color("704a25", .5), 1, true)
	for x in [214.0, 266.0]:
		canvas.draw_circle(Vector2(x, 341), 2.6, Color("6d4a26"), true, -1, true)
		canvas.draw_circle(Vector2(x, 340.6), 1.5, Color("e7c085"), true, -1, true)
	canvas.draw_set_transform(pivot, direction.angle() + PI * .5)
	# Neck below the muzzle; the ball hides its top edge completely.
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-10.5, 7), Vector2(10.5, 7),
		Vector2(8.5, 22), Vector2(-8.5, 22)]), Color("6b451f"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-8.6, 8.5), Vector2(8.6, 8.5),
		Vector2(6.8, 21), Vector2(-6.8, 21)]), Color("b07c3d"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-8.6, 8.5), Vector2(-3.4, 8.5),
		Vector2(-2.8, 21), Vector2(-6.8, 21)]), Color("c89856"))
	canvas.draw_line(Vector2(1.2, 10), Vector2(.8, 20), Color("8b5f2e", .55), 1.0, true)
	# Brass muzzle ring: the ball seats into it, leaving a clear crescent.
	ellipse(canvas, Vector2(0, 6.4), 17.6, 7.0, Color("5f4020"))
	ellipse(canvas, Vector2(0, 5.6), 16.8, 6.3, Color("b6892f"))
	ellipse(canvas, Vector2(0, 5.2), 16.0, 5.7, Color("e6bd6a"))
	ellipse(canvas, Vector2(0, 5.4), 14.4, 4.6, Color("f6dc9d"))
	ellipse(canvas, Vector2(0, 5.8), 11.4, 3.4, Color("3d2c1a"))
	canvas.draw_set_transform(Vector2.ZERO)
	panel(canvas, NEXT_HIT, Color("e6c795"), Color("b18650"), 12)

func family_of(color: int) -> int:
	return color if color >= Rules.BOMB else -1

func draw_ball_to(layer: Node2D, at: Vector2, color: int, radius: float, opacity: float = 1.0,
		stretch: float = 1.0, rotation: float = 0.0) -> void:
	layer.draw_set_transform(at, rotation, Vector2(1.0 / sqrt(maxf(.45, stretch)), stretch))
	layer.draw_texture_rect(white, Rect2(Vector2(-radius, -radius), Vector2.ONE * radius * 2.0),
		false, Color(tint(color), opacity))
	layer.draw_set_transform(Vector2.ZERO)

func board_shift() -> Vector2:
	return Vector2.ZERO if reduced else Vector2(sin(shake * 143.0) * minf(2.2, shake * 11), 0)

func piece_position(item: Dictionary) -> Vector2:
	var center := Grid.position(Vector2i(item.col, item.row), activity.bubble.parity)
	if not reduced and center.is_equal_approx(impact):
		center = center.lerp(impact_start, smoothstep(.06, .12, impact_time))
	var travel := press_offset()
	return center + board_shift() + Vector2(0, maxf(travel, -12.0) if item.row == 0 else travel)

func ammo_positions() -> Array[Vector2]:
	if swap_time > 0.0 and not reduced:
		var blend := smoothstep(0.0, .21, swap_time)
		# Both bubbles hop over the shelf; never dip into the wooden rail.
		return [Grid.ORIGIN.lerp(NEXT, blend) - Vector2(0, sin(PI * blend) * 13.0),
			NEXT.lerp(Grid.ORIGIN, blend) - Vector2(0, sin(PI * blend) * 6.0)]
	var roll := smoothstep(0.0, .24, reload_time) if not reduced else 0.0
	return [Grid.ORIGIN.lerp(NEXT, roll) - Vector2(0, sin(PI * roll) * 15), NEXT]

func draw_bubbles(layer: Node2D, family: int) -> void:
	if activity.is_empty():
		return
	# One shared material per family; every bubble is a single tinted quad.
	for item in activity.grid:
		if family_of(item.color) != family:
			continue
		var center := Grid.position(Vector2i(item.col, item.row), activity.bubble.parity)
		var stretch := 1.0 - .10 * impact_time / .12 if not reduced and center.is_equal_approx(impact) else 1.0
		var opacity := 1.0 + press_offset() / Grid.ROW_HEIGHT if item.row == 0 else 1.0
		draw_ball_to(layer, piece_position(item), item.color, Grid.RADIUS, opacity, stretch)
	var ammo := ammo_positions()
	if family_of(activity.next) == family:
		draw_ball_to(layer, ammo[1], activity.next, 12.5)
	if activity.shot.is_empty():
		if family_of(activity.color) == family:
			draw_ball_to(layer, ammo[0], activity.color, 14.0)
	else:
		var s: Dictionary = activity.shot
		if family_of(s.color) == family:
			var compression: float = 1.0 - .24 * (1.0 - s.windup / Rules.WINDUP) \
				if s.windup > 0.0 and not reduced else 1.0
			draw_ball_to(layer, Vector2(s.x, s.y), s.color, 15.0, 1.0, compression)
	for effect in effects:
		if effect.life <= 0.0 or family_of(effect.color) != family:
			continue
		match effect.kind:
			"pop": draw_pop_body(layer, effect)
			"drop":
				var pos := drop_position(effect)
				var spin: float = effect.age * effect.variant * .06 if not reduced else 0.0
				# Fade into the field sill instead of spilling over the HUD.
				var sill := 1.0 - smoothstep(280.0, 300.0, pos.y)
				if sill <= 0.02:
					continue
				if not reduced and effect.age - effect.delay > .06:
					# Two faint ghosts sell the fall without a blur pass.
					for i in range(1, 3):
						draw_ball_to(layer, pos - Vector2(effect.variant * .02, i * 8.0), effect.color,
							Grid.RADIUS * (.94 - i * .10), .18 * sill / i)
				draw_ball_to(layer, pos, effect.color, Grid.RADIUS * .92, .95 * sill, .94, spin)

func draw_pop_body(layer: Node2D, effect: Dictionary) -> void:
	var t: float = effect.age - effect.delay
	if t < 0.0 or t >= .165:
		return
	var scale := 1.0
	var squash := 1.0
	if t < .05:
		var k := t / .05
		scale = 1.0 - .05 * k
		squash = 1.0 + .09 * k
	elif t < .11:
		var k := (t - .05) / .06
		scale = lerpf(.95, 1.18, ease(k, .45))
		squash = lerpf(1.09, .93, k)
	else:
		var k := (t - .11) / .055
		scale = lerpf(1.18, 1.28, k)
		squash = lerpf(.93, 1.0, k)
	var alpha := 1.0 - smoothstep(.105, .165, t)
	if alpha <= 0.0:
		return
	draw_ball_to(layer, effect.at + board_shift(), effect.color, Grid.RADIUS * scale, alpha, squash)

func take_effect(kind: String, at: Vector2, color: int, lifetime: float, value: int = 0) -> Dictionary:
	var effect := effects[effect_index]
	effect_index = (effect_index + 1) % effects.size()
	effect.kind = kind
	effect.at = at
	effect.color = color
	effect.life = lifetime
	effect.age = 0.0
	effect.delay = 0.0
	effect.value = value
	effect.gold = false
	effect.variant = 0.0
	effect.fired = false
	effect.text = ""
	effect.tier = 0
	return effect

func tier(size_of_clear: int) -> int:
	if size_of_clear >= 20: return 4
	if size_of_clear >= 13: return 3
	if size_of_clear >= 8: return 2
	return int(size_of_clear >= 5)

func receive(e: Dictionary, audio: Node) -> void:
	var at := Vector2(e.x, e.y)
	match e.kind:
		"shoot":
			recoil = .24
		"swap":
			swap_time = .21
		"attach":
			impact = at
			var contact: Dictionary = e.balls[0]
			impact_start = Vector2(contact.x, contact.y)
			impact_time = .12
			reload_time = .24
		"pop":
			var strength := tier(e.value)
			var cadence := .024 if strength < 3 else .016
			# Keep the particle budget sane when a whole wall goes at once.
			var per_ball := clampi(int(120.0 / maxf(1.0, float(e.balls.size()))), 3, 9)
			# Stagger by distance so the wave reads as one burst.
			for ball in e.balls:
				var p := Vector2(ball.x, ball.y)
				var pop := take_effect("pop", p, ball.color, .34, strength)
				pop.delay = minf(.10, cadence * roundf(at.distance_to(p) / Grid.PITCH)) if not reduced else 0.0
				pop.gold = ball.get("gold", false)
				pop.variant = float(per_ball)
			shake = .16 + strength * .022 if strength >= 2 else 0.0
			var ring := take_effect("ring", at, Rules.GOLD if strength >= 3 else e.color, .30, strength)
			ring.tier = strength
			if strength >= 3:
				var blast := take_effect("wave", at, Rules.GOLD, .26, strength)
				blast.tier = strength
				small_text(at - Vector2(0, 34), "丰收爆裂" if strength == 3 else "泡泡大丰收！", 3 if strength == 3 else 4)
			elif strength >= 2:
				small_text(at - Vector2(0, 30), "好手感 ×%d" % (strength + 1), 1)
		"fall":
			drop_pitch = 0
			for i in range(e.balls.size()):
				var ball: Dictionary = e.balls[i]
				var p := Vector2(ball.x, ball.y)
				var delay := .03 + (i % 6) * .018
				var flight := sqrt(maxf(30.0, 305.0 - p.y) / 640.0)
				var drop := take_effect("drop", p, ball.color, delay + flight if not reduced else .25)
				drop.delay = delay
				drop.gold = ball.get("gold", false)
				drop.variant = (i % 7 - 3) * 11.0
			var tally := take_effect("text", Vector2(240, 278), Rules.GOLD, 1.10, e.value)
			tally.delay = .62 if not reduced else .18
			tally.tier = 3
			tally.text = "悬空奖励 +%d" % e.value
		"score":
			if e.value > 0:
				var score := take_effect("text", free_text_at(at + Vector2(24, -20)), e.color, .60, e.value)
				score.tier = 0
				score.text = "+%d" % e.value
		"combo":
			var combo := take_effect("text", free_text_at(at + Vector2(-12, 24)), Rules.GOLD, .86, e.value)
			combo.tier = 2
			combo.text = "COMBO ×%d" % e.value
		"bomb":
			var ring := take_effect("ring", at, Rules.BOMB, .40, 4)
			ring.tier = 4
			var wave := take_effect("wave", at, Rules.GOLD, .30, 4)
			wave.tier = 4
			spawn_sparks(at, Rules.GOLD, 18, true)
			small_text(at - Vector2(0, 34), "炸弹引爆", 3)
		"rainbow":
			for shade in [0, 2, 4, 3]:
				var ribbon := take_effect("ring", at, shade, .40, 1)
				ribbon.delay = shade * .014 if not reduced else 0.0
			spawn_sparks(at, Rules.RAINBOW, 14, true)
		"gold":
			var prize := take_effect("text", free_text_at(at + Vector2(0, -26)), Rules.GOLD, .90, e.value)
			prize.tier = 1 if not maxed() else 0
			prize.text = "金币已满 +%d" % (e.value * Rules.GOLD_CREDIT) if maxed() \
				else "金币泡泡 +%d" % (e.value * Rules.GOLD_CREDIT)
			spawn_sparks(at, Rules.GOLD, 8, true)
		"reward":
			coin_origin = at
		"power_ready":
			banner = "炸弹泡泡就绪" if e.color == Rules.BOMB else "彩虹泡泡就绪"
			notice_kind = "ready"
			banner_time = 1.05
		"warn":
			banner = "花藤即将下压"
			notice_kind = "warn"
			banner_time = Rules.WARNING_TIME
		"descend":
			shake = .16
		"clear":
			banner = "清场！下一关"
			notice_kind = "clear"
			banner_time = Rules.CLEAR_TIME
			var ring := take_effect("ring", at, Rules.GOLD, .60, 4)
			ring.tier = 4
			spawn_sparks(at - Vector2(65, 15), Rules.GOLD, 24, true)
			spawn_sparks(at + Vector2(65, 15), Rules.RAINBOW, 24, true)
		"stage":
			banner = "第 %d 关" % e.value
			notice_kind = "stage"
			banner_time = .63
	audio.cue(e.kind, e.value)

func maxed() -> bool:
	return Rules.rank(activity.bubble.credit) >= Rules.COIN_GOALS.size()

func free_text_at(at: Vector2) -> Vector2:
	# Keep one line per spot: a fresh label never lands on a live one.
	var pos := at
	for attempt in range(3):
		var clash := false
		for effect in effects:
			if effect.life <= 0.0 or effect.kind != "text":
				continue
			if effect.age > effect.life - .16:
				continue
			if absf(effect.at.x - pos.x) < 92.0 and absf(effect.at.y - pos.y) < 26.0:
				clash = true
		if not clash:
			break
		pos.y -= 27.0
	return pos

func small_text(at: Vector2, message: String, text_tier: int) -> void:
	var effect := take_effect("text", free_text_at(at), Rules.GOLD if text_tier >= 2 else 0, .86, 0)
	effect.tier = text_tier
	effect.text = message

func spawn_sparks(at: Vector2, color: int, count: int, stars: bool) -> void:
	var capacity := LOW_PARTICLES if light_fx else FULL_PARTICLES
	var amount := mini(3, count) if reduced else count
	for i in range(amount):
		var spark := particles[particle_index % capacity]
		particle_index = (particle_index + 1) % capacity
		var angle := TAU * i / float(amount) + at.x * .4
		spark.kind = 2 if stars and i % 3 == 0 else 1
		spark.at = at
		spark.velocity = Vector2.from_angle(angle) * (46.0 + (i % 5) * 24.0)
		spark.age = 0.0
		spark.life = .18 + (i % 4) * .04
		spark.tint = tint(color).lightened(.45)
		spark.size = 1.5 + (i % 3) * 0.6
		spark.spin = 0.0

func spawn_shards(at: Vector2, color: int, count: int) -> void:
	var capacity := LOW_PARTICLES if light_fx else FULL_PARTICLES
	var amount := mini(3, count) if reduced else count
	var base := tint(color)
	for i in range(amount):
		var shard := particles[particle_index % capacity]
		particle_index = (particle_index + 1) % capacity
		var angle := TAU * i / float(amount) + at.y * .31
		shard.kind = 0
		shard.at = at
		shard.velocity = Vector2.from_angle(angle) * (74.0 + (i % 4) * 30.0) + Vector2(0, -22)
		shard.age = 0.0
		shard.life = .26 + (i % 3) * .05
		shard.tint = base
		shard.size = 3.4 + (i % 3) * 1.2
		shard.spin = (i % 2 * 2 - 1) * 6.0

func burst(effect: Dictionary) -> void:
	var strength: int = maxi(1, effect.value)
	var budget: int = maxi(3, int(effect.variant))
	# Every bubble pops on its own: a hot flash, jelly shards, sparks and a
	# short ring, so even a single pop reads at 28 pixels across.
	spawn_shards(effect.at, Rules.GOLD if effect.gold else effect.color, budget)
	spawn_sparks(effect.at, effect.color, 2 + mini(3, strength), strength >= 3)
	var flash := take_effect("flash", effect.at, effect.color, .18, strength)
	flash.tier = strength
	var ring := take_effect("ring", effect.at, Rules.GOLD if effect.gold else effect.color, .20, 1)
	ring.tier = 1
	ring.variant = 1.0

func drop_position(effect: Dictionary) -> Vector2:
	var t := maxf(0.0, effect.age - effect.delay)
	if reduced:
		return effect.at + Vector2(0, t * 24.0)
	return Vector2(clampf(effect.at.x + t * effect.variant, Grid.LEFT, Grid.RIGHT),
		minf(305.0, effect.at.y + 640.0 * t * t))

func drop_lands(effect: Dictionary, audio: Node) -> void:
	var at := drop_position(effect)
	spawn_sparks(at, Rules.GOLD if effect.gold else effect.color, 4, effect.gold)
	spawn_shards(at, effect.color, 3)
	var ring := take_effect("ring", at, effect.color, .22, 1)
	ring.tier = 1
	audio.cue("drop_land", drop_pitch)
	drop_pitch += 1

func mark(canvas: CanvasItem, at: Vector2, color: int, radius: float, opacity: float = 1.0) -> void:
	if color < Rules.BOMB and not symbols:
		return
	var ink := Color("2c3b34", opacity)
	var halo := Color("fff8e4", opacity * .9)
	var r := radius * .40
	match color:
		Rules.BOMB:
			# Fuse and spark do the reading work; the body is already dark metal.
			canvas.draw_circle(at + Vector2(1, -1), radius * .13, Color("d9ab52", opacity), true, -1, true)
			canvas.draw_polyline(PackedVector2Array([at + Vector2(1, -2), at + Vector2(5, -7),
				at + Vector2(4, -11)]), Color("ffe9b4", opacity), 2.0, true)
			canvas.draw_circle(at + Vector2(6.5, -13), radius * .16, Color(GOLD, opacity), true, -1, true)
			canvas.draw_circle(at + Vector2(6.5, -13), radius * .07, Color("fffce6", opacity), true, -1, true)
			canvas.draw_circle(at + Vector2(-radius * .22, radius * .20), radius * .10,
				Color("d5dde6", opacity * .5), true, -1, true)
		Rules.RAINBOW:
			# The body shader already paints the segments, so only a thin rim is added.
			canvas.draw_arc(at, radius * .55, 0.0, TAU, 26, Color("fffaf0", opacity * .45), 1.2, true)
		Rules.GOLD:
			draw_coin(canvas, at, radius * .46, opacity)
		0:
			canvas.draw_circle(at, r * .72, halo, false, 3, true)
			canvas.draw_circle(at, r * .72, ink, false, 1.8, true)
		1:
			canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, r * .8),
				at + Vector2(-r, r * .8)]), ink)
		2:
			canvas.draw_rect(Rect2(at - Vector2.ONE * r * .72, Vector2.ONE * r * 1.44), ink, false, 2, true)
		3:
			canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0),
				at + Vector2(0, r), at + Vector2(-r, 0)]), ink)
		4:
			canvas.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), ink, 2, true)
			canvas.draw_line(at - Vector2(0, r), at + Vector2(0, r), ink, 2, true)
		5:
			for offset in [-.5, .5]:
				canvas.draw_line(at + Vector2(-r, offset * r), at + Vector2(r, offset * r), ink, 2, true)

func draw_foreground() -> void:
	var a := activity
	if a.is_empty():
		return
	var ammo := ammo_positions()
	for item in a.grid:
		if item.gold or item.color >= Rules.BOMB or symbols:
			mark(foreground, piece_position(item), item.color, Grid.RADIUS)
	if Rules.can_play(a) and not route.is_empty() and route.cell != Grid.INVALID:
		draw_ghost(Grid.position(route.cell, a.bubble.parity), a.color)
	mark(foreground, ammo[1], a.next, 12.5)
	if a.shot.is_empty():
		mark(foreground, ammo[0], a.color, 14)
	else:
		mark(foreground, Vector2(a.shot.x, a.shot.y), a.shot.color, 15)
	draw_particles()
	for effect in effects:
		if effect.life > 0.0:
			draw_effect(effect)
	draw_coins()
	draw_hud()

func draw_ghost(at: Vector2, color: int) -> void:
	var shade := aim_shade(color)
	foreground.draw_circle(at, Grid.RADIUS - 1.8, Color(shade, .16), true, -1, true)
	var segments := 16
	for i in range(segments):
		if i % 2 == 1:
			continue
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		foreground.draw_arc(at, Grid.RADIUS - 1.0, a0, a1, 3,
			Color(shade.darkened(.48), .95), 2.2, true)
	foreground.draw_circle(at, 2.2, Color(shade.darkened(.5), .7), true, -1, true)

func draw_particles() -> void:
	for spark in particles:
		if spark.life <= 0.0:
			continue
		var p: Vector2 = spark.at if reduced else Vector2(spark.at) + Vector2(spark.velocity) * spark.age \
			+ Vector2(0, 300 * spark.age * spark.age)
		if not FIELD.grow(8).has_point(p):
			continue
		var k: float = clampf(spark.age / spark.life, 0.0, 1.0)
		var alpha: float = (1.0 - k * k)
		var shade := Color(spark.tint, alpha)
		if spark.kind == 0:
			# Jelly shard: a small rotating wedge with a lit inner facet.
			var r: float = spark.size * (1.0 - k * .30)
			var angle: float = spark.spin * spark.age + spark.velocity.angle()
			var side := Vector2.from_angle(angle + 1.0) * r
			var tip := p + Vector2.from_angle(angle) * r * 1.7
			foreground.draw_colored_polygon(PackedVector2Array([tip, p + side, p - side]),
				Color(spark.tint.darkened(.06), alpha))
			foreground.draw_colored_polygon(PackedVector2Array([
				p.lerp(tip, .5), p + side * .45, p - side * .45]),
				Color(spark.tint.lightened(.48), alpha * .75))
		elif spark.kind == 2:
			var r: float = spark.size * (1.1 - k * .5)
			for i in range(2):
				var a := i * PI * .5
				var dir := Vector2.from_angle(a)
				foreground.draw_line(p - dir * r * 2.2, p + dir * r * 2.2, shade, 1.3, true)
			foreground.draw_circle(p, maxf(.8, r * .5), Color(spark.tint.lightened(.7), alpha), true, -1, true)
		else:
			# Short motion streak rather than a round dot.
			var tail: Vector2 = spark.velocity * .022
			foreground.draw_line(p, p - tail, shade, maxf(1.0, spark.size * .9), true)
			foreground.draw_circle(p, maxf(.7, spark.size * .55), Color(spark.tint.lightened(.6), alpha), true, -1, true)

func draw_effect(e: Dictionary) -> void:
	var color := tint(e.color)
	var at := Vector2(e.at) + board_shift()
	match e.kind:
		"flash":
			var t: float = e.age - e.delay
			if t < 0.0:
				return
			var k: float = clampf(t / .18, 0.0, 1.0)
			foreground.draw_circle(at, 5.0 + 9.0 * k, Color(1, 1, 1, (1.0 - k) * .34), true, -1, true)
			foreground.draw_circle(at, 3.0 + 5.0 * k, Color(1, 1, 0.95, (1.0 - k) * .95), true, -1, true)
		"ring":
			var t: float = e.age - e.delay
			if t < 0.0:
				return
			var k: float = clampf(t / maxf(.01, e.life - e.delay), 0.0, 1.0)
			var small: bool = e.variant > 0.5
			var radius: float = 5.0 + ease(k, .35) * 13.0 if small \
				else 8.0 + ease(k, .35) * (22.0 + 9.0 * e.tier)
			var alpha: float = (1.0 - k) * (1.0 - k) * (.92 if small else .85)
			var rim := color.darkened(.04) if small else color.lightened(.12)
			field_ring(at, radius, Color(rim, alpha), (2.4 if small else 2.8) - 1.2 * k)
		"wave":
			var t: float = e.age - e.delay
			if t < 0.0:
				return
			var k: float = clampf(t / .26, 0.0, 1.0)
			foreground.draw_circle(at, 10.0 + 52.0 * ease(k, .3), Color(color, (1.0 - k) * .22), true, -1, true)
			field_ring(at, 12.0 + 60.0 * ease(k, .3), Color(color.lightened(.4), (1.0 - k) * .5), 2.0)
		"drop":
			if e.gold:
				draw_coin(foreground, drop_position(e), 6, .95)
		"text":
			var t: float = e.age - e.delay
			if t < 0.0:
				return
			var life: float = e.life - e.delay
			var k: float = clampf(t / maxf(.01, life), 0.0, 1.0)
			var alpha: float = 1.0 - smoothstep(.55, 1.0, k)
			var rise: float = 0.0 if reduced else t * (18.0 if e.tier <= 1 else 24.0)
			var pos := Vector2(clampf(at.x, 96, 384), clampf(at.y, 86, 300) - rise)
			var pop: float = 1.0 if reduced else 1.0 + .16 * (1.0 - smoothstep(0.0, .16, t))
			draw_reward_text(e.text, pos, e.tier, alpha, pop)

func field_ring(center: Vector2, radius: float, color: Color, thickness: float) -> void:
	var bounds := FIELD.grow(-2)
	if bounds.encloses(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)):
		foreground.draw_arc(center, radius, 0, TAU, 32, color, thickness, true)
		return
	var previous := center + Vector2(radius, 0)
	for i in range(1, 33):
		var next := center + Vector2.from_angle(TAU * i / 32.0) * radius
		if bounds.has_point(previous) and bounds.has_point(next):
			foreground.draw_line(previous, next, color, thickness, true)
		previous = next

func draw_reward_text(message: String, at: Vector2, text_tier: int, alpha: float, pop: float) -> void:
	if message.is_empty() or alpha <= 0.01:
		return
	var px := 13
	var fill := Color("3f5844")
	var line := 2
	var line_color := Color("fff6df")
	var shadow := 0
	match text_tier:
		1:
			px = 15
			fill = Color("a8621d")
			line = 3
			line_color = Color("fff3d4")
		2:
			px = 19
			fill = Color("f6b23c")
			line = 4
			line_color = Color("5c3510")
			shadow = 2
		3:
			px = 24
			fill = Color("fbc44a")
			line = 5
			line_color = Color("54300c")
			shadow = 3
		4:
			px = 29
			fill = Color("ffd76a")
			line = 6
			line_color = Color("4a2a08")
			shadow = 3
	var width := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	foreground.draw_set_transform(at, 0.0, Vector2(pop, pop))
	var pos := Vector2(-width * .5, 0)
	if shadow > 0:
		foreground.draw_string(font, pos + Vector2(0, shadow + 1), message, HORIZONTAL_ALIGNMENT_LEFT, -1,
			px, Color(0.16, 0.10, 0.05, alpha * .32))
	if line > 0:
		foreground.draw_string_outline(font, pos, message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, line,
			Color(line_color, alpha * .92))
	if text_tier >= 2:
		foreground.draw_string(font, pos - Vector2(0, 1), message, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
			Color(fill.lightened(.35), alpha * .55))
	foreground.draw_string(font, pos, message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(fill, alpha))
	if text_tier >= 3:
		# A few static star accents keep the top tiers apart from a plain number.
		for i in range(4):
			var side := -1.0 if i % 2 == 0 else 1.0
			var offset := Vector2(side * (width * .5 + 8 + i * 3), -6 - i * 4)
			var r: float = 3.0 - i * .35
			foreground.draw_line(at + offset - Vector2(r, 0), at + offset + Vector2(r, 0),
				Color(1, .96, .78, alpha * .8), 1.2, true)
			foreground.draw_line(at + offset - Vector2(0, r), at + offset + Vector2(0, r),
				Color(1, .96, .78, alpha * .8), 1.2, true)
	foreground.draw_set_transform(Vector2.ZERO)

func draw_coins() -> void:
	for coin in coins:
		if coin.life <= 0.0:
			continue
		var t: float = coin.age - coin.delay
		if t < 0.0:
			continue
		var k: float = clampf(t / maxf(.01, coin.life - coin.delay), 0.0, 1.0)
		var eased := ease(k, .55)
		var target := Vector2(341, 25)
		var control := Vector2((coin.from.x + target.x) * .5, minf(coin.from.y, target.y) - 46)
		var p: Vector2 = coin.from.lerp(control, eased).lerp(control.lerp(target, eased), eased)
		var fade := 1.0 - smoothstep(.82, 1.0, k)
		draw_coin(foreground, p, 8.0 - 2.0 * k, fade, 1.0)

func draw_hud() -> void:
	var a := activity
	# Coin purse in the top right, always showing what the run is worth right now.
	var purse := Rect2(325, 6, 138, 37)
	panel(foreground, purse, Color("f8e9c2"), Color("cba85f"), 12)
	var bump := 1.0 + .30 * sin(clampf(coin_pulse / .52, 0.0, 1.0) * PI)
	draw_coin(foreground, Vector2(343, 24.5), 9.5 * bump, 1.0)
	var purse_text := "预计 %d 金币" % roundi(shown_reward)
	var purse_color := Color("745020")
	if maxed():
		purse_text = "%d 金币 · 已满" % roundi(shown_reward)
		purse_color = Color("a4701f")
	# While coins fly in, the purse itself reports the gain.
	if coin_flight > 0.0 and coin_delta > 0:
		purse_text = "+%d 金币" % coin_delta
		purse_color = Color("b8801d")
	copy(foreground, purse_text, Vector2(359, 24), 14, purse_color)
	var goal: int = Rules.COIN_GOALS[Rules.rank(a.bubble.credit)] \
		if Rules.rank(a.bubble.credit) < Rules.COIN_GOALS.size() else Rules.COIN_GOALS[-1]
	var progress := 1.0 if maxed() else clampf(float(a.bubble.credit) / goal, 0.0, 1.0)
	foreground.draw_rect(Rect2(359, 31, 96, 3), Color("e2cda0"))
	foreground.draw_rect(Rect2(359, 31, 96 * progress, 3), Color("d09b3d") if maxed() else Color("b3873d"))
	copy(foreground, "田园泡泡龙", Vector2(20, 25), 22, INK)
	copy(foreground, "第 %02d 关  ·  %d 秒" % [a.stage, ceili(a.duration - a.elapsed)], Vector2(21, 43), 12, MUTED)
	var in_flight := 0
	for effect in effects:
		if effect.kind == "text" and effect.life > 0.0 and effect.age < effect.delay and effect.tier == 3:
			in_flight += int(effect.value)
	var score_text := "%d 分" % maxi(0, int(a.score) - in_flight)
	var score_width := font.get_string_size(score_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	copy(foreground, score_text, Vector2(314 - score_width, 27), 19, INK)
	var warning: bool = a.misses >= Rules.MISSES_TO_PRESS - 1
	var line_tint := Color("b3705a") if warning else Color("a9915f")
	foreground.draw_dashed_line(Vector2(43, Grid.CEILING + Grid.DANGER_ROW * Grid.ROW_HEIGHT),
		Vector2(437, Grid.CEILING + Grid.DANGER_ROW * Grid.ROW_HEIGHT), line_tint, 1.2, 6.0, true, true)
	# Press and energy gauges, seated on a wooden rail.
	panel(foreground, Rect2(44, 313, 146, 26), Color("e7c795"), Color("bd955f"), 8)
	copy(foreground, "下压", Vector2(50, 324), 11, MUTED)
	for i in range(Rules.MISSES_TO_PRESS):
		var pips := Rect2(50 + i * 11.0, 328, 8, 5)
		foreground.draw_rect(pips, Color("c9ab77"))
		if i < a.misses:
			foreground.draw_rect(pips, Color("c1684c") if warning else Color("7c9455"))
	copy(foreground, "能量", Vector2(112, 324), 11, MUTED)
	foreground.draw_rect(Rect2(112, 328, 44, 5), Color("c9ab77"))
	var filled: float = 44.0 * a.bubble.energy / float(Rules.ENERGY_TARGET)
	foreground.draw_rect(Rect2(112, 328, filled, 5), Color("9a79ab"))
	for i in range(1, Rules.ENERGY_TARGET):
		var x := 112 + 44.0 * i / Rules.ENERGY_TARGET
		foreground.draw_line(Vector2(x, 328), Vector2(x, 333), Color("e7c795"), 1)
	if a.bubble.energy >= Rules.ENERGY_TARGET:
		copy(foreground, "就绪", Vector2(160, 324), 11, Color("8a5aa0"))
	copy(foreground, "下颗", Vector2(383, 333), 12, INK)
	if quoted_notice() != "":
		draw_notice()

func quoted_notice() -> String:
	if activity.stage_wait > 0.0:
		return "清场！下一关"
	if activity.bubble.press > Rules.PRESS_TIME:
		return banner if notice_kind == "warn" else "花藤即将下压"
	if activity.ready_for > 0.0:
		return "准备发射"
	if activity.ended:
		return activity.feedback
	if banner_time > 0.0:
		return banner
	return ""

func draw_notice() -> void:
	var message := quoted_notice()
	if message.is_empty():
		return
	var big: bool = activity.ended or activity.stage_wait > 0.0 or notice_kind == "clear" or notice_kind == "stage"
	if big:
		# A short title line, never a card parked over the board.
		var px := 20 if activity.ended else 23
		var alpha := 1.0
		if notice_kind != "clear" and not activity.ended:
			alpha = clampf(banner_time / .2, 0.0, 1.0)
		var width := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		foreground.draw_string_outline(font, Vector2(240 - width * .5, 182), message,
			HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color("33261a", alpha * .75))
		foreground.draw_string(font, Vector2(240 - width * .5, 182), message,
			HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("fff6dd", alpha))
		return
	# Status chips live next to the gauges, never over the bubbles.
	var chip_width := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16
	var at := Vector2(240 - chip_width * .5, 279)
	var fill := Color("fbeec8") if notice_kind != "warn" else Color("f7d8c6")
	var border := Color("be9a5f") if notice_kind != "warn" else Color("b56b48")
	panel(foreground, Rect2(at.x, at.y, chip_width, 18), fill, border, 7)
	copy(foreground, message, at + Vector2(8, 13), 12, INK)
