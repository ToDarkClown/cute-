extends SceneTree

# 萝卜空战 V2 验收：编队密度、入场保护、玩家 3 点耐久、Boss 阶段、脉冲时序、音频与存档。
# 无界面模式跑规则与长时模拟，可见模式额外采集真实窗口截图。

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")
const Routes = Battle.Routes
const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")
const Progress = preload("res://scripts/garden_guard/sky_progress.gd")
const Audio = preload("res://scripts/garden_guard/sky_audio.gd")
const Driver = preload("res://tests/sky_driver.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")

var failures: Array[String] = []
var assertions := 0
var clears: Array[Dictionary] = []
var perf := {}
var visible := false
var report_path := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)

func advance_for(run: Battle, seconds: float) -> void:
	var steps := int(round(seconds * 60.0))
	for index in range(maxi(1, steps)):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)

class Silent:
	var volume := .6
	func free_effect() -> AudioStreamPlayer:
		return null
	func play_effect(_player: AudioStreamPlayer, _stream: AudioStream, _pitch: float, _gain: float) -> void:
		pass

func check_generation() -> void:
	check(Routes.SHIPS.size() == 12 and Routes.FORMATIONS.size() == 18 and Routes.SKILLS.size() == 15,
		"content inventory")
	for stage in [6, 10, 20, 50, 100, 10000]:
		for seed_value in [2, 337, 48050, 566932]:
			var config := Routes.stage(stage, seed_value)
			check(config == Routes.stage(stage, seed_value), "deterministic generation %d" % stage)
			check(config.major == (stage % 5 == 0) and config.skills.size() >= 4, "large boss schedule")
			var unique := {}
			for skill in config.skills:
				unique[skill] = true
			check(unique.size() == config.skills.size(), "distinct skill combination")
			var schedule := Routes.arrivals(config)
			check(schedule.size() >= 40 and schedule.size() <= 130, "formation density budget")
			check(config.gate > schedule.back()[0] and config.gate < 96.0, "bounded waves and boss gate")
			for event in schedule:
				check(event[1] in range(12) and event[2] > .05 and event[2] < .95, "valid unit and entry lane")
	var custom := Routes.stage(20, 86, 44, [2, 5, 9], [2, 8], [3], [0, 1, 3, 8], ["super"])
	check(custom.theme == 3 and custom.flights.all(func(f): return f[1] in [2, 8])
		and custom.skills.all(func(k): return k in [0, 1, 3, 8])
		and custom.drops.any(func(item): return item[0] < custom.gate and item[1] == "super"),
		"custom pools are honored")

func formation_sizes() -> void:
	for index in range(Routes.CAMPAIGN.size()):
		var config := Routes.stage(index + 1, 7)
		for entry in config.flights:
			var size: int = entry[2].size()
			check(size >= 2 and size <= 12, "hand formation size %d" % index)
			check(size >= 5 or int(entry[1]) >= 16, "opening formation stays small")
		var gaps := []
		for entry in config.flights:
			gaps.append(float(entry[0]))
		for index2 in range(1, gaps.size()):
			check(gaps[index2] - gaps[index2 - 1] >= 3.4, "formation spacing keeps a readable beat")

func activation() -> void:
	var run := Battle.new(1, 93410)
	run.next_flight = run.flights.size()
	run.config.gate = 1.0e9
	run.invincible = 1.0e9
	run.spawn_enemy(0, .5, 0.0, 0)
	var enemy = run.enemies.live.back()
	enemy.p = Vector2(200, Battle.FIELD.position.y - 6)
	enemy.x = 200
	check(not enemy.armed, "enemy enters without a live hitbox")
	run.shot(run.friendly, Vector2(200, 200), Vector2(0, -980), 0, 20.0)
	for index in range(12):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(enemy.hp == enemy.max_hp, "bullets pass through an entering enemy")
	check(run.nearest(Vector2(200, 400)) < 0, "homing and chain ignore an entering enemy")
	var score := run.score
	run.hit_enemy(0, 99999.0, "pulse")
	check(run.score == score and run.economy_credit == 0, "entering enemy grants no score or credit")
	check(run.enemies.live.is_empty(), "entering enemy is discarded without a drop")

	var live := Battle.new(1, 93410)
	live.next_flight = live.flights.size()
	live.config.gate = 1.0e9
	live.invincible = 1.0e9
	live.spawn_enemy(0, .5, 0.0, 0)
	var armed = live.enemies.live.back()
	armed.p = Vector2(200, 150)
	armed.x = 200
	armed.speed = 0.0
	armed.fire = 1.0e9
	live.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(armed.armed and live.nearest(Vector2(200, 400)) == 0, "visible enemy joins combat")
	var before: float = armed.hp
	live.shot(live.friendly, Vector2(200, 260), Vector2(0, -520), 0, 12.0)
	for index in range(24):
		live.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(armed.hp == before - 12.0, "armed enemy takes bullet damage")

