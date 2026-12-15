extends SceneTree
## B01 / A12 / A06 — exercise the same scene graph and buttons as a normal campaign.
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

func card(actor: String) -> Button:
	for button in app.main_view.guard_buttons:
		if button.actor_id == actor:
			return button
	return null

func layout(scale: float, large: bool) -> void:
	app.set_main_window_scale(scale)
	app.model.state.settings.large_text = large
	app.refresh_text_size()
	await frames(8)
	var view: Control = app.main_view
	var bar: Control = view.find_child("BattleSidebar", true, false)
	var info: Button = view.find_child("BattleInfo", true, false)
	var wave: Button = view.forecast
	var shortcuts: GridContainer = bar.get_node("BattleShortcuts")
	var description := "%s, large text %s" % [root.size, large]
	sizes.append({"size":str(root.size), "logical":str(root.content_scale_size), "large": large,
			"wave":str(wave.get_global_rect()), "info":str(info.get_global_rect()), "sidebar":str(bar.get_global_rect())})
	check(bar.get_global_rect().end.y <= view.board.get_global_rect().end.y and bar.size.x <= 266, "sidebar fits " + description)
	check(info.text == "本局信息" and info.focus_mode == Control.FOCUS_ALL and info.accessibility_name == info.text, "plain goal entry")
	check(wave.get_global_rect().end.x <= info.get_global_rect().position.x and bar.get_global_rect().encloses(info.get_global_rect()), "wave and information do not overlap")
	check(wave.get_minimum_size().x <= wave.size.x and "只" in wave.text and "波" in wave.text, "wave and count remain visible")
	check(view.skill_states[0].text == "通关第 2 关后开放" and view.skill_states[1].text == "通关第 3 关后开放", "skills use real display names instead of internal IDs")
	var levels: Button = shortcuts.get_node("BattleLevels")
	var facilities: Button = shortcuts.get_node("BattleFacilities")
	check(shortcuts.columns == 2 and shortcuts.get_child_count() == 2 and levels.text == "战役关卡" and facilities.text == "路线设施", "two battle shortcuts only")
	check(absf(levels.size.x - facilities.size.x) <= 1 and levels.get_minimum_size().x <= levels.size.x and facilities.get_minimum_size().x <= facilities.size.x, "equal shortcut widths and labels fit " + description)
	for actor in app.model.campaign.progression.recruit_after:
		var button := card(actor)
		var peek := button.get_node_or_null("GuardPreview_" + actor) as Button
		check(button.disabled and peek != null and not peek.disabled and peek.is_visible_in_tree(), "separate visible preview: " + actor)
		if peek != null:
			check(button.get_global_rect().encloses(peek.get_global_rect()) and peek.focus_mode == Control.FOCUS_ALL, "preview hitbox stays inside locked card: " + actor)
			check(peek.get_meta("next_guard") == (actor == "longneck"), "only the next guardian is highlighted: " + actor)
		var cost: Label = button.get_node("RecruitCost")
		check(cost.get_theme_font("font").get_string_size(cost.text, HORIZONTAL_ALIGNMENT_LEFT, -1, cost.get_theme_font_size("font_size")).x <= cost.size.x, "gate fits: " + actor)
		check(not "G0" in button.tooltip_text and "通关第" in cost.text, "player-facing unlock text: " + actor)

