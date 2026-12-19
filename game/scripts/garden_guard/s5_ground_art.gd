extends RefCounted
## Ground-level markers and the granary. Pads and facility sockets are built
## from the same meadow material as the ground so they sit in the terrain
## instead of floating on it; selection and hover stay separate from the art.

const Anchor=preload("res://scripts/garden_guard/s5_scene_anchor.gd")
const ENTRY_CHEVRON_SIZE := Vector2(20,24)
const PAD_SIZE := Vector2(56, 40)
const PAD_RIM_RX := 25.5
const PAD_ELLIPSE_Y := 0.70
const FACILITY_RIM_RADIUS := 17.6
static var art: RefCounted
static var entry_chevron: Texture2D
static var facility_glow: GradientTexture2D
static var pad_cache: Texture2D
static var stone_cache: Texture2D
static var leaf_sign_cache: Texture2D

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

static func sealed_pad_floor(canvas: CanvasItem, p: Vector2, raised: bool) -> void:
	# The B concept keeps the regular footprint. Quiet olive earth replaces
	# the blue glow and supports the wood sign without looking disabled.
	var soft := Anchor.soft_shadow()
	var contact := Anchor.contact_shadow()
	_soft_disc(canvas, p + Vector2(.5,3), Vector2(29,20.5), Color("#4d4b3a"), .38, soft)
	oval(canvas, p + Vector2(0,1), Vector2(PAD_RIM_RX,18), Color("#898467",.83))
	_soft_disc(canvas, p + Vector2(-2,-2), Vector2(19.5,13.5), Color("#ada77b"), .56, contact)
	canvas.draw_set_transform(p + Vector2(0,1), 0.0, Vector2(1,PAD_ELLIPSE_Y))
	canvas.draw_arc(Vector2.ZERO, PAD_RIM_RX, 0.0, TAU, 44, Color("#6d6c52",.64), 1.0,true)
	canvas.draw_arc(Vector2.ZERO, PAD_RIM_RX - .9, PI * 1.05, PI * 1.84, 22, Color("#c2bb8c",.42), 1.0,true)
	canvas.draw_set_transform(Vector2.ZERO)
	var count := 7 if raised else 5
	var ring := Vector2(20.5,14.2) if raised else Vector2(21.5,14.8)
	for i in range(count):
		var angle := TAU * float(i) / float(count) + .42 + (spot_noise(p, i) - .5) * .36
		var reach := 1.0 + (spot_noise(p,i + 7) - .5) * .12
		var at := p + Vector2(cos(angle) * ring.x, sin(angle) * ring.y) * reach
		var stone := (3.5 if raised else 2.9) * (.85 + spot_noise(p,i + 13) * .35)
		var points:=PackedVector2Array([at+Vector2(-stone,0),at+Vector2(-stone*.52,-stone*.62),at+Vector2(stone*.33,-stone*.71),at+Vector2(stone,0),at+Vector2(stone*.42,stone*.41),at+Vector2(-stone*.53,stone*.48)])
		canvas.draw_colored_polygon(points, Color("#777052",.91))
		canvas.draw_polyline(PackedVector2Array([points[0],points[1],points[2],points[3]]),Color("#aaa17b",.79),1.0,true)
	for i in range(22):
		var angle := spot_noise(p, i+70) * TAU
		var reach := sqrt(spot_noise(p,i+100))
		var point := p + Vector2(cos(angle)*20.0,sin(angle)*13.0) * reach
		canvas.draw_circle(point,.55 + spot_noise(p,i+130) * .46,Color("#d1c599",.12 + reach*.12),true,-1.0,true)

## Hover only: a quiet slate-blue rim, no deployable sparks or motion.
static func sealed_pad_hover(canvas: CanvasItem, p: Vector2, strength: float) -> void:
	canvas.draw_set_transform(p, 0.0, Vector2(1, PAD_ELLIPSE_Y))
	canvas.draw_arc(Vector2.ZERO, 28.0, 0, TAU, 56, Color("536b78", .49 * strength), 3.2, true)
	canvas.draw_arc(Vector2.ZERO, 27.8, 0, TAU, 56, Color("92b4c9", .77 * strength), 1.6, true)
	canvas.draw_set_transform(Vector2.ZERO)

