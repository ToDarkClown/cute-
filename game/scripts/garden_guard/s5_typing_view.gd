extends Control

const Actors = preload("res://scripts/garden_guard/s6_typing_actors.gd")

const CANVAS := Vector2i(268, 282)
const GUARD_X := 134.0
const FLOOR_Y := 238.0
# The desk's back edge is the only horizontal occluder in the scene. The pet is
# drawn above it and the keyboard below it, so a limb that crosses this line is
# split exactly the way a real animal behind a desk is split.
const DESK_EDGE := 150.0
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
enum Idle { RETURN, IDLE, SCREEN, RELAX, DROWSY, SLEEP }
const TAP_END := .76
const TAP_SLOP := 5.0
const STRETCH_AFTER := 112.0
const IDLE_AFTER := 5.0
const SCREEN_AFTER := 20.0
const RELAX_AFTER := 60.0
const DROWSY_AFTER := 180.0
const SLEEP_AFTER := 300.0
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
const SPINE_STEPS := 14

# Only precise mapped press edges may enter this controller. It has no
# subscription or event queue; the deletion run is a count with a deadline.
class KeyCue:
	enum { NONE, IMPACT, PUZZLED, NOD }
	const BREAK_AFTER := .38
	const COOLDOWN := .75

	var kind := NONE
	var started := -1.0
	var ready := -1.0
	var run := 0
	var deadline := -1.0
	var tilt := 0.0
	var drop := 0.0
	var squash := 0.0
	var blink := false

	func clear_run() -> void:
		run = 0
		deadline = -1.0

	func finish() -> void:
		kind = NONE
		started = -1.0
		tilt = 0.0
		drop = 0.0
		squash = 0.0
		blink = false

	func reset() -> void:
		finish()
		clear_run()
		ready = -1.0

	func press(id: String, caps: Dictionary, now: float) -> void:
		var cue := NONE
		if id == "bs" and caps.is_empty():
			run = mini(4, run + 1) if now <= deadline else 1
			deadline = now + BREAK_AFTER
			if run == 3:
				cue = PUZZLED
		else:
			clear_run()
			if id == "enter" and caps.is_empty():
				cue = IMPACT
			# Both Ctrl keys map to the same cap. S must be the new press,
			# with Ctrl already held and no other mapped key or modifier.
			elif id == "s" and caps.size() == 1 and caps.has("lctrl"):
				cue = NOD
		if cue != NONE and now >= ready:
			finish()
			kind = cue
			started = now
			ready = now + COOLDOWN

	func advance(now: float) -> void:
		if ready >= 0.0 and now >= ready:
			ready = -1.0
		if now > deadline and run > 0:
			clear_run()
		var t := now - started
		match kind:
			IMPACT:
				var press_in := smoothstep(.0, CONTACT_AT, t) * (1.0 - smoothstep(CONTACT_AT, .124, t))
				var spring := smoothstep(.089, .145, t) * (1.0 - smoothstep(.145, .24, t))
				drop = 2.85 * press_in - 1.60 * spring
				squash = .052 * press_in - .012 * spring
				if t >= .30:
					finish()
			PUZZLED:
				var cock := smoothstep(.02, .18, t) * (1.0 - smoothstep(.32, .57, t))
				tilt = -.146 * cock
				drop = -1.45 * cock
				if t >= .57:
					finish()
			NOD:
				var dip := smoothstep(.024, .17, t) * (1.0 - smoothstep(.17, .32, t))
				var return_up := smoothstep(.24, .31, t) * (1.0 - smoothstep(.31, .43, t))
				drop = 5.3 * dip - .8 * return_up
				squash = .038 * dip
				blink = t >= .125 and t <= .217
				if t >= .43:
					finish()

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

# Presentation only: an interval filter, never a queue of keys. A chord in
# one polling tick counts once. Both precise and anonymous paths supply only
# the local animation clock here; auto-repeats are rejected upstream.
class TypingCadence:
	enum { REST, TAP, FLOW, FAST }
	const PAUSE := .55
	const WARMUP := .36 # Three full strikes before adopting a sustained pose.
	const BUFFER := .12
	var phase := REST
	var candidate := REST
	var since := 0.0
	var first := -1.0
	var last := -1.0
	var interval := 0.0
	var lean := 0.0
	var roll := 0.0
	var crest := Spring.new()

	func reset() -> void:
		phase = REST
		candidate = REST
		since = 0.0
		first = -1.0
		last = -1.0
		interval = 0.0
		lean = 0.0
		roll = 0.0
		crest.reset()

	func tap(now: float) -> void:
		var gap := now - last
		if gap <= 0.0:
			return
		last = now
		if first < 0.0 or gap >= PAUSE:
			first = now
			interval = 0.0
			phase = TAP
			candidate = TAP
			since = now
			return
		# Short-time exponential period, with separate entry / exit rates.
		interval = gap if interval <= 0.0 else lerpf(interval, gap, 1.0 - exp(-gap / .28))
		var rate := 1.0 / maxf(interval, .025)
		var next := TAP
		if rate >= (6.0 if phase == FAST else 7.5):
			next = FAST
		elif rate >= (2.35 if phase >= FLOW else 3.0):
			next = FLOW
		if next != candidate:
			candidate = next
			since = now
		elif now - first >= WARMUP and now - since >= BUFFER:
			phase = candidate

	func advance(now: float, dt: float, side: float, chicken: bool) -> void:
		if last < 0.0:
			return
		var age := now - last
		if age >= PAUSE:
			phase = REST
		# Release the pose before timeout rather than holding a frozen lean.
		var strength := 1.0 - smoothstep(clampf(interval * 1.25, .18, .42), PAUSE, age)
		var target := (1.0 if phase == FAST else .30 if phase == FLOW else 0.0) * strength
		lean = lerpf(lean, target, 1.0 - exp(-dt * (12.0 if target > lean else 15.0)))
		roll = lerpf(roll, side * minf(1.0, lean * 3.0), 1.0 - exp(-dt * 26.0))
		if chicken:
			crest.step(-roll * .078, dt, 4.6, .68)
		if phase == REST and lean < .0005 and absf(roll) < .0005 and absf(crest.value) < .0005:
			reset()

# A child canvas item that forwards drawing to one of the view's passes. The
# pass split is what keeps a limb rooted behind the body while the body itself
# is clipped to the part that shows above the desk.
class Layer extends Control:
	var painter: Callable

	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)

var key_map: Dictionary = {}
var keycaps: Dictionary = {}
var ordered_caps: Array = []
var had_bubble_content := false
var held: Dictionary = {}
var held_keycaps: Dictionary = {}
var flashes: Dictionary = {}
var bubbles: Array[Dictionary] = []
var contacts := PackedVector2Array(PAW_REST)
var rest_hands := PackedVector2Array(PAW_REST)
var shoulders := PackedVector2Array(PAW_SHOULDERS)
var rhythm_targets := PackedVector2Array(PAW_BEAT)
var actor_id := ""
var requested_actor := ""
var canvas := CANVAS
var strikes: Array[Dictionary] = [{}, {}]
var strike_sequence := 0
var next_space_hand := 0
var next_rhythm_hand := 0
var reduced_motion := false
var key_feedback := false
var feedback_level := "standard"
const ACCENT_TIME := .22
const ACCENT_GAP := .36
var accent_at := -1.0
var accent_side := -1
var clock := 0.0
var look := Vector2.ZERO
var body_spring := Spring.new()
var head_spring := Spring.new()
var cadence := TypingCadence.new()
var key_cue := KeyCue.new()
var label_font: Font
var anchors: Dictionary
var art_layers: Dictionary = {}
var body_clip: Control
var body_sprites: Dictionary = {}
var front_layer: Layer
var bubble_layer: Layer
var head_sprite: Sprite2D
var gaze_material: ShaderMaterial
var reach_mix := Vector2.ZERO
var body_pivot := Vector2.ZERO
var head_pivot := Vector2.ZERO
var tail_pivot := Vector2.ZERO
var sleep_mix := 0.0
var cloud_fold := 0.0
var chicken_lean := Vector2.ZERO
var chicken_nap := 0.0
var chicken_sink := 0.0
var chicken_cradle := 0.0
var chicken_breath := 0.0
var chicken_recover := -1.0
var last_activity := 0.0
var tap_origin := Vector2.INF
var tap_started := -1.0
var tap_down := 0.0
var anonymous_held := false
var idle_lift := 0.0
var idle_nod := 0.0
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

# The desktop is the game's existing vector furniture, not a cosmetic item.
# These finishes share every silhouette, key rectangle and pointer transform.
const DESKS := {
	"wood": {
		"leg": Color("9a6748"), "leg_light": Color("bc8c62"), "rim": Color("633720"),
		"apron": Color("a97553"), "surface": Color("d5a476"), "lip": Color("e6b78b"),
		"case_rim": Color("59583d"), "case_side": Color("68705a"), "case_top": Color("9fa785"),
		"key_side": Color("8c805e"), "key": Color("fff1d5"), "mod": Color("ecd3aa"),
		"accent": Color("efa452"), "active": Color("ffc369"), "ink": Color("694937"),
		"mouse": Color("ed9652"), "bevel": Color("d27842"), "divider": Color("99572c"),
		"left": Color("ffc985"), "left_down": Color("f8d48b"),
		"right": Color("f6aa64"), "right_down": Color("ffd27e"),
		"hub": Color("5c613c"), "wheel": Color("a2ad60"), "roll": Color("c9d274"), "groove": Color("78874b")
	},
	"cloud": {
		"leg": Color("76a4c8"), "leg_light": Color("b6dff2"), "rim": Color("395976"),
		"apron": Color("75abd5"), "surface": Color("a9daf4"), "lip": Color("e4f9ff"),
		"case_rim": Color("456783"), "case_side": Color("628bb9"), "case_top": Color("89b6dd"),
		"key_side": Color("5d82a6"), "key": Color("fffefa"), "mod": Color("cbe8ff"),
		"accent": Color("ffcad5"), "active": Color("ffb456"), "ink": Color("203958"),
		"mouse": Color("83c5ef"), "bevel": Color("679bd1"), "divider": Color("4e7594"),
		"left": Color("f8feff"), "left_down": Color("ffd498"),
		"right": Color("d9f2ff"), "right_down": Color("ffcca4"),
		"hub": Color("685b88"), "wheel": Color("ffbccc"), "roll": Color("ffdf87"), "groove": Color("b66a8d")
	},
	"sport": {
		"leg": Color("535f71"), "leg_light": Color("9aa9ba"), "rim": Color("323243"),
		"apron": Color("394353"), "surface": Color("6c7886"), "lip": Color("ffa04d"),
		"case_rim": Color("242d3c"), "case_side": Color("3e4351"), "case_top": Color("555965"),
		"key_side": Color("2e3648"), "key": Color("fff3de"), "mod": Color("cdd6e1"),
		"accent": Color("ff9c49"), "active": Color("80f8f1"), "ink": Color("24273a"),
		"mouse": Color("fc833d"), "bevel": Color("b9532e"), "divider": Color("744335"),
		"left": Color("ffb664"), "left_down": Color("ffed9e"),
		"right": Color("ff9547"), "right_down": Color("ffde83"),
		"hub": Color("242d3c"), "wheel": Color("818f9e"), "roll": Color("8bf6ec"), "groove": Color("30384a")
	}
}
var desk_theme := "wood"
var desk: Dictionary = DESKS["wood"]

