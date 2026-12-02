extends Control

const Actors = preload("res://scripts/garden_guard/s6_typing_actors.gd")

const CANVAS := Vector2i(268, 282)
const GUARD_X := 134.0
const FLOOR_Y := 238.0
const BOARD := Rect2(71, 156, 116, 34)
const KEY_ORIGIN := Vector2(76.0, 159)
const KEY_UNIT := Vector2(7.1, 5.5)
const KEY_TRAVEL := .8
const MOUSE_CENTER := Vector2(204, 172)
const MOUSE_HOLD_TIME := .45
const MOUSE_KEY_GUARD := .24
const PAW_SHOULDERS := [Vector2(120, 145), Vector2(151, 145)]
const PAW_REST := [Vector2(124, 139), Vector2(145, 139)]
const PAW_BEAT := [Vector2(116, 165), Vector2(146, 165)]
const UPPER_ARM := 30.0
const FOREARM := 28.0
const GAZE_SHADER := preload("res://scripts/garden_guard/s5_typing_gaze.gdshader")
const DROWSY_AFTER := 21.0
const SLEEP_AFTER := 26.0
const FUR := Color("f3a464")
const STRIPE := Color("cd7947")
const CREAM := Color("ffe1c8")
const OUTLINE := Color("633720")
const KEY_RETURN_TIME := .033
const RELEASE := 512
const STRIKE_TIME := .12
const CONTACT_AT := .056
const REBOUND_AT := .091
const FLASH_TIME := .12

# Keyboard layout, body spring, bent rest paw, exponential paw follow and
# gaze clamping adapted from KuroCat, commit 3279a8af377c33149f9cd0318da0025a8d1427be.
# MIT: res://assets/garden_guard_s5_typing/KUROCAT-LICENSE.txt
class Spring:
	var value := 0.0
	var velocity := 0.0

	func step(target: float, dt: float, frequency: float, damping: float) -> float:
		var omega := TAU * frequency
		var steps := maxi(1, ceili(dt * 240.0))
		var interval := dt / steps
		for _step in steps:
			velocity += (omega * omega * (target - value) - 2.0 * damping * omega * velocity) * interval
			value += velocity * interval
		return value

	func kick(impulse: float) -> void:
		velocity += impulse

	func reset() -> void:
		value = 0.0
		velocity = 0.0

var key_map: Dictionary = {}
var keycaps: Dictionary = {}
var held: Dictionary = {}
var held_keycaps: Dictionary = {}
var flashes: Dictionary = {}
var bubbles: Array[Dictionary] = []
var contacts := PackedVector2Array(PAW_REST)
var rest_hands := PackedVector2Array(PAW_REST)
var shoulders := PackedVector2Array(PAW_SHOULDERS)
var rhythm_targets := PackedVector2Array(PAW_BEAT)
var part_textures: Array[Texture2D] = []
var actor_id := ""
var requested_actor := ""
var canvas := CANVAS
var strikes: Array[Dictionary] = [{}, {}]
var strike_sequence := 0
var next_space_hand := 0
var next_rhythm_hand := 0
var reduced_motion := false
var key_feedback := false
var clock := 0.0
var look := Vector2.ZERO
var body_spring := Spring.new()
var head_spring := Spring.new()
var label_font: Font
var anchors: Dictionary
var art_layers: Dictionary = {}
var head_sprite: Sprite2D
var gaze_material: ShaderMaterial
var reach_mix := Vector2.ZERO
var body_pivot := Vector2.ZERO
var head_pivot := Vector2.ZERO
var tail_pivot := Vector2.ZERO
var sleep_mix := 0.0
var last_activity := 0.0
var last_cursor := Vector2.INF
var mouse_until := -1.0
var mouse_motion_until := -1.0
var last_key_at := -1.0
var mouse_rest := MOUSE_CENTER + Vector2(-9.0, -5.5)
var mouse_buttons := 0
var mouse_pulses := Vector3.ZERO
var wheel_until := -1.0
var wheel_direction := 0.0
var mouse_motion := Vector2.ZERO
var mouse_mix := 0.0
var board_style := StyleBoxFlat.new()
var cap_shadow := StyleBoxFlat.new()
var cap_face := StyleBoxFlat.new()
var bubble_style := StyleBoxFlat.new()

