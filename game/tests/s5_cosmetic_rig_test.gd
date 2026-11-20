extends SceneTree
const Rig = preload("res://scripts/garden_guard/s5_cosmetic_rig.gd")
func _initialize() -> void:
	var image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var texture = ImageTexture.create_from_image(image)
	var frames = SpriteFrames.new()
	frames.add_animation("idle")
	frames.add_frame("idle", texture)
	frames.add_frame("idle", texture)
	var sprite = AnimatedSprite2D.new()
	root.add_child(sprite)
	sprite.sprite_frames = frames
	sprite.animation = "idle"
	var poses = {"idle": {"0": {"head": {"position": [3, -40]}}, "1": {"head": {"position": [7, -34], "rotation_deg": 12, "layer": "behind"}}}}
	var rig = Rig.new()
	root.add_child(rig)
	rig.bind(sprite, poses)
	rig.equip(texture, null)
	assert(rig.head.position == Vector2(3, -40))
	sprite.frame = 1
	assert(rig.head.position == Vector2(7, -34))
	assert(rig.head.show_behind_parent)
	assert(is_equal_approx(rig.head.rotation_degrees, 12.0))
	sprite.flip_h = true
	rig.sync_pose()
	assert(rig.head.position == Vector2(-7, -34))
	assert(rig.head.scale.x < 0)
	assert(is_equal_approx(rig.head.rotation_degrees, -12.0))
	sprite.position = Vector2(33, 77)
	sprite.scale = Vector2(0.7, 0.9)
	rig.sync_pose()
	assert(rig.transform == sprite.transform)
	assert(rig.head.visible)
	assert(rig.missing.is_empty())
	print("Cosmetic rig frame, rotation, layer, mirror and transform checks passed")
	sprite.free()
	rig.free()
	quit()
