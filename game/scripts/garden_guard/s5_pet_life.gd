extends Node2D

const CANVAS := Vector2i(236, 200)
const ORIGIN := Vector2(103, 169)
const Profiles = preload("res://scripts/garden_guard/s5_pet_profiles.gd")
const Prop = preload("res://scripts/garden_guard/s5_pet_prop.gd")
const Motion = preload("res://scripts/garden_guard/s5_pet_motion.gd")
const EFFECT_COLORS := {"leaf": Color("9dbb78"), "spore": Color("d6b580"), "mist": Color("d0ccc5"), "crumb": Color("c89b6f"), "chime": Color("c79957"), "pounce": Color("c69f89"), "ball": Color("dda869")}

var app: Node
var config: Dictionary
var record: Dictionary
var life: Dictionary
var actor: String
var motion: Node2D
var anchor: Vector2
var rng := RandomNumberGenerator.new()
var state := "idle"
var remaining := 0.0
var offset := 0.0
var target := 0.0
var target_side := 1.0
var speed := 0.0
var cooldowns := {}
var reward_cooldowns: Dictionary
var last_input := 100.0
var clock := 0.0
var performed_toy := false
var awaiting_nap := false
var effect := ""
var effect_time := 0.0
var memento_left := 0.0
var suspended := false
var focus_left := 0.0
var focus_deadline := 0
var focus_done := 0.0
var interactive_cooldown := 0.0
var food := {}
var item: Control
var furniture: Control
var interaction_id := ""
var temporary_toy_left := 0.0
var melody_time := 0.0
var melody_index := 6
var furniture_player: AudioStreamPlayer
var furniture_music := false
var furniture_note := 0
var furniture_note_wait := 0.0
var seat_lift := 0.0
var ground_depth := 0.0
var furniture_ready_at := 0.0
var entry_left := true
var furniture_entry := Vector2.ZERO
var transition_from := Vector2.ZERO
var transition_to := Vector2.ZERO
var transition_time := 0.0
var seat_layers := false
var rest_started_at := 0.0
var walk_around_furniture := false
var fit: Dictionary
const MELODY := [.83, 1.04, 1.24, 1.04, .93, .83]
var drag_tilt := 0.0
var facing := 0.0
var visual: Dictionary
var blink_left := 0.0
var meal_left := 0.0
var meal_origin := Vector2.ZERO
var scheduled := {}
var activity_seconds := {"quiet": 0.0, "subtle": 0.0, "explore": 0.0, "active": 0.0}
var activity_counts := {}
var autonomous_kind := ""
var last_autonomous := ""
var was_drawing := false
var personality: Dictionary
var desk_goal := Vector2.ZERO
var desk_route := Vector2.ZERO
var desk_position := Vector2.ZERO
var desk_speed := 0.0
var desk_seat_from := Vector2.ZERO
var desk_seat_to := Vector2.ZERO
var desk_lip: Sprite2D
var ball_followed := false
var desk_route_points: Array[Vector2] = []
var leaving_cushion := false
var desk_path_revision := 0

func has_clip(name: StringName, index: int = 0) -> bool:
	var frames: SpriteFrames = motion.body.sprite_frames
	return frames != null and frames.has_animation(name) and frames.get_frame_count(name) > index

func walk_clip() -> StringName:
	return &"walk_no_ball" if actor == "deepseek" else &"walk"

func walk_rate() -> float:
	return 8.0 if actor == "deepseek" else float(visual.walk_fps)

func can_walk() -> bool:
	return (has_clip(walk_clip(), 1) and walk_rate() > 0.0) or config.move == "float"

func sync_chicken_art(outfit: Dictionary) -> void:
	if actor != "deepseek":
		return
	var body: AnimatedSprite2D = motion.body
	var base: SpriteFrames = app.art.life_frames(actor)
	if outfit.is_empty() and body.sprite_frames == base:
		body.sprite_frames = app.art.chicken_desktop_frames()
		visual.eat_baked = has_clip(&"eat_no_ball")
		sync_body()
	elif not outfit.is_empty():
		if has_clip(&"walk_no_ball"):
			body.sprite_frames = base
		visual.eat_baked = false

func still(name: StringName, index: int) -> void:
	var body: AnimatedSprite2D = motion.body
	if not has_clip(name, index):
		return
	if body.animation != name:
		body.animation = name
	if body.is_playing():
		body.pause()
	if body.frame != index:
		body.set_frame_and_progress(index, 0.0)

func sync_body() -> void:
	var body: AnimatedSprite2D = motion.body
	var frames: SpriteFrames = body.sprite_frames
	var camp: Dictionary = app.model.state.camp
	var clip_name: StringName = camp.life_clip
	var eat_clip: StringName = &"eat_no_ball" if actor == "deepseek" else &"eat"
	var move_clip := walk_clip()
	var age: float = camp.life_elapsed
	var reduced: bool = app.model.state.settings.reduced_motion
	var anchor_y := 47.5 if body.scale.y < .5 else 48.0
	if clip_name == &"held":
		# Keep the same silhouette through pickup and release. The drag rig owns lift and tilt.
		still(&"idle", visual.idle)
	elif clip_name == &"wake" and not app.model.camp_goals.affection_pose.is_empty():
		# A greeting uses a light overlay. The exit-from-sleep pose belongs to actual waking.
		still(&"idle", visual.idle)
	elif seat_layers and state == "rest" and has_clip(&"sleep_loop"):
		if clock - rest_started_at < .18 and not reduced and has_clip(&"sleep_start"):
			still(&"sleep_start", 0)
		else:
			still(&"sleep_loop", 0)
	elif seat_layers and state == "leave_furniture" and remaining > float(fit.exit.x) - .10 and has_clip(&"sleep_start"):
		still(&"sleep_start", 0)
	elif state == "desk_eat" and has_clip(eat_clip):
		var phase := 7.0 - remaining
		var count := frames.get_frame_count(eat_clip)
		still(eat_clip, 0 if reduced else mini(count - 1, floori(fposmod(phase, 1.8) * frames.get_animation_speed(eat_clip) * .6)))
	elif state == "desk_sleep":
		still(&"sleep_loop", 0)
	elif state == "desk_wake" and has_clip(&"wake"):
		still(&"wake", 0 if reduced else mini(frames.get_frame_count(&"wake") - 1, floori((.75 - remaining) * 5.0)))
	elif not reduced and absf(speed) > 1.0 and walk_rate() > 0 and has_clip(move_clip, 1):
		if body.animation != move_clip or not body.is_playing():
			body.play(move_clip)
		body.speed_scale = walk_rate() / frames.get_animation_speed(move_clip) * clampf(absf(speed) / float(config.speed), .55, 1.25)
	elif clip_name == &"sleep_loop" or state in ["sleep", "rest"]:
		still(&"sleep_loop", 0)
	elif clip_name in [&"pet_start", &"pet_loop", &"pet_end", &"eat", &"sleep_start", &"wake"] and has_clip(eat_clip if clip_name == &"eat" else clip_name):
		var animation := eat_clip if clip_name == &"eat" else clip_name
		var count := frames.get_frame_count(animation)
		if actor == "deepseek" and clip_name == &"pet_loop":
			count = mini(count, 2)
		if actor == "deepseek" and clip_name == &"wake":
			count = mini(count, 3)
		var fps := frames.get_animation_speed(animation) * .7
		var frame := mini(count - 1, floori(age * fps))
		if clip_name == &"pet_loop":
			frame = mini(frame, 1)
		still(animation, (1 if clip_name == &"pet_loop" and count > 1 else 0) if reduced else frame)
	else:
		var index: int = visual.idle
		if state == "idle" and blink_left > 0 and not reduced:
			index = visual.blink
		still(&"idle", index)
	body.position.y = -anchor_y