func setup(art: RefCounted, feedback: bool, reduced: bool, font: Font, actor := Actors.DEFAULT) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(CANVAS)
	key_feedback = feedback
	reduced_motion = reduced
	label_font = font if font != null else ThemeDB.fallback_font
	head_sprite = Sprite2D.new()
	head_sprite.name = "Head"
	head_sprite.centered = false
	gaze_material = ShaderMaterial.new()
	gaze_material.shader = GAZE_SHADER
	add_child(head_sprite)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_typing_keyboard.json"))
	for key: Dictionary in layout.keys:
		# The cat sits across the desk, with the spacebar nearest its paws.
		var position_from_camera := Vector2(layout.units - key.x - key.width, layout.rows - 1 - key.row)
		key.rect = Rect2(KEY_ORIGIN + position_from_camera * KEY_UNIT,
			Vector2(key.width * KEY_UNIT.x - .9, KEY_UNIT.y - 1.0))
		keycaps[key.id] = key
		for scan: int in key.scans:
			key_map[scan] = key
	board_style.set_corner_radius_all(8)
	board_style.set_border_width_all(1)
	board_style.border_color = Color("59583d")
	cap_shadow.set_corner_radius_all(2)
	cap_shadow.bg_color = Color("8c805e")
	cap_face.set_corner_radius_all(2)
	bubble_style.set_corner_radius_all(6)
	bubble_style.set_border_width_all(1)
	bubble_style.border_color = Color("78472e")
	bubble_style.bg_color = Color("fff3d9")
	set_actor(art, actor)

func set_actor(art: RefCounted, desired: String) -> bool:
	var pose := Actors.spec(desired)
	var resolved := desired
	if not Actors.available(art, pose):
		resolved = Actors.DEFAULT
		pose = Actors.spec(resolved)
		if not Actors.available(art, pose):
			return false
	var loaded := {}
	for layer: String in pose.layers:
		var spec: Dictionary = pose.layers[layer]
		var coords: Array = spec.rect
		var rect := Rect2(coords[0], coords[1], coords[2], coords[3])
		var texture: Texture2D = art.texture(spec.alias)
		if texture == null:
			if resolved != Actors.DEFAULT:
				set_actor(art, Actors.DEFAULT)
			return false
		loaded[layer] = {"texture": texture, "rect": rect}
	var parts: Array[Texture2D] = []
	for hand: Dictionary in pose.hands:
		if hand.has("alias"):
			var texture: Texture2D = art.texture(hand.alias)
			if texture == null:
				if resolved != Actors.DEFAULT:
					set_actor(art, Actors.DEFAULT)
				return false
			parts.append(texture)
	anchors = pose
	actor_id = resolved
	requested_actor = desired
	art_layers = loaded
	part_textures = parts
	canvas = Vector2i(point(pose.get("canvas", [CANVAS.x, CANVAS.y])))
	size = Vector2(canvas)
	body_pivot = point(pose.body_pivot)
	head_pivot = point(pose.get("head_pivot", pose.body_pivot))
	tail_pivot = point(pose.get("tail_pivot", pose.body_pivot))
	mouse_rest = point(pose.get("mouse_contact", [MOUSE_CENTER.x - 9.0, MOUSE_CENTER.y - 5.5]))
	shoulders = PackedVector2Array(PAW_SHOULDERS)
	rest_hands = PackedVector2Array(PAW_REST)
	rhythm_targets = PackedVector2Array(PAW_BEAT)
	if not part_textures.is_empty():
		for index in 2:
			shoulders[index] = point(pose.hands[index].shoulder)
			rest_hands[index] = point(pose.hands[index].rest)
			rhythm_targets[index] = point(pose.hands[index].beat)
	head_sprite.hide()
	head_sprite.texture = null
	reset()
	return resolved == desired

static func point(coords: Array) -> Vector2:
	return Vector2(coords[0], coords[1])

