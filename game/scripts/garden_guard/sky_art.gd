extends RefCounted

# 萝卜空战 V2 表现层：全部使用程序化几何与既有 24 张贴图，不新增美术资源。

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")
const Routes = preload("res://scripts/garden_guard/sky_routes.gd")
const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")
const PATHS := {
	"boss_0": "res://assets/garden_guard_s5_sky/boss_0.png",
	"boss_1": "res://assets/garden_guard_s5_sky/boss_1.png",
	"boss_2": "res://assets/garden_guard_s5_sky/boss_2.png",
	"boss_3": "res://assets/garden_guard_s5_sky/boss_3.png",
	"boss_4": "res://assets/garden_guard_s5_sky/boss_4.png",
	"mist": "res://assets/garden_guard_s5_sky/mist.png",
	"ship_00": "res://assets/garden_guard_s5_sky/ship_00.png",
	"ship_01": "res://assets/garden_guard_s5_sky/ship_01.png",
	"ship_02": "res://assets/garden_guard_s5_sky/ship_02.png",
	"ship_03": "res://assets/garden_guard_s5_sky/ship_03.png",
	"ship_04": "res://assets/garden_guard_s5_sky/ship_04.png",
	"ship_05": "res://assets/garden_guard_s5_sky/ship_05.png",
	"ship_06": "res://assets/garden_guard_s5_sky/ship_06.png",
	"ship_07": "res://assets/garden_guard_s5_sky/ship_07.png",
	"ship_08": "res://assets/garden_guard_s5_sky/ship_08.png",
	"ship_09": "res://assets/garden_guard_s5_sky/ship_09.png",
	"ship_10": "res://assets/garden_guard_s5_sky/ship_10.png",
	"ship_11": "res://assets/garden_guard_s5_sky/ship_11.png",
	"ship_12": "res://assets/garden_guard_s5_sky/ship_12.png",
	"terrain_0": "res://assets/garden_guard_s5_sky/terrain_0.png",
	"terrain_1": "res://assets/garden_guard_s5_sky/terrain_1.png",
	"terrain_2": "res://assets/garden_guard_s5_sky/terrain_2.png",
	"terrain_3": "res://assets/garden_guard_s5_sky/terrain_3.png",
	"terrain_4": "res://assets/garden_guard_s5_sky/terrain_4.png"
}
const FIELD := Battle.FIELD
# 敌方弹幕：暖色，带暗边；玩家火力：冷色与金色。
const BULLETS := [Color("ff8a3c"), Color("ff6fa8"), Color("ffc061"), Color("c08bff")]
const ITEMS := {"power": ["强化", Color("ffdb72")], "missile": ["导弹", Color("ffb892")],
	"laser": ["激光", Color("9af7ed")], "chain": ["闪电", Color("d0b6ff")],
	"wing": ["僚机", Color("abedaa")], "super": ["脉冲", Color("ffd998")]}
static var textures := {}
static var pellets: Array[ImageTexture] = []
static var radial: Array[ImageTexture] = []
var panel: Control
var font: Font
var reduced := false
var detail := 1.0
var load := 0

func _init(owner: Control, face: Font) -> void:
	panel = owner
	font = face
	if pellets.is_empty():
		bake_pellets()
	if radial.is_empty():
		bake_radial()

static func bake_pellets() -> void:
	for index in range(BULLETS.size()):
		var size := 40
		var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
		for y in range(size):
			for x in range(size):
				var p := Vector2(x + .5, y + .5) - Vector2(size, size) * .5
				if index == 2:
					p.y *= .84
				var distance := p.length()
				var tint: Color = BULLETS[index]
				tint = tint.lerp(Color("2a1220"), smoothstep(6.4, 8.2, distance))
				tint = tint.lerp(Color("fff6de"), 1.0 - smoothstep(1.4, 3.8, distance))
				var core := 1.0 - smoothstep(8.2, 9.2, distance)
				var halo := pow(maxf(0.0, 1.0 - distance / 16.0), 1.7) * .46
				tint.a = maxf(core, halo)
				image.set_pixel(x, y, tint)
		pellets.append(ImageTexture.create_from_image(image))

static func bake_radial() -> void:
	for index in range(3):
		var size := 64
		var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
		for y in range(size):
			for x in range(size):
				var p := Vector2(x + .5, y + .5) - Vector2(size, size) * .5
				var d := p.length() / (size * .5)
				var alpha := 0.0
				if index == 0:
					alpha = pow(maxf(0.0, 1.0 - d), 2.1)
				elif index == 1:
					alpha = pow(maxf(0.0, 1.0 - d), 4.0)
				else:
					alpha = smoothstep(.72, .98, d) * (1.0 - smoothstep(.98, 1.0, d))
				image.set_pixel(x, y, Color(1, 1, 1, alpha))
		radial.append(ImageTexture.create_from_image(image))

static func texture(id: String) -> Texture2D:
	if not textures.has(id):
		textures[id] = load(PATHS[id])
	return textures[id]

func glow(at: Vector2, extent: float, tint: Color, soft: bool = false) -> void:
	panel.draw_texture_rect(radial[1 if soft else 0],
		Rect2(at - Vector2(extent, extent), Vector2(extent, extent) * 2.0), false, tint)

