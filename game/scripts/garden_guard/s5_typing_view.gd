extends Control

const CANVAS := Vector2i(288, 288)
const ACTORS := ["deepseek", "claude"]
const RIG := preload("res://scripts/garden_guard/s5_typing_rig.gdshader")
const INK := Color("69493d")
const UNIT := 15.0
const ROW_HEIGHT := 13.0
const MAIN_X := 9.0
const MAIN_Y := 207.0
const GUARD_X := 164.0
const KEY_ROWS := [
	"01:Esc -:_:0.75 3b:F1 3c:F2 3d:F3 3e:F4 -:_:0.25 3f:F5 40:F6 41:F7 42:F8 -:_:0.25 43:F9 44:F10 57:F11 58:F12",
	"29:` 02:1 03:2 04:3 05:4 06:5 07:6 08:7 09:8 0a:9 0b:0 0c:- 0d:= 0e:BS:2",
	"0f:Tab:1.5 10:Q 11:W 12:E 13:R 14:T 15:Y 16:U 17:I 18:O 19:P 1a:[ 1b:] 2b:\\:1.5",
	"3a:Caps:1.75 1e:A 1f:S 20:D 21:F 22:G 23:H 24:J 25:K 26:L 27:; 28:' 1c:Enter:2.25",
	"2a:Shift:2.25 2c:Z 2d:X 2e:C 2f:V 30:B 31:N 32:M 33:, 34:. 35:/ 36:Shift:2.75",
	"1d:Ctrl:1.25 db:Win:1.25 38:Alt:1.25 39:Space:6.25 b8:Alt:1.25 dc:Win:1.25 dd:Menu:1.25 9d:Ctrl:1.25",
]
const NAV_ROWS := [
	"b7:Prt 46:Scr 145:Pau",
	"d2:Ins c7:Home c9:Pg↑",
	"d3:Del cf:End d1:Pg↓",
	"",
	"-:_ c8:↑",
	"cb:← d0:↓ cd:→",
]
const LEGENDS := {"BS": "Backspace", "Prt": "Print Screen", "Scr": "Scroll Lock", "Pau": "Pause"}
const REST := [Vector2(137, 218), Vector2(192, 218)]
const MAX_EFFECTS := 28

var actor_id := "deepseek"
var rig := ShaderMaterial.new()
var look := Vector2.ZERO
var keyboard := StyleBoxFlat.new()
var normal_key := StyleBoxFlat.new()
var pressed_key := StyleBoxFlat.new()
var key_map := {}
var held := {}
var flashes := {}
var hand_keys := [0, 0]
var hand_time := Vector2.ZERO
var hand_depth := Vector2.ZERO
var hands := [REST[0], REST[1]]
var floating_keys: Array[Dictionary] = []
var smoke: Array[Dictionary] = []
var recent_presses: Array[float] = []
var elapsed := 0.0
var smoke_at := 0.0
var reduced_motion := false
var font: Font
var effects: Node2D

func setup(art: RefCounted, selected: String, label_font: Font = null) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	font = label_font if label_font != null else ThemeDB.fallback_font
	add_rows(KEY_ROWS, MAIN_X)
	add_rows(NAV_ROWS, 239.0)
	for style in [keyboard, normal_key, pressed_key]:
		style.set_corner_radius_all(3)
		style.set_border_width_all(1)
		style.border_color = INK
	keyboard.set_corner_radius_all(8)
	keyboard.set_border_width_all(2)
	keyboard.bg_color = Color("d7ab86")
	normal_key.bg_color = Color("fff1d9")
	pressed_key.bg_color = Color("f4bd78")
	var sheet := TextureRect.new()
	sheet.name = "TypingArtwork"
	sheet.texture = art.texture("s5_typing_duet")
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.size = Vector2(CANVAS)
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	rig.shader = RIG
	sheet.material = rig
	add_child(sheet)
	effects = Node2D.new()
	add_child(effects)
	effects.draw.connect(draw_effects)
	select_actor(selected)

func add_rows(rows: Array, start_x: float) -> void:
	for row in rows.size():
		var x := start_x
		for spec: String in rows[row].split(" ", false):
			var fields := spec.split(":")
			var width := UNIT * (float(fields[2]) if fields.size() == 3 else 1.0)
			if fields[0] != "-":
				var key_size := Vector2(width - 1.4, ROW_HEIGHT - 1.4)
				# The guard faces us, so both physical keyboard axes face the guard.
				var position := Vector2(CANVAS.x - x - key_size.x, MAIN_Y + (rows.size() - 1 - row) * ROW_HEIGHT)
				key_map[fields[0].hex_to_int()] = {"label": fields[1], "rect": Rect2(position, key_size)}
			x += width

func select_actor(id: String) -> void:
	actor_id = id if id in ACTORS else ACTORS[0]
	look = Vector2.ZERO
	rig.set_shader_parameter("orange", actor_id == "claude")
	reset()

func feed(events: PackedInt32Array) -> void:
	for packet in events:
		var id := packet & 511
		if not key_map.has(id):
			continue
		if packet & 512:
			held.erase(id)
			continue
		var key: Dictionary = key_map[id]
		var center: Vector2 = key.rect.get_center()
		var hand := 0 if center.x < GUARD_X else 1
		var repeated := held.has(id)
		held[id] = elapsed
		flashes[id] = elapsed + .11
		hand_keys[hand] = id
		hand_time[hand] = elapsed + .085
		if not repeated or elapsed - float(key.get("effect_at", -1.0)) >= .065:
			key.effect_at = elapsed
			spawn_feedback(center, LEGENDS.get(key.label, key.label), not repeated)
	if not events.is_empty():
		queue_redraw()

