extends Node2D
const Art = preload("res://scripts/garden_guard/art_library.gd")
const DynamicFX18 = preload("res://scripts/garden_guard/m18_dynamic_fx.gd")
## Pose controller. Visual children share the animated body's local canvas order,
## so rear decorations stay above the scene background and behind the body.
var body: AnimatedSprite2D
var poses: Dictionary = {}
var head: Sprite2D
var aura: Sprite2D
var m18_fx: DynamicFX18
# Calm Windows pet only; body anchors and real input still update at full rate.
var m18_low_power_idle := false
# Formal-battle opt-in only: clocks keep advancing, empty rigs have no renderable pixels.
var m20_skip_empty_pose:=false
var m20_empty_pose_skips:=0
const M18_IDLE_STEP := 1.0 / 15.0
var _m18_delta := 0.0
var _m18_force := true
var _m18_clip: StringName
var _m18_flip := Vector2.ZERO
var _m18_origin := Vector2.INF
var _m18_units := 0.0
var head_offset: Vector2 = Vector2.ZERO
var head_factor: float = 1.0
var hat_anchors: Dictionary = {}
var aura_origin = Vector2.ZERO
var clock = 0.0
var reduced_motion = false
var presentation_paused := false
var suspended = false
var last_key = ""
var missing: Dictionary = {}

var head_fit: Dictionary = {}
var contact: Sprite2D
var contact_strength := 0.0
var contact_width := 0.0
var contact_texture: Texture2D
static var contact_shader: Shader

# A tiny soft patch along the brim, drawn between the body and hat. Sample the
# *same* active atlas frame as the body: no baked silhouette, readback, halo in
# transparent space or detached shadow after a pose, palette or facing change.
const CONTACT_SHADER := """
shader_type canvas_item;
uniform vec2 center;
uniform vec2 cross_axis;
uniform vec2 depth_axis;
uniform float strength;
varying vec2 ellipse;
varying vec4 tint;
void vertex() {
	vec2 d = VERTEX - center;
	ellipse = vec2(dot(d, cross_axis), dot(d, depth_axis));
	tint = COLOR;
}
void fragment() {
	float fade = 1.0 - smoothstep(0.0, 1.0, dot(ellipse, ellipse));
	float mask = texture(TEXTURE, UV).a;
	COLOR = vec4(vec3(0.235, 0.125, 0.068), mask * fade * strength) * tint;
}
"""


func _prepare_contact() -> void:
	contact_strength = clampf(head_fit.get("contact", 0.0), 0.0, .45)
	contact_width = head_fit.get("art_width", 0.0)
	contact_texture = null
	if head.texture == null or contact_strength <= 0.0 or contact_width <= 0.0:
		if contact != null:
			contact.hide()
			contact.texture = null
		return
	if contact == null:
		if contact_shader == null:
			contact_shader = Shader.new()
			contact_shader.code = CONTACT_SHADER
		contact = Sprite2D.new()
		contact.name = "BrimContact"
		var ink := ShaderMaterial.new()
		ink.shader = contact_shader
		contact.material = ink
		body.add_child(contact)
		body.move_child(contact, head.get_index())
	contact.material.set_shader_parameter("strength", contact_strength)


func _sync_contact(texture: Texture2D, key: String, origin: Vector2, flip: Vector2,
		pivot: Vector2, angle: float, size: Vector2) -> void:
	if contact == null:
		return
	contact.visible = head.visible and not head.show_behind_parent and contact_strength > 0.0 and contact_width > 0.0
	if not contact.visible:
		return
	contact.self_modulate = body.self_modulate
	contact.position = origin * flip
	contact.scale = flip
	if contact_texture == texture and last_key == key:
		return
	contact_texture = texture
	contact.texture = texture
	var along := Vector2.from_angle(angle)
	var down := Vector2(-along.y, along.x)
	var radius := maxf(.1, contact_width * size.x * .46)
	var depth := maxf(.1, contact_width * size.y * .115)
	contact.material.set_shader_parameter("center", pivot + down * (depth * .1))
	contact.material.set_shader_parameter("cross_axis", along / radius)
	contact.material.set_shader_parameter("depth_axis", down / depth)


func _track(field: String, clip: String, frame: int, fallback: Variant) -> Variant:
	if not head_fit.has(field):
		return fallback
	var strip: Variant = head_fit[field].get(clip)
	if strip is Array and frame < strip.size() and strip[frame] != null:
		return strip[frame]
	return fallback