func setup(controller: Node, sprite: AnimatedSprite2D, origin: Vector2) -> void:
	app = controller
	anchor = origin
	var camp: Dictionary = app.model.state.camp
	actor = camp.selected_companion_id
	var rewards: Dictionary = app.desktop_view.pet_reward_cooldowns
	if not rewards.has(actor):
		rewards[actor] = {}
	reward_cooldowns = rewards[actor]
	config = Profiles.ACTORS[actor].duplicate()
	personality = Profiles.PERSONALITY[actor]
	visual = Profiles.DESK_ART[actor].duplicate()
	fit = Profiles.FURNITURE_FIT[actor]
	config.breath = visual.breath
	config.period = visual.period
	Profiles.install(camp)
	life = camp.pet_life
	record = Profiles.actor_record(life, actor)
	rng.randomize()
	motion = Motion.new()
	motion.name = "PetRoot"
	add_child(motion)
	motion.setup(sprite)
	motion.position = anchor
	desk_lip = Sprite2D.new()
	desk_lip.texture = app.art.texture("s5_pet_cushion_front")
	desk_lip.centered = false
	desk_lip.z_index = 2
	desk_lip.hide()
	add_child(desk_lip)
	sprite.position = Vector2(0, -48)
	furniture_player = AudioStreamPlayer.new()
	furniture_player.name = "FurnitureMelody"
	add_child(furniture_player)
	sync_body()
	remaining = idle_span()
	reset_schedule()
	if not life.toy.is_empty():
		show_toy(life.toy, life.toy_x, false)

func idle_span() -> float:
	var span: Vector2 = personality.idle
	return rng.randf_range(span.x, span.y) * sqrt(float(Profiles.TEMPO[life.activity]))
	
func foot() -> Vector2:
	return anchor + Vector2(offset, ground_depth + seat_lift)


func reset_schedule() -> void:
	for kind in Profiles.INTERVALS:
		schedule(kind)

func schedule(kind: String, recently_used: bool = false) -> void:
	var span: Vector2 = Profiles.INTERVALS[kind]
	var tempo: float = Profiles.TEMPO[life.activity]
	if kind == "blink":
		tempo = clampf(float(visual.tempo), .9, 1.1)
	else:
		tempo *= float(visual.tempo)
		if kind == "walk":
			tempo /= personality.walk
		elif kind == "rest":
			tempo /= personality.sleep
		elif kind == "special":
			tempo /= personality.special
	scheduled[kind] = clock + rng.randf_range(span.x, span.y) * tempo * (1.15 if recently_used else 1.0)

func set_activity(id: String) -> void:
	if not Profiles.ACTIVITY.has(id):
		return
	life.activity = id
	reset_schedule()
	if state == "idle":
		remaining = idle_span()
	app.commit("", "")

func activity_group(kind: String) -> String:
	match kind:
		"blink": return "subtle"
		"walk", "toy", "furniture": return "explore"
		"special": return "active"
		_: return "quiet"

func activity_snapshot() -> Dictionary:
	return {"seconds": activity_seconds.duplicate(), "counts": activity_counts.duplicate()}

func is_due(kind: String) -> bool:
	if clock < float(scheduled.get(kind, INF)):
		return false
	var group := activity_group(kind)
	if group == "quiet":
		return true
	var total := 0.0
	for value in activity_seconds.values():
		total += float(value)
	var factor := 1.3 if life.activity == "lively" else 1.0
	return float(activity_seconds[group]) < maxf(1.0, total * float(Profiles.TIME_BUDGET[group]) * factor)

func feedback(kind: String) -> void:
	effect = kind
	effect_time = .86

func enter(next: String, duration: float) -> void:
	state = next
	remaining = duration

func idle(delay: float = -1.0) -> void:
	if delay < 0.0:
		delay = idle_span()
	end_desk_visit()
	autonomous_kind = ""
	interaction_id = ""
	walk_around_furniture = false
	if is_instance_valid(furniture) and furniture.furniture_state == Prop.FurnitureState.OCCUPIED:
		furniture.furniture_state = Prop.FurnitureState.PLACED
	speed = 0.0
	enter("idle", delay)

func interrupt(discard_food: bool = true) -> void:
	if discard_food:
		food.clear()
		meal_left = 0.0
	effect_time = 0.0
	blink_left = 0.0
	target = offset
	last_input = 0.0
	var was_on_pad := seat_layers or seat_lift < -.1
	idle()
	if was_on_pad and not state_is_disembarking():
		start_disembark()

func state_is_disembarking() -> bool:
	return transition_time > 0.0 and not seat_layers

func active() -> bool:
	var camp: Dictionary = app.model.state.camp
	if camp.sleep:
		return false
	# Legacy affection greetings can start on an idle clip during an approach.
	# Finish the already accepted interaction while that visual plays.
	var greeting: String = app.model.camp_goals.affection_pose
	return camp.life_clip == "idle" or (not greeting.is_empty() and state in ["approach_food", "approach_toy", "approach_furniture", "play"])

