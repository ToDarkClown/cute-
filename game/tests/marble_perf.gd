extends SceneTree
## Frame-cost probe for 连珠小径: renders the cabinet for a few thousand frames
## and reports the real per-frame cost, plus the pool sizes that would grow if
## effects leaked.
## Run: godot --path game -s tests/marble_perf.gd -- <report.json>

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = preload("res://scripts/garden_guard/s5_marble.gd")
const MarbleView = preload("res://scripts/garden_guard/s5_marble_view.gd")
const MarbleAudio = preload("res://scripts/garden_guard/s5_marble_audio.gd")

var view: Control
var activity: Dictionary
var audio: Node
var chrome: Control
var frame_us: Array[int] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(480, 400)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(480, 400)
	await process_frame
	await process_frame
	audio = MarbleAudio.new()
	audio.set("muted", true)
	root.add_child(audio)
	chrome = Control.new()
	chrome.size = Vector2(480, 400)
	root.add_child(chrome)
	view = MarbleView.new()
	view.size = Vector2(480, 400)
	chrome.add_child(view)
	var results := {}
	for level in [1, 30, 100]:
		results["level_" + str(level)] = await measure(level)
	results["pool"] = pool_report()
	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify(results, "\t"))
	report.close()
	print("marble perf: ", JSON.stringify(results))
	quit(0)

func measure(level: int) -> Dictionary:
	activity = Arcade.new_game("play_marble", 11, false, level, 20261127)
	activity.ready_for = 0.0
	Rules.tick(activity, 3.0)
	view.configure(activity, ThemeDB.fallback_font, 7)
	view.reset_level_view()
	frame_us.clear()
	# 120 warm-up frames, then 600 measured frames while the chain keeps moving.
	for i in range(720):
		var started := Time.get_ticks_usec()
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 7, audio)
		await process_frame
		var cost := Time.get_ticks_usec() - started
		if i >= 120:
			frame_us.append(cost)
	frame_us.sort()
	var total := 0
	for value in frame_us:
		total += value
	var count := maxi(1, frame_us.size())
	return {
		"beads": activity.marble.beads.size(),
		"avg_ms": snappedf(float(total) / float(count) / 1000.0, 0.001),
		"p95_ms": snappedf(float(frame_us[int(float(count) * 0.95)]) / 1000.0, 0.001),
		"max_ms": snappedf(float(frame_us[count - 1]) / 1000.0, 0.001),
		"fps": int(round(1.0 / (float(total) / float(count) / 1000000.0)))
	}

func pool_report() -> Dictionary:
	return {
		"effects": view.effects.size(),
		"particles": view.particles.size(),
		"coins": view.coins.size(),
		"ghosts": view.ghosts.size(),
		"squeezes": view.squeezes.size(),
		"vis": view.vis.size(),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"memory_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)
	}