static func sealed_pad_sign(canvas: CanvasItem, p: Vector2) -> void:
	# Approved B concept vector: a slanted wood face with a leaf stamp, a
	# stake touching the pad and a short contact shade. Cached at 3x.
	if leaf_sign_cache == null:
		var leaf_sign := Image.new()
		var svg := '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="-24 -30 52 53" width="156" height="159"><defs><linearGradient id="wood" x1="0%" y1="0%" x2="18%" y2="100%"><stop stop-color="#ead0a0"/><stop offset="1" stop-color="#b98f5d"/></linearGradient></defs><ellipse cx="7" cy="6" rx="16" ry="5" fill="#383c30" opacity=".35" transform="rotate(-11)"/><path d="M5-8 4 13 1 16-.5 11 0-9Z" fill="#927250" stroke="#5b4c3c" stroke-width="1.5"/><path d="M-11-17Q-12-21-6-22H10Q16-22 17-17l-1 13q0 2-4 3L-7 1q-4 0-4-4Z" fill="url(#wood)" stroke="#594a36" stroke-width="1.8" transform="rotate(-10)"/><path d="m-8-16 20-3m-9 15 8-2" stroke="#9e7d52" stroke-width="1.1" opacity=".55" stroke-linecap="round"/><path d="M2-6q1-6 4-10m-3 5q-7 1-8-5 7-1 8 5m.5-.9q.6-5.5 6.4-6-1 6-6.4 6" fill="#879b6c" stroke="#58654e" stroke-width="1.05" stroke-linecap="round"/><path d="M-15 7l3-1m-6 4 3-1" fill="none" stroke="#ded0a4" stroke-width="1.5" stroke-linecap="round"/></svg>'''
		if leaf_sign.load_svg_from_string(svg) != OK:return
		leaf_sign_cache = ImageTexture.create_from_image(leaf_sign)
	canvas.draw_texture_rect(leaf_sign_cache,Rect2(p+Vector2(-19.2,-24),Vector2(41.6,42.4)),false)

