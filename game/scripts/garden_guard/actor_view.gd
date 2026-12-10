extends Node2D
const BattleFX = preload("res://scripts/garden_guard/s5_battle_fx.gd")
const Balance = preload("res://scripts/garden_guard/s5_balance.gd")
const GuardAnimation = preload("res://scripts/garden_guard/s5_guard_animation.gd")
static var bar_styles: Dictionary = {}
const HARE_STRIDE := 25.0
const HARE_LIFT := 8.5
const HARE_TAKEOFF := .16
const HARE_TOUCHDOWN := .76
const HARE_LANDING_TRAIL := 5.0
# Bottom opaque foot rows relative to the centre of each 192px atlas cell.
# Keeping the pose and lift on one cycle prevents the original shallow
# animation offset from putting a second, unrelated hop under the new arc.
const HARE_HOP_FRAME := 0
const HARE_HOP_SOLE := 60.0 # Original frame-zero alpha sole, both skins.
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
var current_foot_offset := 62.0
var shadow_color := Color("536047")
var sprite_factor := 1.0
var guard_animation: GuardAnimation
var landing: AnimatedSprite2D
var deferred_action: StringName
var deferred_wave := -1
var deferred_tick := -1
var presentation_awake := true
var result_lift := 0.0
var draw_state: Array = []
var applied_outfit: Dictionary = {}
var checked_outfit := false
var applied_reduced := false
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
var idle_head_offset := INF
var hopping_hare := false
var hare_last_ground := Vector2.ZERO
var hare_has_sample := false
var hare_travel := 0.0
var hare_heading := Vector2.LEFT
var hare_still_seconds := 0.0
var hare_air := 0.0
var hare_ground_shift := Vector2.ZERO
var hare_plant := Vector2.ZERO
var hare_rendered_ground := Vector2.ZERO

func head_anchor() -> Vector2:
	if is_inf(idle_head_offset):
		var frames := sprite.sprite_frames
		if frames.has_animation(&"idle") and frames.get_frame_count(&"idle") > 0:
			var texture := frames.get_frame_texture(&"idle", 0)
			var image := texture.get_image()
			if image != null and not image.is_empty():
				if image.is_compressed():
					image.decompress()
				var visible_pixels := image.get_used_rect()
				idle_head_offset = float(visible_pixels.position.y) / image.get_height() * texture.get_height() - texture.get_height() * .5
		if is_inf(idle_head_offset):
			idle_head_offset = -46.0
	return position + sprite.position + (sprite.offset + Vector2(0, idle_head_offset)) * sprite.scale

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
	if active == statuses: return
	statuses = active
	if status_overlay != null:
		status_overlay.queue_redraw()
		return
	if active.is_empty(): return
	status_overlay = Node2D.new()
	status_overlay.z_index = 3
	status_overlay.draw.connect(func():
		BattleFX.draw_statuses(status_overlay,statuses,status_clock,badge_height(),ground_y if grounded else 0.0))
	add_child(status_overlay)

func setup(library: RefCounted, actor_id: String, factor: float = 1.0, battle_look: bool = false) -> void:
	actor = actor_id
	hopping_hare = actor in ["wind_hare", "wind_hare_twilight"]
	support_art = hopping_hare or actor in Balance.SUPPORT_ENEMIES
	if support_art: factor *= 128.0 / 192.0
	sprite_factor = factor
	sprite = AnimatedSprite2D.new()
	var frames: SpriteFrames = library.battle_frames(actor) if battle_look else library.actor_frames(actor)
	sprite.sprite_frames = frames if frames != null else SpriteFrames.new()
	if battle_look and library.config.get("battle_sheets", {}).has(actor):
		sprite.set_meta("battle_sheet", true)
	sprite.scale = Vector2.ONE*factor
	# Frame canvases preserved; foot pivot calibrated from original alpha bounds.
	sprite.position = Vector2(0,-52*factor) if actor in ["mushroom","bell"] else Vector2(0,-62*factor) if actor != "bunny" else Vector2(0,-30*factor)
	add_child(sprite)
	set_pose("idle")
	if hopping_hare:
		sprite.position.y = 2.0 - 60.0 * sprite.scale.y

func _hold_hare_move_pose() -> void:
	if sprite.animation != &"move":
		sprite.animation = &"move"
	if sprite.is_playing():
		sprite.pause()
	if sprite.frame != HARE_HOP_FRAME or sprite.frame_progress != 0.0:
		sprite.set_frame_and_progress(HARE_HOP_FRAME,0.0)


static func _hare_squash_pulse(phase: float, start: float, end: float) -> float:
	var progress := clampf((phase - start) / (end - start),0.0,1.0)
	var pulse := sin(PI * progress)
	return pulse * pulse


