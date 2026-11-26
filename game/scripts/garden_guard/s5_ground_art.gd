extends RefCounted

const SOIL_EDGE := Color("9a8968")
const SHADE := Color("a8a983")
const PAD_TOP := Color("d6c699")
const PAD_LIGHT := Color("efdfb3")
const MOSS := Color("aab886")
const ENTRY_CHEVRON_SIZE := Vector2(20,24)
const FACILITY_STONE_SIZE := Vector2(38,38)
const FACILITY_RIM_RADIUS := 17.6
static var entry_chevron: Texture2D
static var facility_stones: Array[Texture2D] = [null, null]
static var facility_glow: GradientTexture2D

static func oval(canvas: CanvasItem, at: Vector2, radii: Vector2, tint: Color) -> void:
	canvas.draw_set_transform(at,0.0,radii/radii.x)
	canvas.draw_circle(Vector2.ZERO,radii.x,tint,true,-1,true)
	canvas.draw_set_transform(Vector2.ZERO)

static func facility_marker(canvas: CanvasItem, point: Vector2, texture: Texture2D, hover: float, pulse: float) -> void:
	var scale := 1.0 + .08 * hover
	var rim := FACILITY_RIM_RADIUS * scale
	var empty := texture == null
	var breath := .5 - .5 * cos(TAU * pulse) if empty and pulse >= 0.0 else 0.0
	var light := Color("afe1d7").lerp(Color("4ae3ff"), hover)
	var halo := lerpf(.05 + .16 * breath, .91, hover)
	var glow_size := Vector2.ONE * (57.0 + 8.0 * hover)
	canvas.draw_texture_rect(facility_glow_texture(), Rect2(point - glow_size / 2, glow_size), false, Color(light, halo))
	var size := FACILITY_STONE_SIZE * scale
	var stone := Rect2(point - size / 2, size)
	canvas.draw_texture_rect(facility_stone_texture(false), stone, false)
	if empty:
		canvas.draw_circle(point, rim - .35, Color(light, (.06 + .36 * breath) * (1.0 - hover)), false, 1.0, true)
	if hover > 0.0:
		canvas.draw_texture_rect(facility_stone_texture(true), stone, false, Color(1, 1, 1, hover))
		canvas.draw_arc(point, rim + 3.6, -2.95, -1.88, 18, Color("a0f7ff", .62 * hover), 1.05, true)
		canvas.draw_arc(point, rim + 4.8, .58, 1.43, 16, Color("79e9fc", .46 * hover), .85, true)
	if texture != null:
		var icon_size := Vector2.ONE * 44.0 * scale
		canvas.draw_texture_rect(texture, Rect2(point - icon_size / 2, icon_size), false)
	else:
		var ink := Color("8a947b").lerp(Color("28788c"), hover)
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			var arm: Vector2 = axis * 5.8 * scale
			canvas.draw_line(point - arm, point + arm, ink.darkened(.18), 2.8 * scale, true)
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			var arm: Vector2 = axis * 5.6 * scale
			canvas.draw_line(point - arm, point + arm, ink, 2.1 * scale, true)
	if hover > 0.0 or (empty and pulse >= 0.0):
		draw_facility_motes(canvas, point, light, hover, pulse, empty)

static func draw_facility_motes(canvas: CanvasItem, point: Vector2, light: Color, hover: float, pulse: float, empty: bool) -> void:
	for i in range(9 if hover > 0.0 else 3):
		var phase := TAU * (maxf(pulse, 0.0) + i * .382)
		var shimmer := .5 + .5 * sin(phase)
		var angle := i * 2.4 + .15 * cos(phase)
		var distance := 22.5 + (i % 4) * 2.1 + 3.4 * shimmer
		var at := point + Vector2.from_angle(angle) * distance
		var idle_alpha := .17 * shimmer if empty and i < 3 and pulse >= 0.0 else 0.0
		var alpha := lerpf(idle_alpha, .31 + .54 * shimmer, hover)
		var radius := lerpf(.8, 1.1 + .6 * shimmer, hover)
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

