extends "res://tests/s5_campaign_test.gd"

const Art = preload("res://scripts/garden_guard/art_library.gd")
const TrialSetup = preload("res://scripts/garden_guard/s7_trial_setup.gd")
var options: Dictionary
var output: String
var command_path: String
var app: Node
var command_id := ""
var capture_pending := false
var frame_times: Array[float] = []
var began := 0
var observations: Array = []
var last_state := {}
var completed_cycles := 0
var trial_report := {}
var trial_report_updated := 0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		quit(2)
		return
	output = args[0]
	options = Model.normalize(JSON.parse_string(FileAccess.get_file_as_string(args[1])))
	command_path = output.get_base_dir().path_join("command.json")
	match options.action:
		"preview", "performance":
			await preview()
		"campaign_trial":
			await campaign_trial()
		"simulate":
			simulate()
		"validate":
			validate_maps()
		"catalog":
			var catalog := Model.Campaign.new()
			var levels := {}
			for id in catalog.ids():
				levels[id] = catalog.shipped_level(id)
			var growth := {}
			for id in Model.Growth.items():
				var item: Dictionary = Model.Growth.items()[id]
				growth[id] = {"name":item.name, "kind":item.kind, "maximum":item.levels.size()}
			finish({"ids":catalog.ids(),"levels":levels,"growth":growth})
		"save":
			verify_save()
		"fixture":
			make_fixture()
		_:
			finish({"error":"未知工作台任务"}, 2)

func write_report(report: Dictionary) -> void:
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))

func finish(report: Dictionary, code: int = 0) -> void:
	write_report(report)
	if report.has("error"):
		print(report.error)
	else:
		print("工作台任务完成，报告见 ", output)
	quit(code)

func setup_game(model: RefCounted, id: String) -> bool:
	var level: Dictionary = model.level(id)
	if level.is_empty() or level.get("id", "") != id:
		return false
	if options.get("unlock", "progress") != "fresh":
		profile_for(model, id)
	if options.get("unlock") == "all":
		model.state.profile.unlocked = model.s5.companions.duplicate()
		model.state.profile.campaign_recruits = model.s5.companions.duplicate()
		model.state.profile.crops = ["daikon", "leafy", "edamame"]
		model.state.profile.third_plot = true
		for entry in model.data.levels:
			if not entry.id in model.state.profile.cleared:
				model.state.profile.cleared.append(entry.id)
				model.unlock_clear(entry.id)
	if options.get("unlock") == "selected":
		for actor in options.get("unlocked_actors", []):
			if not actor in model.s5.companions:
				return false
			if not actor in model.state.profile.unlocked:
				model.state.profile.unlocked.append(actor)
			if not actor in model.state.profile.campaign_recruits:
				model.state.profile.campaign_recruits.append(actor)
	if not model.start_mission(false, id):
		return false
	var b: Dictionary = model.state.battle
	if options.has("seed"):
		b.seed = int(options.seed) & 0xffffffff
		b.reward_rng = Routes.stream(b.seed, id, "reward")
		b.report.seed = b.seed
		if not model.campaign.is_campaign(id):
			var recipe_id: String = Routes.select(model.s5, id, b.seed, [], false)
			b.route = Routes.resolve(model.lookup(model.s5.routes, recipe_id), "A", level.goal == "dual")
			b.report.route = recipe_id
	return true

func prepare(model: RefCounted) -> bool:
	var b: Dictionary = model.state.battle
	var lineup: Array = options.get("lineup", [])
	if lineup.is_empty():
		spend(model, int(options.get("strategy", 0)))
		return true
	if not b.guardians.is_empty():
		return true
	for entry in lineup:
		if not model.place(str(entry.actor), int(entry.pad)):
			return false
	return true

func resolve_wave(model: RefCounted) -> void:
	var b: Dictionary = model.state.battle
	for _tick in range(10000):
		if b.phase != "battle":
			return
		model.tick()
		model.events.clear()