func set_pose(value: String) -> void:
	if current_pose == value and sprite.animation == value: return
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(value) and sprite.sprite_frames.get_frame_count(value) > 0:
		current_pose = value
		if hopping_hare and value == "move":
			_hold_hare_move_pose()
		else:
			sprite.play(value)

func enable_guard_animation() -> void:
	guard_animation = GuardAnimation.new(actor)
	var config := guard_animation.profile
	animation_pace = config.idle_rate
	foot_offset = config.foot

func begin_landing(effect: AnimatedSprite2D) -> void:
	landing = effect
	var frames := landing.sprite_frames
	if frames == null or not frames.has_animation(&"land") or frames.get_frame_count(&"land") == 0:
		end_landing()
		return
	var duration := 0.0
	for frame in range(frames.get_frame_count(&"land")):
		duration += frames.get_frame_duration(&"land", frame)
	duration /= maxf(1.0, frames.get_animation_speed(&"land"))
	guard_animation.enter(&"spawn", &"idle", clampf(duration, .08, .65))
	sprite.hide()
	landing.play(&"land")

func end_landing() -> void:
	if not is_instance_valid(landing):
		return
	landing.hide()
	landing.queue_free()
	landing = null
	sprite.show()

func release_guard_action(action: StringName, wave: int, tick: int) -> bool:
	if guard_animation.state in GuardAnimation.TERMINAL:
		return false
	if not presentation_awake:
		if deferred_action.is_empty() or action not in [&"attack", &"heal"] or deferred_action in [&"attack", &"heal"]:
			deferred_action = action
			deferred_wave = wave
			deferred_tick = tick
		return false
	if guard_animation.release(action, wave, tick):
		end_landing()
		render_guard()
		return true
	return false

func render_guard() -> void:
	var machine := guard_animation
	var state := machine.state
	var progress := machine.progress()
	var clip := machine.clip
	var frames := sprite.sprite_frames
	if frames == null:
		return
	# The legacy fog aura sheet fills the whole frame with clouds. The
	# battlefield uses its existing mist effect around the planted body.
	if actor == "fog" and clip == &"aura":
		clip = &"idle"
	if not frames.has_animation(clip) or frames.get_frame_count(clip) == 0:
		clip = &"attack" if clip == &"skill" and frames.has_animation(&"attack") else &"idle"
	var animated_idle := state in [&"idle", &"idle_special", &"spawn"]
	if animated_idle and frames.has_animation(&"idle") and frames.get_frame_count(&"idle") > 0:
		set_pose("idle")
		if not sprite.is_playing():
			sprite.play(&"idle")
		sprite.speed_scale = animation_pace if presentation_awake and not reduced_motion else 0.0
	elif frames.has_animation(clip) and frames.get_frame_count(clip) > 0:
		set_pose(String(clip))
		if sprite.is_playing():
			sprite.pause()
		var last := frames.get_frame_count(clip) - 1
		var impact := mini(last, machine.profile.impact_frame)
		var frame := impact
		match state:
			&"attack_windup": frame = floori(progress * impact)
			&"attack_recovery": frame = roundi(lerpf(impact, last, progress))
			&"heal", &"skill": frame = roundi(lerpf(impact, last, progress))
			&"retire", &"death", &"celebrate": frame = roundi(progress * last)
		if sprite.frame != frame:
			sprite.set_frame_and_progress(frame, 0.0)
	var stretch := 0.0
	if not reduced_motion:
		match state:
			&"idle": stretch = sin(machine.idle_clock * 1.5 + position.x * .025) * .012
			&"idle_special": stretch = sin(progress * TAU) * .025
			&"attack_windup": stretch = -.06 * progress
			&"attack_release", &"heal", &"skill": stretch = .06 * (1.0 - progress)
			&"attack_recovery": stretch = .02 * sin(progress * TAU)
			&"death": stretch = -.12 * progress
	sprite.scale = Vector2(1.0 - stretch * .5, 1.0 + stretch) * sprite_factor
	var pivot := foot_offset
	if actor == "fog":
		if clip == &"attack":
			pivot = 40.0 if sprite.frame == 0 else 58.0
		elif clip in [&"idle", &"hurt"] and sprite.frame == 1:
			pivot = 45.0
	current_foot_offset = pivot
	sprite.position.y = ground_y - pivot * sprite.scale.y - result_lift
	var hurt := machine.hurt_left / GuardAnimation.HURT_SECONDS
	sprite.modulate = Color(1.0, 1.0 - hurt * .25, 1.0 - hurt * .16)
	modulate.a = 1.0 - progress if state in GuardAnimation.TERMINAL else 1.0
	if is_instance_valid(landing):
		landing.speed_scale = 1.0 if presentation_awake and not reduced_motion else 0.0
		if landing.has_meta("cosmetic_rig"):
			landing.get_meta("cosmetic_rig").presentation_paused = not presentation_awake
		if state != &"spawn" or reduced_motion:
			end_landing()

