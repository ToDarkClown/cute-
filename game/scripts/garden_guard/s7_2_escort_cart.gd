extends Node2D

const Anchor = preload("res://scripts/garden_guard/s5_scene_anchor.gd")
const AbstractSkins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const ShaderFinishes18 = preload("res://scripts/garden_guard/m18_shader_finishes.gd")
const CART_ART := "res://assets/garden_guard/s7_2b/escort_cart.png"
const GARDEN_BODY := "res://assets/garden_guard/s7_2b/escort_cart_garden_body.svg"
const GARDEN_WHEEL := "res://assets/garden_guard/s7_2b/escort_cart_garden_wheel.svg"
const CART_SIZE := Vector2(94.0, 66.0)
const ENTRY_SECONDS := .8
const APPROACH_LENGTH := 70.0
const WHEEL_SHADER := preload("res://scripts/garden_guard/s7_2_escort_wheel.gdshader")
const INK := Color("58432f")
static var garden_body_texture: Texture2D
static var garden_wheel_texture: Texture2D

var app: Node
var sprite := Sprite2D.new()
var wheel := ShaderMaterial.new()
var font: Font
var portrait: Texture2D
var heart: Texture2D
var near_wheel := Sprite2D.new()
var far_wheel := Sprite2D.new()
var garden_art_active := false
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
var q07_mirror := false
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
	# Coordinates aligned to the west-facing landmark granary threshold: the cart
	# stops just west of the gate and rolls straight east into the doorway.
	door = granary + Vector2(12, 0)
	doorstep = granary + Vector2(-34, 0)
	font = app.ui_theme.default_font
	heart = app.art.texture("heart_icon")
	if garden_body_texture == null:
		garden_body_texture = _cart_svg(GARDEN_BODY)
	if garden_wheel_texture == null:
		garden_wheel_texture = _cart_svg(GARDEN_WHEEL)
	portrait = garden_body_texture if garden_body_texture != null and garden_wheel_texture != null else null
	if portrait == null and ResourceLoader.exists(CART_ART):
		portrait = load(CART_ART) as Texture2D
	wheel.shader = WHEEL_SHADER
	sprite.centered = false
	far_wheel.texture = garden_wheel_texture
	near_wheel.texture = garden_wheel_texture
	far_wheel.hide()
	near_wheel.hide()
	add_child(far_wheel)
	add_child(sprite)
	add_child(near_wheel)
	update_cart(0.0, false)


## Isolated Q07 geometry adapter. No effect on the original campaign or P11.
func set_q07_dock(anchor: Vector2, toward: Vector2) -> void:
	if not ("--test-user" in OS.get_cmdline_user_args() or Engine.get_meta("garden_guard_m14_campaign",false)==true) or not is_instance_valid(app) or app.model == null:
		return
	if not app.model.has_method("is_q_candidate") or not app.model.is_q_candidate() or str(app.model.held_candidate.get("goal",{}).get("special",{}).get("kind",""))!="escort":
		return
	if not toward in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		return
	q07_mirror = true
	door = anchor + toward * 12.0
	doorstep = anchor - toward * 34.0


static func _cart_svg(path: String) -> Texture2D:
	# This art works on a synchronized checkout before editor reimport too.
	if FileAccess.file_exists(path):
		var svg := Image.new()
		if svg.load_svg_from_string(FileAccess.get_file_as_string(path)) == OK:
			return ImageTexture.create_from_image(svg)
	if ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	return null


func _pose_wheels(active: bool, offset: Vector2, angle: float, tint: Color) -> void:
	far_wheel.visible = active
	near_wheel.visible = active
	if not active:
		return
	var dim := garden_wheel_texture.get_size()
	# Both wheels keep their metal axle aligned; the far wheel sits behind
	# the tray instead of being a painted-on duplicate.
	far_wheel.position = Vector2(24.0 * heading, -15.2) + offset
	near_wheel.position = Vector2(-17.4 * heading, -15.0) + offset
	far_wheel.scale = Vector2(28.0,25.0) / dim
	near_wheel.scale = Vector2(36.0,34.0) / dim
	far_wheel.rotation = angle
	near_wheel.rotation = angle
	far_wheel.self_modulate = tint * Color(.77,.76,.69)
	near_wheel.self_modulate = tint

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
		heading = signf(ahead.x - point.x) * (-1.0 if q07_mirror else 1.0)
	# Keep entrance and end-of-route art legible at the clipped board edges.
	position = Vector2(clampf(point.x, 48, 912), maxf(point.y, 90))
	var opacity := 1.0
	if delivered:
		var progress := entry_elapsed / ENTRY_SECONDS
		position = doorstep.lerp(door, ease(progress, .62))
		# A north/south loading door does not turn the upright cart silhouette flat.
		if not is_equal_approx(door.x, doorstep.x):heading = signf(door.x - doorstep.x) * (-1.0 if q07_mirror else 1.0)
		opacity = 1.0 - smoothstep(.18, .92, progress)
	elif observed_hp > 0 and (escort.is_empty() or int(cart.stop_index) == escort.stops.size() - 1):
		var station: float = road_length if escort.is_empty() else road_length * escort.stops[-1].progress
		var approach := smoothstep(station - APPROACH_LENGTH, station, display_distance)
		position = position.lerp(doorstep, approach)
	var skin: String = app.cosmetic_visuals.scene_equipped(model.state.profile, "scene_cart")
	var custom_art: bool = not skin.is_empty() or portrait == null
	garden_art_active = not custom_art and portrait == garden_body_texture and garden_wheel_texture != null
	var damaged := observed_hp == 0
	if sprite.texture == null or skin != costume or damaged != costume_damaged:
		costume = skin
		costume_damaged = damaged
		sprite.texture = app.cosmetic_visuals.scene_texture("scene_cart", skin, "damaged" if damaged else "default") if custom_art else portrait
		sprite.material = ShaderFinishes18.neon_material("default", 1.0, reduced, 1.0) if (skin == "m18_cart_neon" and AbstractSkins18.tube_revision()) else (null if custom_art or garden_art_active else wheel)
	elif skin == "m18_cart_neon" and AbstractSkins18.tube_revision():
		sprite.material = ShaderFinishes18.neon_material("default", 1.0, reduced, 1.0)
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
	var wheel_turn := roll * heading * (-1.0 if q07_mirror else 1.0) if not reduced else 0.0
	_pose_wheels(garden_art_active, body_offset, wheel_turn, sprite.self_modulate)
	if not custom_art and not garden_art_active:
		wheel.set_shader_parameter("turn", wheel_turn)
	var next := [observed_hp, maximum, low, delivered, hit_time, dock_time, stopped, heading, opacity]
	if next != redraw_state:
		redraw_state = next
		queue_redraw()