func scene(theme: int, time: float) -> void:
	panel.draw_rect(Rect2(0, 0, 400, 610), Color("241e24"))
	panel.draw_rect(Rect2(5, 5, 390, 600), Color("5d4838"), false, 1)
	var backdrop := texture("terrain_%d" % clampi(theme, 0, 4))
	var offset := fposmod(time * 30, FIELD.size.y * 2)
	var top := FIELD.position.y + fposmod(offset, FIELD.size.y)
	patch(backdrop, Rect2(FIELD.position.x, top - FIELD.size.y, FIELD.size.x, FIELD.size.y), offset < FIELD.size.y)
	patch(backdrop, Rect2(FIELD.position.x, top, FIELD.size.x, FIELD.size.y), offset >= FIELD.size.y)
	panel.draw_rect(FIELD, Color(.09, .12, .15, .30 if theme != 3 else .18))
	# 中层云：低透明度漂移，速度低于地面图。
	for index in range(7):
		var x := 16.0 + fposmod(float(index) * 61.7 + time * (13.0 + float(index % 3) * 5.0), 372.0)
		var y := 84.0 + fposmod(float(index) * 79.3 + time * (26.0 if index % 2 == 0 else 38.0), FIELD.size.y - 20)
		var width := 74.0 + 16.0 * float(index % 3)
		var bounds := Rect2(x - width * .5, y - 24, width, 48)
		var clipped := bounds.intersection(FIELD)
		if clipped.has_area():
			var cloud := texture("mist")
			var scale_to_image := cloud.get_size() / bounds.size
			panel.draw_texture_rect_region(cloud, clipped,
				Rect2((clipped.position - bounds.position) * scale_to_image, clipped.size * scale_to_image),
				Color(.88, .95, 1.0, .16 if theme == 3 else .10))
	# 前景速度线：最快的层。
	for index in range(26):
		var speed := 120.0 + float(index % 9) * 22.0
		var p := Vector2(18.0 + fposmod(float(index) * 163.27 + time * 9.0, 363.0),
			70.0 + fposmod(float(index) * 71.25 + time * speed, FIELD.size.y - 8.0))
		panel.draw_line(p, p + Vector2(0, 4.0 + float(index % 5) * 3.0),
			Color(1, .92, .74, .10 + float(index % 3) * .03), 1, true)
	panel.draw_rect(FIELD, Color("ac8765"), false, 1)

func patch(image: Texture2D, target: Rect2, flip: bool) -> void:
	var cut := target.intersection(FIELD)
	if not cut.has_area():
		return
	var source := image.get_size() / target.size
	var from := (cut.position - target.position) * source
	if flip:
		from.y = image.get_height() - from.y - cut.size.y * source.y
		cut.size.y *= -1
	panel.draw_texture_rect_region(image, cut, Rect2(from, cut.size.abs() * source))

func title(value: String, at: Vector2, size: int, color: Color = Color("fff0cd"), centered: bool = false) -> void:
	if centered:
		at.x -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * .5
	panel.draw_string_outline(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(.09, .06, .07, .87))
	panel.draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func ship(id: String, p: Vector2, extent: Vector2, turn: float, tint: Color = Color.WHITE) -> void:
	var graphic := texture(id)
	var factor := minf(extent.x / graphic.get_width(), extent.y / graphic.get_height())
	var size := graphic.get_size() * factor
	panel.draw_set_transform(p, turn)
	panel.draw_texture_rect(graphic, Rect2(-size * .5, size), false, tint)
	panel.draw_set_transform(Vector2.ZERO)

func combat(run: RefCounted) -> void:
	detail = 1.0 if run.effects.live.size() < 64 else .55
	load = run.hostile.live.size() + run.friendly.live.size()
	for item in run.drops:
		var style: Array = ITEMS[item.kind]
		var p: Vector2 = item.p
		glow(p, 30, Color(style[1], .22))
		panel.draw_circle(p, 13, Color(.08, .14, .15, .9), true, -1, true)
		panel.draw_arc(p, 13, 0, TAU, 22, style[1], 2, true)
		panel.draw_arc(p, 19, run.clock * 2, run.clock * 2 + 2.8, 14, Color(style[1], .5), 1, true)
		title(str(style[0]), p + Vector2(0, 29), 11, style[1], true)
		panel.draw_circle(p, 4, style[1], true, -1, true)
	for enemy in run.enemies.live:
		draw_enemy(run, enemy)
	if run.cards != null and run.cards.event_state == "active":
		var previous := Vector2.INF
		for enemy in run.enemies.live:
			if not run.cards.marked(enemy): continue
			var center: Vector2 = enemy.p
			if not FIELD.has_point(center): continue
			var anchor := center + Vector2(0, -enemy.radius - 7)
			if anchor.y < FIELD.position.y + 7:
				anchor = center + Vector2(0, enemy.radius + 5)
			if previous.is_finite() and previous.distance_to(anchor) < 145:
				panel.draw_dashed_line(previous, anchor, Color("ffdf9190"), 1.3, 5)
			previous = anchor
			if run.cards.event_kind == "elite":
				var diamond := PackedVector2Array([anchor+Vector2(0,-7),anchor+Vector2(7,0),anchor+Vector2(0,7),
					anchor+Vector2(-7,0),anchor+Vector2(0,-7)])
				panel.draw_polyline(diamond, Color("351b31"), 5, true)
				panel.draw_polyline(diamond, Color("ffc49c"), 2.4, true)
			elif run.cards.event_kind == "squad":
				var mark := PackedVector2Array([anchor + Vector2(-6,-3), anchor + Vector2(0,1), anchor + Vector2(6,-3)])
				panel.draw_polyline(mark, Color("482530"), 4.2, true)
				panel.draw_polyline(mark, Color("ffec95"), 2.3, true)
	draw_boss(run)
	for bullet in run.friendly.live:
		draw_friendly(bullet, run)
	draw_pulse(run)
	for fx in run.effects.live:
		if fx.kind != "contact": draw_effect(fx)
	for laser in run.lasers:
		draw_laser(laser, run)
	draw_telegraph(run)
	for bullet in run.hostile.live:
		draw_hostile(bullet)
	draw_player(run)
	for fx in run.effects.live:
		if fx.kind == "contact": draw_effect(fx)
	draw_combo(run)

