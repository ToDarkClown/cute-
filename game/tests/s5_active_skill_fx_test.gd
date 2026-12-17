extends "res://tests/s5_campaign_skills_ui_test.gd"
const Art = preload("res://scripts/garden_guard/s5_active_skill_fx.gd")
const IDS := ["whistle_focus", "radish_aid", "grass_hedge", "radish_decoy", "bean_bomb", "quiet_whistle", "store_bolt"]
const TITLES := ["顺垄豆车", "萝卜汤", "扫叶大耙", "弹弓稻草人", "开工鼓", "收声哨", "应急修补"]
var fast := false
var motion_capture := false
var capture_sound := false
var traces: Array = []

func equip_in_menu(id: String) -> void:
	app.s4_menu.tools()
	await frames(3)
	var slot := app.modal.find_child("EquipSlot_Q", true, false) as Button
	await click(slot)
	var btn := app.modal.find_child("Equip_" + id, true, false) as Button
	check(btn != null and (not btn.disabled or app.model.state.battle.tools[0] == id), id + " actual action displayed")
	if btn == null:
		return
	app.content_scroll.ensure_control_visible(btn)
	await frames(2)
	if not btn.disabled:
		await click(btn)
	app.close_modal()

func seek_curved_cart_spot(m: RefCounted) -> Dictionary:
	var best := {}
	var best_score := -INF
	for lane in m.map_data().paths.size():
		var total: float = m.path_length(lane)
		for step in range(4, int(total / 15.0) - 12):
			var d := step * 15.0
			var span: PackedVector2Array = m.CampaignSkills.lane_span(m, lane, d, 174.0)
			if span.size() < 3:
				continue
			var mid: Vector2 = m.enemy_position({"lane": lane, "distance": d + 85.0})
			var start_p: Vector2 = span[0]
			if Rect2(140, 120, 680, 320).has_point(mid) and Rect2(100, 100, 760, 360).has_point(start_p):
				var score := float(span.size()) * 100.0 - absf(mid.y - 260.0) - absf(mid.x - 480.0) * 0.2
				if score > best_score:
					best_score = score
					best = {"lane": lane, "distance": d, "at": start_p, "span": span}
	if not best.is_empty():
		return best
	return {"lane": 0, "distance": 120.0, "at": m.enemy_position({"lane": 0, "distance": 120.0})}

func position_for_rake(m: RefCounted) -> Dictionary:
	var best := {}
	var best_score := -INF
	for lane in m.map_data().paths.size():
		var total: float = m.path_length(lane)
		for step in range(12, int(total / 15.0) - 4):
			var d := step * 15.0
			var a: Vector2 = m.enemy_position({"lane": lane, "distance": d})
			var back: Vector2 = m.enemy_position({"lane": lane, "distance": maxf(0.0, d - 105.0)})
			if Rect2(260, 140, 480, 260).has_point(a) and absf(a.y - back.y) < 4.0 and a.distance_to(back) > 95.0:
				var score := -absf(a.y - 280.0) - absf(a.x - 490.0) * 0.25
				if score > best_score:
					best_score = score
					best = {"lane": lane, "distance": d, "at": a}
	if not best.is_empty():
		return best
	return {"lane": 0, "distance": 240.0, "at": m.enemy_position({"lane": 0, "distance": 240.0})}

func seek_open_straw(m: RefCounted, around: Vector2) -> Vector2:
	for radius in [52, 66, 80, 92]:
		for k in 16:
			var p: Vector2 = around + Vector2.RIGHT.rotated(k * TAU / 16.0) * float(radius)
			if not m.tool_preview("radish_decoy", p).is_empty():
				return p
	return Vector2.INF

func movie_frame(n: int, frame: int) -> void:
	if not motion_capture or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	check(image.save_jpg(output.get_base_dir().path_join("clip-%02d-%03d.jpg" % [n + 1, frame]), 0.93) == OK, "motion frame %d/%d" % [n + 1, frame])