func advance_reward(model: RefCounted) -> void:
	var b: Dictionary = model.state.battle
	for _reward in range(8):
		if b.phase != "reward" or b.candidates.is_empty() or b.reward_queue.is_empty():
			break
		if not model.choose_upgrade(upgrade(model), b.reward_queue[0].source):
			break
	if b.phase == "goal":
		for index in range(b.plots.size()):
			if model.mature(index):
				model.farm(index)
		model.complete_goal()

func simulate() -> void:
	var results: Array = []
	for id in options.levels:
		var model := Model.new()
		if not setup_game(model, id):
			results.append({"level":id, "outcome":"invalid"})
			continue
		var b: Dictionary = model.state.battle
		var samples: Array = []
		for _wave in range(model.level().waves.size()):
			if b.phase != "prep" or not prepare(model) or not model.start_wave():
				break
			var before: int = b.report.damage
			var wave: int = b.wave
			resolve_wave(model)
			var leaks: Array = b.report.leaks.filter(func(leak): return leak.wave == wave)
			samples.append({"wave":wave + 1, "food":b.food, "hp":b.hp, "leaks":leaks,
				"damage":b.report.damage - before, "actors":b.report.actors.duplicate(true),
				"goal":b.goal.duplicate(true), "guardians":b.guardians.map(func(g): return {"actor":g.actor,"pad":g.pad})})
			advance_reward(model)
		results.append({"level":id, "outcome":b.phase, "samples":samples, "stats":b.report,
			"first_leak": b.report.leaks.front() if not b.report.leaks.is_empty() else null})
		print(id, "  ", b.phase, "  HP ", b.hp, "  粮 ", b.food)
		write_report({"complete":false, "conditions":options, "traces":results})
	finish({"complete":true, "conditions":options, "traces":results})

func validate_maps() -> void:
	var model := Model.new()
	var issues := {}
	var levels: Dictionary = model.campaign.levels.duplicate()
	# Validate raw overrides as well so rejected drafts remain visible in the report.
	var path: String = model.Campaign.OVERRIDES
	if FileAccess.file_exists(path):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
		if saved is Dictionary and saved.get("maps") is Dictionary:
			levels.merge(saved.maps, true)
		else:
			issues["maps.json"] = "无法读取自定义地图"
	for id in levels:
		var problem: String = model.Campaign.validate(levels[id])
		if problem.is_empty() and (id != levels[id].id or not model.campaign.is_campaign(id)):
			problem = "覆盖记录的关卡编号与内置索引不一致"
		if not problem.is_empty():
			issues[id] = problem
	finish({"levels":levels.size(), "issues":issues}, 0 if issues.is_empty() else 1)

func snapshot(model: RefCounted) -> Dictionary:
	var b: Dictionary = model.state.battle
	return {"level":b.get("level"), "wave":b.get("wave"), "phase":b.get("phase"),
		"tick":b.get("tick"), "food":b.get("food"), "hp":b.get("hp"), "coins":model.state.profile.coins,
		"rewards":b.get("reward_queue", []).duplicate(true), "progress":model.state.profile.cleared.duplicate(),
		"settings":model.state.settings.duplicate(true), "report":b.get("report", {}).duplicate(true)}

func verify_save() -> void:
	var store := Store.new()
	store.folder = "user://workbench_save_probe"
	DirAccess.make_dir_recursive_absolute(store.folder)
	var target: String = store.folder.path_join("save.json")
	if DirAccess.copy_absolute(options.sample, target) != OK:
		finish({"error":"无法复制样本"}, 1)
		return
	if options.has("backup") and DirAccess.copy_absolute(options.backup, store.folder.path_join("save.bak.json")) != OK:
		finish({"error":"无法复制恢复备份"}, 1)
		return
	var state = store.load_state()
	var load_note: String = store.error
	if state == null:
		finish({"accepted":false, "reason":store.error, "blocked":store.blocked})
		return
	var model := Model.new()
	model.state = state
	var before := snapshot(model)
	var once := false
	var duplicate := false
	if options.get("claim", false) and model.state.battle.get("phase") == "reward":
		var id := upgrade(model)
		var source: String = model.state.battle.reward_queue[0].source
		once = model.choose_upgrade(id, source)
		duplicate = model.choose_upgrade(id, source)
	var after := snapshot(model)
	var saved: bool = store.save(model.state)
	var reloaded = store.load_state() if saved else null
	var equal := false
	if reloaded is Dictionary:
		model.state = reloaded
		equal = snapshot(model) == after
	finish({"accepted":true, "schema":state.schema_version, "before":before, "after":after,
		"claimed":once, "repeat_claimed":duplicate, "roundtrip":equal, "load_note":load_note, "error_detail":store.error},
		0 if equal and not duplicate and (before.phase != "reward" or not options.get("claim", false) or once) else 1)