func preview() -> void:
	var view: Control = app.main_view
	var m: RefCounted = app.model
	var longneck: Button = card("longneck").get_node("GuardPreview_longneck")
	var near: TextureRect = card("longneck").get_node("PortraitFrame/Portrait")
	var far: TextureRect = card("claude").get_node("PortraitFrame/Portrait")
	check(near.texture != null and near.modulate.r > far.modulate.r and view.recruit_glyphs.longneck.kind == "lock", "gray-color portrait and lock")
	var battle: Dictionary = m.state.battle.duplicate(true)
	var wallet: int = m.state.profile.coins
	var reports: Array = m.state.profile.reports.duplicate(true)
	await click(card("bigmouth"))
	check(view.selected == "bigmouth", "carry one open recruit")
	await click(longneck)
	check(app.modal_open and app.modal.find_child("GuardPreviewPage", true, false) != null, "mouse opens upcoming guardian")
	if not app.modal_open:
		return
	var gate: Label = app.modal.find_child("GuardPreviewCondition", true, false)
	var effect: Label = app.modal.find_child("GuardPreviewEffect", true, false)
	check(gate != null and "第 5 关" in gate.text and "再通关 5 关" in gate.text, "real remaining distance and gate")
	check(effect != null and "4" in effect.text, "real combat effect")
	var hint: Label = app.modal.find_child("SpecialtyHint", true, false)
	check(hint != null and "定心" in hint.text and "第 100 关" in hint.text, "locked guard has future specialty and gate")
	check(not view.recruit_preview.visible and view.selected == "bigmouth", "preview hides cursor art without dropping the recruit")
	await shot("g001-longneck-preview")
	await key(KEY_ESCAPE)
	check(not app.modal_open and longneck.has_focus() and view.selected == "bigmouth", "Escape returns to the same preview and carried guardian")
	await key(KEY_ENTER)
	check(app.modal_open, "Enter reopens the focused preview")
	if app.modal_open:
		var back: Button = app.modal.find_child("GuardPreviewBack", true, false)
		check(back != null and back.has_focus(), "keyboard focus follows the preview")
		if back != null:
			await click(back)
	check(m.state.battle == battle and m.state.profile.coins == wallet and m.state.profile.reports == reports and view.selected == "bigmouth", "B01: read-only, no placement, reroll, archive, fee or lost selection")
	await click_at(view.MAP_ORIGIN + m.pad_position(0))
	await click_at(view.MAP_ORIGIN + m.pad_position(0))
	var placed: int = view.selected_guard_id
	check(placed >= 0, "select a deployed guardian")
	await click(longneck)
	await key(KEY_ESCAPE)
	check(view.selected_guard_id == placed and placed >= 0, "preview also preserves deployed guardian selection")

func snapshot() -> void:
	var m: RefCounted = app.model
	var view: Control = app.main_view
	for id in m.campaign.ordered_ids.slice(0, 5):
		m.state.profile.cleared.append(id)
		m.unlock_clear(id)
	view.refresh()
	await frames()
	check(not m.can_recruit("longneck") and "longneck" in m.state.profile.campaign_recruits and card("longneck").disabled, "old deployment keeps its permissions")
	check(m.guard_unlock_hint("longneck") == "下次出征可用" and m.guard_unlock_hint("bell") == "通关第 80 关后解锁", "codex uses active permissions and correct next clear")
	check(card("longneck").get_node("RecruitCost").text == "下次出征可用" and "下次出征可用" in card("longneck").tooltip_text, "old deployment explains when the unlock takes effect")
	check(card("fog").get_node("GuardPreview_fog").get_meta("next_guard"), "next guardian advances after the profile changes")
	var old: Dictionary = m.state.battle.duplicate(true)
	await click(card("longneck").get_node("GuardPreview_longneck"))
	if app.modal_open:
		var gate: Label = app.modal.find_child("GuardPreviewCondition", true, false)
		check(gate != null and gate.text == "下次出征可用", "preview does not claim an old deployment can recruit")
		await key(KEY_ESCAPE)
	check(not view.select_recruit("longneck") and old == m.state.battle, "the preview cannot bypass a snapshot lock")
	app.new_mission(false, "G006")
	await frames()
	check(m.state.battle.level == "G006" and m.can_recruit("longneck") and not card("longneck").disabled, "newly deployed roster reads the real profile")
	check("粮" in card("longneck").get_node("RecruitCost").text, "newly recruited partner has an actual food cost")
	var food: int = m.state.battle.food
	await click(card("longneck"))
	check(view.selected == "longneck" and food == m.state.battle.food and not app.modal_open, "open recruit selects normally without a premature cost")

