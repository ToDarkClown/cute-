extends "res://tests/s7_guard_preview_test.gd"
## Scripted player-route test. AppScene and viewport GUI events are real; this is
## NOT a human playtest. Scenario entry can jump to a designated wave. Only
## simulation ticks represent game time, never use the test's wall time as latency.
const UI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
var trace := []
var origin_ms: int

func mark(event: String, detail: Variant = "") -> void:
	var b: Dictionary = app.model.state.battle
	trace.append({"level":b.level, "wave":b.wave + 1, "tick":b.tick, "phase":b.phase,
		"script_ms":Time.get_ticks_msec()-origin_ms, "event":event, "detail":detail})

func display_frame() -> void:
	app.main_view.refresh()
	app.main_view.sync_actors()
	await frames(4)

func enter(id: String, wave: int = 1, large: bool = true) -> void:
	app.close_modal()
	app.main_view.cancel_drag()
	app.cancel_aim()
	app.paused = false
	check(app.model.start_campaign_preview(id), id + " original authored level, inferred unlocks")
	app.model.state.battle.wave = wave - 1
	app.model.state.settings.tutorial = false
	app.model.state.settings.large_text = large
	app.clear_notice()
	app.dismiss_resource_floats()
	app.refresh_text_size()
	await display_frame()
	var view = app.main_view
	origin_ms = Time.get_ticks_msec()
	check(view.visible and view.hint.visible and not app.modal_open, id + " current playable window")
	check(view.hint.get_line_count() <= 2 and view.hint.size.y <= 50, id + " note fits")
	check(view.phase_goal.get_minimum_size().y <= 18, id + " objective line fits")
	mark("prep_visible", [view.hint.text, view.phase_goal.text, view.skill_states[0].text])

func pad_at(slot: int) -> Vector2:
	return app.main_view.board.global_position + app.model.pad_position(slot)

func place_by_input(id: String, slot: int) -> void:
	await click(card(id))
	check(app.main_view.selected == id, id + " recruited by card")
	if id == "bell":
		check("两位" in app.main_view.hint.text and "取消" in app.main_view.hint.text, "bell recruitment instruction")
	await click_at(pad_at(slot))
	check(app.model.state.battle.guardians.any(func(g): return g.actor == id and g.pad == slot), id + " by pad " + str(slot))
	await display_frame()

func bell_positions() -> Array:
	var m = app.model
	var radius: int = m.stats("bell").radius
	for a in m.map_data().pads.size():
		var near := []
		var away := []
		for c in m.map_data().pads.size():
			if c == a:
				continue
			if m.pad_position(a).distance_to(m.pad_position(c)) <= radius:
				near.append(c)
			else:
				away.append(c)
		if near.size() >= 2 and not away.is_empty():
			return [a, near[0], near[1], away[0]]
	return []

func learn_bell(id: String) -> void:
	await enter(id, 1, id != "G082")
	var view = app.main_view
	var b: Dictionary = app.model.state.battle
	check("两位" in view.hint.text and "换位" in view.hint.text, id + " explains bell and swap")
	check("粮" in view.skill_states[0].text, id + " prep discloses skill cost")
	var slots := bell_positions()
	check(not slots.is_empty(), id + " legal adjacency")
	if slots.is_empty():return
	await frames(3)
	mark("recruit_input", slots)
	await place_by_input("bell", slots[0])
	await place_by_input("bigmouth", slots[1])
	await place_by_input("healer", slots[3])
	check("差 1" in view.hint.text, id + " short one eligible neighbor")
	mark("short_one", view.hint.text)
	var food: int = b.food
	await click_at(pad_at(slots[3]))
	check(view.guard_info.visible and "换位" in view.guard_info.text, id + " move instruction")
	if id == "G081":await shot(id+"-move")
	await click_at(pad_at(slots[2]))
	await display_frame()
	check("能加速" in view.hint.text and b.food == food, id + " in range after free move")
	check(not app.toast.visible, id + " swap toast does not cover bell status")
	mark("ready", view.hint.text)
	await shot(id+"-ready")
	await click_at(pad_at(slots[2]))
	await click_at(pad_at(slots[1]))
	await display_frame()
	check(b.guardians.any(func(g):return g.pad == slots[1] and g.actor == "healer") and b.food == food, id + " occupied pad swap preserves cost")
	if id == "G083":
		b.form = "bell_calm"
		await display_frame()
		check("加盾" in view.hint.text and not "加速" in view.hint.text, "shield route not described as haste")

