extends SceneTree
## Tests the normal game scene using isolated --test-user. Uses real controls;
## combat advances through regular ticks without waiting through every animation.
const Scene = preload("res://scenes/garden_guard/app.tscn")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const Rules = preload("res://scripts/garden_guard/s5_onboarding.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var results: Array[String] = []
var failures: Array[String] = []
var stages := {}
var throwers_seen := {}
var throwing_seen := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	results.append(label)
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func frames(n := 4) -> void:
	for i in n: await process_frame

func click_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
	await frames()

func click(element: Control) -> void:
	if element == null:
		check(false,"click target missing")
		return
	await click_at(element.get_global_transform_with_canvas() * (element.size * 0.5))

func card(id: String) -> Control:
	for guard in app.main_view.guard_buttons:
		if guard.actor_id == id: return guard
	return null

func open_route(b: Dictionary) -> void:
	app.show_reward()
	await create_timer(0.22).timeout
	if b.phase == "reward" and not app.reward_buttons.is_empty(): await click(app.reward_buttons[0])
	check(b.phase == "prep" and not b.form.is_empty(),"G003 route card returns to preparation")

func simulate(through_second := false) -> void:
	var b: Dictionary = app.model.state.battle
	for tick in 2400:
		if b.phase != "battle" or app.paused or (through_second and b.spawn_cursor >= 2): break
		app.combat_step()
		for enemy in b.enemies:
			if enemy.actor == "shell_thrower":
				throwers_seen.get_or_add(b.level,{})[enemy.id] = int(enemy.get("throw_damage",0))
				if enemy.get("throw_at",-1) >= 0 or enemy.get("throw_at",-1) == -2:
					throwing_seen.get_or_add(b.level,{})[enemy.id] = true
	if b.phase != "battle":
		for i in 15: app.advance_wave_outro(.1)

func legacy_and_prices() -> void:
	var m := Model.new()
	var store := Store.new()
	store.folder = "user://s7_intro_legacy"
	var history := [4,3,3,4]
	for idx in range(1,5):
		var id := "G%03d" % idx
		var old: Dictionary = m.campaign.base_level(id,history[idx-1])
		check(old.get("waves",[]).size() == 3 and not old.has("intro_course"),id+" preserved old content")
		var new: Dictionary = m.campaign.level(id)
		check(m.Campaign.validate(new).is_empty(), id+" catalog validation")
		check(new.waves.size() == (2 if idx <= 3 else 3),id+" new wave count")
		var ranged := []
		for wave in new.waves:
			ranged.append_array(wave.spawns.filter(func(spawn): return spawn.enemy == "shell_thrower"))
		check(ranged.size() == int(idx > 1), id+" intentional opening ranged dosage")
		if idx > 1:
			check(ranged.size() == 1 and ranged[0].get("throw_damage") == (5 if idx == 4 else 3), id+" low-pressure damage")
			check(new.waves.any(func(w): return w.spawns.any(func(e):return e.enemy != "slime")),id+" variety")
		m.campaign.cached_levels[id] = old
		m.state.profile.cleared.assign(m.campaign.predecessors(id))
		m.install_campaign_recruits(m.state.profile)
		check(m.start_mission(false,id),id+" old battle initializes")
		var b: Dictionary = m.state.battle
		for guardian in b.balance_snapshot.guardians:
			if guardian.id == "mushroom": guardian.cost = 5
		b.balance_snapshot.erase("mushroom_cost_revision")
		check(m.place("bigmouth",0) and m.start_wave(),id+" old combat starts")
		for i in 12: m.tick()
		check(store.save(m.state),id+" legacy save "+store.error)
		var restored: Variant = store.load_state()
		check(restored is Dictionary and not restored.is_empty(),id+" old snapshot loads "+store.error)
		if restored is Dictionary and not restored.is_empty():
			check(restored.battle.tick == b.tick and restored.battle.balance_level.waves.size() == 3,id+" old tick and wave count")
		m.campaign.cached_levels.erase(id)
	m.state.profile.cleared.assign(m.campaign.predecessors("G033"))
	m.install_campaign_recruits(m.state.profile)
	check(m.start_mission(false,"G033"),"new battle after unlock")
	check(m.stats("mushroom").cost == 6,"six grain actual quote")
	var food: int = m.state.battle.food
	check(m.place("mushroom",0) and m.state.battle.food == food-6,"paid six grain")
	check(store.save(m.state) and store.load_state() is Dictionary,"new paid snapshot reloads "+store.error)

func complete_stage(b: Dictionary) -> void:
	check(b.phase == "victory" and b.id in app.model.state.profile.settled,b.level+" naturally won and credited")
	var ranged: Dictionary = throwers_seen.get(b.level,{})
	check(ranged.size() == int(b.level != "G001") and ranged.values().all(func(value):return value==3),b.level+" actual low-damage ranged spawn")
	stages[b.level] = {"hp":b.hp,"waves":b.wave,"kills":b.kills,"leaks":b.leaks,"food":b.food,"commands":b.report.commands.size(),"ranged_spawns":ranged.size(),"ranged_windups":throwing_seen.get(b.level,{}).size()}
	app.clear_battle_result(false)
	app.close_modal()
	app.clear_notice()

func mark_next() -> void:
	app.clear_notice()
	app.field_guide.update_guide(.016)
	await frames()

func play() -> void:
	var m: RefCounted = app.model
	var view: Control = app.main_view
	var b: Dictionary = m.state.battle
	check(app.store.folder == "user://test_garden_guard_s5" and app.guide_enabled("main") and not app.store.blocked,"normal new player entry")
	check(b.level == "G001" and b.tools == ["",""] and not m.facilities_open(),"G001 begins with empty skills and no facilities")
	await mark_next()
	check(app.field_guide.current in ["harvest","M01"],"opening next action visible")
	if m.mature(0): await click(view.plot_buttons[0])
	await mark_next()
	check(app.field_guide.current == "M01","after harvest explicit recruit")
	await click(card("bigmouth"))
	await mark_next()
	var place_hint: Dictionary = Rules.recommend(m,"bigmouth",Rules.lanes(m))
	check(place_hint.pad >= 0 and app.field_guide.current == "M02","after recruit explicit pad")
	await click_at(view.board.get_global_transform_with_canvas()*m.pad_position(place_hint.pad))
	await mark_next()
	check(app.field_guide.current == "M03","after placement explicit start")
	await click(view.start)
	check(b.phase == "battle","real Start Guarding input")
	await simulate()
	check(b.phase == "prep" and b.wave == 1 and b.reward_queue.is_empty() and not app.modal_open,"G001 W1 no route popup")
	await click(view.start)
	await simulate()
	await complete_stage(b)
	if b.phase != "victory": return
	app.new_mission(false,"G002")
	await mark_next()
	b = m.state.battle
	check(b.level == "G002" and not m.can_recruit("longneck") and not m.facilities_open(),"G002 locks held")
	for i in 2:
		var target: Dictionary = Rules.recommend(m,"bigmouth",Rules.lanes(m))
		if target.pad >= 0: m.place("bigmouth",target.pad)
	app.refresh_active_views()
	await click(view.start)
	await simulate()
	check(b.phase == "prep" and b.wave == 1 and b.reward_queue.is_empty(),"G002 W1 no route popup")
	await click(view.start)
	await simulate()
	await complete_stage(b)
	if b.phase != "victory": return

	app.new_mission(false,"G003")
	await mark_next()
	b = m.state.battle
	check(b.level == "G003" and m.facilities_open() and m.battle_crop_open("leafy") and b.tools == ["",""],"G003 facilities and seeds now available, no auto-equip")
	check(not m.can_recruit("longneck"),"longneck only after G003 victory")
	if m.mature(0): await click(view.plot_buttons[0])
	for lane in [0,1]:
		var spot: Dictionary = Rules.recommend(m,"bigmouth",[lane])
		if spot.pad >= 0: m.place("bigmouth",spot.pad)
	app.refresh_active_views()
	await click(view.start)
	check(b.phase == "battle" and not m.can_fill_intro_skill(),"skipping equip may start, no changes in combat")
	await simulate()
	check(b.phase == "reward" and not m.can_fill_intro_skill(),"G003 W1 only now has route choice; modal cannot change tools")
	if b.phase != "reward": return
	await open_route(b)
	check(m.can_fill_intro_skill(),"W2 preparation opens one-time empty-slot recovery")
	check(not m.equip_tools(["",""]) and not m.equip_tools(["radish_aid",""]),"cannot use recovery to clear or equip another skill")
	var selected: Control = view.find_child("ActiveSkillsButton",true,false)
	await click(selected)
	var w: Control = app.modal.find_child("EquipSlot_W",true,false)
	if w == null: return
	await click(w)
	var equip: Button = app.modal.find_child("Equip_whistle_focus",true,false)
	check(equip != null and not equip.disabled,"actual recovery equip button enabled")
	var command_count: int = b.commands_left
	var food: int = b.food
	if equip == null: return
	await click(equip)
	check(b.tools == ["","whistle_focus"] and b.food == food and b.commands_left == command_count,"late equip W spends nothing")
	check(not m.can_fill_intro_skill() and not m.equip_tools(["whistle_focus",""]),"late swap and second mutation refused")
	app.close_modal()
	app.clear_notice()
	check(b.food >= m.ACTIVE_SKILL_FOOD_COST + m.facility_quote(1,"pod_trap"),"both lessons affordable after first harvest")
	if b.food >= m.ACTIVE_SKILL_FOOD_COST + m.facility_quote(1,"pod_trap"):
		await click(view.find_child("BattleFacilities",true,false))
		var plant: Control = app.modal.find_child("PlaceFacility_0_pod_trap",true,false)
		await click(plant)
		check(b.facilities.size() == 1 and app.guide_seen("facility"),"actual facility build")
	app.close_modal()
	app.clear_notice()
	await click(view.start)
	await simulate(true)
	check(b.phase == "battle" and b.wave == 1 and app.field_guide.owns_skill_pause(),"late skill lesson occurs in wave two")
	if b.enemies.is_empty(): return
	await click(view.tool_buttons[1])
	check(app.aim_tool == "whistle_focus","W slot click enters aim")
	var target: Dictionary = m.quick_tool_target("whistle_focus",Vector2.INF)
	var before_cast: int = b.food
	var before_uses: int = b.commands_left
	if target.is_empty(): return
	await click_at(view.board.get_global_transform_with_canvas()*target.point)
	check(not app.paused and b.report.commands.size() == 1 and b.food == before_cast-2 and b.commands_left==before_uses-1,"legal click casts once and resumes")
	await simulate()
	await complete_stage(b)
	if b.phase != "victory": return
	app.new_mission(false,"G004")
	app.clear_notice()
	# G004 rebuilds the sidebar. Wait for Container sort before reading its anchor.
	await frames(10)
	app.field_guide.update_guide(.016)
	await frames()
	var g4_place: String = m.placement_error("longneck",0)
	check(m.state.battle.level == "G004" and m.can_recruit("longneck") and app.field_guide.current == "longneck","G004 introduces earned longneck ["+app.field_guide.current+" / "+g4_place+"]")
	check(m.equip_tools(["whistle_focus","radish_aid"]),"normal next-stage loadout")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" in args or args.size() < 2 or DirAccess.dir_exists_absolute("user://test_garden_guard_s5"):
		quit(2)
		return
	legacy_and_prices()
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)
	app.set_process(false)
	await play()
	check(app.flush_save(),"player save flush in test profile")
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":results.size(),"checks":results,"failures":failures,"stages":stages},"  "))
	file.close()
	app.audio.stop_all()
	app.queue_free()
	await frames()
	print("S7 INTRO ",results.size()," checks, ",failures.size()," failures")
	quit(int(not failures.is_empty()))
