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
var recent_area := Rect2()
var recent_until := 0.0
var clock := 0.0
var performed_toy := false
var awaiting_nap := false
var effect := ""
var effect_time := 0.0
var memento_left := 0.0
var suspended := false
const FocusSession = preload("res://scripts/garden_guard/s6_focus_session.gd")
# Preserve the original programmatic focus API. Actor rebuilds no longer
# copy clocks or transfer a previously displayed notification.
var focus_left: float:
	get: return app.desktop_view.focus_session.remaining_ms() / 1000.0
	set(seconds):
		var timer = app.desktop_view.focus_session
		timer.cancel()
		if seconds > 0:
			timer.deadline = timer.now_ms() + roundi(seconds * 1000.0)
var focus_deadline: int:
	get: return app.desktop_view.focus_session.deadline
	set(value):
		var timer = app.desktop_view.focus_session
		timer.cancel()
		timer.deadline = value
var focus_stretch := false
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
var state_started_at := 0.0
var walk_around_furniture := false
var fit: Dictionary
const DESK_NOTE_INTERVAL := .58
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
var prior_autonomous := ""
var was_drawing := false
var personality: Dictionary
var desk_goal := Vector2.ZERO
var desk_route := Vector2.ZERO
var desk_position := Vector2.ZERO
var desk_speed := 0.0
var desk_seat_from := Vector2.ZERO
var desk_seat_to := Vector2.ZERO
var desk_lip: Polygon2D
const DESK_BOARD := .65
const DESK_SETTLE := .46
const DESK_WAKE := .75
# rest_mat.svg is a low, stitched oval, not the padded cotton cushion.
# Its surface is centered on (64,29) with inner depth 18; rest below
# center and enter beside the lower ellipse, whose base is at y=60.
const BED_SEAT := Vector2(64, 35) / Vector2(128, 64)
const BED_FLOOR := 60.0 / 64.0
var ball_followed := false
var chicken_settle_until := 0.0
const CHICKEN_SETTLE := .72
var ball_origin := Vector2.ZERO
var ball_reach := 0.0
var desk_observe_started := 0.0
const BALL_NOTICE := .46
const BALL_PUSH := .36
const BALL_TRACK := 1.14
# Forward edge of each leaning idle silhouette, measured in logical pet
# pixels with contacts.gd. At different scales the ball can meet a paw,
# a nose or an antler. Interpolate here, never read back textures in play.
const BALL_SPANS := [26.0, 52.0, 70.0, 104.0, 139.0, 208.0]
const BALL_EDGE := {
	"claude": [28, 31, 37, 44, 44, 39],
	"bigmouth": [48, 51, 55, 58, 58, 51],
	"healer": [39, 50, 53, 53, 49, 39],
	"fog": [51, 54, 55, 51, 46, 41],
	"bell": [37, 39, 39, 41, 42, 38],
	"longneck": [27, 27, 26, 23, 36, 52],
	"deepseek": [24, 33, 33, 32, 33, 30],
	"mushroom": [43, 48, 50, 57, 57, 52],
}

var desk_route_points: Array[Vector2] = []
var leaving_cushion := false
const DESK_ACCEL := 85.0
const DESK_TURN_SECONDS := .12
const DESK_STALL_SECONDS := 2.5
const DESK_REPLAN_LIMIT := 3
var desk_best_left := 0.0
var desk_still := 0.0
var desk_replans := 0
var desk_obstacles := {}
var desk_path_revision := 0
var desk_target_bounds := Rect2()
var desk_work_area := Rect2i()
var desk_window_size := Vector2i()
# Transient; never change the saved home, activity policy, or camp sleep.
var desk_manual := false
var desk_home := Vector2.INF
var desk_returning := false
var desk_notice := ""
# Visited sectors live only with this pet view; never write them to the save.
var stroll_recent: Array[int] = []
var stroll_gap := 0
var stroll_space := Rect2()
var stroll_start := Vector2.INF
var stroll_glance := 0.0
const STROLL_LOOK := .24
const STROLL_REST := .86

# W03 has no live provider. Only the isolated test entry can submit a
# temporary, verified side pose; normal play never probes a desktop.
const WindowGlance = preload("res://scripts/garden_guard/s6_window_glance.gd")
const IconVisit = preload("res://scripts/garden_guard/s6_icon_visit.gd")
var window_glance: WindowGlance
var window_rearm := 0.0

# The caller is an isolated miniature list, never the OS desktop. An
# icon snapshot cannot replace another activity or a window observation.
func offer_icon_snapshot(sample: Dictionary) -> bool:
	if not "--test-user" in OS.get_cmdline_user_args() or clock < window_rearm:
		return false
	if window_glance == null:
		if sample.is_empty():
			return false
		window_glance = IconVisit.new()
	elif not window_glance is IconVisit:
		return false
	if window_glance.accept(self,sample):
		return true
	revoke_window_snapshot()
	return false

func icon_pointer_local(at: Vector2i) -> void:
	if window_glance is IconVisit and not window_glance.pointer(self,at):
		revoke_window_snapshot()

func offer_window_snapshot(sample: Dictionary) -> bool:
	if window_glance is IconVisit:
		return false
	if not "--test-user" in OS.get_cmdline_user_args() or clock < window_rearm:
		return false
	if window_glance == null:
		if sample.is_empty():
			return false
		window_glance = WindowGlance.new()
	if not sample.is_empty() and window_glance.accept(self, sample):
		return true
	revoke_window_snapshot()
	return false

func revoke_window_snapshot() -> void:
	if window_glance == null:
		return
	if window_glance.engaged:
		idle()
	else:
		window_glance = null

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
	var skin: String = outfit.get("skin", "default")
	var known: bool = (not skin.begins_with("m18_")) and (skin == "default" or app.cosmetic_visuals.config.frames.has("deepseek/" + skin + "/life"))
	var source: SpriteFrames = app.cosmetic_visuals.frames(actor, "life", outfit)
	var target: SpriteFrames = app.art.chicken_desktop_frames(skin, source) if known else source
	if body.sprite_frames != target:
		app.cosmetic_visuals.set_body_frames(body, target)
		visual.eat_baked = has_clip(&"eat_no_ball")
		sync_body()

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

# All indices refer to the authored life sheet. Never spawn a second
# basketball, carrot or tissue box while the desktop toy owns the prop.
const CLEAN_REACTIONS := {
	"deepseek": {"pet_loop": [0, 1, 3, 1], "celebrate": [0, 1, 3, 0], "wake": [0, 1, 2]},
}

func reaction_frame(clip: StringName, elapsed: float, reduced: bool) -> void:
	if actor == "claude" and clip == &"play":
		# The only uncluttered reaching pose is play 2. Anticipate and
		# recover with the matching paw-up and paws-down celebration poses.
		var beat := clampi(floori(elapsed * 5.0), 0, 5)
		if reduced or beat in [2, 3]:
			still(&"play", 2)
		else:
			still(&"celebrate", 1 if beat in [1, 4] else 0)
		return
	if not has_clip(clip):
		still(&"idle", visual.idle)
		return
	var library: SpriteFrames = motion.body.sprite_frames
	var indices: Array = CLEAN_REACTIONS.get(actor, {}).get(str(clip), [])
	var count := indices.size() if not indices.is_empty() else library.get_frame_count(clip)
	var rate := library.get_animation_speed(clip) * .7
	var index := floori(maxf(elapsed, 0.0) * rate)
	if clip == &"sleep_loop":
		index = floori(maxf(elapsed, 0.0) * count / float(visual.period)) % count
	elif clip == &"pet_loop" or clip == &"held":
		index %= count
	else:
		index = mini(index, count - 1)
	if reduced:
		index = 1 if clip == &"pet_loop" and count > 1 else 0
	still(clip, indices[index] if not indices.is_empty() else index)