func set_key_feedback(enabled: bool) -> void:
	key_feedback = enabled
	reset()

func feed(events: PackedInt32Array) -> void:
	if not key_feedback:
		return
	for packet in events:
		var scan := packet & (RELEASE - 1)
		if (packet & RELEASE) == 0:
			note_key_activity()
		if not key_map.has(scan):
			continue
		var key: Dictionary = key_map[scan]
		var id: String = key.id
		if packet & RELEASE:
			if held.erase(scan):
				var count: int = held_keycaps[id] - 1
				if count == 0:
					held_keycaps.erase(id)
					if not reduced_motion:
						flashes[id] = maxf(flashes.get(id, clock), clock + KEY_RETURN_TIME)
				else:
					held_keycaps[id] = count
			continue
		if held.has(scan):
			# The held cap already provides feedback for an OS key repeat.
			continue
		var hand := choose_hand(key)
		strike_sequence += 1
		held[scan] = {"id": id, "hand": hand, "order": strike_sequence}
		held_keycaps[id] = held_keycaps.get(id, 0) + 1
		flashes[id] = clock + FLASH_TIME
		if hand >= 0:
			start_strike(hand, key_contact(key, hand), key, scan)
		if not reduced_motion:
			bubbles.append({"pos": key.rect.get_center(), "label": key.label, "until": clock + .30})
			if bubbles.size() > 4:
				bubbles.pop_front()
	queue_redraw()

func note_key_activity() -> void:
	last_activity = clock
	last_key_at = clock
	mouse_motion_until = -1.0

func feed_rhythm(taps: int) -> void:
	note_key_activity()
	var using_mouse := mouse_engaged()
	for _tap in mini(taps, 1 if using_mouse else 2):
		var hand := 0 if using_mouse else next_rhythm_hand
		next_rhythm_hand = 1 - hand
		start_strike(hand, rhythm_targets[hand])
	queue_redraw()

func feed_mouse(flags: int) -> void:
	last_activity = clock
	mouse_until = clock + MOUSE_HOLD_TIME
	for button in 3:
		var mask := 1 << button
		if flags & (1 << (button * 2)):
			mouse_buttons |= mask
			mouse_pulses[button] = .15
		if flags & (2 << (button * 2)):
			mouse_buttons &= ~mask
	if flags & 0xc0:
		wheel_until = clock + .22
		wheel_direction = 1.0 if flags & 0x40 else -1.0
	queue_redraw()

func mouse_engaged() -> bool:
	return mouse_buttons != 0 or clock < mouse_until or clock < mouse_motion_until

func mouse_contact() -> Vector2:
	var click := maxf(mouse_button_strength(0), maxf(mouse_button_strength(1), mouse_button_strength(2)))
	return mouse_rest + Vector2(5.0 * mouse_button_strength(1), click * 2.7) + mouse_motion

func mouse_button_strength(button: int) -> float:
	return 1.0 if mouse_buttons & (1 << button) else clampf(mouse_pulses[button] / .11, 0.0, 1.0)

func choose_hand(key: Dictionary) -> int:
	var left_busy := hand_busy(0)
	var right_busy := hand_busy(1)
	if mouse_engaged() and not right_busy:
		var aim: Vector2 = key.rect.get_center()
		return -1 if left_busy or aim.distance_to(shoulders[0]) > UPPER_ARM + FOREARM else 0
	if left_busy and right_busy:
		return -1
	if key.id != "space":
		var rect: Rect2 = key.rect
		return 0 if rect.get_center().x < GUARD_X else 1
	var hand := next_space_hand
	if (left_busy if hand == 0 else right_busy):
		hand = 1 - hand
	next_space_hand = 1 - hand
	return hand

func hand_busy(hand: int) -> bool:
	return not strikes[hand].is_empty() or not latest_held_key_for(hand).is_empty()

func key_contact(key: Dictionary, hand: int) -> Vector2:
	var rect: Rect2 = key.rect
	var position := rect.get_center() + Vector2(0, cap_depth(key.id))
	if key.id == "space":
		position.x = lerpf(rect.position.x, rect.end.x, .32 if hand == 0 else .68)
	return position

