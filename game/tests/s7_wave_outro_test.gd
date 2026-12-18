extends SceneTree
# Real App + model + UI buttons. Dummy's Window is always minimized: override
# only the physical window visibility predicate; still exercise all other gates.
class Harness extends "res://scripts/garden_guard/app.gd":
	func can_present_battle_result() -> bool:
		return super.can_present_battle_result() if DisplayServer.get_name() != "headless" else (not small_mode() and not minimized_to_tray and not modal_open and main_view.is_visible_in_tree())
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var checks := 0
var failures: Array[String] = []
var records: Array = []
var args: PackedStringArray

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)
		print("FAIL ", why)

func setup(index: int, wave: int) -> Dictionary:
	app.clear_wave_outro()
	app.clear_battle_result(false)
	app.close_modal()
	# G001–G002 no longer offer route cards and have only two waves.
	# G004 preserves independent coverage for normal, upgrade, and final endings.
	for id in ["G001","G002","G003"]:
		if id not in app.model.state.profile.cleared: app.model.state.profile.cleared.append(id)
		app.model.unlock_clear(id)
	app.new_mission(false, "G004")
	app.clear_notice()
	app.model.state.settings.main_speed_index = index
	app.apply_mode()
	app.model.state.settings.tutorial = false
	var b: Dictionary = app.model.state.battle
	b.wave = wave
	b.shield = 0
	expect(app.model.place("bigmouth", 0), "real recruitment")
	app.main_view.start.pressed.emit()
	expect(b.phase == "battle", "real Start Defense action")
	return b

func ending(wave: int, index: int, final: bool, rolled_back := false) -> void:
	var b := setup(index, wave)
	var m = app.model
	# Model still spawns the enemy, applies leak damage, checks the goal, performs
	# durable settlement/rolls the actual reward. Skip only earlier spawn intervals.
	b.spawn_cursor = m.wave_queue().size()
	m.combat.spawn({"enemy":m.wave_queue()[0].enemy,"lane":0,"distance":m.path_length(0)})
	app.main_view.sync_actors()
	var who: int = b.enemies[-1].id
	var old_actor = app.main_view.nodes[who]
	var hp_before: int = b.hp
	var coins_before: int = m.state.profile.coins
	var wave_number := wave + 1
	app.combat_step()
	var balance: int = m.state.profile.coins
	expect(b.wave == wave_number and b.hp < hp_before and b.enemies.is_empty(), "one real final leak and transition")
	expect(app.wave_outro_active() and not app.modal_open and app.battle_result_effect == null, "no same-tick reward or victory sheet")
	expect(not app.main_view.nodes.has(who) and is_instance_valid(old_actor) and not old_actor.is_queued_for_deletion(), "visual enemy survives model removal to land at actual endpoint")
	app.show_reward()
	app.start_or_resume()
	expect(not app.modal_open and b.phase != "battle", "start/reward shortcut cannot bypass tail")
	for step in 3: app.advance_wave_outro(0.10)
	expect(not app.modal_open and app.battle_result_effect == null and app.wave_outro_chip == null, "300 ms of field presentation")
	if rolled_back:
		var old_id: String = b.id
		m.state.battle = b.duplicate(true)
		expect(old_id == m.state.battle.id and not is_same(b,m.state.battle), "wave retry can reuse an id")
		app.advance_wave_outro(.10)
		expect(not app.modal_open and not app.wave_outro_active() and app.wave_outro_chip == null, "stale cue discarded on replaced snapshot")
		return
	app.advance_wave_outro(.10)
	if final:
		expect(b.phase == "victory" and app.battle_result_effect != null and not app.modal_open and app.wave_outro_chip == null, "ending plays instead of duplicate wave banner")
		if is_instance_valid(app.battle_result_effect):
			app.battle_result_effect.complete(true)
		expect(app.modal_open and m.state.profile.coins == balance and b.id in m.state.profile.settled and balance >= coins_before, "only now show summary; no duplicate award")
	else:
		expect(is_instance_valid(app.wave_outro_chip) and app.wave_outro_chip.visible and not app.modal_open, "wave success banner visible before decision")
		if is_instance_valid(app.wave_outro_chip):
			expect(str(wave_number) in app.wave_outro_chip.text, "correct wave number")
		app.arcade_hub_open = true
		var age: float = app.wave_outro_age
		for step in 20: app.advance_wave_outro(.10)
		expect(app.wave_outro_age == age and not app.modal_open, "hidden field pauses sequence")
		app.arcade_hub_open = false
		for step in 8: app.advance_wave_outro(.10)
		expect(not app.modal_open and app.wave_outro_active(), "1.2s no reward sheet yet")
		app.advance_wave_outro(.10)
		expect(not app.wave_outro_active() and app.wave_outro_chip == null, "handoff retired once")
		if wave == 0:
			expect(b.phase == "reward" and app.modal_open and app.reward_buttons.size() > 0, "original route choice revealed after success")
		else:
			expect(b.phase == "prep" and not app.modal_open, "normal wave returns control without an extra sheet")
		expect(m.state.profile.coins == coins_before,"no payout for wave feedback")
	records.append({"completed_wave":wave_number,"phase":b.phase,"speed":app.speed,"final":final})

# Let Godot advance real frames for one complete handoff. The visual regression
# can additionally run with --visible to record the same field and modal.
func live_handoff() -> void:
	var b := setup(3,0)
	b.spawn_cursor = app.model.wave_queue().size()
	app.model.combat.spawn({"enemy":app.model.wave_queue()[0].enemy,"lane":0,"distance":app.model.path_length(0)})
	app.main_view.sync_actors()
	var tail = app.main_view.nodes[b.enemies[-1].id]
	var t := Time.get_ticks_msec()
	app.combat_step()
	var banner_ms := -1
	var sheet_ms := -1
	var photo := DisplayServer.get_name() != "headless"
	app.set_process(true)
	while Time.get_ticks_msec()-t < 6000:
		await process_frame
		if app.modal_open:
			sheet_ms = Time.get_ticks_msec()-t
			break
		if is_instance_valid(app.wave_outro_chip) and banner_ms < 0:
			banner_ms = Time.get_ticks_msec()-t
			expect(not is_instance_valid(tail) or tail.is_queued_for_deletion(), "last on-screen enemy finished before success banner")
			if photo:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(args[0].get_base_dir().path_join("wave-held-before-route.png"))
	app.set_process(false)
	expect(banner_ms >= 0 and sheet_ms > banner_ms and not app.reward_buttons.is_empty(), "visible success and then actual route card in independent engine frames")
	if photo and sheet_ms >= 0:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].get_base_dir().path_join("wave-route-after-feedback.png"))
	records.append({"live_3x_banner_ms":banner_ms,"live_3x_sheet_ms":sheet_ms})
	app.close_modal()

func run() -> void:
	args = OS.get_cmdline_user_args()
	if "--test-user" not in args: quit(2); return
	app = Harness.new()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	for i in 12: await process_frame
	app.set_process(false)
	app.model.state.settings.tutorial = false
	expect(app.store.folder == "user://test_garden_guard_s5" and not app.store.blocked,"isolated archive")
	for index in [0,3]:
		for wave in [0,1,2]:
			ending(wave,index,wave==2)
	ending(0,0,false,true)
	if failures.is_empty(): await live_handoff()
	app.audio.stop_all()
	app.queue_free()
	for i in 3: await process_frame
	var out := FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":checks,"failures":failures,"trace":records}))
	out.close()
	print("WAVE OUTRO ", checks, " checks ", failures)
	quit(0 if failures.is_empty() else 1)