func sync_body() -> void:
	var body: AnimatedSprite2D = motion.body
	var frames: SpriteFrames = body.sprite_frames
	var camp: Dictionary = app.model.state.camp
	var clip_name: StringName = camp.life_clip
	var eat_clip: StringName = &"eat_no_ball" if actor == "deepseek" else &"eat"
	var move_clip := walk_clip()
	var age: float = camp.life_elapsed
	var reduced: bool = app.model.state.settings.reduced_motion
	var anchor_y := Profiles.rest_foot(actor, app.art, frames) * Profiles.life_multiplier(actor, app.art)
	if clip_name == &"held":
		reaction_frame(clip_name, age, reduced)
	elif clip_name == &"wake" and not app.model.camp_goals.affection_pose.is_empty():
		# A greeting uses a light overlay. The exit-from-sleep pose belongs to actual waking.
		still(&"idle", visual.idle)
	elif seat_layers and state == "rest" and has_clip(&"sleep_loop"):
		if clock - rest_started_at < .18 and not reduced and has_clip(&"sleep_start"):
			still(&"sleep_start", 0)
		else:
			reaction_frame(&"sleep_loop", clock - state_started_at, reduced)
	elif seat_layers and state == "leave_furniture" and remaining > float(fit.exit.x) - .10 and has_clip(&"sleep_start"):
		still(&"sleep_start", 0)
	elif state == "desk_eat" and has_clip(eat_clip):
		var phase := 7.0 - remaining
		var count := frames.get_frame_count(eat_clip)
		still(eat_clip, 0 if reduced else mini(count - 1, floori(fposmod(phase, 1.8) * frames.get_animation_speed(eat_clip) * .6)))
	elif state == "desk_board":
		# Gather, lift, then tuck the feet before the first reclining pose.
		var travel := board_progress()
		if not reduced and travel > .04 and travel < .94 and has_clip(move_clip, 1):
			var index := mini(frames.get_frame_count(move_clip) - 1, floori(travel * 3.0))
			still(move_clip, index)
		else:
			still(&"idle", visual.idle)
	elif state == "desk_settle" and has_clip(&"sleep_start"):
		var count := frames.get_frame_count(&"sleep_start")
		still(&"sleep_start", clampi(floori((1.0 - remaining / DESK_SETTLE) * count), 0, count - 1))
	elif state == "desk_sleep" or state == "desk_settle":
		reaction_frame(&"sleep_loop", clock - state_started_at, reduced)
	elif state == "desk_wake" and has_clip(&"wake"):
		var count := frames.get_frame_count(&"wake")
		if actor == "deepseek":
			count = mini(count, 3) # No basketball on the cushion.
		var frame := (1.0 - remaining / DESK_WAKE) * count if desk_napping() else (.75 - remaining) * 5.0
		still(&"wake", 0 if reduced else clampi(floori(frame), 0, count - 1))
	elif not reduced and absf(speed) > 1.0 and walk_rate() > 0 and has_clip(move_clip, 1):
		if body.animation != move_clip or not body.is_playing():
			body.play(move_clip)
		body.speed_scale = walk_rate() / frames.get_animation_speed(move_clip) * clampf(absf(speed) / float(config.speed), .55, 1.25)
	elif clip_name == &"sleep_loop":
		reaction_frame(clip_name, age, reduced)
	elif state in ["sleep", "rest"]:
		var elapsed := clock - state_started_at
		if not reduced and elapsed < 1.35:
			reaction_frame(&"drowsy", elapsed, false)
		elif not reduced and elapsed < 1.85:
			reaction_frame(&"sleep_start", elapsed - 1.35, false)
		else:
			reaction_frame(&"sleep_loop", elapsed - 1.85, reduced)
	elif clip_name in [&"pet_start", &"pet_loop", &"pet_end", &"eat", &"sleep_start", &"wake", &"land", &"celebrate", &"play", &"drowsy"]:
		var clip := eat_clip if clip_name == &"eat" else clip_name
		if actor == "deepseek" and clip == &"play":
			clip = &"celebrate"
		reaction_frame(clip, age, reduced)
	elif state == "play" and not reduced:
		var elapsed := clock - state_started_at
		reaction_frame(&"celebrate" if actor == "deepseek" else &"play", fmod(elapsed, 1.25), false)
	else:
		var index: int = visual.idle
		if state == "idle" and blink_left > 0 and not reduced:
			index = visual.blink
		still(&"idle", index)
	# Contact poses rest on this seat's real surface. Do not pin a walk, hop or
	# carried animation: their authored lift is deliberate.
	if actor == "bigmouth" and frames != null and frames.has_meta(&"m18_skin") and body.animation in [&"sleep_loop", &"sleep_start", &"eat"]:
		var strip: Array = frames.get_meta(&"m18_sole", {}).get(String(body.animation), [])
		if body.frame < strip.size():
			anchor_y = float(strip[body.frame]) * Profiles.life_multiplier(actor, app.art)
	elif actor == "bigmouth" and (frames == null or not frames.has_meta(&"m18_skin")) and app.art.has_method("m16_life_active") and app.art.m16_life_active() and body.animation in [&"sleep_loop", &"sleep_start", &"eat"]:
		var sole: Vector2 = app.art.m16_life_anchor(actor, String(body.animation), body.frame, "foot")
		if sole.is_finite():
			anchor_y = sole.y * Profiles.life_multiplier(actor, app.art)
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
	fit = Profiles.FURNITURE_FIT[actor].duplicate()
	var scale_to_world := Profiles.life_multiplier(actor, app.art)
	if app.art.has_method("m16_life_active") and app.art.m16_life_active():
		fit.body = Vector2(Profiles.LIFE_BODY[actor]) * scale_to_world
		if actor == "bigmouth": # F1 paws are narrower than the retired broad shield.
			fit.footprint = 56.0
			fit.shadow = 24.0
		fit.footprint *= scale_to_world
		fit.shadow *= scale_to_world
		visual.paw *= scale_to_world
		config.head *= scale_to_world
	config.breath = visual.breath
	config.period = visual.period
	Profiles.install(camp)
	life = camp.pet_life
	record = Profiles.actor_record(life, actor)
	rng.randomize()
	motion = Motion.new()
	motion.name = "PetRoot"
	add_child(motion)
	sprite.set_meta(&"m18_desktop_owner", weakref(self))
	motion.setup(sprite)
	motion.position = anchor
	desk_lip = Polygon2D.new()
	desk_lip.texture = app.art.texture("s5_pet_cushion")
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
	
# Reference frame for both Windows' input polygon and native-only cosmetic placement.
# This is the original S6 hit area; decoration never contributes points to it.
static func s6_pet_rect(at: Vector2) -> Rect2:
	at.x = roundf(at.x / 8.0) * 8.0
	return Rect2(at - Vector2(68, 132), Vector2(136, 140))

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
	state_started_at = clock
	remaining = duration

func idle(delay: float = -1.0) -> void:
	clear_chicken_settle()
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
	var was_napping := desk_napping()
	idle()
	if was_napping:
		sync_body() # No sleep frame on a just-hidden or stored cushion.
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

# A single short-lived work area, from a button event in an owned window.
# No background pointer sampling, titles, keys, file access or persisted history.
func note_desk_action(window: Window, event: InputEventMouseButton) -> void:
	if suspended or not window.visible or event.canceled or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if window.content_scale_size.x < 1 or window.content_scale_size.y < 1:
		return
	clear_chicken_settle()
	var at := Vector2(window.position) + event.position * Vector2(window.size) / Vector2(window.content_scale_size)
	var body: Vector2 = fit.body * app.desktop_view.window_factor()
	# A screen point is covered when the foot is up to one body height below it.
	recent_area = Rect2(at - Vector2(body.x * .5, 0), body).grow(14.0 * app.desktop_view.window_factor())
	recent_until = clock + 8.0

func crosses_recent(from: Vector2, to: Vector2) -> bool:
	return recent_until > clock and (recent_area.has_point(from) or recent_area.has_point(to) or segment_hits(from, to, recent_area))

func route_near_input(from: Vector2, route: Array) -> bool:
	if recent_until <= clock:
		return false
	for point: Vector2 in route:
		if crosses_recent(from, point):
			return true
		from = point
	return false