func player_rules() -> void:
	var run := Battle.new(1, 7)
	check(run.hull == 3 and Tuning.HULL_MAX == 3, "three hull points per sortie")
	run.advance(.1, Vector2.RIGHT, Vector2.INF)
	check(run.player.x > Battle.HOME.x + 24 and run.bank > 0, "keyboard response and banking")
	run.damage_player("test")
	check(run.hull == 2 and run.invincible > 1.2, "single hit costs one point and grants invulnerability")
	run.damage_player("test")
	run.damage_player("test")
	check(run.hull == 2, "invulnerability prevents stacked hits")
	run.invincible = 0
	run.damage_player("test")
	check(run.hull == 1 and run.phase == "waves", "second point after the window")
	run.invincible = 0
	run.damage_player("test")
	check(run.hull == 0 and run.phase == "crash", "third hit starts the crash animation")
	for index in range(90):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(run.phase == "lost", "crash resolves to failure")
	check(run.hits.size() == 3 and run.hits.back().begins_with("test"), "hit causes are recorded")

	var armed := Battle.new(5, 9, {"power": 6, "weapons": Battle.WEAPONS, "energy": 100})
	armed.next_flight = armed.flights.size()
	armed.config.gate = 1.0e9
	armed.secondary = [0.0, 0.0, 0.0, 0.0]
	armed.spawn_enemy(3, .5, 0.0, 0)
	armed.enemies.live.back().p = Vector2(200, 220)
	armed.enemies.live.back().armed = true
	armed.enemies.live.back().fire = 99.0
	advance_for(armed, .35)
	check(armed.friendly.peak >= 7 and "laser" in armed.sounds and "missile" in armed.sounds,
		"simultaneous cannon, missiles, laser and wingmen")
	check(armed.hull == 3 and armed.loadout().power == 6, "carried loadout keeps six cannon tiers")

func pulse_rules() -> void:
	var run := Battle.new(2, 93410, {"power": 6, "weapons": [], "energy": 100})
	run.next_flight = run.flights.size()
	run.config.gate = 1.0e9
	run.change_phase("boss")
	run.boss_vulnerable = true
	run.boss_hp = 100000.0
	run.boss_max = 100000.0
	run.boss_lock = 1.0e9
	run.boss_position = Vector2(200, 130)
	run.invincible = 1.0e9
	run.cannon = 1.0e9
	run.use_super()
	check(run.pulse_age >= 0.0 and run.energy == 0 and not run.use_super(), "pulse consumes full charge once")
	var start := run.player
	for index in range(12):
		run.advance(1.0 / 60.0, Vector2.LEFT, Vector2.INF)
	check(run.player.x < start.x - 20, "movement stays free during the pulse")
	advance_for(run, .12)
	check(run.boss_hp == 100000.0, "boss is untouched before the ring reaches it")
	advance_for(run, .6)
	check(absf(run.boss_hp - (100000.0 - Tuning.PULSE_BOSS_DAMAGE)) < .01, "pulse damages the boss once")
	check(Tuning.PULSE_BOSS_DAMAGE < run.boss_max * .05, "pulse cannot delete a full-health boss")
	check(run.hostile.live.is_empty(), "pulse clears hostile bullets in its path")

	var sweep := Battle.new(1, 93410, {"power": 3, "weapons": [], "energy": 100})
	sweep.next_flight = sweep.flights.size()
	sweep.config.gate = 1.0e9
	for index in range(6):
		sweep.spawn_enemy(0, .18 + .13 * index, 0.0, index)
		sweep.enemies.live.back().p = Vector2(60 + index * 56, 140)
		sweep.enemies.live.back().armed = true
	sweep.use_super()
	advance_for(sweep, Tuning.PULSE_CHARGE + Tuning.PULSE_BURST + Tuning.PULSE_SWEEP + .05)
	check(sweep.enemies.live.is_empty(), "pulse sweeps a small formation")

