extends SceneTree
## 真实 AppScene，隔离档内构造主线进度。禁止键盘钩子，只收本窗口注入事件和视口截图。
const Scene = preload("res://scenes/garden_guard/app.tscn")
const Discovery = preload("res://scripts/garden_guard/s7_campaign_discovery.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var app: Node
var assertions := 0
var failures := []
var folder := ""
var pictures := []
var evidence := []
var render := false
var fresh := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func frames(n := 4) -> void:
	for i in n:
		await process_frame

func get_button(key: String) -> Button:
	return app.modal.find_child(key, true, false) as Button

func hit(key: String, lock := false) -> void:
	var button := get_button(key)
	check(button != null and button.is_visible_in_tree(), key + " visible")
	if button == null:
		return
	check(button.disabled == lock, key + " availability")
	await press(button)
	await frames()

func press(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = Vector2.ONE
	root.push_input(motion, true)
	if not button.disabled:
		check(button.is_hovered(), str(button.name) + " mouse reachable")
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.global_position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.pressed = pressed
		root.push_input(e, true)
	await frames(3)

func keypress(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = pressed
		root.push_input(e, true)
	await frames(6)

func back(expected: String) -> void:
	await keypress(KEY_ESCAPE)
	check(app.modal_open and get_button(expected) != null and root.gui_get_focus_owner() == get_button(expected), "restore " + expected)

func text_of(node: Node) -> String:
	var out := ""
	if node is Label or node is Button:
		out = node.text + "\n" + node.tooltip_text + "\n"
	for child in node.get_children():
		out += text_of(child)
	return out

func snap(name: String) -> void:
	var box: Control = app.active_box
	check(box != null and app.modal.get_global_rect().grow(1).encloses(box.get_global_rect()), name + " modal fits")
	if box == null:
		return
	check(box.get_global_rect().grow(1).encloses(app.modal_actions.get_global_rect()), name + " actions fit: " + str(box.get_global_rect()) + " actions: " + str(app.modal_actions.get_global_rect()))
	var grid: Control = app.modal.find_child("CampaignGrid", true, false)
	if grid != null:
		check(app.content_scroll.get_global_rect().grow(1).encloses(grid.get_global_rect()), name + " two complete map rows")
		var cards := grid.find_children("CampaignLevel_*", "Button", true, false)
		check(grid.get_child_count() == 2 and cards.size() == 10, name + " two five-level blocks")
		check("地图编辑器" not in text_of(app.modal_actions), name + " 无玩家编辑入口")
		var advanced := get_button("CampaignAdvanced")
		check(advanced != null and "重打当前关" in advanced.tooltip_text and "补给" in advanced.tooltip_text, name + " 高级出征解释重开条件")
		var text := text_of(app.content_body)
		for internal in ["G00", "G01", "G04", "G05", "G1", "G2", "G300", "S7-", "规划", "样板", "成长旅程"]:
			check(internal not in text, name + " no " + internal)
		for card in cards:
			check(card.get_global_rect().size.x > 195 and card.get_global_rect().size.y > 152, name + " thumbnail readable")
			check(card.get_global_rect().grow(1).encloses(card.get_child(1).get_global_rect()), name + " thumbnail visible")
			var thumb = card.get_child(1)
			check(thumb.name == "CampaignMap" and thumb.mouse_filter == Control.MOUSE_FILTER_IGNORE
					and card.name == "CampaignLevel_" + thumb.level.id, name + " 预览对应真实关卡且不阻挡点选")
			var title: Label = card.get_child(0)
			var mark: TextureRect = card.get_child(3)
			check(title.get_rect().end.x <= mark.position.x - 3 and card.tooltip_text.begins_with(title.text), name + " title clear of marker " + title.text)
		for label in app.modal.find_children("CampaignGoalTitle", "Label", true, false) + app.modal.find_children("CampaignGoalDistance", "Label", true, false):
			var font: Font = label.get_theme_font("font")
			check(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x + 1, name + " full goal " + label.text)
	evidence.append({"name": name, "body": str(app.content_body.size), "scroll": str(app.content_scroll.size), "grid": str(grid.get_rect()) if grid else "", "chapter": app.campaign_view.chapter})
	if not render:
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	# 启用真实根视口；文件名和报告同时保留取图时尺寸。
	var file := "%s_%dx%d.png" % [name, image.get_width(), image.get_height()]
	check(image.save_png(folder.path_join(file)) == OK, "capture " + file)
	pictures.append(file)

func progress(done: int, index: int, large := false) -> Dictionary:
	var m = app.model
	app.close_modal()
	m.state.profile = fresh.duplicate(true)
	m.state.profile.cleared = m.campaign.ordered_ids.slice(0, done)
	m.install_campaign_recruits(m.state.profile)
	m.state.settings.large_text = large
	m.state.settings.reduced_motion = large
	var copy := snapshot()
	app.campaign_view.show_chapter(index)
	await frames(7)
	return copy

func snapshot() -> Dictionary:
	var s: Dictionary = app.model.state
	return {"battle": s.battle.duplicate(true), "profile": s.profile.duplicate(true), "paused": app.paused,
		"selected": app.main_view.selected, "speed": s.battle.get("speed", 1)}

func goals() -> Array:
	var strip: Node = app.modal.find_child("CampaignGoals", true, false)
	var nodes := []
	if strip != null:
		for node in strip.get_children():
			if node.has_meta("gate"):
				nodes.append(node.get_meta("gate"))
	return nodes

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or "--test-user" not in args:
		quit(2)
		return
	var report := args[0]
	render = DisplayServer.get_name() != "headless"
	folder = report.get_base_dir().path_join("shots")
	DirAccess.make_dir_recursive_absolute(folder)
	app = Scene.instantiate()
	app.store.folder = "user://s75_campaign_promise_%s" % Time.get_ticks_msec()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(15)
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null, "input hooks off")
	# 只冻结驱动模拟/存盘的时钟，UI 仍走 AppScene、真实按钮和根窗口事件。
	app.set_process(false)
	app.clear_notice()
	app.resource_badge("金币", -5000)
	check(app.resource_badges.get_child_count() > 0, "test residual charge before opening")
	app.model.state.profile.achievement_tips.clear()
	fresh = app.model.state.profile.duplicate(true)
	await press(app.main_view.get_node("LevelPlaque"))
	await frames(6)
	check(app.resource_badges.get_child_count() == 0, "old charge does not cover goals")
	await snap("01-new")
	check(goals() == ["G002", "G003", "G005"], "A01 initial")
	if get_button("CampaignGoal_G003") != null:
		await navigation()
		await regions()
		await chapters()
		await sizes()
		await cancel_deployment()
	app.close_modal()
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null, "no input workers after all previews")
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "shots": pictures, "evidence": evidence}, "  "))
	output.close()
	print("Campaign preview checks ", assertions, " errors ", failures.size(), " captured ", pictures.size())
	app.queue_free()
	await frames()
	quit(0 if failures.is_empty() else 1)