func may_greet() -> bool:
	return (not suspended and not app.model.state.settings.reduced_motion and life.mode == "free"
		and life.activity != "quiet" and state == "idle" and remaining > .5 and not desk_manual
		and chicken_settle_until <= clock and recent_until <= clock and last_input > .5 and app.desk_furniture.grabbed.is_empty() and not props_block_autonomy())

func defer_outing() -> bool:
	if desk_manual or autonomous_kind.is_empty() or leaving_cushion or desk_returning:
		return false
	if state not in ["desk_travel", "desk_ball_notice", "desk_ball_push", "walk", "approach_toy"]:
		return false
	if life.mode != "free" or life.activity == "quiet" or not app.pet_can_roam():
		return true
	# A pending grab freezes the current approach. Only after release do we
	# know whether it became a drag, an explicit order, or a cancellation.
	if not app.desk_furniture.grabbed.is_empty():
		return false
	if state == "desk_travel":
		return crosses_recent(app.desktop_foot(), desk_route)
	return recent_until > clock and recent_area.has_point(app.desktop_foot())

func advance(dt: float, motion_locked: bool, hidden: bool) -> void:
	if window_glance != null and (hidden or motion_locked or not window_glance.current(self,dt)):
		revoke_window_snapshot()
	if hidden or app.modal_open:
		if focus_stretch:
			motion.motion_root.scale = Vector2.ONE
			focus_stretch = false
		if focus_done > 0:
			focus_done = 0.0
			queue_redraw()
	elif app.desktop_view.take_focus_notice():
		focus_done = FocusSession.NOTICE
		focus_stretch = true
	if hidden:
		if not suspended:
			# Only an in-flight walk is pausable. Other interactions retain
			# their normal cleanup (including sleep layers and sounds).
			if state != "desk_travel":
				interrupt()
			stop_furniture_music()
		recent_area = Rect2()
		recent_until = 0.0
		suspended = true
		return
	if suspended and state == "desk_travel" and desk_obstacles == desk_obstacle_layout():
		# Hiding recreates the furniture windows even at identical positions.
		# Do not charge a retry for that bookkeeping-only revision.
		desk_path_revision = app.desk_furniture.layout_revision
	suspended = false
	clock += dt
	if recent_until > 0.0 and clock >= recent_until:
		recent_area = Rect2()
		recent_until = 0.0
	focus_done = maxf(0, focus_done - dt)
	interactive_cooldown = maxf(0, interactive_cooldown - dt)
	effect_time = maxf(0, effect_time - dt)
	memento_left = maxf(0, memento_left - dt)
	blink_left = maxf(0, blink_left - dt)
	meal_left = maxf(0, meal_left - dt)
	last_input += dt
	var camp: Dictionary = app.model.state.camp
	var reduced: bool = app.model.state.settings.reduced_motion
	if desk_napping() and camp.sleep:
		idle()
	if desk_manual:
		var nearby := desk_home.is_finite()
		if camp.sleep or nearby != (app.position_range() == "nearby") or (nearby and not desk_home.is_equal_approx(app.pet_home())):
			idle()
	if state.begins_with("desk_") and (state != "desk_wake" or not interaction_id.is_empty()) and not app.pet_can_roam():
		idle()
	if defer_outing():
		idle()
	if stroll_start.is_finite() and (app.position_range() != "screen" or not can_walk() or life.mode != "free" or life.activity == "quiet"):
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
	var on_pad := state == "desk_board" or desk_napping()
	motion.advance(dt, config, foot(), calm and not on_pad and absf(speed) < 1.0, reduced, camp.life_clip == "held", seat_layers or on_pad)
	if state == "desk_glance" and window_glance != null:
		window_glance.pose(self)
	elif on_pad:
		desk_pose(reduced)
	elif actor == "claude" and state == "desk_travel" and interaction_id == "bell_ball" and not ball_followed and not reduced:
		# One short bound on the final approach. The gait, actual foot,
		# contact point and time to the toy still come from the real route.
		if not motion_locked and app.desk_furniture.grabbed.is_empty():
			var distance := desk_position.distance_to(desk_goal) / float(app.desktop_view.window_factor())
			var spring := sin(PI * clampf((25.0 - distance) / 22.0, 0.0, 1.0)) if desk_route_points.is_empty() and absf(speed) > 1.0 else 0.0
			motion.deformation_root.position.y = -4.0 * spring
	elif state in ["desk_ball_notice", "desk_ball_push", "desk_ball"] and not reduced:
		ball_pose()
	elif state == "desk_observe" and interaction_id in ["plant", "music_box"] and not reduced and not motion_locked:
		desk_observe_pose()
	elif chicken_settle_until > 0.0:
		if (chicken_settle_until <= clock or reduced or motion_locked or state != "idle"
				or life.mode != "free" or life.activity == "quiet" or not app.pet_can_roam()):
			clear_chicken_settle()
		else:
			# Two small opposite tilts while the planted feet stay still.
			var t := 1.0 - (chicken_settle_until - clock) / CHICKEN_SETTLE
			motion.deformation_root.rotation = facing * .09 * sin(PI * t) * sin(TAU * t)
	elif stroll_glance > clock and not reduced and not motion_locked and active():
		# Only tilt the visible body; the foot and window stay planted.
		var lead := stroll_start.is_finite()
		var progress := 1.0 - (stroll_glance - clock) / (STROLL_LOOK if lead else STROLL_REST)
		motion.deformation_root.rotation = facing * (.044 if lead else -.036) * sin(PI * progress)
	elif stroll_glance > 0.0:
		clear_stroll_glance()
	# A planted, one-shot stretch only in an idle gap. A visit, held state,
	# sleep or drag takes precedence; never reposition the window or feet.
	if focus_stretch:
		var age := FocusSession.NOTICE - focus_done
		if (reduced or motion_locked or not app.desk_furniture.grabbed.is_empty() or age >= 1.5
				or state != "idle" or camp.sleep or life.mode == "rest" or not calm or motion.falling or absf(speed) > 1.0):
			focus_stretch = false
			if not on_pad:
				motion.motion_root.scale = Vector2.ONE
		else:
			var stretch := smoothstep(0.0,.58,age) * (1.0-smoothstep(.91,1.5,age))
			motion.motion_root.scale = Vector2(1.0 - .055 * stretch, 1.0 + .12 * stretch)
	var drawing := effect_time > 0.0 or focus_done > 0.0 or memento_left > 0.0 or not food.is_empty()
	if drawing or was_drawing:
		queue_redraw()
	was_drawing = drawing

func update_behavior(dt: float) -> void:
	# Dragging takes precedence over autonomous decisions and a pending push.
	# Repeated taps on a current nap must not rewind the nap's own clock.
	if not app.desk_furniture.grabbed.is_empty() and (state == "idle" or interaction_id == "bell_ball" or (not desk_manual and not autonomous_kind.is_empty())):
		speed = 0.0
		return
	if state != "desk_travel" or app.desk_furniture.grabbed.is_empty():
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

# The foot can only go where the entire physical window fits. This is the
# current monitor's usable area, including any negative desktop origin.
func stroll_zone(at: Vector2) -> int:
	var unit := (at - stroll_space.position) / stroll_space.size.max(Vector2.ONE)
	return clampi(int(unit.x * 3), 0, 2) + 3 * clampi(int(unit.y * 3), 0, 2)

func stroll_remember(at: Vector2) -> void:
	var sector := stroll_zone(at)
	stroll_recent.erase(sector)
	stroll_recent.push_back(sector)
	if stroll_recent.size() > 3:
		stroll_recent.pop_front()