func draw_enemy(run: RefCounted, enemy: Dictionary) -> void:
	var p: Vector2 = enemy.p
	var radius: float = enemy.radius
	var elite: bool = enemy.elite
	var fade := 1.0
	if not enemy.armed:
		fade = clampf((p.y - FIELD.position.y + radius) / (radius * 1.6), .25, 1.0)
	var flame := Vector2(0, -radius - 4.0 - sin(run.clock * 42 + enemy.seed) * 3.0)
	panel.draw_line(p + Vector2(0, -radius * .5), p + flame, Color(.74, .92, 1.0, .30 * fade), 5, false)
	if elite:
		panel.draw_arc(p, radius + 6, 0, TAU, 26, Color(1, .58, .18, .22 * fade), 2, true)
		glow(p, radius * 2.2, Color(1, .55, .2, .10 * fade), true)
	var tint := Color(1.7, 1.55, 1.36) if enemy.flash > 0 else Color(1, 1, 1, fade)
	ship("ship_%02d" % (int(enemy.type) + 1), p, Vector2.ONE * (radius * 2.6), PI + enemy.turn, tint)
	if elite and enemy.hp < enemy.max_hp:
		var box := Rect2(p.x - 19, p.y - radius - 10, 38, 3)
		panel.draw_rect(box, Color("281918"))
		box.size.x *= float(enemy.hp) / float(enemy.max_hp)
		panel.draw_rect(box, Color("f4ac62"))

func draw_boss(run: RefCounted) -> void:
	if not run.phase in ["entry", "boss", "death"]:
		return
	var boss: int = run.config.boss
	var p: Vector2 = run.boss_position
	var extent: Vector2 = [Vector2(126, 111), Vector2(155, 133), Vector2(158, 153), Vector2(147, 130), Vector2(181, 171)][boss] * .94
	var fade := 1.0
	if run.phase == "death":
		fade = maxf(.0, 1.0 - run.phase_time * .34)
	var charge := .16 + .10 * sin(run.clock * 16) if run.pending_skill >= 0 else 0.0
	if run.boss_flash > 0:
		charge += .18
	if run.boss_vulnerable:
		glow(p, extent.x * .82, Color(1, .62, .28, .07 + charge * .10), true)
	ship("boss_%d" % boss, p, extent, sin(run.clock * 1.6) * .03,
		Color(1 + charge, 1 - charge * .55, 1 - charge, fade))
	if run.boss_vulnerable or run.boss_lock > 0:
		# 核心：随阶段变色，阶段切换时向外溢出。
		var core: Color = [Color("9ff2c0"), Color("ffd274"), Color("ff8a5f")][run.boss_phase - 1]
		var pulse := 1.0 + .12 * sin(run.clock * 6.0)
		glow(p + Vector2(0, 6), 20 * pulse, Color(core, .55))
		panel.draw_circle(p + Vector2(0, 6), 4.0 * pulse, Color(core, .92), true, -1, true)
		if run.boss_lock > 0:
			var t: float = 1.0 - float(run.boss_lock) / Tuning.BOSS_PHASE_LOCK
			for index in range(3):
				panel.draw_arc(p, extent.x * (.35 + .3 * index) * (1.0 + t * .5), 0, TAU, 40,
					Color(core, (1.0 - t) * .5), 3 - index, true)
	if run.boss_shield > 0 and run.phase == "boss":
		panel.draw_arc(p, run.boss_radius() * .72, run.clock * 2, run.clock * 2 + PI * 1.65,
			26, Color(1, .78, .39, run.boss_shield * 3.4), 2, true)

