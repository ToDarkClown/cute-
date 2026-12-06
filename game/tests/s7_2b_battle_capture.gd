extends "res://tests/s7_2_ui_test.gd"
## Captures the real app while combat advances by deterministic logical ticks.
## Legacy wave two and the regional boss waves are staged to reach the events quickly.

const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")

var observed: Array = []

func launch(id: String) -> Dictionary:
	app.close_modal()
	app.paused = true
	var preferences: Dictionary = app.model.state.settings
	check(app.model.start_campaign_preview(id, false, false, "C"), id + " uses the campaign preview entry")
	for key in ["large_text", "reduced_motion", "order_intro_seen"]:
		if preferences.has(key):
			app.model.state.settings[key] = preferences[key]
	app.main_view.rebuild()
	app.main_view.refresh()
	return app.model.state.battle

func capture_state(filename: String, b: Dictionary, details: Dictionary) -> void:
	app.present_events()
	app.main_view.sync_actors()
	app.main_view.refresh()
	if is_instance_valid(app.main_view.escort_cart):
		app.main_view.escort_cart.update_cart(0.0, false)
	observed.append({"image": filename, "level": b.level, "wave": b.wave + 1, "tick": b.tick, "details": details.duplicate(true)})
	await screenshot(filename)

func start_staged_wave(b: Dictionary, wave: int, placements: Dictionary) -> void:
	b.wave = wave
	for pad in placements:
		app.model.place(placements[pad], pad)
	check(not b.guardians.is_empty(), b.level + " staged wave has legal defenders")
	app.start_or_resume()
	app.paused = true
	check(b.phase == "battle", b.level + " entered live combat")

func escort() -> void:
	var b := launch("S7M02")
	var hud: Control = app.main_view.find_child("EscortObjectiveHUD", true, false)
	check(hud != null and hud.maximum == b.goal.cart.max_hp and "等待出发" in hud.status, "分段护送备战时可见任务和真实生命")
	await capture_state("01-escort-ready.png", b, {"cart": b.goal.cart})
	start_staged_wave(b, 0, {0: "bigmouth", 2: "mushroom"})
	var captured := {}
	for unused in range(290):
		if b.phase != "battle":
			break
		app.model.tick()
		var cart: Dictionary = b.goal.cart
		var alert := MechanismUI.escort_ambushes(app.model, b)
		if alert.urgent and not captured.has("ambush"):
			captured.ambush = true
			await capture_state("02-escort-ambush.png", b, {"cart": cart, "warning": alert})
		if cart.wait_left > 0 and not captured.has("load"):
			captured.load = true
			check("装载中" in MechanismUI.escort_status(b), "到站状态由实际装载计时驱动")
			await capture_state("03-escort-load.png", b, {"cart": cart})
		if cart.hp < cart.max_hp and not captured.has("hit"):
			captured.hit = true
			await capture_state("04-escort-hit.png", b, {"cart": cart})
			check(hud.current == cart.hp, "受击后 HUD 和车辆使用实际扣血结果")
		if captured.size() == 3:
			break
	check(captured.has("ambush") and captured.has("load"), "实战到站与伏击预告都出现")
	await last_delivery()
	b = launch("G067")
	start_staged_wave(b, 1, {0: "bigmouth", 2: "longneck"})
	for unused in 20:
		app.model.tick()
	var legacy_hud: Control = app.main_view.find_child("EscortObjectiveHUD", true, false)
	check(legacy_hud != null and b.goal.cart.spawned and legacy_hud.maximum == 6 and not b.get("mechanics", {}).has("escort"), "正式 G067 波二仍按旧规则出车，HUD 为 6 点生命")
	await capture_state("05-escort-legacy-g067.png", b, {"cart": b.goal.cart})