func screen_stroll(from: Vector2) -> Dictionary:
	var area: Rect2i = app.desk_furniture.area
	var window: Window = app.companion_window
	var room := Vector2(area.size - window.size)
	if room.x < 0 or room.y < 0 or room.length() < 12.0:
		return {}
	var field := Rect2(from + Vector2(area.position - window.position), room)
	if not field.is_equal_approx(stroll_space):
		stroll_space = field
		stroll_recent.clear()
		stroll_gap = 0
	# First explore a neighbouring patch. Mix in short shuffles and an
	# occasional longer outing, chosen by completed trips, never by a timer.
	var far := stroll_gap >= 5 or (stroll_gap >= 2 and rng.randf() < .32)
	var near := not far and not stroll_recent.is_empty() and rng.randf() < .44
	var factor: float = app.desktop_view.window_factor()
	var here := stroll_zone(from)
	var start_side := rng.randi_range(0, 3)
	var options := []
	for k in 16:
		var quadrant := (start_side + k) % 4
		var side := Vector2(-1 if quadrant & 1 else 1, -1 if quadrant & 2 else 1)
		var spare := Vector2(field.end.x - from.x if side.x > 0 else from.x - field.position.x,
			field.end.y - from.y if side.y > 0 else from.y - field.position.y)
		var local_step := near or k >= 12
		var reach: Vector2
		if local_step:
			reach = Vector2(rng.randf_range(40, 126), rng.randf_range(8, 62)) * factor
		elif far:
			reach = room * Vector2(rng.randf_range(.39, .63), rng.randf_range(.05, .35))
		elif rng.randf() < .25:
			reach = room * Vector2(rng.randf_range(.04, .13), rng.randf_range(.21, .33))
		else:
			reach = room * Vector2(rng.randf_range(.18, .28), rng.randf_range(.04, .22))
		var offset_to_goal := reach.min(spare * rng.randf_range(.82, .96)) * side
		if offset_to_goal.length() < minf(24.0 * factor, room.length() * .4):
			continue
		var goal := from + offset_to_goal.round()
		var sector := stroll_zone(goal)
		var rank := rng.randf()
		if sector != here:
			rank += 1.0 if sector in stroll_recent else 2.0
		if far and absf(goal.x - from.x) > room.x / 3.0 + 2.0:
			rank += 3.0
		# Four nearby alternatives if every exploration candidate is blocked.
		if not near and local_step:
			rank -= 4.0
		options.append({"point":goal, "rank":rank})
	options.sort_custom(func(a, b): return a.rank > b.rank)
	for option in options:
		var route := desktop_path(from, option.point)
		if not route.is_empty() and not route_near_input(from, route):
			return {"point":option.point, "route":route}
	return {}

func clear_stroll_glance() -> void:
	if stroll_glance > 0.0:
		stroll_glance = 0.0
		motion.deformation_root.rotation = 0.0

func face_stroll() -> void:
	var dx := desk_route.x - desk_position.x
	if absf(dx) > 3.0:
		facing = signf(dx)
	if facing != 0.0:
		motion.body.flip_h = facing < 0.0 if actor == "claude" else facing > 0.0
	stroll_glance = clock + STROLL_LOOK

func finish_stroll() -> void:
	var end: Vector2 = app.desktop_foot()
	stroll_remember(stroll_start)
	stroll_remember(end)
	stroll_gap = 0 if absf(end.x - stroll_start.x) > stroll_space.size.x / 3.0 else stroll_gap + 1
	idle()
	stroll_glance = clock + STROLL_REST

func choose() -> void:
	var free: bool = life.mode == "free" and life.activity != "quiet" and not app.model.state.settings.reduced_motion
	var walking := can_walk()
	var candidates: Array[String] = []
	if recent_until > clock and recent_area.has_point(app.desktop_foot()):
		free = false
	var desk_id := preferred_desk_piece(walking) if free and app.pet_can_roam() else ""
	if free and walking and app.pet_can_roam():
		candidates.append("walk")
		if is_instance_valid(item) and not item.grabbed:
			candidates.append("toy")
	if free and (not desk_id.is_empty() or (walking and app.pet_can_roam() and can_use_furniture())):
		candidates.append("furniture")
	if free and last_autonomous != "special" and visual.get("auto_special", false):
		candidates.append("special")
	# set_mode("rest") may request one nap; resting never starts a patrol.
	if awaiting_nap or life.mode != "focus":
		candidates.append("rest")
	var eligible := candidates.filter(func(kind: String): return is_due(kind))
	if eligible.is_empty():
		idle(rng.randf_range(1.5, 4.0))
		return
	if eligible.size() > 1:
		eligible.erase(last_autonomous)
	# In lively mode break A-B-A loops only if a third, already-due
	# behavior is legal. Never increase speeds or bypass a cooldown.
	if life.activity == "lively" and eligible.size() > 1:
		eligible.erase(prior_autonomous)
	var choice: String = eligible[rng.randi_range(0, eligible.size() - 1)]
	var stroll := {}
	var window_route: Array[Vector2] = []
	if window_glance != null:
		# Spend only a scheduled walk, never a furniture opportunity.
		if choice == "walk" and not ("furniture" in candidates and is_due("furniture")):
			window_route = window_glance.path(self)
		if window_route.is_empty():
			window_glance = null
	if choice == "walk" and window_route.is_empty() and app.position_range() == "screen":
		stroll = screen_stroll(app.desktop_foot())
		if stroll.is_empty():
			# Don't charge a full walk interval for an unsafe destination.
			idle()
			return
	schedule(choice, choice == last_autonomous)
	match choice:
		"walk":
			var from: Vector2 = app.desktop_foot()
			if not window_route.is_empty():
				window_glance.engaged = true
				start_desk_walk(window_glance.station.foot,window_route)
			elif not stroll.is_empty():
				start_desk_walk(stroll.point, stroll.route)
				if state == "desk_travel":
					stroll_start = from
					face_stroll()
			else:
				var direction := -1.0 if rng.randf() < .5 else 1.0
				var delta: Vector2 = Vector2(direction * rng.randf_range(36.0, 88.0), rng.randf_range(-14.0, 14.0)) * app.desktop_view.window_factor()
				if app.pet_can_reach(from + delta) and not crosses_recent(from, from + delta):
					start_desk_walk(from + delta)
				elif app.pet_can_reach(from - delta) and not crosses_recent(from, from - delta):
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
	prior_autonomous = last_autonomous
	last_autonomous = choice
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
	var body: AnimatedSprite2D = motion.body
	var point := Profiles.mouth_global(actor, body, app.art)
	if point.is_finite():
		return to_local(point)
	var fallback: Vector2 = config.mouth
	if body.flip_h: fallback.x = -fallback.x
	return foot() + fallback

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
		FocusSession.draw_note(self, font, Vector2(clampf(p.x, 50, CANVAS.x-50), 20))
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
	# Resolve final depth before touching the renderer. The intermediate stack
	# (zero -> floor -> seat) was never visible between these assignments.
	var next_z := 0
	if is_instance_valid(furniture):
		# Furniture layers share a local stack. Grounded pets sort by depth.
		next_z = 3 if foot().y >= furniture.ground_anchor().y or state_is_disembarking() else -1
		if seat_layers:
			# Cross the front lip only after lifting clear of it. Keep one
			# depth switch on each path, including the wide front approach.
			var above_lip := true
			if state == "enter_furniture":
				var clear_at := .58 if furniture_entry.y > anchor.y else .48
				above_lip = remaining <= float(fit.arc.x) * (1.0 - clear_at)
			elif state == "leave_furniture":
				above_lip = remaining > float(fit.exit.x) * .55
			next_z = 1 if above_lip else 3
			var surface: Vector2 = furniture.seat_anchor()
			var shadow_point := surface + Vector2(0, 1)
			if state == "rest":
				seat_lift = surface.y - anchor.y + (1.0 - furniture.back.scale.y) * (anchor.y - surface.y)
			contact = (1.0 - smoothstep(1.0, 14.0, absf(foot().y - surface.y))) * (1.0 - smoothstep(16.0, 42.0, absf(foot().x - surface.x)))
			motion.contact_offset = Vector2(0.0, shadow_point.y - foot().y)
			motion.contact_width = fit.shadow
	if motion.z_index != next_z:
		motion.z_index = next_z
	if interaction_id == "bed" and desk_napping():
		# Flat mat: use a contact shadow, never a rim sampled from the cushion.
		contact = 1.0
		motion.contact_offset = Vector2(0, -2)
		motion.contact_width = minf(float(fit.shadow) * .88, desk_target_bounds.size.x * .30 / app.desktop_view.window_factor())
	elif desk_lip.visible:
		contact = desk_lip.modulate.a
		motion.contact_offset = Vector2(0, -3.5)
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
	var muted: bool = app.audio.desktop_mute or app.audio.playback_muted()
	if muted:
		furniture_player.stop()
	furniture_note_wait -= dt
	if furniture_note_wait > 0.0:
		return
	if furniture_note >= MELODY.size():
		stop_furniture_music()
		return
	if is_instance_valid(furniture) and furniture_note in [0, 3]:
		furniture.show_note()
	if DisplayServer.get_name() != "headless" and not muted:
		app.audio.play_effect(furniture_player, preload("res://assets/audio/s3/bell_chime.wav"), MELODY[furniture_note], .21)
	furniture_note += 1
	furniture_note_wait = DESK_NOTE_INTERVAL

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
	if app.desktop_view.focus_session.start(minutes):
		set_mode("focus")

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
	# The short cushion contact strip fits in the pet input rect. Extending
	# this OS region to the full pad would intercept clicks on the furniture.
	return result

