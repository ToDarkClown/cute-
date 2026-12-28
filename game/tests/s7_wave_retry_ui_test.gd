extends SceneTree
## Battle restart / wave retry, isolated AppScene input and layout regression.
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var app: Node
var failures: Array[String] = []
var checks: Array[String] = []
var sizes: Array = []
var output: String

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks.append(message)
	if not ok:
		failures.append(message)
		print("FAIL: ", message)

func frames(n: int = 4) -> void:
	for i in n:
		await process_frame

func shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var file := output.get_base_dir().path_join(id + ".png")
	check(root.get_texture().get_image().save_png(file) == OK, "capture " + id)

func click_at(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)
	for pressed in [true, false]:
		var button := InputEventMouseButton.new()
		button.position = pos
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		root.push_input(button, true)
	await frames()

func click(node: Control) -> void:
	await click_at(node.get_global_rect().get_center())

func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = code
		root.push_input(event, true)
	await frames()

## Actual AppScene, viewport clicks + keyboard. No OS hooks, no real save, no preview.
func button(id: String) -> Button:
	var container: Control = app.modal if app.modal_open else app.main_view
	return container.find_child(id, true, false) as Button

func press(id: String) -> bool:
	var b := button(id)
	if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:
		check(false, "missing, hidden or disabled " + id)
		return false
	if app.modal_open and is_instance_valid(app.content_scroll) and app.content_scroll.is_ancestor_of(b):
		app.content_scroll.ensure_control_visible(b)
		await frames(2)
	await click(b)
	return true

func text_on_sheet() -> String:
	var text := ""
	for child in app.modal.find_children("*", "Label", true, false):
		if child.is_visible_in_tree():
			text += child.text + "\n"
	return text

func fits(row: Array, label: String) -> void:
	var prev := Rect2()
	var limit := Rect2(0, 0, 1280, 720)
	var rects := []
	for node: Control in row:
		var rect := node.get_global_rect()
		rects.append(str(rect))
		check(node.is_visible_in_tree() and limit.encloses(rect) and not prev.intersects(rect), "%s %s in frame and separate %s" % [label, node.name, rect])
		if node is Button:
			check(rect.size.x >= node.get_minimum_size().x and node.get_theme_font("font").get_string_size(node.text, HORIZONTAL_ALIGNMENT_LEFT, -1, node.get_theme_font_size("font_size")).x <= rect.size.x, "%s %s label fits" % [label, node.name])
		prev = rect
	sizes.append({"label":label, "physical":str(root.size), "logical":str(root.content_scale_size), "rects":rects})

func layouts(scale: float, large: bool) -> void:
	app.set_main_window_scale(scale)
	app.model.state.settings.large_text = large
	app.refresh_text_size()
	await frames(8)
	var view: Control = app.main_view
	var label := "scale %.2f, large %s" % [scale, large]
	check(view.restart_button.text == "重新开始本关" and view.restart_button.focus_mode == Control.FOCUS_ALL, "clear restart action: " + label)
	if DisplayServer.get_name() != "headless":
		check(root.size == Vector2i(Vector2(1280, 720) * scale), "actual window extent: " + label)
	var sidebar: Control = view.find_child("BattleSidebar", true, false)
	for phase in ["prep", "battle", "goal", "reward", "victory", "defeat"]:
		view.refresh_start({"phase":phase})
		await frames(2)
		fits([button("ActiveSkillsButton"), view.command_note, view.restart_button, view.speed_button, view.start], label + " / " + phase)
		check(view.start.get_global_rect().end.x == sidebar.get_global_rect().end.x and sidebar.get_global_rect().end.x == 1256, label + " / " + phase + " aligned to sidebar")
	view.refresh_start(app.model.state.battle)
	await frames()
	await shot("battle-" + ("large" if large else "normal"))
	app.notify("保存失败 · 当前文件夹暂时无法写入，请检查磁盘剩余空间和文件权限，处理后再点击重试保存。原有进度仍然保留。")
	await frames()
	check(app.toast_back.get_rect() == view.command_note.get_rect() and app.toast_back.get_rect().encloses(app.toast.get_global_rect()) and not app.toast_back.get_rect().intersects(view.restart_button.get_rect()), "long notice stays within its original dock, clear of restart " + label)
	app.clear_notice()
	await frames()

func start_wave() -> bool:
	if not await press("StartGuardButton"):
		return false
	var active: bool = app.model.state.battle.phase == "battle" and not app.paused and not app.modal_open
	check(active, "start the selected wave only on explicit input")
	return active

