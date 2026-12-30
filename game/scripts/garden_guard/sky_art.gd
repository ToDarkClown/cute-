extends RefCounted

# 萝卜空战 V4 表现层：全部使用程序化几何与既有 24 张贴图，不新增美术资源。
# 新增六系主武器弹道/光束、雷电非吸附胶囊、黄金勋章、运输艇、升空加速与入场过场渲染。

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")
const Routes = preload("res://scripts/garden_guard/sky_routes.gd")
const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")
const Craft = preload("res://scripts/garden_guard/s8_craft_frame.gd")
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
const BULLETS := [Color("ff8a3c"), Color("ff6fa8"), Color("ffc061"), Color("c08bff")]
# [标签, 主题色, 是否主武器胶囊]
const ITEMS := {
	"spread": ["散射", Color("ff7a66"), true],
	"laser": ["激光", Color("7ef6ff"), true],
	"plasma": ["电浆", Color("d29cff"), true],
	"missile": ["飞弹", Color("ffb46e"), true],
	"blade": ["回刃", Color("8cf2a8"), true],
	"prism": ["棱镜", Color("c8ecff"), true],
	"wing": ["僚机", Color("abedaa"), false],
	"shield": ["护盾", Color("8fe3d0"), false],
	"life": ["1UP", Color("ff96b6"), false],
	"repair": ["1UP", Color("ff96b6"), false],
	"super": ["脉冲", Color("ffe07d"), false],
	"medal": ["勋章", Color("ffe866"), false],
	"power": ["强化", Color("ffdb72"), false],
	"chain": ["电浆", Color("d29cff"), true],
}
static var textures := {}
static var pellets: Array[ImageTexture] = []
static var radial: Array[ImageTexture] = []
var panel: Control
var font: Font
var reduced := false
var detail := 1.0
var load := 0
var frame_fever := 0.0
var frame_danger := 0.0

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

static func weapon_color(id: String) -> Color:
	var row: Array = ITEMS.get(id, ITEMS.spread)
	return row[1]

func glow(at: Vector2, extent: float, tint: Color, soft: bool = false) -> void:
	panel.draw_texture_rect(radial[1 if soft else 0],
		Rect2(at - Vector2(extent, extent), Vector2(extent, extent) * 2.0), false, tint)

func scene(theme: int, time: float) -> void:
	Craft.draw_teak_shell(panel, Rect2(0, 0, 400, 610), 14.0, 4.0, true)
	var backdrop := texture("terrain_%d" % clampi(theme, 0, 4))
	var offset := fposmod(time * 30, FIELD.size.y * 2)
	var top := FIELD.position.y + fposmod(offset, FIELD.size.y)
	patch(backdrop, Rect2(FIELD.position.x, top - FIELD.size.y, FIELD.size.x, FIELD.size.y), offset < FIELD.size.y)
	patch(backdrop, Rect2(FIELD.position.x, top, FIELD.size.x, FIELD.size.y), offset >= FIELD.size.y)
	# 用柔和低空薄雾带遮盖地形垂直镜像翻转接缝，同时提高前景弹幕反差。
	var seam_rect := Rect2(FIELD.position.x, top - 28.0, FIELD.size.x, 56.0).intersection(FIELD)
	if seam_rect.has_area():
		panel.draw_rect(seam_rect, Color(.10, .14, .19, .18))
	panel.draw_rect(FIELD, Color(.07, .11, .16, .34 if theme != 3 else .24))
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
	if not reduced:
		draw_theme_weather(theme, time)
	for index in range(26):
		var speed := 120.0 + float(index % 9) * 22.0
		var p := Vector2(18.0 + fposmod(float(index) * 163.27 + time * 9.0, 363.0),
			70.0 + fposmod(float(index) * 71.25 + time * speed, FIELD.size.y - 8.0))
		panel.draw_line(p, p + Vector2(0, 4.0 + float(index % 5) * 3.0),
			Color(1, .92, .74, .10 + float(index % 3) * .03), 1, true)
	Craft.draw_stage_well(panel, FIELD, 5.0, frame_fever, frame_danger, time, reduced)