func set_desk_theme(id: String) -> void:
	if id == desk_theme or not DESKS.has(id):
		return
	desk_theme = id
	desk = DESKS[id]
	# No reset: switching finishes mid-strike preserves the hands and clock.
	board_style.border_color = desk.case_rim
	cap_shadow.bg_color = desk.key_side
	invalidate()

func setup(art: RefCounted, feedback: bool, reduced: bool, font: Font, actor := Actors.DEFAULT) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(CANVAS)
	key_feedback = feedback
	reduced_motion = reduced
	label_font = font if font != null else ThemeDB.fallback_font
	body_clip = Control.new()
	body_clip.name = "Body"
	body_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_clip.clip_contents = true
	body_clip.position = Vector2.ZERO
	body_clip.size = Vector2(CANVAS.x, DESK_EDGE)
	add_child(body_clip)
	for layer: String in ["tail", "body", "expression"]:
		var sprite := Sprite2D.new()
		sprite.name = layer.capitalize()
		sprite.centered = false
		sprite.visible = false
		body_clip.add_child(sprite)
		body_sprites[layer] = sprite
	front_layer = Layer.new()
	front_layer.name = "FrontLimbs"
	front_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front_layer.size = Vector2(CANVAS)
	front_layer.painter = draw_front_pass
	add_child(front_layer)
	head_sprite = Sprite2D.new()
	head_sprite.name = "Head"
	head_sprite.centered = false
	gaze_material = ShaderMaterial.new()
	gaze_material.shader = GAZE_SHADER
	add_child(head_sprite)
	bubble_layer = Layer.new()
	bubble_layer.name = "Bubbles"
	bubble_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble_layer.size = Vector2(CANVAS)
	bubble_layer.painter = draw_bubble_pass
	add_child(bubble_layer)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_typing_keyboard.json"))
	for key: Dictionary in layout.keys:
		# The cat sits across the desk, with the spacebar nearest its paws.
		var position_from_camera := Vector2(layout.units - key.x - key.width, layout.rows - 1 - key.row)
		key.rect = Rect2(KEY_ORIGIN + position_from_camera * KEY_UNIT,
			Vector2(key.width * KEY_UNIT.x - .9, KEY_UNIT.y - 1.0))
		keycaps[key.id] = key
		for scan: int in key.scans:
			key_map[scan] = key
	ordered_caps = keycaps.values()
	refresh_key_metrics()
	label_font.changed.connect(refresh_key_metrics)
	board_style.set_corner_radius_all(8)
	board_style.set_border_width_all(1)
	board_style.border_color = desk.case_rim
	cap_shadow.set_corner_radius_all(2)
	cap_shadow.bg_color = desk.key_side
	cap_face.set_corner_radius_all(2)
	bubble_style.set_corner_radius_all(6)
	bubble_style.set_border_width_all(1)
	bubble_style.border_color = Color("78472e")
	bubble_style.bg_color = Color("fff3d9")
	set_actor(art, actor)

