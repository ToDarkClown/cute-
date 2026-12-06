extends Node2D

const Anchor = preload("res://scripts/garden_guard/s5_scene_anchor.gd")
const CART_ART := "res://assets/garden_guard/s7_2b/escort_cart.png"
const CART_SIZE := Vector2(92.0, 65.0)
const ENTRY_SECONDS := .8
const APPROACH_LENGTH := 70.0
const WHEEL_SHADER := preload("res://scripts/garden_guard/s7_2_escort_wheel.gdshader")
const INK := Color("533d2a")

var app: Node
var sprite := Sprite2D.new()
var wheel := ShaderMaterial.new()
var font: Font
var portrait: Texture2D
var costume := ""
var costume_damaged := false
var snapshot: Dictionary = {}
var display_distance := 0.0
var observed_hp := -1
var observed_stage := -1
var hit_time := 0.0
var dock_time := 0.0
var show_transfer := false
var unloading := false
var heading := 1.0
var maximum := 6
var hit_size := 0
var low := false
var delivered := false
var stopped := false
var entry_elapsed := 0.0
var door := Vector2.ZERO
var doorstep := Vector2.ZERO
var redraw_state: Array = []

func setup(controller: Node, granary: Vector2) -> void:
	app = controller
	# Coordinates on the existing granary plate: the open path in front of the
	# threshold and the lower edge of the door, clear of the roof and side wall.
	door = granary + Vector2(29, -32)
	doorstep = door + Vector2(-9, 46)
	font = app.ui_theme.default_font
	portrait = load(CART_ART) if ResourceLoader.exists(CART_ART) else null
	wheel.shader = WHEEL_SHADER
	sprite.centered = false
	add_child(sprite)
	update_cart(0.0, false)

func update_cart(delta: float, animate: bool) -> void:
	var model: RefCounted = app.model
	var b: Dictionary = model.state.battle
	var goal: Dictionary = b.get("goal", {})
	if goal.get("kind", "") != "escort":
		hide()
		return
	var cart: Dictionary = goal.cart
	var escort: Dictionary = b.get("mechanics", {}).get("escort", {})
	var lane: int = model.escort_lane()
	var road_length: float = model.path_length(lane)
	maximum = int(cart.get("max_hp", 6))
	var route_distance: float = cart.distance
	if not cart.spawned and escort.is_empty():
		# Show the parked vehicle ahead of the legacy wave-two deployment point.
		route_distance = road_length * .15
	var reduced: bool = model.state.settings.reduced_motion
	var new_battle := not is_same(snapshot, b)
	if new_battle:
		snapshot = b
		display_distance = route_distance
		observed_hp = cart.hp
		observed_stage = -1
		hit_time = 0.0
		dock_time = 0.0
		heading = 1.0
		delivered = false
		entry_elapsed = 0.0
	if cart.hp < observed_hp:
		hit_time = .48
		hit_size = observed_hp - int(cart.hp)
	observed_hp = cart.hp
	low = observed_hp * 3 <= maximum
	var reached := bool(cart.arrived) and observed_hp > 0
	if reached and not delivered:
		# On restore, derive the pose from persisted simulation time. An older
		# completed save has no arrival timestamp and starts with the cart gone.
		if not cart.has("arrival_tick") or (new_battle and b.phase != "battle") or b.wave != cart.arrival_wave:
			entry_elapsed = ENTRY_SECONDS if new_battle else 0.0
		else:
			entry_elapsed = clampf((float(b.tick) - float(cart.arrival_tick)) * model.STEP, 0.0, ENTRY_SECONDS)
	elif reached and animate:
		var logical_time := 0.0
		if b.phase == "battle" and b.wave == cart.get("arrival_wave", -1):
			logical_time = (float(b.tick) - float(cart.arrival_tick)) * model.STEP
		entry_elapsed = maxf(logical_time, entry_elapsed + delta)
	delivered = reached
	if delivered:
		if reduced:
			entry_elapsed = ENTRY_SECONDS
		if entry_elapsed >= ENTRY_SECONDS:
			hide()
			return
	show()
	stopped = cart.spawned and not escort.is_empty() and (int(cart.wait_left) >= 0 or cart.segment_done)
	var stage := (2 if cart.segment_done else 1) + 2 * int(cart.stop_index) if stopped else 0
	if observed_stage >= 0 and stopped and stage != observed_stage:
		dock_time = .65
		show_transfer = not cart.segment_done
		unloading = int(cart.stop_index) == escort.stops.size() - 1
	observed_stage = stage
	if animate or delta <= 0.0:
		hit_time = maxf(0.0, hit_time - delta)
		dock_time = maxf(0.0, dock_time - delta)
		display_distance = route_distance if reduced or delta <= 0.0 else lerpf(display_distance, route_distance, 1.0 - exp(-delta * (11.0 if stopped else 23.0)))
	var point: Vector2 = model.enemy_position({"lane": lane, "distance": display_distance})
	var ahead: Vector2 = model.enemy_position({"lane": lane, "distance": display_distance + 3.0})
	if absf(ahead.x - point.x) > .25:
		heading = signf(ahead.x - point.x)
	# Keep entrance and end-of-route art legible at the clipped board edges.
	position = Vector2(clampf(point.x, 48, 912), maxf(point.y, 90))
	var opacity := 1.0
	if delivered:
		var progress := entry_elapsed / ENTRY_SECONDS
		position = doorstep.lerp(door, ease(progress, .62))
		heading = signf(door.x - doorstep.x)
		opacity = 1.0 - smoothstep(.18, .92, progress)
	elif observed_hp > 0 and (escort.is_empty() or int(cart.stop_index) == escort.stops.size() - 1):
		var station: float = road_length if escort.is_empty() else road_length * escort.stops[-1].progress
		var approach := smoothstep(station - APPROACH_LENGTH, station, display_distance)
		position = position.lerp(doorstep, approach)
	var skin: String = app.cosmetic_visuals.scene_equipped(model.state.profile, "scene_cart")
	var custom_art: bool = not skin.is_empty() or portrait == null
	var damaged := observed_hp == 0
	if sprite.texture == null or skin != costume or damaged != costume_damaged:
		costume = skin
		costume_damaged = damaged
		sprite.texture = app.cosmetic_visuals.scene_texture("scene_cart", skin, "damaged" if damaged else "default") if custom_art else portrait
		sprite.material = null if custom_art else wheel
	if sprite.texture == null:
		return
	var draw_size := Vector2(72, 72) if custom_art else CART_SIZE
	var roll := (display_distance + doorstep.distance_to(position) * float(delivered)) * .065
	var moving := not reduced and animate and (delivered or absf(route_distance - display_distance) > .2)
	var fade := clampf(hit_time / .48, 0.0, 1.0)
	var body_offset := Vector2(sin(fade * 21.0) * fade * 3.4, sin(roll * 2.0) * 1.8 if moving else 0.0)
	if reduced:
		body_offset = Vector2.ZERO
	sprite.scale = draw_size / sprite.texture.get_size()
	sprite.flip_h = heading < 0.0 and not custom_art
	sprite.position = Vector2(-draw_size.x * .5, -draw_size.y) + body_offset
	var shade: Color = app.cosmetic_visuals.scene_tint(skin, damaged) if custom_art else Color("b39885") if damaged else Color.WHITE
	sprite.self_modulate = Color(shade.lerp(Color("ff9d7d"), fade * .65), opacity)
	if not custom_art:
		wheel.set_shader_parameter("turn", roll * heading if not reduced else 0.0)
	var next := [observed_hp, maximum, low, delivered, hit_time, dock_time, stopped, heading, opacity]
	if next != redraw_state:
		redraw_state = next
		queue_redraw()