static func facility_stone_texture(lit: bool) -> Texture2D:
	var index := int(lit)
	if facility_stones[index] != null:
		return facility_stones[index]
	var palette := {
		"edge":"#4fd2e8", "rim_top":"#f0ffff", "rim_bottom":"#81f5ff", "groove":"#3da8bb",
		"face_top":"#ebf4df", "face_bottom":"#cbe6d8", "fleck":"#9ec6bb", "shine":"#f3fff1",
	} if lit else {
		"edge":"#7a8573", "rim_top":"#abb6a0", "rim_bottom":"#708579", "groove":"#777d65",
		"face_top":"#eee7c7", "face_bottom":"#dcd4ae", "fleck":"#ada27b", "shine":"#fff6d6",
	}
	var svg := """
		<svg xmlns="http://www.w3.org/2000/svg" width="38" height="38" viewBox="0 0 38 38">
			<defs>
				<linearGradient id="rim" x2="18%" y2="100%">
					<stop stop-color="{rim_top}"/><stop offset="1" stop-color="{rim_bottom}"/>
				</linearGradient>
				<linearGradient id="face" x2="34%" y2="100%">
					<stop stop-color="{face_top}"/><stop offset="1" stop-color="{face_bottom}"/>
				</linearGradient>
			</defs>
			<circle cx="19" cy="19" r="17.6" fill="url(#rim)" stroke="{edge}" stroke-width=".75"/>
			<circle cx="19" cy="19.35" r="15.55" fill="{groove}"/>
			<circle cx="19" cy="19.4" r="14.55" fill="url(#face)" stroke="{fleck}" stroke-width=".55"/>
			<g fill="{fleck}">
				<path d="M6.2 14Q8.3 8.8 13.6 6L17 6.1L14 8.3L12.6 10.6L9.2 12L7.9 15.1Z" opacity=".29"/>
				<path d="M27 7.3Q30.2 9.1 32 12.1L30.5 13.3L27.4 11.7L25.8 9.3Z" opacity=".18"/>
				<path d="M5.2 23.9L8.4 24.9L9.8 27.3L12.6 28.7L12.9 32.4Q7.4 29.4 5.2 23.9Z" opacity=".18"/>
				<path d="M26 31.7L26.8 29L29.1 27.3L30.1 25.3L32.4 25Q30.8 29.2 26 31.7Z" opacity=".28"/>
			</g>
			<path d="M10.2 12.4Q14.5 6.5 22.8 7.2M25.4 31Q29.4 29.3 30.9 25.8" fill="none"
				stroke="{shine}" opacity=".65" stroke-width=".8" stroke-linecap="round"/>
			<path d="M10.4 29.6Q17.2 35 25 32.2" fill="none" stroke="{groove}" opacity=".21" stroke-width=".8"/>
		</svg>
	""".format(palette).strip_edges()
	var image := Image.new()
	image.load_svg_from_string(svg, 3.0)
	facility_stones[index] = ImageTexture.create_from_image(image)
	return facility_stones[index]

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