func navigation() -> void:
	var before := snapshot()
	app.resource_badge("金币", 40)
	await hit("CampaignGoal_G003")
	check(app.resource_badges.get_child_count() == 0, "old float does not cover detail")
	var detail := text_of(app.content_body)
	check("萝卜汤" in detail and "长颈" in detail, "A01 skill + longneck")
	await hit("CampaignGuard_longneck")
	check(app.content_body.name == "GuardPreviewPage", "A02 pre-G003 longneck preview")
	await back("CampaignGuard_longneck")
	await snap("02-multi")
	await back("CampaignGoal_G003")
	check(snapshot() == before, "A02 multi preview no writes")
	before = await progress(2, 0)
	await snap("02-first-ten")
	check(before == snapshot(), "选关预览不改变前两关的完成状态")
	before = await progress(3, 0)
	check(goals() == ["G005", "G006", "G007"], "A01 cleared three")
	await hit("CampaignNext")
	check(app.campaign_view.chapter == 1 and goals() == ["G005", "G006", "G007"], "A02 page independent")
	await hit("CampaignLevel_G011", true)
	check(app.campaign_view.chapter == 1 and snapshot() == before, "B03 locked card no transition")
	await snap("03-second-group")
	await hit("CampaignGoal_G005")
	check("盛夏溪谷" in text_of(app.content_body), "A02 summer preview after G005")
	await back("CampaignGoal_G005")
	check(app.campaign_view.chapter == 1 and before == snapshot(), "A02 preview restores origin")
	await hit("CampaignGoal_G006")
	check("第三块" in text_of(app.content_body) and "硬皮" in text_of(app.content_body), "A01 plot + talent")
	await snap("04-plot-talent")
	var buttons: Array = app.modal.find_children("CampaignGrowth_*", "Button", true, false)
	check(not buttons.is_empty(), "talents target available")
	if not buttons.is_empty():
		var key := str(buttons[0].name)
		await hit(key)
		await back(key)
	await back("CampaignGoal_G006")
	await hit("CampaignRecentReports")
	await snap("05-history-empty")
	await back("CampaignRecentReports")
	check(before == snapshot() and app.campaign_view.chapter == 1, "A09 history empty return")
	await hit("CampaignPrevious")
	check(app.campaign_view.chapter == 0, "previous chapter")
	before = await progress(9, 0)
	await hit("CampaignGoal_G010")
	var text := text_of(app.content_body)
	check("滴灌" in text and "天赋" in text and "里程碑" in text, "A01 milestone + garden + talent")
	check(get_button("CampaignGarden") != null, "A02 safe garden link")
	await snap("06-first-finale")
	await hit("CampaignViewChapter")
	var price := text_of(app.content_body)
	check("1,600" in price and "2,000" in price and "3,600" in price and "550" in price, "B02 authoritative first quote")
	await snap("07-first-quote")
	await back("CampaignViewChapter")
	await back("CampaignGoal_G010")
	check(before == snapshot(), "B02 uncommitted chapter preview read-only")
	before = await progress(10, 0)
	# G010 is the milestone on the first complete ten-card sheet.
	await hit("CampaignChapterEnd")
	text = text_of(app.content_body)
	check("550" in text and "2,000" not in text and "3,600" not in text, "B02 replay not first-clear")
	await back("CampaignChapterEnd")
	check(before == snapshot(), "preview replay read only")