func _draw() -> void:
	if not visible or font == null:
		return
	draw_texture_rect(Anchor.soft_shadow(), Rect2(-50, -10, 100, 25), false, Color(.24, .17, .08, .44 * sprite.self_modulate.a))
	if delivered:
		return
	var tone := Color("b75442") if low else Color("67925a")
	var bar := Rect2(-27, -87, 54, 12)
	draw_rect(bar.grow(1.0), Color("725139"))
	draw_rect(bar, Color("fff0d1"))
	var fill := bar.grow(-1.0)
	fill.size.x *= clampf(float(observed_hp) / float(maximum), 0.0, 1.0)
	if fill.size.x > 0.0:
		draw_rect(fill, tone.lightened(.34))
	var caption := "%d/%d" % [observed_hp, maximum]
	draw_string(font, Vector2(-27, -77), caption, HORIZONTAL_ALIGNMENT_CENTER, 54, 10, INK)
	if stopped and dock_time > 0.0 and observed_hp > 0:
		var extent := 12.0 + (1.0 - dock_time / .65) * 18.0
		draw_arc(Vector2(0, 1), extent, PI * .12, PI * .88, 12, Color(Color("ffda8c"), dock_time / .65), 2.0, true)
		var reduced: bool = app.model.state.settings.reduced_motion
		var crop: Texture2D = app.art.texture("crop_daikon") if show_transfer and not reduced else null
		if crop != null:
			var phase := 1.0 - dock_time / .65
			var fraction := phase if unloading else 1.0 - phase
			var start := Vector2(32 * heading, -57)
			var end := Vector2(62 * heading, -11)
			var at := start.lerp(end, fraction) - Vector2(0, 13.0 * sin(PI * fraction))
			draw_texture_rect(crop, Rect2(at - Vector2(10, 10), Vector2(20, 20)), false, Color(1, 1, 1, minf(1.0, dock_time * 3.7)))
	if hit_time > 0.0:
		var rise := (1.0 - hit_time / .48) * 10.0
		var at := Vector2(29, -79 - rise)
		draw_string_outline(font, at, "−%d" % hit_size, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color("fff0d1"))
		draw_string(font, at, "−%d" % hit_size, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("a54131"))