func boss_rules() -> void:
	var run := Battle.new(5, 93410, {"power": 6, "weapons": [], "energy": 100})
	run.next_flight = run.flights.size()
	run.config.gate = 0.0
	run.invincible = 1.0e9
	run.cannon = 1.0e9
	run.stage_time = 400.0
	run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(run.phase == "entry" and not run.boss_vulnerable, "boss enters behind a warning")
	advance_for(run, 1.0)
	check(not run.boss_vulnerable and run.boss_hp == 0.0, "boss cannot be damaged during entry")
	advance_for(run, Tuning.BOSS_ENTRY)
	check(run.phase == "boss" and run.boss_vulnerable and run.boss_hp == run.boss_max, "boss opens damage after entry")
	check(run.boss_max >= 8000.0, "major boss health supports a long fight")
	run.boss_delay = 0.0
	for index in range(600):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		if run.pending_skill >= 0:
			break
	check(run.pending_skill >= 0 and run.warning > 0, "boss telegraphs before attacking")
	for index in range(70):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(run.hostile.live.size() + run.lasers.size() > 0, "boss pattern produces a real threat")

	var phases := 0
	var guard := 0
	while run.phase == "boss" and guard < 4000:
		run.boss_lock = 0.0
		run.hit_boss(run.boss_max * .06, "test")
		phases = maxi(phases, run.boss_phase)
		guard += 1
	check(phases == 3, "major boss walks three phases")
	check(run.phase == "death", "boss death starts a staged sequence")
	check(run.hostile.live.is_empty() and run.lasers.is_empty(), "death clears the danger field")
	for index in range(int(Tuning.BOSS_DEATH * 60.0) + 12):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(run.phase == "won", "death sequence resolves to victory")
	check(Tuning.BOSS_DEATH >= 2.0 and Tuning.BOSS_DEATH <= 3.0, "death stays inside the two to three second budget")

func fly_stage(stage: int, gear: Dictionary) -> Dictionary:
	var run := Battle.new(stage, 93410, gear)
	var target := Battle.HOME
	var start := Time.get_ticks_usec()
	for frame in range(215 * 60):
		if frame % 6 == 0:
			target = Driver.choose(run, target)
		if run.phase == "boss":
			run.use_super()
		run.advance(1.0 / 60.0, Vector2.ZERO, target)
		run.sounds.clear()
		if run.phase in ["won", "lost"]:
			break
	var row := {"stage": stage, "phase": run.phase, "seconds": snappedf(run.clock, .01),
		"hull": run.hull, "score": run.score, "final_power": run.power, "boss_phase": run.boss_phase,
		"boss_seconds": snappedf(run.boss_seconds, .01), "blank_peak": snappedf(run.blank_peak, .01),
		"alive_avg": snappedf(run.alive_sum / maxf(.01, run.alive_time), .01),
		"alive_peak": run.enemies.peak, "bullet_peak": run.hostile.peak,
		"combo_peak": run.combo_peak, "hits": run.hits, "gear": run.loadout(),
		"enemy_slots": run.enemies.live.size() + run.enemies.spare.size(),
		"hostile_slots": run.hostile.live.size() + run.hostile.spare.size(),
		"friendly_slots": run.friendly.live.size() + run.friendly.spare.size(),
		"cpu_ms": (Time.get_ticks_usec() - start) / 1000.0}
	return row

func flights_test() -> void:
	var gear := {}
	for stage in [1, 3, 5, 6, 10]:
		var row := {}
		for attempt in range(3):
			Driver.salt = float(attempt) * 7.3 + float(stage)
			row = fly_stage(stage, gear)
			row["attempts"] = attempt + 1
			if row.phase == "won":
				break
		Driver.salt = 0.0
		check(row.phase == "won", "full flight clears stage %d (%s, hull %d)" % [stage, row.phase, row.hull])
		check(row.blank_peak < 2.0, "no empty screen longer than two seconds (%.2f s)" % row.blank_peak)
		check(row.alive_avg >= 3.0, "sustained enemy population")
		check(row.alive_peak >= 8, "formations overlap on screen")
		check(row.enemy_slots == Battle.ENEMY_CAP and row.hostile_slots == Battle.HOSTILE_CAP
			and row.friendly_slots == Battle.FRIENDLY_CAP, "pool conservation")
		check(row.combo_peak >= 5, "combo chains build during the stage")
		check(row.hull >= 1, "scripted pilot survives")
		check(row.boss_seconds >= 13.0 and row.boss_seconds <= 70.0, "boss fight stays in the tuned band")
		check(stage % 5 != 0 or row.boss_phase == 3, "major boss reaches phase three")
		row.erase("gear")
		clears.append(row)
		gear = {"power": row.final_power, "weapons": [], "energy": 0}