func regions() -> void:
	var before := await progress(4, 0)
	await hit("CampaignGoal_G005")
	await hit("CampaignViewRegion")
	check("盛夏溪谷" in text_of(app.content_body) and "第 5 关" in text_of(app.content_body), "B03 cross region gate")
	await back("CampaignViewRegion")
	await back("CampaignGoal_G005")
	await hit("CampaignRegion")
	var rows: Array = app.model.campaign.journey_pages
	var seen := {}
	for row in rows:
		if row.region in seen:
			continue
		seen[row.region] = true
		var key := "CampaignRegion_" + str(row.region)
		await hit(key)
		var vista: Variant = app.modal.find_child("CampaignVista", true, false)
		check(vista != null and vista.style.name == row.region_name and vista.images.ground != null and vista.images.land != null, key + " scene")
		check(vista != null and vista.images.size() <= 6, key + " bounded image count")
		check(app.modal.find_children("CampaignVista", "Control", true, false).size() == 1, key + " one preview")
		var prerequisite: Variant = row.levels[0].unlock_after
		var condition: Label = app.modal.find_child("CampaignRegionCondition", true, false)
		var expected := "第 %d 关" % (int(app.model.campaign.positions.get(prerequisite, -1)) + 1) if prerequisite else "起始区域"
		check(condition != null and expected in condition.text, key + " real gate")
		await snap("08-" + row.region)
	check(seen.size() == 6, "B03 all regions")
	await back("CampaignRegion")
	check(before == snapshot() and app.campaign_view.page_index == 0, "B03 returns exact visit page")
	await hit("CampaignRegion")
	await hit("CampaignRegion_region-06")
	await hit("CampaignRegionChapter_visit-G296")
	check(app.campaign_view.chapter == 29, "B03 preview chapter navigation")
	await hit("CampaignLevel_G300", true)
	check(before == snapshot() and app.campaign_view.chapter == 29, "B03 remote preview no entry")

