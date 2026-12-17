extends SceneTree
## Result plate layout at real window sizes, in victory and defeat, with short
## and long reward text, normal and large type. Checks are geometric: the plate
## has to stay inside the field, keep its actions visible and clip no row.

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var failures: Array[String] = []
var assertions := 0
var folder := ""
var shots := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func frames(count: int = 8) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("result_plate_%s.png" % label))
	shots += 1

func count_visible(parent: Node, prefix: String) -> int:
	var total := 0
	for child in parent.get_children():
		if child is Control and child.visible and child.get_combined_minimum_size().y > 0.0:
			total += 1
	return total

func plate_report(label: String) -> void:
	var plate: Rect2 = app.active_box.get_global_rect()
	var view: Vector2 = Vector2(root.get_visible_rect().size)
	var title: Control = app.content_layout.get_child(0)
	var actions: Rect2 = app.modal_actions.get_global_rect()
	check(plate.position.x >= 8.0 and plate.position.y >= 8.0
		and plate.end.x <= view.x - 8.0 and plate.end.y <= view.y - 8.0,
		label + ": result plate stays inside the window")
	check(actions.end.y <= plate.end.y - 6.0 and actions.size.y > 20.0,
		label + ": actions are visible inside the plate")
	check(actions.position.y >= plate.position.y + title.size.y,
		label + ": actions stay below the title")
	var clipped := 0
	for row in app.content_body.get_children():
		if row is Control and row.visible:
			if row.get_combined_minimum_size().y > row.size.y + 1.5:
				clipped += 1
	check(clipped == 0, label + ": no content row is vertically clipped")
	var label_clipped := 0
	for row in app.content_body.get_children():
		if not row is Control:
			continue
		for child in row.get_children():
			if child is Label and child.visible:
				if child.get_combined_minimum_size().y > child.size.y + 1.5:
					label_clipped += 1
	check(label_clipped == 0, label + ": no text line is truncated")
	var wanted := ["重新挑战", "返回选关", "下一关"]
	if app.model.state.battle.phase == "defeat":
		wanted = ["结束本局", "查看成长", "重新开始本关"]
		if app.model.state.battle.level == "G125":
			wanted.append("重打第 1 波")
	check(count_visible(app.modal_actions, "") == wanted.size() and
		app.modal_actions.get_children().map(func(button): return button.text) == wanted, label + ": exact actions in order")
	for button in app.modal_actions.get_children():
		check(plate.encloses(button.get_global_rect()), label + " button in frame " + button.text)
	check(app.content_body.get_node("ResultDetails").visible == false and
		app.content_body.get_global_rect().end.y <= app.content_scroll.get_global_rect().end.y + 2,
		label + ": folded report fits without scrolling")
	check(plate.size.y < view.y - 40.0, label + ": plate never fills the window")

func open_result(level: String, victory: bool, long_reward: bool, large: bool) -> void:
	app.model.state.settings.large_text = large
	app.refresh_text_size()
	app.model.start_mission(false, level)
	var b: Dictionary = app.model.state.battle
	b.food = 120
	app.main_view.rebuild()
	app.paused = true
	if victory:
		b.coins_earned = 1890 if long_reward else 0
		b.economy_version = app.model.Economy.VERSION
		b.economy_quote = {"base": 1234, "chapter": 567, "replay": 89} if long_reward else {"base": 0, "chapter": 0, "replay": 0}
	elif level == "G050":
		# Older, incomplete snapshot: no wave may be reconstructed for it.
		b.erase("wave_checkpoint")
	b.feedback = "整片田都保住了，伙伴们把最后一筐萝卜搬回了仓里，夜里可以睡个安稳觉。" if long_reward else ""
	b.hp = 7 if victory else 0
	if b.goal.kind == "dual":
		b.goal.hp = [6, 4 if victory else 0]
	b.phase = "victory" if victory else "defeat"
	b.goal.result = "" if victory else "basket_lost"
	if victory:
		if b.id not in app.model.state.profile.settled:
			app.model.state.profile.settled.append(b.id)
	app.show_result()
	await frames(10)

func close() -> void:
	app.close_modal()
	await frames(4)

func run() -> void:
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var report := OS.get_cmdline_user_args()[0]
	folder = report.get_base_dir()
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://result_plate_probe"
	root.add_child(app)
	await frames(10)
	app.close_modal()
	for id in app.model.campaign.levels:
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
			app.model.unlock_clear(id)
	var sizes := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900)]
	for size in sizes:
		root.size = size
		await frames(8)
		var tag := "%dx%d" % [size.x, size.y]
		await open_result("G001", true, true, false)
		await plate_report(tag + " victory long")
		await shoot(tag + "_victory_long")
		await close()
		await open_result("G001", true, false, true)
		await plate_report(tag + " victory large text")
		await shoot(tag + "_victory_large")
		await close()
		await open_result("G125", false, false, false)
		check(app.model.state.battle.goal.kind == "dual" and app.defeat_reason(app.model.state.battle) == "南粮筐失守", "actual dual level")
		await plate_report(tag + " dual defeat")
		await shoot(tag + "_defeat_dual")
		await close()
		# Keep the historical G050 fixture as a negative case: no basket can be inferred from an empty hp array.
		await open_result("G050", false, false, false)
		check(app.defeat_reason(app.model.state.battle) == "本局目标未完成", "incomplete basket snapshot stays neutral")
		plate_report(tag + " unknown goal")
		await close()
	root.size = Vector2i(1280, 720)
	await frames(6)
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "shots": shots}))
	output.close()
	app.audio.stop_all()
	app.queue_free()
	await frames(4)
	quit(0 if failures.is_empty() else 1)
