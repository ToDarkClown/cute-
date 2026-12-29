extends RefCounted

const Space = preload("res://scripts/garden_guard/s6_desktop_space.gd")
const Profiles = preload("res://scripts/garden_guard/s5_pet_profiles.gd")
const Toy = preload("res://scripts/garden_guard/s5_companion_toy.gd")
const ART_SCALE := 1.30 # 136.5-unit sofa, relative to a ~90-unit companion
const CLICK_RADIUS := 4.0 # logical screen pixels, independent of art and pet size
const ART := {
	"cushion": ["s5_pet_cushion", Vector2i(105, 49)],
	"plant": ["s5_pet_plant", Vector2i(39, 49)],
	"music_box": ["s5_pet_music_box", Vector2i(44, 51)],
	"bowl": ["food_bowl", Vector2i(43, 34)],
	"bell_ball": ["", Vector2i(36, 36)],
	"bed": ["rest_mat", Vector2i(82, 45)],
	"basket": ["s5_basket_ok", Vector2i(51, 47)],
	"tea": ["s5_meal_garden_plate", Vector2i(53, 43)],
	"chair": ["rest_mat", Vector2i(62, 43)],
}
const USE := {
	"cushion": {"duration": Vector2(65, 165), "cooldown": 110.0},
	"bowl": {"duration": Vector2(5, 7), "cooldown": 105.0},
	"plant": {"duration": Vector2(4, 6), "cooldown": 60.0},
	"bell_ball": {"duration": Vector2(3, 5), "cooldown": 70.0},
	"music_box": {"duration": Vector2(4, 6), "cooldown": 95.0},
}

class Piece extends Control:
	var texture: Texture2D
	var snack: Texture2D
	var ball: Control
	var effect := 0.0
	var flash_left := 0.0
	var filled := false
	var id: String
	var outline := PackedVector2Array()

	func _draw() -> void:
		if texture != null:
			var tilt := sin(effect * 8.0) * minf(effect, .8) * .06 if id in ["plant", "music_box"] else 0.0
			if id == "plant" and not is_zero_approx(tilt):
				var split := .56
				var source := texture.get_size()
				var pivot := Vector2(size.x * .5, size.y * split)
				draw_set_transform(pivot, tilt)
				draw_texture_rect_region(texture, Rect2(-pivot, size * Vector2(1.0, split + .02)), Rect2(Vector2.ZERO, source * Vector2(1.0, split + .02)))
				draw_set_transform(Vector2.ZERO)
				draw_texture_rect_region(texture, Rect2(Vector2(0, pivot.y), size * Vector2(1.0, 1.0 - split)),
						Rect2(Vector2(0, source.y * split), source * Vector2(1.0, 1.0 - split)))
			else:
				var pivot := size * Vector2(.5, .9)
				draw_set_transform(pivot, tilt)
				draw_texture_rect(texture, Rect2(-pivot, size), false)
				draw_set_transform(Vector2.ZERO)
		if filled and snack != null:
			var extent := size * .35
			draw_texture_rect(snack, Rect2(size * Vector2(.5, .44) - extent * .5, extent), false)

var app: Node
var windows := {}
var cooldowns := {}
var grabbed := ""
var drag_start := Vector2i.ZERO
var mouse_start := Vector2i.ZERO
var pointer_scale := 1.0
var drag_limit := CLICK_RADIUS
var drag_peak := 0.0
var rolled := ""
var roll_at := Vector2.ZERO
var roll_speed := 0.0
var area := Rect2i()
var factor := 1.0
var layout_revision := 0
var clock := 0.0
var bowl_refill_at := 0.0
var outline_cache := {}

func _init(controller: Node) -> void:
	app = controller

func life() -> Dictionary:
	return app.model.state.camp.pet_life

func placements() -> Dictionary:
	return life().get("desktop_furniture", {})