func start_strike(hand: int, target: Vector2, key: Dictionary = {}, scan := -1) -> void:
	var current := strikes[hand]
	if not current.is_empty():
		var age: float = clock - current.start
		# Keep an airborne strike on course. One packet batch can change its
		# initial target, and the caps still acknowledge every separate tap.
		if is_zero_approx(age):
			current.target = target
			current.key = key
			current.scan = scan
			return
		if age < REBOUND_AT:
			return
	strikes[hand] = {"start": clock, "origin": contacts[hand], "target": target, "key": key, "scan": scan}
	if not reduced_motion:
		var side := -1.0 if hand == 0 else 1.0
		body_spring.kick(side * .40)
		head_spring.kick(side * .50)

func reset() -> void:
	held.clear()
	held_keycaps.clear()
	flashes.clear()
	bubbles.clear()
	strikes = [{}, {}]
	contacts = rest_hands.duplicate()
	strike_sequence = 0
	next_space_hand = 0
	next_rhythm_hand = 0
	clock = 0.0
	last_activity = 0.0
	sleep_mix = 0.0
	last_cursor = Vector2.INF
	mouse_until = -1.0
	mouse_motion_until = -1.0
	last_key_at = -1.0
	reach_mix = Vector2.ZERO
	mouse_buttons = 0
	mouse_pulses = Vector3.ZERO
	wheel_until = -1.0
	wheel_direction = 0.0
	mouse_motion = Vector2.ZERO
	mouse_mix = 0.0
	look = Vector2.ZERO
	body_spring.reset()
	head_spring.reset()
	queue_redraw()

func latest_held_key_for(hand: int) -> Dictionary:
	var latest := {}
	for entry: Dictionary in held.values():
		if entry.hand == hand and entry.order > latest.get("order", -1):
			latest = entry
	return latest

func cap_depth(id: String) -> float:
	if reduced_motion:
		return KEY_TRAVEL if held_keycaps.has(id) else 0.0
	if held_keycaps.has(id):
		return KEY_TRAVEL
	return KEY_TRAVEL * clampf((flashes.get(id, clock) - clock) / KEY_RETURN_TIME, 0.0, 1.0)

func input_animating() -> bool:
	return clock - last_activity < .55 or not held.is_empty() or mouse_engaged()

func advance(dt: float, cursor: Vector2, reduced: bool) -> void:
	if dt > .5:
		reset()
	dt = clampf(dt, 0.0, .09)
	clock += dt
	reduced_motion = reduced
	for id in flashes.keys():
		if flashes[id] <= clock:
			flashes.erase(id)
	while not bubbles.is_empty() and bubbles[0].until <= clock:
		bubbles.pop_front()
	var pointer_delta := cursor - last_cursor if last_cursor.is_finite() else Vector2.ZERO
	if pointer_delta.length_squared() >= 16.0:
		last_activity = clock
		# Gaze always follows. A twitch during typing must not put the other paw on the mouse.
		if not reduced and clock - last_key_at > MOUSE_KEY_GUARD and not hand_busy(1) and held.is_empty():
			mouse_motion_until = clock + MOUSE_HOLD_TIME
			mouse_motion = (mouse_motion + (pointer_delta * .065).limit_length(1.2)).limit_length(2.4)
	if not last_cursor.is_finite() or pointer_delta.length_squared() >= 16.0:
		last_cursor = cursor
	mouse_motion = Vector2.ZERO if reduced else mouse_motion.lerp(Vector2.ZERO, 1.0 - exp(-dt * 11.0))
	mouse_pulses = (mouse_pulses - Vector3.ONE * dt).max(Vector3.ZERO)
	var target_mouse := 1.0 if mouse_engaged() and not hand_busy(1) else 0.0
	mouse_mix = target_mouse if reduced else lerpf(mouse_mix, target_mouse, 1.0 - exp(-dt * 24.0))
	if absf(mouse_mix - target_mouse) < .015:
		mouse_mix = target_mouse
	if not held.is_empty() or mouse_engaged():
		last_activity = clock
	var quiet := clock - last_activity
	var target_sleep := 1.0 if quiet >= SLEEP_AFTER and art_layers.has("sleep") else 0.0
	sleep_mix = 0.0 if reduced else move_toward(sleep_mix, target_sleep, dt * (2.5 if target_sleep > 0.0 else 6.0))

	var gaze := ((cursor - Vector2(GUARD_X + 17.0, 77.0)) / 118.0).limit_length()
	look = Vector2.ZERO if reduced else look.lerp(gaze, 1.0 - exp(-dt * 18.0))
	for hand in 2:
		update_paw(hand, dt)
	var lean := 0.0
	for hand in 2:
		lean += (contacts[hand].x - rest_hands[hand].x) * reach_mix[hand]
	var drowse := smoothstep(DROWSY_AFTER, SLEEP_AFTER, quiet)
	body_spring.step(clampf(lean / 650.0, -.075, .075), dt, 4.5, .8)
	head_spring.step(look.x * .085 + drowse * .10, dt, 2.4, .76)
	queue_redraw()