func draw_theme_weather(theme: int, time: float) -> void:
	match clampi(theme, 0, 4):
		0:
			for i in range(10):
				var px := FIELD.position.x + fposmod(float(i) * 43.0 + time * 14.0 + sin(time + float(i)) * 10.0, FIELD.size.x)
				var py := FIELD.position.y + fposmod(float(i) * 59.0 + time * 32.0, FIELD.size.y)
				panel.draw_circle(Vector2(px, py), 1.8, Color("fff6d2", .32), true, -1, true)
		1:
			for i in range(8):
				var px := FIELD.position.x + fposmod(float(i) * 51.0 - time * 9.0, FIELD.size.x)
				var py := FIELD.position.y + fposmod(float(i) * 67.0 + time * 24.0, FIELD.size.y)
				panel.draw_circle(Vector2(px, py), 2.2, Color("ccf5b4", .24), true, -1, true)
		2:
			for i in range(8):
				var px := FIELD.position.x + fposmod(float(i) * 49.0 + time * 18.0, FIELD.size.x)
				var py := FIELD.position.y + fposmod(float(i) * 71.0 + time * 42.0, FIELD.size.y)
				panel.draw_line(Vector2(px, py), Vector2(px + 6, py + 2), Color("b8f0ff", .22), 1.2, true)
		3:
			var flash_pulse := pow(maxf(0.0, sin(time * .95) * sin(time * 7.3)), 14.0)
			if flash_pulse > .05:
				panel.draw_rect(FIELD, Color(.76, .86, 1.0, flash_pulse * .14))
			for i in range(14):
				var px := FIELD.position.x + fposmod(float(i) * 31.0 - time * 68.0, FIELD.size.x)
				var py := FIELD.position.y + fposmod(float(i) * 43.0 + time * 240.0, FIELD.size.y)
				panel.draw_line(Vector2(px, py), Vector2(px - 4.0, py + 14.0), Color("c4dcff", .22), 1.0, true)
		4:
			for i in range(12):
				var px := FIELD.position.x + fposmod(float(i) * 37.0 + sin(time * 2.2 + float(i)) * 12.0, FIELD.size.x)
				var py := FIELD.end.y - fposmod(float(i) * 47.0 + time * 52.0, FIELD.size.y)
				panel.draw_circle(Vector2(px, py), 1.6, Color("ffb366", .34), true, -1, true)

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
		draw_drop(run, item)
	for enemy in run.enemies.live:
		draw_enemy(run, enemy)
	if run.cards != null and run.cards.event_state == "active":
		draw_card_marks(run)
	draw_boss(run)
	draw_player_lasers(run)
	draw_plasma_arcs(run)
	for bullet in run.friendly.live:
		draw_friendly(bullet, run)
	draw_pulse(run)
	for fx in run.effects.live:
		if fx.kind != "contact":
			draw_effect(fx)
	for laser in run.lasers:
		draw_laser(laser, run)
	draw_telegraph(run)
	for bullet in run.hostile.live:
		draw_hostile(bullet)
	draw_player(run)
	for fx in run.effects.live:
		if fx.kind == "contact":
			draw_effect(fx)
	if run.hurt_flash > .02:
		var va := clampf(run.hurt_flash * .55, 0.0, .42)
		panel.draw_rect(FIELD.grow(-2.0), Color("f43f5e", va), false, 8.0)
	draw_arena_banner(run)
	draw_combo(run)

func draw_arena_banner(run: RefCounted) -> void:
	if run.banner_left <= 0.0 or run.banner.is_empty():
		return
	# 过关后由结算卡报喜，横幅不再从卡片后面透出来。
	if run.phase == "won":
		return
	var frac := clampf(run.banner_left / maxf(.1, run.banner_max), 0.0, 1.0)
	var alpha := minf(1.0, frac * 3.5) * minf(1.0, (1.0 - frac) * 7.5 + .25)
	var strip := Rect2(FIELD.position.x + 12, 224, FIELD.size.x - 24, 34)
	panel.draw_rect(strip, Color(.12, .08, .10, .82 * alpha))
	var accent := Color("ff7a6b", alpha) if ("巨型" in run.banner or "首领" in run.banner or "破裂" in run.banner) else Color("ffe082", alpha)
	panel.draw_line(strip.position, Vector2(strip.end.x, strip.position.y), accent, 2.0, true)
	panel.draw_line(Vector2(strip.position.x, strip.end.y), strip.end, accent, 2.0, true)
	title(run.banner, Vector2(FIELD.get_center().x, strip.position.y + 23), 15, Color(accent.r, accent.g, accent.b, alpha), true)

