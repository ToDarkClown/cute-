extends Node2D
const BattleFX = preload("res://scripts/garden_guard/s5_battle_fx.gd")
const Balance = preload("res://scripts/garden_guard/s5_balance.gd")
const GuardAnimation = preload("res://scripts/garden_guard/s5_guard_animation.gd")
static var bar_styles: Dictionary = {}
const Finish = preload("res://scripts/garden_guard/s7_character_finish.gdshader")
# Body center, half size, reflected shadow and surface gloss in the source cell.
const FINISHES := {
	"bigmouth": [Vector2(-1,24),Vector2(47,37),Color("d68068"),0.0],
	"healer": [Vector2(-9,30),Vector2(32,30),Color("da8766"),0.0],
	"longneck": [Vector2(1,4),Vector2(39,55),Color("ce705f"),0.0],
	"fog": [Vector2(0,4),Vector2(54,40),Color("b48aa4"),0.0],
	"mushroom": [Vector2(-3,0),Vector2(49,47),Color("d5836b"),.32],
	"bell": [Vector2(0,4),Vector2(41,49),Color("cd8968"),0.0],
	"slime": [Vector2(0,31),Vector2(36,28),Color("d57866"),.97],
	"armadillo": [Vector2(5,30),Vector2(36,29),Color("ba5e49"),.55],
}
static var finishes: Dictionary = {}
const HARE_STRIDE := 25.0
const HARE_LIFT := 8.5
const HARE_TAKEOFF := 6.0 / 36.0
const HARE_TOUCHDOWN := 27.0 / 36.0
const HARE_HOP_SOLE := 60.0 # Ground at y=156 on every 192px cell.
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
var guard_faces_right := false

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
var brass_slow_font: Font # Only set for G022 W2 guards; status itself is untouched.
var status_overlay: Node2D
var status_clock := 0.0
var recovery_time := 0.0
var support_art := false
var observed_tick := -1
var previous_distance := 0.0
var current_distance := 0.0
var idle_head_offset := INF
var hopping_hare := false
var hare_last_ground := Vector2.ZERO
var hare_has_sample := false
var hare_travel := 0.0
var hare_still_seconds := 0.0
var hare_air := 0.0
var hare_ground_shift := Vector2.ZERO
var base_sprite_pos := Vector2.ZERO
var skill_push: Dictionary = {}
var skill_hit: Dictionary = {}
var skill_boost: Dictionary = {}
var skill_interrupt: Dictionary = {}
var knock_shift := Vector2.ZERO
var knock_air := 0.0
var knock_scale := Vector2.ONE
var knock_rot := 0.0
var knock_tint := 0.0
var hit_flash := 0.0
var interrupt_flash := 0.0
var boost_lift := 0.0
var boost_scale := Vector2.ONE
var boost_tint := Color.WHITE

var m14_head_metric:Callable

static func actual_idle_head_offset(texture:Texture2D)->float:
	var image:=texture.get_image()
	if image==null or image.is_empty():return INF
	if image.is_compressed():image.decompress()
	var visible_pixels:=image.get_used_rect()
	return float(visible_pixels.position.y)/image.get_height()*texture.get_height()-texture.get_height()*.5

func head_anchor() -> Vector2:
	if is_inf(idle_head_offset):
		var frames := sprite.sprite_frames
		if frames.has_animation(&"idle") and frames.get_frame_count(&"idle") > 0:
			var texture := frames.get_frame_texture(&"idle", 0)
			idle_head_offset=m14_head_metric.call(texture) if m14_head_metric.is_valid() else actual_idle_head_offset(texture)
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
	return maxf(-92.0 if grounded and actor == "longneck" else -72.0,14.0-position.y)

