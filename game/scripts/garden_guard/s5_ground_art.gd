extends RefCounted
## Ground-level markers and the granary. Pads and facility sockets are built
## from the same meadow material as the ground so they sit in the terrain
## instead of floating on it; selection and hover stay separate from the art.

const Anchor=preload("res://scripts/garden_guard/s5_scene_anchor.gd")
const ENTRY_CHEVRON_SIZE := Vector2(20,24)
const PAD_SIZE := Vector2(76, 60)
const FACILITY_RIM_RADIUS := 17.6
static var art: RefCounted
static var entry_chevron: Texture2D
static var facility_glow: GradientTexture2D
static var pad_cache: Texture2D
static var stone_cache: Texture2D

static func tex(alias: String) -> Texture2D:
	return art.texture(alias) if art != null else null

static func pad_texture() -> Texture2D:
	if pad_cache == null:
		pad_cache = tex("s5_scene_pad_grass")
	return pad_cache

static func oval(canvas: CanvasItem, at: Vector2, radii: Vector2, tint: Color) -> void:
	canvas.draw_set_transform(at,0.0,radii/radii.x)
	canvas.draw_circle(Vector2.ZERO,radii.x,tint,true,-1,true)
	canvas.draw_set_transform(Vector2.ZERO)

## Deterministic per-spot jitter so no two pads share the same rim.
static func spot_noise(p: Vector2, index: int) -> float:
	var value := sin(p.x * 12.9898 + p.y * 78.233 + float(index) * 37.719) * 43758.5453
	return fposmod(value, 1.0)

## Trodden ground where a guardian can stand. Built from overlapping soft discs
## instead of one textured circle: the round patch edge was the reason a pad
## read as a mud pit sitting on the meadow.
static func pad_ground(canvas: CanvasItem, p: Vector2, raised: bool, material: Dictionary = {}) -> void:
	var soft := Anchor.soft_shadow()
	var contact := Anchor.contact_shadow()
	# Contact shade first: a broken ring of dry soil, then the compacted centre.
	_soft_disc(canvas, p + Vector2(1, 5), Vector2(46, 29), Color("585a36"), .26, soft)
	_soft_disc(canvas, p + Vector2(0, 1), Vector2(36, 22), Color(material.get("soil", "#9c8f62")), .52, contact)
	_soft_disc(canvas, p + Vector2(-3, -3), Vector2(25, 15), Color(material.get("soil_light", "#b9aa7c")), .40, contact)
	# A thin dark rim seats the trodden patch in the meadow. Without it the soft
	# discs have no edge and the pad reads as a fog blob instead of ground.
	canvas.draw_set_transform(p + Vector2(0, 1), 0.0, Vector2(1, .62))
	canvas.draw_arc(Vector2.ZERO, 36.0, 0.0, TAU, 44, Color(.26, .24, .15, .20), 1.6, true)
	canvas.draw_set_transform(Vector2.ZERO)
	if raised:
		_soft_disc(canvas, p + Vector2(2, 8), Vector2(41, 26), Color("4e5333"), .20, soft)
		_soft_disc(canvas, p, Vector2(30, 17), Color("a2956a"), .44, contact)
	# Flat field stones ring the spot, spaced and sized irregularly so the cue
	# reads as part of the terrain instead of a repeated UI badge.
	var stones := tex("s5_scene_prop_stones")
	if stones:
		var count := 5 if not raised else 7
		for i in range(count):
			var angle := TAU * float(i) / float(count) + .42 + (spot_noise(p, i) - .5) * .40
			var reach := 1.0 + (spot_noise(p, i + 7) - .5) * .18
			var at := p + Vector2(cos(angle), sin(angle) * .60) * Vector2(32.0, 20.0) * reach
			var size := (9.5 if not raised else 13.0) * (.82 + spot_noise(p, i + 13) * .5)
			canvas.draw_texture_rect(stones, Rect2(at - Vector2(size * .5, size * .58), Vector2(size, size)), false,
				Color(1.0, .98, .92, .52 + spot_noise(p, i + 3) * .18))
	# Grass and the odd flower grow over the rim, breaking the silhouette so the
	# pad merges with the field instead of ending on a clean ellipse.
	var tuft := tex(material.get("tuft", "s5_scene_grass_tuft"))
	if tuft:
		for i in range(5 if not raised else 3):
			var angle2 := TAU * (float(i) + .55) / (5.0 if not raised else 3.0) + spot_noise(p, i + 21) * .9
			var at2 := p + Vector2(cos(angle2), sin(angle2) * .58) * Vector2(33.0, 21.0) * (1.0 + (spot_noise(p, i + 31) - .5) * .26)
			var height := (14.0 if not raised else 12.0) * (.82 + spot_noise(p, i + 29) * .5)
			canvas.draw_texture_rect(tuft, Rect2(at2 - Vector2(height * .5, height * .80), Vector2(height, height)),
				false, Color(1, 1, 1, .72))
	var flowers := tex(material.get("flower", "s5_scene_flower_patch"))
	if flowers and not raised:
		for i in range(2):
			if spot_noise(p, i + 41) < .46:
				continue
			var angle3 := TAU * spot_noise(p, i + 47) + .9
			var at3 := p + Vector2(cos(angle3), sin(angle3) * .58) * Vector2(26.0, 16.0)
			canvas.draw_texture_rect(flowers, Rect2(at3 - Vector2(7, 8), Vector2(14, 16)), false, Color(1, 1, 1, .82))
