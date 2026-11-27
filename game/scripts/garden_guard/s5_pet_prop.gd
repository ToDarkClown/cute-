extends Control

const Art = preload("res://scripts/garden_guard/s5_companion_toy.gd")
const EXTENT := Vector2(42, 42)
const ROLLING := ["bell_ball", "yarn"]
enum FurnitureState { PLACED, OCCUPIED, DRAGGING, SETTLING, STORED }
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
var back: TextureRect
var front: TextureRect
var furniture_state := FurnitureState.STORED
var drag_origin := Vector2.ZERO
var press_at := Vector2.ZERO
var bounce_left := 0.0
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
var hint_lift := 0.0

func setup(runtime: Node2D, prop_id: String, x: float, furniture: bool = false) -> void:
	pet = runtime
	id = prop_id
	fixed = furniture
	floor_y = pet.anchor.y
	if fixed:
		spec = pet.Profiles.FURNITURE_ART[id]
		size = spec.size
		if id == "cushion":
			size *= (float(pet.fit.footprint) + float(pet.fit.pad_margin)) / size.x
		ground = spec.ground
		furniture_state = FurnitureState.PLACED
		back = add_texture(spec.get("back", spec.texture))
		back.name = "BackLayer"
		back.pivot_offset = size * ground
		if spec.has("front"):
			front = add_texture(spec.front)
			front.name = "FrontLayer"
			front.z_index = 2
			front.pivot_offset = back.pivot_offset
	else:
		size = EXTENT * float(pet.visual.toy_scale)
		if id in ["leaf", "feather"]:
			size *= .76
			z_index = -1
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

func ground_anchor() -> Vector2:
	return position + size * ground

func shadow_anchor() -> Vector2:
	# The approved artwork already includes a ground shadow at this anchor.
	return ground_anchor()

func authored_area(key: String) -> Rect2:
	var area: Rect2 = spec[key]
	return Rect2(position + area.position * size, area.size * size)

func occupancy_area() -> Rect2:
	return authored_area("occupancy")

func interaction_area() -> Rect2:
	return authored_area("hit") if fixed else get_rect()

func _has_point(at: Vector2) -> bool:
	return interaction_area().has_point(at + position)

func entry_anchor(from_left: bool, radius: float) -> Vector2:
	var area := occupancy_area()
	var edge := area.position.x - radius if from_left else area.end.x + radius
	return Vector2(edge, floor_y)

func seat_anchor() -> Vector2:
	return position + Vector2(spec.seat) * size + Vector2(pet.fit.seat) + Vector2(pet.fit.rest) - Vector2(0, pet.fit.lip)

func land_on_cushion() -> void:
	if not pet.app.model.state.settings.reduced_motion:
		bounce_left = .32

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
	background.bg_color = Color("fff7e6")
	background.border_color = Color("c4a47e")
	background.set_border_width_all(1)
	background.set_corner_radius_all(8)
	background.content_margin_left = 8
	background.content_margin_right = 8
	background.content_margin_top = 4
	background.content_margin_bottom = 4
	hint.add_theme_stylebox_override("panel", background)
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 0)
	hint.add_child(rows)
	var prop_name := "叶片" if id == "leaf" else ""
	var action := "单击或拖动"
	var click_action := ""
	if fixed:
		prop_name = pet.Profiles.FURNITURE[id].name
		click_action = "单击开关" if id == "music_box" else "单击招呼"
		action = "拖动摆放"
	elif id != "leaf":
		prop_name = pet.app.model.camp_goals.TOYS[id].name
	if not fixed and id == "music_box":
		click_action = "单击开关"
		action = ""
	elif id in ["leaf", "feather"]:
		action = "拖动逗伙伴"
	var extra := 1 if pet.app.model.state.settings.large_text else 0
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("separation", 6)
	rows.add_child(heading)
	add_hint_line(heading, prop_name, 12 + extra, Color("503621"))
	if not click_action.is_empty():
		add_hint_line(heading, click_action, 10 + extra, Color("705941"))
	add_hint_line(rows, action + " · 右键收起" if not action.is_empty() else "右键收起", 11 + extra, Color("705941"))
	add_child(hint)
	hint.hide()
	hover_delay = Timer.new()
	hover_delay.one_shot = true
	hover_delay.wait_time = .45
	add_child(hover_delay)
	hover_delay.timeout.connect(show_hint)
	mouse_entered.connect(hover_delay.start)
	mouse_exited.connect(hide_hint)

func add_hint_line(parent: Container, message: String, font_size: int, ink: Color) -> void:
	var label := Label.new()
	label.text = message
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", pet.app.ui_theme.default_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)

func show_hint() -> void:
	if grabbed or pet.furniture_captured() or not is_visible_in_tree() or pet.app.modal_open:
		return
	place_hint(true)
	hint.show()
	pet.app.update_passthrough()

func place_hint(avoid_face: bool = false) -> void:
	var margin := Vector2(6, 6)
	hint.size = hint.get_combined_minimum_size()
	var origin := position + Vector2((size.x - hint.size.x) * .5, -hint.size.y - 6)
	var limit := Vector2(pet.CANVAS) - margin - hint.size
	origin = origin.clamp(margin, limit)
	if avoid_face:
		hint_lift = 0.0
		var body: Vector2 = pet.fit.body
		var head := Rect2(pet.foot() - Vector2(body.x * .5, body.y), Vector2(body.x, body.y * .55))
		var above := head.position.y - hint.size.y - 5.0
		if above >= margin.y and Rect2(origin, hint.size).intersects(head):
			hint_lift = origin.y - above
	origin.y = maxf(margin.y, origin.y - hint_lift)
	hint.position = origin - position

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
	if fixed:
		furniture_input(event)
		return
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

func furniture_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not grabbed:
			pet.remove_prop(true)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and not grabbed and not pet.app.modal_open:
				grabbed = true
				moved = false
				grab_offset = event.position
				press_at = position + event.position
				drag_origin = position
				pet.hide_prop_hints()
				pet.app.flush_passthrough()
			elif not event.pressed and grabbed:
				move_furniture(position + event.position)
				finish_furniture_gesture(false)
			accept_event()
	elif event is InputEventMouseMotion and grabbed:
		move_furniture(position + event.position)
		accept_event()

func move_furniture(cursor: Vector2) -> void:
	if not moved:
		if cursor.distance_to(press_at) < 3.0:
			return
		pet.interrupt_furniture_for_drag()
		furniture_state = FurnitureState.DRAGGING
		moved = true
	position.x = clampf(cursor.x - grab_offset.x, left, right - size.x)

func finish_furniture_gesture(cancelled: bool) -> void:
	if not grabbed:
		return
	grabbed = false
	if moved:
		furniture_state = FurnitureState.SETTLING
		if cancelled:
			position = drag_origin
		position.x = clampf(position.x, left, right - size.x)
		position.y = ground_top()
		pet.settle_furniture()
		furniture_state = FurnitureState.PLACED
	elif not cancelled:
		if id == "music_box":
			pet.toggle_furniture_music()
		else:
			pet.begin_furniture(true)
	pet.app.update_passthrough()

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
	if bounce_left > 0.0:
		bounce_left = maxf(0.0, bounce_left - dt)
		var squash := 1.0 if reduced else 1.0 - .03 * sin(PI * bounce_left / .32)
		back.scale.y = squash
		front.scale.y = squash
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
		if pet.app.modal_open or pet.app.minimized_to_tray:
			hide_hint()
		else:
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