func desk_entries(id: String) -> Array[Vector2]:
	var bounds: Rect2 = app.desk_furniture.bounds(id)
	var margin: float = (float(fit.footprint) * .5 + 5.0) * app.desktop_view.window_factor()
	if id in ["bed", "cushion"]:
		# Even at 0.5x keep the doorway clear of the mat's own obstacle:
		# walk acceptance (sqrt(2) px) plus at most .5 px window rounding.
		margin = maxf(margin, desk_obstacle(id).end.x - bounds.end.x + 2.0)
	var floor_y := bounds.position.y + bounds.size.y * (BED_FLOOR if id == "bed" else .9)
	if id == "bell_ball":
		# Large companions need room to lean before the roll starts.
		margin = maxf(margin, ball_edge_px(bounds) - bounds.size.x * 7.0 / 48.0 + 3.0 * app.desktop_view.window_factor())
		# Horizontal roll: require a real side approach, never push
		# sideways from behind a ball hidden under the pet's body.
		return [Vector2(bounds.position.x - margin, floor_y), Vector2(bounds.end.x + margin, floor_y)]
	return [
		Vector2(bounds.position.x - margin, floor_y),
		Vector2(bounds.end.x + margin, floor_y),
		Vector2(bounds.get_center().x, bounds.end.y + margin),
	]

func desk_entry(id: String, manual: bool = false) -> Vector2:
	return desk_plan(id, manual).get("point", Vector2.INF)

func desk_obstacle(id: String) -> Rect2:
	var bounds: Rect2 = app.desk_furniture.bounds(id)
	var margin: float = (float(fit.footprint) * .5 + 3.0) * app.desktop_view.window_factor()
	var floor := Rect2(Vector2(bounds.position.x, bounds.end.y - bounds.size.y * .24), Vector2(bounds.size.x, bounds.size.y * .24))
	return floor.grow_individual(margin, margin * .24, margin, margin * .24)

func desk_board_point(from: Vector2, to: Vector2, t: float, id: String = "cushion") -> Vector2:
	return from.lerp(to, t) - Vector2(0, sin(t * PI) * (5.0 if id == "bed" else 9.0))

func desk_board_clear(from: Vector2, seat: Vector2, manual: bool, obstacles: Array[Rect2], id: String = "cushion") -> bool:
	# Validate the same short arc that the sprite uses, not a straight line
	# from the doorway. Only the cushion itself may be crossed here.
	var previous := from
	for step in range(1, 13):
		var point := desk_board_point(from, seat, step / 12.0, id)
		if not desk_reachable(point, manual):
			return false
		for obstacle in obstacles:
			if obstacle.has_point(point) or segment_hits(previous, point, obstacle):
				return false
		previous = point
	return true

func desk_plan(id: String, manual: bool = false, departing: bool = false) -> Dictionary:
	var furniture_manager = app.desk_furniture
	if id not in furniture_manager.windows or not furniture_manager.windows[id].visible:
		return {"reason": "这件家具暂时不能使用"}
	var no_room := "这里放不下，往里挪一点"
	var blocked := "路被挡住了，挪一下家具"
	var seat := Vector2.INF
	var obstacles: Array[Rect2] = []
	if id in ["cushion", "bed"] and not departing:
		seat = desk_seat(id)
		if not desk_reachable(seat, manual):
			return {"reason": no_room}
		for other: String in furniture_manager.windows:
			if other != id:
				var obstacle := desk_obstacle(other)
				if obstacle.has_point(seat):
					return {"reason": blocked}
				obstacles.append(obstacle)
	var from: Vector2 = app.desktop_foot()
	var best := {"reason": no_room}
	var cost := INF
	for point in desk_entries(id):
		if not desk_reachable(point, manual) or from.distance_to(point) >= cost:
			continue
		if not best.has("point"):
			best.reason = blocked
		if seat.is_finite() and not desk_board_clear(point, seat, manual, obstacles, id):
			continue
		var route := desktop_path(from, point, manual)
		if route.is_empty():
			continue
		var length := 0.0
		var previous := from
		for waypoint in route:
			length += previous.distance_to(waypoint)
			previous = waypoint
		if length < cost:
			cost = length
			best = {"point": point, "route": route}
	return best

func preferred_desk_piece(walking: bool) -> String:
	var selected := ""
	var total := 0.0
	for id: String in app.desk_furniture.windows:
		if not app.desk_furniture.available(id, false) or (life.mode == "rest" and id != "cushion"):
			continue
		var plan := desk_plan(id, false)
		var point: Vector2 = plan.get("point", Vector2.INF)
		if route_near_input(app.desktop_foot(), plan.get("route", [])):
			continue
		if id == "cushion" and point.is_finite() and crosses_recent(point, desk_seat(id)):
			continue
		if not point.is_finite() or app.desktop_foot().distance_to(point) > (280.0 if walking else 10.0) * app.desktop_view.window_factor():
			continue
		if not walking and id == "cushion":
			continue
		var weight := 4.0 if id == personality.prop else 1.0
		total += weight
		if rng.randf() * total < weight:
			selected = id
	return selected

func desk_seat(id: String = "cushion") -> Vector2:
	var bounds: Rect2 = app.desk_furniture.bounds(id)
	var uv := BED_SEAT if id == "bed" else Vector2(.5, .56)
	var shift := Vector2(fit.rest) if id == "bed" else Vector2(fit.seat)
	return bounds.position + bounds.size * uv + shift * app.desktop_view.window_factor()

func desk_reachable(point: Vector2, manual: bool) -> bool:
	# The furniture command borrows only the monitor, not the autonomous radius.
	var available: Vector2i = app.desk_furniture.area.size
	var extent: Vector2i = app.companion_window.size
	if extent.x > available.x or extent.y > available.y:
		return false
	return app.pet_can_land(point) if manual else app.pet_can_reach(point)

func desk_refusal(manual: bool, reason: String) -> void:
	if manual:
		desk_notice = reason
		app.notify(reason)

func desk_failed(reason: String) -> void:
	desk_refusal(desk_manual, reason)
	idle()

func acknowledge_visit(id: String) -> void:
	if not desk_notice.is_empty() and app.toast.text == desk_notice:
		app.clear_notice()
	desk_notice = ""
	app.desk_furniture.acknowledge(id)
	if not desk_manual:
		desk_manual = true
		if app.position_range() == "nearby":
			desk_home = app.pet_home()

