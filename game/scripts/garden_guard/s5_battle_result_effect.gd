extends Control

signal finished

const GOLD := Color("ffda82")
const EMBER := Color("efaa85")
const CONFETTI := [Color("ffd376"), Color("fcf0b4"), Color("bde194"), Color("fff6dc"), Color("f1aa84")]

var won := false
var elapsed := 0.0
var reduced_motion := false
var duration := 1.6
var center := Vector2.ZERO
var focus_point := Vector2.ZERO
var accent := GOLD
var banner: Control
var sparks: Array[Vector4] = []

func play(victory: bool, detail: String, field: Rect2, focus: Vector2, guards: PackedVector2Array, reduced: bool, large_text: bool) -> void:
	won = victory
	reduced_motion = reduced
	duration = 0.85 if reduced else (1.6 if won else 1.45)
	center = field.get_center() - Vector2(0, 9)
	focus_point = focus
	accent = GOLD if won else EMBER
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 40

	banner = Panel.new()
	banner.name = "OutcomeBanner"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.size = Vector2(470, 132)
	banner.pivot_offset = banner.size * 0.5
	var style := StyleBoxFlat.new()
	style.bg_color = Color("304739") if won else Color("49343a")
	style.border_color = accent
	style.set_border_width_all(2)
	style.set_corner_radius_all(24)
	style.shadow_color = Color(0.10, 0.08, 0.07, 0.5)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 5)
	banner.add_theme_stylebox_override("panel", style)
	add_child(banner)
	var emblem := Node2D.new()
	emblem.position = Vector2(235, 0)
	emblem.draw.connect(draw_emblem.bind(emblem))
	banner.add_child(emblem)

	banner_label("守护胜利" if won else "守护失败", Rect2(0, 31, 470, 55), 51 if large_text else 46, Color("fff3de"))
	banner_label(detail, Rect2(0, 89, 470, 27), 23 if large_text else 20, accent)
	var skip_style := StyleBoxFlat.new()
	skip_style.bg_color = Color(0.14, 0.11, 0.12, 0.85)
	skip_style.set_corner_radius_all(13)
	banner_label("点击或按空格查看结算", Rect2(113, 146, 244, 30), 18 if large_text else 16, Color("fff3de")).add_theme_stylebox_override("normal", skip_style)
	if not reduced_motion and won:
		for guard in guards:
			for i in range(7):
				sparks.append(Vector4(guard.x, guard.y, TAU * i / 7.0, 55.0 + 9.0 * (i % 3)))
	update_banner()

func banner_label(value: String, bounds: Rect2, font_size: int, color: Color) -> Label:
	var item := Label.new()
	item.text = value
	item.position = bounds.position
	item.size = bounds.size
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	banner.add_child(item)
	return item

func draw_emblem(emblem: Node2D) -> void:
	emblem.draw_circle(Vector2.ZERO, 28.0, accent, true, -1.0, true)
	var ink := Color("304739") if won else Color("49343a")
	emblem.draw_circle(Vector2.ZERO, 24.0, ink, true, -1.0, true)
	if won:
		emblem.draw_polyline(PackedVector2Array([Vector2(-11, 0), Vector2(-3, 8), Vector2(13, -8)]), accent, 4.0, true)
	else:
		emblem.draw_line(Vector2(-8, -8), Vector2(8, 8), accent, 4.0, true)
		emblem.draw_line(Vector2(-8, 8), Vector2(8, -8), accent, 4.0, true)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		finished.emit()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		finished.emit()
		return
	update_banner()
	queue_redraw()

func update_banner() -> void:
	var reveal := smoothstep(0.14, 0.43, elapsed) if not reduced_motion else smoothstep(0.0, 0.14, elapsed)
	var rest := center - banner.size * 0.5
	banner.modulate.a = reveal
	banner.position = rest if reduced_motion else rest + Vector2(0, (20.0 if won else -16.0) * (1.0 - reveal))
	if won and not reduced_motion:
		banner.scale = Vector2.ONE * (0.88 + 0.12 * reveal + 0.06 * sin(PI * reveal))

func guardian_lift(id: int) -> float:
	if not won or reduced_motion:
		return 0.0
	var hop := clampf((elapsed - 0.08 - (id % 4) * 0.045) / 0.53, 0.0, 1.0)
	return 21.0 * sin(hop * PI)

const CombatMarks = preload("res://scripts/garden_guard/s7_4_combat_marks.gd")

func _draw() -> void:
	var shade := smoothstep(0.0, 0.27, elapsed)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.13, 0.23, 0.16, 0.22 * shade) if won else Color(0.19, 0.09, 0.14, 0.49 * shade))
	if won:
		if not reduced_motion:
			draw_celebration()
	else:
		draw_impact(shade)

func draw_celebration() -> void:
	for i in range(58):
		var age := elapsed - (i % 9) * 0.045
		if age < 0.0:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var spread := float((i * 19) % 31) / 30.0
		var lift := float((i * 13) % 23) / 22.0
		var launch := center + Vector2(side * 165.0, 46.0)
		var travel := Vector2(side * (115.0 + 250.0 * spread) * age, -(175.0 + 400.0 * lift) * age + 212.0 * age * age)
		var tint: Color = CONFETTI[i % CONFETTI.size()]
		tint.a = 1.0 - smoothstep(0.74, 1.48, age)
		draw_set_transform(launch + travel, i * 0.82 + 6.0 * age * side)
		draw_rect(Rect2(-2.5, -4.0, 5.0, 8.0 + 4.0 * lift), tint)
	draw_set_transform(Vector2.ZERO)
	for spark in sparks:
		var age := clampf((elapsed - 0.07) / 0.64, 0.0, 1.0)
		var point := Vector2(spark.x, spark.y) + Vector2.from_angle(spark.z) * spark.w * age - Vector2(0, 36.0 * age)
		draw_circle(point, 3.5 * (1.0 - age), Color(GOLD, sin(PI * age)), true, -1.0, true)

func draw_impact(shade: float) -> void:
	CombatMarks.wash(self,focus_point,Vector2(46,27),EMBER,.56*shade)
	CombatMarks.dabs(self,focus_point,Vector2(42,23),EMBER,.86*shade,5,.3)
	if reduced_motion:
		return
	var age := clampf(elapsed / 0.57, 0.0, 1.0)
	var reach := lerpf(24.0,94.0,age)
	CombatMarks.dabs(self,focus_point,Vector2(reach,reach*.53),EMBER,.91*(1.0-age),7,.28)
	for i in range(10):
		var ray := Vector2.from_angle(TAU * i / 10.0)
		var tip := focus_point + ray * (34.0 + 54.0 * age)
		draw_line(tip, tip + ray * 14.0, Color(EMBER, 0.95 * (1.0 - age)), 2.0, true)
