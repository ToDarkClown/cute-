extends "res://tests/s5_campaign_test.gd"

const AppScene := preload("res://scenes/garden_guard/app.tscn")
var app: Node
var images: Array[String] = []
var evidence_dir: String

func frames(count: int = 4) -> void:
	for i in count:
		await process_frame

func find_label(parent: Node, label: String) -> Control:
	if (parent is Button or parent is Label) and label in parent.text and parent.is_visible_in_tree():
		return parent
	for child in parent.get_children():
		var match := find_label(child, label)
		if match != null:
			return match
	return null

func shot(name: String, window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var bitmap := window.get_texture().get_image()
	var ok := bitmap != null and not bitmap.is_empty() and bitmap.save_png(evidence_dir.path_join(name)) == OK
	check(ok, "保存截图 " + name)
	if ok:
		images.append(name)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or not "--preview" in args:
		quit(2)
		return
	evidence_dir = args[0].get_base_dir()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(20)
	root.size = Vector2i(1280, 720)
	app.close_modal()
	var model: RefCounted = app.model
	model.add_coins(15000)
	check(model.buy_growth("roots", 1) and model.buy_growth("watch", 1) and model.buy_growth("commands", 1), "三个相连的旧天赋已购买")
	model.state.profile.achievement_tips.clear()
	app.observed_coins = model.state.profile.coins
	app.clear_notice()
	app.s4_menu.talents()
	await frames(10)
	var first: Button = app.find_child("Talent_roots", true, false)
	var other: Button = app.find_child("Talent_watch", true, false)
	check(first != null and other != null, "正式天赋树已打开")
	other.pressed.emit()
	await frames()
	check(first.get_meta("growth_active") and other.get_meta("growth_active") and not first.get_meta("growth_selected") and other.get_meta("growth_selected"),
		"切换详情后两节点持续激活，选中态独立")
	var normal := first.get_theme_stylebox("normal") as StyleBoxFlat
	var hover := first.get_theme_stylebox("hover") as StyleBoxFlat
	check(normal.bg_color.g > normal.bg_color.r and hover.bg_color.g > hover.bg_color.r, "悬停保持购买底色")
	check("1/1 · 满级" in first.tooltip_text and "1/3" in other.tooltip_text, "已满级与未满级都有数字提示")
	await shot("02-新版天赋点亮.png", root)
	for arg in args:
		if not arg.begins_with("--baseline="):
			continue
		var old := GDScript.new()
		old.source_code = FileAccess.get_file_as_string(arg.trim_prefix("--baseline="))
		check(old.reload() == OK, "载入修改前的真实天赋树源码")
		var old_body: VBoxContainer = app.open_content_modal("萝卜天赋树", true, 1080, 620)
		var old_view: Control = old.new()
		old_body.add_child(old_view)
		old_view.setup(app, "roots")
		await frames(10)
		old_view.select("watch")
		await frames()
		await shot("01-旧版天赋点亮.png", root)
	app.close_modal()
	var store := Store.new()
	store.folder = "user://test_s7_1c_ui_roundtrip"
	check(store.save(model.state), "保存天赋树隔离快照 · " + store.error)
	var reloaded: Variant = store.load_state()
	if reloaded is Dictionary:
		model.state = reloaded
	app.s4_menu.talents()
	await frames(9)
	first = app.find_child("Talent_roots", true, false)
	other = app.find_child("Talent_watch", true, false)
	check(first.get_meta("growth_active") and other.get_meta("growth_active"), "关页、重开和读档后保持激活")
	var extended := find_label(app, "扩展天赋") as Button
	check(extended != null, "扩展天赋分页可见")
	extended.pressed.emit()
	await frames(8)
	check(app.find_child("Talent_bark", true, false) != null and find_label(app, "通关 G006") != null, "新节点与未来门槛可预览")
	await shot("03-扩展天赋.png", root)
	app.s4_menu.partner_growth(Callable())
	await frames(8)
	var spec := app.find_child("Specialty_healer", true, false) as Button
	check(spec != null and spec.disabled and "G100" in spec.text, "早期可见八名专精且不可购买")
	await shot("04-伙伴专精.png", root)
	app.show_levels()
	await frames(6)
	var next := app.find_child("GrowthMilestone", true, false) as Button
	check(next != null and "进度" in next.text, "选关页常驻显示下一项成长目标")
	await shot("05-选关成长目标.png", root)
	next.pressed.emit()
	await frames(8)
	check(find_label(app, "第三大区域") != null and find_label(app, "规划中") != null, "成长旅程标注未来规划")
	app.s4_menu.open_growth_garden()
	await frames(16)
	check(app.manage_open() and app.manage_center.page_id == "planting", "从旅程进入小院管理中心")
	check(find_label(app.manage_center, "生产设施") != null and find_label(app.manage_center, "G042") != null, "小院建设与自动收种门槛可见")
	app.manage_center.scroll.scroll_vertical = ceili(app.manage_center.scroll.get_v_scroll_bar().max_value)
	await frames(8)
	await shot("06-小院建设.png", app.manage_window)
	app.close_manage_center()
	if "--minimize" in args and DisplayServer.get_name() != "headless":
		var window: Window = app.companion_window
		var online: float = model.state.camp.online
		window.mode = Window.MODE_MINIMIZED
		await create_timer(1.25).timeout
		check(window.mode == Window.MODE_MINIMIZED and model.state.camp.online > online + .4, "Windows 最小化时小院模拟继续推进")
		window.mode = Window.MODE_WINDOWED
	app.switch_mode("main")
	model.state.battle.phase = "defeat"
	app.show_result()
	await frames(8)
	check(find_label(app, "本次获得 0 金币") != null and find_label(app, "查看成长") != null, "隔离档战败结果显示完成度、金币和成长入口")
	await shot("07-战败结算.png", root)
	app.queue_free()
	await frames(8)
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "images": images}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