func make_fixture() -> void:
	var kind: String = options.kind
	var model: RefCounted = Store.Store4.S4Model.new() if kind == "s4_reward" else Model.new()
	model.start_mission()
	match kind:
		"battle", "reward", "s4_reward":
			model.farm(0)
			model.place("bigmouth", 0)
			model.place("bigmouth", 1)
			model.place("healer", 2)
			model.start_wave()
			if kind != "battle":
				resolve_wave(model)
				if model.state.battle.phase != "reward":
					finish({"error":"样本未到达领奖阶段"}, 1)
					return
		"future":
			model.state.schema_version = 99
	var destination: String = options.destination
	if FileAccess.file_exists(destination):
		finish({"error":"样本路径已存在"}, 1)
		return
	var sample := FileAccess.open(destination, FileAccess.WRITE)
	if sample == null:
		finish({"error":"无法写入样本"}, 1)
		return
	sample.store_string("{broken" if kind == "corrupt" else JSON.stringify(model.state, "\t"))
	sample.close()
	finish({"fixture":destination,"kind":kind})

func campaign_trial() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--preview" in args and "--test-user" in args):
		finish({"error":"主线机制试炼需要 --preview 与 --test-user"}, 2)
		return
	var issue := TrialSetup.validate(options)
	if not issue.is_empty():
		finish({"error":issue}, 2)
		return
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	if app.get("main_view") == null or app.get("desktop_view") == null:
		finish({"error":"游戏视图初始化失败，请检查本次引擎日志"}, 1)
		return
	var id: String = options.level
	var growth: String = options.get("growth", "C")
	var started: bool
	if options.has("candidate_manifest"):
		started = start_campaign_candidate(app.model, id, growth)
	else:
		started = app.model.start_campaign_preview(id, options.get("recruits", "natural") == "all",
			options.get("legacy_full", false), growth, options)
	if not started:
		finish({"error":"无法打开试炼关 %s · %s" % [id, app.model.last_error]}, 2)
		return
	if options.get("target", "battle") == "battle":
		for placement in options.get("opening", []):
			if not app.model.place(placement.actor, placement.pad):
				finish({"error":"开场布阵无法放置 %s（草垫 %d）" % [placement.actor, placement.pad]}, 2)
				return
	app.paused = false
	app.main_view.rebuild()
	app.apply_mode()
	var target: String = options.get("target", "battle")
	match target:
		"main":
			app.campaign_view.show_levels()
		"talents":
			app.s4_menu.talents(app.new_mission.bind(false, id), "带当前成长重新出征")
		"partners":
			app.s4_menu.partner_growth(app.new_mission.bind(false, id), "带当前成长重新出征")
		"garden":
			app.s4_menu.open_growth_garden()
		"editor":
			if not growth.is_empty():
				app.editor_growth_profile = growth
			app.open_editor(id)
		"battle":
			if app.model.state.battle.get("mechanics", {}).get("version") == 1:
				app.campaign_view.show_mechanics(app.model.level(), app.close_modal, "进入布阵", false)
	trial_report = {"ready":true, "conditions":options, "latest_completed":{}}
	write_trial_report()
	root.close_requested.connect(write_trial_report)
	process_frame.connect(observe_trial)

