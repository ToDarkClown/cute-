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
	m.state.profile.campaign_recruits = m.s5.companions.duplicate()
	if not m.campaign.progression.facilities_after in m.state.profile.cleared:
		m.state.profile.cleared.append(m.campaign.progression.facilities_after)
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

func _collect_label_text(node: Node) -> String:
	var parts := PackedStringArray()
	if node is Label:
		parts.append(node.text)
	for child in node.get_children():
		var sub := _collect_label_text(child)
		if not sub.is_empty():
			parts.append(sub)
	return "\n".join(parts)

func check_route_summary(report: String = "") -> void:
	var app := preload("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	setup(app.model)
	app.main_view.rebuild()
	var icon: Panel = app.main_view.route_upgrade_icon
	var hover_card: PanelContainer = app.main_view.route_upgrade_hover
	var picture := icon.get_child(0) as TextureRect
	check(picture.texture != null and icon.modulate.a < 1.0, "map shows a translucent talent icon")
	check(hover_card != null and not hover_card.visible, "instant hover card starts hidden")
	check(icon.position == Vector2(12, 10) and not icon.get_global_rect().intersects(app.main_view.throw_preview.get_global_rect()), "talent icon stays at top left clear of throw preview")
	check("尚未选择" in icon.tooltip_text, "new battle explains empty selection")

	offer_fixture(app.model, ["route_ranged", "bigmouth_counter", "field_rations"])
	app.commit()
	check("尚未选择" in icon.tooltip_text, "unclaimed candidates do not appear in the summary")
	app.model.state.battle.wave = 1
	app.s4_menu.select_reward("route_ranged", "qa_route")
	var battle: Dictionary = app.model.state.battle
	battle.wave = 3
	battle.reward_queue = [{"source":"qa_ordinary", "kind":"ordinary", "candidates":["bite", "thick_hide", "repair"]}]
	app.model.next_reward()
	app.s4_menu.select_reward("bite", "qa_ordinary")
	check("远程火力" in icon.tooltip_text and "+3" in icon.tooltip_text, "route summary updates after the normal reward action")
	check("锋利小牙" in icon.tooltip_text and "+15%" in icon.tooltip_text, "route and ordinary rewards are both listed")
	check(battle.get("reward_history", []).size() == 2 and battle.reward_history[0].wave == 1 and battle.reward_history[1].wave == 3, "per-wave reward history records each wave choice")
	await process_frame
	var motion := InputEventMouseMotion.new()
	motion.position = icon.get_global_transform_with_canvas() * (icon.size * 0.5)
	root.push_input(motion, true)
	check(root.gui_get_hovered_control() == icon and is_equal_approx(icon.modulate.a, 1.0), "mouse motion reaches and highlights the talent icon")
	var hover_text := _collect_label_text(hover_card)
	check(hover_card.visible and "远程火力" in hover_text and "锋利小牙" in hover_text, "hover immediately opens instant preview card with selected effects")
	check(hover_card.size.y < 260.0, "instant hover card hugs content without vertical stretch")
	if DisplayServer.get_name() != "headless" and not report.is_empty():
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(report.get_base_dir() + "/s5_route_hover.png")
	motion.position = icon.get_global_transform_with_canvas() * Vector2(10, 60)
	root.push_input(motion, true)
	check(root.gui_get_hovered_control() != icon and is_equal_approx(icon.modulate.a, 0.72) and not hover_card.visible, "leaving the icon restores translucency and hides instant preview")

	# Clicking the top-left sprout icon opens the structured per-wave route upgrades modal.
	var click_at: Vector2 = icon.get_global_transform_with_canvas() * (icon.size * 0.5)
	motion.position = click_at
	root.push_input(motion, true)
	for pressed in [true, false]:
		var press := InputEventMouseButton.new()
		press.position = click_at
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = pressed
		root.push_input(press, true)
	for _i in 6: await process_frame
	var modal_body: Control = app.modal.find_child("RouteUpgradeModal", true, false)
	var core_card: Control = app.modal.find_child("CoreRouteCard", true, false)
	var ord_card: Control = app.modal.find_child("OrdinaryRewardsCard", true, false)
	var timeline_card: Control = app.modal.find_child("WaveTimelineCard", true, false)
	check(app.modal_open and modal_body != null and not hover_card.visible, "clicking sprout icon opens route upgrade modal and hides hover card")
	check(core_card != null and ord_card != null and timeline_card != null, "modal separates core route upgrade, ordinary rewards, and wave timeline")
	if core_card != null and ord_card != null and timeline_card != null:
		check("远程火力" in _collect_label_text(core_card) and not "锋利小牙" in _collect_label_text(core_card), "core block keeps primary route upgrade separate from ordinary rewards")
		check("锋利小牙" in _collect_label_text(ord_card) and "第 3 波" in _collect_label_text(ord_card) and "+15%" in _collect_label_text(ord_card), "ordinary rewards block lists wave reward and true effect separately")
		check(timeline_card.find_child("WaveBlock_1", true, false) != null and timeline_card.find_child("WaveBlock_3", true, false) != null, "timeline builds distinct per-wave blocks")
		check("远程火力" in _collect_label_text(timeline_card.find_child("WaveBlock_1", true, false)), "wave 1 block shows wave 1 route upgrade")
		check("锋利小牙" in _collect_label_text(timeline_card.find_child("WaveBlock_3", true, false)) and "+15%" in _collect_label_text(timeline_card.find_child("WaveBlock_3", true, false)), "wave 3 block shows wave 3 reward and true effect")
	if DisplayServer.get_name() != "headless" and not report.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(report.get_base_dir() + "/s5_route_modal.png")
	app.close_modal()
	await process_frame
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	app.s4_menu.route_upgrades()
	for _i in 6: await process_frame
	if DisplayServer.get_name() != "headless" and not report.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(report.get_base_dir() + "/s5_route_modal_large.png")
	app.close_modal()
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	await process_frame

	while app.save_thread != null or not app.pending_save.is_empty():
		await process_frame
		app.poll_save()
	var restored: Variant = app.store.load_state()
	check(restored != null and restored.battle.form == "route_ranged" and restored.battle.upgrades == ["bite"] and restored.battle.get("reward_history", []).size() == 2, "reward selections and wave history are present in the saved battle: " + app.store.error)
	if restored != null:
		app.model.state = restored
		app.main_view.rebuild()
		icon = app.main_view.route_upgrade_icon
		check("远程火力" in icon.tooltip_text and "锋利小牙" in icon.tooltip_text, "rebuild from saved battle restores all summary entries")
	setup(app.model)
	app.main_view.refresh()
	check("尚未选择" in icon.tooltip_text and not "远程火力" in icon.tooltip_text, "another battle clears the previous summary")
	offer_fixture(app.model, ["field_rations"])
	app.s4_menu.select_reward("field_rations", "qa_route")
	check("田间口粮 · 已获得 2 粮" in icon.tooltip_text, "selected route rations are described as already received")
	app.model.state.settings.large_text = true
	check(app.model.start_campaign_preview("S7M02", false, false, "C"), "open an escort map with large text")
	app.main_view.rebuild()
	icon = app.main_view.route_upgrade_icon
	var escort: Control = app.main_view.objective_hud
	check(escort != null and not escort.get_global_rect().intersects(icon.get_global_rect()) and not escort.get_global_rect().intersects(app.main_view.throw_preview.get_global_rect()), "escort HUD, talent icon and throw preview have separate space")
	app.audio.stop_all()
	app.queue_free()
	await process_frame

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

func check_starter_cards() -> void:
	var m := Model.new()
	check(m.start_mission(false, "G001"),"fresh starter mission")
	var b: Dictionary = m.state.battle
	check(not m.facilities_open() and not m.tool_open("whistle_focus") and not m.tool_open("radish_aid"), "starter systems really locked")
	check(m.place("bigmouth",0),"starter deployment")
	var locked := ["route_whistle","route_aid","route_bomb","route_facility"]
	for actors in [b.guardians, []]:
		for seed in range(1,401):
			var ids := Cards.candidates(m,actors,[seed])
			check(ids.size()==3 and ids[0]!=ids[1] and ids[1]!=ids[2] and ids[0]!=ids[2] and not ids.any(func(id):return id in locked),"only usable distinct starter cards")
	var snapshot: Dictionary = b.campaign_systems.duplicate(true)
	b.campaign_systems.locked_tools = ["radish_aid"]
	b.campaign_systems.facilities = true
	var seen := {}
	for seed in range(1,401):
		for card in Cards.candidates(m,b.guardians,[seed]):
			seen[card]=true
	check(seen.has("route_facility") and seen.has("route_whistle") and not seen.has("route_aid"),"partial unlock honours existing expedition and skill gates")
	b.campaign_systems = snapshot
	check(m.start_wave(),"start first wave for reward")
	m.finish_wave()
	var original: Array = b.candidates.duplicate()
	var store:=Store.new()
	store.folder = "user://starter_cards_test"
	check(store.save(m.state),"pending starter save "+store.error)
	var saved=store.load_state()
	check(saved!=null and saved.battle.candidates==original and saved.battle.reward_rng==b.reward_rng,"pending starter candidates survive reload")
	check(m.start_mission(false,"G001","",false,true) and m.place("bigmouth",0) and m.start_wave(),"same seed restart")
	m.finish_wave()
	b=m.state.battle
	check(b.candidates==original,"restart keeps deterministic offer")
	var legacy := ["bigmouth_counter","route_whistle","route_facility"]
	b.candidates=legacy.duplicate()
	b.reward_queue.front().candidates=legacy.duplicate()
	b.reward_queue.front().rarities=legacy.map(func(id):return Cards.rarity(id))
	check(store.save(m.state),"pre-fix pending draft remains saveable "+store.error)
	saved=store.load_state()
	check(saved!=null and saved.battle.candidates==legacy and saved.battle.reward_queue.front().candidates==legacy,"old locked offers not redrawn or removed on load")

func run() -> void:
	check_starter_cards()
	var report := OS.get_cmdline_user_args()[0]
	var m := Model.new()
	setup(m)
	check_draws(m)
	check_settlement(m)
	await check_route_summary(report)
	if DisplayServer.get_name() != "headless":
		await check_cards(report)
	var result := JSON.stringify({"assertions":assertions,"failures":failures})
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(result)
	output.close()
	print(result)
	quit(0 if failures.is_empty() else 1)