func chapters() -> void:
	var before := await progress(185, 18)
	check(goals().front() == "G190", "A01 late milestone")
	await snap("09-late")
	var keys := ["iron_shell", "furrow_ram", "bramble_caller", "lantern_warden", "frost_ram", "root_caller"]
	var count := 0
	for row in app.model.campaign.chapter_rows:
		var end: Dictionary = app.model.campaign.level(row.levels.back().id)
		var preview := Discovery.visitor(app.model, end)
		var config: Dictionary = end.get("mechanics", {}).get("boss", {})
		if config.is_empty():
			check(not preview.get("boss", false), end.id + " no fake boss")
			continue
		check(preview.get("boss", false) and preview.actor == config.id and preview.actor in keys, end.id + " confirmed boss")
		var test := end.duplicate(true)
		for wave in test.waves:
			for spawn in wave.spawns:
				if spawn.get("boss", false):
					spawn["chance"] = .5
		check(not Discovery.visitor(app.model, test).get("boss", false), end.id + " optional boss omitted")
		count += 1
		app.campaign_view.show_chapter(app.model.campaign.chapter_index(end.id))
		await frames(5)
		await snap("10-map-" + str(row.region))
		await hit("CampaignChapterEnd")
		check(preview.title in text_of(app.content_body), end.id + " portrait heading")
		await snap("10-boss-" + str(count))
		await back("CampaignChapterEnd")
	check(count == 6 and before == snapshot(), "C02 all bosses no mutation")
	before = await progress(299, 29)
	check(goals() == ["G300"], "A11 one true target")
	await snap("11-final-gate")
	await hit("CampaignGoal_G300")
	await back("CampaignGoal_G300")
	before = await progress(300, 29)
	check(goals().is_empty() and get_button("CampaignNext").disabled and not get_button("CampaignLevel_G300").disabled, "A11 no fake target")
	await snap("12-complete")
	await hit("CampaignPrevious")
	check(goals().is_empty() and before == snapshot(), "A11 complete replay browser")
	await hit("CampaignNext")
	await hit("CampaignLevel_G300")
	check(get_button("S72BeginDeployment") != null, "deployment brief retained")
	await back("CampaignLevel_G300")
	check(before == snapshot(), "return from briefing no implicit mission")

func cancel_deployment() -> void:
	await progress(300, 0)
	var battle: Dictionary = app.model.state.battle
	check(battle.level == "G001" and app.model.place("bigmouth", 0), "A12 deploy a real guard before changing chapters")
	var before := snapshot()
	for gate in ["G002", "G300"]:
		var index: int = app.model.campaign.chapter_index(gate)
		var key := "CampaignLevel_" + str(gate)
		app.campaign_view.show_chapter(index)
		await frames(6)
		await hit(key)
		if gate == "G300":
			await hit("S72BeginDeployment")
		check("将丢弃本关布阵和波次进度" in text_of(app.content_body) and is_same(battle, app.model.state.battle), gate + " real confirmation")
		if gate == "G002":
			await back(key)
		else:
			var cancel: Button = app.modal_actions.get_child(1)
			check(cancel.text == "取消", "A12 explicit cancel")
			await press(cancel)
			await frames(4)
		check(app.modal_open and get_button(key) != null and root.gui_get_focus_owner() == get_button(key) and app.campaign_view.chapter == index, gate + " cancel restores chapter and focus")
		check(is_same(battle, app.model.state.battle) and before == snapshot(), gate + " cancel does not consume deployment")
	app.campaign_view.show_chapter(0)
	await frames(6)
	await hit("CampaignLevel_G002")
	var accept: Button = app.modal_actions.get_child(0)
	check(accept.text == "确认", "A12 explicit confirm")
	await press(accept)
	check(not app.modal_open and app.model.state.battle.level == "G002" and app.model.state.battle.phase == "prep" and not is_same(battle, app.model.state.battle), "A12 accepted normal deployment preserved")

func sizes() -> void:
	var old := root.size
	var examples := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900)] if render else [old]
	for extent in examples:
		if render:
			root.size = extent
			await frames(6)
		var before := await progress(99, 9, true)
		await snap("13-large-%d" % extent.x)
		var primary := get_button("CampaignGoal_G100")
		if primary != null:
			primary.grab_focus()
			await keypress(KEY_ENTER)
			check(get_button("CampaignGrowth_spec_longneck") != null, "A12 keyboard specialization")
			await snap("14-specialization-%d" % extent.x)
			await back("CampaignGoal_G100")
		check(before == snapshot(), "A12 large-text read-only")
	if render:
		root.size = old
		await frames()
