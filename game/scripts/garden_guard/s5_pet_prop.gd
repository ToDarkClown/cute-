extends Control

const Art = preload("res://scripts/garden_guard/s5_companion_toy.gd")
const EXTENT := Vector2(42, 42)
const ROLLING := ["bell_ball", "yarn"]
var pet: Node2D
var id: String
var fixed := false
var art: Control
var left := 8.0
var right := 226.0
var floor_y := 169.0
var ground := Vector2(.5, .86)
var spec := {}
var moved := false
var front: TextureRect
var music_note := 0.0
var grabbed := false
var grab_offset := Vector2.ZERO
var last_sample := Vector2.ZERO
var last_stamp := 0
var velocity := Vector2.ZERO
var spin := 0.0
var bubbles: Array[Vector3] = []
var reduced := false
var hint: PanelContainer
var hover_delay: Timer

func setup(runtime: Node2D, prop_id: String, x: float, furniture: bool = false) -> void:
	pet = runtime
	id = prop_id
	fixed = furniture
	floor_y = pet.anchor.y
	if fixed:
		spec = pet.Profiles.FURNITURE_ART[id]
		size = spec.size
		if id == "cushion":
			size *= float(pet.visual.pad_width) / size.x
			left = maxf(left, pet.anchor.x - 43.0 - size.x * .5)
			right = minf(right, pet.anchor.x + 56.0 + size.x * .5)
		ground = spec.ground
		z_index = -3
		add_texture(spec.get("back", spec.texture))
		if spec.has("front"):
			front = add_texture(spec.front)
			front.z_as_relative = false
			front.z_index = 2
	else:
		size = EXTENT * float(pet.visual.toy_scale)
		z_index = 3
		if id == "leaf":
			add_texture("crop_leafy")
		elif id == "music_box":
			var box := add_texture("s5_pet_music_box")
			box.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		else:
			art = Art.new()
			art.kind = id
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(art)
			art.size = size
	position = Vector2(clampf(x - size.x * ground.x, left, right - size.x), ground_top())
	mouse_filter = Control.MOUSE_FILTER_STOP
	if DisplayServer.get_name() != "headless":
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	setup_hint()

func add_texture(alias: String) -> TextureRect:
	var layer := TextureRect.new()
	layer.texture = pet.app.art.texture(alias)
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.size = size
	add_child(layer)
	return layer

func ground_top() -> float:
	return floor_y - size.y * ground.y

func contact_point(from_left: bool) -> Vector2:
	var local: Vector2 = spec.contact
	if id != "cushion":
		var side := -1.0 if from_left else 1.0
		var reach: float = (spec.ground.x - local.x) * size.x
		reach = maxf(reach, float(pet.visual.clearance) + size.x * .43)
		return Vector2(center().x + side * reach, floor_y)
	var zone: Rect2 = spec.zone
	return position + local.clamp(zone.position, zone.end) * size

func show_note() -> void:
	music_note = .8
	queue_redraw()

