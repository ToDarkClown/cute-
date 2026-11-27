extends Node2D

var motion_root: Node2D
var deformation_root: Node2D
var body: AnimatedSprite2D
var lift := 0.0
var fall_speed := 0.0
var falling := false
var tilt := 0.0
var clock := 0.0
var draw_shadow := true
var ground_shadow_alpha := 1.0
var ground_shadow_offset := Vector2.ZERO
var contact_alpha := 0.0
var contact_width := 20.0
var contact_offset := Vector2.ZERO
var shadow_signature := Vector4(1, 0, 0, 0)
func setup(sprite: AnimatedSprite2D) -> void:
	motion_root = Node2D.new()
	motion_root.name = "MotionRoot"
	add_child(motion_root)
	deformation_root = Node2D.new()
	deformation_root.name = "DeformationRoot"
	motion_root.add_child(deformation_root)
	body = sprite
	body.name = "BodyAnimation"
	deformation_root.add_child(body)

func advance(dt: float, profile: Dictionary, foot: Vector2, calm: bool, reduced: bool, held: bool, supported: bool = false) -> void:
	position = foot
	clock += dt
	var old_lift := lift
	var target := 0.0
	if held:
		target = 9.0
		falling = false
	elif profile.move == "float" and not supported:
		target = 2.0 + 1.4 * sin(TAU * clock / 5.2)
	if falling:
		fall_speed += 255.0 * dt
		lift = maxf(target, lift - fall_speed * dt)
		if lift <= target:
			falling = false
			fall_speed = 0.0
	else:
		lift = lerpf(lift, target, 1.0 - exp(-dt * 15.0))
	var breath := 1.0
	if calm and not held and not falling and not reduced and profile.move != "float":
		breath += float(profile.breath) * (1.0 - cos(TAU * clock / float(profile.period))) * .5
	deformation_root.scale = Vector2.ONE if reduced else Vector2(1.0, lerpf(deformation_root.scale.y, breath, 1.0 - exp(-dt * 11.0)))
	deformation_root.rotation = 0.0 if reduced else lerpf(deformation_root.rotation, tilt if held else 0.0, 1.0 - exp(-dt * 12.0))
	motion_root.position.y = 0.0 if reduced else -lift
	var signature := Vector4(ground_shadow_alpha, ground_shadow_offset.y, contact_alpha, contact_offset.y)
	if absf(old_lift - lift) > .005 or not signature.is_equal_approx(shadow_signature):
		shadow_signature = signature
		queue_redraw()

func _draw() -> void:
	var visible_lift := -motion_root.position.y if is_instance_valid(motion_root) else 0.0
	if draw_shadow:
		var elevation := clampf(visible_lift + ground_shadow_offset.y, 0.0, 26.0)
		var width := 29.0 - elevation * .38
		draw_set_transform(ground_shadow_offset, 0, Vector2(1, .23))
		draw_circle(Vector2.ZERO, width, Color(.25, .19, .13, (.14 - elevation * .004) * ground_shadow_alpha), true, -1, true)
	if contact_alpha > 0.0:
		draw_set_transform(contact_offset, 0, Vector2(1, .21))
		draw_circle(Vector2.ZERO, contact_width, Color(.25, .19, .13, .19 * contact_alpha), true, -1, true)