func _wear(anchor: Dictionary, clip: String, index: int, shift: Vector2, units: float, origin: Vector2,
		flip: Vector2, texture: Texture2D, key: String, exact_ear: bool = false) -> void:
	var crowns: Variant = [] if exact_ear else hat_anchors.get(clip, [])
	var point: Array = anchor.position
	if crowns is Array and index < crowns.size() and crowns[index] is Array and crowns[index].size() == 2:
		point = crowns[index]
	var pivot: Vector2 = (Vector2(point[0], point[1]) + (Vector2.ZERO if exact_ear else head_offset) + shift) * units
	var size: Array = anchor.get("scale", [1.0, 1.0])
	var stretch: Vector2 = Vector2(head_fit.get("sx", 1.0), head_fit.get("sy", 1.0))
	var step: Variant = _track("scales", clip, index, null)
	if step is Array and step.size() == 2:
		stretch *= Vector2(step[0], step[1])
	var fitted: Vector2 = Vector2(size[0], size[1]) * stretch * head_factor * units
	var angle: float = deg_to_rad(float(anchor.get("rotation_deg", 0.0)) + float(head_fit.get("rotation_deg", 0.0))
			+ float(_track("angles", clip, index, 0.0)))
	var layer: String = _track("layers", clip, index, head_fit.get("layer", anchor.get("layer", "front")))
	head.visible = layer != "hidden"
	head.position = (pivot + origin) * flip
	head.rotation = angle * flip.x * flip.y
	head.scale = fitted * flip
	head.show_behind_parent = layer == "behind"
	head.self_modulate = body.self_modulate
	_sync_contact(texture, key, origin, flip, pivot, angle, fitted)


func bind(sprite: AnimatedSprite2D, pose_data: Dictionary) -> void:
	if is_instance_valid(body):
		for event in [body.frame_changed, body.animation_changed, body.sprite_frames_changed]:
			if event.is_connected(sync_pose): event.disconnect(sync_pose)
		if body.tree_exiting.is_connected(queue_free): body.tree_exiting.disconnect(queue_free)
	body = sprite
	if not body.tree_exiting.is_connected(queue_free): body.tree_exiting.connect(queue_free)
	poses = pose_data
	if head == null:
		head = Sprite2D.new()
		head.name = "HeadAccessory"
		body.add_child(head)
		aura = Sprite2D.new()
		aura.name = "FloatingAccessory"
		body.add_child(aura)
		aura.show_behind_parent = true
	if m18_fx == null:
		m18_fx = DynamicFX18.new()
	m18_fx.bind(body)
	for event in [body.frame_changed, body.animation_changed, body.sprite_frames_changed]:
		if not event.is_connected(sync_pose): event.connect(sync_pose)
	last_key = ""
	sync_pose()

func equip_m18(outfit: Dictionary) -> void:
	_m18_force = true
	if m18_fx != null:
		m18_fx.configure(outfit)


func set_m18_combat_context(hp: float, battle: bool, compact: bool, dense: bool = false, ordinary_enemy: bool = false) -> void:
	if m18_fx != null:
		m18_fx.enemy_wearer = ordinary_enemy
		m18_fx.set_combat_context(hp, battle, compact, dense)


func trigger_hit() -> void:
	if not suspended and m18_fx != null and m18_fx.has_any():
		m18_fx.trigger_hit()


func equip(head_texture: Texture2D, aura_texture: Texture2D, offset: Vector2 = Vector2.ZERO, factor: float = 1.0, brim: Vector2 = Vector2.ZERO, crowns: Dictionary = {}, adjustments: Dictionary = {}) -> void:
	head.texture = head_texture
	aura.texture = aura_texture
	head.visible = head_texture != null
	aura.visible = aura_texture != null
	head_offset = offset
	head_factor = factor
	head.offset = -brim
	hat_anchors = crowns
	head_fit = adjustments
	_prepare_contact()
	sync_pose()