func setup_hint() -> void:
	hint = PanelContainer.new()
	hint.name = "PropHint"
	hint.z_index = 30
	hint.z_as_relative = false
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color("fff4dc")
	background.border_color = Color("ad8660")
	background.set_border_width_all(1)
	background.set_corner_radius_all(7)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		background.set_content_margin(side, 8 if side in [SIDE_LEFT, SIDE_RIGHT] else 5)
	hint.add_theme_stylebox_override("panel", background)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", pet.app.ui_theme.default_font)
	label.add_theme_font_size_override("font_size", 18 if pet.app.model.state.settings.large_text else 14)
	label.add_theme_color_override("font_color", Color("493126"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if fixed:
		label.text = "拖动摆放　右键收起\n单击开关音乐" if id == "music_box" else "拖动摆放　右键收起\n单击招呼伙伴"
	elif id in ["leaf", "feather"]:
		label.text = "拖动逗伙伴　右键收起"
	else:
		label.text = "单击或拖动　右键收起"
	hint.add_child(label)
	add_child(hint)
	hint.hide()
	hover_delay = Timer.new()
	hover_delay.one_shot = true
	hover_delay.wait_time = .45
	add_child(hover_delay)
	hover_delay.timeout.connect(show_hint)
	mouse_entered.connect(hover_delay.start)
	mouse_exited.connect(hide_hint)

func show_hint() -> void:
	if grabbed or not is_visible_in_tree() or pet.app.modal_open:
		return
	place_hint()
	hint.show()
	pet.app.update_passthrough()

func place_hint() -> void:
	var margin := Vector2(6, 6)
	hint.size = hint.get_combined_minimum_size()
	var origin := position + Vector2((size.x - hint.size.x) * .5, -hint.size.y - 6)
	hint.position = origin.clamp(margin, Vector2(pet.CANVAS) - margin - hint.size) - position

func hide_hint() -> void:
	hover_delay.stop()
	if hint.visible:
		hint.hide()
		pet.app.update_passthrough()

func hint_bounds() -> Rect2:
	if hint.visible:
		return Rect2(position + hint.position, hint.size)
	return Rect2()

func center() -> Vector2:
	return position + size * .5

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed:
			hide_hint()
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			pet.remove_prop(fixed)
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				pet.interrupt()
				grabbed = true
				moved = false
				grab_offset = event.position
				last_sample = position + event.position
				last_stamp = Time.get_ticks_msec()
				velocity = Vector2.ZERO
			elif grabbed:
				release()
			accept_event()
	elif event is InputEventMouseMotion and grabbed:
		drag_to(position + event.position)
		accept_event()

func drag_to(cursor: Vector2) -> void:
	if cursor.distance_to(position + grab_offset) >= 3.0:
		moved = true
	var now := Time.get_ticks_msec()
	var sample := (cursor - last_sample) / maxf(.012, float(now - last_stamp) / 1000)
	if cursor.distance_squared_to(last_sample) > 1.0:
		velocity = velocity.lerp(sample.limit_length(320.0), .65)
		last_sample = cursor
		last_stamp = now
	position.x = clampf(cursor.x - grab_offset.x, left, right - size.x)
	if not fixed:
		position.y = clampf(cursor.y - grab_offset.y, ground_top() - 8.0, ground_top())
	if id == "pinwheel":
		spin = maxf(spin, minf(sample.length() * .065, 19.0))
	if id == "feather" or id == "leaf":
		pet.track_feather()

func release() -> void:
	grabbed = false
	if Time.get_ticks_msec() - last_stamp > 140:
		velocity = Vector2.ZERO
	if fixed:
		pet.remember_prop(true)
		if not moved and id == "music_box":
			pet.toggle_furniture_music()
		elif not moved:
			pet.begin_furniture(true)
		return
	activate()
	pet.begin_toy()

func activate() -> void:
	match id:
		"bell_ball", "yarn":
			if velocity.length() < 8.0:
				velocity = Vector2(-72 if center().x < pet.foot().x else 72, -42 if id == "bell_ball" else -21)
		"pinwheel": spin = maxf(9.0, spin)
		"bubbles":
			bubbles.clear()
			for i in 4:
				bubbles.append(Vector3(5 + i * 7, 15 - i * 4, .8 + i * .29))
		"music_box": pet.toggle_toy_melody()

func advance(dt: float, less_motion: bool) -> void:
	reduced = less_motion
	if id in ROLLING and not grabbed:
		var landed := position.y >= ground_top()
		if not landed or absf(velocity.y) > .01:
			velocity.y += 265.0 * dt
		position += velocity * dt
		var edge := clampf(position.x, left, right - size.x)
		if edge != position.x:
			position.x = edge
			velocity.x *= -.63
		if position.y >= ground_top():
			position.y = ground_top()
			velocity.y = -velocity.y * (.55 if id == "bell_ball" else .27) if velocity.y > 24.0 else 0.0
			velocity.x = move_toward(velocity.x, 0.0, dt * (54.0 if id == "bell_ball" else 90.0))
		position.y = maxf(ground_top() - 8.0, position.y)
		if not reduced and absf(velocity.x) > .01:
			art.angle += velocity.x * dt / 14
			art.queue_redraw()
	elif id == "pinwheel" and spin > .01:
		if not reduced:
			art.angle += spin * dt
			art.queue_redraw()
		spin = move_toward(spin, 0.0, 12.0 * dt)
	if hint.visible:
		place_hint()
	if music_note > 0.0:
		music_note = maxf(0.0, music_note - dt)
		queue_redraw()
	if not bubbles.is_empty():
		for i in range(bubbles.size() - 1, -1, -1):
			var bubble := bubbles[i]
			bubble.z -= dt
			if bubble.z <= 0:
				bubbles.remove_at(i)
			else:
				bubble.y -= dt * 16.0
				bubble.x += dt * (i - 1) * 3.0
				bubbles[i] = bubble
		queue_redraw()

func pop_nearest() -> bool:
	if bubbles.is_empty():
		return false
	bubbles.pop_front()
	queue_redraw()
	return true

func _draw() -> void:
	if music_note > 0.0 and fixed and id == "music_box":
		var origin := Vector2(size.x * .78, -2 if reduced else -2 - (1.0 - music_note) * 6.0)
		draw_string(pet.app.ui_theme.default_font, origin, "♪", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(.58, .37, .25, .72 * minf(1.0, music_note * 3.0)))
	for bubble in bubbles:
		var alpha := minf(.8, bubble.z * 2.0)
		var at := Vector2(bubble.x, 10.0 if reduced else bubble.y)
		draw_circle(at, 5.5, Color(.72, .87, .84, .31 * alpha), true, -1, true)
		draw_arc(at, 5.5, 0, TAU, 20, Color(.64, .79, .78, alpha), 1.15, true)
		draw_circle(at - Vector2(1.6, 2), 1.0, Color(1, 1, .96, alpha), true, -1, true)