static func pad_hint(canvas: CanvasItem, p: Vector2, selected: bool, hover: float, pulse: float, blocked: bool, hint: bool) -> void:
	# Deployable hint: a cool breath and a broken ring, never a filled plate.
	if not hint:
		return
	var breath := .5 - .5 * cos(TAU * pulse) if pulse >= 0.0 else .35
	# The hint has to survive on top of a mid-green meadow: a saturated teal
	# turns into grey there, so the ring leans almost white and only the motes
	# carry the cool colour.
	var light := Color("e9fbf6").lerp(Color("a8f2ff"), clampf(hover, 0.0, 1.0))
	var idle := (.42 + .10 * breath) if not blocked else 0.0
	var alpha := lerpf(idle, .56 + .16 * breath, hover)
	if alpha > 0.004:
		# The breath stays inside the trodden patch: a disc wider than the soil
		# is what turned the old marker into a glowing plate.
		_soft_disc(canvas, p + Vector2(0, -1), Vector2(23, 14.5), light, alpha * .42, Anchor.soft_shadow())
		canvas.draw_set_transform(p, 0.0, Vector2(1, .62))
		var segs := 12 if hover > 0.05 else 6
		for i in range(segs):
			var from := TAU * float(i) / float(segs) + breath * .10
			canvas.draw_arc(Vector2.ZERO, 29.0, from, from + (12.0 / float(segs)) * .12, 6, Color(light, alpha * .95), 2.0, true)
		canvas.draw_set_transform(Vector2.ZERO)
		for i in range(4):
			var phase := fposmod(breath + float(i) * .27, 1.0)
			var at4 := p + Vector2(cos(float(i) * 2.1) * 12.0, -3.0 - phase * 14.0)
			canvas.draw_circle(at4, 1.3 + hover * .7, Color("8fe8ff", alpha * (1.0 - phase) * 1.8), true, -1, true)
	if blocked:
		canvas.draw_set_transform(p, 0.0, Vector2(1, .62))
		for i in range(8):
			var from2 := TAU * float(i) / 8.0
			canvas.draw_arc(Vector2.ZERO, 29.0, from2, from2 + .26, 6, Color("c07a63", .40), 1.8, true)
		canvas.draw_set_transform(Vector2.ZERO)
	if selected:
		canvas.draw_set_transform(p, 0.0, Vector2(1, .63))
		canvas.draw_arc(Vector2.ZERO, 40, 0, TAU, 56, Color(.34, .46, .30, .52), 2.2, true)
		canvas.draw_arc(Vector2.ZERO, 34, 0, TAU, 56, Color("fff3d2", .58), 1.4, true)
		canvas.draw_set_transform(Vector2.ZERO)

## Soft-edged ellipse used for every shadow and soil patch on the ground plane.
static func _soft_disc(canvas: CanvasItem, at: Vector2, radii: Vector2, tint: Color, alpha: float, texture: Texture2D) -> void:
	if texture == null or alpha <= 0.003:
		return
	canvas.draw_texture_rect(texture, Rect2(at - radii, radii * 2.0), false, Color(tint, clampf(alpha, 0.0, 1.0)))