func battle_info() -> void:
	var m: RefCounted = app.model
	var view: Control = app.main_view
	view.cancel_drag()
	m.farm(0)
	m.place("bigmouth", 0)
	app.start_or_resume()
	app.paused = true
	view.refresh()
	await frames()
	var b: Dictionary = m.state.battle.duplicate(true)
	var speed: float = app.speed
	var history: Array = m.state.profile.reports.duplicate(true)
	check(b.phase == "battle" and not app.modal_open, "no unsolicited preview in battle")
	var info: Button = view.find_child("BattleInfo", true, false)
	await click(info)
	check(app.modal_open and app.modal.find_child("ReportLiveData", true, false) != null, "live data reachable in one action")
	var unread: Array = m.state.profile.card_dex_new.duplicate()
	await click(app.modal_actions.get_node("BattleReference"))
	check(app.modal_actions.get_child(0).text == "返回本局信息" and app.content_body.get_child_count() >= 2 and app.modal.find_child("CardDexBook", true, false) == null, "battle reference opens guards and visitors directly")
	await key(KEY_ESCAPE)
	check(app.modal_actions.get_node("BattleReference").has_focus() and m.state.profile.card_dex_new == unread, "return restores reference focus without marking collectibles read")
	await key(KEY_ESCAPE)
	check(not app.modal_open and info.has_focus() and app.paused and app.speed == speed and m.state.battle == b and history == m.state.profile.reports, "A06: preserve pause, focus, speed, phase and archive")
	var sidebar := view.find_child("BattleSidebar", true, false) as VBoxContainer
	check(sidebar.size.x <= 266 and sidebar.size.y <= 540, "active large-text sidebar stays aligned: %s" % sidebar.size)
	await shot("g006-paused-large")

func order_intro() -> void:
	var m: RefCounted = app.model
	check(m.start_campaign_preview("G035"), "load first order layout fixture")
	m.state.settings.large_text = true
	m.state.settings.order_intro_seen = false
	app.clear_notice()
	app.dismiss_resource_floats()
	app.refresh_text_size()
	await frames(6)
	var view: Control = app.main_view
	var sidebar := view.find_child("BattleSidebar", true, false) as VBoxContainer
	var info: Button = sidebar.find_child("BattleInfo", true, false)
	check(info.text == "本关机制" and view.phase_goal.text.contains("订单"), "mechanism and live order progress coexist")
	check(sidebar.size.x <= 266 and sidebar.size.y <= 540, "intro and large-text sidebar fit: %s" % sidebar.size)
	check(view.find_child("DismissOrderIntro", true, false) != null, "first-order explanation retained")
	var farm: Control = view.find_child("MainFarm", true, false)
	var note: Control = farm.get_node("FarmOrderIntro")
	check(farm.get_global_rect().encloses(note.get_global_rect()), "intro copy fits inside the farm")
	await shot("g035-order-large")

func specialty_cards() -> void:
	var m: RefCounted = app.model
	check(m.start_campaign_preview("G121"), "natural profile after stage 120")
	m.state.settings.large_text = true
	m.state.settings.tutorial = false
	app.refresh_text_size()
	app.clear_notice()
	await frames(6)
	var bell := card("bell")
	check(not bell.disabled and "第 150 关" in bell.tooltip_text and "天赋树" in bell.tooltip_text, "0-star bell shows next exact threshold")
	check("还差" in card("bigmouth").tooltip_text, "affordable stage, not enough coins")
	await shot("g121-recruits")
	check(m.start_campaign_preview("G291"), "all three star milestones cleared")
	m.state.settings.tutorial = false
	m.state.settings.large_text = true
	m.add_coins(300000)
	app.refresh_text_size()
	await frames(6)
	var before: Dictionary = m.state.battle.duplicate(true)
	var rows := {"bigmouth":3, "healer":2, "fog":1, "bell":1}
	for actor in rows:
		for rank in range(1, rows[actor]+1):
			check(m.buy_growth("spec_" + actor, rank), "buy through account " + actor + str(rank))
	app.main_view.refresh()
	await frames(4)
	check(m.state.battle == before, "profile star purchases do not change battle or checkpoint")
	var pending = card("bigmouth").get_node("SpecialtyStars")
	check(pending.filled == 0 and pending.pending == 3 and "本局 0 星，下次出征 3 星" in card("bigmouth").tooltip_text, "pending stars explicitly explained")
	app.new_mission(false,"G291")
	app.clear_notice()
	app.dismiss_resource_floats()
	await frames(7)
	for actor in m.guardian_ids_by_food():
		var button := card(actor)
		var badge = button.get_node("SpecialtyStars")
		check(badge.visible and badge.filled == rows.get(actor,0) and badge.pending == 0, "actual active tier on " + actor)
		check(button.get_global_rect().encloses(badge.get_global_rect()) and not badge.get_global_rect().intersects(button.get_node("PortraitFrame").get_global_rect()), "star strip fits " + actor)
		check(badge.mouse_filter == Control.MOUSE_FILTER_IGNORE, "star strip has no hit target")
	check("已满星" in card("bigmouth").tooltip_text and "可在天赋树升至 2 星" in card("bell").tooltip_text, "max and upgrade hints")
	await shot("g291-stars")
	await click_at(card("bigmouth").get_node("SpecialtyStars").get_global_rect().get_center())
	check(app.main_view.selected == "bigmouth", "star strip passes click through to recruit")
	app.main_view.cancel_drag()
	if m.place("bigmouth", 0):
		app.s4_menu.guardian(m.state.battle.guardians[0])
		await frames()
		var row: Control = app.modal.find_child("PartnerSpecialty_bigmouth", true, false)
		check(row != null and "已满星" in row.get_node("SpecialtyHint").text, "deployed guardian has specialty label")
		await shot("guardian-stars")
		app.close_modal()
	else:
		check(false, "place a guardian")