func update_paw(hand: int, dt: float) -> void:
	var strike := strikes[hand]
	var held_key := latest_held_key_for(hand)
	var resting := rest_hands[hand] if held_key.is_empty() else key_contact(keycaps[held_key.id], hand)
	var gripping_mouse := hand == 1 and mouse_mix > 0.0 and strike.is_empty() and held_key.is_empty()
	if gripping_mouse:
		resting = mouse_contact() if mouse_engaged() else resting.lerp(mouse_contact(), mouse_mix)
	var working := not strike.is_empty() or not held_key.is_empty() or gripping_mouse
	var wanted := (mouse_mix if gripping_mouse else 1.0) if working else 0.0
	reach_mix[hand] = wanted if reduced_motion else lerpf(reach_mix[hand], wanted, 1.0 - exp(-dt * 31.0))
	if absf(reach_mix[hand] - wanted) < .02:
		reach_mix[hand] = wanted
	if strike.is_empty():
		var follow_rate := 32.0 if gripping_mouse else (42.0 if working else 27.0)
		contacts[hand] = resting if reduced_motion else contacts[hand].lerp(resting, 1.0 - exp(-dt * follow_rate))
		if contacts[hand].distance_squared_to(resting) < .16:
			contacts[hand] = resting
		return
	var elapsed: float = clock - strike.start
	var target: Vector2 = strike.target if strike.key.is_empty() else key_contact(strike.key, hand)
	if elapsed >= STRIKE_TIME:
		strikes[hand] = {}
		contacts[hand] = resting
	elif reduced_motion or elapsed >= CONTACT_AT:
		contacts[hand] = target.lerp(resting, smoothstep(REBOUND_AT, STRIKE_TIME, elapsed))
	else:
		var progress := elapsed / CONTACT_AT
		var origin: Vector2 = strike.origin
		contacts[hand] = origin.lerp(target, smoothstep(0., 1., progress)) - Vector2(0, sin(PI * progress) * 5.0)

func _draw() -> void:
	if art_layers.is_empty():
		return
	var awake := 1.0 - sleep_mix
	var rock := 0.0 if reduced_motion else body_spring.value
	var body_transform := live_body_transform()
	var tail_angle := 0.0 if reduced_motion else sin(clock * 2.7) * .04 - rock * .55
	draw_ground()
	draw_desk_legs()
	if awake > 0.0:
		draw_layer("tail", body_transform * around(tail_pivot, tail_angle), awake)
		var period := float(anchors.get("expression_period", 0.0))
		var expression := not reduced_motion and art_layers.has("expression") and period > 0.0 and fposmod(clock, period) > period - .24
		draw_layer("expression" if expression else "body", body_transform, awake)
	draw_desk_surface()
	if sleep_mix > 0.0:
		draw_layer("sleep", Transform2D(0.0, point(anchors.get("sleep_shift", [0, -62]))), sleep_mix)
	draw_board()
	draw_mouse()
	if awake > 0.0:
		for hand in 2:
			if part_textures.is_empty():
				draw_paw(hand, body_transform, awake)
			else:
				draw_art_part(hand, body_transform, awake)
	var head_angle := 0.0 if reduced_motion else head_spring.value
	var head_transform := body_transform * around(head_pivot, head_angle, Vector2.ONE, Vector2(0, sleep_mix * 21.0))
	if art_layers.has("head"):
		update_head(head_transform, awake)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if not reduced_motion:
		draw_bubbles()