static func facility_marker(canvas: CanvasItem, point: Vector2, texture: Texture2D, hover: float, pulse: float) -> void:
	var scale := 1.0 + .07 * hover
	var empty := texture == null
	var breath := .5 - .5 * cos(TAU * pulse) if empty and pulse >= 0.0 else 0.0
	var light := Color("afe1d7").lerp(Color("4ae3ff"), hover)
	# Blue breath stays as the project's facility language, but sits low.
	var halo := lerpf(.04 + .10 * breath, .62, hover)
	var glow_size := Vector2.ONE * (50.0 + 8.0 * hover)
	canvas.draw_texture_rect(facility_glow_texture(), Rect2(point - glow_size / 2, glow_size), false, Color(light, halo))
	# A turned-earth socket with a low stone lip replaces the white disc. Soft
	# edges keep it from reading as a dark hole punched into the meadow.
	var socket := Anchor.soft_shadow()
	_soft_disc(canvas, point + Vector2(0, 4), Vector2(26, 16), Color("4a4430"), .22, socket)
	_soft_disc(canvas, point + Vector2(0, 1), Vector2(19.5, 11.4), Color("6d5b3c"), .78, socket)
	_soft_disc(canvas, point + Vector2(-1, 0), Vector2(15.0, 8.6), Color("7f6a47"), .86, socket)
	var stones := tex("s5_scene_prop_stones")
	if stones:
		for i in range(7):
			var angle := TAU * float(i) / 7.0 + .35
			var at := point + Vector2(cos(angle), sin(angle) * .58) * 20.5
			var size := 12.0 + float(i % 2) * 3.0
			canvas.draw_texture_rect(stones, Rect2(at - Vector2(size * .5, size * .55), Vector2(size, size)), false, Color(1.0, .98, .90, .90))
	canvas.draw_set_transform(point, 0.0, Vector2(1, .6))
	if empty:
		for i in range(10):
			var angle2 := TAU * float(i) / 10.0
			var fade := .10 + .24 * breath
			canvas.draw_arc(Vector2.ZERO, 12.0, angle2, angle2 + .24, 4, Color("8fd6c8", fade), 1.5, true)
	canvas.draw_set_transform(Vector2.ZERO)
	if texture != null:
		var icon_size := Vector2.ONE * 40.0 * scale
		canvas.draw_texture_rect(texture, Rect2(point - icon_size * .5 + Vector2(0, -2), icon_size), false)
	if hover > 0.0:
		canvas.draw_set_transform(point, 0.0, Vector2(1, .62))
		canvas.draw_arc(Vector2.ZERO, 20.0, -2.95, -1.88, 18, Color("a0f7ff", .62 * hover), 1.6, true)
		canvas.draw_arc(Vector2.ZERO, 22.5, .58, 1.43, 16, Color("79e9fc", .46 * hover), 1.2, true)
		canvas.draw_set_transform(Vector2.ZERO)
	if hover > 0.0 or (empty and pulse >= 0.0):
		draw_facility_motes(canvas, point + Vector2(0, -6), light, hover, pulse, empty)

static func draw_facility_motes(canvas: CanvasItem, point: Vector2, light: Color, hover: float, pulse: float, empty: bool) -> void:
	for i in range(9 if hover > 0.0 else 3):
		var phase := TAU * (maxf(pulse, 0.0) + i * .382)
		var shimmer := .5 + .5 * sin(phase)
		var angle := i * 2.4 + .15 * cos(phase)
		var distance := 18.5 + (i % 4) * 2.1 + 3.4 * shimmer
		var at := point + Vector2.from_angle(angle) * distance
		var idle_alpha := .14 * shimmer if empty and i < 3 and pulse >= 0.0 else 0.0
		var alpha := lerpf(idle_alpha, .28 + .52 * shimmer, hover)
		var radius := lerpf(.7, 1.1 + .6 * shimmer, hover)
		canvas.draw_circle(at, radius + 1.2, Color(light, alpha * .26), true, -1, true)
		canvas.draw_circle(at, radius, Color(light.lerp(Color("edffff"), .67), alpha), true, -1, true)

static func facility_glow_texture() -> GradientTexture2D:
	if facility_glow == null:
		var falloff := Gradient.new()
		falloff.offsets = PackedFloat32Array([0, .39, .59, .73, 1])
		falloff.colors = PackedColorArray([Color(1,1,1,0), Color(1,1,1,0), Color(1,1,1,.78), Color(1,1,1,.31), Color(1,1,1,0)])
		facility_glow = GradientTexture2D.new()
		facility_glow.gradient = falloff
		facility_glow.fill = GradientTexture2D.FILL_RADIAL
		facility_glow.fill_from = Vector2(.5,.5)
		facility_glow.fill_to = Vector2(1,.5)
	return facility_glow