func start_campaign_candidate(model: RefCounted, id: String, growth: String) -> bool:
	const Ledger := preload("res://scripts/garden_guard/s7_3_growth_ledger.gd")
	if not Model.Campaign.valid_id(id) or options.get("target", "battle") != "battle":
		return false
	var manifest_path: String = options.candidate_manifest
	var manifest: Dictionary = Model.Campaign.read_json(manifest_path)
	if not (manifest.get("status") == "candidate" and manifest.get("levels") is Array
			and manifest.get("progression_payouts") is Array):
		return false
	var entry_index: int = manifest.levels.find_custom(func(row): return row is Dictionary and row.get("id") == id)
	if entry_index < 0:
		return false
	var relative_path: String = manifest.levels[entry_index].get("path", id.to_lower() + ".json")
	if relative_path.is_absolute_path() or ".." in relative_path.split("/"):
		return false
	var level: Dictionary = Model.Campaign.read_json(manifest_path.get_base_dir().path_join(relative_path))
	if level.get("id") != id or not Model.Campaign.validate(level).is_empty():
		return false
	var after: int = id.trim_prefix("G").to_int() - 1
	if options.get("progress_after") != null:
		after = options.progress_after
	if after >= manifest.progression_payouts.size():
		return false
	model.state = model.fresh()
	var omit: Array = []
	if options.get("talent_ranks") != null or options.get("max_talents", false):
		omit.append("talents")
	if options.get("partner_ranks") != null or options.get("partner_stars") != null:
		omit.append("partners")
	var clear_order: Array = manifest.levels.map(func(row): return row.id)
	# The early representative manifest contains only samples, so it keeps
	# its original budget recipe. Full directories can replay each real gate.
	if clear_order.size() != manifest.progression_payouts.size():
		clear_order = []
		for prior in model.campaign.ids().slice(0, after):
			model.state.profile.cleared.append(prior)
			model.unlock_clear(prior)
	Ledger.apply(model, "A" if growth.is_empty() else growth, manifest.progression_payouts, after, omit, clear_order)
	if options.get("recruits", "natural") == "all":
		model.grant_campaign_preview_recruits()
	if options.get("legacy_full", false):
		for talent in model.Progress.NODES:
			model.grant_tree_node(talent)
	model.preview_growth_after = after
	TrialSetup.apply_growth(model, options)
	if not model.campaign.entries.has(id):
		model.campaign.sample_entries[id] = {}
		model.campaign.install(model)
	model.trial_level = id
	model.trial_block_rules = options.get("block_rules", "")
	model.campaign.cached_levels[id] = level
	if manifest.get("review_revision", "") in ["S7-3A", "S7-3B"]:
		model.state.mission_counter = after
	return model.start_mission(false, id)

func write_trial_report() -> void:
	var model = app.model
	var b: Dictionary = model.state.battle
	var profile: Dictionary = model.state.profile
	var summary := snapshot(model)
	summary["title"] = model.level().name
	summary["tree"] = profile.tree.duplicate()
	summary["owned_growth"] = profile.growth_ranks.duplicate()
	summary["battle_growth"] = b.get("growth_ranks", {}).duplicate()
	summary["block_rules"] = model.Balance.block_rules_revision(model)
	summary["bigmouth_capacity"] = model.stats("bigmouth").block
	summary["formation"] = b.get("guardians", []).map(func(guard):
		return {"actor": guard.actor, "pad": guard.pad})
	summary["battle_recruits"] = b.get("campaign_recruits", []).duplicate()
	summary["goal"] = b.get("goal", {}).duplicate(true)
	summary["mechanics"] = b.get("mechanics", {}).duplicate(true)
	summary["growth_gate_after"] = model.preview_growth_after
	summary["mode"] = model.state.mode
	summary["economy_totals"] = profile.economy.totals.duplicate(true)
	trial_report["actual"] = summary
	if b.phase in ["victory", "defeat"]:
		trial_report["latest_completed"] = summary
	write_report(trial_report)

func observe_trial() -> void:
	var now := Time.get_ticks_msec()
	if now - trial_report_updated >= 500:
		trial_report_updated = now
		write_trial_report()
	if not FileAccess.file_exists(command_path):
		return
	var command = JSON.parse_string(FileAccess.get_file_as_string(command_path))
	if not command is Dictionary or command.get("id") == command_id:
		return
	command_id = command.id
	match command.action:
		"capture":
			screenshot(app.manage_window if app.manage_open() else null)
		"close":
			write_trial_report()
			app.quit_game()