func draw_drop(run: RefCounted, item: Dictionary) -> void:
	var p: Vector2 = item.p
	if not FIELD.grow(4).has_point(p):
		return
	var kind := str(item.kind)
	if kind == "medal":
		var spin := maxf(.22, absf(cos(run.clock * 5.8 + float(item.born))))
		glow(p, 20, Color("ffe866", .24))
		panel.draw_set_transform(p, 0.0, Vector2(spin, 1.0))
		panel.draw_circle(Vector2.ZERO, 9.5, Color("6c4314"), true, -1, true)
		panel.draw_circle(Vector2.ZERO, 8.0, Color("f6c33c"), true, -1, true)
		panel.draw_arc(Vector2.ZERO, 8.0, 0, TAU, 18, Color("fff7c2"), 1.6, true)
		panel.draw_circle(Vector2.ZERO, 3.2, Color("fff8cf"), true, -1, true)
		panel.draw_set_transform(Vector2.ZERO)
		return
	var style: Array = ITEMS.get(kind, ITEMS.spread)
	var color: Color = style[1]
	var is_primary: bool = bool(style[2])
	var leaving: bool = int(item.get("bounces", 0)) >= 1 and p.y > FIELD.end.y - 105.0
	var blink := .55 + .45 * sin(run.clock * 16.0) if leaving and not reduced else 1.0
	var tint := Color(color.r, color.g, color.b, color.a * blink)
	glow(p, 26, Color(color, .20 * blink))
	if is_primary:
		# 六边形主武器胶囊：高亮辨识，与圆形辅助道具一眼区分。
		var hex := PackedVector2Array()
		for i in range(6):
			var a := float(i) * TAU / 6.0 - PI * .5
			hex.append(p + Vector2.from_angle(a) * 14.0)
		panel.draw_colored_polygon(hex, Color(.09, .12, .16, .92 * blink))
		hex.append(hex[0])
		panel.draw_polyline(hex, tint, 2.2, true)
		var is_same: bool = kind == run.weapon
		if is_same:
			panel.draw_arc(p, 18.0, run.clock * 3.0, run.clock * 3.0 + 4.0, 18, Color("fff7cc", .72 * blink), 1.6, true)
		draw_weapon_glyph(kind, p, tint)
	else:
		panel.draw_circle(p, 12.5, Color(.08, .14, .15, .90 * blink), true, -1, true)
		panel.draw_arc(p, 12.5, 0, TAU, 22, tint, 2.0, true)
		panel.draw_arc(p, 17.5, run.clock * 2.2, run.clock * 2.2 + 2.8, 14, Color(color, .48 * blink), 1.1, true)
		if kind in ["life", "repair"]:
			panel.draw_line(p + Vector2(-5, 0), p + Vector2(5, 0), tint, 2.4, true)
			panel.draw_line(p + Vector2(0, -5), p + Vector2(0, 5), tint, 2.4, true)
		else:
			panel.draw_circle(p, 4.0, tint, true, -1, true)
	title(str(style[0]), p + Vector2(0, 27), 11, tint, true)

func draw_weapon_glyph(kind: String, p: Vector2, color: Color) -> void:
	match kind:
		"spread":
			for a in [-.55, 0.0, .55]:
				var dir := Vector2.UP.rotated(a)
				panel.draw_line(p + dir * 2.0, p + dir * 8.0, color, 2.0, true)
		"laser":
			panel.draw_line(p + Vector2(0, -8), p + Vector2(0, 8), Color.WHITE, 2.2, true)
			panel.draw_line(p + Vector2(-4, -6), p + Vector2(-4, 6), color, 1.4, true)
			panel.draw_line(p + Vector2(4, -6), p + Vector2(4, 6), color, 1.4, true)
		"plasma":
			panel.draw_polyline(PackedVector2Array([p + Vector2(-3, 7), p + Vector2(2, 1),
				p + Vector2(-2, -2), p + Vector2(3, -8)]), color, 2.0, true)
		"missile":
			var tip := p + Vector2(0, -7)
			panel.draw_polyline(PackedVector2Array([p + Vector2(-4, 5), tip, p + Vector2(4, 5)]), color, 2.0, true)
			panel.draw_line(p + Vector2(0, -5), p + Vector2(0, 7), Color.WHITE, 1.5, true)
		"blade":
			panel.draw_arc(p, 6.2, -2.3, .8, 12, color, 2.4, true)
		"prism":
			var dia := PackedVector2Array([p + Vector2(0, -7), p + Vector2(6, 0),
				p + Vector2(0, 7), p + Vector2(-6, 0), p + Vector2(0, -7)])
			panel.draw_polyline(dia, color, 1.8, true)

func draw_player_lasers(run: RefCounted) -> void:
	if not run.beam_on or run.laser_rails.is_empty():
		return
	var shimmer := .88 + .12 * sin(run.clock * 48.0) if not reduced else 1.0
	var boost := 1.18 if run.overdrive > 0.0 else 1.0
	var bottom: float = run.player.y - 16.0
	for rail in run.laser_rails:
		var rx: float = float(rail.x)
		var w: float = float(rail.width) * boost
		var top: float = FIELD.position.y + 2.0
		if bottom <= top:
			continue
		var rect := Rect2(rx - w * .5, top, w, bottom - top)
		panel.draw_rect(rect, Color("43d8ff", .24 * shimmer))
		panel.draw_rect(Rect2(rx - w * .30, top, w * .60, bottom - top), Color("8ff9ff", .66 * shimmer))
		panel.draw_line(Vector2(rx, top), Vector2(rx, bottom), Color("ffffff", .94), maxf(2.0, w * .18), true)
		glow(Vector2(rx, bottom), w * .9, Color("9efcff", .52 * shimmer))
		if not reduced and bool(rail.core):
			for i in range(4):
				var y := bottom - fposmod(run.clock * 380.0 + float(i) * 110.0, maxf(20.0, bottom - top))
				panel.draw_line(Vector2(rx - w * .45, y), Vector2(rx + w * .45, y), Color("e4ffff", .55), 1.6, true)