func advance(dt: float, motion_locked: bool, hidden: bool) -> void:
	if focus_deadline > 0:
		focus_left = maxf(0.0, (focus_deadline - Time.get_ticks_msec()) / 1000.0)
		if focus_left == 0 and not hidden:
			focus_deadline = 0
			focus_done = 5.0
	if hidden:
		if not suspended:
			interrupt()
			stop_furniture_music()
		suspended = true
		return
	suspended = false
	clock += dt
	focus_done = maxf(0, focus_done - dt)
	interactive_cooldown = maxf(0, interactive_cooldown - dt)
	effect_time = maxf(0, effect_time - dt)
	memento_left = maxf(0, memento_left - dt)
	blink_left = maxf(0, blink_left - dt)
	meal_left = maxf(0, meal_left - dt)
	last_input += dt
	var camp: Dictionary = app.model.state.camp
	var reduced: bool = app.model.state.settings.reduced_motion
	if state.begins_with("desk_") and (state != "desk_wake" or not interaction_id.is_empty()) and not app.pet_can_roam():
		idle()
	if not motion_locked:
		update_props(dt)
		if state_is_disembarking():
			advance_disembark(dt)
		elif active() and not props_block_autonomy():
			if state == "stroke":
				idle(remaining)
			if (state == "idle" and last_input > .5) or not autonomous_kind.is_empty():
				var group := "quiet" if state in ["rest", "sleep", "desk_sleep"] else activity_group("blink" if blink_left > 0 else autonomous_kind)
				activity_seconds[group] += dt
			if state != "idle" or not motion.falling:
				update_behavior(dt)
		elif camp.sleep:
			activity_seconds.quiet += dt
		elif not active() and state not in ["idle", "stroke"]:
			interrupt()
		if state == "idle" and not reduced and last_input > .5 and active() and is_due("blink") and int(visual.blink) >= 0 and has_clip(&"idle", visual.blink):
			blink_left = .14
			schedule("blink")
			activity_counts.blink = int(activity_counts.get("blink", 0)) + 1
	if not seat_layers and not state_is_disembarking() and not motion_locked:
		var depth := 0.0
		if is_instance_valid(furniture) and not furniture_captured() and (walk_around_furniture or furniture_lane().has_point(anchor + Vector2(offset, 0))):
			depth = front_ground_depth()
		ground_depth = move_toward(ground_depth, depth, dt * 52.0)
	update_furniture_render()
	sync_body()
	var calm: bool = motion.body.animation in [&"idle", &"sleep_loop"] and camp.life_clip not in ["held", "land", "eat"]
	motion.tilt = drag_tilt if camp.life_clip == "held" else 0.0
	motion.advance(dt, config, foot(), calm and absf(speed) < 1.0, reduced, camp.life_clip == "held", seat_layers or desk_lip.visible)
	var drawing := effect_time > 0.0 or focus_done > 0.0 or memento_left > 0.0 or not food.is_empty()
	if drawing or was_drawing:
		queue_redraw()
	was_drawing = drawing

func update_behavior(dt: float) -> void:
	remaining -= dt
	if state.begins_with("desk_"):
		update_desk_visit(dt)
		return
	match state:
		"enter_furniture", "leave_furniture":
			advance_cushion_transition()
			return
		"walk", "approach_food", "approach_toy", "approach_furniture":
			if remaining < 0:
				food.clear()
				idle()
			elif travel(dt):
				arrive()
			return
		"play":
			if remaining > 0:
				engage_toy(dt)
				return
		_:
			if remaining > 0:
				return
	if state == "sleep" or (state == "rest" and not seat_layers):
		enter("desk_wake", .75)
		return
	if state == "rest" and seat_layers:
		start_cushion_transition(false)
		return
	if state != "idle":
		idle()
		return
	choose()

func choose() -> void:
	var free: bool = life.mode == "free" and life.activity != "quiet" and not app.model.state.settings.reduced_motion
	var walking := can_walk()
	var candidates: Array[String] = []
	var desk_id := preferred_desk_piece(walking) if app.pet_can_roam() else ""
	if free and walking and app.pet_can_roam():
		candidates.append("walk")
		if is_instance_valid(item) and not item.grabbed:
			candidates.append("toy")
	if free and (not desk_id.is_empty() or (walking and app.pet_can_roam() and can_use_furniture())):
		candidates.append("furniture")
	if free and last_autonomous != "special" and visual.get("auto_special", false):
		candidates.append("special")
	if not desk_id.is_empty() and desk_id == "cushion" and life.mode == "rest" and "furniture" not in candidates:
		candidates.append("furniture")
	if awaiting_nap or life.mode != "focus":
		candidates.append("rest")
	var eligible := candidates.filter(func(kind: String): return is_due(kind))
	if eligible.is_empty():
		idle(rng.randf_range(1.5, 4.0))
		return
	if eligible.size() > 1:
		eligible.erase(last_autonomous)
	var choice: String = eligible[rng.randi_range(0, eligible.size() - 1)]
	schedule(choice, choice == last_autonomous)
	last_autonomous = choice
	match choice:
		"walk":
			var from: Vector2 = app.desktop_foot()
			var direction := -1.0 if rng.randf() < .5 else 1.0
			var delta: Vector2 = Vector2(direction * rng.randf_range(36.0, 88.0), rng.randf_range(-14.0, 14.0)) * app.desktop_view.window_factor()
			if app.pet_can_reach(from + delta):
				start_desk_walk(from + delta)
			elif app.pet_can_reach(from - delta):
				start_desk_walk(from - delta)
		"toy": begin_toy()
		"furniture":
			if desk_id.is_empty():
				begin_furniture()
			else:
				begin_desk_visit(desk_id)
		"special": special(false)
		"rest":
			enter("rest", rng.randf_range(48.0, 92.0) * personality.sleep)
			if awaiting_nap:
				discover("nap")
				awaiting_nap = false
	if state == "idle":
		return
	autonomous_kind = choice
	activity_counts[choice] = int(activity_counts.get(choice, 0)) + 1