func last_delivery() -> void:
	var b := launch("S7M02")
	var cart: Dictionary = b.goal.cart
	var stops: Array = b.mechanics.escort.stops
	var last := stops.size() - 1
	# Start with a healthy cart at the end of the preceding segment.
	cart.spawned = true
	cart.stop_index = last
	cart.distance = app.model.path_length(b.mechanics.escort.lane) * stops[last - 1].progress
	for plot in b.plots.size():
		if app.model.mature(plot):
			app.model.farm(plot)
	start_staged_wave(b, last, {7: "bigmouth", 8: "mushroom", 9: "longneck", 6: "healer"})
	var unloaded := false
	for unused in 510:
		if b.phase != "battle":
			break
		app.model.tick()
		if not unloaded and cart.wait_left > 0:
			unloaded = true
			check("卸货中" in MechanismUI.escort_status(b), "终站真实装卸时钟显示卸货")
			await capture_state("06-escort-unload.png", b, {"cart": cart, "fixture": "从前一站完成后的状态进入末波"})
		if cart.arrived:
			check(MechanismUI.escort_status(b) == "运输完成", "装卸倒计时完成后才显示运输完成")
			await capture_state("07-escort-delivery.png", b, {"cart": cart, "fixture": "从前一站完成后的状态进入末波"})
			break
	check(unloaded and cart.arrived, "末波夹具产生真实卸货与抵达")

func regional_boss(id: String) -> void:
	var b := launch(id)
	var waves: Array = app.model.level().waves
	var wave := waves.find_custom(func(row): return row.spawns.any(func(spawn): return spawn.get("boss", false)))
	check(wave >= 0, id + " has a configured boss wave")
	start_staged_wave(b, wave, {0: "bigmouth", 1: "mushroom", 2: "deepseek", 3: "longneck", 4: "mushroom", 5: "claude"})
	var seen := {}
	for unused in 1100:
		if b.phase != "battle":
			break
		app.model.tick()
		var boss := MechanismUI.lived_boss(b)
		if boss.is_empty():
			continue
		var state: Dictionary = boss.boss
		if state.warning_until >= b.tick and not seen.has("warning"):
			seen.warning = true
			await capture_state(id.to_lower() + "-boss-warning.png", b, {"hp": boss.hp, "boss": state})
			var view: Node2D = app.main_view.nodes.get(boss.id)
			var rect := MechanismUI.boss_bar_rect(view.head_anchor(), app.main_view.board.size, app.model.state.settings.large_text)
			check(Rect2(Vector2.ZERO, app.main_view.board.size).encloses(rect)
				and app.main_view.find_child("BossHealthHUD", true, false) == null
				and "秒" in MechanismUI.boss_status(b, boss), id + " 跟随式首领预警显示在战场范围内")
		if (state.active_until > b.tick or MechanismUI.recent_mechanic(b, "boss_summon", 24)) and not seen.has("active"):
			seen.active = true
			await capture_state(id.to_lower() + "-boss-skill.png", b, {"hp": boss.hp, "boss": state})
		if state.phase == 2 and not seen.has("phase2"):
			seen.phase2 = true
			var spec := MechanismUI.Mechanics.boss_spec(b.mechanics.boss)
			check(boss.hp * 100 <= boss.max_hp * spec.threshold, id + " 第二阶段遵循实际生命阈值")
			await capture_state(id.to_lower() + "-boss-phase2.png", b, {"hp": boss.hp, "boss": state})
		if seen.size() == 3:
			break
	check(seen.has("warning"), id + " 实际进入首领技能预警")
	if id == "S7M10" and b.phase == "battle" and seen.has("phase2"):
		var boss := MechanismUI.lived_boss(b)
		boss.hp = 1
		for unused in 100:
			if b.phase != "battle" or b.goal.boss_defeated:
				break
			app.model.tick()
		check(b.goal.boss_defeated, "首领末击取证从 1 点生命进入真实受击结算")
		if b.goal.boss_defeated:
			await capture_state("s7m10-boss-defeated.png", b, {"goal": b.goal, "fixture": "首领剩 1 点生命后由守卫造成实际末击"})

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args or not "--preview" in args or not "--campaign-level=S7M02" in args:
		quit(2)
		return
	evidence = args[0].get_base_dir()
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(18)
	root.size = Vector2i(1280, 720)
	await frames()
	await escort()
	for id in ["S7M10", "S7M11", "S7M12"]:
		await regional_boss(id)
	app.queue_free()
	await frames()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "screenshots": screenshots, "frames": observed}, "\t"))
	file.close()
	quit(0 if failures.is_empty() else 1)