func draw_plasma_arcs(run: RefCounted) -> void:
	if run.plasma_arcs.is_empty():
		return
	for arc in run.plasma_arcs:
		var from: Vector2 = arc.from
		var to: Vector2 = arc.to
		var t := clampf(float(arc.age) / maxf(.01, float(arc.time)), 0.0, 1.0)
		var alpha := (1.0 - t) * (.75 if reduced else 1.0)
		var w: float = float(arc.width)
		var axis := to - from
		var dist := axis.length()
		if dist < 4.0:
			continue
		var normal := axis.normalized().orthogonal()
		var pts := PackedVector2Array([from])
		var segs := 8
		for i in range(1, segs):
			var u := float(i) / float(segs)
			var bend := sin(u * PI) * 14.0 * sin(run.clock * 26.0 + u * 9.0 + from.x * .1)
			pts.append(from.lerp(to, u) + normal * bend)
		pts.append(to)
		panel.draw_polyline(pts, Color("38bdf8", .42 * alpha), w * 2.1, true)
		panel.draw_polyline(pts, Color("a5f3fc", .86 * alpha), w, true)
		panel.draw_polyline(pts, Color("ffffff", .94 * alpha), maxf(1.2, w * .38), true)
		glow(to, 12.0 * (1.0 - t * .5), Color("7dd3fc", .45 * alpha), true)

func draw_card_marks(run: RefCounted) -> void:
	var previous := Vector2.INF
	for enemy in run.enemies.live:
		if not run.cards.marked(enemy):
			continue
		var center: Vector2 = enemy.p
		if not FIELD.has_point(center):
			continue
		var anchor := center + Vector2(0, -enemy.radius - 7)
		if anchor.y < FIELD.position.y + 7:
			anchor = center + Vector2(0, enemy.radius + 5)
		if previous.is_finite() and previous.distance_to(anchor) < 145:
			panel.draw_dashed_line(previous, anchor, Color("ffdf9190"), 1.3, 5)
		previous = anchor
		if run.cards.event_kind == "elite":
			var diamond := PackedVector2Array([anchor + Vector2(0, -7), anchor + Vector2(7, 0),
				anchor + Vector2(0, 7), anchor + Vector2(-7, 0), anchor + Vector2(0, -7)])
			panel.draw_polyline(diamond, Color("351b31"), 5, true)
			panel.draw_polyline(diamond, Color("ffc49c"), 2.4, true)
		elif run.cards.event_kind == "squad":
			var mark := PackedVector2Array([anchor + Vector2(-6, -3), anchor + Vector2(0, 1), anchor + Vector2(6, -3)])
			panel.draw_polyline(mark, Color("482530"), 4.2, true)
			panel.draw_polyline(mark, Color("ffec95"), 2.3, true)