func boss_rush() -> void:
	# 按关卡预期装备直接从 Boss 入场开始，验证大型目标的三阶段与击毁时长。
	for spec in [[5, 6, Battle.WEAPONS], [1, 4, ["missile"]]]:
		var run := Battle.new(int(spec[0]), 93410, {"power": int(spec[1]), "weapons": spec[2], "energy": 100})
		run.next_flight = run.flights.size()
		run.pending.clear()
		run.enemies.clear()
		run.config.gate = 0.0
		run.invincible = 1.0e9
		run.stage_time = 500.0
		var target := Battle.HOME
		var start := Time.get_ticks_usec()
		for frame in range(120 * 60):
			if frame % 6 == 0:
				target = Driver.choose(run, target)
			if run.phase == "boss":
				run.use_super()
			run.advance(1.0 / 60.0, Vector2.ZERO, target)
			run.sounds.clear()
			if run.phase == "won":
				break
		check(run.phase == "won", "boss rush clears stage %d" % int(spec[0]))
		check(run.boss_seconds >= 15.0 and run.boss_seconds <= 65.0,
			"stage %d boss fight length inside the tuned band (%.1f s)" % [int(spec[0]), run.boss_seconds])
		check(not run.config.major or run.boss_phase == 3, "major boss completes three phases")
		perf["boss_stage%d" % int(spec[0])] = {"seconds": snappedf(run.boss_seconds, .01),
			"phases": run.boss_phase, "hull": run.hull, "cpu_ms": (Time.get_ticks_usec() - start) / 1000.0}

func audio_rules() -> void:
	var required := ["shot", "shot_heavy", "hit", "hit_heavy", "pop", "pop_mid", "elite", "boss_boom",
		"final", "missile", "laser", "chain", "hurt", "upgrade", "pickup", "combo", "charge",
		"super", "ready", "warning", "tell", "boss_ready", "phase", "win", "lose"]
	for cue in required:
		check(Audio.CUES.has(cue), "combat cue present: " + cue)
	for cue in Audio.CUES:
		check(cue in Audio.PRIORITY, "cue ordered by priority: " + cue)
	var cues := Audio.new()
	var stream: AudioStreamWAV = cues.music_stream("stage")
	var boss: AudioStreamWAV = cues.music_stream("boss")
	check(stream.data.size() > Audio.RATE and boss.data.size() > Audio.RATE, "both battle loops are generated")
	check(stream.mix_rate == Audio.RATE and stream.format == AudioStreamWAV.FORMAT_16_BITS, "music is 16 bit")
	var boss_len := float(boss.data.size() * .5) / Audio.RATE
	check(boss_len > 6.0 and boss_len < 16.0, "boss loop length is usable")
	var clip := Audio.synth("shot")
	check(clip.data.size() == roundi(Audio.CUES.shot[1] * Audio.RATE) * 2, "cue sample count matches its spec")
	var batch: Array[String] = ["shot", "shot", "hit", "pop"]
	var silent := Silent.new()
	check(not cues.play(batch, silent, 10.0, 0, true) and batch.is_empty(), "muted playback clears the batch")
	var live_batch: Array[String] = ["shot", "shot", "hit", "pop"]
	cues.play(live_batch, silent, 10.0, 0, false)
	check(live_batch.is_empty(), "playback consumes the cue batch")