func garden_codex() -> void:
	app.switch_mode("garden")
	await frames()
	app.open_manage_center("companions")
	await frames(9)
	for actor in app.model.guardian_ids_by_food():
		var strip: Control = app.manage_center.content.find_child("PartnerSpecialty_" + actor,true,false)
		check(strip != null and strip.get_node("SpecialtyStars").filled == app.model.Growth.rank(app.model.state.profile, "spec_" + actor), "garden shows account stars " + actor)
		var hint: Label = strip.get_node("SpecialtyHint")
		check(hint.get_line_count() == 2 and not hint.text.is_empty(), "garden title and action fit two lines " + actor)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(app.manage_window.get_texture().get_image().save_png(output.get_base_dir().path_join("garden-stars.png")) == OK,"native garden roster capture")
	app.open_manage_center("codex")
	await frames()
	var reference: Button
	for button in app.manage_center.content.find_children("*", "Button", true, false):
		if button.text == "伙伴与来客图鉴":
			reference = button
	check(reference != null, "garden reference entry exists")
	if reference == null:
		return
	reference.pressed.emit()
	await frames()
	check(app.modal_open and app.companion_menu_body.get_child_count() >= 2 and app.modal_actions.get_child(0).text == "返回图鉴与成就", "garden reference opens in companion menu")
	app.modal_actions.get_child(0).pressed.emit()
	await frames()
	check(app.manage_open() and not app.modal_open, "garden reference returns to manage center")
	for button in app.manage_center.content.find_children("*", "Button", true, false):
		if button.text.begins_with("卡牌图鉴"):
			button.pressed.emit()
			await frames()
			check(app.modal.find_child("CardDexBook", true, false) != null, "garden card collection remains accessible")
			app.modal_actions.get_node("CardDexBack").pressed.emit()
			await frames()
			check(app.manage_open() and not app.modal_open, "card collection returns to garden codex")
			return
	check(false, "missing garden card collection button")

func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	output = OS.get_cmdline_user_args()[0]
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://guard_preview_isolated"
	root.add_child(app)
	await frames(9)
	if not is_instance_valid(app.main_view):
		push_error("Main view unavailable, aborting preview test.")
		quit(1)
		return
	app.close_modal()
	app.model.state = app.model.fresh()
	app.model.state.settings.tutorial = false
	app.new_mission(false, "G001")
	app.clear_notice()
	await frames()
	await layout(1.0, false)
	await shot("g001-roster")
	await layout(1.25, true)
	await shot("g001-wide-large")
	await layout(.75, true)
	await shot("g001-min-large")
	await preview()
	await snapshot()
	await battle_info()
	await order_intro()
	await specialty_cards()
	await garden_codex()
	var report := FileAccess.open(output, FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":checks.size(),"checks":checks,"failures":failures,"sizes":sizes}, "\t"))
	report.close()
	print("S7 guardian preview: %d assertions; %d failures." % [checks.size(),failures.size()])
	app.audio.stop_all()
	app.queue_free()
	await frames(3)
	quit(0 if failures.is_empty() else 1)
