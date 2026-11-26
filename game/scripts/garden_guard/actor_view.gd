extends Node2D
const BattleFX = preload("res://scripts/garden_guard/s5_battle_fx.gd")
const Balance = preload("res://scripts/garden_guard/s5_balance.gd")
var sprite: AnimatedSprite2D
var hp = 1.0
var show_bar = true
var actor = ""
var current_pose = ""
var reduced_motion = false
var slowed=false
var hasted=false
var haste_texture: Texture2D
var badge_texture: Texture2D
var combat_speed=1.0
var animation_pace=1.0
var grounded=false
var ground_y := 3.0
var foot_offset := 62.0
var shadow_color := Color("536047")
var sprite_factor := 1.0
var idle_clock := 0.0
var shield=0
var armor=0
var armor_texture: Texture2D
var focused=false
var underground=false
var focus_texture: Texture2D
var statuses: Array[String] = []
var status_overlay: Node2D
var status_clock := 0.0
var support_art := false
var observed_tick := -1
var previous_distance := 0.0
var current_distance := 0.0

func rendered_distance(distance: float, tick: int, phase: float) -> float:
	if observed_tick<0:current_distance=distance
	if observed_tick!=tick:
		previous_distance=current_distance
		current_distance=distance
		observed_tick=tick
	return lerpf(previous_distance,current_distance,clampf(phase,0.0,1.0))

func badge_height() -> float:
	return maxf(-72.0,14.0-position.y)

func set_statuses(active: Array[String]) -> void:
	statuses = active
	if status_overlay != null or active.is_empty(): return
	status_overlay = Node2D.new()
	status_overlay.z_index = 3
	status_overlay.draw.connect(func():
		BattleFX.draw_statuses(status_overlay,statuses,status_clock,badge_height(),ground_y if grounded else 0.0))
	add_child(status_overlay)

func setup(library: RefCounted, actor_id: String, factor: float = 1.0) -> void:
	actor = actor_id
	support_art = actor in Balance.SUPPORT_ENEMIES
	if support_art: factor *= 128.0 / 192.0
	sprite_factor = factor
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = library.actor_frames(actor)
	sprite.scale = Vector2.ONE*factor
	# Frame canvases preserved; foot pivot calibrated from original alpha bounds.
	sprite.position = Vector2(0,-52*factor) if actor in ["mushroom","bell"] else Vector2(0,-62*factor) if actor != "bunny" else Vector2(0,-30*factor)
	add_child(sprite)
	set_pose("idle")

func set_pose(value: String) -> void:
	if current_pose == value: return
	if animation_pace < 1.0 and not reduced_motion and sprite.is_playing():
		# Let the swing or cast finish when the model returns to idle.
		if current_pose in ["attack","heal","skill"] and value=="idle":return
		if current_pose=="skill" and value in ["attack","hurt"]:return
	current_pose = value
	if sprite.sprite_frames.has_animation(value): sprite.play(value)

func _process(dt: float) -> void:
	sprite.speed_scale = 0.0 if reduced_motion else combat_speed*animation_pace
	if grounded:
		if not reduced_motion and combat_speed>0.0:idle_clock=fmod(idle_clock+dt,TAU*4.0)
		var breath := sin(idle_clock*1.5+position.x*.025)*.012 if current_pose=="idle" and not reduced_motion else 0.0
		sprite.scale=Vector2(1.0-breath*.5,1.0+breath)*sprite_factor
		sprite.position.y=ground_y-foot_offset*sprite.scale.y
	if status_overlay != null:
		if not reduced_motion and combat_speed>0.0: status_clock = fmod(status_clock + dt * combat_speed, TAU * 10.0)
		status_overlay.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if grounded:
		# Separate contact and cast shadows stay on the ground plane as the sprite animates.
		draw_set_transform(Vector2(2,ground_y+2),0.0,Vector2(1,.31))
		draw_circle(Vector2.ZERO,19.0,Color(shadow_color,.22),true,-1,true)
		draw_circle(Vector2(-2,-1),13.0,Color(shadow_color,.17),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	elif support_art:
		draw_set_transform(Vector2(1,2),0.0,Vector2(1,.27))
		draw_circle(Vector2.ZERO,23,Color("564334",.26),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	if focused and focus_texture:draw_texture_rect(focus_texture,Rect2(-38,-64,76,76),false)
	if shield>0 and not "shield" in statuses:draw_arc(Vector2(0,-34),42,0,TAU,48,Color("a1c6ca"),3,true)
	if underground:draw_arc(Vector2(0,-4),24,PI,TAU,24,Color("a58a6b"),4,true)
	if hasted and haste_texture:draw_texture_rect(haste_texture,Rect2(-14,-116,28,28),false)
	if slowed:draw_arc(Vector2.ZERO,32,0,TAU,36,Color("b9bfd1"),3,true)
	if actor=="fog":draw_circle(Vector2(0,-15),38,Color(.7,.73,.83,.13))
	if badge_texture:draw_texture_rect(badge_texture,Rect2(14,-67,22,22),false)
	if armor>0 and armor_texture:
		draw_texture_rect(armor_texture,Rect2(-35,-65,20,20),false)
		# One or two studs distinguish the stronger armor without color alone.
		for i in range(mini(armor,3)):draw_circle(Vector2(-30+i*5,-41),1.8,Color("fff3db"),true,-1,true)
	if show_bar:
		if grounded:
			draw_style_box(bar_style(Color("72694f")),Rect2(-15,13,30,5))
			draw_style_box(bar_style(Color("adc985") if hp > .35 else Color("dc967b")),Rect2(-14,14,28*clampf(hp,0,1),3))
		else:
			draw_style_box(bar_style(Color("795247")),Rect2(-24,12,48,6))
			draw_style_box(bar_style(Color("adc985") if hp > .35 else Color("dc967b")),Rect2(-23,13,46*clampf(hp,0,1),4))

func bar_style(color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new(); style.bg_color = color; style.set_corner_radius_all(3)
	return style
