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
var shadow_drawn := true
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

func advance(dt: float, profile: Dictionary, foot: Vector2, calm: bool, reduced: bool, held: bool) -> void:
	position = foot
	clock += dt
	var old_lift := lift
	var target := 0.0
	if held:
		target = 9.0
		falling = false
	elif profile.move == "float":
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
	if absf(old_lift - lift) > .005 or reduced or draw_shadow != shadow_drawn:
		queue_redraw()

func _draw() -> void:
	shadow_drawn = draw_shadow
	if not draw_shadow:
		return
	var visible_lift := -motion_root.position.y if is_instance_valid(motion_root) else 0.0
	var width := 29.0 - minf(visible_lift, 18.0) * .38
	draw_set_transform(Vector2(0, 0), 0, Vector2(1, .23))
	draw_circle(Vector2.ZERO, width, Color(.25, .19, .13, .14 - minf(visible_lift, 18.0) * .004), true, -1, true)