func install(origin: Vector2i, legacy_factor: float) -> void:
	if life().has("desktop_furniture"):
		return
	life().desktop_furniture = {}
	var id: String = life().placed
	if id in ART and id in life().furniture:
		var extent := Vector2i(Vector2(ART[id][1]) * legacy_factor)
		var at := Space.migration_point(life().furniture_x, origin, legacy_factor, extent)
		life().desktop_furniture[id] = {"position": Space.write_point(at), "placed": true}
	if life().toy == "bell_ball" and "bell_ball" in app.model.state.camp.companion_affection.toys:
		var extent := Vector2i(Vector2(ART.bell_ball[1]) * legacy_factor)
		var at := Space.migration_point(life().toy_x, origin, legacy_factor, extent)
		app.model.camp_goals.place_owned_ball()
		life().desktop_furniture.bell_ball = {"position": Space.write_point(at), "placed": true}
		life().toy = ""
		if is_instance_valid(app.desktop_view.pet_life):
			app.desktop_view.pet_life.remove_prop(false)
	life().placed = ""
	app.request_save()

func placed(id: String) -> bool:
	return bool(placements().get(id, {}).get("placed", false))

func place(id: String) -> void:
	if id not in ART or id not in life().furniture:
		return
	var record: Dictionary = placements().get(id, {})
	record.placed = true
	layout_revision += 1
	placements()[id] = record
	sync(true)
	app.request_save()

func store_piece(id: String) -> void:
	if not placed(id):
		return
	cancel_target(id)
	placements()[id].placed = false
	layout_revision += 1
	remove_window(id)
	app.request_save()

func cancel_target(id: String) -> void:
	var pet: Node2D = app.desktop_view.pet_life
	if is_instance_valid(pet) and pet.interaction_id == id:
		pet.interrupt()
	if is_instance_valid(pet) and id == "music_box":
		pet.stop_furniture_music()
	if rolled == id:
		rolled = ""

func _set_display_dpi(dpi: int, pet_zoom: float = 1.0) -> void:
	# Pointer deltas need OS DPI conversion. Art already shares the pet window's
	# logical-to-screen transform; multiplying by OS DPI again dwarfs the pet.
	pointer_scale = float(dpi) / 96.0 if dpi > 0 else 1.0
	factor = ART_SCALE * pet_zoom

func sync(active: bool) -> void:
	if not active:
		cancel_drag()
		rolled = ""
		for id in windows.keys():
			remove_window(id)
		return
	var origin: Vector2i = app.companion_window.position
	var next_area := Space.work_area(Vector2i(app.pet_home()))
	if next_area != area:
		area = next_area
		layout_revision += 1
	var screen := Space.screen_for(Vector2i(app.pet_home()))
	var previous_factor := factor
	_set_display_dpi(DisplayServer.screen_get_dpi(screen), app.desktop_view.window_factor())
	if not is_equal_approx(previous_factor, factor):
		cancel_drag()
		rolled = ""
	install(origin, app.desktop_view.window_factor())
	var furniture_raised := false
	for id: String in windows.keys():
		if not placed(id):
			remove_window(id)
	for id: String in life().furniture:
		if not placed(id) or id not in ART:
			continue
		if id not in windows:
			make_window(id)
		var window: Window = windows[id]
		var extent := Vector2i(Vector2(ART[id][1]) * factor)
		if area.has_area():
			extent = extent.min(area.size)
		if window.size != extent:
			layout_revision += 1
			# Keep the bottom centre fixed. Subtract integer anchor positions
			# separately so repeated odd/even size changes cannot drift.
			var saved: Dictionary = placements()[id]
			var point := Space.read_point(saved.get("position"), window.position)
			point += Vector2i(window.size.x >> 1, window.size.y) - Vector2i(extent.x >> 1, extent.y)
			saved.position = Space.write_point(constrained(point, extent))
			app.request_save()
			window.size = extent
			set_region(window)
			redraw_window(window)
		var new_topmost: bool = app.model.state.settings.topmost
		if window.always_on_top != new_topmost:
			window.always_on_top = new_topmost
			if OS.get_name() == "Windows" and window.visible:
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true, window.get_window_id())
				redraw_window(window)
		if id != grabbed and id != rolled:
			var record: Dictionary = placements()[id]
			var missing := Vector2i(2147483647, 2147483647)
			var at := Space.read_point(record.get("position"), missing)
			if at == missing:
				at = fallback_position(id, origin, extent)
			at = constrained(at, extent)
			if window.position != at:
				window.position = at
				layout_revision += 1
			if record.get("position") != Space.write_point(at):
				record.position = Space.write_point(at)
				app.request_save()
		if not window.visible:
			window.show()
			if OS.get_name() == "Windows" and DisplayServer.get_name() != "headless":
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED, window.get_window_id())
			redraw_window(window)
			furniture_raised = true
	if furniture_raised and app.boss_key.ready and not app.companion_menu.visible:
		app.boss_key.window_command("raise", app.companion_window)