## Trodden ground where a guardian can stand. Built from overlapping soft discs
## instead of one textured circle; lives unchanged beneath all available pads.
static func pad_ground(canvas: CanvasItem, p: Vector2, raised: bool, material: Dictionary = {}) -> void:
	var soft := Anchor.soft_shadow()
	var contact := Anchor.contact_shadow()
	# Contact shade first: sized to stay clear of adjacent roads (56px grid, 27px road half-width -> 29px clearance).
	_soft_disc(canvas, p + Vector2(0.5, 3), Vector2(29.0, 20.5), Color(material.get("rim", "#585a36")), .24, soft)
	_soft_disc(canvas, p + Vector2(0, 1), Vector2(PAD_RIM_RX, 18.0), Color(material.get("soil", "#9c8f62")), .50, contact)
	_soft_disc(canvas, p + Vector2(-2, -2), Vector2(18.0, 12.5), Color(material.get("soil_light", "#b9aa7c")), .38, contact)
	# A thin dark rim seats the trodden patch in the meadow without bleeding into neighboring roads or pads.
	canvas.draw_set_transform(p + Vector2(0, 1), 0.0, Vector2(1, PAD_ELLIPSE_Y))
	canvas.draw_arc(Vector2.ZERO, PAD_RIM_RX, 0.0, TAU, 44, Color(.26, .24, .15, .20), 1.5, true)
	canvas.draw_set_transform(Vector2.ZERO)
	if raised:
		_soft_disc(canvas, p + Vector2(1.5, 5), Vector2(28.0, 19.5), Color("4e5333"), .20, soft)
		_soft_disc(canvas, p, Vector2(21.5, 14.5), Color("a2956a"), .44, contact)
	# Flat field stones ring the spot inside the 29px road-clearance margin.
	var stones := tex("s5_scene_prop_stones")
	if stones:
		var count := 5 if not raised else 7
		var ring := Vector2(20.5, 14.2) if raised else Vector2(21.5, 14.8)
		for i in range(count):
			var angle := TAU * float(i) / float(count) + .42 + (spot_noise(p, i) - .5) * .36
			var reach := 1.0 + (spot_noise(p, i + 7) - .5) * .12
			var at := p + Vector2(cos(angle) * ring.x, sin(angle) * ring.y) * reach
			var size := (8.0 if not raised else 10.5) * (.85 + spot_noise(p, i + 13) * .35)
			var stone_base := Color(material.get("stone_tint", "#fffaf0"))
			canvas.draw_texture_rect(stones, Rect2(at - Vector2(size * .5, size * .58), Vector2(size, size)), false,
				Color(stone_base.r, stone_base.g, stone_base.b, .52 + spot_noise(p, i + 3) * .18))
	# Grass and the odd flower grow over the rim while staying clear of neighboring roads.
	var tuft := tex(material.get("tuft", "s5_scene_grass_tuft"))
	if tuft:
		for i in range(5 if not raised else 3):
			var angle2 := TAU * (float(i) + .55) / (5.0 if not raised else 3.0) + spot_noise(p, i + 21) * .9
			var at2 := p + Vector2(cos(angle2) * 20.5, sin(angle2) * 14.2) * (1.0 + (spot_noise(p, i + 31) - .5) * .14)
			var height := (11.0 if not raised else 9.5) * (.85 + spot_noise(p, i + 29) * .35)
			canvas.draw_texture_rect(tuft, Rect2(at2 - Vector2(height * .5, height * .80), Vector2(height, height)),
				false, Color(1, 1, 1, .72))
	var flowers := tex(material.get("flower", "s5_scene_flower_patch"))
	if flowers and not raised:
		for i in range(2):
			if spot_noise(p, i + 41) < .46:
				continue
			var angle3 := TAU * spot_noise(p, i + 47) + .9
			var at3 := p + Vector2(cos(angle3) * 17.5, sin(angle3) * 12.0)
			canvas.draw_texture_rect(flowers, Rect2(at3 - Vector2(5.5, 6.5), Vector2(11, 13)), false, Color(1, 1, 1, .82))
