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
		and "第 65 关" in tree.tip.gate.text and not tree.tip.prerequisite.visible, "悬停提示只显示当前待激活效果和条件")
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

	model.preview_growth_after = 140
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
		and "伙伴专精" in tree.tip.title.text and "第 210 关" in tree.tip.gate.text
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
	# The independent journey page has moved into real campaign nodes. Exercise
	# the replacement from the normal chapter screen instead of a model-only demo.
	model.state = model.fresh()
	profile_for(model, "G010")
	check(model.start_mission(false, "G010"), "open the first chapter finale in an isolated real battle")
	app.main_view.rebuild()
	var before_battle: Dictionary = model.state.battle.duplicate(true)
	var before_profile: Dictionary = model.state.profile.duplicate(true)
	app.show_levels()
	await frames(8)
	var first_goal := app.modal.find_child("CampaignGoal_G010", true, false) as Button
	check(first_goal != null and first_goal.visible, "同关目标从实际选关按钮打开")
	await shot("05-选关成长目标.png", root)
	if is_instance_valid(first_goal):
		first_goal.pressed.emit()
		await frames(8)
		check(find_label(app.modal, "规划中") == null and find_label(app.modal, "第三大区域") == null
			and find_label(app.modal, "隔离样板") == null, "真实节点详情无开发或规划字样")
		var garden := app.modal.find_child("CampaignGarden", true, false) as Button
		check(garden != null, "G010 的实际小院设施仍可从同关目标到达")
		check(model.state.profile.coins == before_profile.coins and model.state.battle == before_battle,
			"预览不出征、不改变战斗与金币")
		var back_key := InputEventKey.new()
		back_key.keycode = KEY_ESCAPE
		back_key.pressed = true
		root.push_input(back_key, true)
		await frames(8)
		first_goal = app.modal.find_child("CampaignGoal_G010", true, false) as Button
		var selector := app.modal.find_child("CampaignChapterSelector", true, false) as OptionButton
		check(app.modal_open and first_goal != null and selector != null and selector.selected == 0,
			"Esc 从目标详情返回原章")
		if DisplayServer.get_name() != "headless":
			check(first_goal != null and first_goal.has_focus(), "键盘焦点回到发起节点")
	app.close_modal()
	profile_for(model, "G140")
	check(model.start_mission(false, "G140"), "advance the isolated profile to companion specialization threshold")
	app.main_view.rebuild()
	app.show_levels()
	await frames(8)
	var spec_goal := app.modal.find_child("CampaignGoal_G140", true, false) as Button
	check(spec_goal != null, "unmet specialization is visible on the real next node")
	if is_instance_valid(spec_goal):
		var before_wallet: int = model.state.profile.coins
		spec_goal.pressed.emit()
		await frames(8)
		check(app.modal.find_child("CampaignGrowth_spec_bell", true, false) == null, "G140 不提前推荐尚未开放的铃铛专精")
		var jump := app.modal.find_child("CampaignGrowth_spec_healer", true, false) as Button
		check(jump != null, "节点能打开指定医师专精，而不是默认大嘴")
		if is_instance_valid(jump):
			jump.pressed.emit()
			await frames(9)
			tree = app.modal.find_child("TalentTree", true, false)
			check(tree != null and tree.selected == "spec_healer", "节点直接定位医师专精")
			check(model.state.profile.coins == before_wallet and model.Growth.rank(model.state.profile, "spec_healer") == 0,
				"查看未来专精不扣款或学习")
	app.close_modal()
	profile_for(model, "G290")
	check(model.start_mission(false, "G290"), "铃铛专精的独立成长节点")
	app.main_view.rebuild()
	app.show_levels()
	await frames(8)
	var bell_goal := app.modal.find_child("CampaignGoal_G290", true, false) as Button
	check(bell_goal != null, "第 290 关预告铃铛的三星专精")
	if is_instance_valid(bell_goal):
		var wallet: int = model.state.profile.coins
		bell_goal.pressed.emit()
		await frames(8)
		var bell_jump := app.modal.find_child("CampaignGrowth_spec_bell", true, false) as Button
		check(bell_jump != null, "铃铛单独开放的专精可预览")
		if is_instance_valid(bell_jump):
			bell_jump.pressed.emit()
			await frames(9)
			tree = app.modal.find_child("TalentTree", true, false)
			check(tree != null and tree.selected == "spec_bell" and "第 290 关" in tree.tip.ranks[13].text, "直接定位铃铛专精及首通门槛")
			check(model.state.profile.coins == wallet and model.Growth.rank(model.state.profile, "spec_bell") == 0, "预览不购买")
	app.close_modal()
	# The safe existing route to the garden remains available outside combat.
	check(app.s4_menu.can_open_growth_garden(), "准备阶段可前往小院建设")
	app.s4_menu.open_growth_garden()
	await frames(16)
	check(app.manage_open() and app.manage_center.page_id == "planting", "成长入口仍进入小院管理中心")
	check(find_label(app.manage_center, "生产设施") != null, "小院建设信息可见")
	if app.manage_open():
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
	var defeat_wallet: int = model.state.profile.coins
	model.state.battle.phase = "defeat"
	app.show_result()
	await frames(8)
	check(model.state.profile.coins == defeat_wallet and find_label(app, "战败金币") == null
		and find_label(app, "查看成长") != null and find_label(app, "重新开始本关") != null,
		"战败不发金币，保留成长与重新布阵入口")
	await shot("07-战败结算.png", root)
	app.queue_free()
	await frames(8)
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "images": images}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
