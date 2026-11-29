extends SceneTree
## 第二阶段 UI 重构的自动化验收：导航层级、守卫卡状态、战斗控制栏、
## 游乐园分类与大字号/缩放下不越界。视觉截图由 ui_redesign_shot.gd 负责。

const App = preload("res://scenes/garden_guard/app.tscn")
const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")

var app: Node
var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func find_button(node: Node, needle: String) -> Button:
	for child in node.find_children("*", "Button", true, false):
		if needle in child.text:
			return child
	return null

func find_text(node: Node, needle: String) -> Control:
	for child in node.find_children("*", "Label", true, false):
		if needle in child.text:
			return child
	return null

func card(actor: String) -> Button:
	for button in app.main_view.guard_buttons:
		if button.actor_id == actor:
			return button
	return null

func style(control: Control, state: String) -> StyleBoxFlat:
	return control.get_theme_stylebox(state) as StyleBoxFlat

func expected_count(name: String) -> int:
	match name:
		"全部游戏":
			return Registry.entries().size()
		"闯关挑战":
			return Registry.entries().filter(func(entry): return bool(entry.get("levels", false))).size()
		"分数挑战":
			return Registry.entries().filter(func(entry): return bool(entry.get("high_score", false))).size()
		"金币娱乐":
			return Registry.entries().filter(func(entry): return entry.economy == "session_entertainment").size()
		"卡片收藏":
			return Registry.entries().filter(func(entry): return entry.economy == "purchase" or entry.handler == "open_card_cabinet").size()
	return 0

func hub_tab(label: String) -> Button:
	for child in app.arcade_hub.find_children("*", "Button", true, false):
		if child.text == label:
			return child
	return null

func nav_buttons(view: Control) -> Array[Button]:
	var names := ["LevelPlaque", "GardenModeButton", "PetModeButton", "TypingModeButton",
		"CosmeticShopButton", "TalentButton", "ArcadeMenuButton", "SettingsButton", "MainHelpButton"]
	var result: Array[Button] = []
	for name in names:
		var node := view.get_node_or_null(name) as Button
		if node != null:
			result.append(node)
	return result