func travel(dt: float) -> bool:
	if state == "approach_toy":
		if not is_instance_valid(item):
			idle()
			return false
		var gap := float(visual.clearance)
		if item.id in ["leaf", "feather"]:
			gap = maxf(float(fit.footprint) * .5 + 8.0, absf(visual.paw.x) + item.size.x * .35)
			var separation: float = item.center().x - foot().x
			if absf(separation) > gap:
				target_side = signf(separation)
		target = clampf(item.center().x - anchor.x - target_side * gap, -43.0, 56.0)
	if is_instance_valid(furniture) and ground_depth < front_ground_depth() - .1 and (walk_around_furniture or furniture_lane().has_point(anchor + Vector2(offset, 0))):
		speed = 0.0
		return false
	var destination := ground_destination()
	if state in ["approach_food", "approach_toy"] and not is_equal_approx(destination, target):
		walk_around_furniture = true
		speed = 0.0
		return false
	var distance := destination - offset
	if absf(distance) < .25:
		offset = destination
		speed = 0
		if state == "approach_furniture" and furniture_entry.y == anchor.y and ground_depth > .1:
			walk_around_furniture = false
			return false
		if not is_equal_approx(target, destination) and state != "walk":
			idle()
			return false
		return true
	if signf(distance) != facing:
		facing = signf(distance)
		speed = 0
		cooldowns["turn"] = clock + (.22 if actor == "longneck" else .11)
	if clock < float(cooldowns.get("turn", 0.0)):
		return false
	var pace: float = minf(config.speed * (1.25 if state == "approach_toy" else 1.0), maxf(5, absf(distance) * 4.5))
	speed = move_toward(speed, signf(distance) * pace, dt * 90.0)
	offset = move_toward(offset, destination, absf(speed) * dt)
	return false

func furniture_lane() -> Rect2:
	var radius := float(fit.footprint) * .5
	var area: Rect2 = furniture.occupancy_area()
	return area.grow_individual(radius, 0.0, radius, 0.0)

func front_ground_depth() -> float:
	return maxf(12.0, furniture.occupancy_area().end.y - anchor.y + 7.0)

func ground_destination() -> float:
	if not is_instance_valid(furniture) or ground_depth >= front_ground_depth() - .1:
		return target
	var lane := furniture_lane()
	var x := anchor.x + offset
	if lane.has_point(Vector2(x, anchor.y)):
		return offset
	if x <= lane.position.x:
		return minf(target, lane.position.x - anchor.x - .1)
	if x >= lane.end.x:
		return maxf(target, lane.end.x - anchor.x + .1)
	return target

func prop_target(x: float, gap: float = -1.0) -> float:
	var clearance := float(visual.clearance) if gap < 0.0 else gap
	var relative := x - anchor.x
	return clampf(relative + (clearance if x < foot().x else -clearance), -43, 56)

func arrive() -> void:
	match state:
		"approach_food": finish_food()
		"approach_toy": finish_toy()
		"approach_furniture":
			if interaction_id == "cushion":
				start_cushion_transition(true)
			else:
				use_furniture()
		_: idle()

func discover(event: String) -> void:
	if Profiles.discover(record, event):
		app.request_save()

func special(manual: bool = true) -> void:
	interrupt()
	app.model.state.camp.sleep = false
	app.model.camp_goals.animate("idle")
	enter("special", 1.15)
	feedback(config.effect)
	if manual:
		discover("special")
	if manual and actor == "bell":
		chime()
	if config.effect == "ball" and not is_instance_valid(item):
		show_toy("bell_ball", .8, false)
		temporary_toy_left = 3.0
		item.activate()
	
func chime() -> void:
	if life.mode == "free":
		app.audio.sound("bell_chime", false)

func poke() -> void:
	interrupt()
	var again := interactive_cooldown > 0
	interactive_cooldown = .28
	enter("surprise", .48)
	if not again:
		feedback(config.effect if actor in ["mushroom", "fog", "healer", "bell"] else "curious")
		if actor == "bell":
			chime()

func can_reward(kind: String, seconds: int) -> bool:
	var now := Time.get_ticks_msec()
	if now < int(reward_cooldowns.get(kind, 0)):
		return false
	reward_cooldowns[kind] = now + seconds * 1000
	return true

func stroked() -> void:
	interrupt()
	state = "stroke"
	record.mood = minf(100, record.mood + 5.0)
	if can_reward("stroke", 20):
		Profiles.reward(record, "stroke")

func released() -> void:
	motion.falling = true
	motion.lift = maxf(8.0, motion.lift)
	motion.fall_speed = 0.0
	drag_tilt = 0.0
	idle()

func offer_food(id: String, at: Vector2) -> void:
	if app.store.blocked or app.save_failure or not app.desktop_view.food_available(id):
		return
	interrupt()
	app.model.state.camp.sleep = false
	app.model.camp_goals.animate("idle")
	at = at.clamp(Vector2(17, anchor.y - 16), Vector2(219, anchor.y - 4))
	food = {"id": id, "at": at}
	target = prop_target(at.x)
	enter("approach_food", 7.0)

func finish_food() -> void:
	var id: String = food.get("id", "")
	if not id.is_empty():
		app.desktop_view.feed_selected(id)
	food.clear()
	idle()

func food_contact() -> Vector2:
	var mouth: Vector2 = config.mouth
	if motion.body.flip_h:
		mouth.x = -mouth.x
	return foot() + mouth

func fed(id: String) -> void:
	var contact := food_contact()
	meal_origin = food.get("at", contact + Vector2(20 if contact.x < 192 else -20, 22))
	interrupt()
	meal_left = .96

	var favorite: bool = id == config.food or id == app.model.s5.favorite_meals.get(actor, "")
	record.fullness = minf(100.0, record.fullness + (9.0 if id == "snack" else 24.0 if favorite else 17.0))
	record.mood = minf(100, record.mood + (12.0 if favorite else 5.0))
	if id != "snack":
		discover("meal")
	if id != "snack" and can_reward("food", 30):
		Profiles.reward(record, "favorite" if favorite else "meal")
	elif favorite:
		discover("favorite")

func show_memento() -> void:
	if record.bond >= Profiles.BOND_MEMENTO:
		memento_left = 8.0
		discover("memento")

func _draw() -> void:
	var p := foot()
	if memento_left > 0:
		var texture: Texture2D = app.art.texture("heart_icon")
		draw_texture_rect(texture, Rect2(p + Vector2(35, -108), Vector2(21, 21)), false)
	var font: Font = app.ui_theme.default_font
	if focus_done > 0:
		draw_string(font, p + Vector2(-50, -112), "专注时间到", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("785d44"))
	if effect_time > 0 and EFFECT_COLORS.has(effect):
		var age := .86 - effect_time
		var reduced: bool = app.model.state.settings.reduced_motion
		for i in 5:
			var color: Color = EFFECT_COLORS[effect]
			color.a = .73 * smoothstep(0.0, .4, effect_time)
			var shift := Vector2((i - 2) * (7 + age * 8), -abs(i - 2) * 3 - age * 15)
			draw_circle(p + Vector2(22, config.head - 5) + (Vector2(i * 5, 0) if reduced else shift), 2.1 if effect != "mist" else 4.2, color, true, -1, true)
	if effect_time > 0 and effect == "curious":
		draw_string(font, p + Vector2(30, -103), "？", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("937454"))
	if not food.is_empty():
		var texture: Texture2D = app.art.texture(app.desktop_view.food_alias(food.id))
		if texture != null:
			draw_texture_rect(texture, Rect2(food.at - Vector2(9, 9), Vector2(18, 18)), false)


