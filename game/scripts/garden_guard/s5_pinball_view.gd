extends Node2D
const Cabinet = preload("res://scripts/garden_guard/s5_pinball_cabinet.gd")
const Pinball = preload("res://scripts/garden_guard/s5_pinball.gd")
const Layout = Pinball.Layout
const BRASS := Cabinet.BRASS
const INK := Color("513629")
const GOLD := Color("ffe49b")
const FLOWER_NAMES := ["杏桃花", "紫藤花", "金盏花"]
const PETALS := [Color("e2947c"), Color("bf94c6"), Color("ecc763")]
const CROP_COLORS := [Color("e88b56"), Color("e9c7ae"), Color("c28bc2")]
const MISSION_HINTS := ["点亮种灯", "击打水车", "", "击落菜靶", "转满两圈", "从左侧上桥"]
const MISSION_PANEL_X := 5.0

var table: Dictionary
var font: Font
var effects: Array = []
var trails: Dictionary = {}
var reduced := false
var clock := 0.0
var steel: GradientTexture2D
var marble_mesh := PackedVector2Array()
var marble_uv := PackedVector2Array()

func _ready() -> void:
	var cabinet := Cabinet.new()
	cabinet.show_behind_parent = true
	add_child(cabinet)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .22, .42, .63, .84, 1.0])
	gradient.colors = PackedColorArray([Color("fffef3"), Color("e3f2e4"), Color("aac8c0"),
		Color("6c8e89"), Color("374f50"), Color("a4b9a8")])
	steel = GradientTexture2D.new()
	steel.width = 32
	steel.height = 32
	steel.fill = GradientTexture2D.FILL_RADIAL
	steel.fill_from = Vector2(.34, .27)
	steel.fill_to = Vector2(.93, .84)
	steel.gradient = gradient
	for i in range(24):
		var axis := Vector2.from_angle(i * TAU / 24)
		marble_mesh.append(axis)
		marble_uv.append(Vector2(.5, .5) + axis * .5)

func refresh(a: Dictionary, dt: float, low_motion: bool) -> void:
	table = a.pinball
	reduced = low_motion
	if not a.paused:
		clock += dt
		var next_trails := {}
		if not reduced:
			for item in table.balls:
				var tail: Array = trails.get(item.id, [])
				var p := Vector2(item.x, item.y)
				if not tail.is_empty() and p.distance_squared_to(tail.back()) > 44 * 44:
					tail.clear()
				tail.append(p)
				if tail.size() > 6:
					tail.pop_front()
				next_trails[item.id] = tail
		trails = next_trails
		for e in effects:
			e.age += dt
		effects = effects.filter(func(e): return e.age < e.life)
	queue_redraw()

func event(e: Dictionary) -> void:
	var life: float = {
		"score": .55, "bumper": .38, "water": .45, "splash": .30, "sling": .27, "crop": .35,
		"eject": .38, "mission": 1.2, "harvest": 2.1, "multiball": 1.7, "precision": .8,
		"chain_bonus": .9, "seed_lamp": .36, "unstick": .32, "bounce": .18, "flipper": .2
	}.get(e.kind, 0.0)
	if life > 0:
		effects.append({"kind": e.kind, "p": Vector2(e.x, e.y), "index": e.color,
			"value": e.value, "age": 0.0, "life": life})
		if effects.size() > 30:
			effects.pop_front()

func _draw() -> void:
	if table.is_empty() or steel == null:
		return
	for i in range(Layout.SEEDS.size()):
		seed_lamp(Layout.SEEDS[i], int(table.seeds) & (1 << i) != 0, table.mission == 0)
	for i in range(Layout.FLOWERS.size()):
		flower(i)
	for i in range(Layout.CROPS.size()):
		crop(i)
	wheel(Layout.WIND, table.wind_angle, false)
	wheel(Layout.WATER, table.water_angle, true)
	cave()
	for side in range(2):
		var path: Array = Layout.SLINGS[side]
		draw_polyline(PackedVector2Array([path[0], path[1]]), Color("ffe0a0") if table.cd[3 + side] > .10 else Color("994b3b"), 4, true)
		flipper(side)
	bridge_lights()
	plunger()
	for e in effects:
		draw_effect(e)
	if table.balls.is_empty():
		marble(Layout.SHOOTER + Vector2(0, table.charge * 6), 1.0, false)
	for item in table.balls:
		if item.mode != "bridge":
			draw_ball(item)
	for item in table.balls:
		if item.mode == "bridge":
			draw_ball(item)
	draw_side_panels()