func spawn_feedback(center: Vector2, label: String, fresh: bool) -> void:
	if reduced_motion:
		return
	floating_keys.append({"text": label, "origin": center, "start": elapsed, "drift": randf_range(-20.0, 20.0)})
	if floating_keys.size() > MAX_EFFECTS:
		floating_keys.pop_front()
	if fresh:
		recent_presses.append(elapsed)
	while not recent_presses.is_empty() and elapsed - recent_presses[0] > .7:
		recent_presses.pop_front()
	if recent_presses.size() >= 8 and elapsed >= smoke_at:
		smoke_at = elapsed + .075
		smoke.append({"origin": center, "start": elapsed, "drift": randf_range(-22.0, 22.0)})
		if smoke.size() > 14:
			smoke.pop_front()

func reset() -> void:
	held.clear()
	flashes.clear()
	hand_keys = [0, 0]
	hand_time = Vector2.ZERO
	hand_depth = Vector2.ZERO
	hands = [REST[0], REST[1]]
	floating_keys.clear()
	recent_presses.clear()
	smoke.clear()
	smoke_at = 0.0
	for key: Dictionary in key_map.values():
		key.erase("effect_at")
	update_rig()
	queue_redraw()
	if effects != null:
		effects.queue_redraw()

func advance(dt: float, cursor: Vector2, reduced: bool) -> void:
	reduced_motion = reduced
	elapsed += minf(dt, .1)
	var direction := ((cursor - Vector2(GUARD_X, 135)) / 100.0).limit_length()
	look = look.lerp(direction, 1.0 - exp(-18.0 * dt))
	for hand in 2:
		var id: int = hand_keys[hand]
		var target: Vector2 = REST[hand]
		if elapsed >= hand_time[hand] and not held.has(id):
			id = latest_held_key(hand)
			hand_keys[hand] = id
		var pressing := id != 0 and (elapsed < hand_time[hand] or held.has(id))
		if pressing:
			var rect: Rect2 = key_map[id].rect
			target = rect.get_center()
		hands[hand] = hands[hand].lerp(target, 1.0 - exp(-58.0 * dt))
		hand_depth[hand] = move_toward(hand_depth[hand], float(pressing), 24.0 * dt)
	for id in flashes.keys():
		if elapsed >= flashes[id]:
			flashes.erase(id)
			queue_redraw()
	while not floating_keys.is_empty() and elapsed - floating_keys[0].start >= .64:
		floating_keys.pop_front()
	while not smoke.is_empty() and elapsed - smoke[0].start >= .75:
		smoke.pop_front()
	update_rig()
	effects.queue_redraw()

func latest_held_key(hand: int) -> int:
	var latest := -1.0
	var result := 0
	for id in held:
		var rect: Rect2 = key_map[id].rect
		var left := rect.get_center().x < GUARD_X
		if left == (hand == 0) and held[id] >= latest:
			latest = held[id]
			result = id
	return result

func update_rig() -> void:
	var cycle := fmod(elapsed, 6.7)
	var blink := smoothstep(6.54, 6.61, cycle) * (1.0 - smoothstep(6.62, 6.69, cycle))
	rig.set_shader_parameter("left_hand", hands[0])
	rig.set_shader_parameter("right_hand", hands[1])
	rig.set_shader_parameter("gaze", look)
	rig.set_shader_parameter("blink", 0.0 if reduced_motion else blink)
	rig.set_shader_parameter("tail_motion", 0.0 if reduced_motion else maxf(hand_depth.x, hand_depth.y))

func _draw() -> void:
	if font == null:
		return
	draw_style_box(keyboard, Rect2(4, 202, 280, 84))
	for id in key_map:
		var key: Dictionary = key_map[id]
		var rect: Rect2 = key.rect
		var pressed := held.has(id) or flashes.has(id)
		draw_style_box(pressed_key if pressed else normal_key, rect)
		var pixels := 7 if key.label.length() > 2 else 8
		var text_size := font.get_string_size(key.label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels)
		if text_size.x > rect.size.x - 2.0:
			pixels = maxi(5, floori(pixels * (rect.size.x - 2.0) / text_size.x))
			text_size = font.get_string_size(key.label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels)
		draw_string(font, rect.get_center() + Vector2(-text_size.x * .5, font.get_ascent(pixels) - text_size.y * .5), key.label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, INK)

func draw_effects() -> void:
	for id in flashes:
		var rect: Rect2 = key_map[id].rect
		effects.draw_line(Vector2(rect.position.x + 2, rect.end.y - 1), Vector2(rect.end.x - 2, rect.end.y - 1), Color("a75f35"), 1.0, true)
	if reduced_motion:
		return
	for puff in smoke:
		var t := clampf((elapsed - float(puff.start)) / .75, 0.0, 1.0)
		var p: Vector2 = puff.origin + Vector2(puff.drift * t, -8.0 - 47.0 * t)
		var color := Color(0.83, 0.79, 0.76, .55 * sin(PI * t))
		var radius := lerpf(3.0, 12.0, t)
		effects.draw_circle(p, radius, color, true, -1.0, true)
		effects.draw_circle(p + Vector2(radius * .78, -radius * .3), radius * .62, color, true, -1.0, true)
	for item in floating_keys:
		var t := clampf((elapsed - float(item.start)) / .64, 0.0, 1.0)
		var alpha := smoothstep(0.0, .13, t) * (1.0 - smoothstep(.48, 1.0, t))
		var p: Vector2 = item.origin + Vector2(item.drift * t * t, -11.0 - 55.0 * ease(t, .7))
		var label: String = item.text
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		p.x = clampf(p.x - width * .5, 7.0, CANVAS.x - width - 7.0)
		effects.draw_string_outline(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(.24, .14, .10, alpha))
		effects.draw_string(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, .94, .77, alpha))