func begin_desk_visit(id: String, manual: bool = false) -> void:
	if not app.pet_can_roam():
		var reason := "已开启减少动作"
		if app.position_locked():
			reason = "已锁定位置"
		elif app.position_range() == "fixed":
			reason = "活动范围已设为固定"
		desk_refusal(manual, reason)
		return
	if not app.desk_furniture.available(id, manual) or not app.desk_furniture.windows[id].visible:
		desk_refusal(manual, "这件家具暂时不能使用")
		return
	if app.model.state.camp.sleep:
		desk_refusal(manual, "伙伴正在休息，请先唤醒")
		return
	if manual and interaction_id == id and state.begins_with("desk_"):
		# A second tap, including while asleep, never rewinds a stage or its clock.
		acknowledge_visit(id)
		return
	# Validate the complete request before interrupting a valid, active trip.
	var plan := desk_plan(id, manual)
	if not plan.has("point"):
		desk_refusal(manual, plan.reason)
		return
	var point: Vector2 = plan.point
	var walking := can_walk()
	if not walking and (id in ["cushion", "bed"] or app.desktop_foot().distance_to(point) > 10.0 * app.desktop_view.window_factor()):
		desk_refusal(manual, "当前造型没有行走动作")
		return
	interrupt()
	app.model.camp_goals.animate("idle")
	interaction_id = id
	ball_followed = false
	if manual:
		acknowledge_visit(id)
	if walking and id == "bell_ball":
		face_ball(app.desk_furniture.bounds(id).get_center())
		enter("desk_ball_notice", BALL_NOTICE)
	elif walking:
		start_desk_walk(point, plan.route)
	else:
		arrive_at_desk_piece()

func finish_desk_activity() -> void:
	# Leaving the cushion may already have brought us inside the home circle.
	if desk_home.is_finite() and not desk_returning and not app.pet_can_reach(app.desktop_foot()):
		if not app.pet_can_reach(desk_home):
			desk_failed("回去的路被挡住了")
			return
		desk_returning = true
		leaving_cushion = false
		start_desk_walk(desk_home)
	else:
		idle()

func desk_distance_left(at: Vector2) -> float:
	var distance := at.distance_to(desk_route)
	var previous := desk_route
	for waypoint in desk_route_points:
		distance += previous.distance_to(waypoint)
		previous = waypoint
	return distance

func desk_walk_budget(length: float) -> float:
	var factor: float = app.desktop_view.window_factor()
	var cruise := float(config.speed) * factor
	if not is_finite(cruise) or cruise <= 0.0 or not is_finite(length):
		return 0.0
	var previous := desk_position
	var direction := facing
	var turns := 0
	for point: Vector2 in [desk_route] + desk_route_points:
		var dx := point.x - previous.x
		if absf(dx) > 3.0 and direction != signf(dx):
			direction = signf(dx)
			turns += 1
		previous = point
	var ramp := cruise / (DESK_ACCEL * factor)
	# Real polyline and speed, allowing for acceleration on each reversal,
	# braking at each waypoint and small integer-window/frame delays.
	var steering := ramp + turns * (ramp + DESK_TURN_SECONDS)
	var braking := (1 + desk_route_points.size()) * .85
	return maxf(3.0, length / cruise * 1.10 + steering + braking + .75)

func desk_walk_stalled(dt: float) -> bool:
	# The OS may refuse a move. Measure the *actual* foot, not the intended
	# subpixel position. A detour is progress even when it leads away from the goal.
	var actual: Vector2 = app.desktop_foot()
	if actual.distance_squared_to(desk_position) > 1.0:
		desk_position = actual
	var left := desk_distance_left(actual)
	if left <= desk_best_left - .75:
		desk_best_left = left
		desk_still = 0.0
	else:
		desk_still += dt
	return desk_still >= DESK_STALL_SECONDS

func desk_obstacle_layout() -> Dictionary:
	var result := {}
	for id: String in app.desk_furniture.windows:
		result[id] = app.desk_furniture.bounds(id)
	return result

func remember_desk_layout() -> void:
	desk_obstacles = desk_obstacle_layout()
	desk_path_revision = app.desk_furniture.layout_revision
	desk_target_bounds = app.desk_furniture.bounds(interaction_id)
	desk_work_area = app.desk_furniture.area
	desk_window_size = app.companion_window.size

func desk_layout_changed() -> bool:
	return (desk_path_revision != app.desk_furniture.layout_revision
		or desk_work_area != app.desk_furniture.area or desk_window_size != app.companion_window.size
		or desk_target_bounds != app.desk_furniture.bounds(interaction_id))

func desk_board_still_clear() -> bool:
	if desk_target_bounds != app.desk_furniture.bounds(interaction_id) or not desk_seat_to.is_equal_approx(desk_seat(interaction_id)):
		return false
	var obstacles: Array[Rect2] = []
	for id: String in app.desk_furniture.windows:
		if id != interaction_id:
			obstacles.append(desk_obstacle(id))
	return desk_reachable(desk_seat_from, desk_manual) and desk_board_clear(desk_seat_from, desk_seat_to, desk_manual, obstacles, interaction_id)

func replan_desk_walk() -> void:
	if desk_replans >= DESK_REPLAN_LIMIT:
		desk_failed("家具一直在动，摆好再点一下")
		return
	desk_replans += 1
	# A homeward leg or an unprompted stroll has no furniture entrance.
	if desk_returning or interaction_id.is_empty():
		if desk_reachable(desk_goal, desk_manual):
			start_desk_walk(desk_goal)
		else:
			desk_failed("这里放不下，往里挪一点")
		return
	var plan := desk_plan(interaction_id, desk_manual, leaving_cushion)
	if not plan.has("point"):
		desk_failed(plan.reason)
		return
	clear_desk_pose()
	start_desk_walk(plan.point, plan.route)

func start_desk_walk(point: Vector2, route: Array[Vector2] = []) -> void:
	desk_position = app.desktop_foot()
	desk_goal = point
	desk_speed = 0.0
	remember_desk_layout()
	desk_route_points = desktop_path(desk_position, point, desk_manual) if route.is_empty() else route
	if not desk_route_points.is_empty():
		desk_route = desk_route_points.pop_front()
		desk_best_left = desk_distance_left(desk_position)
		desk_still = 0.0
		var budget := desk_walk_budget(desk_best_left)
		if budget > 0.0:
			enter("desk_travel", budget)
		else:
			desk_failed("现在走不动，稍后再试")
	else:
		desk_failed("路被挡住了，挪一下家具")

func desktop_path(from: Vector2, to: Vector2, manual: bool = false) -> Array[Vector2]:
	if not desk_reachable(to, manual):
		return []
	var obstacles: Array[Rect2] = []
	var graph := AStar2D.new()
	graph.add_point(0, from)
	graph.add_point(1, to)
	for id: String in app.desk_furniture.windows:
		var obstacle := desk_obstacle(id)
		# The seated foot is behind the padded front band, not inside it.
		# Only the occupied sleeping surface may be crossed on the way off.
		if leaving_cushion and id == interaction_id and id in ["cushion", "bed"] and to in desk_entries(id):
			continue
		if obstacle.has_point(to):
			return []
		obstacles.append(obstacle)
		var route := obstacle.grow(4.0)
		for corner: Vector2 in [route.position, Vector2(route.end.x, route.position.y), route.end, Vector2(route.position.x, route.end.y)]:
			if desk_reachable(corner, manual):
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

# The independent bell has its own cooldown; never enter the legacy toy
# reward path. The foreground pose is local and cannot move the saved home.
func face_ball(center: Vector2) -> void:
	var side := signf(center.x - app.desktop_foot().x)
	if side != 0.0:
		facing = side
		motion.body.flip_h = side < 0.0 if actor == "claude" else side > 0.0

func reset_ball_pose() -> void:
	motion.deformation_root.position = Vector2.ZERO
	motion.deformation_root.rotation = 0.0

func ball_pose() -> void:
	var layer: Node2D = motion.deformation_root
	var bounds: Rect2 = app.desk_furniture.bounds("bell_ball")
	var center := bounds.get_center()
	face_ball(center)
	if state == "desk_ball_notice":
		var t := clampf(1.0 - remaining / BALL_NOTICE, 0, 1)
		layer.rotation = facing * sin(PI * t) * .067
		return
	var reach := 0.0
	var turn := 0.0
	if state == "desk_ball_push":
		var t := clampf(1.0 - remaining / BALL_PUSH, 0, 1)
		reach = smoothstep(.3, .94, t) - sin(PI * t) * .12
		turn = reach * .10
	else:
		var elapsed := BALL_TRACK - remaining
		reach = 1.0 - smoothstep(0, .24, elapsed)
		var shift := center.distance_to(ball_origin) / maxf(1.0, bounds.size.x)
		turn = reach * .10 + (1.0 - reach) * lerpf(-.05, .058, minf(1, shift)) * (1.0 - smoothstep(.78, BALL_TRACK, elapsed))
	layer.position = Vector2(facing * ball_reach, -1.4) * reach
	layer.rotation = facing * turn