func fallback_position(id: String, origin: Vector2i, extent: Vector2i) -> Vector2i:
	var pet := Rect2i(origin, app.companion_window.size)
	var foot: Vector2 = app.desktop_foot()
	var ground_y := roundi(foot.y - extent.y * .9)
	var fallback := constrained(Vector2i(pet.end.x + 12, ground_y), extent)
	for row in 4:
		var y := ground_y - row * (extent.y + 12)
		for x in [pet.end.x + 12, pet.position.x - extent.x - 12]:
			var point := constrained(Vector2i(x, y), extent)
			var box := Rect2i(point, extent).grow(4)
			var overlaps := box.intersects(pet)
			for other: String in windows:
				if other != id and box.intersects(Rect2i(bounds(other))):
					overlaps = true
			if not overlaps:
				return point
	return fallback

func make_window(id: String) -> void:
	var window := Window.new()
	window.name = "DeskFurniture_" + id
	window.visible = false
	window.force_native = true
	window.borderless = true
	window.unresizable = true
	window.unfocusable = true
	window.transparent = true
	window.transparent_bg = true
	window.always_on_top = app.model.state.settings.topmost
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_size = ART[id][1]
	window.size = Vector2i(Vector2(ART[id][1]) * factor)
	app.add_child(window)
	var piece := Piece.new()
	piece.id = id
	piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piece.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.add_child(piece)
	if id == "bell_ball":
		piece.ball = Toy.new()
		piece.ball.kind = id
		piece.ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.ball.size = Vector2(ART[id][1])
		piece.add_child(piece.ball)
		for index in 16:
			piece.outline.append(Vector2(.5, .5) + Vector2.from_angle(index * TAU / 16.0) * .37)
	else:
		var alias: String = ART[id][0]
		piece.texture = app.art.texture(alias)
		if not outline_cache.has(alias):
			outline_cache[alias] = texture_outline(piece.texture, id in ["plant", "music_box"])
		piece.outline = outline_cache[alias]
	if id == "bowl":
		piece.snack = app.art.texture("crop_daikon")
		piece.filled = true
	windows[id] = window
	set_region(window)
	window.window_input.connect(input.bind(id))
	window.visibility_changed.connect(_piece_visibility_changed.bind(id))
	window.focus_exited.connect(_cancel_if_grabbed.bind(id))
	window.close_requested.connect(store_piece.bind(id))

func set_region(window: Window) -> void:
	# The clipped region includes the art's antialiasing and its own shadow.
	var extent := Vector2(window.size)
	var piece: Piece = window.get_child(0)
	if piece.outline.size() >= 3:
		var polygon := PackedVector2Array()
		for point in piece.outline:
			polygon.append(point * extent)
		window.mouse_passthrough_polygon = polygon
		return
	var bevel := minf(extent.x, extent.y) * .13
	window.mouse_passthrough_polygon = PackedVector2Array([
		Vector2(bevel, 0), Vector2(extent.x - bevel, 0), Vector2(extent.x, bevel),
		Vector2(extent.x, extent.y - bevel), Vector2(extent.x - bevel, extent.y),
		Vector2(bevel, extent.y), Vector2(0, extent.y - bevel), Vector2(0, bevel),
	])