func show_toy(id: String, normalized: float = .16, save_placement: bool = true) -> void:
	if save_placement:
		if id != "leaf" and id not in app.model.state.camp.companion_affection.toys:
			return
		interrupt()
		app.model.state.camp.sleep = false
		app.model.camp_goals.animate("idle")
	detach_prop(item)
	temporary_toy_left = 0.0
	item = Prop.new()
	item.name = "DeskToy"
	add_child(item)
	item.setup(self, id, normalized * CANVAS.x)
	if save_placement:
		remember_prop(false)
		if id in ["leaf", "feather"]:
			begin_toy()

func show_furniture(id: String, normalized: float = .88, save_placement: bool = true) -> void:
	if id not in life.furniture or not Profiles.FURNITURE_ART.has(id):
		return
	if furniture_captured():
		return
	if save_placement:
		interrupt()
	stop_furniture_music()
	detach_prop(furniture)
	furniture = Prop.new()
	furniture.name = "DeskFurniture"
	add_child(furniture)
	furniture.setup(self, id, normalized * CANVAS.x, true)
	if save_placement:
		remember_prop(true)

func detach_prop(prop: Control) -> void:
	if is_instance_valid(prop):
		prop.hide()
		prop.queue_free()

func remember_prop(fixed: bool) -> void:
	if fixed:
		life.placed = furniture.id
		life.furniture_x = furniture.center().x / float(CANVAS.x)
	else:
		life.toy = "" if item.id == "leaf" else item.id
		life.toy_x = item.center().x / float(CANVAS.x)
	app.request_save()
	app.update_passthrough()

func remove_prop(fixed: bool) -> void:
	if fixed and furniture_captured():
		return
	interrupt()
	if fixed:
		stop_furniture_music()
		if is_instance_valid(furniture):
			furniture.furniture_state = Prop.FurnitureState.STORED
		detach_prop(furniture)
		furniture = null
		life.placed = ""
	else:
		detach_prop(item)
		item = null
		life.toy = ""
		melody_index = MELODY.size()
	app.request_save()
	app.update_passthrough()

func update_props(dt: float) -> void:
	if is_instance_valid(furniture):
		furniture.advance(dt, app.model.state.settings.reduced_motion)
	update_furniture_music(dt)
	if not is_instance_valid(item):
		update_melody(dt)
		return
	if not item.grabbed and temporary_toy_left > 0:
		temporary_toy_left = maxf(0.0, temporary_toy_left - dt)
		if temporary_toy_left == 0.0:
			detach_prop(item)
			item = null
			return
	var before: Vector2 = item.position
	item.advance(dt, app.model.state.settings.reduced_motion)
	if before != item.position and item.id == life.toy:
		life.toy_x = item.center().x / float(CANVAS.x)
	update_melody(dt)

func begin_toy() -> void:
	if not is_instance_valid(item):
		idle()
		return
	if app.position_locked() or app.position_range() == "fixed":
		idle()
		return
	app.model.state.camp.sleep = false
	if not active():
		app.model.camp_goals.animate("idle")
	interaction_id = item.id
	target_side = -1.0 if item.center().x < foot().x else 1.0
	target = prop_target(item.center().x)
	enter("approach_toy", 7.0)

func track_feather() -> void:
	if state != "approach_toy" or interaction_id != item.id:
		begin_toy()

func finish_toy() -> void:
	if not is_instance_valid(item) or interaction_id != item.id:
		idle()
		return
	enter("play", 2.5)
	if item.id in ["pinwheel", "bubbles"] and not item.grabbed:
		item.activate()
	if item.id == "leaf":
		app.model.camp_goals.record_experience(actor, "leaf")
		app.request_save()
	performed_toy = false
	awaiting_nap = true

func engage_toy(_dt: float) -> void:
	if not is_instance_valid(item) or interaction_id != item.id:
		idle()
		return
	var id: String = item.id
	var paw := foot() + Vector2(signf(item.center().x - foot().x) * absf(visual.paw.x), visual.paw.y)
	if performed_toy:
		return
	performed_toy = true
	if id == "bubbles" and item.pop_nearest():
		discover("bubbles")
	elif id in ["bell_ball", "yarn"] and not item.grabbed and absf(paw.x - item.center().x) < 34.0:
		item.velocity = Vector2(66.0 * signf(item.center().x - foot().x), -44.0 if id == "bell_ball" else -22.0)
		if id == "bell_ball" and actor == "bell":
			chime()

	record.energy = maxf(0, record.energy - 2.0)
	record.mood = minf(100, record.mood + (9.0 if id == config.toy else 5.0))
	if id == config.toy:
		discover("toy:" + id)
	if can_reward("toy", 32):
		Profiles.reward(record, "toy")
		app.request_save()

func props_block_autonomy() -> bool:
	return furniture_captured() or (is_instance_valid(item) and item.grabbed and item.id not in ["leaf", "feather"])

func furniture_captured() -> bool:
	return is_instance_valid(furniture) and furniture.grabbed

func hide_prop_hints() -> void:
	for prop in [item, furniture]:
		if is_instance_valid(prop):
			prop.hide_hint()

func cancel_furniture_drag() -> void:
	if furniture_captured():
		furniture.finish_furniture_gesture(true)

func interrupt_furniture_for_drag() -> void:
	interrupt()
	stop_furniture_music()

func settle_furniture() -> void:
	furniture_ready_at = clock + rng.randf_range(8.0, 15.0)
	remember_prop(true)

func can_use_furniture(manual: bool = false) -> bool:
	if not is_instance_valid(furniture) or furniture_captured() or furniture.furniture_state != Prop.FurnitureState.PLACED:
		return false
	return manual or (clock >= furniture_ready_at and (life.mode == "free" or (life.mode == "rest" and furniture.id == "cushion")))