func collect_cast(n: int) -> void:
	var id: String = IDS[n]
	var level := "G030" if id == "store_bolt" else "G026"
	app.flush_save()
	app.store.folder = "user://b_tier_skill_test_%d" % n
	app.save_failure = false
	app.store.blocked = false
	var m := await ready_scene(level, false)
	var b: Dictionary = m.state.battle
	await equip_in_menu(id)
	check(b.tools[0] == id, id + " installed by actual GUI")
	var view: Control = app.main_view
	if fast:
		for i in 3:
			app.cycle_speed()
		check(app.speed == 3.0, id + " actual 3x speed")
	if id == "quiet_whistle":
		b.wave = 1

	var pads: Array = m.map_data().pads
	var setup_cart := seek_curved_cart_spot(m)
	var setup_rake := position_for_rake(m)
	var drum_aim := Vector2(460, 270)

	if id == "bean_bomb":
		var best_cluster: Array[int] = []
		for i in pads.size():
			var pi: Vector2 = m.pad_position(i)
			for j in range(i, pads.size()):
				var pj: Vector2 = m.pad_position(j)
				var mid := (pi + pj) * 0.5
				var grp: Array[int] = []
				for k in pads.size():
					if m.pad_position(k).distance_to(mid) <= 112.0:
						grp.append(k)
				if grp.size() > best_cluster.size():
					best_cluster = grp.slice(0, mini(3, grp.size()))
					drum_aim = mid
		b.food = maxi(20, b.food)
		for k in best_cluster.size():
			var unit_card := "longneck" if k == 0 else "bigmouth"
			var btn := card(unit_card)
			if btn == null or btn.disabled:
				btn = card("bigmouth")
			await click(btn)
			await click_at(world(m.pad_position(best_cluster[k])))
			b.food = maxi(20, b.food)
	elif id == "radish_aid":
		var sorted_pads: Array[int] = []
		for i in pads.size():
			sorted_pads.append(i)
		sorted_pads.sort_custom(func(a, c):
			return m.pad_position(a).distance_squared_to(Vector2(450, 270)) < m.pad_position(c).distance_squared_to(Vector2(450, 270)))
		b.food = maxi(10, b.food)
		for p_idx in sorted_pads.slice(0, mini(2, sorted_pads.size())):
			await click(card("bigmouth"))
			await click_at(world(m.pad_position(p_idx)))
	else:
		var focus_pt: Vector2 = setup_cart.at if id == "whistle_focus" else setup_rake.at
		var far_pad := 0
		var best_d := -1.0
		for i in pads.size():
			var pad_p: Vector2 = m.pad_position(i)
			var d: float = pad_p.distance_to(focus_pt)
			if d > best_d:
				best_d = d
				far_pad = i
		await click(card("bigmouth"))
		await click_at(world(m.pad_position(far_pad)))

	await click(view.start)
	check(b.phase == "battle" and b.guardians.size() >= 1, id + " starts normally with deployed guard(s)")
	if b.guardians.is_empty():
		return

	var g: Dictionary = b.guardians[0]
	var foot: Vector2 = m.pad_position(g.pad)
	var seen_active := false
	for i in range(440):
		if b.phase != "battle":
			break
		m.tick()
		if id == "quiet_whistle":
			seen_active = b.enemies.any(func(u): return u.actor == "shell_thrower" and m.targetable(u))
		else:
			seen_active = b.enemies.filter(func(u): return m.targetable(u)).size() >= 3
		if seen_active:
			break
	check(seen_active, id + " actors from real authored wave")
	if not seen_active:
		return

	var enemies: Array = b.enemies.filter(func(e): return m.targetable(e))
	var aim: Vector2 = setup_rake.at
	match id:
		"whistle_focus":
			var d0: float = float(setup_cart.distance)
			var offsets: Array[float] = [34.0, 96.0, 152.0]
			for j in mini(3, enemies.size()):
				var e: Dictionary = enemies[j]
				e.lane = int(setup_cart.lane)
				e.distance = d0 + offsets[j]
				e.hp = maxi(60, int(e.hp))
				e.max_hp = maxi(60, int(e.get("max_hp", 60)))
				e.target = -1
			aim = m.enemy_position({"lane": int(setup_cart.lane), "distance": d0 + 6.0})
		"radish_aid":
			for g_row in b.guardians:
				g_row.hp = maxi(1, int(g_row.hp) - 34)
			aim = foot
			for j in enemies.size():
				enemies[j].lane = 0
				enemies[j].distance = 32.0 + j * 20.0
		"grass_hedge":
			var count := mini(4, enemies.size())
			for j in count:
				var e: Dictionary = enemies[j]
				e.lane = int(setup_rake.lane)
				e.distance = float(setup_rake.distance) + (j - 1) * 24.0
				e.target = -1
				e.control_history = []
				e.push_ready = 0
				e.control_until = 0
				e.elite = (j == count - 1)
			aim = setup_rake.at
		"radish_decoy":
			for j in mini(3, enemies.size()):
				enemies[j].lane = int(setup_rake.lane)
				enemies[j].distance = float(setup_rake.distance) + (j - 1) * 26.0
				enemies[j].hp = maxi(60, int(enemies[j].hp))
				enemies[j].max_hp = maxi(60, int(enemies[j].get("max_hp", 60)))
				enemies[j].target = -1
			aim = seek_open_straw(m, setup_rake.at)
		"bean_bomb":
			aim = drum_aim
			for j in mini(2, b.guardians.size()):
				var gp: Vector2 = m.pad_position(b.guardians[j].pad)
				var ln: Dictionary = m.CampaignSkills.lane_at(m, gp)
				enemies[j].lane = int(ln.lane)
				enemies[j].distance = float(ln.distance) + j * 18.0
				enemies[j].hp = maxi(80, int(enemies[j].hp))
				enemies[j].max_hp = maxi(80, int(enemies[j].get("max_hp", 80)))
				enemies[j].target = -1
			if enemies.size() >= 3:
				enemies[2].lane = int(enemies[0].lane)
				enemies[2].distance = maxf(20.0, float(enemies[0].distance) - 26.0)
		"quiet_whistle":
			var thrower: Dictionary = enemies.filter(func(e): return e.actor == "shell_thrower")[0]
			thrower.lane = int(setup_rake.lane)
			thrower.distance = float(setup_rake.distance)
			thrower.throw_at = b.tick + 9
			thrower.throw_target = g.id
			aim = m.enemy_position(thrower)
		"store_bolt":
			b.goal.hp = [4, 5]
			aim = m.CampaignSkills.objective_feedback(m, 1) + Vector2(42, -10)

	b.commands_left = 1
	b.food = maxi(4, b.food)
	m.events = []
	app.clear_notice()
	app.dismiss_resource_floats()
	view.sync_actors()
	view.refresh()
	await frames(2)

	var effect: Node2D = view.active_skill_fx
	check(effect.casts.is_empty(), id + " idle/previews produce no effect")
	var old_food: int = b.food
	await key(KEY_Q)
	check(app.aim_tool == id and effect.casts.is_empty() and b.food == old_food, id + " real Q only aims")
	await click_at(world(Vector2(811, 25)))
	check(app.aim_tool == id and effect.casts.is_empty() and b.food == old_food, id + " invalid click produces no art")

	view.set_process(false)
	if motion_capture:
		for pre in 6:
			view.sync_actors()
			view.entry_cues.queue_redraw()
			await movie_frame(n, pre)

	var bus := -1
	var recorder: AudioEffectRecord
	var recorder_slot := -1
	if capture_sound:
		for music in app.audio.music_players():
			if is_instance_valid(music):
				music.stop()
		for old_voice in app.audio.effects:
			old_voice.stop()
		bus = AudioServer.get_bus_index(app.audio.active_bus())
		if bus >= 0:
			recorder = AudioEffectRecord.new()
			recorder.format = AudioStreamWAV.FORMAT_16_BITS
			recorder_slot = AudioServer.get_bus_effect_count(bus)
			AudioServer.add_bus_effect(bus, recorder, recorder_slot)
			recorder.set_recording_active(true)

	await click_at(world(aim))
	effect.set_straw(b.get("skill_straw", {}), b.tick)
	check(app.aim_tool.is_empty() and b.food == old_food - 2 and b.commands_left == 0, id + " valid left click buys one action")
	var clips: Array = effect.casts.filter(func(e): return e.id == id)
	check(clips.size() == 1 and not clips[0].legacy if not clips.is_empty() else false, id + " exactly one B-tier cast event")
	if clips.is_empty():
		return
	var clip: Dictionary = clips[0]
	match id:
		"whistle_focus": check(clip.path.size() >= 3 and clip.targets.size() >= 2, "cart follows real curved road and hits targets")
		"radish_aid": check(clip.targets.size() == 1 and clip.targets[0].id == g.id and int(clip.targets[0].hp_change) > 0, "one real healed guard")
		"grass_hedge": check(clip.targets.all(func(e): return e.from != e.point), "all rake directions point to real moved positions")
		"radish_decoy":
			check(not effect.straw.is_empty() and is_equal_approx(float(effect.straw.x), aim.x), "scarecrow planted cleanly on tile")
			check(effect.casts.any(func(e): return e.id == "skill_straw_shot"), "scarecrow fires on real target in lane")
		"bean_bomb": check(clip.targets.size() >= 2 and clip.targets.any(func(t): return t.from != t.point), "drum rallies multiple guards and fires bonus volley")
		"quiet_whistle": check(clip.targets.size() == 1 and enemies.any(func(e): return e.get("quiet_until", 0) > b.tick), "mute snap on actually silenced target")
		"store_bolt": check(int(clip.amount) == 1 and b.goal.hp == [4, 6], "only selected basket repaired +1")
	check(float(clip.seconds) >= 0.70 and float(clip.seconds) <= 1.05, id + " compact lifetime independent of battle speed")
	traces.append({
		"id": id, "title": TITLES[n], "level": level, "position": [aim.x, aim.y],
		"size": [root.size.x, root.size.y], "speed": app.speed, "reduced": reduced,
		"path_points": clip.path.size(), "targets": clip.targets.size(), "seconds": clip.seconds,
	})

	view.set_process(false)
	if motion_capture:
		var post_frames := 36 if id in ["radish_aid", "radish_decoy"] else 28
		var accumulator := 0.0
		var movie_tick: int = b.tick
		for f in post_frames:
			if f > 0:
				accumulator += app.speed / 24.0
				while accumulator >= m.STEP and b.phase == "battle":
					m.tick()
					app.present_events()
					accumulator -= m.STEP
				effect.set_straw(b.get("skill_straw", {}) if b.phase == "battle" else {}, b.tick)
				effect.advance(1.0 / 24.0, reduced)
				view.advance_skill_feel(1.0 / 24.0, reduced)
			view.sync_actors()
			view.entry_cues.queue_redraw()
			effect.invalidate()
			await movie_frame(n, f + 6)
		if recorder != null:
			recorder.set_recording_active(false)
			var wav := recorder.get_recording()
			AudioServer.remove_bus_effect(bus, recorder_slot)
			check(wav != null and wav.data.size() > 4096, id + " real Godot mix captured")
			if wav != null:
				check(wav.save_to_wav(output.get_base_dir().path_join("clip-sound-%02d.wav" % [n + 1])) == OK, id + " original game mix WAV")
		check(b.tick > movie_tick, id + " battle continued during captured clip")
		if id == "radish_decoy":
			check(not effect.straw.is_empty(), "placed scarecrow stays after drop burst")
		view.set_process(true)
		effect.advance(1.2, reduced)
		view.advance_skill_feel(1.2, reduced)
		check(effect.casts.is_empty() and view.position == Vector2.ZERO, id + " cast effects & shake expire cleanly")
		return

	var setup_age := float(clip.age)
	var previous := setup_age
	var remainder := 0.0
	var initial_tick: int = b.tick
	for want in ([0.26] if reduced else [0.11, 0.24, 0.47]):
		var sample: float = setup_age + float(want)
		var elapsed := sample - previous
		remainder += elapsed * app.speed
		while remainder >= m.STEP and b.phase == "battle":
			m.tick()
			app.present_events()
			remainder -= m.STEP
		effect.advance(elapsed, reduced)
		view.advance_skill_feel(elapsed, reduced)
		view.sync_actors()
		view.entry_cues.queue_redraw()
		effect.invalidate()
		await shot("%02d-%s-%02d" % [n + 1, id, roundi(float(want) * 100)])
		previous = sample
	if fast:
		check(b.tick - initial_tick >= 8, id + " ran multiple real 3x simulation steps while visual used real seconds")
	view.set_process(true)
	effect.advance(1.2, reduced)
	view.advance_skill_feel(1.2, reduced)
	check(effect.casts.is_empty() and view.position == Vector2.ZERO, id + " no effects or shake left over")
	if id == "radish_decoy":
		check(not effect.straw.is_empty(), "placed scarecrow persists independently of effects")
		b.skill_straw = {}
		await frames(2)
		check(effect.straw.is_empty(), "after gameplay expiry no fake scarecrow remains")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	output = args[0]
	reduced = "--reduced" in args
	fast = "--fast" in args
	motion_capture = "--motion" in args
	capture_sound = motion_capture and "--record-audio" in args and DisplayServer.get_name() != "headless"
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://b_tier_active_skills_test"
	root.add_child(app)
	await frames(10)
	app.set_process(false)
	app.main_size = Vector2i(960, 540) if reduced else Vector2i(1600, 900)
	root.size = app.main_size
	app.refresh_text_size()
	check(Art.SHEETS.size() == 11, "all 11 cel-shaded B-tier skill sheets loaded")
	for key_name in Art.SHEETS:
		var tex: Texture2D = Art.SHEETS[key_name]
		check(tex != null and tex.get_width() >= 128 and tex.get_height() >= 128, "sheet valid: " + key_name)
	var selected: Array = [0, 1, 2] if "--pilot" in args else range(IDS.size())
	for arg in args:
		if arg.begins_with("--only="):
			var n := IDS.find(arg.get_slice("=", 1))
			if n < 0:
				quit(2)
				return
			selected = [n]
	for n in selected:
		await collect_cast(n)
	check(traces.size() == selected.size(), "all requested real effects recorded")
	var f := FileAccess.open(output, FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions": checks.size(), "checks": checks, "failures": failures, "casts": traces}, "\t"))
	f.close()
	print("B-tier active skills (7): %d assertions, %d failures." % [checks.size(), failures.size()])
	app.audio.stop_all()
	app.queue_free()
	await frames(3)
	quit(0 if failures.is_empty() else 1)
