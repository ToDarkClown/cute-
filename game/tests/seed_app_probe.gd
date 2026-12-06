extends SceneTree
## 真实 app 通道上的接种子验收：窗口、鼠标输入、规则推进、结算。
## godot --path game --script res://tests/seed_app_probe.gd -- --out=<dir>

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Seed = preload("res://scripts/garden_guard/s5_seed_rules.gd")
const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")

var out_dir := "user://seed_shots"
var app: Node
var failures: Array[String] = []
var assertions := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func frames(n: int) -> void:
	for i in range(n):
		app._process(1.0 / 60.0)
		await process_frame

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(480, 400)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.switch_mode("pet")
	await frames(2)
	app.model.camp_goals.stop_activity()
	check(app.model.camp_goals.start_activity("play_pea"), "打开接种子")
	app.resize_companion()
	await frames(4)
	var a: Dictionary = app.model.state.camp.activity
	check(app.companion_window.content_scale_size == Vector2i(480, 400), "小游戏使用 480x400 逻辑画布")
	check(a.get("ready_for", 0.0) > 0.0, "开局有倒计时")
	await _shot("seed_app_ready")
	# 倒计时结束后自动接种子
	var motion := InputEventMouseMotion.new()
	var movers := 0
	for i in range(60 * 12):
		if not is_instance_valid(app) or app.model.state.camp.activity.is_empty():
			break
		var live: Dictionary = app.model.state.camp.activity
		if float(live.ready_for) > 0.0:
			app._process(1.0 / 60.0)
			await process_frame
			continue
		var target := float(live.pet_x)
		var lowest: Dictionary = {}
		var thorn := false
		for seed in live.seeds:
			if int(seed.kind) == C.Kind.THORN:
				if absf(float(seed.x) - float(live.pet_x)) < 74.0 and float(seed.y) > 200.0:
					thorn = true
			elif float(seed.y) < 320.0 and (lowest.is_empty() or float(seed.y) > float(lowest.y)):
				lowest = seed
		if thorn:
			target = clampf(float(live.pet_x) + (90.0 if live.pet_x < 240.0 else -90.0), C.PET_MIN, C.PET_MAX)
		elif not lowest.is_empty():
			target = float(lowest.x)
			var need := C.required_color(int(lowest.kind))
			if need >= 0 and need != int(live.color) and not Seed.harvest_active(live):
				var press := InputEventMouseButton.new()
				press.button_index = MOUSE_BUTTON_LEFT
				press.pressed = true
				press.position = Vector2(target, 300)
				app.companion_window.push_input(press, true)
				var release := InputEventMouseButton.new()
				release.button_index = MOUSE_BUTTON_LEFT
				release.pressed = false
				release.position = Vector2(target, 300)
				app.companion_window.push_input(release, true)
		if i >= 716:
			print("loop i=", i, " id=", live.get("id"), " elapsed=", live.get("elapsed"), " score=", live.get("score"),
				" ended=", live.get("ended"), " result=", app.model.state.camp.activity_result.get("id", -1))
		motion.position = Vector2(move_toward(float(live.pet_x), target, 26.0), 300)
		app.companion_window.push_input(motion, true)
		movers += 1
		app._process(1.0 / 60.0)
		await process_frame
		if i == 240:
			await _shot("seed_app_play")
	check(movers > 400, "鼠标移动被真实输入通道接收")
	a = app.model.state.camp.activity
	check(int(a.score) > 0, "自动游玩能接到种子得分：" + str(a.score))
	check(int(a.catches) > 5, "接取计数正常：" + str(a.catches))
	check(Rules.valid(a), "运行中的回合状态合法")
	# 强制进入丰收并抓一张
	a.energy = C.ENERGY_MAX
	if not Seed.harvest_active(a):
		a.seeds.append({"id": Seed.next_id(a), "x": float(a.pet_x), "y": C.CATCH_TOP + 1.0,
			"fall": 140.0, "vx": 0.0, "wave": 0.0, "phase": 0.0, "kind": C.Kind.GOLD, "spin": 0.0, "t": 1.0})
	for i in range(30):
		app._process(1.0 / 60.0)
		await process_frame
	check(Seed.harvest_active(a) or int(a.harvests) > 0, "能量满后触发丰收")
	await _shot("seed_app_harvest")
	for i in range(60 * 4):
		app._process(1.0 / 60.0)
		await process_frame
	await _shot("seed_app_harvest_late")
	# 直接结算
	a = app.model.state.camp.activity
	var coins_before: int = app.model.state.profile.coins
	Rules.end(a, true)
	a.end_for = 0.0
	app._process(0.02)
	await frames(4)
	check(not app.model.state.camp.activity_result.is_empty(), "结算记录生成")
	check(app.model.state.profile.coins >= coins_before, "结算发放金币")
	await _shot("seed_app_result")
	# 结算页的拖动热区不应再弹气泡提示，否则会压住评价徽标。
	var drag: Control = app.desktop_view.find_child("WindowDragHandle", true, false)
	check(drag != null and drag.tooltip_text == "", "接种子结算页不显示拖动提示气泡")
	# 退出并重进，确认没有残留
	# 公共小游戏工具栏的正式行为是「最小化 / 音量 / 退出」三枚按钮，
	# 与其他机台一致；此前断言「只保留退出」与公共组件约定不符。
	var bar: Control = app.desktop_view.find_child("ArcadeToolbar", true, false)
	check(bar != null and bar.get_children().map(func(b): return str(b.name)) == ["Minimize", "Volume", "Exit"],
		"小游戏工具栏保留最小化 / 音量 / 退出三枚按钮")
	if bar != null:
		var btn: Button = bar.get_node("Exit")
		var point := btn.get_global_rect().get_center()
		var down := InputEventMouseButton.new()
		down.button_index = MOUSE_BUTTON_LEFT
		down.pressed = true
		down.position = point
		app.companion_window.push_input(down, true)
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_LEFT
		up.pressed = false
		up.position = point
		app.companion_window.push_input(up, true)
		await frames(4)
		check(app.model.state.camp.activity.is_empty(), "点击底部退出按钮能离开小游戏")
		check(app.model.camp_goals.start_activity("play_pea"), "退出后可以重新进入")
		app.resize_companion()
		await frames(3)
		var again: Dictionary = app.model.state.camp.activity
		check(int(again.score) == 0 and again.seeds.is_empty() and float(again.energy) == 0.0,
			"重进是全新的一局")
		await _shot("seed_app_replay")
	print(JSON.stringify({"assertions": assertions, "failures": failures, "score": a.score}))
	quit(0 if failures.is_empty() else 1)

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var image: Image = app.companion_window.get_texture().get_image()
	image.save_png(out_dir + "/" + name + ".png")