# Only the glyph metrics are static. Motion, key travel, highlights, themes and
# draw order continue to use live state. A font settings change invalidates all
# offsets; the font signal is automatically disconnected when this view dies.
func refresh_key_metrics() -> void:
	for key: Dictionary in ordered_caps:
		var fs := 4 if key.label.length() > 2 else 5
		var width := label_font.get_string_size(key.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		key.caption_size = fs
		key.caption_offset = Vector2(-width * .5, (label_font.get_ascent(fs) - label_font.get_descent(fs)) * .5)
	queue_redraw()

func set_actor(art: RefCounted, desired: String, allow_fallback := true) -> bool:
	var pose := Actors.spec(desired)
	var resolved := desired
	if not Actors.available(art, pose):
		# Only cold starts / passive restoration fall back to the cat.
		if not allow_fallback:
			return false
		resolved = Actors.DEFAULT
		pose = Actors.spec(resolved)
		if not Actors.available(art, pose):
			return false
	var loaded := {}
	for layer: String in pose.layers:
		# Keep the approved standing image's roster identity for validation,
		# but never upload that complete pair of wings for the seated rig.
		if layer == "standing_reference" or (layer == "sleep" and pose.layers.has("chicken_nap_wing")):
			continue
		var spec: Dictionary = pose.layers[layer]
		var coords: Array = spec.rect
		var rect := Rect2(coords[0], coords[1], coords[2], coords[3])
		var texture: Texture2D = art.texture(spec.alias)
		if texture == null:
			# A sidecar can survive a sync without its imported texture. Only
			# evict this null lookup, so an explicit retry can load the repair.
			art.textures.erase(spec.alias)
			if allow_fallback and resolved != Actors.DEFAULT:
				set_actor(art, Actors.DEFAULT)
			return false
		loaded[layer] = {"texture": texture, "rect": rect}
	anchors = pose
	actor_id = resolved
	requested_actor = desired
	art_layers = loaded
	canvas = Vector2i(point(pose.get("canvas", [CANVAS.x, CANVAS.y])))
	size = Vector2(canvas)
	body_pivot = point(pose.body_pivot)
	head_pivot = point(pose.get("head_pivot", pose.body_pivot))
	tail_pivot = point(pose.get("tail_pivot", pose.body_pivot))
	mouse_rest = point(pose.get("mouse_contact", [MOUSE_CENTER.x - 9.0, MOUSE_CENTER.y - 5.5]))
	shoulders = PackedVector2Array(PAW_SHOULDERS)
	rest_hands = PackedVector2Array(PAW_REST)
	rhythm_targets = PackedVector2Array(PAW_BEAT)
	# The cat's pose file still carries the early per-hand demo anchors, but its
	# rig has always run on the tuned constants above. Only a pose that brings
	# its own limb spec replaces them.
	if pose.has("limb"):
		for index in 2:
			var hand: Dictionary = pose.hands[index]
			shoulders[index] = point(hand.shoulder)
			rest_hands[index] = point(hand.rest)
			rhythm_targets[index] = point(hand.get("beat", hand.get("demo", hand.rest)))
	head_sprite.hide()
	head_sprite.texture = null
	reset()
	return resolved == desired

static func point(coords: Array) -> Vector2:
	return Vector2(coords[0], coords[1])

func limb_spec() -> Dictionary:
	return anchors.get("limb", {})

func limb_behind() -> bool:
	return bool(limb_spec().get("behind", false))

func reach() -> float:
	var spec := limb_spec()
	return float(spec.get("upper", UPPER_ARM)) + float(spec.get("lower", FOREARM))

# The limbs and the bubbles live on their own canvas items so they can sit on
# either side of the body. Those items keep their last draw commands, so every
# state change has to invalidate them along with the view itself.
func invalidate() -> void:
	queue_redraw()
	if is_instance_valid(front_layer):
		front_layer.queue_redraw()
	if is_instance_valid(bubble_layer):
		var has_content := focus_done > 0.0 or (not art_layers.is_empty() and not reduced_motion and cloud_fold <= .53 and (not bubbles.is_empty() or (accent_at >= 0.0 and clock - accent_at < ACCENT_TIME)))
		if has_content or had_bubble_content:
			bubble_layer.queue_redraw()
		had_bubble_content = has_content

func set_feedback_level(level: String) -> void:
	if feedback_level == level:
		return
	feedback_level = level
	# This preference affects presentation only. Keep the current input
	# permissions, held keys, strike targets, cursor and sleep clock intact.
	bubbles.clear()
	key_cue.reset()
	cadence.reset()
	clear_accent()
	invalidate()

func clear_accent() -> void:
	accent_at = -1.0
	accent_side = -1

func accent(side: int) -> void:
	# A single short, non-textual accent, even for a full wheel packet batch.
	if feedback_level != "rich" or reduced_motion or accent_at >= 0.0:
		return
	accent_side = side
	accent_at = clock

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
			if (packet & RELEASE) == 0:
				key_cue.clear_run()
			continue
		var key: Dictionary = key_map[scan]
		var id: String = key.id
		if packet & RELEASE:
			if held.erase(scan):
				last_activity = clock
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
		if not reduced_motion and feedback_level != "simple":
			key_cue.press(id, held_keycaps, clock)
			cadence.tap(clock)
		var hand := choose_hand(key)
		strike_sequence += 1
		held[scan] = {"id": id, "hand": hand, "order": strike_sequence}
		held_keycaps[id] = held_keycaps.get(id, 0) + 1
		flashes[id] = clock + FLASH_TIME
		if hand >= 0:
			start_strike(hand, key_contact(key, hand), key, scan)
		if not reduced_motion and feedback_level != "simple":
			var label_pos: Vector2 = key.rect.get_center()
			# Store this offset once: a low chin must not be covered by a
			# first Space / centre key, or chase a label as the face lifts.
			if chicken_nap > .45 and absf(label_pos.x-GUARD_X) < 22.0:
				label_pos.x = GUARD_X + (-22.0 if label_pos.x < GUARD_X else 22.0)
			bubbles.append({"pos": label_pos, "label": key.label, "until": clock + .30})
			if bubbles.size() > 4:
				bubbles.pop_front()
	invalidate()

# Drag-handle events are local to this no-focus window. Sample texture alpha
# only at the two edges of a click, never by reading the screen or pointer.
func head_layer_at(layer: String, pose: Transform2D, at: Vector2) -> bool:
	var art: Dictionary = art_layers[layer]
	var rect: Rect2 = art.rect
	var local := pose.affine_inverse() * at
	if not rect.has_point(local):
		return false
	var probe := Sprite2D.new()
	probe.centered = false
	probe.texture = art.texture
	var opaque := probe.is_pixel_opaque((local - rect.position) / rect.size * probe.texture.get_size())
	probe.free()
	return opaque

func head_at(at: Vector2) -> bool:
	# Let an already sleeping character wake by the normal input path. The
	# sleeping cat, for example, is a single flattened sprite on the keys.
	if art_layers.is_empty() or at.y >= DESK_EDGE or sleep_mix > 0 or cloud_fold > .23 or chicken_nap > .23:
		return false
	var body := live_body_transform()
	if art_layers.has("head"):
		return head_layer_at("head", cat_head_pose(body), at)
	if art_layers.has("chicken_face"):
		var head := chicken_head_transform(body)
		return head_layer_at("chicken_face", head, at) or head_layer_at("chicken_hair", head, at) \
			or head_layer_at("chicken_crest", chicken_crest_pose(head), at)
	return art_layers.has("cloud_left_eye") and head_layer_at("body", puff_pose(body), at)

func cancel_head_tap() -> void:
	tap_origin = Vector2.INF
	tap_started = -1.0

func head_pointer(event: InputEvent, offset: Vector2, factor: float) -> bool:
	# Return true only for finger jitter. The existing window code still
	# owns the drag, its lock, and release even if a tap is interrupted.
	if event is InputEventMouseMotion and tap_origin.is_finite():
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT and (event.position + offset).distance_to(tap_origin) * factor <= TAP_SLOP:
			return true
		tap_origin = Vector2.INF
	if not event is InputEventMouseButton:
		return false
	if event.button_index != MOUSE_BUTTON_LEFT:
		if event.pressed:
			cancel_head_tap()
		return false
	var at: Vector2 = event.position + offset
	if event.pressed:
		cancel_head_tap()
		if not reduced_motion and head_at(at):
			tap_origin = at
			tap_down = clock
	elif tap_origin.is_finite():
		var clicked := at.distance_to(tap_origin) * factor <= TAP_SLOP and clock - tap_down <= .46
		tap_origin = Vector2.INF
		if clicked and not reduced_motion and head_at(at):
			tap_started = clock
			last_activity = clock
			invalidate()
	return false

func tap_amount() -> float:
	if tap_started < 0.0 or reduced_motion:
		return 0.0
	var t := clock - tap_started
	return smoothstep(0.0, .12, t) * (1.0 - smoothstep(.50, TAP_END, t))

func stretch_amount() -> float:
	if reduced_motion or feedback_level == "simple":
		return 0.0
	var age := quiet_time() - STRETCH_AFTER
	return smoothstep(0.0, .42, age) * (1.0 - smoothstep(.62, 1.18, age))

func puff_pose(body: Transform2D) -> Transform2D:
	body = cue_transform(body, body_pivot)
	var press_in := tap_amount()
	if press_in > 0.0:
		var t := clock - tap_started
		var squash := press_in * (.035 + .105 * (1.0 - smoothstep(.12,.34,t))) \
			- .025 * smoothstep(.16,.32,t) * (1.0 - smoothstep(.32,.46,t))
		body *= around(Vector2(135,131), 0.0, Vector2(1.0 + .44 * squash, 1.0 - squash))
	var stretch := stretch_amount()
	if stretch > 0.0:
		body *= around(Vector2(135,127), 0.0, Vector2(1.0 - .025 * stretch, 1.0 + .058 * stretch))
	return body

func cat_head_pose(body: Transform2D) -> Transform2D:
	var head_angle := 0.0 if reduced_motion else head_spring.value
	var head := body * around(head_pivot, head_angle, Vector2.ONE, Vector2(0, sleep_mix * 21.0 + idle_lift))
	if cadence.lean > 0.0:
		head *= around(head_pivot, cadence.roll * .021, Vector2.ONE, Vector2(0,3.8 * cadence.lean))
	head = cue_transform(head, head_pivot)
	var smile := tap_amount()
	var stretch := stretch_amount()
	if smile > 0.0 or stretch > 0.0:
		head *= around(head_pivot, .068 * smile - .044 * stretch, Vector2.ONE, Vector2(0, 1.7 * smile - 3.9 * stretch))
	return head

func chicken_crest_pose(head: Transform2D) -> Transform2D:
	if cadence.crest.value != 0.0:
		head *= around(Vector2(134,49), clampf(cadence.crest.value, -.09, .09))
	var wave := tap_amount()
	if wave > 0.0:
		var t := clock - tap_started
		var pulse := wave * cos((t - .12) * TAU / .32) * exp(-2.7 * maxf(0.0, t - .12))
		# The native top boundary is y=10. Rebound by rotating back,
		# never stretching the tips up past their uncompressed height.
		head *= around(Vector2(134,49), .155 * pulse, Vector2(1.0 + .045 * pulse, 1.0 - .15 * maxf(0.0, pulse)))
	return head

func note_key_activity() -> void:
	cancel_head_tap()
	last_activity = clock
	last_key_at = clock
	mouse_motion_until = -1.0

func feed_rhythm(taps: int) -> void:
	if taps <= 0:
		return
	note_key_activity()
	if not reduced_motion and feedback_level != "simple":
		cadence.tap(clock)
	var using_mouse := mouse_engaged()
	for _tap in mini(taps, 1 if using_mouse else 2):
		var hand := 0 if using_mouse else next_rhythm_hand
		next_rhythm_hand = 1 - hand
		start_strike(hand, rhythm_targets[hand])
	invalidate()

func feed_mouse(flags: int) -> void:
	# Do not cancel a tap on its own raw left release (or a coalesced
	# down/up pair arriving on the same tick). Other input takes priority.
	if flags & 0xfc:
		cancel_head_tap()
	elif flags & 1 and tap_started != clock:
		tap_started = -1.0
	key_cue.clear_run()
	if flags & 0xd5:
		accent(1)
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
	invalidate()

func mouse_engaged() -> bool:
	return mouse_buttons != 0 or clock < mouse_until or clock < mouse_motion_until

func mouse_contact() -> Vector2:
	var click := maxf(mouse_button_strength(0), maxf(mouse_button_strength(1), mouse_button_strength(2)))
	return mouse_rest + Vector2(5.0 * mouse_button_strength(1), click * 2.7) + mouse_motion

func mouse_button_strength(button: int) -> float:
	return 1.0 if mouse_buttons & (1 << button) else clampf(mouse_pulses[button] / .11, 0.0, 1.0)

func choose_hand(key: Dictionary) -> int:
	if art_layers.has("cloud_hand_left"):
		return cloud_key_hand(key)
	var left_busy := hand_busy(0)
	var right_busy := hand_busy(1)
	if mouse_engaged() and not right_busy:
		var aim: Vector2 = key.rect.get_center()
		return -1 if left_busy or aim.distance_to(shoulders[0]) > reach() else 0
	if art_layers.has("chicken_wing_fold") and key.id != "space":
		# A fast return can start the next beat on that side. Don't steal
		# a held key or let the mouse hand take an unreachable key.
		var hand := 0 if key.rect.get_center().x < GUARD_X else 1
		# The pointer may return while the other wing still holds a
		# centre-right key. Do not send this wing through the held tip.
		if hand == 1 and contacts[0].x >= GUARD_X:
			return -1
		if not latest_held_key_for(hand).is_empty():
			return -1
		var active := strikes[hand]
		return -1 if not active.is_empty() and clock - active.start < REBOUND_AT else hand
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
	focus_done = 0.0
	focus_rest = false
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
	anonymous_held = false
	idle_lift = 0.0
	idle_nod = 0.0
	sleep_mix = 0.0
	cloud_fold = 0.0
	chicken_lean = Vector2.ZERO
	chicken_nap = 0.0
	chicken_sink = 0.0
	chicken_cradle = 0.0
	chicken_breath = 0.0
	chicken_recover = -1.0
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
	cadence.reset()
	key_cue.reset()
	clear_accent()
	cancel_head_tap()
	invalidate()

func latest_held_key_for(hand: int) -> Dictionary:
	var latest := {}
	for entry: Dictionary in held.values():
		if entry.hand == hand and entry.order > latest.get("order", -1):
			latest = entry
	return latest

func cap_depth(id: String) -> float:
	if art_layers.has("cloud_hand_left"):
		return cloud_cap_depth(id)
	if art_layers.has("chicken_wing_fold") and not reduced_motion:
		for strike in strikes:
			if not strike.is_empty() and strike.key.get("id","") == id:
				var age: float = clock - strike.start
				if age < CONTACT_AT:
					return 0.0
				if not held.has(strike.scan):
					return KEY_TRAVEL * (1.0 - smoothstep(REBOUND_AT, STRIKE_TIME, age))
	if reduced_motion:
		return KEY_TRAVEL if held_keycaps.has(id) else 0.0
	if held_keycaps.has(id):
		return KEY_TRAVEL
	return KEY_TRAVEL * clampf((flashes.get(id, clock) - clock) / KEY_RETURN_TIME, 0.0, 1.0)

func set_anonymous_hold(active: bool) -> void:
	# The anonymous route already knows whether any input is held. No
	# identity, text, scan code or duplicate beat enters the pose controller.
	if anonymous_held != active:
		anonymous_held = active
		last_activity = clock

func quiet_time() -> float:
	if anonymous_held or not held.is_empty() or mouse_buttons != 0:
		return 0.0
	return snappedf(maxf(0.0, clock - last_activity), .000001)

func idle_stage() -> int:
	var age := quiet_time()
	if age < IDLE_AFTER:
		return Idle.RETURN
	if age < SCREEN_AFTER:
		return Idle.IDLE
	if age < RELAX_AFTER:
		return Idle.SCREEN
	if age < DROWSY_AFTER:
		return Idle.RELAX
	if age < SLEEP_AFTER:
		return Idle.DROWSY
	return Idle.SLEEP

const FocusSession = preload("res://scripts/garden_guard/s6_focus_session.gd")
var focus_done := 0.0
var focus_rest := false

func show_focus_notice() -> void:
	focus_done = FocusSession.NOTICE
	focus_rest = not reduced_motion and (last_activity == 0.0 or quiet_time() >= .55) and not anonymous_held and held.is_empty() and mouse_buttons == 0
	invalidate()

func active_pose() -> bool:
	# Low-power idle sampling must not run at the active cadence for five
	# minutes. Keep the original early animation and short transitions smooth.
	var age := quiet_time()
	# The tiny unattended stretch uses existing idle samples. Making it
	# busy would shift the next low-power sampling boundary.
	if focus_done > 0.0 or tap_origin.is_finite() or tap_started >= 0.0:
		return true
	return age < SCREEN_AFTER + 2.0 or (age >= RELAX_AFTER and age < RELAX_AFTER + 2.0) \
		or (age >= DROWSY_AFTER and age < DROWSY_AFTER + 3.0) \
		or (age >= SLEEP_AFTER - 3.0 and age < SLEEP_AFTER + 1.25)

func idle_gaze(quiet: float, cursor_gaze: Vector2, dt: float) -> Vector2:
	# One source of time. The moving offsets only ease between poses; they
	# never time a transition. A real input restores cursor tracking now.
	if reduced_motion:
		idle_lift = 0.0
		idle_nod = 0.0
		return Vector2.ZERO
	var watch := smoothstep(SCREEN_AFTER, SCREEN_AFTER + 1.15, quiet)
	var relax := smoothstep(RELAX_AFTER, RELAX_AFTER + 1.65, quiet)
	var tired := smoothstep(DROWSY_AFTER, DROWSY_AFTER + 3.0, quiet)
	var cycle := fposmod(maxf(quiet - DROWSY_AFTER, 0.0), 8.6)
	idle_nod = tired * smoothstep(3.9, 4.8, cycle) * (1.0 - smoothstep(4.95, 5.9, cycle))
	var posture := lerpf(-3.1 * watch, 2.6, relax) + tired * 1.2 + idle_nod * 1.25
	var settling := smoothstep(SLEEP_AFTER - 2.0, SLEEP_AFTER, quiet)
	idle_lift = move_toward(idle_lift, posture * (1.0 - settling), dt * 29.0)
	var screen := Vector2(.21 * sin((quiet - SCREEN_AFTER) * .42), -.83)
	var rest := Vector2(.17, .30 + .37 * tired)
	return cursor_gaze.lerp(screen, watch).lerp(rest, relax)

func input_animating() -> bool:
	return clock - last_activity < .55 or not held.is_empty() or mouse_engaged()

func advance(dt: float, cursor: Vector2, reduced: bool) -> void:
	if dt > .5:
		reset()
		dt = .09
	# A low-power sample may represent 100 ms. Keep elapsed time intact;
	# only the motion integrator needs a bounded step.
	var fresh_tap := tap_started == clock
	clock += maxf(0.0, dt)
	dt = clampf(dt, 0.0, .09)
	reduced_motion = reduced
	if reduced:
		cancel_head_tap()
	elif tap_started >= 0.0 and clock - tap_started >= TAP_END:
		tap_started = -1.0
	if reduced or not key_feedback:
		key_cue.reset()
	else:
		key_cue.advance(clock)
	for id in flashes.keys():
		if flashes[id] <= clock:
			flashes.erase(id)
	while not bubbles.is_empty() and bubbles[0].until <= clock:
		bubbles.pop_front()
	var pointer_delta := cursor - last_cursor if last_cursor.is_finite() else Vector2.ZERO
	if pointer_delta.length_squared() >= 16.0:
		if not fresh_tap:
			tap_started = -1.0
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
	if not held.is_empty() or mouse_buttons != 0:
		last_activity = clock
	var quiet := quiet_time()
	var can_nap := art_layers.has("sleep") or art_layers.has("chicken_nap_wing")
	# Borrow only the desk-rest pose. Never rewrite the idle clock,
	# generate a synthetic key, or change the garden's sleep record.
	focus_done = maxf(0.0,focus_done-dt)
	if reduced or focus_done <= 1.0 or quiet == 0.0 or fresh_tap:
		focus_rest = false
	var pose_quiet := maxf(quiet,SLEEP_AFTER) if focus_rest else quiet
	var target_sleep := 1.0 if pose_quiet >= SLEEP_AFTER and can_nap else 0.0
	sleep_mix = 0.0 if reduced else move_toward(sleep_mix, target_sleep, dt * (2.5 if target_sleep > 0.0 else 6.0))

	var gaze := ((cursor - Vector2(GUARD_X + 17.0, 77.0)) / 118.0).limit_length()
	gaze = idle_gaze(quiet, gaze, dt)
	look = Vector2.ZERO if reduced else look.lerp(gaze, 1.0 - exp(-dt * 18.0))
	if accent_at >= 0.0 and (reduced or clock - accent_at >= ACCENT_GAP):
		clear_accent()
	for hand in 2:
		if feedback_level == "rich" and not reduced and not strikes[hand].is_empty():
			var age: float = clock - strikes[hand].start
			if age >= CONTACT_AT and age - dt < CONTACT_AT and age < STRIKE_TIME:
				accent(hand)
		update_paw(hand, dt)
	if reduced:
		cadence.reset()
	elif cadence.last >= 0.0:
		# Follow limbs that actually struck. Don't switch sides for mapped
		# keys, steer a held hand, or add any follow-up strikes of our own.
		var side := 0.0
		for hand in 2:
			var active := strikes[hand]
			if not active.is_empty():
				var beat := 1.0 - smoothstep(CONTACT_AT, STRIKE_TIME, clock - active.start)
				side += beat * (-1.0 if hand == 0 else 1.0)
		cadence.advance(clock, dt, side, art_layers.has("chicken_wing_fold"))
	if art_layers.has("chicken_wing_fold"):
		advance_chicken_lean(dt)
		advance_chicken_nap(dt,pose_quiet)
	var lean := 0.0
	for hand in 2:
		lean += (contacts[hand].x - rest_hands[hand].x) * reach_mix[hand]
	var drowse := smoothstep(DROWSY_AFTER, DROWSY_AFTER + 3.0, quiet)
	if art_layers.has("cloud_left_eye"):
		# Do not stretch the old five-second fall into a two-minute sleep.
		var settle := smoothstep(SLEEP_AFTER - 1.15, SLEEP_AFTER, pose_quiet)
		var goal := lerpf(.078 * drowse + .065 * idle_nod, .48, settle) + .52 * sleep_mix
		if pose_quiet < DROWSY_AFTER:
			goal = 0.0
		var rate := 1.35 if goal > cloud_fold else 10.0
		cloud_fold = 0.0 if reduced else move_toward(cloud_fold, goal, dt * rate)
	body_spring.step(clampf(lean / 650.0, -.075, .075), dt, 4.5, .8)
	head_spring.step(look.x * .085 + drowse * .085 + idle_nod * .046, dt, 2.4, .76)
	invalidate()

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
	var awake := 1.0 if art_layers.has("chicken_nap_wing") else 1.0 - sleep_mix
	var body_transform := live_body_transform()
	draw_ground()
	draw_desk_legs()
	if art_layers.has("chicken_seat") and awake > 0.0:
		# The feet sit on the floor. Only the bib, tail and head may lean;
		# the actual desktop, not a transparent crop, hides the middle.
		draw_layer("chicken_seat", Transform2D.IDENTITY, awake)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	# A pet whose limbs sit in front of its body keeps the original order: the
	# body goes down before the desk and the desk covers its waist. A pet whose
	# limbs come out from behind the body draws the body last, clipped to the
	# part above the desk, so the limbs can pass behind it.
	if not limb_behind():
		draw_body(body_transform, awake)
	draw_desk_surface()
	draw_board()
	draw_mouse()
	if art_layers.has("cloud_left_eye"):
		draw_cloud_pose(body_transform)
	else:
		if sleep_mix > 0.0 and art_layers.has("sleep"):
			draw_layer("sleep", Transform2D(0.0, point(anchors.get("sleep_shift", [0, -62]))), sleep_mix)
		if awake > 0.0 and limb_behind() and not art_layers.has("chicken_seat"):
			for hand in 2:
				draw_limb(self, hand, body_transform, awake)
	# Sprite state is refreshed here, not in advance(), so a caller that pokes a
	# spring or the clock between two frames still renders the state it set.
	refresh_art()

# Map the awake outline to the bounds of the existing loaf. The loaf's
# embedded paws must stay on the keyboard while its crown gently breathes.
func cloud_bed() -> Transform2D:
	return around(body_pivot, 0.0, Vector2(1.06,.66), Vector2(-3,51))

func draw_cloud_pose(body: Transform2D) -> void:
	var loaf := smoothstep(.81, .99, cloud_fold)
	var live := 1.0 - smoothstep(.90, 1.0, loaf)
	# Tuck in front of the lower edge. On waking the first strike can
	# land before the torso clears the top key row.
	var front := cloud_fold > .24 or (cloud_fold > 0.0 and input_animating())
	if live > 0.0:
		draw_layer("cloud_shadow", Transform2D.IDENTITY, 1.0 - cloud_fold)
		if not front:
			draw_cloud_hands(body, live)
		draw_cloud_face(body, live)
		if front:
			draw_cloud_hands(body, live)
	if loaf > 0.0:
		# Match both centers before changing the outline, keeping the core
		# opaque. Never fade a floating face over a second face on the desk.
		var breath := maxf(clock - last_activity - SLEEP_AFTER - 1.2, 0.0)
		var lift := sin(breath * TAU / 3.6) * .024
		var pose := around(Vector2(132,175), 0.0, Vector2(1.0 - .18 * lift, 1.0 + lift))
		if cloud_fold < 1.0:
			pose = body * cloud_bed().affine_inverse() * pose
		draw_layer("sleep", pose, loaf)
	draw_set_transform_matrix(Transform2D.IDENTITY)

# The cloud's hands are two free puffs, not the endpoints of an armature.
# Keep the input clock and key assignments; only the cloud renders this rig.
func cloud_key_hand(key: Dictionary) -> int:
	var hand := 0 if key.rect.get_center().x < GUARD_X else 1
	if mouse_engaged() and not hand_busy(1):
		hand = 0
	elif key.id == "space":
		hand = next_space_hand
		if hand_busy(hand):
			hand = 1 - hand
		next_space_hand = 1 - hand
	# The mouse can be released while the left puff is still holding an
	# opposite-side key. Never send the returning right puff through it.
	if hand == 1 and contacts[0].x >= GUARD_X:
		return -1
	# Do not transfer a held key or force a mid-air turn. Extra taps still
	# light their caps and update the same packet counters as all other pets.
	if not latest_held_key_for(hand).is_empty():
		return -1
	var active := strikes[hand]
	return -1 if not active.is_empty() and clock - active.start < REBOUND_AT else hand

func cloud_cap_depth(id: String) -> float:
	if not held_keycaps.has(id) and not flashes.has(id):
		return 0.0
	for hand in 2:
		var strike := strikes[hand]
		if not strike.is_empty() and strike.key.get("id","") == id:
			var age: float = clock - strike.start
			if not reduced_motion and age < CONTACT_AT:
				return 0.0
			if held.has(strike.scan):
				return KEY_TRAVEL
			return KEY_TRAVEL * (1.0 - smoothstep(REBOUND_AT, STRIKE_TIME, age))
		if held_keycaps.has(id) and latest_held_key_for(hand).get("id","") == id:
			return KEY_TRAVEL
	return 0.0

func cloud_hand_pose(hand: int, body: Transform2D) -> Dictionary:
	var side := -1.0 if hand == 0 else 1.0
	var rest := body * rest_hands[hand]
	var tuck := smoothstep(.23, .94, cloud_fold)
	rest += Vector2(-side * 31.0, -2.0) * tuck
	var strike := strikes[hand]
	var holding := not latest_held_key_for(hand).is_empty()
	var grip := hand == 1 and mouse_mix > .05 and strike.is_empty() and not holding
	var layer := "cloud_hand_left" if hand == 0 else "cloud_hand_right"
	var tip := rest
	var center := rest
	var scale := Vector2.ONE
	var angle := deg_to_rad(12.0) * side
	var press := 0.0
	var flight := 0.0
	if grip:
		tip = contacts[hand]
		if cloud_fold > 0.0:
			tip += (rest - rest_hands[hand]) * (1.0 - smoothstep(0.0,.72,mouse_mix))
		center = tip + Vector2(5.5,-.7) * mouse_mix
		angle = lerp_angle(angle, deg_to_rad(-22.0), mouse_mix)
		if mouse_mix > .4:
			layer = "cloud_grip"
		scale.y -= .08 * mouse_button_strength(0)
	elif not strike.is_empty() or holding:
		var age: float = STRIKE_TIME if strike.is_empty() else clock - strike.start
		var travel := 1.0 if reduced_motion else smoothstep(0.0, CONTACT_AT, age)
		var home := 0.0 if holding else smoothstep(REBOUND_AT, STRIKE_TIME, age)
		var weight := travel * (1.0 - home)
		flight = 0.0 if reduced_motion else sin(PI * weight)
		# Sweep down in front of the keyboard before moving across the body.
		# No rope back to the shoulder; the artwork always stays puff-sized.
		tip = contacts[hand] + Vector2(0.0, 11.0 * flight)
		if cloud_fold > 0.0:
			tip += (rest - rest_hands[hand]) * (1.0 - weight)
		press = (1.0 - home) if reduced_motion or age >= CONTACT_AT else 0.0
		center = tip - Vector2(0.0, (10.3 - 4.8 * press) * weight)
		scale = Vector2(1.0 - .14 * press, 1.0 - .26 * press)
		if not reduced_motion:
			scale += Vector2(-.09,.08) * flight
			angle = deg_to_rad(side * (12.0 - 7.0 * weight) + clampf((tip.x - rest.x) * .20, -12.0, 12.0) * flight)
		else:
			angle = 0.0
	elif reach_mix[hand] > .0:
		# A long hold ends outside the short strike phase. Let the existing
		# release filter bring it home rather than snapping back a full key row.
		tip = contacts[hand].lerp(rest, 1.0 - smoothstep(.0,.25,reach_mix[hand]))
		center = tip - Vector2(0,5.5 * reach_mix[hand])
	return {"layer":layer, "tip":tip, "center":center, "angle":angle,
		"scale":scale, "press":press, "grip":grip, "flight":flight}

func cloud_hand_pair(body: Transform2D) -> Array[Dictionary]:
	var left := cloud_hand_pose(0,body)
	var right := cloud_hand_pose(1,body)
	# A two-key chord can be narrower than one palm. Fan the palms out
	# independently of the logical key points, without crossing sides.
	var dx: float = right.center.x - left.center.x
	if dx < 28.0 and absf(right.center.y - left.center.y) < 24.0:
		var tight := clampf((28.0 - dx) / 18.0, 0.0, 1.0)
		left.scale.x *= 1.0 - .23 * tight
		if not right.grip:
			right.scale.x *= 1.0 - .23 * tight
		var width: float = 13.0 * left.scale.x + (13.8 if right.grip else 13.0 * right.scale.x) + (1.0 if right.grip else 2.3)
		var push := maxf(0.0,width - dx)
		var to_left := .66 if right.grip else .5
		left.center += Vector2(-push * to_left, tight * 4.0 * left.press)
		right.center += Vector2(push * (1.0-to_left), tight * 4.0 * right.press)
	return [left,right]

func draw_cloud_hands(body: Transform2D, opacity: float) -> void:
	for pose in cloud_hand_pair(body):
		var transform := Transform2D(pose.angle, pose.scale, 0.0, pose.center)
		draw_layer(pose.layer,transform,opacity)
	draw_set_transform_matrix(Transform2D.IDENTITY)

# The floating cloud has a complete lower silhouette, not a waist clipped by
# the desk. Draw it over the original rear-hand pass in its own local space.
func cloud_tired() -> float:
	# Open on the upstroke, before the first key is fully depressed.
	if input_animating():
		return smoothstep(.48, .76, cloud_fold)
	return smoothstep(.03, .15, cloud_fold)

func cloud_blinking() -> bool:
	if cloud_fold > 0.0:
		return cloud_tired() >= 1.0
	var period := float(anchors.get("blink_period", 0.0))
	return period > 0.0 and not reduced_motion and fposmod(clock + .5, period) > period - .12

# Local x of each vertical seam and its target x, top, bottom in the
# compressed body frame. Matched at the lobes of fog_body / fog_sleep.
# Only the brief settling interval uses this mesh; no texture readback.
const CLOUD_SEAMS := [
	Vector4(-80,-80,-61,82), Vector4(-67,-67.0,-61,81.8),
	Vector4(-64,-63.2,-70.6,88.4), Vector4(-58,-51.9,-72.1,87.4),
	Vector4(-56,-49.1,-67.4,84.6), Vector4(-50,-45.3,-60.8,79.3),
	Vector4(-44,-39.6,-59.2,77.0), Vector4(-38,-35.8,-56.8,68.5),
	Vector4(-28,-27.4,-56.8,61.5), Vector4(-18,-17.9,-57.3,59.8),
	Vector4(-11,-11.3,-56.2,59.1), Vector4(0,0.0,-61,68),
	Vector4(8,7.5,-60,62), Vector4(20,18.9,-59.9,63.5),
	Vector4(32,31.1,-60.5,70), Vector4(40,39.6,-62.7,83.5),
	Vector4(44,44.3,-62,82), Vector4(46,47.2,-68,84),
	Vector4(54,55.7,-68,84), Vector4(62,63.2,-65.9,85),
	Vector4(66,67,-68,84), Vector4(80,80,-68,84),
]

func draw_cloud_shell(body: Transform2D, opacity: float) -> void:
	var spread := smoothstep(.40, .82, cloud_fold)
	if spread <= 0.0:
		draw_layer("body",body,opacity)
		return
	var texture: Texture2D = art_layers.body.texture
	var shade := Color(1,1,1,opacity)
	var colors := PackedColorArray([shade,shade,shade,shade])
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var s := 0.0
	draw_set_transform_matrix(body)
	for seam: Vector4 in CLOUD_SEAMS:
		var x := lerpf(seam.x, seam.y, spread)
		var c := body_pivot + Vector2(x,lerpf(-60.0, seam.z, spread))
		var d := body_pivot + Vector2(x,lerpf(60.0, seam.w, spread))
		var u := (seam.x + 80.0) / 160.0
		if u > 0.0:
			var uv := PackedVector2Array([Vector2(s,0),Vector2(u,0),Vector2(u,1),Vector2(s,1)])
			draw_primitive(PackedVector2Array([a,c,d,b]), colors, uv, texture)
		a = c
		b = d
		s = u

# Accent only the head (the puff itself for fog), never its contact rig.
func cue_transform(body: Transform2D, pivot: Vector2) -> Transform2D:
	if key_cue.kind == KeyCue.NONE or reduced_motion or not key_feedback:
		return body
	var weight := 1.0 - maxf(sleep_mix, maxf(chicken_nap, cloud_fold))
	var compress := key_cue.squash * weight
	var scale_xy := Vector2(1.0 + .34 * compress, 1.0 - compress)
	return body * around(pivot, key_cue.tilt * weight, scale_xy, Vector2(0, key_cue.drop * weight))

func draw_cloud_face(body: Transform2D, awake: float) -> void:
	# When a tap wakes the puff, its lower outline is still on the board.
	# The face reacts now; only move the shell once it clears the keys.
	var rest := body
	body = puff_pose(body)
	var shell := body
	if cloud_fold > .0 and key_cue.kind != KeyCue.NONE:
		shell = rest if cloud_fold >= .32 else body.interpolate_with(rest, smoothstep(0.0, .32, cloud_fold))
	draw_cloud_shell(shell, awake)
	var gaze := Vector2.ZERO if reduced_motion else look.rotated(-body.get_rotation()).limit_length()
	var tired := cloud_tired()
	gaze *= 1.0 - tired
	var face := body.translated_local(gaze * Vector2(3.0, 1.8) + Vector2(-1,13.5) * cloud_fold)
	draw_layer("cloud_blush", face, awake)
	var period := float(anchors.get("expression_period", 0.0))
	if not key_cue.blink and cloud_fold == 0.0 and not reduced_motion and period > 0.0 and fposmod(clock, period) > period - .24:
		draw_layer("expression", face, awake)
	else:
		if key_cue.blink or cloud_blinking():
			draw_layer("cloud_blink", face, awake)
		else:
			var eyes := face.translated_local(gaze * Vector2(2.3, 1.6))
			if tired > 0.0:
				eyes = eyes * around(Vector2(135,94), 0.0, Vector2(1.0, 1.0 - .67 * tired))
			draw_layer("cloud_left_eye", eyes, awake)
			draw_layer("cloud_right_eye", eyes, awake)
		draw_layer("cloud_mouth", face, awake)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func refresh_art() -> void:
	if art_layers.is_empty():
		return
	var awake := 1.0 if art_layers.has("chicken_nap_wing") else 1.0 - sleep_mix
	var body_transform := live_body_transform()
	var period := float(anchors.get("expression_period", 0.0))
	var expression := awake > 0.0 and not reduced_motion and art_layers.has("expression") \
		and period > 0.0 and fposmod(clock, period) > period - .24
	update_body(body_transform, awake, expression)
	if art_layers.has("head"):
		update_head(cat_head_pose(body_transform), awake)
	else:
		head_sprite.hide()

func draw_body(body_transform: Transform2D, awake: float) -> void:
	var period := float(anchors.get("expression_period", 0.0))
	var expression := awake > 0.0 and not reduced_motion and art_layers.has("expression") \
		and period > 0.0 and fposmod(clock, period) > period - .24
	var tail_angle := 0.0 if reduced_motion else sin(clock * 2.7) * .04 - body_spring.value * .55
	if awake <= 0.0:
		return
	draw_layer("tail", body_transform * around(tail_pivot, tail_angle), awake)
	draw_layer("expression" if expression else "body", body_transform, awake)

func draw_front_pass(item: CanvasItem) -> void:
	var chicken := art_layers.has("chicken_seat")
	if art_layers.is_empty() or (limb_behind() and not chicken):
		return
	var awake := 1.0 if art_layers.has("chicken_nap_wing") else 1.0 - sleep_mix
	if awake <= 0.0:
		return
	var body_transform := live_body_transform()
	if chicken:
		if chicken_cradle > 0.0:
			chicken_part(item,"chicken_nap_shade",Transform2D.IDENTITY,chicken_cradle)
		var supported := chicken_cradle > .10
		if supported:
			draw_chicken_head(item, body_transform, awake)
		for hand in 2:
			var pose := chicken_wing_pose(hand, body_transform)
			chicken_part(item, pose.layer, pose.transform, awake)
		if not supported:
			draw_chicken_head(item, body_transform, awake)
		item.draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		for hand in 2:
			draw_limb(item, hand, body_transform, awake)

# Both feathers attach to the same seated bib. Move that bib toward the
# intended key *before* the strike arc, never move the desk or the feet.
func advance_chicken_lean(dt: float) -> void:
	if reduced_motion:
		chicken_lean = Vector2.ZERO
		return
	var goal := Vector2.ZERO
	for hand in 2:
		var strike := strikes[hand]
		var held_key := latest_held_key_for(hand)
		var rest_root := point(anchors.hands[hand].visual_shoulder)
		var target := rest_hands[hand]
		if not strike.is_empty() and (not held_key.is_empty() or clock - strike.start < REBOUND_AT):
			target = strike.target
		elif not held_key.is_empty():
			target = key_contact(keycaps[held_key.id], hand)
		elif hand == 1 and mouse_engaged():
			goal.x += 1.0
			goal.y = maxf(goal.y, .52)
			continue
		else:
			continue
		var delta := target - rest_root
		var weight := smoothstep(30.0, 53.0, delta.length())
		goal.y = maxf(goal.y, weight)
		goal.x += clampf(delta.x / 18.0, -1.0, 1.0) * weight
	goal.x = clampf(goal.x, -1.0, 1.0)
	# A bounded approach also covers an immediate opposite-side packet.
	var follow := 1.0 - exp(-dt * (40.0 if goal != Vector2.ZERO else 24.0))
	var step := (goal - chicken_lean) * follow
	chicken_lean += step.clamp(Vector2.ONE * -dt * 23.0, Vector2.ONE * dt * 23.0)
	if chicken_lean.distance_squared_to(goal) < .0001:
		chicken_lean = goal

func chicken_wing_pose(hand: int, body: Transform2D) -> Dictionary:
	if chicken_cradle > .10:
		return chicken_resting_wing(hand,body)
	var mirror := 1.0 if hand == 0 else -1.0
	var root := body * point(anchors.hands[hand].visual_shoulder)
	var strike := strikes[hand]
	var holding := not latest_held_key_for(hand).is_empty()
	var grip := hand == 1 and mouse_mix > .01 and strike.is_empty() and not holding
	var rest := body * rest_hands[hand]
	var aim := contacts[hand]
	if reduced_motion and not strike.is_empty() and not holding and clock - strike.start >= CONTACT_AT:
		aim = rest
	elif not strike.is_empty() and not reduced_motion:
		# First transfer weight; only then open the tucked feathers. At the
		# 56 ms landing and while held, use the cap's real travel exactly.
		var age: float = clock - strike.start
		var start := smoothstep(.009, .041, age) if Vector2(strike.origin).distance_to(rest_hands[hand]) < 4.0 else 1.0
		var end := 1.0 if holding else 1.0 - smoothstep(REBOUND_AT, STRIKE_TIME, age)
		aim = rest.lerp(aim, start * end)
	elif not holding and not grip and strike.is_empty():
		aim = rest + (contacts[hand] - rest_hands[hand])
	var delta := aim - root
	var span := delta.length()
	# One unbroken ink silhouette per side. Registration points are in
	# the final feather, not in the clear margin of the imported SVG.
	var key := "chicken_wing_fold"
	var marker := Vector2(3.5, 26.5 + smoothstep(31.0, 35.5, span))
	var width := 1.0
	if grip and mouse_mix >= .44:
		key = "chicken_wing_mouse"
		mirror = 1.0
		marker = Vector2(18.5, 33.2) if mouse_button_strength(1) > .5 else Vector2(11.0, 31.0)
	elif not grip and span > 35.5:
		key = "chicken_wing_reach"
		# The leading edge points inward at the centre keys. The other
		# primaries tuck back toward the corresponding side of the chest.
		var inward := smoothstep(13.0, 22.0, delta.x * mirror)
		if delta.x * mirror > 7.0:
			mirror = -mirror
		width = lerpf(.94, .84, smoothstep(15.0, 28.0, absf(delta.x)))
		marker = Vector2(-19.6 - 3.1 * inward, lerpf(39.0, 43.8, smoothstep(35.5, 52.0, span)))
	var lateral := marker.x * width * mirror
	var down := sqrt(maxf(0.0, span * span - lateral * lateral))
	var projection := clampf(down / marker.y, .73, 1.31)
	var offset := Vector2(lateral, marker.y * projection)
	var facing := offset.angle_to(delta)
	var pose := Transform2D(facing, Vector2(width * mirror, projection), 0.0, root)
	return {"layer":key, "transform":pose, "tip":pose * marker, "root":root,
		"marker":marker, "projection":projection, "angle":facing}

# One articulated face from alert to asleep. Keep the common timer intact:
# the bib, head and wings may all get up at different speeds on first input.
func advance_chicken_nap(dt: float, quiet: float) -> void:
	if reduced_motion:
		chicken_nap = 0.0
		chicken_sink = 0.0
		chicken_cradle = 0.0
		chicken_breath = 0.0
		chicken_recover = -1.0
		return
	if quiet > DROWSY_AFTER:
		# Nod with open wings while drowsy; only raise the cradle near bed.
		var nod := .105 * smoothstep(DROWSY_AFTER,DROWSY_AFTER + 3.0,quiet) + .065 * idle_nod
		var rest := lerpf(nod, .48, smoothstep(SLEEP_AFTER - 2.4, SLEEP_AFTER, quiet))
		rest += .52 * smoothstep(0.0,1.0,sleep_mix)
		chicken_nap = move_toward(chicken_nap,rest,dt * .72)
		chicken_sink = smoothstep(.08,.95,chicken_nap)
		chicken_cradle = smoothstep(.32,.69,chicken_nap)
		chicken_recover = -1.0
	else:
		if chicken_nap > .22 and chicken_recover < 0.0:
			chicken_recover = 0.0
		if chicken_recover >= 0.0:
			chicken_recover += dt
			if chicken_recover > .40:
				chicken_recover = -1.0
		# Finish lifting more gently as the crown nears the awake height.
		var lift := 4.5 if chicken_nap > .45 else 3.4
		chicken_nap = move_toward(chicken_nap,0.0,dt * lift)
		chicken_sink = move_toward(chicken_sink,0.0,dt * 8.2)
		chicken_cradle = move_toward(chicken_cradle,0.0,dt * 31.0)
	var settled := maxf(0.0,quiet-SLEEP_AFTER-.4)
	chicken_breath = move_toward(chicken_breath,sin(settled*TAU/3.8),dt*3.0)

func chicken_resting_wing(hand: int, body: Transform2D) -> Dictionary:
	var mirror := 1.0 if hand == 0 else -1.0
	var nap: Dictionary = anchors.nap
	var shoulder := body * point(anchors.hands[hand].visual_shoulder)
	var root := shoulder.lerp(point(nap.shoulders[hand]),chicken_cradle)
	# Keep the palm close to the fold until the face settles between the tips.
	var angle := deg_to_rad(lerpf(11.0, float(nap.fold_degrees), chicken_cradle)) * mirror
	var size_x := lerpf(.67, .94, chicken_cradle)
	var pose := Transform2D(angle, Vector2(size_x * mirror, 1.06 - .06 * chicken_cradle), 0.0, root)
	var marker := Vector2(27,20)
	return {"layer":"chicken_nap_wing","transform":pose,"root":root,"tip":pose * marker,
		"marker":marker,"angle":angle,"projection":pose.y.length()}

func chicken_lids() -> float:
	if chicken_recover >= 0.0:
		return 1.0 - smoothstep(0.0,.051,chicken_recover)
	return smoothstep(.025,.295,chicken_nap)

func chicken_blinking() -> bool:
	if chicken_recover >= 0.0 or chicken_nap > .02:
		return chicken_lids() > .85
	var period := float(anchors.get("blink_period", 0.0))
	return not reduced_motion and period > 0.0 and fposmod(clock + .4, period) > period - .13

func chicken_head_transform(body: Transform2D) -> Transform2D:
	var tilt := 0.0 if reduced_motion else clampf(head_spring.value, -.11, .11)
	var upright := body * around(head_pivot, tilt, Vector2.ONE, Vector2(0,idle_lift))
	if cadence.lean > 0.0:
		upright *= around(head_pivot, cadence.roll * .018, Vector2.ONE, Vector2(0,3.2 * cadence.lean))
	upright = cue_transform(upright, head_pivot)
	var stretch := stretch_amount()
	if stretch > 0.0:
		upright *= around(head_pivot, -.046 * stretch, Vector2.ONE, Vector2(0, -3.3 * stretch))
	if chicken_nap == 0.0 and chicken_recover < 0.0:
		return upright
	var nap: Dictionary = anchors.nap
	var pivot := point(nap.head_from)
	var from := upright * pivot - Vector2(0,float(nap.chest_drop)*chicken_sink)
	var landing := point(nap.head_rest) + Vector2(0,-.85 * chicken_breath)
	var center := from.lerp(landing,chicken_nap)
	var angle := lerp_angle(upright.get_rotation(),deg_to_rad(float(nap.head_degrees)),chicken_nap)
	var scale_y := lerpf(1.0,float(nap.height_scale),chicken_nap)
	if chicken_recover >= .19:
		# Tiny settling tilt after the first press, never a forced jump.
		var settle := sin(PI * clampf((chicken_recover-.19)/.21,0.0,1.0))
		angle += settle * .032
		center.y -= settle * 1.2
	return around(pivot,angle,Vector2(1.0,scale_y),center-pivot)

func draw_chicken_head(item: CanvasItem, body: Transform2D, awake: float) -> void:
	var head := chicken_head_transform(body)
	# The base stays under the hair while the crown trails the turn.
	var crest := chicken_crest_pose(head)
	chicken_part(item, "chicken_crest", crest, awake)
	chicken_part(item, "chicken_face", head, awake)
	chicken_part(item, "chicken_hair", head, awake)
	var tired := chicken_lids()
	var gaze := Vector2.ZERO if reduced_motion else look.rotated(-head.get_rotation()).limit_length()
	gaze *= 1.0 - tired
	var face := head.translated_local(gaze * Vector2(1.3,.85))
	if key_cue.blink or chicken_blinking():
		var lids := face * around(Vector2(134,84), 0.0, Vector2(.86,.72).lerp(Vector2.ONE,tired))
		chicken_part(item, "chicken_blink", lids, awake)
	else:
		for center: Array in anchors.eye_centers:
			var eye := face.translated_local(point(center) + gaze * Vector2(1.7,1.05))
			if tired > 0.0:
				eye = eye.translated_local(Vector2(0,2.0*tired)).scaled_local(Vector2(1,1.0-.86*tired))
			chicken_part(item, "chicken_eye", eye, awake)
		var brow := face * around(Vector2(134,84),0.0,Vector2(1,1.0-.56*tired),Vector2(0,1.4*tired))
		chicken_part(item, "chicken_brow", brow, awake)
	chicken_part(item, "chicken_beak", face, awake)
	item.draw_set_transform_matrix(Transform2D.IDENTITY)

func chicken_part(item: CanvasItem, key: String, transform: Transform2D, opacity: float) -> void:
	var part: Dictionary = art_layers[key]
	item.draw_set_transform_matrix(transform)
	item.draw_texture_rect(part.texture, part.rect, false, Color(1,1,1,opacity))

func draw_bubble_pass(item: CanvasItem) -> void:
	if focus_done > 0.0:
		FocusSession.draw_note(item, label_font, Vector2(canvas.x * .5, canvas.y - 17))
	# Keep the original label timer; don't paint a key name over the sleeping face.
	if art_layers.is_empty() or reduced_motion or cloud_fold > .53:
		return
	if accent_at >= 0.0 and clock - accent_at < ACCENT_TIME:
		draw_accent(item, (clock - accent_at) / ACCENT_TIME)
	draw_bubbles(item)

func draw_accent(item: CanvasItem, phase: float) -> void:
	# In the margin beside the pose, clear of the keys, face and mouse.
	var strength := (1.0 - smoothstep(.3, 1.0, phase)) * (.7 + .3 * smoothstep(0.0, .2, phase))
	var sign_x := -1.0 if accent_side == 0 else 1.0
	var origin := Vector2(GUARD_X + 72.0 * sign_x, 112.0 - 5.0 * phase)
	var rim := Color("a46940")
	var light := Color("ffe099")
	rim.a = strength * .78
	light.a = strength
	item.draw_set_transform_matrix(Transform2D.IDENTITY)
	for index in 3:
		var ray := Vector2(sign_x, -.18).rotated((index - 1) * .70 * sign_x)
		var start := origin + ray * (3.0 + 2.0 * phase)
		var finish := start + ray * ((7.0 if index == 1 else 4.0) * strength)
		item.draw_line(start, finish, rim, 3.5, true)
		item.draw_line(start, finish, light, 1.8, true)

func live_body_transform() -> Transform2D:
	# The seated bib is attached to the fixed haunches, not a hover rig.
	var fixed := reduced_motion or art_layers.has("chicken_seat")
	var breathing := 0.0 if fixed else sin(clock * 2.1) * (1.0 - sleep_mix)
	var angle := 0.0 if reduced_motion else body_spring.value * float(anchors.get("sway", 1.0))
	var lift := breathing * float(anchors.get("float", 0.0))
	if art_layers.has("cloud_left_eye"):
		lift += idle_lift
	if art_layers.has("chicken_wing_fold"):
		var shift := chicken_lean * Vector2(6.6, 4.6)
		shift.y += float(anchors.nap.chest_drop) * chicken_sink
		return around(Vector2(134,119), chicken_lean.x * .085, Vector2.ONE, shift)
	if cloud_fold > 0.0 or (sleep_mix > 0.0 and art_layers.has("cloud_left_eye")):
		var hover := around(body_pivot, angle, Vector2(1.0, 1.0 + breathing * .004), Vector2(0,lift))
		return hover.interpolate_with(cloud_bed(), cloud_fold)
	if art_layers.has("cloud_left_eye") and cadence.lean > 0.0:
		var puff := Vector2(1.0 + .043 * cadence.lean, 1.0 + breathing * .004 + .024 * cadence.lean)
		return around(body_pivot, angle + cadence.roll * .024, puff, Vector2(0, lift + 4.2 * cadence.lean))
	return around(body_pivot, angle, Vector2(1.0, 1.0 + breathing * .004 - sleep_mix * .30), Vector2(0, lift))

func update_body(body_transform: Transform2D, awake: float, expression: bool) -> void:
	# A front-limbed pet draws its body inside _draw, before the desk. Only the
	# behind-limbed rig uses the clipped sprite copies.
	if not limb_behind() or art_layers.has("cloud_left_eye"):
		for layer: String in body_sprites:
			body_sprites[layer].visible = false
		return
	var tail_angle := 0.0 if reduced_motion else sin(clock * 2.7) * .04 - body_spring.value * .55
	for layer: String in body_sprites:
		var sprite: Sprite2D = body_sprites[layer]
		var art: Dictionary = art_layers.get(layer, {})
		var shown := awake > 0.0 and not art.is_empty()
		if layer == "expression":
			shown = shown and expression
		elif layer == "body":
			shown = shown and not (expression and art_layers.has("expression"))
		sprite.visible = shown
		if not shown:
			continue
		var texture: Texture2D = art.texture
		var rect: Rect2 = art.rect
		var transform := body_transform
		if layer == "tail" and not art_layers.has("chicken_seat"):
			transform = body_transform * around(tail_pivot, tail_angle)
		sprite.texture = texture
		sprite.transform = transform * Transform2D(0.0, rect.size / texture.get_size(), 0.0, rect.position)
		sprite.modulate = Color(1., 1., 1., awake)

func update_head(transform: Transform2D, opacity: float) -> void:
	head_sprite.visible = opacity > 0.0
	if not head_sprite.visible:
		return
	var blinking := not reduced_motion and art_layers.has("blink") and (tap_amount() > .32 or key_cue.blink or idle_nod > .82 or fposmod(clock + .4, 4.3) > 4.18)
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
		draw_colored_polygon(leg, desk.leg)
		draw_polyline(PackedVector2Array([leg[0], leg[3], leg[2], leg[1]]), desk.rim, 1.1, true)
		draw_line(Vector2(x + 2, 198), Vector2(x + 3, 229), desk.leg_light, 1.2, true)

func draw_desk_surface() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var edge := PackedVector2Array([Vector2(62, DESK_EDGE), Vector2(215, DESK_EDGE),
		Vector2(231, 180), Vector2(233, 187), Vector2(230, 192),
		Vector2(52, 192), Vector2(48, 188), Vector2(49, 182)])
	draw_colored_polygon(edge, desk.apron)
	var top := PackedVector2Array([edge[0], edge[1], edge[2], Vector2(229, 185),
		Vector2(53, 185), edge[7]])
	draw_colored_polygon(top, desk.surface)
	if desk_theme != "wood":
		draw_desk_inlay()
	edge.append(edge[0])
	draw_polyline(edge, desk.rim, 1.15, true)
	draw_line(Vector2(54, 185), Vector2(227, 185), desk.lip, 1.2, true)

# Insets stay inside the solid desk at all supported scales. Do not change the
# transparent outline, desk edge, keyboard, mouse, or pet occlusion order.
func draw_desk_inlay() -> void:
	if desk_theme == "cloud":
		# Enamel reflection and a small bank of three soft lobes on each side.
		draw_line(Vector2(67,153), Vector2(211,153), Color("d3f3ff"), 1.6, true)
		for x in [64.0, 219.0]:
			var base := Vector2(x, 179.0)
			draw_circle(base + Vector2(-3,-.7), 2.6, Color("effaff"), true, -1.0, true)
			draw_circle(base + Vector2(0,-2.1), 3.3, Color("effaff"), true, -1.0, true)
			draw_circle(base + Vector2(3.1,0), 2.0, Color("effaff"), true, -1.0, true)
			draw_circle(base + Vector2(1,-8.3), 1.1, Color("edffff"), true, -1.0, true)
		for x in [61.0, 198.0]:
			draw_line(Vector2(x,188.5), Vector2(x+18,188.5), Color("b6e0f6"), 1.6, true)
			draw_line(Vector2(x+20,188.5), Vector2(x+23,188.5), Color("e4f9ff"), 1.6, true)
	elif desk_theme == "sport":
		# Matte plastic, inset track stripes and a pair of reflective ticks.
		draw_line(Vector2(67,153), Vector2(211,153), Color("838e99"), 1.4, true)
		for side in [-1.0, 1.0]:
			var x := 66.0 if side < 0 else 214.0
			draw_line(Vector2(x,159), Vector2(x+9*side,182), Color("ff9146"), 3.4, true)
			draw_line(Vector2(x-3*side,165), Vector2(x+3*side,181), Color("fff0ca"), 1.6, true)
		for x in [61.0, 67.0, 73.0, 205.0, 211.0, 217.0]:
			draw_line(Vector2(x,190), Vector2(x+3,187), Color("ff9240"), 2.5, true)
		draw_line(Vector2(92,188.5), Vector2(188,188.5), Color("596576"), 1.2, true)

func draw_board() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	board_style.bg_color = desk.case_side
	draw_style_box(board_style, BOARD)
	board_style.bg_color = desk.case_top
	draw_style_box(board_style, Rect2(BOARD.position, BOARD.size - Vector2(0, 4)))
	for key: Dictionary in ordered_caps:
		var rect: Rect2 = key.rect
		draw_style_box(cap_shadow, Rect2(rect.position + Vector2(0, 1), rect.size))
		rect.position.y += cap_depth(key.id)
		var active := key_feedback and (held_keycaps.has(key.id) or flashes.has(key.id))
		cap_face.bg_color = desk.active if active else desk.key
		if not active and key.accent == "mod":
			cap_face.bg_color = desk.mod
		elif not active and key.accent == "orange":
			cap_face.bg_color = desk.accent
		draw_style_box(cap_face, rect)
		draw_set_transform(rect.get_center(), PI)
		draw_string(label_font, key.caption_offset, key.label, HORIZONTAL_ALIGNMENT_LEFT, -1, key.caption_size, desk.ink)
		draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_mouse() -> void:
	var active := maxf(mouse_button_strength(0), mouse_button_strength(1))
	var wheel := maxf(mouse_button_strength(2), 1.0 if clock < wheel_until else 0.0)
	var roll := wheel_direction * wheel * .17
	var center := MOUSE_CENTER + mouse_motion + Vector2(0, active * .8)
	draw_set_transform(center + Vector2(0, 6), -.58, Vector2(1., .61))
	draw_circle(Vector2.ZERO, 19., Color(.26, .16, .08, .14), true, -1., true)
	draw_set_transform(center, -.58, Vector2(1., .61))
	draw_circle(Vector2.ZERO, 18.0, desk.rim, true, -1., true)
	draw_circle(Vector2.ZERO, 16.6, desk.mouse, true, -1., true)
	draw_arc(Vector2.ZERO, 16., .18, 2.6, 22, desk.bevel, 3., true)
	var buttons := PackedVector2Array([Vector2(-14, -7), Vector2(-5, -14), Vector2(3, -13),
		Vector2(1, -2), Vector2(-16, -1)])
	draw_colored_polygon(buttons, desk.left.lerp(desk.left_down, mouse_button_strength(0)))
	var other := PackedVector2Array([Vector2(-16, 0), Vector2(1, 0), Vector2(2, 11),
		Vector2(-4, 14), Vector2(-13, 8)])
	draw_colored_polygon(other, desk.right.lerp(desk.right_down, mouse_button_strength(1)))
	draw_line(Vector2(-16, 0), Vector2(3, 0), desk.divider, 1., true)
	draw_set_transform(center + Vector2(-2, -3), -.90 + roll, Vector2(1., .52))
	draw_circle(Vector2.ZERO, 6.1, desk.hub, true, -1., true)
	draw_circle(Vector2(-.3, -.3), 4.9, desk.wheel.lerp(desk.roll, wheel), true, -1., true)
	draw_line(Vector2(-3, 0), Vector2(3, 0), desk.groove, .9, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

# One limb entry point. Paws are the cat's approved vector paw; puff and wing
# build a single closed silhouette from the same two-bone chain, so the root is
# always a solid shape hidden behind the body instead of a stretched sprite.
func draw_limb(item: CanvasItem, hand: int, body_transform: Transform2D, opacity: float) -> void:
	if String(limb_spec().get("style", "paw")) == "paw":
		draw_paw(item, hand, body_transform, opacity)
	else:
		draw_formed_limb(item, hand, body_transform, opacity)

# KuroCat keeps a locally anchored curled paw separate from its working pose.
# The transition below keeps the root on the chest and solves a bounded elbow.
func draw_paw(item: CanvasItem, hand: int, body_transform: Transform2D, opacity: float) -> void:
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
	item.draw_set_transform_matrix(Transform2D.IDENTITY)
	if work > .72:
		item.draw_set_transform(tip + Vector2(0, 2), 0., Vector2(1.0, .32))
		item.draw_circle(Vector2.ZERO, 7.0, Color(.21, .11, .07, .23 * opacity), true, -1., true)
		item.draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rounded_stroke(item, path, 6.5, Color(OUTLINE, opacity))
	draw_rounded_stroke(item, path, 5.2, Color(FUR, opacity))
	if work > .65:
		item.draw_line(path[5], path[6], Color(STRIPE, opacity), 8.0, true)
	else:
		item.draw_circle(path[5], 3.3, Color(FUR.lerp(STRIPE, .55), opacity), true, -1., true)
	var angle := lerp_angle(-side * .24, (tip - path[8]).angle(), work)
	item.draw_set_transform(tip, angle, Vector2(1.0, lerpf(.9, .77, work)))
	item.draw_circle(Vector2.ZERO, 8.0, Color(OUTLINE, opacity), true, -1., true)
	item.draw_circle(Vector2(-.35, -.35), 6.65, Color(CREAM, opacity), true, -1., true)
	item.draw_arc(Vector2(3.4, -2.6), 2.0, -.2, 1.24, 7, Color("b87954", opacity), .9, true)
	item.draw_arc(Vector2(3.4, 1.8), 2.0, -.2, 1.24, 7, Color("b87954", opacity), .9, true)
	item.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_rounded_stroke(item: CanvasItem, points: PackedVector2Array, radius: float, color: Color) -> void:
	for i in range(1, points.size()):
		item.draw_line(points[i - 1], points[i], color, radius * 2.0, true)
	for point_on_stroke in points:
		item.draw_circle(point_on_stroke, radius, color, true, -1., true)

func rendered_paw_tip(hand: int, body_transform: Transform2D) -> Vector2:
	if art_layers.has("chicken_wing_fold"):
		return chicken_wing_pose(hand,body_transform).tip
	if art_layers.has("cloud_hand_left"):
		return cloud_hand_pose(hand,body_transform).tip
	var shoulder: Vector2 = body_transform * shoulders[hand]
	var curl := body_transform * rest_hands[hand]
	var tip := curl.lerp(contacts[hand], smoothstep(0.0, .86, reach_mix[hand]))
	return shoulder + (tip - shoulder).limit_length(reach() - .8)

static func work_elbow(shoulder: Vector2, tip: Vector2, side: float, upper := UPPER_ARM, lower := FOREARM) -> Vector2:
	var length := maxf(4.0, shoulder.distance_to(tip))
	var direction := (tip - shoulder).normalized()
	var along := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var offset := sqrt(maxf(0.0, upper * upper - along * along))
	# Keep the elbow tucked toward the chest in the desktop-camera projection.
	var normal := Vector2(direction.y, -direction.x) * side
	return shoulder + direction * along + normal * minf(offset * .48, 13.0)

func draw_formed_limb(item: CanvasItem, hand: int, body_transform: Transform2D, opacity: float) -> void:
	var spec := limb_spec()
	var style := String(spec.get("style", "puff"))
	var side := -1.0 if hand == 0 else 1.0
	var shoulder: Vector2 = body_transform * shoulders[hand]
	var tip := rendered_paw_tip(hand, body_transform)
	var span := shoulder.distance_to(tip)
	var direction := (tip - shoulder) / maxf(span, .001)
	var normal := Vector2(direction.y, -direction.x) * side
	# A formed limb is one closed silhouette, so the bow has to stay well under
	# its own half-width; otherwise the flank offsets cross and the polygon
	# cannot be triangulated.
	var bow := minf(3.0, span * .14)
	var elbow := shoulder.lerp(tip, .5) + normal * bow
	var path := PackedVector2Array()
	for i in SPINE_STEPS:
		var t := float(i) / float(SPINE_STEPS - 1)
		path.append(shoulder.lerp(elbow, t).lerp(elbow.lerp(tip, t), t))
	# A wing keeps its proportions: the whole shape grows with the reach instead
	# of being stretched along one axis. A cloud wisp keeps its puff size and
	# only changes how far the puff travels.
	var grow := 1.0
	if style == "wing":
		grow = clampf(span / float(spec.get("span", 50.0)), .72, 1.0)
	var root_width := float(spec.get("root", 14.0)) * grow
	var waist_width := float(spec.get("waist", 12.0)) * grow
	var tip_width := float(spec.get("tip", 14.0)) * grow
	var flare := float(spec.get("flare", 0.0))
	var widths := PackedFloat32Array()
	for i in SPINE_STEPS:
		var t := float(i) / float(SPINE_STEPS - 1)
		var width := lerpf(root_width, waist_width, smoothstep(0.0, .6, t))
		width = lerpf(width, tip_width, smoothstep(.6, 1.0, t))
		if flare > 0.0:
			# Circular cap profile: the end of the limb is a round puff whose
			# width follows a circle, so it reads as a cloud lump rather than a
			# balloon on a string.
			var radius := tip_width * .5
			var away := tip.distance_to(path[i])
			if away < radius:
				var falloff := 1.0 - (away / radius) * (away / radius)
				width = maxf(width, tip_width * pow(falloff, .42))
		widths.append(width)
	var outline := limb_silhouette(path, widths, float(spec.get("cap", 1.0)), int(spec.get("lobes", 0)),
		float(spec.get("notch", .22)))
	# Close the old driver with a rounded shoulder under the head.
	if art_layers.has("chicken_seat"):
		var start := (outline[-1] - shoulder).angle()
		for i in range(1,8):
			outline.append(shoulder + Vector2.from_angle(start + PI * float(i) / 8.0) * root_width * .5)
	var fill := Color(spec.get("fill", "f8d9c8"))
	var line := Color(spec.get("outline", "553029"))
	var line_width := float(spec.get("line", 2.4))
	item.draw_set_transform_matrix(Transform2D.IDENTITY)
	item.draw_colored_polygon(outline, Color(fill, opacity))
	var closed := outline.duplicate()
	closed.append(outline[0])
	item.draw_polyline(closed, Color(line, opacity), line_width, true)
	draw_limb_detail(item, spec, path, widths, opacity)
	# A soft contact shadow keeps the limb sitting on the caps instead of floating.
	if reach_mix[hand] > .72:
		item.draw_set_transform(tip + Vector2(0, 2.2), 0., Vector2(1.0, .34))
		item.draw_circle(Vector2.ZERO, tip_width * .52, Color(.21, .11, .07, .22 * opacity), true, -1., true)
		item.draw_set_transform_matrix(Transform2D.IDENTITY)

# Builds one closed silhouette: the left flank of the spine, the cap (round, or
# scalloped for feathers), then the right flank back to the root.
func limb_silhouette(path: PackedVector2Array, widths: PackedFloat32Array, cap_scale: float,
		lobes: int, notch: float) -> PackedVector2Array:
	var count := path.size()
	var points := PackedVector2Array()
	var normals := PackedVector2Array()
	for i in count:
		var ahead := path[mini(i + 1, count - 1)]
		var behind := path[maxi(i - 1, 0)]
		var direction := (ahead - behind).normalized()
		if direction.is_zero_approx():
			direction = Vector2.DOWN
		normals.append(Vector2(direction.y, -direction.x))
		points.append(path[i] + normals[i] * widths[i] * .5)
	var last := count - 1
	var tip := path[last]
	var direction := (path[last] - path[last - 1]).normalized()
	if direction.is_zero_approx():
		direction = Vector2.DOWN
	var cap_radius := widths[last] * .5 * cap_scale
	var start := normals[last].angle()
	for step in 7:
		var t := float(step + 1) / 7.0
		var angle := start + PI * t
		var radius := cap_radius
		if lobes > 0:
			radius *= 1.0 - notch * (0.5 - 0.5 * cos(TAU * lobes * t))
		points.append(tip + Vector2.from_angle(angle) * radius)
	for i in range(last - 1, -1, -1):
		points.append(path[i] - normals[i] * widths[i] * .5)
	return points

func draw_limb_detail(item: CanvasItem, spec: Dictionary, path: PackedVector2Array,
		widths: PackedFloat32Array, opacity: float) -> void:
	var style := String(spec.get("style", "puff"))
	var shade := Color(spec.get("shade", "eec3ad"))
	if style == "wing":
		# Two short quill lines read as feathers without adding another outline.
		for i in 2:
			var at := path.size() - 4 - i * 3
			var direction := (path[mini(at + 2, path.size() - 1)] - path[maxi(at - 2, 0)]).normalized()
			var normal := Vector2(direction.y, -direction.x)
			var start := path[at] + normal * widths[at] * .16
			item.draw_line(start, start + direction * 7.0 + normal * 1.4, Color(shade, opacity * .85), 1.15, true)
		return
	if style == "puff":
		# A soft highlight on the upper half keeps the wisp reading as cloud
		# rather than as a flat tube.
		var mid := path[path.size() * 2 / 3]
		var back := (path[path.size() * 2 / 3] - path[path.size() * 2 / 3 - 1]).normalized()
		item.draw_circle(mid + Vector2(back.y, -back.x) * widths[path.size() * 2 / 3] * .16,
			widths[path.size() * 2 / 3] * .26, Color(1, 1, 1, opacity * .35), true, -1., true)

func draw_bubbles(item: CanvasItem) -> void:
	for bubble in bubbles:
		var remaining: float = (bubble.until - clock) / .30
		var pos: Vector2 = bubble.pos - Vector2(0, 16.0 + (1.0 - remaining) * 21.0)
		if art_layers.has("cloud_hand_left"):
			# Keep far-key labels off the descending puff.
			pos.x += 20.0 if pos.x < 105.0 else (-20.0 if pos.x > 164.0 else 0.0)
		elif art_layers.has("chicken_wing_fold"):
			# Don't cover the feather tip or stack adjacent centre-key labels.
			var side := -1.0 if pos.x < GUARD_X else 1.0
			pos.x += (21.0 if absf(pos.x-GUARD_X) > 23.0 else 9.0) * side
		if key_cue.ready >= 0.0:
			# Reuse the original labels, with their bottom above the top row.
			# Separate Ctrl and S even on the wider puff.
			pos.y = minf(pos.y, DESK_EDGE - 3.0)
			if bubble.label == keycaps.lctrl.label:
				pos.x = maxf(pos.x, 201.0)
		var rect := Rect2(pos - Vector2(9, 7), Vector2(18, 14))
		item.draw_set_transform_matrix(Transform2D.IDENTITY)
		item.draw_style_box(bubble_style, rect)
		var width := label_font.get_string_size(bubble.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var baseline := (label_font.get_ascent(9) - label_font.get_descent(9)) * .5
		item.draw_string(label_font, pos + Vector2(-width * .5, baseline), bubble.label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("693b2c"))