func _reset_hare_plant() -> void:
	hare_plant = position
	hare_rendered_ground = position
	hare_travel = 0.0
	hare_air = 0.0
	hare_ground_shift = Vector2.ZERO
	hare_still_seconds = 0.0


func _render_hare_stride(dt: float) -> void:
	if not hare_has_sample:
		_reset_hare_plant()
	var travel_delta := position - hare_last_ground if hare_has_sample else Vector2.ZERO
	hare_last_ground = position
	hare_has_sample = true
	if reduced_motion:
		_reset_hare_plant()
		var neutral_foot := 60.0
		if current_pose == "move":
			_hold_hare_move_pose()
			neutral_foot = HARE_HOP_SOLE
		sprite.scale = Vector2.ONE * sprite_factor
		sprite.position = Vector2(0.0,2.0 - neutral_foot * sprite.scale.y)
		return
	# A menu pause holds the exact presentation. Freeze interrupts the stride.
	if not presentation_awake or combat_speed <= 0.0:
		if "frozen" in statuses:
			_reset_hare_plant()
			sprite.scale = Vector2.ONE * sprite_factor
			var frozen_foot := HARE_HOP_SOLE if current_pose == "move" else 60.0
			sprite.position = Vector2(0.0,2.0 - frozen_foot * sprite.scale.y)
		return
	if current_pose != "move":
		_reset_hare_plant()
		sprite.scale = Vector2.ONE * sprite_factor
		sprite.position = Vector2(0.0,2.0 - 60.0 * sprite.scale.y)
		return

	_hold_hare_move_pose()
	var step := travel_delta.length()
	var prior_phase := hare_travel / HARE_STRIDE
	var trail := HARE_LANDING_TRAIL
	if step > HARE_STRIDE * 1.5:
		# A restore/teleport does not launch the sprite across the route.
		_reset_hare_plant()
		hare_still_seconds = .12
	elif step > .015:
		var direction := travel_delta / step
		if hare_still_seconds >= .12 or hare_heading.dot(direction) < .10:
			hare_heading = direction
		else:
			hare_heading = hare_heading.lerp(direction, .38).normalized()
		hare_still_seconds = 0.0
		hare_travel += step
		if hare_travel >= HARE_STRIDE:
			hare_travel = fposmod(hare_travel,HARE_STRIDE)
			if prior_phase < HARE_TOUCHDOWN:
				# If a coarse presentation sample missed touchdown, land at
				# the last stride endpoint before starting the next stance.
				hare_plant = position - direction * (hare_travel + HARE_STRIDE * (1.0 - HARE_TOUCHDOWN)) - hare_heading * trail
			prior_phase = 0.0
	else:
		hare_still_seconds += dt * combat_speed

	var phase := hare_travel / HARE_STRIDE
	var motion := 1.0 - smoothstep(.045,.12,hare_still_seconds)
	if motion <= 0.0:
		# When the model stops during a leap, lower the feet onto the point
		# below the existing visual position without sliding on the ground.
		hare_plant = hare_rendered_ground
		hare_travel = 0.0
		phase = 0.0
	var flying := clampf((phase - HARE_TAKEOFF) / (HARE_TOUCHDOWN - HARE_TAKEOFF),0.0,1.0)
	# Keep the vertical velocity continuous at takeoff and front-paw contact.
	var arc := pow(maxf(0.0,sin(PI * flying)),1.23)
	hare_air = HARE_LIFT * arc * motion
	if motion > 0.0 and phase > HARE_TAKEOFF and phase < HARE_TOUCHDOWN:
		# Root travel supplies the distance budget, not visible translation.
		# Advance only between takeoff and touchdown. On a bend the landing
		# estimate follows the latest route tangent, not a fixed world axis.
		# Allow the visual toes to settle just behind the logical root.
		# Otherwise the root cap forces constant speed right up to contact.
		var land := position + hare_heading * (HARE_STRIDE * HARE_TOUCHDOWN - hare_travel - trail)
		var progress := flying * flying * (3.0 - 2.0 * flying)
		hare_rendered_ground = hare_plant.lerp(land,progress)
		# Never outrun the route sample. In particular a blocked mid-flight
		# hare settles down behind the blocker, not past it.
		var lead := (hare_rendered_ground - position).dot(hare_heading)
		if lead > 0.0:
			hare_rendered_ground -= hare_heading * lead
	elif motion > 0.0 and prior_phase < HARE_TOUCHDOWN and phase >= HARE_TOUCHDOWN:
		hare_plant = position - travel_delta.normalized() * (hare_travel - HARE_STRIDE * HARE_TOUCHDOWN) - hare_heading * trail
		hare_rendered_ground = hare_plant
	else:
		hare_rendered_ground = hare_plant
	# This offset cancels the moving root exactly while paws are planted.
	# The shadow shares the same horizontal offset but never lifts.
	hare_ground_shift = hare_rendered_ground - position

	# Do not morph or swap limbs. Scale the whole original pose around the
	# planted sole, and leave its proportions alone during the airborne arc.
	var compress := motion * (
		.115 * _hare_squash_pulse(phase,0.0,HARE_TAKEOFF)
		+ .068 * _hare_squash_pulse(phase,HARE_TOUCHDOWN,.95)
	)
	sprite.scale = Vector2(1.0 + compress * .30,1.0 - compress) * sprite_factor
	sprite.position = hare_ground_shift + Vector2(0.0,2.0 - HARE_HOP_SOLE * sprite.scale.y - hare_air)