static func pad_hint(canvas: CanvasItem, p: Vector2, selected: bool, hover: float, pulse: float, blocked: bool, hint: bool) -> void:
	# Deployable hint: permanent blue dashed ring + glow as default, plus facility-style blue particles on hover.
	if not hint:
		return
	var hover_t := clampf(hover, 0.0, 1.0)
	var breath := .5 - .5 * cos(TAU * pulse) if pulse >= 0.0 else .35
	var light := Color("a8f2ff").lerp(Color("4ae3ff"), hover_t)
	var base_alpha := (.56 + .16 * breath) if not blocked else 0.0
	var alpha := lerpf(base_alpha, .68 + .18 * breath, hover_t) if not blocked else 0.0
	if alpha > 0.004:
		if hover_t > 0.0:
			var glow_rx := 31.0 + 4.0 * hover_t
			var glow_ry := glow_rx * PAD_ELLIPSE_Y
			canvas.draw_texture_rect(facility_glow_texture(),
				Rect2(p - Vector2(glow_rx, glow_ry), Vector2(glow_rx * 2.0, glow_ry * 2.0)),
				false, Color(light, .54 * hover_t))
		_soft_disc(canvas, p + Vector2(0, -1), Vector2(19.0, 13.3), light, alpha * .44, Anchor.soft_shadow())
		canvas.draw_set_transform(p, 0.0, Vector2(1, PAD_ELLIPSE_Y))
		var segs := 12
		for i in range(segs):
			var from := TAU * float(i) / float(segs) + breath * .10
			canvas.draw_arc(Vector2.ZERO, 21.0, from, from + .12, 6, Color(light, alpha * .95), 2.0, true)
		if hover_t > 0.0:
			canvas.draw_arc(Vector2.ZERO, 24.5, -2.95, -1.88, 18, Color("a0f7ff", .66 * hover_t), 1.7, true)
			canvas.draw_arc(Vector2.ZERO, 26.5, .58, 1.43, 16, Color("79e9fc", .50 * hover_t), 1.3, true)
		canvas.draw_set_transform(Vector2.ZERO)
		for i in range(4):
			var phase := fposmod(breath + float(i) * .27, 1.0)
			var at4 := p + Vector2(cos(float(i) * 2.1) * 9.5, -2.5 - phase * 13.0)
			canvas.draw_circle(at4, 2.0, Color("8fe8ff", alpha * (1.0 - phase) * 1.8), true, -1, true)
		if hover_t > 0.0:
			draw_pad_motes(canvas, p + Vector2(0, -4), light, hover_t, pulse)
	if blocked:
		canvas.draw_set_transform(p, 0.0, Vector2(1, PAD_ELLIPSE_Y))
		for i in range(8):
			var from2 := TAU * float(i) / 8.0
			canvas.draw_arc(Vector2.ZERO, 21.0, from2, from2 + .26, 6, Color("c07a63", .40), 1.8, true)
		canvas.draw_set_transform(Vector2.ZERO)
	if selected:
		canvas.draw_set_transform(p, 0.0, Vector2(1, PAD_ELLIPSE_Y))
		canvas.draw_arc(Vector2.ZERO, 28.0, 0, TAU, 56, Color(.34, .46, .30, .52), 2.2, true)
		canvas.draw_arc(Vector2.ZERO, 24.0, 0, TAU, 56, Color("fff3d2", .58), 1.4, true)
		canvas.draw_set_transform(Vector2.ZERO)

static func draw_pad_motes(canvas: CanvasItem, point: Vector2, light: Color, hover: float, pulse: float) -> void:
	for i in range(10):
		var phase := TAU * (maxf(pulse, 0.0) + i * .382)
		var shimmer := .5 + .5 * sin(phase)
		var angle := i * 2.4 + .15 * cos(phase)
		var reach := 21.5 + (i % 4) * 2.0 + 3.0 * shimmer
		var at := point + Vector2(cos(angle) * reach, sin(angle) * reach * .72)
		var alpha := (.30 + .56 * shimmer) * hover
		var radius := (1.15 + .65 * shimmer) * lerpf(.75, 1.0, hover)
		canvas.draw_circle(at, radius + 1.3, Color(light, alpha * .28), true, -1, true)
		canvas.draw_circle(at, radius, Color(light.lerp(Color("edffff"), .67), alpha), true, -1, true)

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
	var glow_size := Vector2.ONE * (44.0 + 6.0 * hover)
	canvas.draw_texture_rect(facility_glow_texture(), Rect2(point - glow_size / 2, glow_size), false, Color(light, halo))
	# A turned-earth socket with a low stone lip replaces the white disc. Soft
	# edges keep it from reading as a dark hole punched into the meadow, and
	# dimensions stay within the 54px road width on vertical, horizontal and curved segments.
	var socket := Anchor.soft_shadow()
	_soft_disc(canvas, point + Vector2(0, 3.5), Vector2(21.5, 13.5), Color("4a4430"), .22, socket)
	_soft_disc(canvas, point + Vector2(0, 1), Vector2(16.8, 10.2), Color("6d5b3c"), .78, socket)
	_soft_disc(canvas, point + Vector2(-1, 0), Vector2(13.0, 7.8), Color("7f6a47"), .86, socket)
	var stones := tex("s5_scene_prop_stones")
	if stones:
		for i in range(7):
			var angle := TAU * float(i) / 7.0 + .35
			var at := point + Vector2(cos(angle), sin(angle) * .60) * 16.8
			var size := 10.0 + float(i % 2) * 2.5
			canvas.draw_texture_rect(stones, Rect2(at - Vector2(size * .5, size * .55), Vector2(size, size)), false, Color(1.0, .98, .90, .90))
	canvas.draw_set_transform(point, 0.0, Vector2(1, .6))
	if empty:
		for i in range(10):
			var angle2 := TAU * float(i) / 10.0
			var fade := .10 + .24 * breath
			canvas.draw_arc(Vector2.ZERO, 10.8, angle2, angle2 + .24, 4, Color("8fd6c8", fade), 1.5, true)
	canvas.draw_set_transform(Vector2.ZERO)
	if texture != null:
		var icon_size := Vector2.ONE * 38.0 * scale
		canvas.draw_texture_rect(texture, Rect2(point - icon_size * .5 + Vector2(0, -2), icon_size), false)
	if hover > 0.0:
		canvas.draw_set_transform(point, 0.0, Vector2(1, .62))
		canvas.draw_arc(Vector2.ZERO, 18.0, -2.95, -1.88, 18, Color("a0f7ff", .62 * hover), 1.6, true)
		canvas.draw_arc(Vector2.ZERO, 20.5, .58, 1.43, 16, Color("79e9fc", .46 * hover), 1.2, true)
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
	var alias := str(scene.get("granary", "s74_landmark_home_spring_default"))
	var texture := tex(alias)
	if texture == null:
		oval(canvas, point, Vector2(56, 36), Color("c8a37a"))
		return
	var visual_scale := 0.245
	var anchor := Vector2(164.0, 410.0)
	var draw_size := texture.get_size() * visual_scale
	var top_left := point - anchor * visual_scale
	var layout := {
		"draw_rect": Rect2(top_left, draw_size),
		"visible_rect": Rect2(top_left + Vector2(100.0, 140.0) * visual_scale, Vector2(512.0, 440.0) * visual_scale),
	}
	granary_landmark(canvas, Vector2.ZERO, layout, texture, damage, shake, victory)