func begin_furniture(manual: bool = false) -> void:
	if not can_use_furniture(manual):
		return
	var radius := float(fit.footprint) * .5 + 2.0
	if furniture.id != "cushion":
		radius = maxf(radius, float(visual.clearance) - 5.0)
	var left_entry: Vector2 = furniture.entry_anchor(true, radius)
	var right_entry: Vector2 = furniture.entry_anchor(false, radius)
	var body_margin := float(fit.body.x) * .5 + 4.0
	var can_go_left := left_entry.x >= body_margin
	var can_go_right := right_entry.x <= CANVAS.x - body_margin
	var x := foot().x
	if can_go_left != can_go_right:
		entry_left = can_go_left
	else:
		entry_left = x <= furniture.ground_anchor().x
	interrupt()
	app.model.state.camp.sleep = false
	app.model.camp_goals.animate("idle")
	interaction_id = furniture.id
	furniture_entry = left_entry if entry_left else right_entry
	if not can_go_left and not can_go_right:
		furniture_entry.x = clampf(furniture_entry.x, body_margin, CANVAS.x - body_margin)
		furniture_entry.y += front_ground_depth()
	target = furniture_entry.x - anchor.x
	# When the furniture was set down over the pet, approach in front of the
	# footprint. The front lane also connects two sides when one is offscreen.
	var lane := furniture_lane()
	var side_blocked := (x < lane.position.x and not entry_left) or (x >= lane.end.x and entry_left)
	walk_around_furniture = side_blocked or furniture_entry.y > anchor.y
	enter("approach_furniture", 12.0)

func use_furniture() -> void:
	if not is_instance_valid(furniture) or furniture_captured() or interaction_id != furniture.id:
		idle()
		return
	var spec: Dictionary = Profiles.FURNITURE[interaction_id]
	furniture.furniture_state = Prop.FurnitureState.OCCUPIED
	rest_started_at = clock
	var rest_seconds := lerpf(60.0, 180.0, clampf((100.0 - float(record.energy)) / 115.0 + .12 * float(visual.tempo), 0.0, 1.0))
	enter(spec.action, rest_seconds if interaction_id == "cushion" else spec.time)
	discover("furniture")
	if can_reward("furniture", 45):
		Profiles.reward(record, "furniture")
		app.request_save()
	if interaction_id == config.furniture:
		discover("furniture:" + interaction_id)
	if interaction_id == "cushion" and awaiting_nap:
		discover("nap")
		awaiting_nap = false
	if interaction_id == "plant" and rng.randf() < .20:
		feedback("curious")

func start_cushion_transition(boarding: bool) -> void:
	var arc: Vector2 = fit.arc if boarding else fit.exit
	transition_from = foot()
	transition_to = furniture.seat_anchor() if boarding else furniture_entry
	seat_layers = true
	ground_depth = 0.0
	seat_lift = transition_from.y - anchor.y
	speed = 0.0
	transition_time = arc.x + (.22 if boarding else 0.0)
	enter("enter_furniture" if boarding else "leave_furniture", transition_time)

func advance_cushion_transition() -> void:
	var boarding := state == "enter_furniture"
	var arc: Vector2 = fit.arc if boarding else fit.exit
	var t := clampf(1.0 - remaining / arc.x, 0.0, 1.0)
	var phase := smoothstep(0.0 if not boarding else .14, .93, t)
	var point := transition_from.lerp(transition_to, phase)
	var height := arc.y * (0.65 if app.model.state.settings.reduced_motion else 1.0)
	point.y -= sin(PI * smoothstep(0.0, 1.0, t)) * height
	point.y = maxf(point.y, float(fit.body.y) + 7.0)
	if boarding and remaining >= arc.x and actor != "fog" and not app.model.state.settings.reduced_motion:
		var preparation := clampf(1.0 - (remaining - arc.x) / .12, 0.0, 1.0)
		point.y += sin(PI * preparation) * 1.8
	offset = point.x - anchor.x
	seat_lift = point.y - anchor.y
	if remaining > 0.0:
		return
	transition_time = 0.0
	if boarding:
		furniture.land_on_cushion()
		use_furniture()
	else:
		seat_layers = false
		seat_lift = 0.0
		ground_depth = transition_to.y - anchor.y
		idle()

func start_disembark() -> void:
	transition_from = foot()
	var side := -1.0 if entry_left else 1.0
	transition_to = Vector2(clampf(transition_from.x + side * 12.0, fit.body.x * .5 + 4.0, CANVAS.x - fit.body.x * .5 - 4.0), anchor.y + 13.0)
	transition_time = .24
	seat_layers = false
	ground_depth = 0.0
	seat_lift = transition_from.y - anchor.y

func advance_disembark(dt: float) -> void:
	transition_time = maxf(0.0, transition_time - dt)
	var t := smoothstep(0.0, 1.0, 1.0 - transition_time / .24)
	var point := transition_from.lerp(transition_to, t)
	offset = point.x - anchor.x
	ground_depth = (transition_to.y - anchor.y) * t
	seat_lift = point.y - anchor.y - ground_depth

func update_furniture_render() -> void:
	var contact := 0.0
	motion.z_index = 0
	if is_instance_valid(furniture):
		# Furniture layers share a local stack. Grounded pets sort by depth.
		motion.z_index = 3 if foot().y >= furniture.ground_anchor().y or state_is_disembarking() else -1
		if seat_layers:
			# Cross the front lip only after lifting clear of it. Keep one
			# depth switch on each path, including the wide front approach.
			var above_lip := true
			if state == "enter_furniture":
				var clear_at := .58 if furniture_entry.y > anchor.y else .48
				above_lip = remaining <= float(fit.arc.x) * (1.0 - clear_at)
			elif state == "leave_furniture":
				above_lip = remaining > float(fit.exit.x) * .55
			motion.z_index = 1 if above_lip else 3
			var surface: Vector2 = furniture.seat_anchor()
			var shadow_point := surface + Vector2(0, 1)
			if state == "rest":
				seat_lift = surface.y - anchor.y + (1.0 - furniture.back.scale.y) * (anchor.y - surface.y)
			contact = (1.0 - smoothstep(1.0, 14.0, absf(foot().y - surface.y))) * (1.0 - smoothstep(16.0, 42.0, absf(foot().x - surface.x)))
			motion.contact_offset = Vector2(0.0, shadow_point.y - foot().y)
			motion.contact_width = fit.shadow
	motion.contact_alpha = contact
	var entry_depth := furniture_entry.y - anchor.y if seat_layers else 0.0
	motion.ground_shadow_offset = Vector2(0.0, entry_depth - seat_lift)
	motion.ground_shadow_alpha = 1.0 - contact
	motion.draw_shadow = contact < .98

func stop_furniture_music() -> void:
	furniture_music = false
	if is_instance_valid(furniture_player):
		furniture_player.stop()
	if is_instance_valid(furniture):
		furniture.music_note = 0
		furniture.queue_redraw()

func toggle_furniture_music() -> void:
	if furniture_music:
		stop_furniture_music()
	else:
		furniture_music = true
		furniture_note = 0
		furniture_note_wait = 0
		begin_furniture(true)