func rules_and_save() -> void:
	var model := Model.new()
	var store := Store.new()
	store.folder = "user://garden_guard_sky_isolated"
	model.state = model.fresh()
	model.start_mission()
	check(store.save(model.state), "old-compatible save without optional module keys")
	check(model.camp_goals.start_activity(Progress.KIND), "start through companion model")
	var active: Dictionary = model.state.camp.activity
	check(active.phase == "select" and active.stage == 1 and not Progress.select_stage(active, 2, 1), "stage gate")
	check(Progress.select_stage(active, 1, 1), "begin unlocked flight")
	var old_coins: int = model.state.profile.coins
	check(Progress.settle(model, true, 830, Battle.new(1, 1).loadout()), "settlement accepted once")
	check(not Progress.settle(model, true, 830, Battle.new(1, 1).loadout()) and model.state.profile.coins == old_coins + 200,
		"repeat settlement has no credit")
	check(store.save(model.state), "save settled result: " + store.error)
	var saved: Variant = store.load_state()
	check(saved is Dictionary and saved.camp.activity.phase == "clear" and saved.camp.sky_progress.cleared == 1,
		"committed result and record survive disk reload")
	if saved is Dictionary:
		model.state = saved
	model.camp_goals.stop_activity()
	check(model.camp_goals.start_activity(Progress.KIND), "reopen after exit")
	active = model.state.camp.activity
	check(active.stage == 2 and Progress.select_stage(active, 1, 2), "checkpoint and replay")
	check(Progress.settle(model, true, 930, Battle.new(1, 1).loadout()) and model.state.profile.coins == old_coins + 200,
		"replay updates best without repeating wallet gain")
	check(model.state.camp.sky_progress.best_score == 930, "highest score persists")
	var corrected := model.state.duplicate(true)
	corrected.camp.activity.next_loadout.weapons = ["laser", "laser"]
	check(not store.valid(corrected), "corrupt duplicate equipment rejected")

func fill_stress(run: Battle) -> void:
	run.change_phase("boss")
	run.boss_vulnerable = true
	run.boss_position = Vector2(200, 164)
	run.boss_hp = run.boss_max
	run.boss_lock = 100.0
	run.invincible = 100
	run.cannon = 100
	run.drop_index = run.config.drops.size()
	for index in range(Battle.ENEMY_CAP + 8):
		run.spawn_enemy(6, (index % 10 + .5) / 10.0, 0, index)
		if index < Battle.ENEMY_CAP:
			run.enemies.live.back().p.y = 127 + int(index / 10) * 36
			run.enemies.live.back().armed = true
	for index in range(Battle.HOSTILE_CAP + 10):
		var p := Vector2(29 + (index % 20) * 17, 134 + int(index / 20) * 20)
		run.shot(run.hostile, p, Vector2(0, 19), index % 4)
	for index in range(Battle.FRIENDLY_CAP + 10):
		var p := Vector2(29 + (index % 20) * 17, 526 - int(index / 20) * 11)
		run.shot(run.friendly, p, Vector2(0, -9), 0, 1.0)

func pool_endurance() -> void:
	var run := Battle.new(100, 4771)
	var increments: Array[float] = []
	for round_id in range(20):
		fill_stress(run)
		check(run.hostile.live.size() == Battle.HOSTILE_CAP and run.friendly.live.size() == Battle.FRIENDLY_CAP
			and run.enemies.live.size() == Battle.ENEMY_CAP, "pressure caps %d" % round_id)
		for index in range(600):
			var t := Time.get_ticks_usec()
			run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
			increments.append((Time.get_ticks_usec() - t) / 1000.0)
			run.sounds.clear()
		check(run.hostile.live.is_empty() and run.friendly.live.is_empty() and run.enemies.live.is_empty(),
			"all offscreen/expired slots reclaimed %d" % round_id)
	increments.sort()
	perf.pool_endurance = {"seconds": run.clock, "physics_calls": increments.size(),
		"p95_ms": increments[int(increments.size() * .95)], "worst_ms": increments.back(),
		"enemy_cap": run.enemies.peak, "bullet_cap": run.hostile.peak, "friendly_cap": run.friendly.peak}

func frames() -> void:
	await process_frame
	await process_frame
	await process_frame