func draw_friendly(bullet: Dictionary, run: RefCounted) -> void:
	var p: Vector2 = bullet.p
	if not FIELD.grow(6).has_point(p):
		return
	var direction: Vector2 = bullet.v.normalized()
	match int(bullet.type):
		Battle.Cards.SHOT_LEAF:
			var n := direction.orthogonal()
			var ink := Color("b0e7d2") if bullet.returning else Color("d4ed9e")
			var leaf := PackedVector2Array([p+direction*12,p+direction*3+n*5,p-direction*8,p-direction*3-n*5,p+direction*12])
			panel.draw_colored_polygon(leaf, ink)
			panel.draw_polyline(leaf, Color("304638"), 1.4, true)
			panel.draw_line(p-direction*5, p+direction*9, Color("fff7d5"), 1.1, true)
			panel.draw_arc(p-direction*9, 7, direction.angle()+1.6, direction.angle()+4.67, 9, Color(ink,.61), 1.6,true)
		Battle.Cards.SHOT_POD:
			var n := direction.orthogonal()
			var pod := PackedVector2Array([p+direction*10,p+n*5,p-direction*6,p-n*5,p+direction*10])
			panel.draw_colored_polygon(pod, Color("ffce88"))
			panel.draw_polyline(pod, Color("613f41"), 2.2, true)
			panel.draw_line(p-direction*3,p+direction*6,Color("fff4c9"),2.0,true)
			panel.draw_line(p-n*3-direction*5,p+n*3-direction*5,Color("9bc8ab"),2.6,true)
			panel.draw_line(p-direction*7,p-direction*13,Color("ffd48f77"),1.7,true)
		Battle.Cards.SHOT_BANK:
			var n := direction.orthogonal()
			var ink := Color("b4f2ee") if bullet.bounced else Color("dfd9ff")
			var prism := PackedVector2Array([p+direction*9,p+n*4,p-direction*6,p-n*4,p+direction*9])
			panel.draw_line(p-direction*15,p-direction*3,Color(ink, .57),2.6,true)
			panel.draw_colored_polygon(prism, Color(ink, .89))
			panel.draw_polyline(prism, Color("50394a"), 1.3, true)
			panel.draw_line(p,p+direction*7,Color("fff7e4"),1.5,true)
		3:
			var n := direction.orthogonal()
			var tip := p + direction * 10
			panel.draw_polyline(PackedVector2Array([p - 3 * n, tip, p + 3 * n]), Color("443349"), 4.2, true)
			panel.draw_polyline(PackedVector2Array([p - 3 * n, tip, p + 3 * n]), Color("feebaf"), 1.9, true)
			panel.draw_line(p - direction * 8, tip, Color("92eeea"), 1.5)
		1:
			var accent := Color("ffc4b6") if bullet.source == "rocket" else Color("ffcf8a")
			var hist: Array = bullet.hist
			if hist.size() > 1:
				var points := PackedVector2Array()
				points.append(p)
				for point in hist.slice(0, 2):
					points.append(point)
				panel.draw_polyline(points, Color(.07, .10, .12, .30), 4.4, true)
				panel.draw_polyline(points, Color(1, .66, .30, .48), 2.2, true)
				panel.draw_polyline(points, Color(1, .93, .72, .80), 1.0, true)
			glow(p, 8.0, Color(1, .72, .38, .45), true)
			panel.draw_line(p - direction * 7.0, p + direction * 5.0, Color(.14, .10, .09, .55), 4.6, true)
			panel.draw_line(p - direction * 6.0, p + direction * 4.0, accent, 2.6, true)
			if bullet.source == "rocket":
				var n := direction.orthogonal()
				panel.draw_line(p - direction * 4 + n * 4, p + direction * 2, accent, 1.75, true)
				panel.draw_line(p - direction * 4 - n * 4, p + direction * 2, accent, 1.75, true)
			panel.draw_line(p - direction * 3.0, p + direction * 2.0, Color("fffdf2"), 1.2, true)
			panel.draw_circle(p - direction * 8.0, 1.6, Color(1, .82, .5, .9), true, -1, true)
		2:
			var dart := 9.0
			panel.draw_line(p + direction * dart, p - direction * 5.0, Color(.05, .11, .12, .65), 5, true)
			panel.draw_line(p + direction * dart, p - direction * 4.0, Color(.62, 1, .96, .92), 2.6, true)
			panel.draw_line(p + direction * (dart * .6), p - direction * 2.0, Color(1, 1, 1, .9), 1.2, true)
		_:
			var tier: int = clampi(run.power, 1, 6)
			var length := 11.0 + float(tier) * 2.6
			var width := 2.6 + float(tier) * .42
			var hot := Color("9bfbd0") if tier < 4 else Color("b4f6ff")
			panel.draw_line(p + direction * length, p - direction * 6.0, Color(.03, .09, .10, .42), width * 2.2, false)
			if load < 240:
				glow(p, 7.0 + float(tier) * 1.2, Color(hot, .30), true)
			panel.draw_line(p + direction * length, p - direction * 4.0, Color(hot, .95), width, false)
			panel.draw_line(p + direction * (length * .82), p, Color(1, 1, 1, .96), width * .42, false)
			if load < 240:
				panel.draw_circle(p + direction * length * .55, 2.0 + float(tier) * .14, Color(1, 1, 1, .9), true, -1, true)