static func route_entry(canvas: CanvasItem, point: Vector2, direction: Vector2, opacity: float, scale: float = 1.0, progress: float = 0.0) -> void:
	if entry_chevron == null:
		var image := Image.new()
		# Rasterize the closed outline with its fill before applying the arrow's opacity.
		image.load_svg_from_string("""
			<svg xmlns="http://www.w3.org/2000/svg" width="20" height="24">
				<path d="M4 5 L7 2 L16 12 L7 22 L4 19 L10 12 Z"
					fill="#fff0a2" stroke="#8e602d" stroke-width="1.8" stroke-linejoin="round"/>
			</svg>
		""".strip_edges(),3.0)
		entry_chevron=ImageTexture.create_from_image(image)
	canvas.draw_set_transform(point,direction.angle(),Vector2.ONE*scale)
	for index in range(2):
		var step := clampf((progress-float(index)*.19)/.55,0.0,1.0)
		var lift := sin(PI*step)
		var travel := 5.0*smoothstep(0.0,1.0,step)*lift
		var rect := Rect2(Vector2(-18.5+17.0*index+travel,-12),ENTRY_CHEVRON_SIZE)
		var tint := Color(1.0,lerpf(.94,1.0,lift),lerpf(.87,1.0,lift),opacity)
		canvas.draw_texture_rect(entry_chevron,rect,false,tint)
	canvas.draw_set_transform(Vector2.ZERO)

static func granary(canvas: CanvasItem, point: Vector2, scale: float,
		damage: float = 0.0, shake: Vector2 = Vector2.ZERO, victory: float = 0.0, scene: Dictionary = {}) -> void:
	var texture := tex(scene.get("granary", "s5_scene_bld_granary"))
	var size := Vector2(384, 384) * scale * .38
	# A worn earth apron and a soft contact shadow seat the building. Both are
	# measured from the drawn footprint, not from an arbitrary multiplier: the
	# old shadow was wider than the stone foundation, so the light under the
	# walls read as a gap and the barn looked like it was hovering.
	var soil := tex(scene.get("ground", {}).get("soil_patch", "s5_scene_patch_soil"))
	if soil:
		var apron := Vector2(size.x * 1.30, size.x * .40)
		canvas.draw_texture_rect(soil, Rect2(point - Vector2(apron.x * .5, apron.y * .30), apron), false, Color(1, 1, 1, .62))
	var soft := Anchor.soft_shadow()
	_soft_disc(canvas, point + Vector2(0, size.x * .030), Vector2(size.x * .50, size.x * .105), Color("4a4330"), .13, soft)
	_soft_disc(canvas, point + Vector2(0, size.x * .014), Vector2(size.x * .385, size.x * .062), Color("38321f"), .30, Anchor.contact_shadow())
	# Three field stones break the straight bottom edge of the foundation; a
	# building that ends on a perfect horizontal line always reads as a sticker.
	var stones := tex("s5_scene_prop_stones")
	if stones:
		for i in range(3):
			var at := point + Vector2(-size.x * .34 + float(i) * size.x * .33, size.x * .012)
			var stone := size.x * (.085 + .02 * float(i % 2))
			canvas.draw_texture_rect(stones, Rect2(at - Vector2(stone * .5, stone * .55), Vector2(stone, stone)), false,
				Color(1.0, .97, .90, .72))
	if texture == null:
		oval(canvas, point, Vector2(60, 60), Color("c8a37a"))
		return
	# Only the building shakes; the apron, shadow and the rest of the map stay
	# planted so a hit never reads as the whole battlefield moving.
	var rect := Rect2(point + shake - Vector2(size.x * .5, size.y * .95), size)
	# Damage is read at a glance from a dusty tint as well as the cracks; the
	# building itself never changes shape, so its silhouette stays familiar.
	var tint := Color(scene.get("granary_tint", "#ffffff")).lerp(Color(.72, .68, .66), clampf(damage, 0.0, 1.0) * .62)
	canvas.draw_texture_rect(texture, rect, false, tint)
	if damage > 0.02:
		granary_damage(canvas, rect, damage)
	if victory > 0.02:
		granary_victory(canvas, rect, victory)

static func _g(canvas: CanvasItem, rect: Rect2, u: float, v: float) -> Vector2:
	return rect.position + Vector2(u, v) * rect.size

