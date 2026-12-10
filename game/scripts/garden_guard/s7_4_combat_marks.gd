extends RefCounted
## Ground effects use dry-brushed pigment and open marks: no closed UI rings.
static var _pigment: Texture2D


static func pigment() -> Texture2D:
	if _pigment == null:
		const EDGE := 96
		var image := Image.create_empty(EDGE, EDGE, false, Image.FORMAT_RGBA8)
		for y in range(EDGE):
			for x in range(EDGE):
				var p := (Vector2(x,y) + Vector2.ONE * .5) / float(EDGE) * 2.0 - Vector2.ONE
				var radius := p.length()
				var angle := p.angle()
				var grain := float(posmod(x*71+y*137+x*y*11,97)) / 96.0
				var fleck := .88 + .045 * sin(angle * 5.0) + .045 * cos(angle * 9.0)
				var alpha := (1.0 - smoothstep(.17,fleck,radius)) * (.50 + .50 * grain)
				image.set_pixel(x,y,Color(1.0,1.0,1.0,alpha))
		_pigment = ImageTexture.create_from_image(image)
	return _pigment


static func wash(canvas: CanvasItem, point: Vector2, extent: Vector2, ink: Color, opacity: float) -> void:
	if opacity <= .01 or extent.x <= 0.0 or extent.y <= 0.0:
		return
	canvas.draw_texture_rect(pigment(),Rect2(point - extent,extent * 2.0),false,Color(ink,opacity))


static func dabs(canvas: CanvasItem, point: Vector2, extent: Vector2, ink: Color,
		opacity: float, count: int = 6, phase: float = 0.0) -> void:
	# Separated inward-pointing brushstrokes are open in every direction;
	# each outer tip sits on the real footprint, rather than an enlarged ring.
	for index in range(count):
		var ray := Vector2.from_angle(float(index) * TAU / float(count) + phase)
		var outer := point + ray * extent
		var inner := point + ray * extent * (.79 if index % 2 == 0 else .86)
		canvas.draw_line(inner,outer,Color(ink,opacity),2.0 if index % 2 == 0 else 1.3,true)


static func break_mark(canvas: CanvasItem, point: Vector2, direction: Vector2, radius: float, ink: Color) -> void:
	var axis := direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	var side := axis.orthogonal()
	wash(canvas,point,Vector2(radius,radius),ink,.46)
	# Broken bracketing chevrons align with the route; the center stays clear
	# so the ambush notice doesn't obscure the station or oncoming units.
	for sign_x: float in [-1.0, 1.0]:
		var head := point + axis * radius * sign_x
		var tail := head - axis * (radius * .29 * sign_x)
		var gap := side * (radius * .35)
		canvas.draw_polyline(PackedVector2Array([tail-gap,head,tail+gap]),Color(ink,.92),2.1,true)
		var echo := head - axis * (radius * .27 * sign_x)
		canvas.draw_line(echo + gap*.58, echo + gap*.85,Color(ink,.58),1.3,true)


static func speed_lines(canvas: CanvasItem, point: Vector2, extent: Vector2, ink: Color, opacity: float, progress: float) -> void:
	for i in range(3):
		var x := (i - 1) * extent.x * .30
		for sign_x: float in [-1.0,1.0]:
			var mid := point + Vector2(sign_x * (extent.x*.61 + x), (i-1) * extent.y*.16 - progress*2.0)
			var bend := mid + Vector2(sign_x*extent.x*.12, -extent.y*.16)
			canvas.draw_polyline(PackedVector2Array([mid-Vector2(sign_x*extent.x*.18,0),mid,bend]),
				Color(ink,opacity*(1.0-i*.14)),1.8,true)
