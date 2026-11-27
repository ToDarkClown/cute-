extends SceneTree
## 接种子表现层帧时间采样（开发期）。godot --path game --script res://tests/seed_perf.gd

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Seed = preload("res://scripts/garden_guard/s5_seed_rules.gd")
const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const SeedView = preload("res://scripts/garden_guard/s5_seed_view.gd")
const SeedAudio = preload("res://scripts/garden_guard/s5_seed_audio.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")

var view: SeedView
var activity: Dictionary
var audio: Node
var font: Font

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(480, 400)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(480, 400)
	await process_frame
	await process_frame
	font = load("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
	var art := Art.new()
	audio = SeedAudio.new()
	audio.set("muted", true)
	root.add_child(audio)
	var host := Control.new()
	host.size = Vector2(480, 400)
	root.add_child(host)
	activity = Rules.new_game("play_pea", 5, false)
	activity.ready_for = 0.0
	view = SeedView.new()
	view.size = Vector2(480, 400)
	host.add_child(view)
	view.configure(activity, font, 4, art.portrait("bigmouth"), 1.0, art.life_frames("bigmouth"), art.life_render_scale("bigmouth"))
	# 高密度：8 关 + 丰收
	activity.stage = 4
	activity.elapsed = 106.0
	activity.harvest = {"phase": 2, "t": 1.0, "count": 0, "extra": 0, "warned": false, "final": false}
	for i in range(600):
		activity.harvest.phase = 2
		activity.harvest.t = 2.0
		activity.harvest.warned = false
		if activity.seeds.size() < 12:
			activity.seeds.append({"id": Seed.next_id(activity), "x": 40.0 + float((i * 37) % 400),
				"y": 90.0 + float((i * 53) % 160), "fall": 150.0, "vx": 0.0, "wave": 24.0,
				"phase": 1.0, "kind": int(i % 5), "spin": 0.2, "t": 0.6})
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
		activity.pet_x = 240.0 + sin(i * 0.1) * 120.0
	await process_frame
	var times: Array[float] = []
	var previous := Time.get_ticks_usec()
	for i in range(300):
		activity.harvest.phase = 2
		activity.harvest.t = 2.0
		if activity.seeds.size() < 12:
			activity.seeds.append({"id": Seed.next_id(activity), "x": 40.0 + float((i * 37) % 400),
				"y": 90.0 + float((i * 53) % 160), "fall": 150.0, "vx": 0.0, "wave": 24.0,
				"phase": 1.0, "kind": int(i % 5), "spin": 0.2, "t": 0.6})
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now - previous) / 1000.0)
		previous = now
	times.sort()
	print("seeds=", activity.seeds.size(), " particles=", view.particles.filter(func(p): return float(p.life) > 0.0).size())
	print("frame p50=", snapped(times[150], 0.01), "ms p95=", snapped(times[285], 0.01), "ms max=", snapped(times[-1], 0.01), "ms")
	quit(0)