func live_body_transform() -> Transform2D:
	var breathing := 0.0 if reduced_motion else sin(clock * 2.1) * (1.0 - sleep_mix)
	var angle := 0.0 if reduced_motion else body_spring.value * float(anchors.get("sway", 1.0))
	var lift := breathing * float(anchors.get("float", 0.0))
	return around(body_pivot, angle, Vector2(1.0, 1.0 + breathing * .004 - sleep_mix * .30), Vector2(0, lift))

func update_head(transform: Transform2D, opacity: float) -> void:
	head_sprite.visible = opacity > 0.0
	if not head_sprite.visible:
		return
	var blinking := not reduced_motion and art_layers.has("blink") and fposmod(clock + .4, 4.3) > 4.18
	var art: Dictionary = art_layers["blink" if blinking else "head"]
	var texture: Texture2D = art.texture
	var rect: Rect2 = art.rect
	head_sprite.texture = texture
	head_sprite.transform = transform * Transform2D(0.0, rect.size / texture.get_size(), 0.0, rect.position)
	head_sprite.modulate.a = opacity
	head_sprite.material = null if blinking else gaze_material
	gaze_material.set_shader_parameter("gaze", look.rotated(-transform.get_rotation()).limit_length())

static func around(pivot: Vector2, angle: float, art_scale := Vector2.ONE, shift := Vector2.ZERO) -> Transform2D:
	var transform := Transform2D(angle, art_scale, 0.0, pivot + shift)
	transform.origin -= transform.basis_xform(pivot)
	return transform

func draw_layer(layer: String, transform: Transform2D, opacity: float) -> void:
	if not art_layers.has(layer):
		return
	var art: Dictionary = art_layers[layer]
	draw_set_transform_matrix(transform)
	draw_texture_rect(art.texture, art.rect, false, Color(1., 1., 1., opacity))