func draw_enemy(run: RefCounted, enemy: Dictionary) -> void:
	var p: Vector2 = enemy.p
	var radius: float = enemy.radius
	var elite: bool = enemy.elite
	var is_carrier: bool = bool(enemy.get("carrier", false))
	var is_ace: bool = bool(enemy.get("finale_ace", false))
	var has_cargo: bool = not str(enemy.get("cargo", "")).is_empty()
	var fade := 1.0
	if not enemy.armed:
		fade = clampf((p.y - FIELD.position.y + radius) / (radius * 1.6), .25, 1.0)
	if FIELD.has_point(p):
		var shadow := p + Vector2(10.0, 22.0)
		panel.draw_set_transform(shadow, 0.0, Vector2(1.05, .48))
		panel.draw_texture_rect(radial[0], Rect2(-radius, -radius, radius * 2.0, radius * 2.0), false, Color(.04, .06, .08, .28 * fade))
		panel.draw_set_transform(Vector2.ZERO)
	var flame := Vector2(0, -radius - 4.0 - sin(run.clock * 42 + enemy.seed) * 3.0)
	panel.draw_line(p + Vector2(0, -radius * .5), p + flame, Color(.74, .92, 1.0, .30 * fade), 5, false)
	if is_carrier:
		panel.draw_arc(p, radius + 7, 0, TAU, 28, Color("ffe278", .72), 2.2, true)
		glow(p, radius * 2.2, Color("ffdd72", .16), true)
	elif has_cargo:
		var pulse_r := radius + 5.5 + (1.5 * sin(run.clock * 10.0) if not reduced else 0.0)
		panel.draw_arc(p, pulse_r, 0, TAU, 24, Color("7ef6ff", .72 * fade), 2.0, true)
		glow(p, radius * 1.9, Color("9ef8ff", .16 * fade), true)
	elif is_ace:
		panel.draw_arc(p, radius + 8, 0, TAU, 28, Color("ff7a59", .58 * fade), 2.4, true)
		glow(p, radius * 2.5, Color("ff7849", .14 * fade), true)
	elif elite:
		panel.draw_arc(p, radius + 6, 0, TAU, 26, Color(1, .58, .18, .22 * fade), 2, true)
		glow(p, radius * 2.2, Color(1, .55, .2, .10 * fade), true)
	var tint := Color(1.7, 1.55, 1.36) if enemy.flash > 0 else (Color("ffe8a6") if is_carrier else (Color(1.12, 1.24, 1.26, fade) if has_cargo else Color(1, 1, 1, fade)))
	ship("ship_%02d" % (int(enemy.type) + 1), p, Vector2.ONE * (radius * 2.6), PI + enemy.turn, tint)
	if is_carrier:
		title("补给艇", p + Vector2(0, -radius - 11), 10, Color("ffe98a"), true)
	elif has_cargo and enemy.armed:
		title("补给", p + Vector2(0, -radius - 9), 9, Color("9cf8ff"), true)
	if (elite or is_carrier or is_ace) and enemy.hp < enemy.max_hp:
		var box := Rect2(p.x - 19, p.y - radius - 10, 38, 3)
		panel.draw_rect(box, Color("281918"))
		box.size.x *= clampf(float(enemy.hp) / maxf(1.0, float(enemy.max_hp)), 0.0, 1.0)
		panel.draw_rect(box, Color("ff8360") if is_ace else (Color("ffe078") if is_carrier else Color("f4ac62")))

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
	var b_shadow := p + Vector2(16.0, 32.0)
	panel.draw_set_transform(b_shadow, 0.0, Vector2(1.12, .52))
	panel.draw_texture_rect(radial[0], Rect2(-extent.x * .45, -extent.x * .45, extent.x * .90, extent.x * .90), false, Color(.04, .05, .08, .32 * fade))
	panel.draw_set_transform(Vector2.ZERO)
	ship("boss_%d" % boss, p, extent, sin(run.clock * 1.6) * .03,
		Color(1 + charge, 1 - charge * .55, 1 - charge, fade))
	if run.boss_vulnerable or run.boss_lock > 0:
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
	if not FIELD.grow(-2).has_point(p):
		return
	var direction: Vector2 = bullet.v.normalized() if bullet.v.length_squared() > .001 else Vector2.UP
	match int(bullet.type):
		Battle.SHOT_BLADE:
			var spin: float = float(bullet.get("spin", run.clock * 16.0))
			var ink := Color("7ef2a6") if not bullet.returning else Color("b8ffcf")
			glow(p, 11.0, Color(ink, .28), true)
			panel.draw_arc(p, 9.0, spin, spin + PI * 1.35, 14, Color("204731"), 5.0, true)
			panel.draw_arc(p, 9.0, spin, spin + PI * 1.35, 14, ink, 2.8, true)
			panel.draw_arc(p, 7.6, spin + .2, spin + PI * 1.15, 12, Color("f6fff4"), 1.2, true)
		Battle.SHOT_PRISM:
			var n := direction.orthogonal()
			var ink := Color("7ef8f4") if bullet.bounced else Color("cfeaff")
			var prism := PackedVector2Array([p + direction * 10, p + n * 4.5, p - direction * 6, p - n * 4.5, p + direction * 10])
			panel.draw_line(p - direction * 15, p - direction * 3, Color(ink, .55), 2.8, true)
			panel.draw_colored_polygon(prism, Color(ink, .92))
			panel.draw_polyline(prism, Color("3c5a74"), 1.3, true)
			panel.draw_line(p - direction * 2, p + direction * 8, Color("ffffff"), 1.5, true)
		Battle.SHOT_LANCE:
			panel.draw_line(p + direction * 18, p - direction * 12, Color("56d8ff", .45), 6.0, true)
			panel.draw_line(p + direction * 18, p - direction * 10, Color("c8f6ff", .95), 3.0, true)
			panel.draw_line(p + direction * 16, p - direction * 4, Color("ffffff"), 1.4, true)
		Battle.Cards.SHOT_LEAF:
			var n := direction.orthogonal()
			var ink := Color("b0e7d2") if bullet.returning else Color("d4ed9e")
			var leaf := PackedVector2Array([p + direction * 12, p + direction * 3 + n * 5, p - direction * 8, p - direction * 3 - n * 5, p + direction * 12])
			panel.draw_colored_polygon(leaf, ink)
			panel.draw_polyline(leaf, Color("304638"), 1.4, true)
			panel.draw_line(p - direction * 5, p + direction * 9, Color("fff7d5"), 1.1, true)
		Battle.Cards.SHOT_POD:
			var n := direction.orthogonal()
			var pod := PackedVector2Array([p + direction * 10, p + n * 5, p - direction * 6, p - n * 5, p + direction * 10])
			panel.draw_colored_polygon(pod, Color("ffce88"))
			panel.draw_polyline(pod, Color("613f41"), 2.2, true)
			panel.draw_line(p - direction * 3, p + direction * 6, Color("fff4c9"), 2.0, true)
		Battle.Cards.SHOT_BANK:
			var n := direction.orthogonal()
			var ink := Color("b4f2ee") if bullet.bounced else Color("dfd9ff")
			var prism := PackedVector2Array([p + direction * 9, p + n * 4, p - direction * 6, p - n * 4, p + direction * 9])
			panel.draw_line(p - direction * 15, p - direction * 3, Color(ink, .57), 2.6, true)
			panel.draw_colored_polygon(prism, Color(ink, .89))
			panel.draw_polyline(prism, Color("50394a"), 1.3, true)
		3:
			var n := direction.orthogonal()
			var tip := p + direction * 10
			panel.draw_polyline(PackedVector2Array([p - 3 * n, tip, p + 3 * n]), Color("443349"), 4.2, true)
			panel.draw_polyline(PackedVector2Array([p - 3 * n, tip, p + 3 * n]), Color("feebaf"), 1.9, true)
			panel.draw_line(p - direction * 8, tip, Color("92eeea"), 1.5)
		1:
			var accent := Color("7ee8fa") if bullet.source == "rocket" else Color("9ef5e8")
			var hist: Array = bullet.hist
			if hist.size() > 1:
				var points := PackedVector2Array()
				points.append(p)
				for point in hist.slice(0, 2):
					if FIELD.has_point(point):
						points.append(point)
				if points.size() > 1:
					panel.draw_polyline(points, Color(.05, .12, .16, .30), 4.2, true)
					panel.draw_polyline(points, Color(.38, .86, .98, .44), 2.0, true)
					panel.draw_polyline(points, Color(.88, .98, 1.0, .75), 1.0, true)
			glow(p, 7.5, Color(.46, .92, 1.0, .34), true)
			panel.draw_line(p - direction * 7.0, p + direction * 5.0, Color(.06, .14, .18, .55), 4.4, true)
			panel.draw_line(p - direction * 6.0, p + direction * 4.0, accent, 2.5, true)
			panel.draw_line(p - direction * 3.0, p + direction * 2.0, Color("f4ffff"), 1.2, true)
			panel.draw_circle(p - direction * 8.0, 1.5, Color(.66, .96, 1.0, .82), true, -1, true)
		2:
			var dart := 9.0
			panel.draw_line(p + direction * dart, p - direction * 5.0, Color(.05, .11, .12, .65), 5, true)
			panel.draw_line(p + direction * dart, p - direction * 4.0, Color(.62, 1, .96, .92), 2.6, true)
			panel.draw_line(p + direction * (dart * .6), p - direction * 2.0, Color(1, 1, 1, .9), 1.2, true)
		_:
			var tier: int = clampi(run.power, 1, 5)
			var length := 10.0 + float(tier) * 2.0
			var width := 2.4 + float(tier) * .32
			var cool := Color("5ef0d4") if run.overdrive <= 0.0 else Color("9cfcff")
			panel.draw_line(p + direction * length, p - direction * 5.0, Color(.05, .16, .18, .46), width * 2.0, false)
			if load < 240:
				glow(p, 6.0 + float(tier) * 1.0, Color(cool, .24), true)
			panel.draw_line(p + direction * length, p - direction * 4.0, Color(cool, .82), width, false)
			panel.draw_line(p + direction * (length * .82), p, Color("f4ffff", .90), width * .42, false)

