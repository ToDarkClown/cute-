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

func has_card_skin(control: Control, state: String, skin: String) -> bool:
	if control == null:
		return false
	var box := control.get_theme_stylebox(state) as StyleBoxTexture
	return box != null and box.texture != null and box.texture == Kit.Journal.texture(skin)

func expected_count(name: String) -> int:
	match name:
		"全部游戏":
			return Registry.entries().size()
		"闯关挑战":
			return Registry.entries().filter(func(entry): return bool(entry.get("levels", false))).size()
		"分数挑战":
			return Registry.entries().filter(func(entry): return bool(entry.get("high_score", false))).size()
		"金币娱乐":
			return Registry.entries().filter(func(entry): return entry.economy == "coin_wager").size()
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
	var pad_visible := false
	for icon in arcade.find_children("*", "TextureRect", true, false):
		if icon.texture != null and icon.texture == Kit.Journal.texture("color/gamepad"):
			var bounds: Rect2 = icon.get_global_rect()
			pad_visible = icon.is_visible_in_tree() and bounds.has_area() and arcade.get_global_rect().encloses(bounds) and bounds.end.x < arcade.get_global_rect().get_center().x
	check(pad_visible, "游乐园入口左侧显示手柄图标")
	var help_rect := help.get_global_rect()
	check(help_rect.end.x >= 1256 and help_rect.end.x <= 1280 and help_rect.size.x <= 40 and help_rect.position.y <= 24, "帮助留在次级角落不抢焦点")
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
	check(has_card_skin(bigmouth, "normal", "panel_card") and has_card_skin(locked_card, "disabled", "panel_card_locked")
		and view.recruit_glyphs.bigmouth.kind == "short" and view.recruit_glyphs[locked_card.actor_id].kind == "lock",
		"缺粮与未解锁使用不同卡面和标记")
	check(bigmouth.get_node("RecruitCost").get_theme_color("font_color") == Kit.DANGER, "缺粮费用使用警告色")
	battle.food = 12
	view.refresh()
	check(bigmouth != null and view.select_recruit("bigmouth"), "可招募卡进入携带状态")
	await frames(2)
	check(has_card_skin(bigmouth, "normal", "panel_card_selected") and view.recruit_glyphs.bigmouth.kind == "check",
		"选中卡显示选中卡面和勾选标记")
	view.cancel_drag()
	view.refresh()
	battle.phase = "battle"
	view.refresh()
	await frames(2)
	var roster_tag: Label = view.find_child("RosterPhaseTag", true, false)
	check(roster_tag.text.contains("战斗中"), "战斗中守卫营帐显示不可招募")
	check(has_card_skin(bigmouth, "normal", "panel_card") and has_card_skin(bigmouth, "hover", "panel_card_hover"), "战斗态仍保留悬停反馈")
	battle.phase = "prep"
	view.refresh()
	check(roster_tag.text.contains("备战"), "准备期恢复可招募状态")

	# 战斗控制栏
	check(view.tool_buttons.size() == 2 and view.skill_names.size() == 2 and view.skill_states.size() == 2, "两个主动技能槽完整")
	check(view.start.get_global_rect().size.x > view.speed_button.get_global_rect().size.x * 2.0, "开始守护是独立尺寸的主行动")
	# The first mission gates tools. Exercise both the real gate and the unlocked captions.
	var locked_tools: Array = battle.campaign_systems.locked_tools
	check(battle.tools[0] in locked_tools and view.skill_states[0].text.contains("开放"), "首关显示技能解锁条件")
	var commands_before: int = battle.commands_left
	battle.campaign_systems.locked_tools = []
	battle.phase = "battle"
	battle.commands_left = 0
	view.refresh()
	check(view.skill_states[0].text.contains("用完"), "技能次数用尽有明确文案")
	battle.commands_left = 2
	battle.phase = "prep"
	view.refresh()
	check(view.skill_states[0].text.contains("开战"), "备战期技能说明可用时机")
	battle.campaign_systems.locked_tools = locked_tools
	battle.commands_left = commands_before
	view.refresh()

	# 游乐园大厅
	app.open_arcade_hub()
	await frames(8)
	var hub: Control = app.arcade_hub
	check(app.arcade_hub_open and hub.visible and not app.small_mode(), "大厅占满主窗口")
	check(hub.back.has_focus(), "进入大厅后返回按钮接住键盘焦点")
	check(hub.find_child("ArcadeTabs", true, false) == null, "分类页签已合并，首屏直接选游戏")
	check(hub.hero_row != null and hub.find_child("ArcadeHero", true, false) != null, "保留主推大区")
	var hero: Control = hub.stalls["play_bubble"]
	var side: Control = hub.stalls["play_fruit"]
	var tile: Control = hub.stalls["play_slots"]
	check(hub.stalls.size() == Registry.entries().size(), "九款游戏都有卡片")
	check(hero.size.x * hero.size.y > side.size.x * side.size.y * 1.8 and hero.size.y > side.size.y * 1.8,
		"主推荐面积明显大于次推荐")
	check(side.size.y < tile.size.y and side.size.x > tile.size.x, "次推荐与普通位尺寸不同")
	check(absf(tile.size.x / tile.size.y - 2.82) < .06, "普通位是紧凑横卡")
	check(hub.grid != null and hub.grid.get_child_count() == 6, "更多游乐项目固定六个")
	check(hub.grid.get_child_count() + hub.hero_row.get_child_count() == Registry.entries().size(),
		"九个入口无重复无遗漏")
	for entry in Registry.entries():
		var hit: Button = hub.find_child("Arcade_" + str(entry.id), true, false)
		check(hit != null and not hit.disabled, "每款游戏可直接进入: " + str(entry.id))
	for id in hub.stalls:
		var card = hub.stalls[id]
		if card.kind == "tile":
			check(not card.meta_text.contains("可续玩"), "普通位不再重复续玩标签: " + str(id))
	app.model.state.camp.breakout_checkpoint = 4
	hub._refresh_cards()
	await frames(2)
	var ball_card: Control = hub.find_child("ArcadeCard_play_ball", true, false)
	var resume_hits: Array = ball_card.find_children("*", "Button", true, false).filter(func(button): return "续玩" in button.text)
	check(resume_hits.size() == 1, "有真实检查点时提供续玩入口")
	app.model.state.camp.erase("breakout_checkpoint")
	hub._remember("play_pea")
	hub._update_recent()
	check(hub.recent_chip.visible and hub.recent_name.text == str(Registry.game("play_pea").title),
		"最近游玩收进顶栏，不占内容区")

	# 悬停与减少动态
	var hover_card: Control = hub.stalls["play_bubble"]
	var hover_hit: Button = hover_card.action
	hover_hit.mouse_entered.emit()
	await create_timer(.24).timeout
	check(hover_card.hovered_now and hover_card.hover > .5, "悬停有边缘高亮与局部反馈")
	app.model.state.settings.reduced_motion = true
	hover_hit.mouse_exited.emit()
	await frames(2)
	check(not hover_card.hovered_now and hover_card.hover == 0.0, "减少动态时悬停即时复位")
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