func draw_hostile(bullet: Dictionary) -> void:
	var p: Vector2 = bullet.p
	if not FIELD.grow(6).has_point(p):
		return
	var tint: Color = BULLETS[clampi(int(bullet.type), 0, 3)]
	var radius := 4.4 if bullet.type < 2 else 5.8
	var direction: Vector2 = bullet.v.normalized()
	if bullet.type == 3 and Vector2(bullet.lock).is_finite() and (bullet.lock - p).dot(direction) > 0:
		var aim_at: Vector2 = bullet.lock
		panel.draw_dashed_line(p, aim_at, Color("6d2734c0"), 4, 8)
		panel.draw_dashed_line(p, aim_at, Color("ffd8b7d9"), 1.5, 8)
		panel.draw_arc(aim_at, 10, 0, TAU, 18, Color("491c2c"), 4, true)
		panel.draw_arc(aim_at, 10, 0, TAU, 18, Color("ffdab5"), 1.8, true)
		for offset in [Vector2(13,0),Vector2(-13,0),Vector2(0,13),Vector2(0,-13)]:
			panel.draw_line(aim_at + offset, aim_at + offset * .62, Color("ffdab5"), 2, true)
	if load < 240:
		var tail := direction * radius * 2.4
		panel.draw_line(p - tail, p, Color(tint, .52), radius * .9, false)
	if bullet.type == 2 and bullet.split > 0:
		var center := p + direction * 3
		var n := direction.orthogonal()
		var split_soon: bool = bullet.split - bullet.age <= .24
		var extent := 9.0 if split_soon else 6.8
		var diamond := PackedVector2Array([center + direction * extent, center + n * (extent * .75),
			center - direction * extent, center - n * (extent * .75), center + direction * extent])
		panel.draw_colored_polygon(diamond, Color("ffe4a6") if split_soon else Color("ffad70"))
		panel.draw_polyline(diamond, Color("442638"), 1.8, true)
		if split_soon:
			for angle in [-.26, .26]:
				var ray := direction.rotated(angle)
				panel.draw_line(center + ray * 11, center + ray * 26, Color("ffdeb5"), 2, true)
		return
	var extent := Vector2(radius + 7.0, (radius + 7.0) * (1.0 if bullet.type != 2 else .92))
	panel.draw_texture_rect(pellets[clampi(int(bullet.type), 0, 3)], Rect2(p - extent, extent * 2), false)

func draw_laser(laser: Dictionary, run: RefCounted) -> void:
	if laser.age < laser.warmup:
		return
	var area := Rect2(laser.x - laser.width * .5, laser.top, laser.width, FIELD.end.y - laser.top)
	if area.has_area():
		panel.draw_rect(area, Color(1, .32, .26, .30))
		panel.draw_rect(area.grow_individual(-area.size.x * .28, 0, -area.size.x * .28, 0), Color(1, .66, .46, .70))
		panel.draw_line(Vector2(laser.x, laser.top), Vector2(laser.x, FIELD.end.y), Color("fff0b7"), 3, true)
		for offset in [.22, .55, .82]:
			var y: float = laser.top + (FIELD.end.y - laser.top) * offset
			panel.draw_circle(Vector2(laser.x, y + fposmod(run.clock * 120, 40)), 4, Color(1, .92, .68, .55), true, -1, true)

func draw_player(run: RefCounted) -> void:
	var p: Vector2 = run.player
	if run.phase in ["lost", "crash"]:
		return
	# 地面阴影：与机体分离，体现高度。
	var shadow := p + Vector2(9.0 + run.bank * 24.0, 27)
	panel.draw_set_transform(shadow, 0.0, Vector2(1.15, .46))
	panel.draw_texture_rect(radial[0], Rect2(-19, -19, 38, 38), false, Color(.05, .06, .08, .30))
	panel.draw_set_transform(Vector2.ZERO)
	for side in [-1, 1]:
		var offset := p + Vector2(float(side) * 7.0, 13)
		var extra := sin(run.clock * 82 + float(side) * 2.1) * 4.0 if not reduced else 0.0
		var length := 12.0 + float(run.power) * 2.0 + extra
		glow(offset + Vector2(0, length * .35), 13, Color(.56, 1, .74, .22), true)
		var outer := PackedVector2Array([offset + Vector2(-4.0, 0), offset + Vector2(4.0, 0),
			offset + Vector2(1.4, length), offset + Vector2(-1.4, length)])
		panel.draw_colored_polygon(outer, Color(.46, .92, .70, .40))
		var inner := PackedVector2Array([offset + Vector2(-2.2, 0), offset + Vector2(2.2, 0),
			offset + Vector2(.8, length * .62), offset + Vector2(-.8, length * .62)])
		panel.draw_colored_polygon(inner, Color(1, .96, .76, .82))
		panel.draw_line(offset + Vector2(0, 1), offset + Vector2(0, length * .34),
			Color(1, 1, 1, .95), 2.0, true)
	if "wing" in run.weapons:
		for side in [-1, 1]:
			var wing := p + Vector2(float(side) * 34.0, 8 + sin(run.clock * 4.0 + float(side)) * 3.0)
			var burst := .55 + .45 * sin(run.clock * 38 + float(side))
			panel.draw_line(wing + Vector2(0, 10), wing + Vector2(0, 22 + burst * 8),
				Color(.6, .95, .92, .3), 4, true)
			ship("ship_02", wing, Vector2(22, 23), run.bank * .55, Color(.86, 1.06, 1.02))
	var alpha := 1.0
	if run.invincible > 0 and not reduced:
		alpha = .38 if int(run.clock * 16) % 2 == 0 else 1.0
	var tint := Color(1, 1, 1, alpha)
	if run.hurt_flash > 0:
		tint = Color(1.5, .82, .78, alpha)
	ship("ship_00", p, Vector2(46, 51), run.bank, tint)
	panel.draw_circle(p + Vector2(0, 2), 5.0, Color("173a35"), true, -1, true)
	panel.draw_circle(p + Vector2(0, 2), 2.4, Color("fbfff2"), true, -1, true)
	if run.cards != null and run.cards.shield > 0:
		for i in 6:
			var start := i * TAU / 6.0
			panel.draw_arc(p, 26, start + .07, start + .98, 9, Color("285047"), 4, true)
			panel.draw_arc(p, 26, start + .07, start + .98, 9, Color("acecc5"), 1.9, true)
		if "guard_pair" in run.cards.picks:
			panel.draw_arc(p, 31, .6, 2.54, 20, Color("fef3bf"), 1.5, true)
	elif run.invincible > 0 or run.pulse_age >= 0.0:
		var breathe := .45 + .2 * sin(run.clock * 9.0)
		panel.draw_arc(p, 29, 0, TAU, 34, Color(.66, 1, .9, breathe), 1.6, true)
	if run.hurt_flash > .1:
		panel.draw_arc(p, 28 + (0.5 - run.hurt_flash) * 130, 0, TAU, 30,
			Color(1, .72, .5, run.hurt_flash * .8), 2.2, true)