func update_furniture_music(dt: float) -> void:
	if not furniture_music:
		return
	if app.audio.desktop_mute or app.audio.volume <= 0.0 or app.model.state.settings.camp_mute:
		furniture_player.stop()
	furniture_note_wait -= dt
	if furniture_note_wait > 0.0:
		return
	if furniture_note >= MELODY.size():
		stop_furniture_music()
		return
	if is_instance_valid(furniture) and furniture_note in [0, 3]:
		furniture.show_note()
	if DisplayServer.get_name() != "headless" and not app.audio.desktop_mute and not app.model.state.settings.camp_mute and app.audio.volume > 0.0:
		app.audio.play_effect(furniture_player, preload("res://assets/audio/s3/bell_chime.wav"), MELODY[furniture_note], .21)
	furniture_note += 1
	furniture_note_wait = .58

func toggle_toy_melody() -> void:
	if melody_index < MELODY.size():
		melody_index = MELODY.size()
	else:
		play_melody()

func play_melody() -> void:
	if life.mode == "free" and melody_index >= MELODY.size():
		melody_index = 0
		melody_time = 0

func update_melody(dt: float) -> void:
	if melody_index >= MELODY.size():
		return
	if life.mode != "free":
		melody_index = MELODY.size()
		return
	melody_time -= dt
	if melody_time <= 0:
		app.audio.companion_note(preload("res://assets/audio/s3/bell_chime.wav"), MELODY[melody_index])
		melody_index += 1
		melody_time = .39

func set_mode(id: String) -> void:
	if not Profiles.MODES.has(id):
		return
	life.mode = id
	focus_left = 0
	focus_deadline = 0
	focus_done = 0
	interrupt()
	if id == "rest":
		if app.desk_furniture.available("cushion", true) and desk_entry("cushion").is_finite():
			begin_desk_visit("cushion", true)
		elif can_use_furniture(true):
			begin_furniture(true)
		if state == "idle":
			enter("sleep", 75.0 * personality.sleep)
	app.commit("", "")

func start_focus(minutes: int) -> void:
	set_mode("focus")
	focus_left = clampi(minutes, 1, 90) * 60
	focus_deadline = Time.get_ticks_msec() + roundi(focus_left * 1000)

func prop_at(at: Vector2) -> bool:
	return (is_instance_valid(item) and item.interaction_area().has_point(at)) or (is_instance_valid(furniture) and furniture.interaction_area().has_point(at))

func prop_bounds() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if is_instance_valid(item):
		var rect: Rect2 = item.get_rect()
		if item.id == "bubbles":
			rect = rect.grow_individual(8, 30, 8, 0)
		result.append(rect)
	if is_instance_valid(furniture):
		result.append(furniture.get_rect().grow_individual(0, 13, 0, 0).expand(furniture.shadow_anchor()))
	for prop in [item, furniture]:
		if is_instance_valid(prop):
			var hint_rect: Rect2 = prop.hint_bounds()
			if hint_rect.has_area():
				result.append(hint_rect)
	if desk_lip.visible:
		var footprint := Rect2(desk_lip.position, desk_lip.texture.get_size() * desk_lip.scale)
		result.append(footprint.intersection(Rect2(Vector2.ZERO, Vector2(CANVAS))))
	return result

func desk_entry(id: String) -> Vector2:
	var bounds: Rect2 = app.desk_furniture.bounds(id)
	var from: Vector2 = app.desktop_foot()
	var margin: float = (float(fit.footprint) * .5 + 5.0) * app.desktop_view.window_factor()
	var floor_y := bounds.position.y + bounds.size.y * .9
	var left := Vector2(bounds.position.x - margin, floor_y)
	var right := Vector2(bounds.end.x + margin, floor_y)
	if from.distance_squared_to(left) > from.distance_squared_to(right):
		var swap := left
		left = right
		right = swap
	for point in [left, right, Vector2(bounds.get_center().x, bounds.end.y + margin)]:
		if app.pet_can_reach(point):
			return point
	return Vector2.INF

func preferred_desk_piece(walking: bool) -> String:
	var selected := ""
	var total := 0.0
	for id: String in app.desk_furniture.windows:
		if not app.desk_furniture.available(id, false) or (life.mode == "rest" and id != "cushion"):
			continue
		var point := desk_entry(id)
		if not point.is_finite() or app.desktop_foot().distance_to(point) > (280.0 if walking else 10.0) * app.desktop_view.window_factor():
			continue
		if not walking and id == "cushion":
			continue
		var weight := 4.0 if id == personality.prop else 1.0
		total += weight
		if rng.randf() * total < weight:
			selected = id
	return selected

func begin_desk_visit(id: String, manual: bool = false) -> void:
	if not app.pet_can_roam() or not app.desk_furniture.available(id, manual):
		return
	var point := desk_entry(id)
	if not point.is_finite():
		return
	var walking := can_walk()
	if not walking and app.desktop_foot().distance_to(point) > 10.0 * app.desktop_view.window_factor():
		return
	interrupt()
	app.model.state.camp.sleep = false
	app.model.camp_goals.animate("idle")
	interaction_id = id
	ball_followed = false
	if walking:
		start_desk_walk(point)
	elif id != "cushion":
		arrive_at_desk_piece()
	else:
		idle()

func start_desk_walk(point: Vector2) -> void:
	desk_position = app.desktop_foot()
	desk_goal = point
	desk_speed = 0.0
	desk_path_revision = app.desk_furniture.layout_revision
	desk_route_points = desktop_path(desk_position, point)
	if not desk_route_points.is_empty():
		desk_route = desk_route_points.pop_front()
		enter("desk_travel", 16.0)
	else:
		idle()

