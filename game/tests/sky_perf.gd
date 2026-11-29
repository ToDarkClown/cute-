extends SceneTree

# 压力帧率探针：真实窗口下填满对象池，采样渲染帧间隔与绘制调用。

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")

var app: Node
var view: Control
var run: Battle
var report_path := ""

func _initialize() -> void:
	call_deferred("run_all")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func fill() -> void:
	run.enemies.clear()
	run.friendly.clear()
	run.hostile.clear()
	run.change_phase("boss")
	run.boss_vulnerable = true
	run.boss_position = Vector2(200, 164)
	run.boss_hp = run.boss_max
	run.boss_lock = 100.0
	run.invincible = 100.0
	run.cannon = 100.0
	for index in range(Battle.ENEMY_CAP):
		run.spawn_enemy(6, (index % 10 + .5) / 10.0, 0.0, index)
		run.enemies.live.back().p.y = 127 + int(index / 10) * 36
		run.enemies.live.back().armed = true
	for index in range(Battle.HOSTILE_CAP):
		run.shot(run.hostile, Vector2(29 + (index % 20) * 17, 134 + int(index / 20) * 20), Vector2(0, 19), index % 4)
	for index in range(Battle.FRIENDLY_CAP):
		run.shot(run.friendly, Vector2(29 + (index % 20) * 17, 526 - int(index / 20) * 11), Vector2(0, -9), 0, 1.0)

func sample(label: String) -> Dictionary:
	for index in range(10):
		await RenderingServer.frame_post_draw
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	for index in range(180):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now - start) / 1000.0)
		start = now
	samples.sort()
	var stats := {"label": label, "p50": samples[int(samples.size() * .5)], "p95": samples[int(samples.size() * .95)],
		"worst": samples.back(), "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"enemies": run.enemies.live.size(), "hostile": run.hostile.live.size(), "friendly": run.friendly.live.size()}
	return stats

func run_all() -> void:
	report_path = OS.get_cmdline_user_args()[0]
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
	app.modal.find_child("Arcade_play_sky", true, false).pressed.emit()
	await frames(4)
	view = app.desktop_view.find_child("RadishSky", true, false)
	view.find_child("SkyLaunch", true, false).pressed.emit()
	await frames(3)
	run = app.model.camp_goals.sky_run
	for index in range(360):
		run.advance(1.0 / 60.0, Vector2.ZERO, Battle.HOME)
		run.sounds.clear()
	var rows := []
	rows.append(await sample("wave"))
	fill()
	rows.append(await sample("stress"))
	run.hostile.clear()
	run.friendly.clear()
	for enemy in run.enemies.live:
		enemy.speed = 0.0
		enemy.age = -1000.0
		enemy.fire = 1.0e9
	rows.append(await sample("enemies_only"))
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"rows": rows, "failures": []}, "\t"))
	file.close()
	print(JSON.stringify(rows))
	app.queue_free()
	await frames(2)
	quit(0)
