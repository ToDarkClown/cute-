extends SceneTree

# 压力帧率探针：真实窗口下填满对象池，采样渲染帧间隔与绘制调用。

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var view: Control
var run: Battle
var report_path := ""
var failures := []

func _initialize() -> void:
	call_deferred("run_all")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func fill() -> void:
	run.enemies.clear()
	run.friendly.clear()
	run.hostile.clear()
	run.weapons.clear()
	run.drops.clear()
	run.drop_index = run.config.drops.size()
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
		var unit: Dictionary = run.enemies.live.back()
		unit.armed = true
		unit.hp = 1000000
		unit.max_hp = unit.hp
		unit.path = "line"
		unit.speed = 0.0
		unit.fire = 1.0e9
		unit.age = -1000.0
	for index in range(Battle.HOSTILE_CAP):
		run.shot(run.hostile, Vector2(29 + (index % 20) * 17, 134 + int(index / 20) * 20), Vector2(0, 19), index % 3)
	for index in range(Battle.FRIENDLY_CAP):
		run.shot(run.friendly, Vector2(29 + (index % 20) * 17, 526 - int(index / 20) * 11), Vector2(0, -9), 0, 1.0)

# 让每一帧都模拟两步：慢机不能在采样结束前把整池打空。
func render_one() -> void:
	view._process(1.0 / 60.0)
	await RenderingServer.frame_post_draw

func sample(label: String, n := 180) -> Dictionary:
	for index in range(10):
		await render_one()
	var samples: Array[float] = []
	var processing: Array[float] = []
	var start := Time.get_ticks_usec()
	for index in range(n):
		var begin := Time.get_ticks_usec()
		view._process(1.0 / 60.0)
		processing.append((Time.get_ticks_usec() - begin) / 1000.0)
		await RenderingServer.frame_post_draw
		if label.begins_with("stress") and (run.enemies.live.size() != Battle.ENEMY_CAP or
				run.hostile.live.size() != Battle.HOSTILE_CAP or run.friendly.live.size() != Battle.FRIENDLY_CAP):
			if failures.is_empty(): failures.append(label + ": stress fixture drift")
		var now := Time.get_ticks_usec()
		samples.append((now - start) / 1000.0)
		start = now
	samples.sort()
	processing.sort()
	var stats := {"label": label, "p50": samples[int(samples.size() * .5)], "p95": samples[int(samples.size() * .95)],
		"worst": samples.back(), "p95_process_ms": processing[int(processing.size() * .95)], "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"enemies": run.enemies.live.size(), "hostile": run.hostile.live.size(), "friendly": run.friendly.live.size()}
	return stats

func choose_for_benchmark(id: String) -> float:
	var cards := run.cards
	cards.offer = cards.options(run)
	var t := Time.get_ticks_usec()
	view.queue_redraw()
	await render_one()
	var cost := (Time.get_ticks_usec() - t) / 1000.0
	if not run.choose_card(cards.activity_id, cards.attempt, cards.picks.size() + 1, id):
		failures.append("benchmark could not pick " + id)
	cards.preview(1)
	return cost

func run_all() -> void:
	if not "--test-user" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	report_path = OS.get_cmdline_user_args()[0]
	Engine.max_fps = 60
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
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
	view.set_process(false)
	view.find_child("SkyLaunch", true, false).pressed.emit()
	await frames(3)
	view.activity().paused = false
	run = app.model.camp_goals.sky_run
	var active: Dictionary = view.activity()
	if run.cards == null:
		run.begin_cards(active.id, active.economy_attempt)
	for index in range(360):
		run.advance(1.0 / 60.0, Vector2.ZERO, Battle.HOME)
		run.sounds.clear()
	view.queue_redraw()
	var rows := []
	var window: Window = app.companion_window
	var size := str(window.size)
	var dpi := DisplayServer.screen_get_dpi(window.current_screen)
	await RenderingServer.frame_post_draw
	window.get_texture().get_image().save_png(report_path.get_base_dir() + "/wave.png")
	rows.append(await sample("wave"))
	fill()
	view.queue_redraw()
	await RenderingServer.frame_post_draw
	window.get_texture().get_image().save_png(report_path.get_base_dir() + "/stress.png")
	rows.append(await sample("stress"))
	run.change_phase("waves")
	var first := await choose_for_benchmark("beam")
	var second := await choose_for_benchmark("beam_pair")
	fill()
	rows.append(await sample("stress_evolved"))
	var missed := {"enemies": run.enemies.missed, "friendly": run.friendly.missed,
		"hostile": run.hostile.missed, "effects": run.effects.missed}
	run.hostile.clear()
	run.friendly.clear()
	for enemy in run.enemies.live:
		enemy.speed = 0.0
		enemy.age = -1000.0
		enemy.fire = 1.0e9
	rows.append(await sample("enemies_only"))
	var diagnostic := {}
	if "diagnostic" in OS.get_cmdline_user_args():
		view.hide()
		var resting := []
		var previous := Time.get_ticks_usec()
		for i in 100:
			await RenderingServer.frame_post_draw
			var at := Time.get_ticks_usec()
			resting.append((at - previous) / 1000.0)
			previous = at
		resting.sort()
		diagnostic = {"hidden_app_p50_ms": resting[50], "hidden_app_p95_ms": resting[95], "game_fps_cap": Engine.max_fps,
			"monitor_hz": DisplayServer.screen_get_refresh_rate(window.current_screen), "focused": window.has_focus(),
			"low_processor": OS.low_processor_usage_mode, "frame_delta": app.get_process_delta_time()}
		view.show()
		if "present_control" in OS.get_cmdline_user_args():
			var id := window.get_window_id()
			var old := DisplayServer.window_get_vsync_mode(id)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED, id)
			await frames(12)
			fill()
			diagnostic["present_control"] = {"previous_mode": old, "active_mode": DisplayServer.window_get_vsync_mode(id),
				"stress": await sample("stress_no_vsync",120)}
			DisplayServer.window_set_vsync_mode(old, id)
			diagnostic.present_control["restored_mode"] = DisplayServer.window_get_vsync_mode(id)
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"size": size, "dpi": dpi, "pick_frame_ms": [first, second], "missed": missed, "rows": rows, "environment": diagnostic, "failures": failures}, "\t"))
	file.close()
	print(JSON.stringify(rows))
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