func push_key(window: Window, key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = down
	window.push_input(event, true)

func snapshot(app: Node, name: String) -> void:
	if not visible:
		return
	await RenderingServer.frame_post_draw
	var image: Image = app.companion_window.get_texture().get_image()
	check(image != null and image.save_png(report_path.get_base_dir() + "/sky_" + name + ".png") == OK,
		"capture " + name)

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass

class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

func accept_draft(run: Battle) -> void:
	if run.cards == null or run.cards.offer.is_empty(): return
	var id := "beam" if "beam" in run.cards.offer else str(run.cards.offer[0])
	check(run.choose_card(run.cards.activity_id, run.cards.attempt, run.cards.picks.size() + 1, id), "explicit choice")

func ui_test() -> void:
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames()
	app.switch_mode("garden")
	app.s4_menu.play_menu()
	await frames()
	var sections: Array[Node] = app.modal.find_children("*", "Button", true, false)
	for button in sections:
		if button.text == "分数挑战":
			button.pressed.emit()
			break
	await frames()
	var entry: Button = app.modal.find_child("Arcade_play_sky", true, false)
	check(entry != null and not entry.disabled, "score challenge route visible")
	if entry == null:
		app.queue_free()
		return
	entry.pressed.emit()
	await frames()
	var view: Control = app.desktop_view.find_child("RadishSky", true, false)
	check(view != null and app.companion_window.content_scale_size == Progress.CANVAS,
		"portrait source window and view")
	if view == null:
		app.queue_free()
		return
	await snapshot(app, "select")
	view.find_child("SkyLaunch", true, false).pressed.emit()
	await frames()
	var active: Dictionary = app.model.state.camp.activity
	var run: Battle = app.model.camp_goals.sky_run
	if active.paused:
		push_key(app.companion_window, KEY_P, true)
	push_key(app.companion_window, KEY_D, true)
	view._process(.1)
	push_key(app.companion_window, KEY_D, false)
	check(run.player.x > Battle.HOME.x + 25, "window keyboard reaches flight")
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(95, 465)
	app.companion_window.push_input(motion, true)
	view._process(.1)
	check(run.player.x < Battle.HOME.x, "window pointer reaches flight")
	app.companion_window.focus_exited.emit()
	var time := run.clock
	view._process(.1)
	check(active.paused and time == run.clock, "focus loss pauses and clears controls")
	await snapshot(app, "pause")
	push_key(app.companion_window, KEY_P, true)
	view._process(.1)
	check(not active.paused and run.clock > time, "P resumes")
	if visible:
		await live_flight(app, view, run)
	else:
		for index in range(3):
			run.invincible = 0
			run.damage_player("test")
		check(run.hull == 0 and run.phase == "crash", "three hits end the flight")
		for index in range(120):
			view._process(.05)
		check(active.phase == "lost" and active.coins == 0, "failure reaches result without payment")
		view.find_child("SkyContinue", true, false).pressed.emit()
		run = app.model.camp_goals.sky_run
		check(active.phase == "flight" and run.hull == 3 and run.power == 1, "retry button starts a fresh flight")
		run.change_phase("entry")
		run.boss_position = Vector2(200, 160)
		run.phase_time = Tuning.BOSS_ENTRY
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		run.boss_phase = 3
		run.boss_phase_age = 10
		run.hit_boss(run.boss_hp, "test")
		view._process(.017)
		check(active.phase == "clear", "Boss defeat commits before death animation")
		for index in range(39):
			view._process(.09)
		check(view.find_child("SkyContinue", true, false) != null, "next sortie becomes available after death animation")
	if active.phase == "clear" and view.find_child("SkyContinue", true, false) != null:
		var expected_gear: Dictionary = active.next_loadout.duplicate(true)
		view.find_child("SkyContinue", true, false).pressed.emit()
		run = app.model.camp_goals.sky_run
		check(expected_gear.power >= 1 and active.stage == 2 and run.loadout() == {"power":1,"weapons":[],"energy":0}, "next sortie resets temporary equipment")
		accept_draft(run)
		# Pulse readout follows real energy immediately on both full-charge pickup and release,
		# while energy_display keeps animating the progress bar.
		run.enemies.clear()
		run.next_flight = run.flights.size()
		run.config.gate = 1.0e9
		run.energy = 0
		view.energy_display = 0.0
		run.collect({"kind": "super"})
		view._process(.016)
		var hud_pickup: Dictionary = view.pulse_hud_state(run)
		check(run.energy == 100 and not view.super_button.disabled and hud_pickup.ready
			and int(hud_pickup.pips) == 5 and float(hud_pickup.bar_units) == 5 and float(hud_pickup.easing_units) < 2.5,
			"super pickup immediately shows 5/5 with ready state while bar animates up")
		for step_i in range(60):
			view._process(.02)
		check(view.energy_display >= 99.0, "animated pulse bar catches up after pickup")
		check(run.use_super(), "ready pulse releases cleanly")
		view._process(.016)
		var hud_release: Dictionary = view.pulse_hud_state(run)
		check(run.energy == 0 and view.super_button.disabled and not hud_release.ready
			and int(hud_release.pips) == 0 and float(hud_release.bar_units) == 0 and float(hud_release.easing_units) > 2.5,
			"pulse release immediately drops readout to 0/5 while bar animates down")
		for step_i in range(60):
			view._process(.02)
		check(view.energy_display <= 1.0, "animated pulse bar catches up after release")
		if visible:
			await native_pressure(app, run)
	push_key(app.companion_window, KEY_ESCAPE, true)
	await frames()
	check(app.model.state.camp.activity.is_empty() and app.model.camp_goals.sky_run == null
		and not app.desktop_view.activity_open(), "Escape closes and releases the battle")
	app.queue_free()
	await frames()

func live_flight(app: Node, view: Control, run: Battle) -> void:
	var shots := {}
	var target := Battle.HOME
	var render_samples: Array[float] = []
	var focus_interruptions := 0
	var started := Time.get_ticks_usec()
	var last := started
	for frame in range(24000):
		if app.model.state.camp.activity.paused:
			focus_interruptions += 1
			view.toggle_pause()
			last = Time.get_ticks_usec()
		if frame % 6 == 0:
			target = Driver.choose(run, target)
		accept_draft(run)
		view.pointer = target
		if run.phase == "boss":
			run.use_super()
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if frame > 70:
			render_samples.append(float(now - last) / 1000.0)
		last = now
		if run.phase == "waves" and run.stage_time > 14 and not shots.has("flight"):
			shots.flight = true
			await snapshot(app, "flight")
			last = Time.get_ticks_usec()
		if run.phase == "entry" and run.phase_time > .55 and not shots.has("warning"):
			shots.warning = true
			await snapshot(app, "warning")
			last = Time.get_ticks_usec()
		if run.phase == "boss" and run.hostile.live.size() >= 8 and not shots.has("boss"):
			shots.boss = true
			await snapshot(app, "boss")
			last = Time.get_ticks_usec()
		if run.pulse_age > Tuning.PULSE_CHARGE + Tuning.PULSE_BURST + .12 and not shots.has("pulse"):
			shots.pulse = true
			await snapshot(app, "pulse")
			last = Time.get_ticks_usec()
		if run.phase == "death" and run.phase_time > .55 and not shots.has("explosion"):
			shots.explosion = true
			await snapshot(app, "explosion")
			last = Time.get_ticks_usec()
		if run.phase in ["won", "lost"]:
			break
		if now - started > 200000000:
			break
	check(run.phase == "won" and app.model.state.camp.activity.phase == "clear",
		"real-time native flight completes (%s at %.2f s, hull %d)" % [run.phase, run.clock, run.hull])
	await snapshot(app, "result")
	render_samples.sort()
	if not render_samples.is_empty():
		perf.native = {"frames": render_samples.size(), "p50_ms": render_samples[int(render_samples.size() * .50)],
			"p95_ms": render_samples[int(render_samples.size() * .95)], "worst_ms": render_samples.back(),
			"peak_bullets": run.hostile.peak, "peak_enemies": run.enemies.peak,
			"window": str(app.companion_window.size), "renderer": RenderingServer.get_current_rendering_method(),
			"focus_interruptions": focus_interruptions}

func native_pressure(app: Node, run: Battle) -> void:
	run.enemies.clear()
	run.friendly.clear()
	run.hostile.clear()
	fill_stress(run)
	await snapshot(app, "pressure")
	for index in range(8):
		await RenderingServer.frame_post_draw
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	for index in range(140):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now - start) / 1000.0)
		start = now
	samples.sort()
	perf.native_pressure = {"frames": samples.size(), "p50_ms": samples[int(samples.size() * .5)],
		"p95_ms": samples[int(samples.size() * .95)], "worst_ms": samples.back(),
		"peak_hostile": run.hostile.peak, "peak_enemies": run.enemies.peak, "peak_friendly": run.friendly.peak}
	check(samples[int(samples.size() * .95)] < 33.34, "visible pressure p95 stays above 30 FPS")

func run() -> void:
	report_path = OS.get_cmdline_user_args()[0]
	visible = DisplayServer.get_name() != "headless"
	if visible:
		Engine.max_fps = 60
	check_generation()
	formation_sizes()
	activation()
	player_rules()
	pulse_rules()
	boss_rules()
	boss_rush()
	audio_rules()
	rules_and_save()
	flights_test()
	pool_endurance()
	await ui_test()
	var report := FileAccess.open(report_path, FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "campaign": clears,
		"performance": perf}, "\t"))
	report.close()
	print("RADISH SKY %d assertions, %d failures %s" % [assertions, failures.size(), str(failures)])
	quit(0 if failures.is_empty() else 1)