func ball_edge_px(bounds: Rect2) -> float:
	var scale_px: float = app.desktop_view.window_factor()
	scale_px *= Profiles.life_multiplier(actor, app.art)
	var span := bounds.size.x / scale_px
	if actor == "bigmouth" and app.art.has_method("m16_life_active") and app.art.m16_life_active():
		return fit.body.x * .47 * app.desktop_view.window_factor()
	if actor not in BALL_EDGE:
		return float(fit.body.x) * .44 * scale_px
	var shape: Array = BALL_EDGE[actor]
	for i in range(1, BALL_SPANS.size()):
		if span <= BALL_SPANS[i]:
			var blend := clampf(inverse_lerp(BALL_SPANS[i - 1], BALL_SPANS[i], span), 0, 1)
			return lerpf(shape[i - 1], shape[i], blend) * scale_px
	return float(shape[-1]) * scale_px

func ball_windup(bounds: Rect2) -> void:
	ball_origin = bounds.get_center()
	# The visible ball is 34/48 of its square window. Reach from the
	# supporting foot towards that outline, not the transparent margin.
	var gap: float = absf(ball_origin.x - app.desktop_foot().x) - bounds.size.x * 17.0 / 48.0
	# A few pixels of overlap cover rounding without making the ball
	# jump while the visible silhouettes are still apart.
	ball_reach = clampf((gap - ball_edge_px(bounds)) / app.desktop_view.window_factor() + 5.0, 3.0, 38.0)
	enter("desk_ball_push", BALL_PUSH)

func finish_ball_watch() -> void:
	reset_ball_pose()
	var manager = app.desk_furniture
	var distance: float = manager.bounds("bell_ball").get_center().distance_to(ball_origin)
	if not ball_followed and can_walk() and manager.rolled.is_empty() and distance > 8.0 and (desk_manual or (life.mode == "free" and life.activity != "quiet")):
		var plan := desk_plan("bell_ball", desk_manual)
		if plan.has("point"):
			var length := 0.0
			var at: Vector2 = app.desktop_foot()
			for point: Vector2 in plan.route:
				length += at.distance_to(point)
				at = point
			# A chase is optional. Don't detour around the desktop or run
			# a second push if the round trip can't stay short and legal.
			if length > 4.0 and length <= distance * 1.4 + 10.0 and (desk_manual or not route_near_input(app.desktop_foot(), plan.route)):
				ball_followed = true
				start_desk_walk(plan.point, plan.route)
				return
	finish_desk_activity()

func update_desk_visit(dt: float) -> void:
	var furniture_manager = app.desk_furniture
	# Press alone is not a drag. P02 cancels the target at the first
	# threshold crossing, and on storage. Do not cancel on a second tap.
	if interaction_id == "bed" and not furniture_manager.is_legacy_bed(interaction_id):
		idle()
		return
	if not interaction_id.is_empty() and (interaction_id not in furniture_manager.windows or not furniture_manager.windows[interaction_id].visible):
		idle()
		return
	match state:
		"desk_glance":
			if remaining <= 0.0:
				idle()
		"desk_travel":
			if remaining <= 0.0:
				desk_failed("路有点远，试试挪近一点")
			elif not furniture_manager.grabbed.is_empty():
				speed = 0.0
			elif desk_layout_changed():
				replan_desk_walk()
			elif not desk_reachable(desk_goal, desk_manual):
				desk_failed("这里放不下，往里挪一点")
			elif desk_walk_stalled(dt):
				desk_failed("走不动了，挪一下家具")
			elif walk_desktop(dt):
				arrive_at_desk_piece()
		"desk_board":
			if desk_layout_changed():
				if not desk_board_still_clear():
					replan_desk_walk()
					return
				remember_desk_layout()
			move_desk_foot(desk_board_point(desk_seat_from, desk_seat_to, board_progress(), interaction_id))
			if remaining <= 0.0:
				enter("desk_settle", DESK_SETTLE)
				if interaction_id == "cushion":
					refresh_desk_lip()
		"desk_settle", "desk_sleep":
			if not desk_seat_valid():
				desk_surface_moved()
			elif remaining <= 0.0:
				if state == "desk_settle":
					var nap: float = Profiles.FURNITURE.bed.time if interaction_id == "bed" else rng.randf_range(75.0, 155.0) * personality.sleep
					enter("desk_sleep", nap)
				else:
					wake_desk_nap()
		"desk_wake":
			if desk_napping() and not desk_seat_valid():
				desk_surface_moved()
			elif remaining <= 0.0:
				if not desk_napping():
					idle()
					return
				clear_desk_pose()
				leaving_cushion = true
				if desk_layout_changed() or not desk_reachable(desk_goal, desk_manual):
					replan_desk_walk()
				else:
					start_desk_walk(desk_goal)
		"desk_ball_notice":
			if remaining <= 0.0:
				reset_ball_pose()
				var approach := desk_plan("bell_ball", desk_manual)
				if not approach.has("point") or not can_walk():
					finish_desk_activity()
				else:
					start_desk_walk(approach.point, approach.route)
		"desk_ball_push":
			if furniture_manager.bounds("bell_ball").get_center() != ball_origin or not furniture_manager.rolled.is_empty():
				finish_desk_activity()
			elif remaining <= 0.0:
				furniture_manager.push_ball(facing)
				enter("desk_ball", BALL_TRACK)
		"desk_ball":
			if remaining <= 0.0:
				finish_ball_watch()
		"desk_bowl_look":
			if remaining <= 0.0:
				furniture_manager.animate("bowl", 0.0, false)
				enter("desk_eat", rng.randf_range(4.5, 6.0))
		_:
			if remaining <= 0.0:
				finish_desk_activity()

func walk_desktop(dt: float) -> bool:
	if stroll_start.is_finite() and clock < stroll_glance:
		return false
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
		cooldowns["turn"] = clock + DESK_TURN_SECONDS
	if clock < float(cooldowns.get("turn", 0.0)):
		return false
	var factor: float = app.desktop_view.window_factor()
	var desired := minf(float(config.speed) * factor, maxf(7.0, distance.length() * 4.0))
	desk_speed = move_toward(desk_speed, desired, dt * DESK_ACCEL * factor)
	desk_position = desk_position.move_toward(desk_route, desk_speed * dt)
	move_desk_foot(desk_position)
	speed = (direction if direction != 0.0 else 1.0) * desk_speed / maxf(factor, .01)
	return false

func clear_chicken_settle() -> void:
	if chicken_settle_until > 0.0:
		chicken_settle_until = 0.0
		motion.deformation_root.rotation = 0.0