func redraw_window(window: Window) -> void:
	# Moving a window repositions the composed surface. Only changed art needs
	# another render and swap, which would otherwise serialize per native view.
	RenderingServer.viewport_set_update_mode(window.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ONCE)

func texture_outline(texture: Texture2D, sway: bool) -> PackedVector2Array:
	if texture == null:
		return PackedVector2Array()
	var image := texture.get_image()
	if image == null or image.is_empty():
		return PackedVector2Array()
	var size := image.get_size()
	var mask := BitMap.new()
	mask.create_from_image_alpha(image, .025)
	var points := PackedVector2Array()
	var margin := Vector2(.055, .016) if sway else Vector2(.014, .014)
	for contour in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO, size), 2.0):
		for point in contour:
			var normalized := point / Vector2(size)
			for sign_x in [-1, 1]:
				for sign_y in [-1, 1]:
					points.append((normalized + margin * Vector2(sign_x, sign_y)).clamp(Vector2.ZERO, Vector2.ONE))
	return Geometry2D.convex_hull(points) if points.size() > 2 else points

func remove_window(id: String) -> void:
	if id in windows:
		if grabbed == id:
			cancel_drag()
		if rolled == id:
			rolled = ""
		var window: Window = windows[id]
		windows.erase(id)
		window.hide()
		window.queue_free()

func constrained(at: Vector2i, extent: Vector2i) -> Vector2i:
	return Space.clamp_window(at, extent, area) if area.has_area() else at

func _cancel_if_grabbed(id: String) -> void:
	if grabbed == id:
		cancel_drag()

func _piece_visibility_changed(id: String) -> void:
	if id in windows and not windows[id].visible:
		_cancel_if_grabbed(id)

func input(event: InputEvent, id: String) -> void:
	if id not in windows or not windows[id].visible:
		return
	if event is InputEventMouseButton:
		if is_instance_valid(app.desktop_view.pet_life):
			app.desktop_view.pet_life.note_desk_action(windows[id], event)
		if event.canceled:
			_cancel_if_grabbed(id)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not grabbed.is_empty():
				cancel_drag()
			else:
				store_piece.call_deferred(id)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and grabbed.is_empty() and not app.modal_open:
				grabbed = id
				drag_start = windows[id].position
				mouse_start = DisplayServer.mouse_get_position()
				# Re-evaluate DPI only on the next gesture.
				drag_limit = CLICK_RADIUS * pointer_scale
				drag_peak = 0.0
			elif not event.pressed and grabbed == id:
				if app.modal_open:
					cancel_drag()
					return
				drag_to(DisplayServer.mouse_get_position())
				finish_drag()
	elif event is InputEventMouseMotion and grabbed == id:
		drag_to(DisplayServer.mouse_get_position())

func drag_to(mouse: Vector2i) -> void:
	if grabbed.is_empty():
		return
	var delta := mouse - mouse_start
	var was_click := drag_peak <= drag_limit
	drag_peak = maxf(drag_peak, Vector2(delta).length())
	if drag_peak <= drag_limit:
		return
	if was_click:
		cancel_target(grabbed)
	var window: Window = windows[grabbed]
	var at := constrained(drag_start + delta, window.size)
	if window.position != at:
		window.position = at

func finish_drag() -> void:
	if grabbed.is_empty():
		return
	var id := grabbed
	var at: Vector2i = windows[id].position
	var dragged := drag_peak > drag_limit
	var changed := at != drag_start
	_reset_gesture()
	# Crossing once consumes the gesture even if it returns to the origin
	# or the whole displacement was clamped at a work area boundary.
	if dragged:
		if changed:
			placements()[id].position = Space.write_point(at)
			layout_revision += 1
			app.request_save()
	elif id == "bell_ball":
		# A real click owns this roll, including during approach or windup.
		cancel_target(id)
		if app.model.state.settings.reduced_motion:
			app.notify("已开启减少动作，铃球暂停滚动")
		else:
			push_ball(1.0 if bounds(id).get_center().x < area.get_center().x else -1.0)
	elif USE.has(id) or is_legacy_bed(id):
		var pet: Node2D = app.desktop_view.pet_life
		if is_instance_valid(pet):
			pet.begin_desk_visit(id, true)
			if id == "music_box":
				pet.toggle_desk_music()