func draw_pulse(run: RefCounted) -> void:
	if run.pulse_age < 0.0:
		return
	var p: Vector2 = run.player
	var age: float = run.pulse_age
	var charge_end: float = Tuning.PULSE_CHARGE
	var sweep_at: float = charge_end + Tuning.PULSE_BURST
	if age < charge_end:
		var t := age / charge_end
		glow(p, 12 + t * 26, Color(1, 1, .82, .35 + t * .45))
		panel.draw_arc(p, 46 * (1.0 - t) + 7, 0, TAU, 32, Color(.92, 1, .76, .55 + t * .35), 3, true)
		for index in range(10):
			var angle := float(index) * .628 + age * 9.0
			var radius := 52.0 * (1.0 - t * .82)
			panel.draw_line(p + Vector2.from_angle(angle) * radius,
				p + Vector2.from_angle(angle) * (radius - 6.0), Color(1, 1, .88, .6), 2, true)
		return
	if age < sweep_at:
		var t := (age - charge_end) / Tuning.PULSE_BURST
		glow(p, 42 + t * 46, Color(1, 1, .94, .9 - t * .5))
		panel.draw_circle(p, 12 + t * 16, Color(1, 1, .96, .8 - t * .4), true, -1, true)
		for index in range(8):
			var angle := float(index) * .785
			panel.draw_line(p, p + Vector2.from_angle(angle) * (30 + t * 56), Color(1, 1, .9, .5), 3, true)
		return
	var radius: float = run.pulse_radius
	var sweep_end: float = sweep_at + Tuning.PULSE_SWEEP
	if age < sweep_end:
		var fade := 1.0 - clampf((age - sweep_at - Tuning.PULSE_SWEEP * .52) / (Tuning.PULSE_SWEEP * .48), 0.0, 1.0)
		# 外层柔和辉光 → 中层能量环 → 内层白亮边缘。
		panel.draw_arc(p, maxf(2.0, radius), 0, TAU, 52, Color(.72, 1, .86, .16 * fade), 13.0, true)
		panel.draw_arc(p, maxf(2.0, radius * .95), 0, TAU, 48, Color(.82, 1, .90, .52 * fade), 6.0, true)
		panel.draw_arc(p, maxf(2.0, radius * .89), 0, TAU, 44, Color(1, 1, .96, .92 * fade), 2.6, true)
		panel.draw_arc(p, maxf(1.0, radius * .62), 0, TAU, 40, Color(.90, 1, .96, .30 * fade), 2.0, true)
		glow(p, radius * .58, Color(1, 1, .92, .18 * fade), true)
		for index in range(16):
			var angle := float(index) * .3927 + age * 3.0
			var outer := radius * (.96 + .05 * sin(float(index) * 2.1))
			panel.draw_line(p + Vector2.from_angle(angle) * radius * .62,
				p + Vector2.from_angle(angle) * outer, Color(1, 1, .94, .26 * fade), 2, true)
		return
	var tail := 1.0 - clampf((age - sweep_end) / Tuning.PULSE_FADE, 0.0, 1.0)
	panel.draw_arc(p, maxf(2.0, radius * (1.0 + (1.0 - tail) * .16)), 0, TAU, 44,
		Color(.88, 1, .8, .34 * tail), 2, true)
	glow(p, 60 * tail + 12, Color(1, 1, .86, .12 * tail), true)