func desktop_path(from: Vector2, to: Vector2) -> Array[Vector2]:
	var margin: float = (float(fit.footprint) * .5 + 3.0) * app.desktop_view.window_factor()
	var obstacles: Array[Rect2] = []
	var graph := AStar2D.new()
	graph.add_point(0, from)
	graph.add_point(1, to)
	for id: String in app.desk_furniture.windows:
		var bounds: Rect2 = app.desk_furniture.bounds(id)
		var floor := Rect2(Vector2(bounds.position.x, bounds.end.y - bounds.size.y * .24), Vector2(bounds.size.x, bounds.size.y * .24))
		var obstacle := floor.grow_individual(margin, margin * .24, margin, margin * .24)
		if obstacle.has_point(from) and id == interaction_id and leaving_cushion:
			continue
		if obstacle.has_point(to):
			return []
		obstacles.append(obstacle)
		var route := obstacle.grow(4.0)
		for corner: Vector2 in [route.position, Vector2(route.end.x, route.position.y), route.end, Vector2(route.position.x, route.end.y)]:
			if app.pet_can_reach(corner):
				graph.add_point(graph.get_available_point_id(), corner)
	var nodes := graph.get_point_ids()
	nodes.sort()
	for left in nodes.size():
		for right in range(left + 1, nodes.size()):
			var a := graph.get_point_position(nodes[left])
			var b := graph.get_point_position(nodes[right])
			var blocked := obstacles.any(func(obstacle: Rect2) -> bool:
				return obstacle.has_point(b) or (not (left == 0 and obstacle.has_point(a)) and (obstacle.has_point(a) or segment_hits(a, b, obstacle))))
			if not blocked:
				graph.connect_points(nodes[left], nodes[right])
	var result: Array[Vector2] = []
	for point in graph.get_point_path(0, 1):
		result.append(point)
	if not result.is_empty():
		result.pop_front()
	return result

func segment_hits(from: Vector2, to: Vector2, bounds: Rect2) -> bool:
	var corners := [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]
	for index in 4:
		if Geometry2D.segment_intersects_segment(from, to, corners[index], corners[(index + 1) % 4]) != null:
			return true
	return false

func move_desk_foot(point: Vector2) -> void:
	var at: Vector2i = app.pet_position_for(point)
	if at != app.companion_window.position:
		app.companion_window.position = at

func update_desk_visit(dt: float) -> void:
	var furniture_manager = app.desk_furniture
	if not interaction_id.is_empty() and (interaction_id not in furniture_manager.windows or interaction_id == furniture_manager.grabbed):
		idle()
		return
	match state:
		"desk_travel":
			if remaining <= 0.0 or not app.pet_can_reach(desk_goal):
				idle()
			elif not furniture_manager.grabbed.is_empty():
				speed = 0.0
			elif desk_path_revision != furniture_manager.layout_revision:
				start_desk_walk(desk_goal)
			elif walk_desktop(dt):
				arrive_at_desk_piece()
		"desk_board":
			var t := smoothstep(0.0, 1.0, 1.0 - remaining / .65)
			move_desk_foot(desk_seat_from.lerp(desk_seat_to, t) - Vector2(0, sin(t * PI) * 9.0))
			refresh_desk_lip()
			if remaining <= 0.0:
				enter("desk_sleep", rng.randf_range(75.0, 155.0) * personality.sleep)
		"desk_sleep":
			if remaining <= 0.0:
				enter("desk_wake", .75)
		"desk_wake":
			if remaining <= 0.0:
				if interaction_id == "cushion" and app.pet_can_reach(desk_goal):
					desk_lip.hide()
					leaving_cushion = true
					start_desk_walk(desk_goal)
				else:
					idle()
		"desk_ball":
			if remaining <= 0.0:
				var next := desk_entry("bell_ball")
				if not ball_followed and next.is_finite() and can_walk():
					ball_followed = true
					start_desk_walk(next)
				else:
					idle()
		"desk_bowl_look":
			if remaining <= 0.0:
				furniture_manager.animate("bowl", 0.0, false)
				enter("desk_eat", rng.randf_range(4.5, 6.0))
		_:
			if remaining <= 0.0:
				idle()

func walk_desktop(dt: float) -> bool:
	var distance := desk_route - desk_position
	if distance.length_squared() <= 2.0:
		speed = 0.0
		if desk_route_points.is_empty():
			return true
		desk_route = desk_route_points.pop_front()
		return false
	var direction := signf(distance.x) if absf(distance.x) > 3.0 else facing
	if direction != 0.0 and direction != facing:
		facing = direction
		desk_speed = 0.0
		cooldowns["turn"] = clock + .12
	if clock < float(cooldowns.get("turn", 0.0)):
		return false
	var factor: float = app.desktop_view.window_factor()
	var desired := minf(float(config.speed) * factor, maxf(7.0, distance.length() * 4.0))
	desk_speed = move_toward(desk_speed, desired, dt * 85.0 * factor)
	desk_position = desk_position.move_toward(desk_route, desk_speed * dt)
	move_desk_foot(desk_position)
	speed = (direction if direction != 0.0 else 1.0) * desk_speed / maxf(factor, .01)
	return false

func arrive_at_desk_piece() -> void:
	if interaction_id.is_empty() or ball_followed or leaving_cushion:
		idle()
		return
	var manager = app.desk_furniture
	var bounds: Rect2 = manager.bounds(interaction_id)
	var direction := signf(bounds.get_center().x - app.desktop_foot().x)
	if direction != 0.0:
		facing = direction
		motion.body.flip_h = direction < 0.0 if actor == "claude" else direction > 0.0
	var spec: Dictionary = manager.USE[interaction_id]
	var duration := rng.randf_range(spec.duration.x, spec.duration.y)
	match interaction_id:
		"cushion":
			desk_seat_from = app.desktop_foot()
			desk_seat_to = bounds.position + bounds.size * Vector2(.5, .56) + Vector2(fit.seat) * app.desktop_view.window_factor()
			if app.pet_can_reach(desk_seat_to):
				enter("desk_board", .65)
				refresh_desk_lip()
			else:
				idle()
		"bowl":
			manager.animate(interaction_id, 0.0, true)
			enter("desk_bowl_look", 1.05)
		"bell_ball":
			manager.push_ball(direction if direction != 0.0 else 1.0)
			enter("desk_ball", 1.05)
		_:
			manager.animate(interaction_id, 2.0)
			enter("desk_observe", duration)

func refresh_desk_lip() -> void:
	if desk_lip.texture == null:
		return
	var bounds: Rect2 = app.desk_furniture.bounds("cushion")
	var factor: float = app.desktop_view.window_factor()
	desk_lip.position = (bounds.position - Vector2(app.companion_window.position)) / factor
	desk_lip.scale = bounds.size / desk_lip.texture.get_size() / factor
	desk_lip.show()
	app.update_passthrough()

func end_desk_visit() -> void:
	if not state.begins_with("desk_"):
		return
	if desk_lip != null and desk_lip.visible:
		desk_lip.hide()
		app.update_passthrough()
	if not interaction_id.is_empty():
		app.desk_furniture.finish_use(interaction_id)
	desk_seat_to = Vector2.ZERO
	leaving_cushion = false

func toggle_desk_music() -> void:
	if furniture_music:
		stop_furniture_music()
	else:
		furniture_music = true
		furniture_note = 0
		furniture_note_wait = 0.0
