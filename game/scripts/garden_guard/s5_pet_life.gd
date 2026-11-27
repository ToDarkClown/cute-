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
var company := 0.0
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
var furniture_home := 0.0
var seat_height := 0.0
var seat_lift := 0.0
var seat_x := 0.0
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

func has_clip(name: StringName, index: int = 0) -> bool:
	var frames: SpriteFrames = motion.body.sprite_frames
	return frames != null and frames.has_animation(name) and frames.get_frame_count(name) > index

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
	var age: float = camp.life_elapsed
	var reduced: bool = app.model.state.settings.reduced_motion
	var anchor_y := 47.5 if body.scale.y < .5 else 48.0
	if clip_name == &"held":
		# Keep the same silhouette through pickup and release. The drag rig owns lift and tilt.
		still(&"idle", visual.idle)
	elif clip_name == &"wake" and not app.model.camp_goals.affection_pose.is_empty():
		# A greeting uses a light overlay. The exit-from-sleep pose belongs to actual waking.
		still(&"idle", visual.idle)
	elif not reduced and absf(speed) > 1.0 and visual.walk_fps > 0 and has_clip(&"walk", 1):
		if body.animation != &"walk" or not body.is_playing():
			body.play(&"walk")
		body.speed_scale = float(visual.walk_fps) / frames.get_animation_speed(&"walk")
	elif clip_name == &"sleep_loop" or state == "sleep":
		still(&"sleep_loop", 0)
	elif clip_name in [&"pet_start", &"pet_loop", &"pet_end", &"eat", &"sleep_start", &"wake"] and has_clip(clip_name) and not (actor == "deepseek" and clip_name == &"eat"):
		var count := frames.get_frame_count(clip_name)
		if actor == "deepseek" and clip_name == &"pet_loop":
			count = mini(count, 2)
		if actor == "deepseek" and clip_name == &"wake":
			count = mini(count, 3)
		var fps := frames.get_animation_speed(clip_name) * .7
		var frame := mini(count - 1, floori(age * fps))
		if clip_name == &"pet_loop":
			frame = mini(frame, 1)
		still(clip_name, (1 if clip_name == &"pet_loop" and count > 1 else 0) if reduced else frame)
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
	visual = Profiles.DESK_ART[actor]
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
	sprite.position = Vector2(0, -48)
	furniture_player = AudioStreamPlayer.new()
	furniture_player.name = "FurnitureMelody"
	add_child(furniture_player)
	sync_body()
	remaining = rng.randf_range(8, 20)
	reset_schedule()
	if not life.toy.is_empty():
		show_toy(life.toy, life.toy_x, false)
	if not life.placed.is_empty():
		show_furniture(life.placed, life.furniture_x, false)
	
func foot() -> Vector2:
	return anchor + Vector2(offset, seat_lift)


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
	scheduled[kind] = clock + rng.randf_range(span.x, span.y) * tempo * (1.15 if recently_used else 1.0)

func set_activity(id: String) -> void:
	if not Profiles.ACTIVITY.has(id):
		return
	life.activity = id
	reset_schedule()
	if state == "idle":
		remaining = rng.randf_range(8, 20)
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
		delay = rng.randf_range(20, 45) if autonomous_kind == "special" or state in ["play", "listen"] else rng.randf_range(8, 20)
	autonomous_kind = ""
	interaction_id = ""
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
	idle()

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
	if not motion_locked:
		update_props(dt)
		update_needs(dt)
		if active() and not props_block_autonomy():
			if state == "stroke":
				idle(remaining)
			if (state == "idle" and last_input > .5) or not autonomous_kind.is_empty():
				var group := "quiet" if state in ["rest", "sleep"] else activity_group("blink" if blink_left > 0 else autonomous_kind)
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
	var seated := interaction_id == "cushion" and state in ["approach_furniture", "rest", "leave_furniture"]
	var seat_target := seat_height * (1.0 - smoothstep(1.0, 19.0, absf(offset - seat_x))) if seated else 0.0
	seat_lift = move_toward(seat_lift, seat_target, dt * 38.0)
	motion.draw_shadow = absf(seat_lift) < 1.0
	sync_body()
	var calm: bool = motion.body.animation in [&"idle", &"sleep_loop"] and camp.life_clip not in ["held", "land", "eat"]
	motion.tilt = drag_tilt if camp.life_clip == "held" else 0.0
	motion.advance(dt, config, foot(), calm and absf(speed) < 1.0, reduced, camp.life_clip == "held")
	var drawing := effect_time > 0.0 or focus_done > 0.0 or memento_left > 0.0 or not food.is_empty()
	if drawing or was_drawing:
		queue_redraw()
	was_drawing = drawing

func update_needs(dt: float) -> void:
	var sleeping: bool = state in ["sleep", "rest", "rock"] or app.model.state.camp.sleep
	var moving := absf(speed) > 1 or state == "play"
	record.fullness = maxf(8.0, record.fullness - dt * (.035 if sleeping else .075))
	record.energy = clampf(record.energy + dt * (1.8 if sleeping else -.48 if moving else -.08), 0.0, 100.0)
	record.mood = move_toward(record.mood, 60.0, dt * .028)
	company += dt
	if company >= 240:
		company -= 240
		Profiles.reward(record, "company")
		app.request_save()

func update_behavior(dt: float) -> void:
	remaining -= dt
	match state:
		"walk", "approach_food", "approach_toy", "approach_furniture", "leave_furniture":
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
	if state == "rest" and interaction_id == "cushion" and absf(furniture_home - offset) > 8.0:
		target = furniture_home
		enter("leave_furniture", 6.0)
		return
	if state != "idle":
		idle()
		return
	choose()