func preview() -> void:
	var starting_coins: Variant = options.get("starting_coins")
	if options.has("starting_coins") and (not starting_coins is int or starting_coins < 0 or starting_coins > Model.Wallet.MAX_BALANCE):
		finish({"error":"启动金币需为 0–%d 之间的整数" % Model.Wallet.MAX_BALANCE}, 1)
		return
	var fruit_special_multiplier: Variant = 1
	if options.action == "preview" and options.get("activity") == Model.Companion.Arcade.Slots.FRUIT:
		fruit_special_multiplier = options.get("fruit_special_multiplier", options.get("fruit_super_multiplier", 1))
		if not fruit_special_multiplier is int or fruit_special_multiplier < 1 or fruit_special_multiplier > 10000:
			finish({"error":"水果机大奖概率倍率需为 1–10000 的整数"}, 1)
			return
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	if app.get("main_view") == null or app.get("desktop_view") == null:
		finish({"error":"游戏视图初始化失败，请检查本次引擎日志"}, 1)
		return
	var id: String = options.get("level", "G001")
	if not setup_game(app.model, id):
		finish({"error":"当前进度无法进入 " + id}, 1)
		return
	var b: Dictionary = app.model.state.battle
	var wanted_wave: int = int(options.get("wave", 1)) - 1
	var wanted_phase: String = options.get("phase", "prep")
	var max_waves: int = app.model.level().waves.size()
	if wanted_wave >= max_waves:
		finish({"error":"指定波次超过关卡总波次"}, 1)
		return
	if options.get("direct_wave", false):
		b.wave = wanted_wave
	while b.phase == "prep" and (b.wave < wanted_wave or wanted_phase != "prep"):
		if not prepare(app.model) or not app.model.start_wave():
			break
		if b.wave == wanted_wave and wanted_phase == "battle":
			break
		resolve_wave(app.model)
		if wanted_phase == "reward" and b.phase == "reward" and b.wave >= wanted_wave:
			break
		advance_reward(app.model)
	var reached: bool = b.phase == wanted_phase or (wanted_phase == "result" and b.phase in ["victory", "defeat"])
	if not reached:
		finish({"error":"正式模型未到达指定阶段，可改用波次直达或调整阵容", "actual":snapshot(app.model)}, 1)
		return
	if b.phase == "prep" and not options.get("lineup", []).is_empty() and not prepare(app.model):
		finish({"error":"阵容的伙伴、守位或粮食不符合关卡条件"}, 1)
		return
	var actor: String = options.get("actor", "")
	if not actor.is_empty():
		if not app.art.config.life.has(actor):
			finish({"error":"未知伙伴 " + actor}, 1)
			return
		if not actor in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(actor)
		if not app.model.camp_goals.select_actor(actor):
			finish({"error":"无法切换到伙伴 " + actor}, 1)
			return
	var clip: String = options.get("clip", "")
	if not clip.is_empty():
		actor = app.model.state.camp.selected_companion_id
		if not app.art.life_frames(actor).has_animation(clip):
			finish({"error":"伙伴没有指定动作 " + clip}, 1)
			return
		app.model.camp_goals.animate(clip)
	if starting_coins != null:
		app.model.state.profile.coins = starting_coins
	if fruit_special_multiplier != 1:
		if not "fruit_special_multiplier" in app.model.camp_goals:
			finish({"error":"当前水果机版本不支持预览概率倍率"}, 1)
			return
		app.model.camp_goals.set("fruit_special_multiplier", fruit_special_multiplier)
	if options.get("activity", "") != "" and options.has("seed"):
		seed(int(options.seed))
		app.model.state.camp.activity_counter = int(options.seed) & 0x7ffffffe
	if options.get("activity", "") != "" and not app.model.camp_goals.start_activity(options.activity,
			false, 1, options.activity in app.model.camp_goals.Arcade.Slots.NAMES):
		finish({"error":"无法打开小游戏 " + options.activity}, 1)
		return
	var mode: String = options.get("mode", "main")
	app.model.state.mode = mode
	app.paused = options.get("start_paused", true)
	app.main_view.rebuild()
	app.apply_mode()
	if options.has("extent") and mode != "main":
		var size_pair: Array = options.extent
		var win: Window = app.current_window()
		if app.desktop_view.activity_open():
			app.model.state.settings.arcade_window_sizes[str(win.content_scale_size)] = size_pair
			app.apply_mode()
		else:
			app.set_companion_scale(mode, float(size_pair[0]) / win.content_scale_size.x)
	if options.get("editor", false):
		app.open_editor(id)
	elif b.phase == "reward" and mode == "main":
		app.show_reward()
	elif b.phase in ["victory", "defeat"] and mode == "main":
		app.show_result()
	if options.get("notice", "") != "":
		app.notify(options.notice)
	began = Time.get_ticks_msec()
	var native: Window = app.current_window()
	write_report({"actual":snapshot(app.model), "conditions":options, "ready":true,
		"companion":{"actor":app.model.state.camp.selected_companion_id,"clip":app.model.state.camp.life_clip,
			"activity":app.model.state.camp.activity.get("kind","")},
		"window":{"size":[native.size.x,native.size.y],"position":[native.position.x,native.position.y],
			"dpi":DisplayServer.screen_get_dpi(native.current_screen),"mode":mode,
			"borderless":native.borderless,"unresizable":native.unresizable}})
	process_frame.connect(observe)
	if options.get("capture", false):
		await screenshot()