static func granary(canvas: CanvasItem, point: Vector2, ground: Color, shadow: Color, scale: float) -> void:
	oval(canvas, point + Vector2(5, 6)*scale, Vector2(47, 16)*scale, Color(shadow, .40))
	oval(canvas, point + Vector2(2, 3)*scale, Vector2(43, 11)*scale, Color("78644d", .27))
	canvas.draw_set_transform(point, 0.0, Vector2.ONE*scale)
	var timber := Color("80604c")
	var stone := Color("a89379")
	var stone_top := Color("d3c2a1").lerp(ground, .22)
	facet(canvas, [Vector2(-33,-5), Vector2(22,-2), Vector2(42,-12), Vector2(40,-3),
		Vector2(22,7), Vector2(-32,3)], stone, timber)
	facet(canvas, [Vector2(-34,-11), Vector2(-14,-18), Vector2(42,-13), Vector2(22,-2),
		Vector2(-33,-5)], stone_top, timber)
	facet(canvas, [Vector2(21,-35), Vector2(37,-38), Vector2(37,-13), Vector2(22,-5)],
		Color("bd9873"), timber)
	facet(canvas, [Vector2(-31,-33), Vector2(-5,-51), Vector2(23,-33), Vector2(22,-5),
		Vector2(-30,-8)], Color("e9c89b"), timber)
	# Plaster and beams follow the front and side planes separately.
	for y in [-22, -15]:
		canvas.draw_line(Vector2(-26,y), Vector2(19,y+2), Color("c49b76"), 1.1, true)
		canvas.draw_line(Vector2(24,y+1), Vector2(34,y-4), Color("a47d5e"), 1.1, true)
	canvas.draw_line(Vector2(-28,-31), Vector2(-28,-9), timber, 3.0, true)
	canvas.draw_line(Vector2(20,-31), Vector2(20,-7), timber, 3.0, true)
	facet(canvas, [Vector2(-14,-8), Vector2(-14,-23), Vector2(-10,-27), Vector2(2,-27),
		Vector2(7,-22), Vector2(7,-6)], Color("987056"), Color("6f5141"))
	canvas.draw_line(Vector2(-4,-25), Vector2(-4,-8), Color("b88d67"), 1.2, true)
	canvas.draw_circle(Vector2(2,-16), 1.3, Color("efd3a3"), true, -1, true)
	facet(canvas, [Vector2(-16,-8), Vector2(8,-7), Vector2(10,-3), Vector2(-19,-4)],
		stone_top, stone)
	# Clay tiles catch the light on the wide plane and darken under the eave.
	var roof_ink := Color("80594b")
	facet(canvas, [Vector2(-39,-33), Vector2(-6,-60), Vector2(15,-66), Vector2(43,-43),
		Vector2(25,-29)], Color("a57461"), roof_ink)
	facet(canvas, [Vector2(-39,-33), Vector2(-6,-60), Vector2(24,-35), Vector2(25,-29)],
		Color("c18a6c"), roof_ink)
	facet(canvas, [Vector2(-6,-60), Vector2(15,-66), Vector2(43,-43), Vector2(24,-35)],
		Color("cf9b7b"), roof_ink)
	for row in [.30, .57, .81]:
		var near := Vector2(-6,-60).lerp(Vector2(24,-35), row)
		var far := Vector2(15,-66).lerp(Vector2(43,-43), row)
		canvas.draw_line(near, far, Color("ab765f"), 1.3, true)
		var joint := near.lerp(far, .37 if row < .5 else .63)
		canvas.draw_line(joint, joint + Vector2(4,3), Color("ab765f"), 1.3, true)
	canvas.draw_line(Vector2(-36,-34), Vector2(-6,-58), Color("e0ad88"), 2.0, true)
	canvas.draw_line(Vector2(-5,-60), Vector2(15,-66), Color("e0ad88"), 2.0, true)
	canvas.draw_line(Vector2(25,-29), Vector2(43,-42), roof_ink, 2.0, true)
	# A small shutter and a sack make the building read as a storehouse.
	canvas.draw_rect(Rect2(-11,-39,12,7), Color("795a47"))
	canvas.draw_line(Vector2(-5,-39), Vector2(-5,-33), Color("c29771"), 1.1, true)
	canvas.draw_line(Vector2(-13,-32), Vector2(3,-32), Color("b18461"), 2.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
	oval(canvas, point + Vector2(27,3)*scale, Vector2(7,4)*scale, Color("93795b", .45))
	oval(canvas, point + Vector2(29,-1)*scale, Vector2(6.5,7)*scale, Color("9c825f"))
	oval(canvas, point + Vector2(28,-2)*scale, Vector2(5,5.5)*scale, Color("d9bd89"))
	canvas.draw_line(point + Vector2(27,-8)*scale, point + Vector2(31,-8)*scale, timber, 1.5*scale, true)

static func facet(canvas: CanvasItem, points: PackedVector2Array, fill: Color, edge: Color) -> void:
	canvas.draw_colored_polygon(points, fill)
	var outline := points.duplicate()
	outline.append(points[0])
	canvas.draw_polyline(outline, edge, 1.45, true)

static func pad(canvas: CanvasItem, p: Vector2, raised: bool, selected: bool) -> void:
	if raised:
		oval(canvas,p+Vector2(2,8),Vector2(27,15),SHADE)
		oval(canvas,p+Vector2(0,7),Vector2(26,16),SOIL_EDGE)
		oval(canvas,p+Vector2(0,2),Vector2(26,13),PAD_TOP)
		oval(canvas,p+Vector2(-1,-3),Vector2(22,10),Color("e4d6ac"))
		for x in [-15,0,15]:
			oval(canvas,p+Vector2(x,14-abs(x)*.19),Vector2(6,3),Color("b6a382"))
		# A double cut on the front rim identifies the elevated pad.
		for y in [12,17]:
			canvas.draw_polyline(PackedVector2Array([p+Vector2(-4,y),p+Vector2(0,y-3),p+Vector2(4,y)]),Color("f7e5bd"),1.3,true)
	else:
		oval(canvas,p+Vector2(1,3),Vector2(28,16),Color("bdc397"))
		oval(canvas,p+Vector2(0,1),Vector2(25,14),Color("aaa77d"))
		oval(canvas,p,Vector2(24,12.5),Color("d0d3a4"))
		oval(canvas,p+Vector2(-2,-1.5),Vector2(19,9),Color("dbdeb1"))
	canvas.draw_line(p+Vector2(-17,-5),p+Vector2(-10,-9),PAD_LIGHT,1.4,true)
	if selected:
		canvas.draw_set_transform(p,0.0,Vector2(1,.64))
		canvas.draw_arc(Vector2.ZERO,31,0,TAU,48,Color("507559"),2.6,true)
		canvas.draw_set_transform(Vector2.ZERO)

# Extract the shoreline silhouette from the wet cells, then layer bank, shallows
# and glints over it. This follows the shoreline/animation split in Blobsmith.
static func wetland(canvas: CanvasItem, points: Array[Vector2], clock: float) -> void:
	for layer in range(3):
		var radii := [Vector2(28,15),Vector2(26,13),Vector2(21,9)][layer] as Vector2
		var tint := [Color("9b906e"),Color("a5bda7"),Color("89ab9d")][layer] as Color
		for point in points:
			for delta in [Vector2(56,0),Vector2(0,56)]:
				if point+delta in points:
					canvas.draw_line(point,point+delta,tint,radii.y*1.4 if delta.x>0 else radii.x*1.2,true)
		for point in points:oval(canvas,point,radii,tint)
	for i in range(points.size()):
		var p := points[i]
		for j in range(2):
			var x := sin(clock*1.25+i*.7+j*1.9)*3.0
			var at := p+Vector2(x+j*7-9,j*6-4)
			canvas.draw_polyline(PackedVector2Array([at,at+Vector2(5,-1),at+Vector2(11,0)]),Color("e0e9cc"),1.4,true)
		oval(canvas,p+Vector2(-17,10),Vector2(5,2.5),Color("c7b691"))
		oval(canvas,p+Vector2(18,-9),Vector2(3.6,2.0),Color("ded0ac"))

static func verge(canvas: CanvasItem, p: Vector2, style: int, ground: Color) -> void:
	# Each vignette shares one low patch of moss and has a single visual focus.
	var moss := ground.lerp(MOSS,.30)
	oval(canvas,p+Vector2(-8,5),Vector2(21,8),moss)
	oval(canvas,p+Vector2(9,3),Vector2(19,7),moss)
	if style==0:
		for i in range(3):
			var at := p+Vector2(i*10-11,sin(i*2.0)*3)
			var scale := 1.0 if i==1 else .67
			oval(canvas,at+Vector2(1,3),Vector2(8,4)*scale,Color("a3a889"))
			oval(canvas,at,Vector2(7,4)*scale,Color("c4b795"))
			canvas.draw_line(at+Vector2(-4,-1)*scale,at+Vector2(1,-3)*scale,Color("e5d9b7"),1.4,true)
		return
	for i in range(5):
		var foot := p+Vector2(i*7-14,sin(i*1.8)*2)
		var top := foot+Vector2(float(i-2)*1.3,-6.0-float((i+style)%3)*4.0)
		canvas.draw_line(foot,top,Color("8f9e72"),1.65,true)
		if style==2 and i%2==0:
			canvas.draw_circle(top,2.8,Color("ebd5a1") if i==2 else Color("dcb19a"),true,-1,true)
			canvas.draw_circle(top,.85,Color("a78261"),true,-1,true)