func choose() -> void:
	var free: bool = life.mode == "free" and life.activity != "quiet"
	var walking: bool = (has_clip(&"walk", 1) and visual.walk_fps > 0) or config.move == "float"
	var candidates: Array[String] = []
	if free and walking and record.energy > 28:
		candidates.append("walk")
		if is_instance_valid(item) and not item.grabbed:
			candidates.append("toy")
		if can_use_furniture():
			candidates.append("furniture")
	if free and record.bond >= Profiles.BOND_SPECIAL and visual.get("auto_special", false):
		candidates.append("special")
	if awaiting_nap or record.energy < 47 or life.mode == "rest":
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
			var direction := -1.0 if offset > 15.0 else (1.0 if offset < -15.0 or rng.randf() < .5 else -1.0)
			target = clampf(offset + direction * rng.randf_range(22.0, 40.0), -36, 45)
			if is_instance_valid(furniture) and furniture.id != "cushion":
				var from_left: bool = foot().x <= furniture.center().x
				var safe_x: Vector2 = furniture.contact_point(from_left)
				target = minf(target, safe_x.x - anchor.x) if from_left else maxf(target, safe_x.x - anchor.x)
			enter("walk", 5.0)
		"toy": begin_toy()
		"furniture": begin_furniture()
		"special": special()
		"rest":
			enter("rest", rng.randf_range(14.0, 28.0))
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
		target = clampf(item.center().x - anchor.x - signf(target_side) * float(visual.clearance), -43.0, 56.0)
	var distance := target - offset
	if absf(distance) < .25:
		offset = target
		speed = 0
		return true
	if signf(distance) != facing:
		facing = signf(distance)
		speed = 0
		cooldowns["turn"] = clock + (.22 if actor == "longneck" else .11)
	if clock < float(cooldowns.get("turn", 0.0)):
		return false
	var pace: float = minf(config.speed * (1.25 if state == "approach_toy" else 1.0), maxf(5, absf(distance) * 4.5))
	speed = move_toward(speed, signf(distance) * pace, dt * 90.0)
	offset = move_toward(offset, target, absf(speed) * dt)
	return false

func prop_target(x: float, gap: float = -1.0) -> float:
	var clearance := float(visual.clearance) if gap < 0.0 else gap
	var relative := x - anchor.x
	return clampf(relative + (clearance if x < foot().x else -clearance), -43, 56)

func arrive() -> void:
	match state:
		"approach_food": finish_food()
		"approach_toy": finish_toy()
		"approach_furniture": use_furniture()
		_: idle()

func discover(event: String) -> void:
	if Profiles.discover(record, event):
		app.request_save()

func special() -> void:
	interrupt()
	app.model.state.camp.sleep = false
	app.model.camp_goals.animate("idle")
	enter("special", 1.15)
	feedback(config.effect)
	discover("special")
	if actor == "bell":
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
	interrupt()
	if fixed:
		stop_furniture_music()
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
	return (is_instance_valid(furniture) and furniture.grabbed) or (is_instance_valid(item) and item.grabbed and item.id not in ["leaf", "feather"])

func can_use_furniture(manual: bool = false) -> bool:
	if not is_instance_valid(furniture) or furniture.grabbed:
		return false
	return manual or life.mode == "free" or (life.mode == "rest" and furniture.id == "cushion")

func begin_furniture(manual: bool = false) -> void:
	if not can_use_furniture(manual):
		return
	interrupt()
	app.model.state.camp.sleep = false
	app.model.camp_goals.animate("idle")
	interaction_id = furniture.id
	var from_left: bool = foot().x <= furniture.center().x
	var contact: Vector2 = furniture.contact_point(from_left)
	target = clampf(contact.x - anchor.x, -43.0, 56.0)
	if interaction_id != "cushion":
		var other: Vector2 = furniture.contact_point(not from_left)
		var other_target := clampf(other.x - anchor.x, -43.0, 56.0)
		if absf(contact.x - target - anchor.x) > absf(other.x - other_target - anchor.x):
			target = other_target
	furniture_home = offset
	if interaction_id == "cushion":
		seat_height = contact.y - anchor.y
		seat_x = target
		if absf(furniture_home - target) < 8.0:
			furniture_home = -38.0 if target > 2.0 else 40.0
	enter("approach_furniture", 8.0)

func use_furniture() -> void:
	if not can_use_furniture(true) or interaction_id != furniture.id:
		idle()
		return
	var spec: Dictionary = Profiles.FURNITURE[interaction_id]
	enter(spec.action, rng.randf_range(17.0, 28.0) if interaction_id == "cushion" else spec.time)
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
		if can_use_furniture():
			begin_furniture(true)
		else:
			enter("sleep", 14.0)
	app.commit("", "")

func start_focus(minutes: int) -> void:
	set_mode("focus")
	focus_left = clampi(minutes, 1, 90) * 60
	focus_deadline = Time.get_ticks_msec() + roundi(focus_left * 1000)

func prop_at(at: Vector2) -> bool:
	return (is_instance_valid(item) and item.get_rect().has_point(at)) or (is_instance_valid(furniture) and furniture.get_rect().has_point(at))

func prop_bounds() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if is_instance_valid(item):
		var rect: Rect2 = item.get_rect()
		if item.id == "bubbles":
			rect = rect.grow_individual(8, 30, 8, 0)
		result.append(rect)
	if is_instance_valid(furniture):
		result.append(furniture.get_rect().grow_individual(0, 13, 0, 0))
	for prop in [item, furniture]:
		if is_instance_valid(prop):
			var hint_rect: Rect2 = prop.hint_bounds()
			if hint_rect.has_area():
				result.append(hint_rect)
	return result