func _process(dt: float) -> void:
	if guard_animation != null:
		if presentation_awake and not deferred_action.is_empty():
			var queued_action := deferred_action
			deferred_action = &""
			release_guard_action(queued_action, deferred_wave, deferred_tick)
		guard_animation.advance(dt, combat_speed, presentation_awake, reduced_motion)
		render_guard()
	else:
		sprite.speed_scale = 0.0 if reduced_motion else combat_speed*animation_pace
		if hopping_hare:
			_render_hare_stride(dt)
	if status_overlay != null:
		if hopping_hare:
			status_overlay.position = hare_ground_shift
		if not reduced_motion and combat_speed>0.0 and presentation_awake:
			status_clock = fmod(status_clock + dt * combat_speed, TAU * 10.0)
			status_overlay.queue_redraw()
	var next_draw_state := [hp, show_bar, ground_y, shadow_color, shield, focused, underground,
		hasted, slowed, armor, badge_texture, statuses.has("shield"), hare_air, hare_ground_shift]
	if next_draw_state != draw_state:
		draw_state = next_draw_state
		queue_redraw()

func _draw() -> void:
	if grounded:
		# Separate contact and cast shadows stay on the ground plane as the sprite animates.
		draw_set_transform(Vector2(2,ground_y+2),0.0,Vector2(1,.31))
		draw_circle(Vector2.ZERO,19.0,Color(shadow_color,.22),true,-1,true)
		draw_circle(Vector2(-2,-1),13.0,Color(shadow_color,.17),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	elif hopping_hare:
		var altitude := clampf(hare_air / HARE_LIFT,0.0,1.0)
		# Fixed ground plane; a tighter/darker contact patch at touchdown
		# separates each planted pose from the softened airborne shadow.
		draw_set_transform(hare_ground_shift + Vector2(0,3),0.0,Vector2(1,.27))
		draw_circle(Vector2.ZERO,lerpf(21.0,17.0,altitude),Color("564334",lerpf(.27,.16,altitude)),true,-1,true)
		draw_circle(Vector2(0,-1),lerpf(14.0,8.0,altitude),Color("564334",lerpf(.19,.05,altitude)),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	elif support_art:
		draw_set_transform(Vector2(1,2),0.0,Vector2(1,.27))
		draw_circle(Vector2.ZERO,23,Color("564334",.26),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	if hopping_hare:
		draw_set_transform(hare_ground_shift)
	if focused and focus_texture:draw_texture_rect(focus_texture,Rect2(-38,-64,76,76),false)
	if shield>0 and not "shield" in statuses:
		for side in [-1.0,1.0]:
			var corner := Vector2(side*39,-34)
			draw_polyline(PackedVector2Array([corner+Vector2(-side*8,-15),corner,corner+Vector2(-side*8,15)]),Color("a1c6ca"),2.4,true)
	if underground:draw_arc(Vector2(0,-4),24,PI,TAU,24,Color("a58a6b"),4,true)
	if hasted and haste_texture:draw_texture_rect(haste_texture,Rect2(-14,-116,28,28),false)
	if slowed:
		for side in [-1.0,1.0]:
			var heel := Vector2(side*23,ground_y+3)
			draw_line(heel-Vector2(6,0),heel+Vector2(5,0),Color("b9bfd1"),2.4,true)
			draw_line(heel+Vector2(-4,4),heel+Vector2(2,4),Color("b9bfd1"),1.4,true)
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
	if hopping_hare:
		draw_set_transform(Vector2.ZERO)

func bar_style(color: Color) -> StyleBoxFlat:
	if not bar_styles.has(color):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(3)
		bar_styles[color] = style
	return bar_styles[color]