func sync_pose() -> void:
	if suspended or not is_instance_valid(body) or body.sprite_frames == null: return
	if m20_skip_empty_pose and head!=null and aura!=null and head.texture==null and aura.texture==null and (contact==null or not contact.visible) and (m18_fx==null or not m18_fx.has_any()):
		# body owns all visual children; nothing to synchronise until a real equip.
		# _process has already advanced clock. The original equip path still
		# calls sync_pose immediately when the first actual attachment appears.
		_m18_delta=0.
		m20_empty_pose_skips+=1
		return
	transform = body.transform
	visible = body.visible
	modulate = body.modulate * body.self_modulate
	z_index = body.z_index
	var frames = body.sprite_frames
	if not frames.has_animation(body.animation) or frames.get_frame_count(body.animation) <= body.frame: return
	var texture = frames.get_frame_texture(body.animation, body.frame)
	if texture == null: return
	var units = texture.get_width() / 128.0
	var flip = Vector2(-1 if body.flip_h else 1, -1 if body.flip_v else 1)
	var origin = body.offset
	if not body.centered: origin += texture.get_size() * 0.5
	var key = str(body.animation) + ":" + str(body.frame)
	var clip := str(body.animation)
	var index := body.frame
	var shift := Vector2.ZERO
	if clip == "walk_no_ball":
		clip = "idle"
		shift = Vector2(Art.STEP_SWAY[index], -Art.STEP_RISE[index]) / 4.0
		index = 1
	elif clip == "eat_no_ball":
		clip = "eat"
		index = Art.EAT_NO_BALL[index]
	var clip_poses: Dictionary = poses.get(clip, {})
	var pose: Dictionary = clip_poses.get(str(index), {})
	var fitted_index := index
	var extended: bool = clip == "attack" and hat_anchors.has("extended") and frames.get_frame_count(body.animation) > clip_poses.size()
	if pose.is_empty() and not clip_poses.is_empty():
		# An extended battle clip can carry more frames than the authored
		# accessory anchors. Hold the nearest earlier anchor so a hat or halo
		# stays attached instead of snapping to the canvas origin.
		var nearest := -1
		for authored in clip_poses.keys():
			var candidate := int(authored)
			if candidate <= index and candidate > nearest: nearest = candidate
		if nearest >= 0:
			pose = clip_poses.get(str(nearest), {})
			if not extended:
				fitted_index = nearest
	if head.texture != null:
		# Actual revised corgi SpriteFrames own their pose landmarks. This must
		# win over the base costume's cached crown/pose table every frame.
		var exact_point:=Vector2.INF
		if frames.has_meta(&"m16r_ear_tracks"):
			var ear_tracks:Dictionary=frames.get_meta(&"m16r_ear_tracks")
			var ear_strip:Array=ear_tracks.get(str(body.animation),[])
			if body.frame<ear_strip.size():exact_point=Vector2(ear_strip[body.frame])
		if exact_point.is_finite():
			_wear({"position":[exact_point.x,exact_point.y],"scale":[1.,1.]},str(body.animation),body.frame,Vector2.ZERO,units,origin,flip,texture,key,true)
		elif not pose.has("head"):
			head.hide()
			if contact != null:
				contact.hide()
			if not missing.has(key):
				missing[key] = true
				push_error("Missing cosmetic head pose: " + key)
		else:
			_wear(pose.head, "extended" if extended else clip, fitted_index, shift, units, origin, flip, texture, key)
	var aura_pose = pose.get("aura", {})
	var point = aura_pose.get("position", [aura_origin.x, aura_origin.y])
	# Keep the lower half of a halo inside the companion's stable native region
	# when its body crouches or lies down. Head attachments keep the exact pose.
	aura.position = (Vector2(clampf(point[0], -7.0, 7.0), minf(point[1], 9.0)) * units + origin) * flip
	aura.position.y += 0 if reduced_motion else sin(clock * 2.2) * 2.0 * units
	aura.scale = Vector2.ONE * units
	aura.self_modulate = body.self_modulate
	if m18_fx != null and m18_fx.has_any():
		# Several callbacks can sync this rig in the same displayed frame. Sleeping
		# or idle pets need only 15 accessory poses/sec, not a redraw per callback.
		# A clip/geometry change (turn, grab, equip, wake) always bypasses the gate.
		var changed := _m18_force or _m18_clip != body.animation or _m18_origin != origin or _m18_flip != flip or _m18_units != units
		if changed or not m18_low_power_idle or _m18_delta + 0.00001 >= M18_IDLE_STEP:
			m18_fx.sync(_m18_delta, presentation_paused, reduced_motion, units, origin, flip)
			_m18_delta = 0.0
			_m18_force = false
			_m18_clip = body.animation
			_m18_origin = origin
			_m18_flip = flip
			_m18_units = units
	else:
		_m18_delta = 0.0
	last_key = key

func _process(delta: float) -> void:
	if not is_instance_valid(body): return
	if not reduced_motion and not presentation_paused: clock += minf(delta, 0.1)
	_m18_delta = minf(0.1, _m18_delta + delta)
	# Breathing, per-node movement and flip_h have no frame-change signal.
	# Reading their transform here also supports direct frame assignments.
	sync_pose()
