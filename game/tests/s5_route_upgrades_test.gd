extends SceneTree

const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
const Cards = preload("res://scripts/garden_guard/s5_route_upgrades.gd")
var assertions := 0
var failures := []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func setup(m: RefCounted) -> void:
	m.state.profile.unlocked = m.s5.companions.duplicate()
	m.start_mission(false, "G001")
	m.state.battle.food = 40
	m.place("longneck", 0)
	m.place("bigmouth", 1)

func offer_fixture(m: RefCounted, ids: Array) -> void:
	m.state.battle.reward_queue = [{"source":"qa_route","kind":"form","candidates":ids}]
	m.next_reward()

func check_draws(m: RefCounted) -> void:
	var b: Dictionary = m.state.battle
	var seen := {}
	var survivors := [{"actor":"longneck","hp":1,"pad":0},{"actor":"healer","hp":1,"pad":1},{"actor":"deepseek","hp":1,"pad":2}]
	for seed in range(1, 401):
		var rng := [seed]
		var ids := Cards.candidates(m, survivors, rng)
		check(ids == Cards.candidates(m, survivors, [seed]), "seeded options")
		check(ids.size() == 3 and ids[0] in ["deepseek_fan","deepseek_pool"] and ids[1] != ids[2], "one deployed actor form and two distinct choices")
		for id in ids:
			seen[id] = true
	check(seen.has("route_heal") and seen.has("route_ranged") and seen.has("route_rainbow"), "tactical options span roles and rarities")
	check(not seen.has("route_bomb"), "unequipped bomb never appears")
	m.state.profile.unlocked.erase("deepseek")
	b.tools = ["radish_decoy","grass_hedge"]
	var fallback := Cards.candidates(m, [survivors[2]], [891])
	check(fallback.has("field_rations") and fallback.size() == 3 and not Cards.FORM_RARITIES.has(fallback[0]), "empty surviving roster with only control skills gets three usable choices")
	var bell := {"id":900,"actor":"bell","hp":1,"pad":0}
	var ally := {"id":901,"actor":"longneck","hp":1,"pad":0}
	for seed in range(1, 21):
		check(Cards.candidates(m, [bell,ally], [seed])[0] == "bell_calm", "one nearby ally can use shields but cannot trigger rhythm")

func check_settlement(m: RefCounted) -> void:
	setup(m)
	var b: Dictionary = m.state.battle
	check(m.start_wave(), "production wave entry")
	b.guardians[1].hp = 0
	m.finish_wave()
	check(b.phase == "reward" and b.guardians[1].hp == 0 and not b.candidates.any(func(id): return Cards.FORM_RARITIES.has(id)), "wave-end healing does not make fallen or benched guards eligible")
	var store := Store.new()
	store.folder = "user://route_upgrade_test"
	var pending: Array = b.candidates.duplicate()
	check(store.save(m.state), "pending offer saves " + store.error)
	var restored = store.load_state()
	check(restored != null and restored.battle.candidates == pending, "pending offer restores without a reroll")

	for id in Cards.CARDS.keys() + ["field_rations"]:
		setup(m)
		b = m.state.battle
		var ranged: Dictionary = m.stats("longneck")
		var melee: Dictionary = m.stats("bigmouth")
		var interval: int = m.effective_interval(b.guardians[0])
		var heal: int = m.stats("healer").heal
		var whistle: int = m.whistle_damage()
		var bomb: int = m.bomb_damage()
		var aid: int = m.aid_heal()
		b.guardians[0].hp -= 10
		offer_fixture(m, [id,"bigmouth_counter","deepseek_fan"])
		check(m.choose_upgrade(id, "qa_route") and not m.choose_upgrade(id, "qa_route"), "single claim " + id)
		check(b.form == id and b.upgrades.is_empty(), "one route slot " + id)
		check(m.stats("longneck").damage == ranged.damage + (3 if id in ["route_ranged","route_attack","route_rainbow"] else 0), "ranged damage " + id)
		check(m.stats("bigmouth").damage == melee.damage + (3 if id in ["route_attack","route_rainbow"] else 0), "melee damage " + id)
		check(m.stats("healer").damage == 0 and m.stats("healer").heal == heal + (4 if id == "route_heal" else 0), "healer role " + id)
		check(m.effective_interval(b.guardians[0]) == roundi(interval / 1.15) if id in ["route_speed","route_rainbow"] else m.effective_interval(b.guardians[0]) == interval, "attack interval " + id)
		check(m.whistle_damage() == whistle + (8 if id == "route_whistle" else 0) and m.bomb_damage() == bomb + (10 if id == "route_bomb" else 0) and m.aid_heal() == aid + (10 if id == "route_aid" else 0), "skill values " + id)
		check(b.guardians[0].hp == ranged.hp - 10 + (8 if id == "route_health" else 0), "health bonus " + id)
		if id == "route_recruit":
			var food: int = b.food
			check(m.place("bigmouth", 2) and b.food == food - melee.cost + 1 and b.guardians[-1].paid == melee.cost - 1 and b.guardians[1].paid == melee.cost, "old and new recruits retain actual costs")
		if id == "route_facility":
			var food: int = b.food
			check(m.equip_facility(0,"root_trap") and b.food == food - 1 and b.facilities[0].paid == 1, "facility charges discounted price")
			check(m.equip_facility(0,"") and b.food == food, "facility refunds actual price")
		if id == "field_rations":
			check(b.food == 42 - ranged.cost - melee.cost, "immediate grain credited exactly once")
		check(store.save(m.state), "chosen route saves " + id + " " + store.error)
		restored = store.load_state()
		check(restored != null and restored.battle.form == id, "chosen route restores " + id)

