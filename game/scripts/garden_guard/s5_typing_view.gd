extends Control

const CANVAS := Vector2i(272, 148)
const INK := Color("69493d")
const RIG := preload("res://scripts/garden_guard/s5_typing_rig.gdshader")
const GAZE_CENTERS := [Vector2(68, 73), Vector2(199, 74)]
var rig := ShaderMaterial.new()
var look := [Vector2.ZERO, Vector2.ZERO]
var press_time := Vector2.ZERO
var hand_depth := Vector2.ZERO
var space_time := 0.0
var space_depth := 0.0
var elapsed := 0.0
var reduced_motion := false
var keys := StyleBoxFlat.new()
var keyboard := StyleBoxFlat.new()

func setup(art: RefCounted) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var sheet := TextureRect.new()
	sheet.name = "TypingArtwork"
	sheet.texture = art.texture("s5_typing_duet")
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.position = Vector2(0, 2)
	sheet.size = Vector2(272, 136)
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	rig.shader = RIG
	sheet.material = rig
	add_child(sheet)
	for style in [keys, keyboard]:
		style.set_border_width_all(1)
		style.border_color = INK
		style.set_corner_radius_all(3)
	keyboard.set_corner_radius_all(8)
	keyboard.set_border_width_all(2)
	keyboard.bg_color = Color("e0ae84")

func feed(signals: PackedByteArray) -> void:
	for value in signals:
		if value in [1, 2, 3, 6, 7, 8]:
			var lane := value - 5 if value >= 6 else value
			var hand := 0 if lane == 1 else 1
			press_time[hand] = .008 if value >= 6 else .055
			hand_depth[hand] = 1.3 if lane == 3 else 1.0
		elif value in [9, 11]:
			space_time = .008 if value == 11 else .055
			space_depth = 1.0
		elif value == 10:
			space_time = minf(space_time, .025)
		elif value in [4, 5]:
			# A fast make/break in one frame still gets one visible downstroke.
			press_time[value - 4] = minf(press_time[value - 4], .025)
	if not signals.is_empty():
		update_rig()

func reset() -> void:
	press_time = Vector2.ZERO
	hand_depth = Vector2.ZERO
	space_time = 0.0
	space_depth = 0.0
	update_rig()

func advance(dt: float, cursor: Vector2, reduced: bool) -> void:
	reduced_motion = reduced
	elapsed += minf(dt, .1)
	for actor in 2:
		var center: Vector2 = GAZE_CENTERS[actor]
		var direction := ((cursor - center) / 45.0).limit_length()
		look[actor] = look[actor].lerp(direction, 1.0 - exp(-22.0 * dt))
	for hand in 2:
		press_time[hand] = maxf(0.0, press_time[hand] - dt)
		if press_time[hand] == 0.0:
			hand_depth[hand] = move_toward(hand_depth[hand], 0.0, dt * 34.0)
	space_time = maxf(0.0, space_time - dt)
	if space_time == 0.0:
		space_depth = move_toward(space_depth, 0.0, dt * 34.0)
	update_rig()

func update_rig() -> void:
	var motion := .55 if reduced_motion else 1.0
	rig.set_shader_parameter("blue_hands", Vector2(hand_depth.x, maxf(hand_depth.y, space_depth)) * motion)
	rig.set_shader_parameter("orange_hands", Vector2(maxf(hand_depth.x, space_depth), hand_depth.y) * motion)
	rig.set_shader_parameter("blue_gaze", look[0])
	rig.set_shader_parameter("orange_gaze", look[1])
	rig.set_shader_parameter("blink", Vector2.ZERO if reduced_motion else Vector2(blink_amount(elapsed), blink_amount(elapsed + 2.1)))
	rig.set_shader_parameter("tail_motion", 0.0 if reduced_motion else maxf(space_depth, maxf(hand_depth.x, hand_depth.y)))

func blink_amount(time: float) -> float:
	var cycle := fmod(time, 6.7)
	return smoothstep(6.54, 6.61, cycle) * (1.0 - smoothstep(6.62, 6.69, cycle))

func _draw() -> void:
	draw_style_box(keyboard, Rect2(27, 111, 218, 34))
	for row in 2:
		for col in 12:
			keys.bg_color = Color("fff0d8") if (col + row) % 5 else Color("f5d4ae")
			draw_style_box(keys, Rect2(34 + col * 17, 116 + row * 8, 14, 7))
	keys.bg_color = Color("fff0d8")
	draw_style_box(keys, Rect2(107, 133, 58, 7))