static func granary_damage(canvas: CanvasItem, rect: Rect2, damage: float) -> void:
	# Two tones per crack: an ink line and a lit edge, so the split reads as
	# carved wood instead of a painted stripe.
	var ink := Color("33241a", clampf(.42 + .46 * damage, 0.0, .92))
	var lit := Color("f6e6c8", clampf(.24 + .30 * damage, 0.0, .58))
	var weight := maxf(1.4, rect.size.x * .0092)
	var cracks := [
		# roof tile splits, then the wall under the gable
		[Vector2(.615, .285), Vector2(.667, .335), Vector2(.641, .402), Vector2(.688, .438)],
		[Vector2(.330, .598), Vector2(.368, .664), Vector2(.338, .724), Vector2(.372, .786)],
	]
	var deep := [
		[Vector2(.269, .246), Vector2(.286, .292), Vector2(.262, .338)],
		[Vector2(.452, .470), Vector2(.487, .556), Vector2(.462, .646), Vector2(.502, .712)],
		[Vector2(.742, .520), Vector2(.706, .598), Vector2(.735, .672)],
	]
	var critical := [
		[Vector2(.180, .700), Vector2(.226, .742), Vector2(.204, .784)],
		[Vector2(.556, .560), Vector2(.592, .612)],
		[Vector2(.816, .648), Vector2(.790, .700), Vector2(.812, .752)],
	]
	var groups := [[cracks, 0.0], [deep, .34], [critical, .66]]
	for group in groups:
		if damage <= float(group[1]):
			continue
		var strength := clampf((damage - float(group[1])) / .34, 0.0, 1.0)
		for path in group[0]:
			for index in range(path.size() - 1):
				var a: Vector2 = _g(canvas, rect, path[index].x, path[index].y)
				var b: Vector2 = _g(canvas, rect, path[index + 1].x, path[index + 1].y)
				canvas.draw_line(a + Vector2(1.4, 1.1), b + Vector2(1.4, 1.1), Color(lit, lit.a * strength), weight * .8, true)
				canvas.draw_line(a, b, Color(ink, ink.a * strength), weight, true)
	# Splintered boards and a lifted tile appear only once the damage is real.
	if damage > .34:
		var splinter := Color("b98b58", .55 * clampf((damage - .34) / .33, 0.0, 1.0))
		var edge := Color("6a4a2e", .42 * clampf((damage - .34) / .33, 0.0, 1.0))
		for row in range(3):
			var a2: Vector2 = _g(canvas, rect, .214, .664 + row * .046)
			var b2: Vector2 = _g(canvas, rect, .214 + .088 - row * .014, .664 + row * .046)
			canvas.draw_line(a2, b2, splinter, weight * 1.3, true)
			canvas.draw_line(a2, b2 + Vector2(0, weight * 1.2), edge, weight * .5, true)
		var chip := PackedVector2Array([
			_g(canvas, rect, .318, .214), _g(canvas, rect, .362, .214),
			_g(canvas, rect, .356, .242), _g(canvas, rect, .322, .238)])
		canvas.draw_colored_polygon(chip, Color("3f2c1e", .34 * clampf((damage - .34) / .33, 0.0, 1.0)))
	if damage > .66:
		var hang := clampf((damage - .66) / .34, 0.0, 1.0)
		# Dust settling at the base is the only motion, and it stays local.
		for index in range(3):
			var mote: Vector2 = _g(canvas, rect, .22 + index * .10, .80)
			canvas.draw_circle(mote, weight * 2.4, Color("cbb894", .18 * hang), true, -1, true)

static func granary_victory(canvas: CanvasItem, rect: Rect2, victory: float) -> void:
	var reach := clampf(victory, 0.0, 1.0)
	var points: Array[Vector2] = []
	for index in range(9):
		var step := float(index) / 8.0
		var sag := sin(step * PI) * .062
		points.append(_g(canvas, rect, .108 + step * .752, .196 + sag))
	for index in range(points.size() - 1):
		canvas.draw_line(points[index], points[index + 1], Color("6d5136", .7 * reach), 1.6, true)
	var pennants := [Color("e8a06b"), Color("f3d78b"), Color("bcd6a1"), Color("f0bfc6"), Color("f6e8c2")]
	for index in range(points.size() - 1):
		var top: Vector2 = points[index]
		var tip: Vector2 = top + Vector2(rect.size.x * .026, rect.size.y * .054)
		var shape := PackedVector2Array([top + Vector2(-rect.size.x * .019, 0), top + Vector2(rect.size.x * .019, 0), tip])
		canvas.draw_colored_polygon(shape, Color(pennants[index % pennants.size()], .92 * reach))
	# The bunting alone carries the celebration: a pole flag on the slope sits
	# behind the health plate, so it only ever read as a stray stick.