func restart_safety() -> bool:
	var view: Control = app.main_view
	var m: RefCounted = app.model
	var b: Dictionary = m.state.battle
	var coins: int = m.state.profile.coins
	var initial: int = b.food
	if not m.place("bigmouth", 0):
		check(false, "failed to set up starter")
		return false
	view.refresh()
	await frames()
	await click_at(view.MAP_ORIGIN + m.pad_position(0))
	var selected: int = view.selected_guard_id
	var snapshot := b.duplicate(true)
	if not await press("BattleRestart"):
		return false
	var confirm := button("RestartConfirm")
	var cancel := button("RestartCancel")
	check(selected >= 0 and confirm != null and confirm.has_focus(), "preparation restart defaults to Confirm")
	check(confirm != null and cancel != null and confirm.global_position.x >= cancel.get_global_rect().end.x
		and confirm.theme_type_variation == "JournalPrimaryAction" and cancel.theme_type_variation == "JournalSecondary",
		"restart shows secondary Cancel on left and primary Confirm on right")
	check("清空本关布阵与波次进度" in text_on_sheet() and "全局成长不受影响" in text_on_sheet(), "explicit cost and preserved global progress")
	await key(KEY_ESCAPE)
	check(not app.modal_open and selected == view.selected_guard_id and b == snapshot and view.restart_button.has_focus(), "Escape restores selection, focus and deployment")
	if not await start_wave():
		return false
	for paused in [false, true]:
		if paused:
			await click(view.start)
		var active: Dictionary = m.state.battle.duplicate(true)
		var previous: float = app.accumulator
		if not await press("BattleRestart"):
			return false
		app._process(.05)
		check(app.modal_open and app.paused == paused and app.accumulator == previous and m.state.battle == active, "no change during confirmation, paused=%s" % paused)
		if paused:
			await shot("restart-paused")
			await key(KEY_ESCAPE)
		else:
			await press("RestartCancel")
		check(not app.modal_open and view.restart_button.has_focus() and app.paused == paused and m.state.battle == active and app.accumulator == previous, "cancel resumes exact prior state, paused=%s" % paused)
	if not await press("BattleRestart") or not await press("RestartConfirm"):
		return false
	var fresh: Dictionary = m.state.battle
	check(fresh.level == "G001" and fresh.id != b.id and fresh.phase == "prep" and fresh.wave == 0 and fresh.food == initial and fresh.guardians.is_empty() and not app.paused and not app.modal_open, "confirmed restart resets only the level and does not start the wave")
	check(m.state.profile.coins == coins and m.state.profile.reports.is_empty(), "abandoned live run untouched wallet and no invented defeat")
	return fresh.phase == "prep"

func leak(expected: int) -> bool:
	var m: RefCounted = app.model
	var b: Dictionary = m.state.battle
	if not await start_wave():
		return false
	b.hp = 1
	b.shield = 0
	m.combat.spawn({"enemy":m.wave_queue()[0].enemy, "lane":0, "distance":m.path_length(0)})
	app.combat_step()
	check(b.phase == "defeat" and b.hp == 0 and m.defeat_pending() and not b.get("report_saved", false)
		and not app.modal_open, "real warehouse loss before sheet, wave %d" % expected)
	# Dummy may report a minimized window. A loss is still pending there, but
	# playing an unseen animation would violate the field visibility gate.
	var fx = app.battle_result_effect
	if DisplayServer.get_name() == "headless" and root.mode == Window.MODE_MINIMIZED:
		check(not app.can_present_battle_result() and fx == null, "no hidden loss effect, wave %d" % expected)
	else:
		check(is_instance_valid(fx) and not fx.won and fx.duration == 5.0
			and fx.heading.get_node("Objective").text == "萝卜仓失守", "visible five-second warehouse loss, wave %d" % expected)
	await key(KEY_SPACE)
	var retry := button("ResultRetryWave")
	check(is_instance_valid(retry) and retry.has_focus() and retry.text == "重打第 %d 波" % expected, "wave-specific primary, wave %d" % expected)
	if not is_instance_valid(retry):
		return false
	var summary := text_on_sheet()
	check("萝卜仓失守" in summary and "金币" not in summary and "不会自动开波" in summary, "reason and preparation explained without any defeat money")
	check("「结束本局」后就无法再重打本波" in summary, "finish consequence visible without hovering")
	fits(app.modal_actions.get_children(), "defeat wave %d" % expected)
	return true

