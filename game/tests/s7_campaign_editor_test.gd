extends SceneTree

var failures: Array = []
var assertions := 0
var app: Node

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures.append(description)
		push_error(description)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		quit(2)
		return
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	await process_frame
	app.close_modal()
	await app.open_editor("G002")
	var editor: Control = app.editor_layer
	check(editor.selector.item_count == app.model.campaign.ids().size(), "编辑器入口使用实际目录")
	check(editor.selector.selected == app.model.campaign.ids().find("G002"), "目录选中关卡对应实际 ID")
	var original: Dictionary = editor.draft.duplicate(true)
	editor.lane = 1
	editor.set_lanes(1)
	check(editor.lane == 0 and editor.draft.recipe.variants[0].paths.size() == 1, "缩减为单路并保持有效编辑入口")
	check(editor.draft.recipe.facility_cells.size() == 1, "设施槽跟随移除的路线")
	check(app.model.Campaign.validate(editor.draft).is_empty(), "单路保留有效地图和转移后的敌人")
	for wave in editor.draft.waves:
		check(wave.spawns.all(func(spawn): return spawn.lane == 0), "旧路线的来敌已转移")
	var edited: Dictionary = editor.draft.duplicate(true)
	editor.undo()
	check(editor.draft == original, "撤销恢复完整旧路网和出怪队列")
	editor.redo()
	check(editor.draft == edited, "重做恢复单路线版本")
	check(editor.save_map(), "以单路格式保存本地覆盖")
	var reload = app.model.Campaign.new()
	check(reload.level("G002").recipe.variants[0].paths.size() == 1, "重新加载可编辑覆盖文件")
	var saved_campaign: Dictionary = app.model.state.duplicate(true)
	app.start_editor_test(editor.draft)
	check(app.model.state.battle.route.paths.size() == 1 and not editor.visible, "正式战斗使用编辑器单路稿")
	await app.open_editor("G002")
	check(app.model.state == saved_campaign and editor.visible, "退出验证恢复完全相同的玩家状态")
	app.close_editor()
	app.close_modal()
	app.audio.stop_all()
	var report := {"assertions": assertions, "failures": failures}
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