func arrive_at_desk_piece() -> void:
	if window_glance != null and window_glance.engaged:
		if app.desktop_foot().distance_to(desk_goal) > 2.0:
			idle()
			return
		move_desk_foot(desk_goal)
		if not app.desktop_foot().is_equal_approx(desk_goal):
			idle()
			return
		if window_glance is IconVisit and window_glance.backing:
			idle()
			return
		enter("desk_glance",window_glance.duration(self))
		return
	if stroll_start.is_finite():
		finish_stroll()
		return
	if interaction_id.is_empty() or ball_followed or leaving_cushion or desk_returning:
		var tidy := actor == "deepseek" and interaction_id == "bell_ball" and ball_followed and not desk_returning
		finish_desk_activity()
		if tidy and state == "idle":
			chicken_settle_until = clock + CHICKEN_SETTLE
		return
	var manager = app.desk_furniture
	var bounds: Rect2 = manager.bounds(interaction_id)
	var direction := signf(bounds.get_center().x - app.desktop_foot().x)
	if direction != 0.0:
		facing = direction
		motion.body.flip_h = direction < 0.0 if actor == "claude" else direction > 0.0
	var duration := 0.0
	if interaction_id in manager.USE:
		var spec: Dictionary = manager.USE[interaction_id]
		duration = rng.randf_range(spec.duration.x, spec.duration.y)
	match interaction_id:
		"cushion", "bed":
			desk_seat_from = app.desktop_foot()
			desk_seat_to = desk_seat(interaction_id)
			if desk_reachable(desk_seat_to, desk_manual):
				desk_speed = 0.0
				enter("desk_board", DESK_BOARD)
			else:
				desk_failed("这里放不下，往里挪一点")
		"bowl":
			# A manual second visit may precede the previous snack’s refill.
			# Only finish_use() for this visit should schedule the next one.
			manager.bowl_refill_at = 0.0
			manager.animate(interaction_id, 0.0, true)
			enter("desk_bowl_look", 1.05)
		"bell_ball":
			ball_windup(bounds)
		_:
			manager.animate(interaction_id, 2.0)
			desk_observe_started = clock
			enter("desk_observe", duration)

func desk_observe_pose() -> void:
	# Do not move either foot. Only the player's existing six-note
	# melody supplies a beat; an autonomous visit never turns it on.
	var age := clock - desk_observe_started
	var weight := smoothstep(0, .36, age) * smoothstep(0, .42, remaining)
	var attention := 0.0
	if interaction_id == "music_box":
		attention = .052 * (1.0 - smoothstep(1.52, 3.22, age))
		if furniture_music:
			var beat := clampf(1.0 - furniture_note_wait / DESK_NOTE_INTERVAL, 0, 1)
			attention = .021 - .047 * cos(TAU * beat)
	else:
		# Lean in while the leaves are in motion, then take a second look.
		attention = .066 * (1.0 - smoothstep(.94, 1.70, age))
		attention += .034 * smoothstep(1.65, 2.22, age) * (1.0 - smoothstep(2.68, 3.52, age))
	motion.deformation_root.rotation = facing * weight * attention

func board_progress() -> float:
	# First .10 seconds are a stationary take-off. Use the preflighted arc.
	return smoothstep(.10, DESK_BOARD, DESK_BOARD - remaining)

func desk_napping() -> bool:
	return interaction_id in ["cushion", "bed"] and state in ["desk_settle", "desk_sleep", "desk_wake"]

func wake_desk_nap() -> void:
	# This is a visit, not the persistent camp sleep toggle. A repeat menu
	# click while stretching must not start another wake or set camp.sleep.
	if desk_napping() and state != "desk_wake":
		enter("desk_wake", DESK_WAKE)

func desk_surface_moved() -> void:
	desk_failed("%s挪动了，请重新点一下" % Profiles.FURNITURE[interaction_id].name)

func desk_seat_valid() -> bool:
	return (desk_target_bounds == app.desk_furniture.bounds(interaction_id)
		and desk_window_size == app.companion_window.size
		and desk_seat_to.distance_to(app.desktop_foot()) < 2.0)

func desk_pose(reduced: bool) -> void:
	# Animate around the grounded foot, not the sprite center. A supported
	# cloud still breathes without bobbing away from the cushion.
	var rise := 0.0
	if state == "desk_board":
		var elapsed := DESK_BOARD - remaining
		if config.move != "float":
			rise = -.048 * sin(PI * clampf(elapsed / .15, 0, 1)) + .025 * sin(PI * board_progress())
	elif state == "desk_settle":
		var t := clampf(1.0 - remaining / DESK_SETTLE, 0, 1)
		rise = -.048 * sin(PI * t)
		if desk_lip.visible:
			desk_lip.modulate.a = smoothstep(0, .28, t)
	elif state == "desk_sleep":
		rise = maxf(.016, 2.5 * float(config.breath)) * (.5 - .5 * cos(TAU * clock / float(config.period)))
	elif state == "desk_wake":
		var t := 1.0 - remaining / DESK_WAKE
		rise = .024 * sin(PI * t)
		if desk_lip.visible:
			desk_lip.modulate.a = 1.0 - smoothstep(.52, .96, t)
	motion.motion_root.scale = Vector2.ONE if reduced else Vector2(1.0 - rise * .32, 1.0 + rise)

func refresh_desk_lip() -> void:
	if desk_lip.texture == null:
		return
	# The legacy lip starts at 75% of the independent window, far below
	# the 56% seat. Sample only a curved, shallow fold from the live pad.
	# The UVs line up with the lower window regardless of pet/DPI ratio.
	var bounds: Rect2 = app.desk_furniture.bounds(interaction_id)
	var factor: float = app.desktop_view.window_factor()
	var local_pad := Rect2((bounds.position - Vector2(app.companion_window.position)) / factor, bounds.size / factor)
	var width := minf(float(fit.footprint) * .5 + 2.0, local_pad.size.x * .42)
	var depth := 1.45 + float(fit.lip) * .45
	var contour := PackedVector2Array()
	var texels := PackedVector2Array()
	var tint := PackedColorArray()
	var sections: Array[PackedInt32Array] = []
	# Feather the contact edge; no hard horizontal slice through paws.
	for k in 9:
		var x := k / 4.0 - 1.0
		var edge := -depth + x * x * 3.0
		for y in [edge - 1.6, edge + .5, 7.0]:
			var vertex := foot() + Vector2(x * width, y)
			contour.append(vertex)
			texels.append((vertex - local_pad.position) / local_pad.size * desk_lip.texture.get_size())
			tint.append(Color(1, 1, 1, 0 if y < edge else 1))
		if k > 0:
			for row in 2:
				var i := k * 3 + row
				sections.append(PackedInt32Array([i - 3, i, i + 1, i - 2]))
	desk_lip.polygon = contour
	desk_lip.uv = texels
	desk_lip.vertex_colors = tint
	desk_lip.polygons = sections
	desk_lip.modulate.a = 0.0
	desk_lip.show()

func clear_desk_pose() -> void:
	if motion != null:
		motion.motion_root.scale = Vector2.ONE
	if desk_lip != null and (desk_lip.visible or interaction_id == "bed"):
		desk_lip.hide()
		motion.contact_alpha = 0.0
		motion.ground_shadow_alpha = 1.0
		motion.draw_shadow = true
		motion.queue_redraw()

func end_desk_visit() -> void:
	if window_glance != null:
		if window_glance.engaged:
			window_rearm = clock + 15.0
			if state == "desk_glance":
				motion.deformation_root.rotation = 0.0
				motion.deformation_root.scale = Vector2.ONE
		window_glance = null
	if state == "desk_observe":
		desk_observe_started = 0.0
		motion.deformation_root.rotation = 0.0
	if interaction_id == "bell_ball" and state.begins_with("desk_"):
		reset_ball_pose()
		ball_origin = Vector2.ZERO
		ball_reach = 0.0
	stroll_start = Vector2.INF
	clear_stroll_glance()
	desk_still = 0.0
	desk_best_left = 0.0
	desk_replans = 0
	desk_obstacles.clear()
	if not state.begins_with("desk_") and not desk_manual:
		return
	clear_desk_pose()
	if not interaction_id.is_empty():
		app.desk_furniture.finish_use(interaction_id)
	desk_seat_from = Vector2.ZERO
	desk_seat_to = Vector2.ZERO
	desk_route_points.clear()
	desk_target_bounds = Rect2()
	desk_work_area = Rect2i()
	desk_window_size = Vector2i()
	desk_goal = Vector2.ZERO
	desk_route = Vector2.ZERO
	desk_speed = 0.0
	leaving_cushion = false
	desk_manual = false
	desk_home = Vector2.INF
	desk_returning = false

func toggle_desk_music() -> void:
	if furniture_music:
		stop_furniture_music()
	else:
		furniture_music = true
		furniture_note = 0
		furniture_note_wait = 0.0
