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
	view.setup(HareLibrary.new(),id,.68,true)
	view.set_process(false)
	var native_frames := load("res://assets/animations/garden_guard/s5/battle_support/%s.tres" % id) as SpriteFrames
	check(view.hopping_hare and view.sprite.sprite_frames == native_frames,id + " uses the registered movement resource")
	var tex := native_frames.get_frame_texture(&"move",0) as AtlasTexture
	check(tex != null and tex.atlas.resource_path.ends_with(id + "_move.png"),id + " uses the registered move atlas")
	view.set_pose("move")
	travel(view,0.0)
	var origin := view.position
	var peak := 0.0
	var seen := {}
	var count := native_frames.get_frame_count(&"move")
	check(count == 42,id + " complete baked cycle")
	var atlas := tex.atlas.get_image()
	if atlas.is_compressed():
		atlas.decompress()
	var bottoms := []
	for i in count:
		var frame := native_frames.get_frame_texture(&"move",i) as AtlasTexture
		var rect := atlas.get_region(Rect2i(frame.region)).get_used_rect()
		bottoms.append(rect.end.y)
		check(rect.position.y > 0 and rect.end.y < 192 and rect.size.x > 70,id + " intact silhouette")
	check(bottoms[0] >= 154 and bottoms[19] < 140 and bottoms[32] >= 154,id + " feet leave and regain the ground")
	var touchdowns := 0
	var previous_air := 0.0
	for i in range(150):
		travel(view,.5)
		var index := view.sprite.frame
		seen[index] = true
		peak = maxf(peak,view.hare_air)
		check(index == roundi(view.hare_travel * count / Actor.HARE_STRIDE) % count and not view.sprite.is_playing(),id + " pose driven by distance")
		check(view.sprite.scale.is_equal_approx(Vector2.ONE * view.sprite_factor),id + " head keeps its proportions")
		check(is_equal_approx(view.sprite.position.y + Actor.HARE_HOP_SOLE * view.sprite.scale.y,2.0),id + " no second lift")
		if previous_air > .01 and view.hare_air <= .01:
			touchdowns += 1
		if view.hare_air < .001:
			var toe := _ground_sample(view).x - roundf(view.hare_travel * count / Actor.HARE_STRIDE) * Actor.HARE_STRIDE / count
			check(absf(toe - roundf(toe / Actor.HARE_STRIDE) * Actor.HARE_STRIDE) < .001,id + " cancels subframe drift on contact")
			check(bottoms[index] >= 153,id + " grounded pose has a planted paw")
		previous_air = view.hare_air
	check(seen.size() == count and touchdowns == 3,id + " three full strides")
	check(peak > Actor.HARE_LIFT * .90 and peak <= Actor.HARE_LIFT,id + " apex shadow")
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
	check(view.sprite.frame != paused_frame,id + " resumes when travel resumes")
	view.set_pose("support_windup")
	travel(view,0.0)
	check(is_zero_approx(view.hare_air) and view.hare_ground_shift.is_zero_approx() and view.sprite.animation == &"support_windup",id + " casting pose cancels the hop")
	view.set_pose("move")
	var corner_anchor := view.position
	travel(view,2.0)
	view.position.y += 1.0
	travel(view,0.0)
	check(is_zero_approx(view.hare_air) and _ground_sample(view).distance_to(corner_anchor + Vector2(2,1)) <= .31,id + " corner stays within half a frame of route")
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
	view.reduced_motion = false
	view.combat_speed = .5
	travel(view,6.25)
	check(view.sprite.frame == 11,id + " slowed movement uses actual distance")
	view.combat_speed = 0.0
	view.statuses.append("frozen")
	travel(view,0.0)
	check(view.sprite.frame == 0 and view.hare_air == 0,id + " freeze plants feet")
	view.statuses.clear()
	view.combat_speed = 1.0
	travel(view,12.5)
	view.set_pose("hurt")
	travel(view,0.0)
	check(view.sprite.animation == &"hurt" and view.sprite.is_playing() and view.hare_air == 0,id + " hurt interrupts hop")
	view.free()


func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	for id in ["wind_hare","wind_hare_twilight"]:
		verify(id)
	print("S74_HARE_HOP_RESULT ",checked," checks ",failures," failures")
	quit(int(failures > 0))