func flash_recovery() -> void:
	recovery_time = .38
	queue_redraw()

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
		BattleFX.draw_statuses(status_overlay,statuses,status_clock,badge_height(),ground_y if grounded else 0.0,
			1.0 if sprite.flip_h else -1.0, current_pose == "move",brass_slow_font))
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
		sprite.set_meta("battle_sheet", frames)
	sprite.scale = Vector2.ONE*factor
	# Frame canvases preserved; foot pivot calibrated from original alpha bounds.
	sprite.position = Vector2(0,-52*factor) if actor in ["mushroom","bell"] else Vector2(0,-62*factor) if actor != "bunny" else Vector2(0,-30*factor)
	base_sprite_pos = sprite.position
	add_child(sprite)
	set_pose("idle")
	if hopping_hare:
		sprite.position.y = 2.0 - 60.0 * sprite.scale.y
		base_sprite_pos = sprite.position

# Called after equipment changes. Never replace a palette, skin or external material.
func finish_battle_sprite(outfit: Dictionary) -> void:
	if not FINISHES.has(actor): return
	if outfit.get("skin","default") != "default" or not outfit.get("color","").is_empty():
		if sprite.material == finishes.get(actor): sprite.material = null
		return
	if sprite.material != null: return
	if not finishes.has(actor):
		var material := ShaderMaterial.new()
		var spec: Array = FINISHES[actor]
		material.shader = Finish
		material.set_shader_parameter("body",spec[0])
		material.set_shader_parameter("extent",spec[1])
		material.set_shader_parameter("shade",Vector3(spec[2].r,spec[2].g,spec[2].b))
		material.set_shader_parameter("sheen",spec[3])
		finishes[actor] = material
	sprite.material = finishes[actor]

func _sample_hare_move(frame: int) -> void:
	if sprite.animation != &"move":
		sprite.animation = &"move"
	if sprite.is_playing():
		sprite.pause()
	if sprite.frame != frame:
		sprite.set_frame_and_progress(frame,0.0)


func set_pose(value: String) -> void:
	if current_pose == value and sprite.animation == value: return
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(value) and sprite.sprite_frames.get_frame_count(value) > 0:
		current_pose = value
		if hopping_hare and value == "move":
			_sample_hare_move(0)
		else:
			sprite.play(value)

func face_nearest_entry(paths: Array) -> void:
	var nearest := INF
	for path in paths:
		if path.is_empty(): continue
		var entry := Vector2(path[0][0], path[0][1])
		var distance := position.distance_squared_to(entry)
		if distance < nearest:
			nearest = distance
			guard_faces_right = entry.x > position.x
	apply_guard_facing()

func face_guard_target(x: float) -> void:
	if not is_equal_approx(x, position.x):
		guard_faces_right = x > position.x
	apply_guard_facing()

func sync_m18_form(route: String, tier: int) -> void:
	var old := sprite.sprite_frames
	var form := route + "_" + str(tier) if tier > 0 else ""
	if old.get_meta(&"m18_form", "") == form:
		return
	var skin := str(old.get_meta(&"m18_skin"))
	var next := preload("res://scripts/garden_guard/m18_abstract_skins.gd").build_actor_frames(actor, skin, "battle", null, route, tier)
	if next == null or next == old:
		return
	sprite.sprite_frames = next
	idle_head_offset = INF
	current_pose = ""
	render_guard()


func uses_m18_body() -> bool:
	return sprite.sprite_frames != null and sprite.sprite_frames.has_meta(&"m18_skin")

func apply_guard_facing() -> void:
	# The sheets differ in handedness. Mirror only the body, never the HUD.
	var evolved := bool(get_meta(&"m8_art_ready", false))
	var native_right: bool = actor == "claude"
	match actor:
		"bigmouth": native_right = not evolved
		"longneck", "fog": native_right = evolved
		"mushroom": native_right = not evolved and sprite.animation == &"attack"
		"deepseek": native_right = not evolved or sprite.animation != &"idle"
	if has_meta(&"m12_v2_body"):
		native_right=bool(get_meta(&"m12_v2_directions",{}).get(sprite.animation,get_meta(&"m12_v2_native_right")))
	if uses_m18_body():
		native_right = true
	# A sculpted Chinese glyph must remain readable. Combat targeting still
	# uses guard_faces_right independently of this non-directional body.
	var upright: bool = actor == "fog" and uses_m18_body() and sprite.sprite_frames.get_meta("m18_skin") == "m18_skin_fog_word3d"
	sprite.flip_h = not upright and guard_faces_right != native_right
	if is_instance_valid(landing):
		landing.flip_h = not upright and guard_faces_right != (uses_m18_body() or actor in ["bigmouth", "claude", "deepseek"])