func _reset_gesture() -> void:
	grabbed = ""
	drag_start = Vector2i.ZERO
	mouse_start = Vector2i.ZERO
	drag_peak = 0.0
	drag_limit = CLICK_RADIUS

func cancel_drag() -> void:
	if grabbed in windows and windows[grabbed].position != drag_start:
		windows[grabbed].position = drag_start
	_reset_gesture()

func bounds(id: String) -> Rect2:
	if id not in windows:
		return Rect2()
	var window: Window = windows[id]
	return Rect2(Vector2(window.position), Vector2(window.size))

func is_legacy_bed(id: String) -> bool:
	# USE also exposes the current furniture catalog. A retired bed may only
	# be clicked by an existing owner, never sold or picked autonomously.
	return id == "bed" and id in life().furniture and placed(id)

func available(id: String, manual: bool) -> bool:
	if id not in windows or id == grabbed or id == rolled:
		return false
	if manual and is_legacy_bed(id):
		return true
	return id in USE and (manual or clock >= float(cooldowns.get(id, 0.0)))

func finish_use(id: String) -> void:
	if id in USE:
		cooldowns[id] = clock + USE[id].cooldown
	if id == "bowl":
		bowl_refill_at = clock + 14.0

func acknowledge(id: String) -> void:
	if id in windows:
		var piece: Piece = windows[id].get_child(0)
		piece.flash_left = .24
		piece.self_modulate = Color(1.32, 1.23, 1.10)
		redraw_window(windows[id])

func animate(id: String, seconds: float, filled: bool = true) -> void:
	if id in windows:
		var piece: Piece = windows[id].get_child(0)
		piece.effect = seconds
		piece.filled = filled
		piece.queue_redraw()
		redraw_window(windows[id])

func push_ball(direction: float) -> void:
	if "bell_ball" in windows and area.has_area() and not app.model.state.settings.reduced_motion:
		rolled = "bell_ball"
		roll_at = Vector2(windows[rolled].position)
		roll_speed = direction * 85.0 * factor

func advance(dt: float) -> void:
	clock += dt
	if bowl_refill_at > 0.0 and clock >= bowl_refill_at:
		bowl_refill_at = 0.0
		animate("bowl", 0.0, true)
	# Polling can detect a lost capture, but it is not a confirmed release.
	if not grabbed.is_empty() and (app.modal_open or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		cancel_drag()
	if not rolled.is_empty():
		var window: Window = windows[rolled]
		if app.model.state.settings.reduced_motion:
			roll_speed = 0.0
		roll_at.x += roll_speed * dt
		var next := constrained(Vector2i(roll_at.round()), window.size)
		var piece: Piece = window.get_child(0)
		piece.ball.angle += (next.x - window.position.x) / (12.0 * factor)
		piece.ball.queue_redraw()
		redraw_window(window)
		window.position = next
		roll_speed = move_toward(roll_speed, 0, dt * 100.0 * factor)
		if is_zero_approx(roll_speed) or next.x != roundi(roll_at.x):
			if placements()[rolled].position != Space.write_point(next):
				placements()[rolled].position = Space.write_point(next)
				app.request_save()
			layout_revision += 1
			rolled = ""
	for window: Window in windows.values():
		var piece: Piece = window.get_child(0)
		if piece.flash_left > 0.0:
			piece.flash_left = maxf(0.0, piece.flash_left - dt)
			if piece.flash_left == 0.0:
				piece.self_modulate = Color.WHITE
				redraw_window(window)
		if piece.effect > 0.0:
			piece.effect = maxf(0.0, piece.effect - dt)
			if not app.model.state.settings.reduced_motion or piece.effect == 0.0:
				piece.queue_redraw()
				redraw_window(window)