func first_loss() -> bool:
	var m: RefCounted = app.model
	var b: Dictionary = m.state.battle
	var initial := b.duplicate(true)
	var p: Dictionary = m.state.profile.duplicate(true)
	if not m.place("bigmouth", 0) or not await leak(1):
		return false
	await shot("wave1-loss")
	if not await press("ResultDetailToggle"):
		return false
	check(app.content_body.get_node("ResultDetails").visible and "金币" not in text_on_sheet(), "expanded report offers no payment")
	if not await press("ResultRestart"):
		return false
	check("不能再重打这一波" in text_on_sheet(), "pending full restart warns of irreversible wave loss")
	await key(KEY_ESCAPE)
	check(button("ResultRestart") != null and button("ResultRestart").has_focus() and app.content_body.get_node("ResultDetails").visible and is_same(m.state.battle, b), "return to expanded review and same action")
	await key(KEY_ESCAPE)
	var persist: Callable = m.economy_persist
	m.economy_persist = func(): return false
	await press("ResultRetryWave")
	m.economy_persist = persist
	check(is_same(b, m.state.battle) and m.can_retry_wave() and button("ResultRetryWave") != null and m.state.profile.reports == p.reports, "failed write keeps old failure and same retry")
	if not await press("ResultRetryWave"):
		return false
	var restored: Dictionary = m.state.battle
	check(not app.modal_open and restored.id == initial.id and restored.wave == 0 and restored.phase == "prep" and restored.food == initial.food and restored.guardians.is_empty(), "one click, original pre-deployment wave 1")
	check(m.state.profile.coins == p.coins and m.state.profile.reports == p.reports and m.state.profile.economy == p.economy, "retry no report, transaction or payout")
	return restored.phase == "prep"

func next_boundary(wave: int) -> Dictionary:
	var m: RefCounted = app.model
	var b: Dictionary = m.state.battle
	if not await start_wave():
		return {}
	# Shorten combat only; use the production transition and its unmodified reward roll.
	m.finish_wave()
	var boundary := b.duplicate(true)
	check(b.wave == wave and b.phase in ["prep", "reward"], "captured prior wave " + str(wave))
	if b.phase == "reward":
		app.show_reward()
		for i in 6:
			if b.phase != "reward":
				break
			await frames(4)
			if app.reward_buttons.is_empty():
				check(false, "no reward buttons")
				return {}
			await create_timer(.19).timeout
			await click(app.reward_buttons[0])
	check(not app.modal_open and b.phase == "prep", "normal deployment after reward " + str(wave))
	app.main_view.refresh()
	await frames()
	return boundary

func third_loss() -> bool:
	var m: RefCounted = app.model
	# Exercise the same third-wave rollback on the first standard three-wave map.
	for id in ["G001","G002","G003"]:
		if id not in m.state.profile.cleared: m.state.profile.cleared.append(id)
		m.unlock_clear(id)
	app.new_mission(false, "G004")
	app.clear_notice()
	await frames()
	if not m.place("bigmouth", 0):
		return false
	if (await next_boundary(1)).is_empty():
		return false
	var boundary := await next_boundary(2)
	if boundary.is_empty() or not await leak(3):
		return false
	check("第 2 波结束时" in text_on_sheet(), "UI describes end of wave two, not start of failed wave three")
	check("这一波无人漏防" not in text_on_sheet() and "第 3 波损失" in text_on_sheet(), "no stale no-leak tip from the previously completed wave")
	await shot("wave3-loss")
	var before: Dictionary = m.state.battle
	if not await press("ResultRetryWave"):
		return false
	var restored: Dictionary = m.state.battle
	for k in ["id","phase","wave","hp","food","guardians","plots","commands_left","upgrades","reward_queue","candidates","goal"]:
		check(restored.get(k) == boundary.get(k), "end of wave two: " + k)
		if restored.get(k) != boundary.get(k):
			print("difference ", k, " boundary=", var_to_str(boundary.get(k)), "; restored=", var_to_str(restored.get(k)))
	check(not is_same(restored, before) and restored.phase != "battle" and m.state.profile.reports.is_empty(), "retry preserves identity without replaying the ending or archiving")
	if boundary.phase == "reward":
		check(app.modal_open and app.reward_buttons.size() == boundary.candidates.size(), "reopens the same pre-choice candidates")
		await shot("wave3-return-cards")
		await key(KEY_ESCAPE)
	else:
		check(not app.modal_open, "restores preparation with no forced prompt")
		# Our manually stepped app normally synchronizes actors once per viewport frame.
		if DisplayServer.get_name() == "headless":
			app.main_view.sync_actors()
		else:
			app._process(.016)
		await frames(4)
		for guard in boundary.guardians:
			var actor: Node2D = app.main_view.nodes.get(guard.id)
			check(is_instance_valid(actor) and actor.is_visible_in_tree() == (guard.hp > 0) and actor.position.is_equal_approx(m.pad_position(guard.pad)), "same guardian visible on its original pad after retry")
		await shot("wave3-return-prep")
	if not await press("BattleRestart") or not await press("RestartConfirm"):
		return false
	return m.state.battle.phase == "prep"