func begin() -> void:
	await click(app.main_view.start)
	check(app.model.state.battle.phase == "battle", "start through main button")
	if app.model.wave_queue().any(func(row):return row.get("boss",false)):
		check(not app.toast.visible, "opening banner does not obscure fast boss telegraph")
	app.clear_notice()

func baskets() -> void:
	await enter("G090", 2)
	var view = app.main_view
	var m = app.model
	var b: Dictionary = m.state.battle
	var total := [0,0]
	for s in m.wave_queue():total[s.lane % 2] += 1
	check("上筐" in view.phase_goal.text and "下筐" in view.phase_goal.text, "G090 without custom dual metadata shows both healths")
	check(("%d只" % total[0]) in view.hint.text and ("%d只" % total[1]) in view.hint.text, "basket count from real wave lanes")
	check("1、3" in view.hint.text and "2、4" in view.hint.text, "lane numbers grouped by destination")
	await shot("G090-before")
	await frames(3)
	mark("recruit_input","healer")
	var note: String = view.hint.text
	await place_by_input("healer", 0)
	check(view.hint.text == note, "healer does not count as firepower")
	await place_by_input("longneck", 1)
	check(view.hint.text != note, "in-range attack changes forecast")
	mark("defense",view.hint.text)
	await shot("G090-defense")
	await begin()
	for i in 1700:
		if b.phase != "battle" or b.goal.hp != [6,6]:break
		m.tick()
	await display_frame()
	check(b.goal.hp != [6,6] and str(b.goal.hp.min()) + "/6" in view.phase_goal.text, "real leak reflected in correct health")
	mark("first_damage", [b.goal.hp.duplicate(),view.phase_goal.text])
	await shot("G090-hit")

func control_route() -> void:
	await enter("G100", 3)
	await click(app.main_view.find_child("BattleInfo", true, false))
	check(app.modal_open, "G100 original briefing before control route")
	await key(KEY_ESCAPE)
	var m = app.model
	var b: Dictionary = m.state.battle
	var v = app.main_view
	check(m.equip_tools(["whistle_focus","radish_decoy"]), "G100 control loadout available")
	await display_frame()
	await place_by_input("bigmouth",1)
	await place_by_input("longneck",2)
	await place_by_input("longneck",3)
	check(b.food == m.ACTIVE_SKILL_FOOD_COST, "G100 briefing lineup leaves one cast")
	await begin()
	var enemy := {}
	for i in 1000:
		if b.phase != "battle":break
		m.tick()
		enemy = UI.lived_boss(b)
		if not enemy.is_empty() and enemy.boss.warning_until > b.tick:break
	await display_frame()
	check(not enemy.is_empty() and "W 瞄准" in v.hint.text and "左键打断" in v.hint.text, "control guidance requires usable equipped slot")
	if enemy.is_empty():return
	mark("control_warning", v.hint.text)
	await shot("G100-control")
	mark("control_input", "radish_decoy")
	await click(v.tool_buttons[1])
	await click_at(v.board.global_position + m.enemy_position(enemy))
	m.tick()
	await display_frame()
	check(b.report.mechanics.any(func(x):return x.kind == "boss_interrupt") and b.food == 0, "G100 actual interruption, no automatic cast")
	check("左键打断" not in v.hint.text, "no stale control suggestion")
	mark("interrupt", [UI.boss_status(b,enemy),b.food])

