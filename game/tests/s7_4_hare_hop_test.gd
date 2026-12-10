extends SceneTree

const Actor := preload("res://scripts/garden_guard/actor_view.gd")
var checked := 0
var failures := 0

class HareLibrary:
	extends RefCounted
	var config := {"battle_sheets": {"wind_hare": true, "wind_hare_twilight": true}}

	func battle_frames(id: String) -> SpriteFrames:
		return load("res://assets/animations/garden_guard/s5/battle_support/%s.tres" % id) as SpriteFrames

	func actor_frames(id: String) -> SpriteFrames:
		return battle_frames(id)


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failures += 1
		push_error("S74_HARE_HOP " + label)


func travel(view: Actor, amount: float) -> void:
	view.position.x += amount
	var track := view.position
	view._process(1.0 / 60.0)
	check(view.position.is_equal_approx(track),"animation never moves actor/collision root")


func _ground_sample(view: Actor) -> Vector2:
	return view.position + view.hare_ground_shift


func verify(id: String) -> void:
	var view: Actor = Actor.new()
	root.add_child(view)
	view.setup(HareLibrary.new(),id,1.0,true)
	view.set_process(false)
	var native_frames := load("res://assets/animations/garden_guard/s5/battle_support/%s.tres" % id) as SpriteFrames
	check(view.hopping_hare and view.sprite.sprite_frames == native_frames,id + " uses the original, unmodified movement resource")
	var tex := native_frames.get_frame_texture(&"move",Actor.HARE_HOP_FRAME) as AtlasTexture
	check(tex != null and tex.atlas.resource_path.ends_with(id + "_move.png"),id + " uses the original movement pixels")
	view.set_pose("move")
	travel(view,0.0)
	var origin := view.position
	var peak := 0.0
	var grounded_samples := 0
	var moving_air_samples := 0
	var grounded_drift := 0.0
	var airborne_span := 0.0
	var previous := _ground_sample(view)
	var previous_air := view.hare_air
	var pre_compress := 0.0
	var land_compress := 0.0
	var touchdowns := 0
	for i in range(150):
		travel(view,.5)
		peak = maxf(peak,view.hare_air)
		var rendered := _ground_sample(view)
		var advance := rendered.x - previous.x
		if previous_air < .001 and view.hare_air < .001:
			grounded_samples += 1
			grounded_drift = maxf(grounded_drift,rendered.distance_to(previous))
		elif advance > .01:
			moving_air_samples += 1
			airborne_span += advance
		check(advance >= -.001 and rendered.x <= view.position.x + .001,id + " hop never slides backwards or ahead of the route sample")
		var phase := view.hare_travel / Actor.HARE_STRIDE
		var bottom := view.sprite.position.y + Actor.HARE_HOP_SOLE * view.sprite.scale.y
		var ground_y := 2.0 + view.hare_ground_shift.y
		check(absf(bottom - ground_y + view.hare_air) <= .025,id + " squash/lift pivots around the same sole")
		check(view.sprite.frame == Actor.HARE_HOP_FRAME and not view.sprite.is_playing(),id + " all four limbs retain the same original pose")
		var compression := 1.0-view.sprite.scale.y/view.sprite_factor
		if view.hare_air > .01:
			check(absf(compression) <= .001,id + " no deformation while airborne")
		elif phase < Actor.HARE_TAKEOFF:
			pre_compress = maxf(pre_compress,compression)
		elif phase >= Actor.HARE_TOUCHDOWN:
			land_compress = maxf(land_compress,compression)
		if previous_air > .01 and view.hare_air <= .01:
			touchdowns += 1
			check(advance < .28,id + " reaches the planted point without a hard velocity cut")
		previous = rendered
		previous_air = view.hare_air
	check(pre_compress > .10 and land_compress > .06 and land_compress < pre_compress,id + " visible prep squash and a smaller landing squash")
	check(touchdowns == 3, id + " measures three complete landing transitions")
	check(peak > Actor.HARE_LIFT * .90 and peak <= Actor.HARE_LIFT,id + " visible short leap")
	check(grounded_samples >= 45 and grounded_drift < .001,id + " absolute foot position is fixed on ground while route root moves")
	check(moving_air_samples >= 45 and airborne_span > 60.0,id + " forward translation happens during the leap")
	check(is_zero_approx(view.hare_air) and view.position.is_equal_approx(origin + Vector2(75,0)),id + " regains contact after each stride")

	travel(view,12.5)
	check(view.hare_air > Actor.HARE_LIFT * .90,id + " next hop apex")
	view.presentation_awake = false
	var paused_offset := view.sprite.position
	var paused_frame := view.sprite.frame
	for i in range(6):
		travel(view,0.0)
	check(view.sprite.position.is_equal_approx(paused_offset) and view.sprite.frame == paused_frame,id + " pause holds the same frame and arc")
	view.presentation_awake = true
	travel(view,2.5)
	check(not view.sprite.position.is_equal_approx(paused_offset),id + " resumes when travel resumes")
	view.set_pose("support_windup")
	travel(view,0.0)
	check(is_zero_approx(view.hare_air) and view.hare_ground_shift.is_zero_approx() and view.sprite.animation == &"support_windup",id + " casting pose cancels the hop")
	view.set_pose("move")
	var corner_anchor := _ground_sample(view)
	travel(view,2.0)
	view.position.y += 1.0
	travel(view,0.0)
	check(is_zero_approx(view.hare_air) and corner_anchor.is_equal_approx(_ground_sample(view)),id + " route heading change does not drag the planted feet")
	travel(view,9.5)
	check(view.hare_air > Actor.HARE_LIFT * .90,id + " can hop again after cast")
	var stop_anchor := _ground_sample(view)
	for i in range(9):
		travel(view,0.0)
	check(is_zero_approx(view.hare_air) and stop_anchor.is_equal_approx(_ground_sample(view)),id + " stopped leap lands vertically without visually gliding")
	travel(view,12.5)
	view.reduced_motion = true
	travel(view,2.5)
	check(is_zero_approx(view.hare_air) and view.hare_ground_shift.is_zero_approx() and view.sprite.frame == 0,id + " reduced motion stays planted")
	view.free()


func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	for id in ["wind_hare","wind_hare_twilight"]:
		verify(id)
	print("S74_HARE_HOP_RESULT ",checked," checks ",failures," failures")
	quit(int(failures > 0))