func _draw() -> void:
	if not visible or font == null:
		return
	var opacity := sprite.self_modulate.a
	if garden_art_active:
		draw_texture_rect(Anchor.soft_shadow(), Rect2(-37,-7,73,14), false, Color(.22,.20,.13,.37 * opacity))
		draw_texture_rect(Anchor.soft_shadow(), Rect2(-30 + 13 * (1 - heading),-4,25,7), false, Color(.22,.18,.12,.28 * opacity))
	else:
		draw_texture_rect(Anchor.soft_shadow(), Rect2(-50,-10,100,25), false, Color(.24,.17,.08,.44 * opacity))
	if delivered:
		return
	_draw_health_badge()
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
		var at := Vector2(35, _badge_y() + 12.0 - rise)
		draw_string_outline(font, at, "−%d" % hit_size, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color("fff0d1"))
		draw_string(font, at, "−%d" % hit_size, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("a54131"))



func _badge_y() -> float:
	return -86.0 if garden_art_active else -96.0


func _pill(rect: Rect2, color: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var r := minf(rect.size.x, rect.size.y) * 0.5
	var left := rect.position + Vector2(r, rect.size.y * 0.5)
	var right := Vector2(rect.end.x - r, left.y)
	if rect.size.x > r * 2.0:
		draw_rect(Rect2(rect.position + Vector2(r,0),rect.size - Vector2(2 * r,0)), color)
	if rect.size.y > r * 2.0:
		draw_rect(Rect2(rect.position + Vector2(0,r),rect.size - Vector2(0,2 * r)), color)
	var cap_offset := Vector2(0, maxf(0.0, rect.size.y * 0.5 - r))
	draw_circle(left - cap_offset,r,color,true,-1,true)
	if not right.is_equal_approx(left):
		draw_circle(right - cap_offset,r,color,true,-1,true)
	if not cap_offset.is_zero_approx():
		draw_circle(left + cap_offset,r,color,true,-1,true)
		if not right.is_equal_approx(left):
			draw_circle(right + cap_offset,r,color,true,-1,true)


func _draw_health_badge() -> void:
	# Parchment badge: quantity and meter have their own rows, no dark
	# numbers over the fill. The meter and type stay legible as it depletes.
	var y := _badge_y()
	var box := Rect2(-34,y,68,24)
	var edge := Color("976947") if not low else Color("ad705b")
	_pill(Rect2(box.position + Vector2(0,2), box.size), Color(.38,.30,.21,.25))
	_pill(box, edge)
	_pill(box.grow(-1.35), Color("fff0d5") if not low else Color("ffead4"))
	draw_line(Vector2(-22,y+2.25),Vector2(22,y+2.25),Color("fffae8"),1.0,true)

	var track := Rect2(-21,y+16,47,4.4)
	_pill(track, Color("d9c399"))
	var ratio := clampf(float(observed_hp) / maxf(1.0, float(maximum)), 0.0, 1.0)
	var reduced: bool = app.model.state.settings.reduced_motion
	if hit_time > 0.0 and not reduced:
		var trailing := minf(1.0, ratio + float(hit_size) / maxf(1.0, float(maximum)) * hit_time / .48)
		_pill(Rect2(track.position,Vector2(track.size.x * trailing,track.size.y)),Color("d5956d"))
	if ratio > 0.0:
		var ink := Color("75945b") if not low else Color("ba6855")
		var full := track.size.x * ratio
		_pill(Rect2(track.position,Vector2(full,track.size.y)),ink)
		if full > 5.0:
			draw_line(track.position + Vector2(2,1),track.position + Vector2(full-2,1),ink.lightened(.32),1.0,true)
	if heart != null:
		draw_texture_rect(heart,Rect2(-25,y+4,11,11),false,Color.WHITE if not low else Color("ffb084"))
	var caption := "%d / %d" % [observed_hp, maximum]
	draw_string(font, Vector2(-12,y+13), caption, HORIZONTAL_ALIGNMENT_CENTER, 35, 11, INK if not low else Color("873e32"))