static func granary_landmark(canvas: CanvasItem, origin: Vector2, layout: Dictionary, texture: Texture2D,
		damage: float = 0.0, shake: Vector2 = Vector2.ZERO, victory: float = 0.0, feedback_glow: float = 1.0) -> void:
	var vis_board: Rect2 = layout.get("visible_rect", Rect2())
	var draw_board: Rect2 = layout.get("draw_rect", Rect2())
	var vis_rect := Rect2(origin + vis_board.position, vis_board.size)
	# Grounded contact shadow only beneath the visible base footprint; no wide
	# offset cast shadow or hardcoded apron patch on transparent landmark sprites.
	if vis_rect.size.x > 0.0 and vis_rect.size.y > 0.0:
		var foot := Vector2(vis_rect.position.x + vis_rect.size.x * 0.54, vis_rect.end.y - vis_rect.size.y * 0.14)
		var contact_radii := Vector2(vis_rect.size.x * 0.42, vis_rect.size.y * 0.115)
		_soft_disc(canvas, foot, contact_radii, Color("2b261c"), 0.26, Anchor.contact_shadow())
	if texture == null:
		oval(canvas, origin + layout.get("entry", Vector2.ZERO), Vector2(46, 30), Color("c8a37a"))
		return
	var draw_rect := Rect2(origin + draw_board.position + shake, draw_board.size)
	var tint := Color.WHITE.lerp(Color(.76, .71, .69), clampf(damage, 0.0, 1.0) * .55)
	canvas.draw_texture_rect(texture, draw_rect, false, tint * Color(feedback_glow, feedback_glow, feedback_glow))
	var vis_shaken := Rect2(vis_rect.position + shake, vis_rect.size)
	if damage > 0.02 and vis_shaken.size.x > 0.0:
		granary_damage(canvas, vis_shaken, damage)
	if victory > 0.02 and vis_shaken.size.x > 0.0:
		granary_victory(canvas, vis_shaken, victory)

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
		var sag := sin(step * PI) * .055
		points.append(_g(canvas, rect, .14 + step * .72, .25 + sag))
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
