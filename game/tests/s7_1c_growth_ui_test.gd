extends "res://tests/s5_campaign_test.gd"

const TalentInput := preload("res://tests/s7_talent_input.gd")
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
	var tree = app.modal.find_child("TalentTree", true, false)
	var first: Button = tree.buttons.roots
	var other: Button = tree.buttons.watch
	var reachable: Button = tree.buttons.reach
	var locked: Button = tree.buttons.strike
	var spec: Button = tree.buttons.spec_healer
	var expected: Array = model.Growth.items().keys().filter(func(id): return model.Growth.items()[id].kind in ["talents", "partners"])
	check(tree.buttons.size() == expected.size() and expected.all(func(id): return id in tree.buttons),
		"天赋树包含全部基础、扩展天赋和伙伴专精")
	check(tree.map.size.x == tree.size.x and tree.garden.associations.size() == 8 and tree.garden.links.size() == 41
		and find_label(app.modal, "基础天赋") == null and find_label(app.modal, "扩展天赋") == null
		and app.modal.find_children("*", "LineEdit", true, false).is_empty()
		and app.modal.find_child("BuyTalent", true, false) == null, "全宽地图移除了分类、搜索和右栏，实线与虚线各用独立数据")
	check(not tree.tip.visible and tree.map.get_global_rect().encloses(first.get_global_rect().abs()),
		"默认全图显示且提示收起")
	await shot("01-天赋全图.png", root)

	TalentInput.move(root, TalentInput.center(other))
	await frames()
	check(tree.tip.visible and tree.tip.title.text == "守卫强化 · 守望" and tree.tip.effect.text == model.Growth.level("watch", 2).text
		and "G065" in tree.tip.gate.text and not tree.tip.prerequisite.visible, "悬停提示只显示当前待激活效果和条件")
	check("基础普通伤害 +15%" in tree.tip.total.text and "医师每次治疗 +1" in tree.tip.total.text
		and tree.tip.get_theme_stylebox("panel").bg_color.a < 1.0, "半透明提示底部显示累计已激活属性")
	check(first.get_meta("growth_active") and other.get_meta("growth_active") and other.get_meta("growth_selected"),
		"切换提示保留激活状态")
	var maxed := first.get_theme_stylebox("normal") as StyleBoxFlat
	var active := other.get_theme_stylebox("normal") as StyleBoxFlat
	var unopened := reachable.get_theme_stylebox("normal") as StyleBoxFlat
	var blocked := locked.get_theme_stylebox("normal") as StyleBoxFlat
	check(maxed.bg_color == active.bg_color and active.bg_color.is_equal_approx(Color("fffaf0")) and maxed.border_color != active.border_color,
		"已激活与满级共用亮白底，通过边框区分")
	check(unopened.bg_color == blocked.bg_color and blocked.bg_color.is_equal_approx(Color("e0dfc8")),
		"可激活与锁定的零级节点共用原底色")
	await shot("02-守望提示.png", root)

	var coins: int = model.state.profile.coins
	TalentInput.click(locked, true)
	await frames()
	check(tree.tip.visible and tree.tip.total.text == "尚未解锁" and "高枝" in tree.tip.prerequisite.text
		and tree.tip.prerequisite.get_theme_color("font_color") == tree.tip.INK_MUTED
		and model.state.profile.coins == coins, "锁定节点提示前置条件，双击无扣费")
	TalentInput.click(reachable)
	check(model.state.profile.coins == coins and model.Growth.rank(model.state.profile, "reach") == 0,
		"单击可激活天赋只查看")
	var point := TalentInput.center(reachable)
	var pan: Vector2 = tree.garden.position
	TalentInput.mouse_button(root, point, true)
	TalentInput.move(root, point + Vector2(105, 34), true)
	check(tree.dragging and not tree.tip.visible, "从节点按住拖动时隐藏提示")
	TalentInput.mouse_button(root, point + Vector2(105, 34), false)
	check(tree.garden.position.distance_to(pan) > 40.0 and model.state.profile.coins == coins,
		"拖动平移且无扣费")
	var zoom_before: float = tree.zoom
	point = TalentInput.center(tree.map)
	var location: Vector2 = (tree.map.get_global_transform_with_canvas().affine_inverse() * point - tree.garden.position) / zoom_before
	TalentInput.mouse_button(root, point, true, false, MOUSE_BUTTON_WHEEL_UP)
	var location_after: Vector2 = (tree.map.get_global_transform_with_canvas().affine_inverse() * point - tree.garden.position) / float(tree.zoom)
	check(tree.zoom > zoom_before and location.distance_to(location_after) < 0.01, "滚轮以鼠标为缩放中心")
	tree.reset_view()

	model.preview_growth_after = 130
	TalentInput.click(other, true)
	await frames()
	check(model.Growth.rank(model.state.profile, "watch") == 2 and model.state.profile.coins == coins - 9000
		and "还差" in tree.tip.price.text, "真实双击事件扣费一次，金币不足时显示差额")
	TalentInput.click(other, true)
	check(model.Growth.rank(model.state.profile, "watch") == 2 and model.state.profile.coins == coins - 9000,
		"已达成关卡条件但金币不足时双击仍无扣费")
	model.add_coins(30000)
	TalentInput.click(other, true)
	await frames()
	check(model.Growth.rank(model.state.profile, "watch") == 3 and not tree.tip.current.visible
		and "基础普通伤害 +15%" in tree.tip.total.text and "普通伤害 +2" in tree.tip.total.text
		and "医师每次治疗 +3" in tree.tip.total.text, "点满后只展示累计属性，百分比和固定值分别显示")
	model.add_coins(10000)
	TalentInput.click(spec, true)
	await frames()
	check(model.Growth.rank(model.state.profile, "spec_healer") == 1
		and "伙伴专精" in tree.tip.title.text and "G150" in tree.tip.gate.text
		and "急救治疗 +2" in tree.tip.total.text, "同一张图可以购买伙伴专精，虚线不新增前置")
	await shot("03-医师专精.png", root)

	app.close_modal()
	var store := Store.new()
	store.folder = "user://test_s7_1c_ui_roundtrip"
	check(store.save(model.state), "保存天赋树隔离快照 · " + store.error)
	var reloaded: Variant = store.load_state()
	check(reloaded is Dictionary and model.Growth.rank(reloaded.profile, "watch") == 3
		and model.Growth.rank(reloaded.profile, "spec_healer") == 1, "游戏存档恢复天赋和伙伴专精")
	if reloaded is Dictionary:
		model.state = reloaded
	model.state.settings.large_text = true
	app.refresh_text_size()
	app.s4_menu.talents(Callable(), "返回", "spec_healer")
	await frames(12)
	tree = app.modal.find_child("TalentTree", true, false)
	spec = tree.buttons.spec_healer
	check(tree.tip.visible and tree.tip.effect.get_theme_font_size("font_size") == 19
		and tree.map.get_global_rect().encloses(tree.tip.get_global_rect())
		and not tree.tip.get_global_rect().intersects(spec.get_global_rect()),
		"大字号长提示在地图内完整显示，避开选中节点")
	await shot("04-大字号专精.png", root)
	app.close_modal()
	model.state.settings.large_text = false
	model.preview_growth_after = 0
	app.refresh_text_size()
	app.s4_menu.growth_journey(Callable())
	await frames()
	var specialty_link := find_label(app.modal, "查看伙伴专精") as Button
	check(specialty_link != null, "成长旅程保留专精入口")
	specialty_link.pressed.emit()
	await frames(9)
	tree = app.modal.find_child("TalentTree", true, false)
	check(tree != null and tree.selected == "spec_bigmouth", "成长旅程直接定位统一地图中的专精")
	app.close_modal()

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