func run() -> void:
	app = App.instantiate()
	app.store.folder = "user://ui_redesign_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	var view: Control = app.main_view
	var battle: Dictionary = app.model.state.battle
	var sidebar: VBoxContainer = view.find_child("BattleSidebar", true, false)

	# 顶部导航：层级、顺序与不重叠
	var arcade: Button = view.get_node("ArcadeMenuButton")
	var help: Button = view.get_node("MainHelpButton")
	var shop: Button = view.get_node("CosmeticShopButton")
	var talents: Button = view.get_node("TalentButton")
	var settings: Button = view.get_node("SettingsButton")
	check(arcade != null and help != null and shop != null and talents != null and settings != null, "全局导航入口齐全")
	check(shop.position.y == talents.position.y and shop.get_global_rect().end.x < talents.position.x, "成长功能组同排且顺序稳定")
	check(arcade.get_global_rect().size.x > help.get_global_rect().size.x * 3.0
		and arcade.get_global_rect().size.y > settings.get_global_rect().size.y, "游乐园入口权重高于次级功能")
	check(arcade.icon != null and arcade.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT, "游乐园入口带原创手柄图标")
	check(help.get_global_rect().end.x == 1256 and help.get_global_rect().size.x <= 36, "帮助留在次级角落不抢焦点")
	var buttons := nav_buttons(view)
	for i in range(buttons.size()):
		for j in range(i + 1, buttons.size()):
			check(not buttons[i].get_global_rect().intersects(buttons[j].get_global_rect()),
				"导航按钮不重叠: " + buttons[i].name + " / " + buttons[j].name)
	var level_name: Label = view.find_child("LevelName", true, false)
	var level_chapter: Label = view.find_child("LevelChapter", true, false)
	check(level_name != null and level_name.text.length() > 0
		and level_chapter != null and level_chapter.text.contains("章"), "章节与关卡信息独立展示")
	check(view.hud.get_global_rect().end.x <= 1256, "伙伴数量不越出章节牌")
	var progress: Label = view.find_child("LevelProgress", true, false)
	var progress_before: String = progress.text
	if not "G002" in app.model.state.profile.cleared:
		app.model.state.profile.cleared.append("G002")
		view.refresh()
		check(progress.text != progress_before, "章节进度随通关数刷新")
		app.model.state.profile.cleared.erase("G002")
		view.refresh()

	# 战场与侧栏：几何关系不变
	check(sidebar.get_global_rect().end.y == view.board.get_global_rect().end.y
		and sidebar.get_global_rect().end.x == view.start.get_global_rect().end.x, "侧栏与战场、主按钮同边")
	check(view.board.size == Vector2(960, 540), "主战场保持 960×540 逻辑空间")

	# 守卫卡：数量、内容与状态
	check(view.guard_buttons.size() == 8, "八个守卫全部在册")
	for button in view.guard_buttons:
		check(button.get_node_or_null("RecruitCost") is Label and button.get_node_or_null("RecruitDetails") is Label,
			"守卫卡保留费用与定位: " + button.actor_id)
		check(button.size.x >= 120 and button.size.y >= 60, "守卫卡可容纳头像与文字: " + button.actor_id)
	var bigmouth := card("bigmouth")
	var locked_card: Button = null
	for button in view.guard_buttons:
		if button.disabled:
			locked_card = button
			break
	check(locked_card != null, "存在未解锁卡用于状态对照")
	battle.food = 0
	view.refresh()
	await frames(2)
	check(bigmouth != null and style(bigmouth, "normal").bg_color != style(locked_card, "normal").bg_color,
		"缺粮与未解锁使用不同底色")
	check(bigmouth.get_node("RecruitCost").get_theme_color("font_color") == Kit.DANGER, "缺粮费用使用警告色")
	battle.food = 12
	view.refresh()
	check(bigmouth != null and view.select_recruit("bigmouth"), "可招募卡进入携带状态")
	await frames(2)
	check(style(bigmouth, "normal").border_width_left == 2 and style(bigmouth, "normal").border_color == Kit.LEAF,
		"选中卡使用更粗的绿色描边")
	view.cancel_drag()
	view.refresh()
	battle.phase = "battle"
	view.refresh()
	await frames(2)
	var roster_tag: Label = view.find_child("RosterPhaseTag", true, false)
	check(roster_tag.text.contains("战斗中"), "战斗中守卫营帐显示不可招募")
	check(style(bigmouth, "normal").bg_color != style(bigmouth, "hover").bg_color, "战斗态仍保留悬停反馈")
	battle.phase = "prep"
	view.refresh()
	check(roster_tag.text.contains("备战"), "准备期恢复可招募状态")

	# 战斗控制栏
	check(view.tool_buttons.size() == 2 and view.skill_names.size() == 2 and view.skill_states.size() == 2, "两个主动技能槽完整")
	check(view.start.get_global_rect().size.x > view.speed_button.get_global_rect().size.x * 2.0, "开始守护是独立尺寸的主行动")
	battle.phase = "battle"
	battle.commands_left = 0
	view.refresh()
	check(view.skill_states[0].text.contains("用完"), "技能次数用尽有明确文案")
	battle.commands_left = 2
	battle.phase = "prep"
	view.refresh()
	check(view.skill_states[0].text.contains("开战"), "备战期技能说明可用时机")

	# 游乐园大厅
	app.open_arcade_hub()
	await frames(8)
	var hub: Control = app.arcade_hub
	check(app.arcade_hub_open and hub.visible and not app.small_mode(), "大厅占满主窗口")
	check(hub.back.has_focus(), "进入大厅后返回按钮接住键盘焦点")
	check(hub.find_child("ArcadeTabs", true, false).get_child_count() == 6, "六个分类入口")
	check(hub.hero_row == null and hub.find_child("ArcadeHero", true, false) == null, "大厅不再保留主推大区")
	check(hub.grid != null and hub.grid.get_child_count() == Registry.entries().size(), "全部游戏按注册表生成")
	for entry in Registry.entries():
		var hit: Button = hub.find_child("Arcade_" + str(entry.id), true, false)
		check(hit != null and not hit.disabled, "每款游戏可直接进入: " + str(entry.id))
	for child in hub.grid.get_children():
		check(absf(child.size.x / maxf(1.0, child.size.y) - 2.51) < .06, "摊位封面统一为宽幅招牌")
	check(hub.find_child("Arcade_play_slots", true, false).get_parent().find_child("CardMeta", true, false).text.find("可续玩") < 0,
		"不保存进度的机台不显示续玩标签")
	check(hub.find_child("Arcade_play_pea", true, false).get_parent().find_child("CardMeta", true, false).text.find("可续玩") >= 0,
		"可恢复的活动显示续玩标签")
	app.model.state.camp.breakout_checkpoint = 4
	hub.select_filter("全部游戏")
	await frames(4)
	var ball_card: Control = hub.find_child("ArcadeCard_play_ball", true, false)
	var resume_hits: Array = ball_card.find_children("*", "Button", true, false).filter(func(button): return "续玩" in button.text)
	check(resume_hits.size() == 1, "有真实检查点时提供续玩入口")
	app.model.state.camp.erase("breakout_checkpoint")

	for label in ["闯关挑战", "分数挑战", "金币娱乐", "卡片收藏"]:
		var tab := hub_tab(label)
		check(tab != null, "分类入口存在: " + label)
		if tab != null:
			tab.pressed.emit()
			await frames(4)
			check(hub.filter == label and hub.grid != null and hub.grid.get_child_count() == expected_count(label),
				"分类数量与注册信息一致: " + label)
	var recent_tab := hub_tab("最近游玩")
	recent_tab.pressed.emit()
	await frames(4)
	check(hub.grid == null and find_text(hub, "还没有游玩记录") != null, "最近游玩为空时给出真实空状态")
	hub._remember("play_pea")
	hub.select_filter("最近游玩")
	await frames(4)
	check(hub.grid != null and hub.grid.get_child_count() == 1, "本次会话游玩后出现最近记录")
	hub.select_filter("全部游戏")
	await frames(4)

	# 悬停与减少动态
	var hover_card: Control = hub.find_child("ArcadeCard_play_bubble", true, false)
	var hover_hit: Button = hover_card.find_child("Arcade_play_bubble", true, false)
	hover_hit.mouse_entered.emit()
	await create_timer(.22).timeout
	check(hover_card.scale.x > 1.001, "悬停有轻微提升")
	app.model.state.settings.reduced_motion = true
	hover_hit.mouse_exited.emit()
	await frames(2)
	check(hover_card.scale == Vector2.ONE, "减少动态时悬停即时复位")
	app.model.state.settings.reduced_motion = false

	# 主窗口缩放与大厅逻辑尺寸
	for extent in [Vector2i(960, 540), Vector2i(1600, 900), Vector2i(1280, 720)]:
		root.size = extent
		await frames(6)
		check(hub.size == Vector2(1280, 720), "大厅保持 1280×720 逻辑画布: " + str(extent))
	app.close_arcade_hub()
	await frames(4)
	check(not app.arcade_hub_open and view.visible, "退出大厅恢复主线")
	check(view.get_node("ArcadeMenuButton").has_focus(), "退出大厅把焦点还给游乐园入口")

	# 大字号：侧栏不越界、卡片文字不溢出
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	await frames(8)
	view = app.main_view
	sidebar = view.find_child("BattleSidebar", true, false)
	check(sidebar.get_global_rect().end.y <= view.board.get_global_rect().end.y, "大字号侧栏不越过战场底边")
	check(sidebar.get_combined_minimum_size().y <= 540, "大字号侧栏最小高度仍在画布内")
	for button in view.guard_buttons:
		var detail: Label = button.get_node("RecruitDetails")
		check(detail.position.x + detail.get_minimum_size().x <= button.size.x + .5, "大字号定位文字不溢出: " + button.actor_id)
	check(view.get_node("ArcadeMenuButton").get_global_rect().end.x <= 1268, "大字号导航不越界")
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	await frames(4)

	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures}, "\t"))
	print("S5 UI redesign: %d assertions, %d failures" % [assertions, failures.size()])
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
