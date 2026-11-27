extends Control

const FIELD := Rect2(22, 69, 436, 268)
const FELT := """
shader_type canvas_item;
render_mode unshaded;
float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
void fragment() {
	vec2 uv = UV;
	vec2 p = floor(uv * vec2(660.0, 400.0));
	float n = grain(p);
	float weave = mod(p.x + p.y, 2.0) * .013;
	float light = max(0.0, 1.0 - distance(uv, vec2(.43, .23)) * 1.2);
	float edge = smoothstep(0.0, .045, min(min(uv.x, 1.0-uv.x), min(uv.y, 1.0-uv.y)));
	float pin = 1.0 - smoothstep(0.0, .13, length(fract(uv * vec2(21.0, 13.0)) - .5));
	vec3 base = mix(vec3(.070, .145, .115), vec3(.173, .295, .201), light);
	base = base * mix(.65, 1.0, edge) + (n - .5) * .034 + weave + pin * .014;
	COLOR = vec4(base, 1.0);
}
"""

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var cloth := ColorRect.new()
	cloth.position = FIELD.position
	cloth.size = FIELD.size
	cloth.mouse_filter = MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = FELT
	var fabric := ShaderMaterial.new()
	fabric.shader = shader
	cloth.material = fabric
	add_child(cloth)
	var markings := Control.new()
	markings.mouse_filter = MOUSE_FILTER_IGNORE
	markings.draw.connect(draw_markings.bind(markings))
	add_child(markings)

func bevel(rect: Rect2, color: Color, corner: int = 0) -> void:
	var face := StyleBoxFlat.new()
	face.bg_color = color
	face.set_corner_radius_all(corner)
	face.anti_aliasing = true
	draw_style_box(face, rect)

func _draw() -> void:
	bevel(Rect2(5, 5, 470, 391), Color("211811"), 15)
	bevel(Rect2(6, 4, 468, 387), Color("70442d"), 14)
	bevel(Rect2(9, 6, 462, 382), Color("b8804e"), 11)
	bevel(Rect2(10, 8, 460, 377), Color("583221"), 10)
	bevel(Rect2(12, 9, 456, 374), Color("34291f"), 8)
	wood(Rect2(14, 53, 452, 15), false)
	wood(Rect2(14, 335, 452, 13), false)
	wood(Rect2(10, 64, 13, 273), true)
	wood(Rect2(457, 64, 13, 273), true)
	# Brass between the timber and the inset play surface.
	draw_rect(Rect2(20, 67, 440, 272), Color("1a1d17"))
	draw_rect(Rect2(20, 67, 440, 272), Color("dfad66"), false, 1)
	draw_line(Vector2(22, 54), Vector2(458, 54), Color("d6a166"), 1.2, true)
	draw_line(Vector2(21, 347), Vector2(459, 347), Color("e2a769"), 1.2, true)
	for p in [Vector2(18, 60), Vector2(462, 60), Vector2(18, 342), Vector2(462, 342)]:
		draw_circle(p + Vector2(0, 1), 3.6, Color("422d1d"), true, -1, true)
		draw_circle(p, 2.7, Color("be965d"), true, -1, true)
		draw_line(p - Vector2(1.4, 0), p + Vector2(1.4, 0), Color("61432b"), 1, true)
	for side in [-1, 1]:
		var x: float = 240.0 + 172.0 * side
		var points := PackedVector2Array([Vector2(x - 41, 62), Vector2(x - 13, 60), Vector2(x + 15, 61), Vector2(x + 40, 58)])
		draw_polyline(points, Color("6c7348"), 1.4, true)
		for i in range(5):
			var p := Vector2(x - 34 + i * 13, 60)
			var flip := float(1 - 2 * (i % 2))
			draw_colored_polygon(PackedVector2Array([p, p + Vector2(3, -3 * flip),
				p + Vector2(10, -4 * flip), p + Vector2(6, 1 * flip)]), Color("a1a665"))
	for p in [Vector2(157, 18), Vector2(242, 18), Vector2(299, 18), Vector2(354, 18)]:
		draw_line(p, p + Vector2(0, 25), Color("6e533a"), 1, true)
	bevel(Rect2(364, 11, 92, 38), Color("221d16"), 6)
	draw_line(Vector2(370, 48), Vector2(450, 48), Color("967043"), 1, true)

func wood(rect: Rect2, vertical: bool) -> void:
	draw_rect(rect, Color("89502f"))
	var across := rect.size.x if vertical else rect.size.y
	var length := rect.size.y if vertical else rect.size.x
	for i in range(2, int(across) - 1):
		var line := PackedVector2Array()
		for j in range(29):
			var x := float(j) / 28.0 * length
			var y := i + sin(j * .37 + i * .65) * .70 + sin(j * .81 + i * .44) * .31
			line.append(rect.position + (Vector2(y, x) if vertical else Vector2(x, y)))
		var ink := Color("d59a5d") if i % 3 == 0 else Color("492b1d")
		draw_polyline(line, Color(ink, .26 if i % 2 == 0 else .40), .8, true)

func draw_markings(canvas: Control) -> void:
	var brass := Color(.69, .75, .53, .17)
	var center := Vector2(240, 211)
	canvas.draw_arc(center, 48, 0, TAU, 56, Color(brass, .08), 1, true)
	canvas.draw_arc(center, 43, 0, TAU, 56, Color(brass, .055), 1, true)
	# A subtle wheat motif pressed into the felt.
	for side in [-1, 1]:
		var points := PackedVector2Array()
		for i in range(9):
			var t := i / 8.0
			var p := center + Vector2(side * (9 + 16 * t + 8 * sin(PI * t)), 28 - 56 * t)
			points.append(p)
			if i not in [0, 8]:
				canvas.draw_colored_polygon(PackedVector2Array([p, p + Vector2(side * 3, -6),
					p + Vector2(side * 9, -9), p + Vector2(side * 6, -2)]), Color(brass, .095))
		canvas.draw_polyline(points, Color(brass, .11), 1, true)
	for side in [-1, 1]:
		var x: float = 240.0 + 208 * side
		canvas.draw_line(Vector2(x, 77), Vector2(x, 329), Color(brass, .13), 1, true)
		for y in range(84, 329, 20):
			var point := Vector2(x, y)
			canvas.draw_line(point, point + Vector2(-side * (7 if y % 40 == 4 else 4), 0), brass, 1, true)
	canvas.draw_dashed_line(Vector2(37, 326), Vector2(443, 326), Color(brass, .34), 1, 7)