func screenshot(target: Window = null) -> void:
	if capture_pending or DisplayServer.get_name() == "headless":
		return
	capture_pending = true
	await RenderingServer.frame_post_draw
	var win: Window = app.current_window() if target == null else target
	win.get_texture().get_image().save_png(output.get_base_dir().path_join("scene_%d.png" % Time.get_ticks_msec()))
	capture_pending = false

func observe() -> void:
	if not is_instance_valid(app):
		return
	var elapsed := Time.get_ticks_msec() - began
	if options.action == "performance":
		frame_times.append(root.get_process_delta_time() * 1000.0)
		if options.get("cycle_windows", false) and elapsed >= (completed_cycles + 1) * 1250:
			completed_cycles += 1
			app.switch_mode(["main", "garden", "pet"][completed_cycles % 3])
		if elapsed >= int(options.get("seconds", 10)) * 1000:
			frame_times.sort()
			finish({"elapsed_ms":elapsed, "frames":frame_times.size(),
				"p50_ms":frame_times[floori(frame_times.size() * .5)], "p95_ms":frame_times[int((frame_times.size() - 1) * .95)],
				"static_memory_bytes":OS.get_static_memory_usage(), "video_memory_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
				"window_switches":completed_cycles, "engine":Engine.get_version_info().string, "conditions":options})
			return
	if FileAccess.file_exists(command_path):
		var command = JSON.parse_string(FileAccess.get_file_as_string(command_path))
		if command is Dictionary and command.get("id") != command_id:
			command_id = command.id
			match command.action:
				"pause": app.paused = not app.paused
				"step":
					app.paused = true
					if app.model.state.battle.phase == "battle":
						app.combat_step()
				"speed": app.speed = int(command.get("value", 1))
				"capture": screenshot()
				"close": app.quit_game()
	var b: Dictionary = app.model.state.battle
	var current := {"phase":b.phase, "wave":b.wave, "food":b.food, "hp":b.hp,
		"enemy_ids":b.get("enemies", []).map(func(e): return e.id),
		"reward_count":b.get("reward_queue", []).size(), "damage":b.report.get("damage", 0), "leaks":b.get("leaks", 0)}
	if current != last_state:
		observations.append({"tick":b.tick, "ms":elapsed, "state":current})
		last_state = current
		var file := FileAccess.open(output.get_base_dir().path_join("events.jsonl"), FileAccess.READ_WRITE)
		if file == null:
			file = FileAccess.open(output.get_base_dir().path_join("events.jsonl"), FileAccess.WRITE)
		if file != null:
			file.seek_end()
			file.store_line(JSON.stringify(observations.pop_back()))