func draw_hostile(bullet: Dictionary) -> void:
	var p: Vector2 = bullet.p
	if not FIELD.grow(4).has_point(p):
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
		for offset in [Vector2(13, 0), Vector2(-13, 0), Vector2(0, 13), Vector2(0, -13)]:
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
	if run.phase in ["lost", "crash", "won"] or run.respawn_state == "explode":
		return
	var fly_in: bool = run.phase == "enter_fly" or run.respawn_state == "fly_in"
	var transit: bool = fly_in or run.phase == "exit_fly"
	if not FIELD.grow(56).has_point(p):
		return
	if FIELD.has_point(p):
		var shadow := p + Vector2(9.0 + run.bank * 24.0, 27)
		panel.draw_set_transform(shadow, 0.0, Vector2(1.15, .46))
		panel.draw_texture_rect(radial[0], Rect2(-19, -19, 38, 38), false, Color(.05, .06, .08, .30))
		panel.draw_set_transform(Vector2.ZERO)
	var boost_extra := 32.0 if run.phase == "exit_fly" else (18.0 if fly_in else 0.0)
	for side in [-1, 1]:
		var offset := p + Vector2(float(side) * 7.0, 13)
		var extra := sin(run.clock * 82 + float(side) * 2.1) * 4.0 if not reduced else 0.0
		var length := 12.0 + float(run.power) * 2.2 + extra + boost_extra
		var flame_tint := Color(.54, .94, 1.0, .34) if transit else Color(.56, 1, .74, .22)
		glow(offset + Vector2(0, length * .35), 14 + boost_extra * .3, flame_tint, true)
		var outer := PackedVector2Array([offset + Vector2(-4.2, 0), offset + Vector2(4.2, 0),
			offset + Vector2(1.4, length), offset + Vector2(-1.4, length)])
		panel.draw_colored_polygon(outer, Color(.46, .92, 1.0, .55) if transit else Color(.46, .92, .70, .40))
		var inner := PackedVector2Array([offset + Vector2(-2.2, 0), offset + Vector2(2.2, 0),
			offset + Vector2(.8, length * .62), offset + Vector2(-.8, length * .62)])
		panel.draw_colored_polygon(inner, Color(1, .98, .82, .88))
		panel.draw_line(offset + Vector2(0, 1), offset + Vector2(0, length * .38),
			Color(1, 1, 1, .95), 2.0, true)
	if run.wing_count > 0:
		var offsets: Array = [-30.0] if run.wing_count == 1 else [-34.0, 34.0]
		for ox in offsets:
			var side_f := signf(float(ox))
			var wing := p + Vector2(float(ox), 8 + sin(run.clock * 4.0 + side_f) * 3.0)
			var burst := .55 + .45 * sin(run.clock * 38 + side_f)
			panel.draw_line(wing + Vector2(0, 7), wing + Vector2(0, 17 + burst * 6),
				Color(.46, .95, 1.0, .42), 3.2, true)
			# 专属迷你萝卜无人僚机（告别复用敌机 ship_02 贴图，一眼区分友方僚机）。
			panel.draw_set_transform(wing, run.bank * .55)
			var pod := PackedVector2Array([Vector2(0, -10), Vector2(8.5, 4), Vector2(3.5, 8), Vector2(-3.5, 8), Vector2(-8.5, 4)])
			panel.draw_colored_polygon(pod, Color("e6f8f5"))
			panel.draw_polyline(PackedVector2Array([pod[0], pod[1], pod[2], pod[3], pod[4], pod[0]]), Color("1f4f5c"), 1.6, true)
			panel.draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(3.2, 4), Vector2(-3.2, 4)]), Color("f28b38"))
			panel.draw_circle(Vector2(0, 5.5), 2.4, Color("6ec24f"), true, -1, true)
			panel.draw_set_transform(Vector2.ZERO)
	var alpha := 1.0
	var blinking: bool = (run.invincible > 0.0 and run.phase != "exit_fly") or run.respawn_state == "fly_in"
	if blinking:
		if not reduced:
			var freq := 24.0 if (run.invincible > 0.0 and run.invincible < 0.75) else 14.0
			alpha = .20 if int(run.clock * freq) % 2 == 0 else 1.0
		else:
			alpha = .65 + .30 * sin(run.clock * 5.0)
	var tint := Color(1, 1, 1, alpha)
	if run.hurt_flash > 0:
		tint = Color(1.5, .82, .78, alpha)
	elif run.overdrive > 0.0:
		tint = Color(1.16, 1.10, .92, alpha)
	ship("ship_00", p, Vector2(46, 51), run.bank, tint)
	if not transit:
		panel.draw_circle(p, 5.2, Color("103a42"), true, -1, true)
		panel.draw_circle(p, 2.7, Color("fbfff2"), true, -1, true)
		panel.draw_arc(p, 5.2, 0, TAU, 18, Color("7ef6ff", .85), 1.3, true)
	if run.overdrive > 0.0 and not transit:
		var aura := .45 + .25 * sin(run.clock * 14.0)
		panel.draw_arc(p, 32, run.clock * 3.0, run.clock * 3.0 + TAU * .75, 30, Color("ffe37c", aura), 2.4, true)
	if run.shield > 0 or (run.cards != null and run.cards.shield > 0):
		for i in 6:
			var start := i * TAU / 6.0
			panel.draw_arc(p, 26, start + .07, start + .98, 9, Color("285047"), 4, true)
			panel.draw_arc(p, 26, start + .07, start + .98, 9, Color("acecc5"), 1.9, true)
		if run.shield >= 2 or (run.cards != null and "guard_pair" in run.cards.picks):
			panel.draw_arc(p, 31, .4, 2.74, 22, Color("fef3bf"), 1.7, true)
	if blinking or run.pulse_age >= 0.0:
		var breathe := .55 + .35 * sin(run.clock * 12.0)
		panel.draw_arc(p, 30, 0, TAU, 36, Color("8ff8ff", breathe), 2.2, true)
		panel.draw_arc(p, 24, run.clock * 4.0, run.clock * 4.0 + PI * 1.25, 20, Color("fff3bf", breathe * .85), 1.6, true)
	if run.hurt_flash > .06:
		panel.draw_arc(p, 28 + (0.5 - run.hurt_flash) * 130, 0, TAU, 30,
			Color(1, .52, .45, minf(1.0, run.hurt_flash * 1.1)), 2.5, true)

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
		"debris":
			var spread_r: float = fx.size * (1.0 - pow(1.0 - t, 2.2))
			var fade := 1.0 - t
			for i in range(8):
				var angle := float(i) * (TAU / 8.0) + .35
				var dist := spread_r * (.62 + float(i % 3) * .22)
				var shard_p := p + Vector2.from_angle(angle) * dist + Vector2(0, t * t * 28.0)
				var spin := angle + t * (9.0 if i % 2 == 0 else -10.5)
				var dir := Vector2.from_angle(spin)
				var n := dir.orthogonal()
				var sz := (5.5 + float(i % 3) * 1.8) * (.45 + fade * .55)
				var plate := PackedVector2Array([shard_p + dir * sz, shard_p + n * (sz * .55),
					shard_p - dir * sz, shard_p - n * (sz * .55)])
				var col := Color("ffba6b").lerp(Color("4a2824"), t * .75)
				panel.draw_colored_polygon(plate, Color(col, fade * .95))
				if i % 2 == 0:
					panel.draw_circle(shard_p - dir * (sz + 3.0), maxf(1.2, 3.8 * fade),
						Color(.16, .14, .16, fade * .52), true, -1, true)
		"graze":
			var r: float = fx.size * (.4 + t * .9)
			panel.draw_arc(p, r, 0, TAU, 12, Color(tint, (1.0 - t) * .85), 1.6, true)
			panel.draw_circle(p, maxf(1.0, 2.6 * (1.0 - t)), Color(1, 1, 1, 1.0 - t), true, -1, true)
		"short_beam":
			var tip := Vector2(p.x, FIELD.position.y)
			var a := (1.0 - t) * (.65 if reduced else 1.0)
			panel.draw_line(p, tip, Color(tint, .28 * a), fx.size * 2)
			panel.draw_line(p, tip, Color(tint, .84 * a), 4.4)
			panel.draw_line(p, tip, Color(1, 1, 1, a), 1.6)
		"pod_burst":
			var reach: float = fx.size * smoothstep(0.0, .69, t)
			var alpha := (1.0 - t) * .80
			panel.draw_arc(p, maxf(3.0, reach), 0, TAU, 32, Color(tint, alpha), 2.3, true)
			panel.draw_arc(p, maxf(2.0, reach * .77), 0, TAU, 25, Color("ffe7ac").lerp(Color(1, 1, 1, alpha), .62), 1.1, true)
			for petal in 6:
				var d := Vector2.from_angle(petal * TAU / 6 + .22)
				panel.draw_line(p + d * reach * .73, p + d * reach * .96, Color("fff0af").lerp(Color(1, 1, 1, alpha), .6), 1.8, true)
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
		elif skill in [0, 7]:
			var source: Vector2 = run.telegraph_origin()
			for data in run.fan_sources(skill, source, run.aim):
				var start: Vector2 = data[0]
				for i in data[2]:
					var angle: float = data[1] + (i - (data[2] - 1) * .5) * data[3]
					var direction := Vector2.from_angle(angle)
					var length := minf(180, maxf(60, (FIELD.end.y - start.y) / maxf(.1, direction.y)))
					panel.draw_dashed_line(start, start + direction * length, Color(1, .75, .44, .60), 1.6, 6)
					panel.draw_circle(start + direction * 40, 2.2, Color("ffe4a1"))
		elif skill in [2, 10]:
			var sign_rotation := -1 if skill == 2 else 1
			var p: Vector2 = run.telegraph_origin()
			var spin: float = 0.0 if reduced else run.warning * -3.0
			for i in 5:
				var angle: float = sign_rotation * (i * TAU / 5 + spin)
				var dir := Vector2.from_angle(angle)
				var head := p + dir * 49
				var tangent := dir.rotated(PI / 2 * sign_rotation)
				panel.draw_arc(p, 49, angle - sign_rotation * .96, angle, 18, Color("ffe29c"), 2.1, true)
				panel.draw_colored_polygon(PackedVector2Array([head + tangent * 7, head - dir * 4, head + dir * 4]), Color("ffdc8e"))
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
	var end_x := clampf(x + drift, 30, 370)
	var left := minf(x, end_x) - width * .5
	var right := maxf(x, end_x) + width * .5
	var bottom: float = FIELD.end.y
	panel.draw_rect(Rect2(left, top, right - left, bottom - top), Color("ef4c3760"))
	for border in [left, right]:
		panel.draw_line(Vector2(border, top), Vector2(border, bottom), Color("402536cd"), 3.5, true)
		panel.draw_line(Vector2(border, top), Vector2(border, bottom), Color("ffd177e0"), 1.6, true)
	var middle := (left + right) * .5
	var radius := minf((right - left) * .38, 7.5)
	var offset := 0.0 if reduced else fposmod(time * 31, 44)
	for i in 9:
		var tip := Vector2(middle, top + 12 + offset + 44 * i)
		if tip.y >= bottom - 5:
			break
		var chevron := PackedVector2Array([tip + Vector2(-radius, -5), tip, tip + Vector2(radius, -5)])
		panel.draw_polyline(chevron, Color("642938d9"), 4, true)
		panel.draw_polyline(chevron, Color("ffeca4"), 2.1, true)

