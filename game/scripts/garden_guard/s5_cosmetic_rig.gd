extends Node2D
## Pose controller. Visual children share the animated body's local canvas order,
## so rear decorations stay above the scene background and behind the body.
var body: AnimatedSprite2D
var poses: Dictionary = {}
var head: Sprite2D
var aura: Sprite2D
var head_offset = Vector2.ZERO
var head_factor = 1.0
var hat_anchors: Dictionary = {}
var aura_origin = Vector2.ZERO
var clock = 0.0
var reduced_motion = false
var presentation_paused := false
var suspended = false
var last_key = ""
var missing: Dictionary = {}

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
	for event in [body.frame_changed, body.animation_changed, body.sprite_frames_changed]:
		if not event.is_connected(sync_pose): event.connect(sync_pose)
	last_key = ""
	sync_pose()

func equip(head_texture: Texture2D, aura_texture: Texture2D, offset: Vector2 = Vector2.ZERO, factor: float = 1.0, brim: Vector2 = Vector2.ZERO, crowns: Dictionary = {}) -> void:
	head.texture = head_texture
	aura.texture = aura_texture
	head.visible = head_texture != null
	aura.visible = aura_texture != null
	head_offset = offset
	head_factor = factor
	head.offset = -brim
	hat_anchors = crowns
	sync_pose()

func sync_pose() -> void:
	if suspended or not is_instance_valid(body) or body.sprite_frames == null: return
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
	var clip_poses: Dictionary = poses.get(str(body.animation), {})
	var pose: Dictionary = clip_poses.get(str(body.frame), {})
	if pose.is_empty() and not clip_poses.is_empty():
		# An extended battle clip can carry more frames than the authored
		# accessory anchors. Hold the nearest earlier anchor so a hat or halo
		# stays attached instead of snapping to the canvas origin.
		var nearest := -1
		for authored in clip_poses.keys():
			var index := int(authored)
			if index <= body.frame and index > nearest: nearest = index
		if nearest >= 0: pose = clip_poses.get(str(nearest), {})
	if head.texture != null:
		if not pose.has("head"):
			if not missing.has(key):
				missing[key] = true
				push_error("Missing cosmetic head pose: " + key)
		else:
			var anchor = pose.head
			var crowns: Array = hat_anchors.get(str(body.animation), [])
			var point = crowns[body.frame] if body.frame < crowns.size() else anchor.position
			var size = anchor.get("scale", [1.0, 1.0])
			head.position = (Vector2(point[0], point[1]) * units + head_offset * units + origin) * flip
			head.rotation = deg_to_rad(anchor.get("rotation_deg", 0.0)) * flip.x * flip.y
			head.scale = Vector2(size[0], size[1]) * head_factor * units * flip
			head.show_behind_parent = anchor.get("layer", "front") == "behind"
			head.self_modulate = body.self_modulate
	var aura_pose = pose.get("aura", {})
	var point = aura_pose.get("position", [aura_origin.x, aura_origin.y])
	# Keep the lower half of a halo inside the companion's stable native region
	# when its body crouches or lies down. Head attachments keep the exact pose.
	aura.position = (Vector2(clampf(point[0], -7.0, 7.0), minf(point[1], 9.0)) * units + origin) * flip
	aura.position.y += 0 if reduced_motion else sin(clock * 2.2) * 2.0 * units
	aura.scale = Vector2.ONE * units
	aura.self_modulate = body.self_modulate
	last_key = key

func _process(delta: float) -> void:
	if not is_instance_valid(body): return
	if not reduced_motion and not presentation_paused: clock += minf(delta, 0.1)
	# Breathing, per-node movement and flip_h have no frame-change signal.
	# Reading their transform here also supports direct frame assignments.
	sync_pose()