func destinations() -> void:
	var m: RefCounted = app.model
	app.new_mission(false, "G001")
	app.clear_notice()
	await frames()
	if not m.place("bigmouth", 0) or not await leak(1):
		check(false, "campaign selector fixture")
		return
	var b: Dictionary = m.state.battle
	var p: Dictionary = m.state.profile
	var balance: int = p.coins
	await key(KEY_ESCAPE)
	if not await press("BattleLevels") or not await press("CampaignLevel_G001"):
		return
	check(button("ResultRetryWave") != null and is_same(b, m.state.battle), "current level returns to the unresolved defeat")
	await key(KEY_ESCAPE)
	if not await press("BattleLevels") or not await press("CampaignRestart"):
		return
	await key(KEY_ESCAPE)
	check(button("CampaignRestart") != null and button("CampaignRestart").has_focus(), "campaign restart cancel restores focus")
	if not await press("CampaignLevel_G002"):
		return
	check(button("RestartCancel") != null and m.defeat_pending(), "changing levels requires explicit confirmation")
	await key(KEY_ESCAPE)
	check(button("CampaignLevel_G002") != null and button("CampaignLevel_G002").has_focus() and is_same(b, m.state.battle), "cross-level cancellation returns to same card and mission")
	if not await press("CampaignLevel_G002") or not await press("RestartConfirm"):
		return
	check(m.state.battle.level == "G002" and p.coins == balance and p.reports.size() == 1 and p.reports[0].mission == b.id and not m.defeat_pending(), "cross-level change archives exactly once without payout")
	if not m.place("bigmouth", 0) or not await leak(1):
		check(false, "archive fixture")
		return
	m.state.battle.erase("wave_checkpoint")
	app.show_result()
	await frames()
	check(button("ResultRetryWave") == null and button("ResultRestart").has_focus(), "no checkpoint: only full replay gets focus")
	check("重打本波" not in text_on_sheet() and "重打" not in button("ResultFinish").tooltip_text, "no checkpoint: no misleading warning")
	await shot("missing-checkpoint")
	if not await press("ResultFinish"):
		return
	check(p.reports.size() == 2 and p.coins == balance and not m.defeat_pending() and not m.can_retry_wave() and button("CampaignRestart") != null, "finish archives once then returns to selector")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or "--preview" in args:
		quit(2)
		return
	for arg in args:
		if not arg.begins_with("--"):
			output = arg
			break
	if output.is_empty():
		quit(2)
		return
	if not output.ends_with(".json"):
		output = output.path_join("s7_wave_retry_ui_test.json")
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://wave_retry_ui_isolated"
	root.add_child(app)
	await frames(10)
	if not is_instance_valid(app.main_view):
		push_error("AppScene unavailable.")
		quit(1)
		return
	app.close_modal()
	app.model.state = app.model.fresh()
	app.model.state.settings.tutorial = false
	app.model.state.profile.cleared.append("G001")
	app.model.unlock_clear("G001")
	app.new_mission(false, "G001")
	app.clear_notice()
	await frames()
	# Control simulation ticks only; input, actual controls, outcome and layout remain live.
	app.set_process(false)
	await layouts(1.0, false)
	await layouts(.75, true)
	if await restart_safety() and await first_loss() and await third_loss():
		await destinations()
	else:
		check(false, "unexpected early termination")
	app.flush_save()
	var report := FileAccess.open(output, FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":checks.size(), "checks":checks, "failures":failures, "sizes":sizes}, "\t"))
	report.close()
	print("S7 wave retry UI: %d assertions; %d failures." % [checks.size(), failures.size()])
	app.audio.stop_all()
	app.queue_free()
	await frames(4)
	quit(0 if failures.is_empty() else 1)
