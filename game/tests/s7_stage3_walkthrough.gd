extends "res://tests/s7_guard_preview_test.gd"
## Explicitly launched, disposable preview only. No input hooks or screen capture.
## All observations are drawn from the game's own state and rendered UI strings.
const UI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
var log_rows := []
var previous := {}
var start_ms := 0
var data := {}
var last_flush := 0

func record(b: Dictionary, kind: String, value: Variant) -> void:
	if previous.has(kind) and previous[kind] == value:
		return
	previous[kind] = value
	log_rows.append({"ms":Time.get_ticks_msec() - start_ms, "wave":b.wave+1, "tick":b.tick,
		"phase":b.phase, "event":kind, "value":value})

func save_trace() -> void:
	var report := FileAccess.open(output,FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify(data, "\t"))
		report.close()
		last_flush = log_rows.size()

func observe() -> void:
	if not is_instance_valid(app) or not app.is_inside_tree():
		return
	var b: Dictionary = app.model.state.battle
	if b.is_empty() or b.level != data.level:
		save_trace()
		process_frame.disconnect(observe)
		return
	var view = app.main_view
	var on_field: bool = view.is_visible_in_tree() and not app.modal_open and not app.small_mode() and not app.minimized_to_tray
	record(b,"field",on_field)
	record(b,"phase",[b.wave+1,b.phase])
	record(b,"speed",app.speed)
	record(b,"pause",app.paused)
	if on_field:
		record(b,"selected",[view.selected,view.selected_guard_id,app.aim_tool])
		if b.phase == "prep" and view.hint.is_visible_in_tree():
			record(b,"prep_hint",view.hint.text)
		var boss := UI.lived_boss(b) if b.phase == "battle" else {}
		var warning: bool = not boss.is_empty() and boss.boss.warning_until >= b.tick
		var ambush: bool = b.goal.kind == "escort" and is_instance_valid(view.objective_hud) and view.objective_hud.urgent
		record(b,"warning",[boss.boss.skill,boss.lane+1] if warning else ["ambush"] if ambush else [])
		if not boss.is_empty() and boss.hp < boss.max_hp:
			record(b,"first_boss_damage",[b.wave + 1, boss.id])
		for g in b.guardians:
			if g.hp < app.model.guardian_stats(g).hp:
				record(b,"hurt_%d" % g.id,[b.wave + 1, g.actor])
		record(b,"formation",b.guardians.map(func(g):return [g.actor,g.pad,g.hp>0]))
		record(b,"cast_count",b.get("tool_events",[]).size())
		record(b,"focus",b.focus_id if b.phase == "battle" and b.focus_until > b.tick else -1)
	record(b,"base_hp",b.hp)
	if b.goal.kind == "dual":record(b,"baskets",b.goal.hp.duplicate())
	if b.goal.kind == "escort":record(b,"cart",b.goal.cart.hp)
	if log_rows.size() != last_flush:
		save_trace()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := OS.get_user_data_dir().replace("\\","/").to_lower()
	if not "--test-user" in args or not "--preview" in args or not folder.contains("/s5_s7_stage3_walkthrough_"):
		quit(2)
		return
	output = args[0]
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(8)
	var b: Dictionary = app.model.state.battle
	if not app.preview or not "--campaign-level="+b.level in args:
		quit(2)
		return
	var smoke := "--stage3-smoke" in args
	data = {"session":"automated-smoke" if smoke else "opt-in-preview", "level":b.level,
		"growth":app.editor_growth_profile,"events":log_rows}
	start_ms = Time.get_ticks_msec()
	observe()
	process_frame.connect(observe)
	if smoke:
		await frames(4)
		if b.level == "G090":
			app.set_process(false)
			var prepared: bool = app.model.place("bigmouth",0) and app.model.start_wave()
			for i in 1500:
				if b.phase != "battle" or b.goal.hp.min() < 6:break
				app.model.tick()
			observe()
			if not prepared or b.goal.hp.min() >= 6:
				quit(1)
				return
		if log_rows.is_empty():
			quit(1)
			return
		app.quit_game()
