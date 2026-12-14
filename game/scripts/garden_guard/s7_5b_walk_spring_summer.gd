extends RefCounted
## Unmirrored 512x384 paint. Each pair of vertical rails encloses a sole;
## the intervening skin follows both legs. One continuous UV mesh prevents
## holes in the belly and keeps the closed shell and the otter's tail intact.
const CLOSED := [[77,123], [217,278], [372,418]]
const OPEN := [[100,134], [200,220], [286,324], [391,430]]
const STREAM := [[61,119], [195,251], [355,402]]
const ROWS := [0, 240, 259, 276, 291, 305, 318, 330, 340, 384]
const ROCK_STRIDE := 18.0
const STREAM_STRIDE := 23.0

static func foot_offsets(id: String, distance: float, tangent: Vector2, opened: bool = false) -> PackedVector2Array:
	var stone := id == "G050"
	var length := ROCK_STRIDE if stone else STREAM_STRIDE
	# In the open drawing the fourth (far rear) paw is visible between the forefeet.
	var beats := [.5, .08, 0.0, .58] if opened else [.5, 0.0, .58]
	var shifts := PackedVector2Array()
	for i in beats.size():
		var beat := fposmod(distance / length + float(beats[i]), 1.0)
		var slide := .25 - beat
		var lift := 0.0
		if beat > .5:
			var t := (beat - .5) * 2.0
			# Reverse the on-screen displacement through the supporting half;
			# the swing rejoins that velocity at both ends of the stroke.
			slide += smoothstep(0.0, 1.0, t)
			lift = sin(PI * t) * (2.7 if stone else 4.1)
			if i == beats.size() - 1:
				lift *= .85
		shifts.append(tangent * (length * slide) - Vector2(0, lift))
	return shifts

static func draw_walk(view: Node2D, id: String, texture: Texture2D, rect: Rect2, tint: Color,
		distance: float, tangent: Vector2, walking: bool) -> void:
	if not walking:
		view.draw_texture_rect(texture, rect, false, tint)
		return
	var stone := id == "G050"
	var opened := stone and texture.resource_path.get_file() == "cast.png"
	var rails: Array = (OPEN if opened else CLOSED) if stone else STREAM
	var shifts := foot_offsets(id, distance, tangent, opened)
	var length := ROCK_STRIDE if stone else STREAM_STRIDE
	var midstep := sin(TAU * distance / length)
	var body := Vector2(0, -(.85 if stone else 1.45) * midstep * midstep)
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var columns := 2 + rails.size() * 2
	for r in ROWS.size():
		var y := float(ROWS[r])
		var weight := smoothstep(252.0 if stone else 240.0, 330.0, y)
		if stone and not opened:
			weight = smoothstep(274.0, 340.0, y)
		for c in columns:
			var x := 0.0 if c == 0 else 512.0
			var shift := body
			if c > 0 and c < columns - 1:
				var leg := (c - 1) >> 1
				x = float(rails[leg][(c - 1) % 2])
				shift = body.lerp(shifts[leg], weight)
			var coord := Vector2(x / 512.0, y / 384.0)
			vertices.append(rect.position + coord * rect.size + shift)
			uv.append(coord)
			if r > 0 and c > 0:
				var i := vertices.size() - 1
				var j := i - columns
				indices.append_array(PackedInt32Array([j-1, j, i-1, i-1, j, i]))
	RenderingServer.canvas_item_add_triangle_array(view.get_canvas_item(), indices, vertices,
		PackedColorArray([tint]), uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