func draw_effect(fx: Dictionary) -> void:
	var p: Vector2 = fx.p
	var t: float = clampf(fx.age / fx.time, 0.0, 1.0)
	var tint: Color = fx.tint
	var fragments := int(round(11.0 * detail))
	match fx.kind:
		"short_beam":
			var tip := Vector2(p.x, FIELD.position.y)
			var a := (1.0 - t) * (.65 if reduced else 1.0)
			panel.draw_line(p, tip, Color(tint, .28 * a), fx.size * 2)
			panel.draw_line(p, tip, Color(tint, .84 * a), 4.4)
			panel.draw_line(p, tip, Color(1,1,1,a), 1.6)
		"pod_burst":
			var reach: float = fx.size * smoothstep(0.0,.69,t)
			var alpha := (1.0 - t) * .80
			panel.draw_arc(p, maxf(3.0, reach), 0, TAU, 32, Color(tint,alpha), 2.3, true)
			panel.draw_arc(p, maxf(2.0, reach*.77), 0, TAU, 25, Color("ffe7ac").lerp(Color(1,1,1,alpha),.62), 1.1, true)
			for petal in 6:
				var d := Vector2.from_angle(petal * TAU / 6 + .22)
				panel.draw_line(p+d*reach*.73, p+d*reach*.96, Color("fff0af").lerp(Color(1,1,1,alpha),.6), 1.8, true)
		"shock":
			panel.draw_arc(p, maxf(3.0, fx.size * t), 0, TAU, 34, Color(tint, pow(1.0 - t, 1.5) * .8), 3.0 - t * 2.0, true)
			panel.draw_arc(p, maxf(2.0, fx.size * t * .72), 0, TAU, 30, Color(tint, pow(1.0 - t, 2.0) * .5), 1.5, true)
		"ring":
			panel.draw_arc(p, maxf(2.0, fx.size * (1.0 - t) * .9 + 4.0), 0, TAU, 26, Color(tint, (1.0 - t) * .8), 2.4, true)
		"blast":
			var radius: float = fx.size * smoothstep(0.0, .58, t)
			glow(p, radius * .95, Color(tint, (1.0 - t) * .55))
			for index in range(fragments):
				var direction := Vector2.from_angle(float(index) * 2.399)
				var fragment := p + direction * radius * (.36 + float(index % 5) * .13)
				panel.draw_circle(fragment, maxf(1.0, (radius * .2 + 3.0) * (1.0 - t)),
					Color(tint.lerp(Color("b04a3d"), t * .7), (1.0 - t) * .78), true, -1, true)
				if index % 3 == 0:
					panel.draw_circle(fragment + Vector2(3, -10) * t, maxf(1.0, radius * .16 * t),
						Color(.13, .13, .16, (1.0 - t) * .55), true, -1, true)
			panel.draw_circle(p, maxf(1.0, radius * .5 * (1.0 - t)), Color(1, .93, .7, (1.0 - t) * .86), true, -1, true)
		"spark":
			for index in range(4):
				var direction := Vector2.from_angle(float(index) * 1.571 + p.x * .1)
				panel.draw_line(p + direction * fx.size * t, p + direction * fx.size * (.45 + t),
					Color(tint, 1.0 - t), 1.4, true)
			panel.draw_circle(p, maxf(1.0, 3.0 * (1.0 - t)), Color(1, 1, .94, 1.0 - t), true, -1, true)
		"muzzle":
			glow(p, fx.size * (1.0 - t * .3), Color(tint, (1.0 - t) * .7))
			panel.draw_circle(p, maxf(1.4, fx.size * .26 * (1.0 - t)), Color(1, 1, .94, (1.0 - t) * .8), true, -1, true)
		"chain":
			var points := PackedVector2Array([p])
			var axis: Vector2 = fx.end - p
			var normal := axis.normalized().orthogonal()
			for index in range(1, 8):
				points.append(p + axis * (float(index) / 8.0) + normal * sin(float(index) * 11.7 + t * 14.0) * 9.0)
			points.append(fx.end)
			panel.draw_polyline(points, Color(tint, (1.0 - t) * .55), 6, true)
			panel.draw_polyline(points, Color(1, 1, 1, 1.0 - t), 1.6, true)
			for index in range(2):
				var at: Vector2 = points[2 + index * 3]
				panel.draw_line(at, at + normal * (7.0 - float(index) * 4.0 + sin(t * 20) * 3.0), Color(tint, .7 * (1.0 - t)), 1.4, true)
				panel.draw_line(at, at - normal * (6.0 + float(index) * 3.0), Color(tint, .6 * (1.0 - t)), 1.4, true)
		"contact":
			var spread: float = fx.size * (.64 + t * .36)
			for i in 6:
				var direction := Vector2.from_angle(i * PI / 3.0 + .31)
				panel.draw_line(p + direction * spread * .45, p + direction * spread,
					Color("803734").lerp(Color(tint, 1.0 - t), .54), 4.6, true)
				panel.draw_line(p + direction * spread * .45, p + direction * spread,
					Color(tint, 1.0 - t), 1.8, true)
			panel.draw_circle(p, maxf(1.0, 3.0 * (1.0 - t)), Color("fff0cb"), true, -1, true)
		"hurt":
			panel.draw_arc(p, fx.size * t * .9, 0, TAU, 30, Color(tint, (1.0 - t) * .75), 3.0, true)
			for index in range(6):
				var direction := Vector2.from_angle(float(index) * 1.047 + .3)
				panel.draw_line(p + direction * fx.size * t * .5, p + direction * fx.size * t,
					Color(1, .86, .66, (1.0 - t) * .8), 2, true)
		"phase_ring":
			panel.draw_arc(p, fx.size * t, 0, TAU, 40, Color(tint, (1.0 - t) * .85), 4.0 - t * 2.0, true)
			for index in range(8):
				var direction := Vector2.from_angle(float(index) * .785)
				panel.draw_line(p + direction * fx.size * t * .5,
					p + direction * fx.size * (.72 + t * .3), Color(tint, (1.0 - t) * .5), 2, true)
		"pulse_core":
			glow(p, fx.size * (.4 + t * 1.2), Color(tint, (1.0 - t) * .9))
			panel.draw_circle(p, maxf(2.0, fx.size * .3 * (1.0 - t)), Color(1, 1, .98, (1.0 - t) * .9), true, -1, true)
		"fade":
			panel.draw_arc(p, fx.size * (.4 + t), 0, TAU, 12, Color(tint, (1.0 - t) * .7), 1.6, true)
			panel.draw_circle(p, maxf(1.0, 3.0 * (1.0 - t)), Color(tint, (1.0 - t) * .8), true, -1, true)
		_:
			panel.draw_circle(p, fx.size * (1.0 - t), Color(tint, 1.0 - t), true, -1, true)

