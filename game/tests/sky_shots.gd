extends SceneTree

# 空战画面采集：手动推进模拟，再渲染截图，避免实时试飞占满墙钟。
# 用法： godot --path game --script res://tests/sky_shots.gd -- <report.json>

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")
const Driver = preload("res://tests/sky_driver.gd")
const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")

var app: Node
var view: Control
var run: Battle
var report_path := ""
var out_dir := ""

func _initialize() -> void:
	call_deferred("run_all")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = app.companion_window.get_texture().get_image()
	image.save_png(out_dir + "/sky_" + name + ".png")

func sim(seconds: float) -> void:
	var target: Vector2 = view.pointer
	var steps := int(seconds * 60.0)
	for index in range(steps):
		if index % 6 == 0:
			target = Driver.choose(run, target)
		view.pointer = target if target.is_finite() else Vector2.INF
		run.advance(1.0 / 60.0, Vector2.ZERO, target if target.is_finite() else Vector2.INF)
		run.sounds.clear()
		if run.phase in ["won", "lost"]:
			return

func run_all() -> void:
	report_path = OS.get_cmdline_user_args()[0]
	out_dir = report_path.get_base_dir()
	Engine.max_fps = 60
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(4)
	app.switch_mode("garden")
	app.s4_menu.play_menu()
	await frames(3)
	for button in app.modal.find_children("*", "Button", true, false):
		if button.text == "分数挑战":
			button.pressed.emit()
			break
	await frames(3)
	var entry: Button = app.modal.find_child("Arcade_play_sky", true, false)
	entry.pressed.emit()
	await frames(4)
	view = app.desktop_view.find_child("RadishSky", true, false)
	await shoot("select")
	view.find_child("SkyLaunch", true, false).pressed.emit()
	await frames(3)
	run = app.model.camp_goals.sky_run
	app.model.state.camp.activity.paused = false
	# 1. 开场编队。
	sim(7.0)
	await frames(2)
	await shoot("wave")
	# 2. 中盘混战：推进到高密度。
	sim(16.0)
	await frames(2)
	await shoot("flight")
	# 3. 脉冲：充满能量后在混战中释放。
	run.energy = 100
	run.use_super()
	for index in range(int((Tuning.PULSE_CHARGE + Tuning.PULSE_BURST + .16) * 60.0)):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		run.sounds.clear()
	await frames(2)
	await shoot("pulse")
	# 4. Boss 入场与战斗。
	run.next_flight = run.flights.size()
	run.pending.clear()
	run.enemies.clear()
	run.stage_time = float(run.config.gate)
	run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	for index in range(70):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		run.sounds.clear()
	await frames(2)
	await shoot("warning")
	for index in range(150):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		run.sounds.clear()
	for index in range(120):
		if run.pending_skill >= 0 and run.warning > .1:
			break
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		run.sounds.clear()
	await frames(2)
	await shoot("boss_telegraph")
	for index in range(40):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		run.sounds.clear()
	await frames(2)
	await shoot("boss")
	# 5. Boss 三阶段：直接切到第三阶段，保留足够血量以拍摄。
	run.cannon = 1.0e9
	run.boss_hp = run.boss_max * .36
	run.boss_phase = 3
	run.boss_phase_age = 0.0
	run.boss_lock = Tuning.BOSS_PHASE_LOCK
	run.pending_skill = -1
	run.burst_count = 0
	for index in range(40):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		run.sounds.clear()
	await frames(2)
	await shoot("boss_phase3")
	run.cannon = .12
	# 6. 击毁演出。
	run.boss_lock = 0.0
	run.hit_boss(run.boss_hp + 10.0, "test")
	for index in range(70):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		run.sounds.clear()
	await frames(2)
	await shoot("boss_death")
	for index in range(90):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		run.sounds.clear()
	await frames(2)
	await shoot("boss_core")
	# 7. 压力画面。
	app.model.state.camp.activity.phase = "flight"
	run.phase = "boss"
	run.boss_position = Vector2(200, 164)
	run.boss_hp = run.boss_max
	run.boss_lock = 99.0
	run.invincible = 99.0
	for index in range(Battle.ENEMY_CAP):
		run.spawn_enemy(6, (index % 10 + .5) / 10.0, 0.0, index)
		run.enemies.live.back().p.y = 120 + int(index / 10) * 34
		run.enemies.live.back().armed = true
	for index in range(Battle.HOSTILE_CAP):
		run.shot(run.hostile, Vector2(29 + (index % 20) * 17, 130 + int(index / 20) * 18), Vector2(0, 19), index % 4)
	for index in range(Battle.FRIENDLY_CAP):
		run.shot(run.friendly, Vector2(29 + (index % 20) * 17, 520 - int(index / 20) * 10), Vector2(0, -9), 0, 1.0)
	await frames(3)
	await shoot("pressure")
	# 8. 暂停与结算。
	run.phase = "boss"
	run.boss_hp = 1.0
	view._process(.017)
	await frames(3)
	await shoot("result")
	if not app.model.state.camp.activity.paused:
		view.toggle_pause()
	await frames(2)
	await shoot("pause")
	var report := FileAccess.open(report_path, FileAccess.WRITE)
	report.store_string(JSON.stringify({"shots": 9, "hull": run.hull, "score": run.score}))
	report.close()
	print("SKY SHOTS DONE")
	app.queue_free()
	await frames(2)
	quit(0)