func check_cards(report: String) -> void:
	var app := preload("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://route_ui_test"
	root.add_child(app)
	await process_frame
	setup(app.model)
	for large in [false,true]:
		app.model.state.settings.large_text = large
		for ids in [["route_ranged","route_speed","field_rations"],["bigmouth_counter","route_rainbow","route_facility"]]:
			offer_fixture(app.model, ids)
			app.show_reward()
			for frame in 4:await process_frame
			check(app.reward_buttons.size() == 3, "three buttons rendered")
			for card in app.reward_buttons:
				var margin: MarginContainer = card.get_child(0)
				check(margin.get_combined_minimum_size().y <= card.size.y and margin.get_child(0).get_child(-1).get_global_rect().end.y <= card.get_global_rect().end.y, "card contains wrapped text")
				check(margin.get_child(0).get_child(1).texture != null, "existing reward icon resolves")
			if ids.has("route_rainbow"):
				var rainbow: Button = app.reward_buttons[1]
				var border := rainbow.get_child(1) as ColorRect
				check(border != null and border.mouse_filter == Control.MOUSE_FILTER_IGNORE and border.size == rainbow.size, "rainbow border follows card and passes clicks")
				await RenderingServer.frame_post_draw
				var first := root.get_texture().get_image()
				await create_timer(0.35).timeout
				await RenderingServer.frame_post_draw
				var second := root.get_texture().get_image()
				var logical_edge := Vector2(rainbow.get_global_rect().get_center().x, rainbow.get_global_rect().position.y + 2)
				var edge := Vector2i(root.get_stretch_transform() * logical_edge)
				check(first.get_pixelv(edge) != second.get_pixelv(edge), "rainbow border changes color over time")
			if large:
				await RenderingServer.frame_post_draw
				var suffix := "rainbow" if ids.has("route_rainbow") else "white_green_blue"
				root.get_texture().get_image().save_png(report.get_base_dir() + "/s5_route_" + suffix + ".png")
			app.close_modal()
	app.audio.stop_all()

func run() -> void:
	var report := OS.get_cmdline_user_args()[0]
	var m := Model.new()
	setup(m)
	check_draws(m)
	check_settlement(m)
	if DisplayServer.get_name() != "headless":
		await check_cards(report)
	var result := JSON.stringify({"assertions":assertions,"failures":failures})
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(result)
	output.close()
	print(result)
	quit(0 if failures.is_empty() else 1)