func seed_lamp(p: Vector2, on: bool, objective: bool) -> void:
	draw_circle(p + Vector2(1, 2), 9, Color("414f30"), true, -1, true)
	draw_circle(p, 8, BRASS if objective or on else Color("9d9863"), true, -1, true)
	draw_circle(p, 6.5, Color("ffe39a") if on else Color("5d7545"), true, -1, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 2), p + Vector2(-1, -4),
		p + Vector2(4, -3), p + Vector2(3, 1), p + Vector2(-1, 4)]), Color("fcf6be") if on else Color("acc079"))
	if objective and not on:
		draw_arc(p, 10.5, 0, TAU, 18, Color("ffef9f"), 1, true)

func flower(i: int) -> void:
	var p: Vector2 = Layout.FLOWERS[i]
	var active: float = table.cd[i]
	var tint: Color = PETALS[i]
	draw_circle(p + Vector2(2, 4), 17, Color("#3e302e82"), true, -1, true)
	draw_circle(p + Vector2(0, 2), 15, Color("634533"), true, -1, true)
	draw_circle(p, 15, Color("b28158"), true, -1, true)
	var spread := 9.5 - 2.6 * smoothstep(.11, .23, active)
	for petal in range(8):
		var angle := TAU * petal / 8.0
		var axis := Vector2.from_angle(angle)
		var q := p + axis * spread
		draw_set_transform(q + Vector2(0, .8), angle, Vector2(1, .69))
		draw_circle(Vector2.ZERO, 7.2, tint.darkened(.37), true, -1, true)
		draw_circle(Vector2(-.5, -1.0), 6.7, tint.lightened(active), true, -1, true)
		draw_line(Vector2(1, 1), Vector2(4, -1), tint.lightened(.36), .85, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(p, 6.4, Color("9b5933"), true, -1, true)
	draw_circle(p - Vector2.ONE, 5.6, Color("fff4ba") if active > .11 else Color("e0ab5e"), true, -1, true)
	for n in range(5):
		draw_circle(p + Vector2.from_angle(n * TAU / 5.0) * 2.7, .7, Color("955936"), true, -1, true)
	if table.mission == 2 and table.flower_goal == i:
		ring(p, 21.0)

func crop(i: int) -> void:
	var p: Vector2 = Layout.CROPS[i]
	var down: bool = int(table.crops) & (1 << i) != 0
	var shift := 0.0
	if down:
		shift = 5.0
		for e in effects:
			if e.kind == "crop" and e.index == i:
				shift = 5 * smoothstep(0.0, .16, e.age)
	var slot := Rect2(p - Vector2(10, 4), Vector2(20, 9))
	draw_rect(slot.grow(1), Color("b5885c"))
	draw_rect(slot, Color("4e3c2e"))
	if shift < 4.95:
		var q := p + Vector2(0, shift)
		draw_line(q + Vector2(-7, 2), q + Vector2(7, 2), Color("885c37"), 5, true)
		var vegetable := PackedVector2Array([q + Vector2(-7, -4), q + Vector2(-4, -8),
			q + Vector2(5, -8), q + Vector2(8, -4), q + Vector2(1, 4)])
		draw_colored_polygon(vegetable, CROP_COLORS[i])
		draw_line(q + Vector2(-4, -5), q + Vector2(3, -5), CROP_COLORS[i].lightened(.47), 1, true)
		draw_line(q + Vector2(0, -7), q + Vector2(-4, -11), Color("6d9a43"), 2, true)
		draw_line(q + Vector2(0, -7), q + Vector2(4, -11), Color("9fba68"), 2, true)
		if table.mission == 3:
			draw_line(p + Vector2(-8, 7), p + Vector2(8, 7), GOLD, 1.5, true)

func wheel(p: Vector2, angle: float, water: bool) -> void:
	var radius := 12.5 if water else 10.0
	draw_circle(p + Vector2(2, 4), radius + 2.0, Color("#352d236f"), true, -1, true)
	draw_circle(p, radius, Color("5b4332") if water else Color("9d6649"), true, -1, true)
	draw_circle(p, radius - 2.0, Color("577e71") if water else Color("dbc68d"), true, -1, true)
	var blades := 8 if water else 4
	for i in range(blades):
		draw_set_transform(p, angle + i * TAU / blades)
		if water:
			draw_line(Vector2(1, 0), Vector2(11, 0), Color("ae784a"), 2.4, true)
			draw_line(Vector2(9, -2.4), Vector2(9, 2.4), BRASS, 1.8, true)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(6, -1),
				Vector2(14, 1), Vector2(12, 6), Vector2(5, 3)]), Color("fff1c5"))
			draw_line(Vector2.ZERO, Vector2(13, 1), Color("967454"), 1, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(p, 3.3, INK, true, -1, true)
	draw_circle(p - Vector2(.6, .7), 2.2, BRASS, true, -1, true)
	if table.mission == (1 if water else 4):
		ring(p, radius + 6.0)

func cave() -> void:
	var p := Layout.CAVE
	draw_circle(p + Vector2(2, 5), 18, Color("#362d2599"), true, -1, true)
	draw_circle(p, 16, Color("806554"), true, -1, true)
	for i in range(9):
		var axis := Vector2.from_angle(i * TAU / 9)
		draw_circle(p + axis * 13, 4.3, Color("bd9d79").darkened((i % 3) * .08), true, -1, true)
	draw_circle(p, 11.2, Color("262828"), true, -1, true)
	var energy := smoothstep(0.0, .76, 2.80 - float(table.cd[7]))
	if table.cd[7] > 2.04:
		draw_arc(p, 9.0, 0, TAU * energy + .1, 24, Color("f4bd69"), 1.6, true)
	draw_arc(p, 10.8, 3.3, 6.1, 18, Color("e0c293"), 1, true)

func flipper(side: int) -> void:
	var p: Vector2 = Layout.PIVOTS[side]
	var tip := Layout.tip(side, table.angles[side])
	var along := (tip - p).normalized()
	var n := Vector2(-along.y, along.x)
	var body := PackedVector2Array([p - along * 6 + n * 6, tip + along * 2 + n * 4,
		tip + along * 5, tip + along * 2 - n * 4, p - along * 6 - n * 6])
	var shadow := PackedVector2Array()
	for point in body:
		shadow.append(point + Vector2(1, 3))
	draw_colored_polygon(shadow, Color("38332a"))
	draw_colored_polygon(body, Color("b77d44"))
	draw_line(p, tip, Color("e3b87d"), 6, true)
	draw_line(p - n * 4, tip - n * 3, Color("7a4331"), 2.2, true)
	draw_circle(p, 8.0, Color("684536"), true, -1, true)
	draw_circle(p, 6.0, BRASS, true, -1, true)
	draw_circle(p, 3.0, Color("725745"), true, -1, true)
	draw_line(p - Vector2(1.5, .7), p + Vector2(1.5, .7), GOLD, .85, true)

func bridge_lights() -> void:
	var has_ball := false
	var head := 0.0
	for item in table.balls:
		if item.mode == "bridge":
			has_ball = true
			head = item.t / .82
	for i in range(15):
		var t := i / 14.0
		var p := Layout.bridge_point(t)
		var active := has_ball and head + .12 >= t and head - .25 <= t
		var special: bool = table.multiball and (reduced or posmod(int(clock * 14) - i, 15) < 4)
		var tint := Color("fff6bb") if active else Color("e0b55d") if special or table.mission == 5 else Color("8b623c")
		draw_circle(p, 2.1 if active else 1.35, tint, true, -1, true)
	if table.mission == 5:
		ring(Layout.BRIDGE_MOUTH, 10)

func plunger() -> void:
	var p := Layout.SHOOTER + Vector2(0, 5 + table.charge * 8)
	draw_rect(Rect2(p - Vector2(6, 3), Vector2(12, 4)), Color("d5a165"))
	for i in range(4):
		draw_line(p + Vector2(-5, i * 1.8), p + Vector2(5, i * 1.8 + 1), Color("eacf99"), 1.4, true)
	draw_rect(Rect2(362, 254, 7, 55), Color("3c2a25"))
	draw_rect(Rect2(363, 306 - 49 * Pinball.PRECISE_MAX, 5, 49 * (Pinball.PRECISE_MAX - Pinball.PRECISE_MIN)), Color("80b66f"))
	draw_rect(Rect2(364, 306 - 49 * table.charge, 3, 49 * table.charge), GOLD)

func draw_ball(item: Dictionary) -> void:
	var p := Vector2(item.x, item.y)
	var tail: Array = trails.get(item.id, [])
	if Vector2(item.vx, item.vy).length_squared() > 240 * 240 or item.mode in ["bridge", "launch"]:
		for i in range(tail.size() - 1):
			var opacity := (i + 1.0) / tail.size() * .35
			draw_line(tail[i], tail[i + 1], Color(GOLD if table.multiball else Color("e8f5b9"), opacity), 1 + i * .65, true)
	var scale_factor := 1.0 - .74 * smoothstep(.02, .32, float(item.t)) if item.mode == "cave" else 1.0
	marble(p, scale_factor, item.mode == "bridge")

func marble(p: Vector2, size_factor: float, raised: bool) -> void:
	var r := Layout.RADIUS * size_factor
	draw_circle(p + Vector2(3, 8) * size_factor if raised else p + Vector2(1.5, 2.4) * size_factor,
		r, Color("#25292380"), true, -1, true)
	if table.multiball:
		draw_circle(p, r + 2, Color("#ffce627a"), true, -1, true)
	draw_circle(p, r + .7, Color("293839"), true, -1, true)
	draw_circle(p, r, Color("91a9a1"), true, -1, true)
	var creek := 1.0 - smoothstep(14.0, 70.0, p.distance_to(Layout.WATER))
	var light := Color("fff2d7").lerp(Color("c8f2ff"), creek)
	if raised:
		light = Color("fff8dd")
	draw_set_transform(p, 0.0, Vector2.ONE * r)
	draw_polygon(marble_mesh, PackedColorArray([light]), marble_uv, steel)
	draw_set_transform(Vector2.ZERO)
	draw_arc(p, r - .55, 3.5, 4.9, 8, Color("fffdef"), .85, true)

func ring(p: Vector2, radius: float) -> void:
	var alpha := .78 if reduced else .62 + .27 * sin(clock * 5.0)
	draw_arc(p, radius, 0, TAU, 28, Color(GOLD, alpha), 1.45, true)

func draw_effect(e: Dictionary) -> void:
	var t: float = e.age / e.life
	var p: Vector2 = e.p
	if e.kind == "score":
		var fade := 1.0 - smoothstep(.46, 1.0, t)
		var q := p + Vector2(3, -13 - (0.0 if reduced else t * 13))
		text_at("+%d" % e.value, q + Vector2(0, 1), 12, Color(INK, fade))
		text_at("+%d" % e.value, q, 12, Color(GOLD, fade))
		return
	if e.kind in ["mission", "harvest", "multiball"]:
		for i in range(17):
			var y := 71.0 + i * 15.8
			var distance := absf(t * 1.3 - i / 17.0)
			var alpha := .95 * (1.0 - smoothstep(0, .23, distance))
			if alpha > .05 and (not reduced or i % 3 == 0):
				for x in [94.0, 378.0]:
					draw_circle(Vector2(x, y), 2.4, Color(GOLD, alpha), true, -1, true)
		return
	if reduced:
		return
	if e.kind in ["bounce", "flipper"]:
		draw_arc(p, 4 + 5 * t, 0.3, 4.5, 12, Color(GOLD, (1.0 - t) * .6), 1, true)
		return
	var tint: Color = PETALS[e.index] if e.kind == "bumper" else Color("bdeade") if e.kind in ["water", "splash"] else GOLD
	var count := 6 if e.kind in ["bumper", "water", "splash", "eject"] else 4
	for i in range(count):
		var n := Vector2.from_angle(i * TAU / count + .67)
		var q := p + n * (12.0 + 16.0 * t) + Vector2(0, 6 * t * t)
		draw_line(q, q + n * (4 * (1 - t)), Color(tint, 1 - t), 2.1, true)

func draw_side_panels() -> void:
	for x in [MISSION_PANEL_X, 389.0]:
		draw_rect(Rect2(x, 74, 77, 104), Color("e6cfaa"))
		draw_rect(Rect2(x + 1, 75, 75, 101), Color("fae9c7"))
		draw_line(Vector2(x + 6, 102), Vector2(x + 70, 102), Color("d3b489"), 1, true)
	var mission: int = table.mission
	text_at("当前任务", Vector2(MISSION_PANEL_X + 8, 95), 11, Color("845b41"))
	text_at(Pinball.MISSION_NAMES[mission], Vector2(MISSION_PANEL_X + 8, 121), 14)
	var hint: String = FLOWER_NAMES[table.flower_goal] if mission == 2 else MISSION_HINTS[mission]
	text_at(hint, Vector2(MISSION_PANEL_X + 8, 143), 11)
	for i in range(Pinball.MISSION_TARGETS[mission]):
		var fill := i < int(table.progress)
		var lamp := Vector2(MISSION_PANEL_X + 11 + i * 11, 160)
		draw_circle(lamp, 3.6, Color("ab8657"), true, -1, true)
		draw_circle(lamp + Vector2(0, -.4), 2.6, Color("e8ab4f") if fill else Color("fff0c9"), true, -1, true)
	text_at("本局进度", Vector2(397, 95), 11, Color("845b41"))
	text_at("任务 %d" % table.completed, Vector2(397, 122), 14)
	text_at("场上 %d 球" % table.balls.size(), Vector2(397, 143), 12)
	if table.multiball:
		text_at("丰收多球", Vector2(397, 165), 13, Color("a05731"))
	elif table.save_for > 0:
		text_at("发球保护", Vector2(397, 165), 12, Color("557149"))

func text_at(value: String, p: Vector2, point_size: int, tint: Color = INK) -> void:
	draw_string(font, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, tint)