func draw_combo(run: RefCounted) -> void:
	var y_next := 150.0
	if run.combo >= 5:
		var tier := 0
		for step in Tuning.COMBO_TIERS:
			if run.combo >= step:
				tier += 1
		var size := 15 + tier * 4
		var color: Color = [Color("ffe9a8"), Color("ffd274"), Color("ffb05f"), Color("ff8a52")][clampi(tier - 1, 0, 3)]
		var pop := clampf(run.chain_left / Tuning.COMBO_HOLD, 0.0, 1.0)
		var at := Vector2(28, y_next - (1.0 - pop) * 4.0)
		panel.draw_circle(at + Vector2(6, -size * .32), 2.0 + float(tier), Color(color, .85), true, -1, true)
		title("%d" % run.combo, at + Vector2(14, 0), size, color)
		title("连击", at + Vector2(15 + float(size) * .62 * float(len(str(run.combo))), 0), 10, Color(color, .8))
		if tier >= 3:
			panel.draw_arc(at + Vector2(6, -size * .32), 26 + 14 * (1.0 - pop), 0, TAU, 20, Color(color, pop * .4), 1.6, true)
		y_next += 24.0
	if run.medal_chain >= 2 and run.phase in ["waves", "finale", "boss"]:
		title("勋章 ×%d" % run.medal_chain, Vector2(28, y_next), 12, Color("ffe866"))