func boss(id: String, wave: int) -> void:
	await enter(id, wave)
	var view = app.main_view
	var m = app.model
	var b: Dictionary = m.state.battle
	await click(view.find_child("BattleInfo", true, false))
	check(app.modal_open, id + " actual briefing open")
	await shot(id+"-brief")
	await key(KEY_ESCAPE)
	check(not app.modal_open, id + " briefing closed")
	await place_by_input("bigmouth",0)
	if id == "G266":await place_by_input("mushroom",1)
	await begin()
	var enemy := {}
	for i in 1000:
		if b.phase != "battle": break
		m.tick()
		enemy = UI.lived_boss(b)
		if not enemy.is_empty() and enemy.boss.warning_until > b.tick:break
	await display_frame()
	check(not enemy.is_empty() and "瞄准首领" in view.hint.text and "左键" in view.hint.text, id + " telegraph names target")
	if enemy.is_empty():return
	mark("warning", [view.hint.text, UI.boss_status(b, enemy), enemy.id, enemy.hp])
	await shot(id+"-warning")
	var motion := InputEventMouseMotion.new()
	motion.position = view.board.global_position + m.enemy_position(enemy)
	root.push_input(motion, true)
	# Exercise Q to arm and pass a known coordinate through real board input.
	var health: int = enemy.hp
	var food: int = b.food
	mark("focus_input", "Q" if id == "G100" else "directed")
	if id == "G100":
		await key(KEY_Q)
		await display_frame()
		mark("q_armed", [b.focus_id,enemy.hp,b.focus_until,view.hint.text,view.skill_names[0].text])
		check(app.aim_tool=="whistle_focus" and b.food==food, id + " Q aims only")
		await click_at(motion.position)
		await display_frame()
		mark("q_damage", [b.focus_id,enemy.hp,b.focus_until,view.hint.text,view.skill_names[0].text])
		check(b.focus_id>=0 and b.food==food-m.ACTIVE_SKILL_FOOD_COST, id + " field click fires one shot")
	if b.focus_id != enemy.id:
		check(not "正在集火" in view.hint.text, id + " other targets do not claim boss focus")
		var target: Dictionary = m.quick_tool_target("whistle_focus", m.enemy_position(enemy))
		check(target.get("id") == enemy.id, id + " boss coordinate resolves to boss")
		app.begin_aim("whistle_focus")
		await click_at(motion.position)
		await display_frame()
	mark("boss_damage", [b.focus_id,enemy.hp,b.focus_until,view.hint.text])
	check(b.focus_id == enemy.id and enemy.hp < health, id + " directed shot hits named boss")
	check("正在集火" in view.hint.text and "集火" in view.skill_names[0].text, id + " focus time visible")
	await shot(id+"-focus")
	await key(KEY_SPACE)
	check(app.paused and "正在集火" in view.hint.text, id + " paused duration retained")
	await key(KEY_SPACE)
	for i in 200:
		if b.phase != "battle" or b.tick >= b.focus_until:break
		m.tick()
	await display_frame()
	check(not "正在集火" in view.hint.text and not "秒" in view.skill_names[0].text, id + " focus expires")
	mark("focus_end",view.hint.text)
	if id == "G266":
		check(b.phase == "battle" and not UI.lived_boss(b).is_empty() and b.commands_left > 0, "second whistle available after waiting")
		app.begin_aim("whistle_focus")
		await click_at(view.board.global_position + m.enemy_position(enemy))
		await display_frame()
		check(b.focus_id == enemy.id and b.focus_until > b.tick, "G266 second whistle after previous focus")
		mark("second_focus", [b.focus_id,b.focus_until])