func draw_ground() -> void:
	draw_set_transform(Vector2(140, 239), 0., Vector2(1., .14))
	draw_circle(Vector2.ZERO, 46., Color(0.25, .15, .08, .15), true, -1., true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_desk_legs() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for x: float in [63.0, 212.0]:
		var leg := PackedVector2Array([Vector2(x, 188), Vector2(x + 8, 188),
			Vector2(x + 6, 232), Vector2(x + 1, 232)])
		draw_colored_polygon(leg, Color("9a6748"))
		draw_polyline(PackedVector2Array([leg[0], leg[3], leg[2], leg[1]]), OUTLINE, 1.1, true)
		draw_line(Vector2(x + 2, 198), Vector2(x + 3, 229), Color("bc8c62"), 1.2, true)

func draw_desk_surface() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var edge := PackedVector2Array([Vector2(62, 150), Vector2(215, 150),
		Vector2(231, 180), Vector2(233, 187), Vector2(230, 192),
		Vector2(52, 192), Vector2(48, 188), Vector2(49, 182)])
	draw_colored_polygon(edge, Color("a97553"))
	var top := PackedVector2Array([edge[0], edge[1], edge[2], Vector2(229, 185),
		Vector2(53, 185), edge[7]])
	draw_colored_polygon(top, Color("d5a476"))
	edge.append(edge[0])
	draw_polyline(edge, OUTLINE, 1.15, true)
	draw_line(Vector2(54, 185), Vector2(227, 185), Color("e6b78b"), 1.2, true)

func draw_board() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	board_style.bg_color = Color("68705a")
	draw_style_box(board_style, BOARD)
	board_style.bg_color = Color("9fa785")
	draw_style_box(board_style, Rect2(BOARD.position, BOARD.size - Vector2(0, 4)))
	for key: Dictionary in keycaps.values():
		var rect: Rect2 = key.rect
		draw_style_box(cap_shadow, Rect2(rect.position + Vector2(0, 1), rect.size))
		rect.position.y += cap_depth(key.id)
		var active := key_feedback and (held_keycaps.has(key.id) or flashes.has(key.id))
		cap_face.bg_color = Color("ffc369") if active else Color("fff1d5")
		if not active and key.accent == "mod":
			cap_face.bg_color = Color("ecd3aa")
		elif not active and key.accent == "orange":
			cap_face.bg_color = Color("efa452")
		draw_style_box(cap_face, rect)
		var font_size := 4 if key.label.length() > 2 else 5
		draw_set_transform(rect.get_center(), PI)
		draw_caption(key.label, Vector2.ZERO, font_size, Color("694937"))
		draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_caption(text: String, center: Vector2, font_size: int, color: Color) -> void:
	var width := label_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := (label_font.get_ascent(font_size) - label_font.get_descent(font_size)) * .5
	draw_string(label_font, center + Vector2(-width * .5, baseline), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func draw_mouse() -> void:
	var active := maxf(mouse_button_strength(0), mouse_button_strength(1))
	var wheel := maxf(mouse_button_strength(2), 1.0 if clock < wheel_until else 0.0)
	var roll := wheel_direction * wheel * .17
	var center := MOUSE_CENTER + mouse_motion + Vector2(0, active * .8)
	draw_set_transform(center + Vector2(0, 6), -.58, Vector2(1., .61))
	draw_circle(Vector2.ZERO, 19., Color(.26, .16, .08, .14), true, -1., true)
	draw_set_transform(center, -.58, Vector2(1., .61))
	draw_circle(Vector2.ZERO, 18.0, OUTLINE, true, -1., true)
	draw_circle(Vector2.ZERO, 16.6, Color("ed9652"), true, -1., true)
	draw_arc(Vector2.ZERO, 16., .18, 2.6, 22, Color("d27842"), 3., true)
	var buttons := PackedVector2Array([Vector2(-14, -7), Vector2(-5, -14), Vector2(3, -13),
		Vector2(1, -2), Vector2(-16, -1)])
	draw_colored_polygon(buttons, Color("ffc985").lerp(Color("f8d48b"), mouse_button_strength(0)))
	var other := PackedVector2Array([Vector2(-16, 0), Vector2(1, 0), Vector2(2, 11),
		Vector2(-4, 14), Vector2(-13, 8)])
	draw_colored_polygon(other, Color("f6aa64").lerp(Color("ffd27e"), mouse_button_strength(1)))
	draw_line(Vector2(-16, 0), Vector2(3, 0), Color("99572c"), 1., true)
	draw_set_transform(center + Vector2(-2, -3), -.90 + roll, Vector2(1., .52))
	draw_circle(Vector2.ZERO, 6.1, Color("5c613c"), true, -1., true)
	draw_circle(Vector2(-.3, -.3), 4.9, Color("a2ad60").lerp(Color("c9d274"), wheel), true, -1., true)
	draw_line(Vector2(-3, 0), Vector2(3, 0), Color("78874b"), .9, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

# KuroCat keeps a locally anchored curled paw separate from its working pose.
# The transition below keeps the root on the chest and solves a bounded elbow.
func draw_paw(hand: int, body_transform: Transform2D, opacity: float) -> void:
	var side := -1.0 if hand == 0 else 1.0
	var shoulder: Vector2 = body_transform * PAW_SHOULDERS[hand]
	var work := reach_mix[hand]
	var tip := rendered_paw_tip(hand, body_transform)
	var curled_elbow := body_transform * Vector2(PAW_SHOULDERS[hand].x + side * 8.0, rest_hands[hand].y + 12.0)
	var elbow := curled_elbow.lerp(work_elbow(shoulder, tip, side), work)
	var path := PackedVector2Array()
	for i in 11:
		var t := float(i) / 10.0
		path.append(shoulder.lerp(elbow, t).lerp(elbow.lerp(tip, t), t))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if work > .72:
		draw_set_transform(tip + Vector2(0, 2), 0., Vector2(1.0, .32))
		draw_circle(Vector2.ZERO, 7.0, Color(.21, .11, .07, .23 * opacity), true, -1., true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rounded_stroke(path, 6.5, Color(OUTLINE, opacity))
	draw_rounded_stroke(path, 5.2, Color(FUR, opacity))
	if work > .65:
		draw_line(path[5], path[6], Color(STRIPE, opacity), 8.0, true)
	else:
		draw_circle(path[5], 3.3, Color(FUR.lerp(STRIPE, .55), opacity), true, -1., true)
	var angle := lerp_angle(-side * .24, (tip - path[8]).angle(), work)
	draw_set_transform(tip, angle, Vector2(1.0, lerpf(.9, .77, work)))
	draw_circle(Vector2.ZERO, 8.0, Color(OUTLINE, opacity), true, -1., true)
	draw_circle(Vector2(-.35, -.35), 6.65, Color(CREAM, opacity), true, -1., true)
	draw_arc(Vector2(3.4, -2.6), 2.0, -.2, 1.24, 7, Color("b87954", opacity), .9, true)
	draw_arc(Vector2(3.4, 1.8), 2.0, -.2, 1.24, 7, Color("b87954", opacity), .9, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_rounded_stroke(points: PackedVector2Array, radius: float, color: Color) -> void:
	for i in range(1, points.size()):
		draw_line(points[i - 1], points[i], color, radius * 2.0, true)
	for point_on_stroke in points:
		draw_circle(point_on_stroke, radius, color, true, -1., true)

func rendered_paw_tip(hand: int, body_transform: Transform2D) -> Vector2:
	var shoulder: Vector2 = body_transform * shoulders[hand]
	var curl := body_transform * rest_hands[hand]
	var tip := curl.lerp(contacts[hand], smoothstep(0.0, .86, reach_mix[hand]))
	return shoulder + (tip - shoulder).limit_length(UPPER_ARM + FOREARM - .8)

func draw_art_part(hand: int, body_transform: Transform2D, opacity: float) -> void:
	var spec: Dictionary = anchors.hands[hand]
	var part_size := point(spec.size)
	var tip := rendered_paw_tip(hand, body_transform)
	var color := Color(1., 1., 1., opacity)
	if not spec.has("root"):
		var horizontal := -1.0 if spec.get("flip", false) else 1.0
		draw_set_transform(tip, horizontal * reach_mix[hand] * .16, Vector2(horizontal, 1.0))
		draw_texture_rect(part_textures[hand], Rect2(-part_size * .5, part_size), false, color)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var joint := point(spec.root)
	var source_axis := point(spec.tip) - joint
	var shoulder: Vector2 = body_transform * shoulders[hand]
	var reach := tip - shoulder
	var rotation := Transform2D(reach.angle(), shoulder)
	rotation.x *= clampf(reach.length() / source_axis.length(), .65, 2.86)
	draw_set_transform_matrix(rotation * Transform2D(-source_axis.angle(), Vector2.ZERO))
	draw_texture_rect(part_textures[hand], Rect2(-joint, part_size), false, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)

static func work_elbow(shoulder: Vector2, tip: Vector2, side: float) -> Vector2:
	var length := maxf(4.0, shoulder.distance_to(tip))
	var direction := (tip - shoulder).normalized()
	var along := (UPPER_ARM * UPPER_ARM - FOREARM * FOREARM + length * length) / (2.0 * length)
	var offset := sqrt(maxf(0.0, UPPER_ARM * UPPER_ARM - along * along))
	# Keep the elbow tucked toward the chest in the desktop-camera projection.
	var normal := Vector2(direction.y, -direction.x) * side
	return shoulder + direction * along + normal * minf(offset * .48, 13.0)

func draw_bubbles() -> void:
	for bubble in bubbles:
		var remaining: float = (bubble.until - clock) / .30
		var pos: Vector2 = bubble.pos - Vector2(0, 16.0 + (1.0 - remaining) * 21.0)
		var rect := Rect2(pos - Vector2(9, 7), Vector2(18, 14))
		draw_style_box(bubble_style, rect)
		draw_caption(bubble.label, pos, 9, Color("693b2c"))