func enable_guard_animation() -> void:
	guard_animation = GuardAnimation.new(actor)
	var config := guard_animation.profile
	animation_pace = config.idle_rate
	foot_offset = config.foot

func begin_landing(effect: AnimatedSprite2D) -> void:
	landing = effect
	apply_guard_facing()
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

# AnimatedSprite2D.flip_h mirrors the atlas only. Its label stays readable.
var merit_label: Label

func sync_merit(frames: SpriteFrames) -> void:
	if merit_label != null:
		merit_label.hide()
	if frames.get_meta(&"m18_skin", "") != "m18_skin_bell_muyu":
		return
	var tile := frames.get_frame_texture(sprite.animation, sprite.frame) as AtlasTexture
	if tile == null:
		return
	var coord := Vector2i(tile.region.position / tile.region.size)
	var index := coord.y * 4 + coord.x
	var form := String(frames.get_meta(&"m18_form", ""))
	if index not in [9, 10, 15] and not (form.is_empty() and index in [11, 14]):
		return
	if merit_label == null:
		merit_label = Label.new()
		merit_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		merit_label.add_theme_font_override("font", preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf"))
		merit_label.add_theme_font_size_override("font_size", 22)
		merit_label.add_theme_constant_override("outline_size", 5)
		merit_label.add_theme_color_override("font_outline_color", Color("854018"))
		merit_label.add_theme_color_override("font_color", Color("ffed98"))
		merit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		merit_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		merit_label.size = Vector2(112, 40)
		merit_label.scale = Vector2.ONE * 0.55
		sprite.add_child(merit_label)
	merit_label.text = "功德+2" if form == "bell_duet_2" and index == 15 else "功德+1"
	merit_label.position = sprite.offset + Vector2(-30.8, -68 if index == 9 else -72)
	merit_label.show()

func render_guard() -> void:
	var machine := guard_animation
	var state := machine.state
	var progress := machine.progress()
	var clip := machine.clip
	var frames := sprite.sprite_frames
	if frames == null:
		return
	var m18_body := uses_m18_body()
	# The legacy fog aura sheet fills the whole frame with clouds. The
	# battlefield uses its existing mist effect around the planted body.
	if actor == "fog" and clip == &"aura" and not m18_body and not has_meta(&"m12_v2_body"):
		clip = &"idle"
	# Older art used the same "hurt" track for terminal and ordinary impacts.
	# V2 has separately drawn tracks. Use the real event/timing without editing the machine.
	var actual_hurt:bool=false
	if has_meta(&"m12_v2_body") or (m18_body and actor != "bigmouth"):
		if state==&"death":
			clip=&"death"
		elif machine.hurt_left>0.0 and state in [&"idle",&"idle_special",&"attack_recovery"]:
			actual_hurt=true
			clip=&"hurt"
	if not frames.has_animation(clip) or frames.get_frame_count(clip) == 0:
		clip = &"attack" if clip == &"skill" and frames.has_animation(&"attack") else &"idle"
	var animated_idle := state in [&"idle", &"idle_special", &"spawn"]
	if animated_idle and not actual_hurt and frames.has_animation(&"idle") and frames.get_frame_count(&"idle") > 0:
		set_pose("idle")
		if not sprite.is_playing():
			sprite.play(&"idle")
		sprite.speed_scale = animation_pace if presentation_awake and not reduced_motion else 0.0
	elif frames.has_animation(clip) and frames.get_frame_count(clip) > 0:
		set_pose(String(clip))
		if sprite.is_playing():
			sprite.pause()
		var last := frames.get_frame_count(clip) - 1
		var impact := mini(last, 2 if m18_body else machine.profile.impact_frame)
		var frame := impact
		match state:
			&"attack_windup": frame = floori(progress * impact)
			&"attack_recovery": frame = roundi(lerpf(impact, last, progress))
			&"heal", &"skill":
				frame = roundi(progress * last) if m18_body else roundi(lerpf(impact, last, progress))
			&"retire", &"death", &"celebrate": frame = roundi(progress * last)
		if actual_hurt:frame=roundi(clampf(1.-machine.hurt_left/GuardAnimation.HURT_SECONDS,0.,1.)*last)
		if sprite.frame != frame:
			sprite.set_frame_and_progress(frame, 0.0)
	apply_guard_facing()
	if actor == "bell":
		sync_merit(frames)
	var stretch := 0.0
	if not reduced_motion:
		match state:
			&"idle": stretch = sin(machine.idle_clock * 1.5 + position.x * .025) * .012
			&"idle_special":
				# One small gesture per existing idle interval. Both ends rest at
				# the original pose and the sole is re-anchored below.
				var beat := sin(progress * PI)
				match actor:
					"bigmouth": stretch = -.054 * beat * beat
					"longneck": stretch = .042 * beat * beat
					"healer": stretch = -.034 * absf(sin(progress * TAU))
					"mushroom": stretch = -.048 * sin(progress * TAU) * beat
					"bell": stretch = .038 * sin(progress * TAU * 2) * beat
					"fog": stretch = .044 * beat
					_: stretch = sin(progress * TAU) * .025
			&"attack_windup": stretch = -.06 * progress
			&"attack_release", &"heal", &"skill": stretch = .06 * (1.0 - progress)
			&"attack_recovery": stretch = .02 * sin(progress * TAU)
			&"death": stretch = -.12 * progress
	sprite.scale = Vector2(1.0 - stretch * .5, 1.0 + stretch) * sprite_factor
	if boost_scale != Vector2.ONE:
		sprite.scale = Vector2(sprite.scale.x * boost_scale.x, sprite.scale.y * boost_scale.y)
	var pivot := foot_offset
	if uses_m18_body():
		# M18 guardian sheets share a foot at y=224 in a 256px source cell.
		pivot = 48.0
	elif actor == "fog" and not has_meta(&"m12_v2_body"):
		if clip == &"attack":
			pivot = 40.0 if sprite.frame == 0 else 58.0
		elif clip in [&"idle", &"hurt"] and sprite.frame == 1:
			pivot = 45.0
	current_foot_offset = pivot
	sprite.position.y = ground_y - pivot * sprite.scale.y - result_lift - boost_lift
	var hurt := machine.hurt_left / GuardAnimation.HURT_SECONDS
	var base_mod := Color(1.0, 1.0 - hurt * .25, 1.0 - hurt * .16)
	sprite.modulate = Color(base_mod.r * boost_tint.r, base_mod.g * boost_tint.g, base_mod.b * boost_tint.b, 1.0)
	modulate.a = 1.0 - progress if state in GuardAnimation.TERMINAL else 1.0
	if is_instance_valid(landing):
		landing.speed_scale = 1.0 if presentation_awake and not reduced_motion else 0.0
		if landing.has_meta("cosmetic_rig"):
			landing.get_meta("cosmetic_rig").presentation_paused = not presentation_awake
		if state != &"spawn" or reduced_motion:
			end_landing()

func _render_hare_stride(dt: float) -> void:
	var delta := position - hare_last_ground if hare_has_sample else Vector2.ZERO
	hare_last_ground = position
	hare_has_sample = true
	var moving: bool = current_pose == "move"
	var interrupted := reduced_motion or not moving or "frozen" in statuses
	if not interrupted and (not presentation_awake or combat_speed <= 0.0):
		return
	sprite.scale = Vector2.ONE * sprite_factor
	var step := delta.length()
	if interrupted or step > HARE_STRIDE * 1.5:
		hare_travel = 0.0
		hare_still_seconds = 0.0
	elif step > .015:
		hare_travel = fposmod(hare_travel + step,HARE_STRIDE)
		hare_still_seconds = 0.0
	else:
		hare_still_seconds += dt * combat_speed
		# Finish a blocked hop in place after the gap between simulation ticks.
		if hare_still_seconds > .05 and hare_travel > 0.0:
			hare_travel += dt * combat_speed * HARE_STRIDE / .14
			if hare_travel >= HARE_STRIDE:
				hare_travel = 0.0

	hare_ground_shift = Vector2.ZERO
	hare_air = 0.0
	if moving:
		var count := sprite.sprite_frames.get_frame_count(&"move")
		var sample := hare_travel * count / HARE_STRIDE
		var nearest := roundi(sample)
		_sample_hare_move(nearest % count)
		var phase := float(nearest) / count
		# Lift is baked. Correct only sub-frame travel while the toes are planted.
		if phase > HARE_TAKEOFF and phase < HARE_TOUCHDOWN:
			var flight := inverse_lerp(HARE_TAKEOFF,HARE_TOUCHDOWN,phase)
			hare_air = HARE_LIFT * sin(PI * flight)
		elif step > .015 and not interrupted:
			hare_ground_shift = delta.normalized() * ((nearest - sample) * HARE_STRIDE / count)
	sprite.position = hare_ground_shift + Vector2(0.0,2.0 - HARE_HOP_SOLE * sprite_factor)


func trigger_skill_push(from_world: Vector2, to_world: Vector2, lift: float, duration: float, b_tier: bool) -> void:
	if reduced_motion or duration <= 0.01:
		clear_skill_push()
		return
	var delta := from_world - to_world
	if delta.length_squared() < 4.0:
		clear_skill_push()
		return
	var push_dir := (-delta).normalized()
	skill_push = {
		"delta": delta,
		"dir": push_dir,
		"lift": lift,
		"duration": duration,
		"age": 0.0,
		"b_tier": b_tier,
	}
	advance_skill_push(0.0, false)

func trigger_skill_hit(dir_vec: Vector2, strength: float = 1.0) -> void:
	if reduced_motion or guard_animation != null:
		return
	var d := dir_vec.normalized() if dir_vec.length_squared() > 0.01 else Vector2.RIGHT
	skill_hit = {"dir": d, "strength": clampf(strength, 0.45, 1.35), "duration": 0.25, "age": 0.0}
	advance_skill_push(0.0, false)

func trigger_skill_boost(style: String) -> void:
	if style == "heal":
		flash_recovery()
	if reduced_motion:
		return
	var dur := 0.46 if style == "drum" else 0.36
	skill_boost = {"style": style, "duration": dur, "age": 0.0}
	advance_skill_push(0.0, false)

func trigger_skill_interrupt() -> void:
	if reduced_motion or guard_animation != null:
		return
	skill_interrupt = {"duration": 0.28, "age": 0.0}
	advance_skill_push(0.0, false)

func clear_skill_push() -> void:
	var had := not skill_push.is_empty() or not skill_hit.is_empty() or not skill_boost.is_empty() or not skill_interrupt.is_empty() or knock_shift != Vector2.ZERO or knock_rot != 0.0 or boost_lift != 0.0
	skill_push.clear()
	skill_hit.clear()
	skill_boost.clear()
	skill_interrupt.clear()
	knock_shift = Vector2.ZERO
	knock_air = 0.0
	knock_scale = Vector2.ONE
	knock_rot = 0.0
	knock_tint = 0.0
	hit_flash = 0.0
	interrupt_flash = 0.0
	boost_lift = 0.0
	boost_scale = Vector2.ONE
	boost_tint = Color.WHITE
	if had and is_instance_valid(sprite):
		if guard_animation == null and not hopping_hare:
			sprite.position = base_sprite_pos
			sprite.scale = Vector2.ONE * sprite_factor
		elif guard_animation != null:
			render_guard()
		sprite.rotation = 0.0
		sprite.modulate = Color.WHITE
		queue_redraw()

func advance_skill_push(dt: float, relax: bool) -> void:
	if relax:
		clear_skill_push()
		return
	var dirty := false
	# 1. Guardian celebratory / battle-cry boost (Radish Soup & Work Drum)
	if not skill_boost.is_empty():
		skill_boost.age = float(skill_boost.age) + dt
		var b_dur: float = float(skill_boost.duration)
		var bu: float = clampf(float(skill_boost.age) / b_dur, 0.0, 1.0)
		if bu >= 1.0:
			skill_boost.clear()
			boost_lift = 0.0
			boost_scale = Vector2.ONE
			boost_tint = Color.WHITE
		elif skill_boost.style == "heal":
			var hop := sin(PI * clampf(bu / 0.72, 0.0, 1.0)) if bu < 0.72 else 0.0
			var settle := sin(PI * clampf((bu - 0.72) / 0.28, 0.0, 1.0)) if bu >= 0.72 else 0.0
			boost_lift = 10.5 * hop
			boost_scale = Vector2(1.0 - 0.12 * hop + 0.14 * settle, 1.0 + 0.16 * hop - 0.12 * settle)
			var glow := maxf(0.0, 1.0 - bu / 0.52)
			boost_tint = Color(1.0 + glow * 0.22, 1.0 + glow * 0.42, 1.0 + glow * 0.20, 1.0)
		else:
			# Double-beat festival war-drum bounce ("DON! DON!")
			var b1 := sin(PI * clampf(bu / 0.34, 0.0, 1.0)) if bu < 0.34 else 0.0
			var b2 := sin(PI * clampf((bu - 0.34) / 0.46, 0.0, 1.0)) if (bu >= 0.34 and bu < 0.80) else 0.0
			var hop := maxf(b1 * 0.78, b2 * 1.08)
			var land := sin(PI * clampf((bu - 0.80) / 0.20, 0.0, 1.0)) if bu >= 0.80 else 0.0
			boost_lift = 9.5 * hop
			boost_scale = Vector2(1.0 - 0.10 * hop + 0.13 * land, 1.0 + 0.15 * hop - 0.11 * land)
			var fire := maxf(b1 * 0.65, b2 * 0.95)
			boost_tint = Color(1.0 + fire * 0.45, 1.0 + fire * 0.28, 1.0 + fire * 0.06, 1.0)
		if guard_animation != null:
			render_guard()
		dirty = true

	# 2. Enemy knockback slide (Grass Hedge)
	if not skill_push.is_empty():
		skill_push.age = float(skill_push.age) + dt
		var dur: float = float(skill_push.duration)
		var u: float = clampf(float(skill_push.age) / dur, 0.0, 1.0)
		if u >= 1.0:
			skill_push.clear()
			knock_shift = Vector2.ZERO
			knock_air = 0.0
			knock_scale = Vector2.ONE
			knock_rot = 0.0
			knock_tint = 0.0
		else:
			var launch_delay := 0.045
			var slide_dur := maxf(0.10, dur * 0.68)
			var slide_u: float = clampf((float(skill_push.age) - launch_delay) / slide_dur, 0.0, 1.0)
			var travel: float = 1.0 - pow(1.0 - slide_u, 3.2)
			var delta: Vector2 = skill_push.delta
			var push_dir: Vector2 = skill_push.dir
			var b_tier: bool = bool(skill_push.b_tier)
			knock_shift = delta * (1.0 - travel)
			knock_air = float(skill_push.lift) * sin(PI * slide_u) if slide_u > 0.0 and slide_u < 1.0 else 0.0
			var tilt_sign: float = 1.0 if push_dir.x >= 0.0 else -1.0
			if float(skill_push.age) < launch_delay:
				var brace := clampf(float(skill_push.age) / launch_delay, 0.0, 1.0)
				knock_rot = -tilt_sign * (0.10 if b_tier else 0.06) * brace
				knock_scale = Vector2(1.0 - 0.12 * brace, 1.0 + 0.10 * brace)
			elif slide_u < 1.0:
				var air_u := sin(PI * slide_u)
				knock_rot = tilt_sign * (0.30 if b_tier else 0.18) * air_u
				var stretch := (0.18 if b_tier else 0.11) * air_u
				knock_scale = Vector2(1.0 + stretch * 0.80, 1.0 - stretch * 0.65)
			else:
				var settle_u := clampf((float(skill_push.age) - (launch_delay + slide_dur)) / maxf(0.04, dur - launch_delay - slide_dur), 0.0, 1.0)
				var bounce := sin(settle_u * PI) * (1.0 - settle_u * 0.35)
				var squash := (0.24 if b_tier else 0.15) * bounce
				knock_rot = -tilt_sign * (0.09 if b_tier else 0.05) * bounce
				knock_scale = Vector2(1.0 + squash, 1.0 - squash * 0.85)
			knock_tint = maxf(0.0, 1.0 - u / 0.32) * (0.34 if b_tier else 0.22)
		dirty = true

	# 3. Enemy crisp hit squash & white flash (Bean Cart ram & Work Drum volley)
	if not skill_hit.is_empty():
		skill_hit.age = float(skill_hit.age) + dt
		var h_dur: float = float(skill_hit.duration)
		var hu: float = clampf(float(skill_hit.age) / h_dur, 0.0, 1.0)
		if hu >= 1.0:
			skill_hit.clear()
			hit_flash = 0.0
			if skill_push.is_empty():
				knock_shift = Vector2.ZERO
				knock_air = 0.0
				knock_scale = Vector2.ONE
				knock_rot = 0.0
		else:
			var str_v: float = float(skill_hit.strength)
			var hdir: Vector2 = skill_hit.dir
			var punch := sin(PI * clampf(hu / 0.65, 0.0, 1.0)) * pow(1.0 - hu, 0.7)
			if skill_push.is_empty():
				knock_shift = hdir * (9.5 * str_v * punch)
				knock_air = 8.0 * str_v * sin(PI * clampf(hu / 0.72, 0.0, 1.0)) if hu < 0.72 else 0.0
				var sq := 0.28 * str_v * sin(PI * clampf(hu / 0.55, 0.0, 1.0)) if hu < 0.55 else -0.10 * str_v * sin(PI * clampf((hu - 0.55) / 0.45, 0.0, 1.0))
				knock_scale = Vector2(1.0 + sq, 1.0 - sq * 0.82)
				knock_rot = (1.0 if hdir.x >= 0.0 else -1.0) * 0.26 * str_v * punch
			hit_flash = maxf(0.0, 1.0 - hu / 0.42) * str_v
		dirty = true

	# 4. Enemy snapped silence / interrupt recoil shudder (Quiet Whistle — clearly NOT damage!)
	if not skill_interrupt.is_empty():
		skill_interrupt.age = float(skill_interrupt.age) + dt
		var idur: float = float(skill_interrupt.duration)
		var iu: float = clampf(float(skill_interrupt.age) / idur, 0.0, 1.0)
		if iu >= 1.0:
			skill_interrupt.clear()
			interrupt_flash = 0.0
			if skill_push.is_empty() and skill_hit.is_empty():
				knock_shift = Vector2.ZERO
				knock_scale = Vector2.ONE
				knock_rot = 0.0
		else:
			var damp := pow(1.0 - iu, 1.35)
			if skill_push.is_empty() and skill_hit.is_empty():
				# Sharp halted recoil + rapid horizontal shudder showing cancelled cast!
				knock_shift = Vector2(sin(iu * TAU * 4.5) * 5.2 * damp, 0.0)
				knock_scale = Vector2(1.0 - 0.14 * damp, 1.0 + 0.12 * damp)
				knock_rot = sin(iu * TAU * 3.5) * 0.14 * damp
			interrupt_flash = maxf(0.0, 1.0 - iu / 0.45)
		dirty = true

	if dirty:
		_apply_skill_push_to_sprite()
		queue_redraw()

func _apply_skill_push_to_sprite() -> void:
	if not is_instance_valid(sprite) or guard_animation != null:
		return
	var anchor := (hare_ground_shift + Vector2(0.0, 2.0 - HARE_HOP_SOLE * sprite_factor)) if hopping_hare else base_sprite_pos
	sprite.position = anchor + knock_shift - Vector2(0.0, knock_air)
	sprite.scale = Vector2(sprite_factor * knock_scale.x, sprite_factor * knock_scale.y)
	sprite.rotation = knock_rot
	if hit_flash > 0.005:
		sprite.modulate = Color(1.0 + hit_flash * 0.95, 1.0 + hit_flash * 0.78, 1.0 + hit_flash * 0.45, 1.0)
	elif interrupt_flash > 0.005:
		sprite.modulate = Color(1.0 + interrupt_flash * 0.35, 1.0 + interrupt_flash * 0.18, 1.0 + interrupt_flash * 0.82, 1.0)
	elif knock_tint > 0.005:
		sprite.modulate = Color(1.0 + knock_tint * 0.22, 1.0 + knock_tint * 0.42, 1.0 + knock_tint * 0.28, 1.0)
	else:
		sprite.modulate = Color.WHITE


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
		if not skill_push.is_empty() or not skill_hit.is_empty() or not skill_interrupt.is_empty():
			_apply_skill_push_to_sprite()
	if status_overlay != null:
		if hopping_hare or knock_shift != Vector2.ZERO:
			status_overlay.position = (hare_ground_shift if hopping_hare else Vector2.ZERO) + knock_shift - Vector2(0.0, knock_air)
		if not statuses.is_empty() and combat_speed>0.0 and presentation_awake:
			if not reduced_motion: status_clock = fmod(status_clock + dt * combat_speed, TAU * 10.0)
			status_overlay.queue_redraw()
	if recovery_time > 0.0 and presentation_awake:
		recovery_time = maxf(0.0, recovery_time - dt * combat_speed)
		queue_redraw()
	var next_draw_state := [hp, show_bar, ground_y, shadow_color, shield, focused, underground,
		hasted, slowed, armor, badge_texture, statuses.has("shield"), hare_air, hare_ground_shift, knock_shift, knock_air]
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
	elif actor in ["slime","armadillo"] and not underground and sprite.material == finishes.get(actor) and sprite.material != null:
		draw_set_transform(Vector2(1,1),0.0,Vector2(1,.24))
		draw_circle(Vector2.ZERO,24 if actor == "armadillo" else 20,Color("654531",.19),true,-1,true)
		draw_circle(Vector2(0,-1),14,Color("654531",.10),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	elif support_art:
		draw_set_transform(Vector2(1,2),0.0,Vector2(1,.27))
		draw_circle(Vector2.ZERO,23,Color("564334",.26),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	var total_shift := (hare_ground_shift if hopping_hare else Vector2.ZERO) + knock_shift
	if total_shift != Vector2.ZERO:
		draw_set_transform(total_shift)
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
	if show_bar or recovery_time > 0.0:
		if grounded:
			draw_style_box(bar_style(Color("72694f")),Rect2(-15,13,30,5))
			draw_style_box(bar_style(Color("adc985") if hp > .35 else Color("dc967b")),Rect2(-14,14,28*clampf(hp,0,1),3))
		else:
			if recovery_time > 0.0:
				draw_style_box(bar_style(Color("fff9bb")),Rect2(-26,10,52,10))
			draw_style_box(bar_style(Color("795247")),Rect2(-24,12,48,6))
			draw_style_box(bar_style(Color("adc985") if hp > .35 else Color("dc967b")),Rect2(-23,13,46*clampf(hp,0,1),4))
	if total_shift != Vector2.ZERO:
		draw_set_transform(Vector2.ZERO)

func bar_style(color: Color) -> StyleBoxFlat:
	if not bar_styles.has(color):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(3)
		bar_styles[color] = style
	return bar_styles[color]