func escort() -> void:
	await enter("G225")
	var m = app.model
	var b: Dictionary = m.state.battle
	var hud = app.main_view.objective_hud
	check(hud.visible and "耐久" in hud.badge and hud.current == b.goal.cart.hp, "G225 shows durability from preparation")
	await shot("G225-prep")
	mark("recruit_input","bigmouth")
	await place_by_input("bigmouth",0)
	await begin()
	var health: int = b.goal.cart.hp
	var warning := false
	var damage := false
	for i in 1800:
		if b.phase != "battle":break
		m.tick()
		if not warning and UI.escort_ambushes(m,b).get("urgent",false):
			await display_frame()
			warning = true
			mark("ambush",hud.warning)
			await shot("G225-warning")
		if not damage and b.goal.cart.hp < health:
			await display_frame()
			mark("first_damage",hud.badge)
			damage = true
			check(hud.current == b.goal.cart.hp and str(hud.current) in hud.badge, "real contact decrements displayed durability")
			await shot("G225-hit")
		if damage and warning:break
	check(damage and warning, "G225 real cart contact and ambush notice")

func round_trip() -> void:
	await enter("G082")
	var view = app.main_view
	var m = app.model
	await place_by_input("bigmouth",0)
	var before: Dictionary = m.state.battle.duplicate(true)
	var wallet: int = m.state.profile.coins
	await click(view.get_node("ArcadeMenuButton"))
	check(app.arcade_hub_open, "open arcade through nav")
	await key(KEY_ESCAPE)
	check(not app.arcade_hub_open and view.visible, "escape arcade to prep")
	for surface in [["GardenModeButton","garden"],["PetModeButton","pet"],["TypingModeButton","typing"]]:
		await click(view.get_node(surface[0]))
		check(m.state.mode == surface[1], "open via " + surface[0])
		app.switch_mode("main")
		await frames(6)
		check(view.visible and before == m.state.battle and m.state.profile.coins == wallet, "return intact from " + surface[1])
	mark("return",view.hint.text)

func full_baskets() -> void:
	# Every authored dual wave, including optional northern/southern names.
	var m = app.model
	var stages := 0
	var waves := 0
	for id in m.campaign.ids():
		if m.campaign.level(id).goal != "dual":continue
		stages += 1
		check(m.start_campaign_preview(id), id + " dual stage ready")
		var b: Dictionary = m.state.battle
		for i in b.balance_level.waves.size():
			b.wave = i
			waves += 1
			var names: Array = b.get("mechanics",{}).get("dual",{}).get("names",["上筐","下筐"])
			var text := UI.basket_forecast(m,b,m.wave_queue())
			var head := UI.progress_text(m,b)
			check(names[0] in text and names[1] in text and names[0] in head and names[1] in head, id + " basket names wave " + str(i+1))
			var note: Label = app.main_view.hint
			var face: Font = note.get_theme_font("font")
			var size_px: int = note.get_theme_font_size("font_size")
			var fits := true
			for line in text.split("\n"):
				if face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > 250:fits = false
			check(text.count("\n") == 1 and fits, id + " compact forecast wave " + str(i+1))
	check(stages > 0, "dual stages found")
	mark("dual_catalog",[stages,waves])

func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args() or not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/s5_s7_stage3_player_journey_"):
		quit(2)
		return
	output = OS.get_cmdline_user_args()[0]
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://stage3_journey"
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.set_main_window_scale(.75)
	app.set_process(false)
	await frames(4)
	for level in ["G081","G082","G083"]:
		await learn_bell(level)
	await baskets()
	await control_route()
	await boss("G100",3)
	await boss("G266",4)
	await escort()
	await round_trip()
	if DisplayServer.get_name() == "headless":full_baskets()
	var report := FileAccess.open(output, FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":checks.size(),"checks":checks,"failures":failures,"trace":trace, "size":str(root.size)}, "\t"))
	report.close()
	print("Stage3 checks: ",checks.size()," failures: ",failures)
	app.audio.stop_all()
	app.queue_free()
	await frames(4)
	quit(0 if failures.is_empty() else 1)
