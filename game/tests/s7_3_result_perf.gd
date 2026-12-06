extends SceneTree
## S7-3 结算页性能探针：同一台机器、同一窗口尺寸下对比
## ① 局内（无结算页）② 结算页开场动画 ③ 结算页静止。
## 静止阶段应当不再有面板重绘，帧时间回到局内水平。
## Run: godot --path game --script res://tests/s7_3_result_perf.gd -- <report.json> --test-user

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe

var app: Node
var samples := {}
var report := ""

func _initialize() -> void:
	run.call_deferred()

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

## 采一段帧时间（毫秒），返回 p50 / p95 / 最大。
func sample(count: int) -> Dictionary:
	var deltas: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in range(count):
		await process_frame
		var now := Time.get_ticks_usec()
		deltas.append(float(now - last) / 1000.0)
		last = now
	deltas.sort()
	var total := 0.0
	for d in deltas:
		total += d
	return {"p50": snappedf(deltas[int(deltas.size() * .5)], .01),
		"p95": snappedf(deltas[mini(deltas.size() - 1, int(deltas.size() * .95))], .01),
		"max": snappedf(deltas[deltas.size() - 1], .01),
		"mean": snappedf(total / float(deltas.size()), .01),
		"frames": deltas.size()}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	# 报告路径是唯一必需参数；存档目录始终是本进程独占的临时 user:// 目录。
	if args.is_empty():
		quit(2)
		return
	report = args[0]
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s7_3_perf_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(12)
	app.switch_mode("pet")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await frames(6)
	app.model.state.profile.coins = 5000
	app.model.camp_goals.stop_activity()
	app.model.state.camp.activity_result = {}
	app.model.camp_goals.start_activity("play_pea")
	var current: Dictionary = app.model.state.camp.activity
	var a: Dictionary = Rules.new_game("play_pea", 77, false, 8, false)
	a.id = current.id
	a.actor = current.actor
	a.score = 268
	a.economy_credit = 268
	a.economy_ms = 118000.0
	app.model.state.camp.activity = a
	app.resize_companion()
	await frames(6)
	samples["in_game"] = await sample(90)
	# 冷启动成本：纸张纹理是静态缓存，第一次构建的耗时只发生一次。
	var panel_script: GDScript = load("res://scripts/garden_guard/s5_arcade_result_panel.gd")
	var cold: Control = panel_script.new()
	var cold_start := Time.get_ticks_usec()
	cold.setup(app, {"kind": "play_pea", "title": "丰收果园", "status": "本局结束",
		"coins": 120, "balance": 5000, "coin_from": 0,
		"stats": [["本局得分", "120 分"], ["最高连击", "×3"]],
		"record": {"caption": "最高纪录", "value": "120", "note": "达到最高", "ratio": 1.0, "fresh": false},
		"rewards": {"supply": "出征补给 +1"},
		"reply": {"actor": "bigmouth", "text": "大嘴高兴地蹦了一下"},
		"actions": []})
	samples["cold_setup_ms"] = snappedf(float(Time.get_ticks_usec() - cold_start) / 1000.0, .01)
	cold.free()
	Rules.end(a, true)
	a.end_for = 0.0
	app._process(0.01)
	app.desktop_view.refresh()
	await frames(2)
	# 开场：面板首次绘制（含一次性纸纹生成）与动画中的帧
	samples["intro"] = await sample(60)
	await frames(90)
	var panel: Control = app.desktop_view.find_child("ArcadeResultPanel", true, false)
	samples["idle"] = await sample(90)
	samples["panel_processing"] = panel != null and panel.is_processing()
	samples["panel_draws"] = int(panel.get("draws")) if panel != null else -1
	await frames(60)
	if panel != null:
		samples["panel_draws_after"] = int(panel.get("draws"))
	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify(samples, "  "))
	file.close()
	print("S7-3 perf: ", JSON.stringify(samples))
	quit(0)