func draw_telegraph(run: RefCounted) -> void:
	if run.pending_skill >= 0 and run.warning > 0:
		var skill: int = run.pending_skill
		if skill in [3, 13]:
			for lane in run.warning_lanes():
				var y: float = run.telegraph_origin().y
				var first: float = clampf(lane.x + lane.drift * lane.warmup, 30, 370)
				warn_lane(first, y, lane.width, run.clock, lane.drift * .34)
		elif skill in [0,7]:
			var source: Vector2 = run.telegraph_origin()
			for data in run.fan_sources(skill, source, run.aim):
				var start: Vector2 = data[0]
				for i in data[2]:
					var angle: float = data[1] + (i - (data[2] - 1) * .5) * data[3]
					var direction := Vector2.from_angle(angle)
					var length := minf(180, maxf(60, (FIELD.end.y - start.y) / maxf(.1, direction.y)))
					panel.draw_dashed_line(start, start + direction * length, Color(1,.75,.44,.60), 1.6, 6)
					panel.draw_circle(start + direction * 40, 2.2, Color("ffe4a1"))
		elif skill in [2,10]:
			var sign_rotation := -1 if skill == 2 else 1
			var p: Vector2 = run.telegraph_origin()
			var spin: float = 0.0 if reduced else run.warning * -3.0
			for i in 5:
				var angle: float = sign_rotation * (i * TAU / 5 + spin)
				var dir := Vector2.from_angle(angle)
				var head := p + dir * 49
				var tangent := dir.rotated(PI / 2 * sign_rotation)
				panel.draw_arc(p,49,angle-sign_rotation*.96, angle,18,Color("ffe29c"),2.1,true)
				panel.draw_colored_polygon(PackedVector2Array([head + tangent*7, head-dir*4, head+dir*4]), Color("ffdc8e"))
		else:
			var source: Vector2 = run.boss_position + Vector2(0, 22)
			var tight: float = 34.0 - run.warning * 15.0
			panel.draw_arc(source, maxf(6.0, tight), 0, TAU, 26, Color(1, .58, .34, .78), 2, true)
			panel.draw_line(source, source + Vector2.from_angle(run.aim) * 54, Color(1, .68, .4, .5), 2, true)
			panel.draw_circle(source, 4.0, Color(1, .7, .45, .8), true, -1, true)
	for laser in run.lasers:
		if laser.age < laser.warmup:
			var first: float = clampf(laser.x + laser.drift * (laser.warmup - laser.age), 30, 370)
			warn_lane(first, laser.top, laser.width, run.clock, laser.drift * .34)

func warn_lane(x: float, top: float, width: float, time: float, drift := 0.0) -> void:
	# 显示从预热结束到收束的扫过范围，碰撞仍由原判定点半径计算。双侧深描边在机械地景和最小窗口下也可辨。
	var end_x := clampf(x + drift, 30, 370)
	var left := minf(x, end_x) - width * .5
	var right := maxf(x, end_x) + width * .5
	var bottom: float = FIELD.end.y
	panel.draw_rect(Rect2(left, top, right-left, bottom-top), Color("ef4c3760"))
	for border in [left, right]:
		panel.draw_line(Vector2(border,top),Vector2(border,bottom),Color("402536cd"),3.5,true)
		panel.draw_line(Vector2(border,top),Vector2(border,bottom),Color("ffd177e0"),1.6,true)
	var middle := (left + right) * .5
	var radius := minf((right - left) * .38, 7.5)
	var offset := 0.0 if reduced else fposmod(time * 31, 44)
	for i in 9:
		var tip := Vector2(middle, top + 12 + offset + 44 * i)
		if tip.y >= bottom - 5: break
		var chevron := PackedVector2Array([tip + Vector2(-radius,-5),tip,tip + Vector2(radius,-5)])
		panel.draw_polyline(chevron,Color("642938d9"),4,true)
		panel.draw_polyline(chevron,Color("ffeca4"),2.1,true)

func draw_combo(run: RefCounted) -> void:
	if run.combo < 5:
		return
	var tier := 0
	for step in Tuning.COMBO_TIERS:
		if run.combo >= step:
			tier += 1
	var size := 15 + tier * 4
	var color: Color = [Color("ffe9a8"), Color("ffd274"), Color("ffb05f"), Color("ff8a52")][clampi(tier - 1, 0, 3)]
	var pop := clampf(run.chain_left / Tuning.COMBO_HOLD, 0.0, 1.0)
	var at := Vector2(28, 150 - (1.0 - pop) * 4.0)
	panel.draw_circle(at + Vector2(6, -size * .32), 2.0 + float(tier), Color(color, .85), true, -1, true)
	title("%d" % run.combo, at + Vector2(14, 0), size, color)
	title("连击", at + Vector2(15 + float(size) * .62 * float(len(str(run.combo))), 0), 10, Color(color, .8))
	if tier >= 3:
		panel.draw_arc(at + Vector2(6, -size * .32), 26 + 14 * (1.0 - pop), 0, TAU, 20, Color(color, pop * .4), 1.6, true)
