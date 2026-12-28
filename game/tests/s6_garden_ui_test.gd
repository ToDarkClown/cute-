extends SceneTree
## S6 third-stage A: the garden diorama and the management centre.
## Every assertion drives the shipped views; no fixture art or fake data.
## Run: godot --path game --script res://tests/s6_garden_ui_test.gd -- <report.json> --test-user

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Bed = preload("res://scripts/garden_guard/s6_plot_bed.gd")
const GardenScene = preload("res://scripts/garden_guard/s6_garden_scene.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")

var app: Node
var assertions := 0
var failures: Array[String] = []
var report := ""
var captures: Array[String] = []
var original_frame_cap: int

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func click(window: Window, control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var headless := DisplayServer.get_name() == "headless"
	# A headless Window has no OS pointer to deliver the enter notification.
	# Push both real GUI events through the viewport, never emit pressed here.
	if headless:
		window.notify_mouse_entered()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	window.push_input(motion, true)
	if headless:
		control.notification(Control.NOTIFICATION_MOUSE_ENTER)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		window.push_input(event, true)
	if headless:
		control.notification(Control.NOTIFICATION_MOUSE_EXIT)
		window.notify_mouse_exited()
	await frames()

func right_click(window: Window, control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	window.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		window.push_input(event, true)
	await frames()

func shoot(label: String, window: Window) -> void:
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	if image == null or image.is_empty():
		return
	var path := report.get_base_dir().path_join(label + ".png")
	if image.save_png(path) == OK:
		captures.append(path)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		quit(2)
		return
	report = args[0]
	geometry_test()
	if "--geometry-only" in args:
		finish()
		return
	original_frame_cap = Engine.max_fps
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(24)
	app.close_modal()
	for id in app.model.campaign.levels:
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
	app.model.state.profile.unlocked.assign(["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"])
	app.model.state.profile.crops = ["leafy", "daikon", "edamame", "carrot", "tomato", "pumpkin"]
	app.switch_mode("garden")
	await frames(20)

	if "--manage-only" in args:
		app.model.state.profile.coins = 999999
		while app.model.camp_goals.plot_price() > 0:
			if not app.model.camp_goals.buy_plot():
				check(false, "the management layout fixture can expand all four beds")
				break
		var actor: String = app.model.state.camp.selected_companion_id
		for experience in ["pet", "snack", "leaf", "play_pea", "play_ball"]:
			app.model.camp_goals.record_experience(actor, experience)
		await manage_test()
		finish()
		return

	garden_test()
	await bed_test()
	await manage_test()
	await lifecycle_test()
	await capture_test()

	app.flush_save()
	finish()

func finish() -> void:
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "captures": captures}))
	quit(0 if failures.is_empty() else 1)

func geometry_test() -> void:
	var scene = GardenScene.new()
	var overlays: Array[Rect2] = [Rect2(146, 8, 114, 29)]
	var contour: PackedVector2Array = scene.outline_with_overlays(overlays)
	var safe := true
	for point in contour:
		safe = safe and point.is_finite() and Rect2(Vector2.ZERO, scene.CANVAS + Vector2.ONE).has_point(point)
	check(safe, "viewport coordinates are bounded before reaching Windows")
	for point in [Vector2(1, 1), Vector2(18, 19), Vector2(300, 15), Vector2(477, 295)]:
		check(not Geometry2D.is_point_in_polygon(point, contour), "desktop gap: %s" % point)
	for point in [Vector2(68, 30), Vector2(199, 20), Vector2(434, 18), Vector2(90, 160), Vector2(392, 210)]:
		check(Geometry2D.is_point_in_polygon(point, contour), "interactive surface: %s" % point)
	overlays.append(Rect2(228, 5, 178, 40))
	contour = scene.outline_with_overlays(overlays)
	check(Geometry2D.is_point_in_polygon(Vector2(300, 15), contour), "expanded quick bar opens its hit region")
	scene.free()

func garden_test() -> void:
	var scene = app.desktop_view.garden_scene
	check(is_instance_valid(scene), "garden builds the diorama scene")
	check(scene.beds.size() == 4, "the diorama reserves four production beds")
	check(scene.plot_count == 1, "a fresh garden only shows the first bed")
	var visible_beds := 0
	for bed in scene.beds:
		if bed.visible:
			visible_beds += 1
	check(visible_beds == 1, "unexpanded ground stays plain grass")
	check(is_instance_valid(app.desktop_view.garden_menu_button), "the management entry is always available")
	check(app.desktop_view.buttons.is_empty(), "the idle garden has no permanent mode buttons")
	var chip: Button = app.desktop_view.production_button
	check(chip.text.contains("田地"), "the field chip reports the real plot count")
	check(not app.desktop_view.garden_quick_bar.visible, "the mode bar starts hidden")
	# Unexpanded slots must not be reachable by clicking empty grass.
	check(not scene.beds[1].visible, "bought beds are the only extra fields")
	# The input region follows the island, not the whole transparent window.
	var polygon: PackedVector2Array = scene.input_polygon()
	check(polygon.size() > 8, "the diorama exposes a closed hit region")
	for point in [Vector2(1, 1), Vector2(18, 19), Vector2(300, 15), Vector2(477, 295)]:
		check(not Geometry2D.is_point_in_polygon(point, polygon), "open desktop gap stays transparent: %s" % point)
	for control: Control in [app.desktop_view.garden_menu_button, app.desktop_view.production_button, scene.beds[0]]:
		check(Geometry2D.is_point_in_polygon(control.get_rect().get_center(), polygon), "painted control remains in the native hit shape")
	check(Geometry2D.is_point_in_polygon(scene.SIGN_BOARD.get_center(), polygon), "wooden sign stays draggable")

func bed_test() -> void:
	var m = app.model
	var camp: Dictionary = m.state.camp
	camp.crop = false
	camp.crop_id = "daikon"
	camp.watered = false
	camp.remaining = 0.0
	app.desktop_view.refresh()
	await frames()
	var bed: Button = app.desktop_view.garden_plot_button
	# The configured seed goes directly into the empty bed.
	await click(app.companion_window, bed)
	check(camp.crop and camp.crop_id == "daikon" and not app.modal_open, "clicking an empty bed immediately sows the current seed")
	camp.watered = false
	camp.remaining = 120.0
	app.desktop_view.refresh()
	await frames()
	var before: float = camp.remaining
	await click(app.companion_window, bed)
	check(camp.watered and camp.remaining <= before - 15.0, "clicking a growing bed waters it once")
	check(bed.water_time > 0.0, "watering plays the droplet feedback")
	camp.remaining = 0.0
	var harvests: int = m.state.profile.garden_harvests
	camp.materials.leaf = 0
	app.desktop_view.refresh()
	await frames()
	await click(app.companion_window, bed)
	check(not camp.crop and m.state.profile.garden_harvests == harvests + 1, "clicking a ripe bed harvests it once")
	await right_click(app.companion_window, bed)
	check(app.manage_open() and app.manage_center.page_id == "planting" and not app.modal_open, "right-clicking a bed opens the planting page")
	check(app.manage_center.pages.plot_widgets[0].surface.get_meta("selected_plot", -1) == 0, "right click highlights the original plot")
	app.close_manage_center()
	# A bought bed appears and can be sown independently.
	m.state.profile.coins = 999999
	var plots_before: int = m.camp_goals.production_plots().size()
	check(m.camp_goals.buy_plot(), "expansion buys the next real plot")
	app.desktop_view.refresh()
	await frames()
	check(m.camp_goals.production_plots().size() == plots_before + 1, "the new plot is recorded")
	var new_bed: Button = app.desktop_view.garden_scene.beds[plots_before + 1]
	check(new_bed.visible, "the new bed appears in the diorama")
	await click(app.companion_window, new_bed)
	check(not m.camp_goals.production_plots()[plots_before].crop_id.is_empty() and not app.modal_open,
		"clicking an empty expansion bed sows its default seed")
	await right_click(app.companion_window, new_bed)
	check(app.manage_center.pages.plot_widgets[plots_before + 1].surface.get_meta("selected_plot", -1) == plots_before + 1,
		"right click highlights the corresponding expansion bed")
	app.close_manage_center()
	check(new_bed.bed_texture() != null, "the bed renders the equipped field art")
	# Visitor and harvest chips only appear when they mean something.
	check(not app.desktop_view.visitor_chip.visible, "no visitor chip while the garden is quiet")
	var visitor: Dictionary = m.rules.visitors[0]
	m.state.camp.visitor = visitor.id
	m.camp_farm("leafy")
	m.state.camp.remaining = 0.0
	app.desktop_view.refresh()
	await frames()
	check(app.desktop_view.visitor_chip.visible and visitor.name in app.desktop_view.visitor_chip.text,
		"a visitor surfaces as a real status chip")
	check(app.desktop_view.production_button.text.contains("可收"), "ripe crops surface on the field chip")

func manage_test() -> void:
	var garden_position: Vector2i = app.companion_window.position
	var garden_size: Vector2i = app.companion_window.size
	app.open_manage_center("overview")
	await frames(12)
	check(app.manage_open(), "the management centre opens in its own window")
	check(app.manage_center.wallet.get_theme_color("font_color") == Kit.COIN_INK,
		"the management wallet uses the shared gold ink")
	# Compare logical canvases, not the physical pixels of the default 2x garden.
	check(app.manage_window.content_scale_size == Vector2i(900,640)
		and app.companion_window.content_scale_size == Vector2i(480,300),
		"the centre is larger than the idle garden at the same scale")
	var usable := DisplayServer.screen_get_usable_rect(app.companion_window.current_screen)
	if not usable.has_area():
		usable = Rect2i(0,0,1280,720)
	check(usable.encloses(Rect2i(app.manage_window.position,app.manage_window.size)),
		"the scaled management window fits inside the work area")
	check(app.companion_window.position == garden_position and app.companion_window.size == garden_size,
		"opening the centre never moves or resizes the garden")
	check(app.model.state.mode == "garden", "the garden keeps its mode while the centre is open")
	check(Engine.max_fps == 60 and app.garden_fps() == 30, "centre uses 60 FPS over the default 30 FPS garden")
	app.set_garden_fps(60)
	check(app.garden_fps() == 60, "smooth garden can be selected")
	app.set_garden_fps(30)
	var remaining: float = app.model.state.camp.remaining
	if remaining <= 0.0:
		app.model.state.camp.crop = true
		app.model.state.camp.remaining = 30.0
		remaining = 30.0
	await create_timer(1.2).timeout
	check(app.model.state.camp.remaining < remaining, "the garden keeps growing while the centre is open")
	for page in app.manage_center.PAGES:
		var id := String(page.id)
		app.manage_center.open_page(id)
		await frames(6)
		check(app.manage_center.page_id == id, "centre page opens: " + id)
		check(app.manage_center.scroll != null, "page keeps its own scroll: " + id)
		if id == "shop":
			var deadline := Time.get_ticks_msec() + 5000
			while not is_instance_valid(app.manage_center.shop_host) and Time.get_ticks_msec() < deadline:
				await process_frame
			var shop: Control = app.manage_center.shop_host
			check(is_instance_valid(shop) and shop.embedded and shop.wallet == null, "shop shares the centre header and wallet")
			check(not app.manage_center.scroll.visible and app.manage_center.nav_panel.visible, "shop uses its own viewport and keeps navigation visible")
			if is_instance_valid(shop):
				check(not shop.scroll.is_ancestor_of(shop.buy_button), "purchase controls stay outside the product scroll")
				check(shop.buy_button.get_global_rect().end.x <= 901, "purchase dock fits the management canvas")
		else:
			check_manage_content_width(id)
	var center: Control = app.manage_center
	for button: Button in center.nav_buttons.values():
		for state in ["normal", "pressed", "hover_pressed"]:
			var style := button.get_theme_stylebox(state)
			check(style.get_margin(SIDE_LEFT) >= 10 and style.get_margin(SIDE_RIGHT) >= 10,
				"sidebar retains left and right padding: %s / %s" % [button.name, state])
	for child in center.footer.get_children():
		if child is Button and child.icon != null:
			check(child.alignment == HORIZONTAL_ALIGNMENT_LEFT and child.get_theme_constant("h_separation") == 6,
				"footer icon sits next to its label: " + child.text)
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	for id in ["planting", "companions", "settings"]:
		center.open_page(id)
		await frames(8)
		check_manage_content_width(id + " / large text")
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	await visitor_and_tabs_test()
	app.manage_center.open_page("overview")
	await frames(6)
	check(app.manage_center.nav_panel.visible, "navigation returns with ordinary pages")
	# Only the content scrolls: nav and footer stay outside the ScrollContainer.
	check(not app.manage_center.scroll.is_ancestor_of(app.manage_center.nav_panel), "navigation is fixed outside the page scroll")
	app.close_manage_center()
	await frames()
	check(not app.manage_open() and Engine.max_fps == 30, "closing the centre restores the 30 FPS garden")
	check(app.companion_window.position == garden_position and app.companion_window.size == garden_size,
		"closing keeps the garden where it was")
	# Quick bar hides itself again once the pointer leaves.
	app.desktop_view.toggle_garden_quick_bar()
	await frames()
	check(app.desktop_view.garden_quick_bar.visible, "the quick bar expands on demand")
	app.desktop_view.garden_quick_hold = 0.0
	await create_timer(0.6).timeout
	check(not app.desktop_view.garden_quick_bar.visible, "the quick bar collapses instead of covering the scene")

func find_button(node: Node, title: String, exact: bool = false) -> Button:
	if node is Button and (node.text == title if exact else title in node.text):
		return node
	for child in node.get_children():
		var found := find_button(child, title, exact)
		if found != null:
			return found
	return null

func has_label_text(node: Node, needle: String) -> bool:
	if node is Label and needle in node.text:
		return true
	for child in node.get_children():
		if has_label_text(child, needle):
			return true
	return false

func visitor_and_tabs_test() -> void:
	var m = app.model
	var camp: Dictionary = m.state.camp
	var saved_visitor := String(camp.visitor)
	var saved_seen: Array = camp.visitor_seen.duplicate()
	var saved_gifted: Array = camp.visitor_gifted.duplicate()
	var saved_leaf: int = int(camp.materials.get("leaf", 0))
	var saved_wish := String(camp.active_wish)
	var saved_wishes: Dictionary = camp.wishes.duplicate(true)
	var center: Control = app.manage_center

	# 1. Every management centre sub-tab renders real content and fits its width.
	for spec in [
		{"page": "storage", "tabs": [["料理", "料理台"], ["出征补给", "出征补给"], ["仓库", "收获的作物会存入仓库"]]},
		{"page": "companions", "tabs": [["口味记录", "口味记录"], ["玩具", "小铃球"], ["访客", "访客册"], ["伙伴", "好感度"]]},
		{"page": "wishes", "tabs": [["挂饰", "挂饰"], ["小院配色", "默认小院"], ["照片", "照片"]]},
	]:
		center.open_page(String(spec.page))
		await frames(6)
		for entry in spec.tabs:
			var tab_btn := find_button(center.content, String(entry[0]), true)
			check(tab_btn != null, "sub-tab exists: %s / %s" % [spec.page, entry[0]])
			if tab_btn == null:
				continue
			center.scroll.ensure_control_visible(tab_btn)
			await frames()
			tab_btn.pressed.emit()
			await frames(6)
			check(has_label_text(center.content, String(entry[1])),
				"sub-tab renders expected body instead of blank: %s / %s" % [spec.page, entry[0]])
			check_manage_content_width("%s / %s" % [spec.page, entry[0]])

	# 2. Visitor greeting flow via 接待这位访客 -> visitor_menu() -> 打招呼 -> 访客回应 -> 查看访客册.
	camp.visitor = "visitor_armadillo"
	camp.visitor_seen = []
	camp.visitor_gifted = []
	camp.materials["leaf"] = 0
	camp.active_wish = "wish_bigmouth_2"
	camp.wishes["wish_bigmouth_2"] = {"delivered": {"leaf": 0, "root": 0, "bean": 0}, "action": false}
	m.camp_goals.animate("idle")
	center.open_page("companions")
	await frames(6)
	check(has_label_text(center.content, "带着土团的朋友") and has_label_text(center.content, "犰狳滚来一颗圆土团"),
		"visitor banner displays visitor name and story")
	var receive_btn := find_button(app.manage_window, "接待这位访客")
	check(receive_btn != null, "companions banner offers 接待这位访客")
	if receive_btn != null:
		receive_btn.pressed.emit()
		await frames(6)
	check(not app.manage_open() and app.modal_open and app.companion_menu.visible,
		"clicking 接待这位访客 opens the floating visitor dialog")
	check(has_label_text(app.companion_menu, "带着土团的朋友") and has_label_text(app.companion_menu, "犰狳滚来一颗圆土团"),
		"visitor dialog displays visitor story and details")
	var gift_empty_btn := find_button(app.companion_menu, "赠送 1 份叶菜")
	check(gift_empty_btn != null, "visitor dialog names the preferred material and stock")
	if gift_empty_btn != null:
		gift_empty_btn.pressed.emit()
		await frames()
		check(camp.visitor == "visitor_armadillo" and "叶菜" in app.toast.text,
			"gifting with empty stock notifies which material is missing and keeps the visitor")
	var hello_btn := find_button(app.companion_menu, "打招呼")
	check(hello_btn != null, "visitor dialog offers 打招呼")
	if hello_btn != null:
		hello_btn.pressed.emit()
		await frames(6)
	check(camp.visitor.is_empty() and "visitor_armadillo" in camp.visitor_seen,
		"greeting clears the active visitor and records visitor_seen")
	check(bool(camp.wishes["wish_bigmouth_2"].action),
		"greeting completes an active visitor wish action")
	check(camp.life_clip == "wake", "greeting triggers companion wake reaction")
	check("带着土团的朋友" in app.toast.text and "心愿互动已完成" in app.toast.text,
		"greeting shows explicit toast feedback including wish progress")
	check(app.companion_menu.visible and has_label_text(app.companion_menu, "已向 带着土团的朋友 打招呼"),
		"greeting transitions to a clear visitor reply card")
	var open_book_btn := find_button(app.companion_menu, "查看访客册")
	check(open_book_btn != null, "reply card offers shortcut to the visitor book")
	if open_book_btn != null:
		open_book_btn.pressed.emit()
		await frames(6)
	check(app.manage_open() and center.page_id == "companions" and not app.companion_menu.visible,
		"查看访客册 closes the popup and opens the companions page")
	check(has_label_text(center.content, "访客册 · 1 / 6") and has_label_text(center.content, "已打招呼"),
		"visitor book displays the recorded visitor and status")

	# 3. Visitor gift flow directly inside 管理中心 -> 访客 sub-tab.
	camp.visitor = "visitor_armadillo"
	camp.materials["leaf"] = 1
	m.camp_goals.animate("idle")
	center.open_page("companions")
	center.pages.select_companion_tab("visitor")
	await frames(6)
	var gift_btn := find_button(app.manage_window, "赠送 1 份叶菜")
	check(gift_btn != null, "visitor tab shows gift button with specific material")
	if gift_btn != null:
		gift_btn.pressed.emit()
		await frames(6)
	check(camp.visitor.is_empty() and int(camp.materials.leaf) == 0 and "visitor_armadillo" in camp.visitor_gifted,
		"gifting consumes 1 preferred material and records visitor_gifted")
	check(camp.life_clip == "celebrate", "gifting triggers companion celebrate reaction")
	check("下次会帮你把土团捏得更圆" in app.toast.text, "gifting toast displays the visitor's reply")
	check(has_label_text(center.content, "收到 带着土团的朋友 的回信") and has_label_text(center.content, "已收回信"),
		"visitor tab stays open after gifting and displays the reply receipt and updated book")

	# 4. Large-text layout check on the populated visitor book.
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	center.open_page("companions")
	center.pages.select_companion_tab("visitor")
	await frames(8)
	check_manage_content_width("companions / visitor / large text")
	app.model.state.settings.large_text = false
	app.refresh_text_size()

	# 5. "下次再来" dismisses cleanly without recording visitor_seen.
	camp.visitor = "visitor_slime"
	app.close_manage_center()
	await frames()
	app.desktop_view.visitor_menu()
	await frames(6)
	var later_btn := find_button(app.companion_menu, "下次再来")
	check(later_btn != null, "visitor dialog offers 下次再来")
	if later_btn != null:
		later_btn.pressed.emit()
		await frames(6)
	check(camp.visitor.is_empty() and "visitor_slime" not in camp.visitor_seen and not app.companion_menu.visible,
		"下次再来 dismisses the visitor without recording visitor_seen")
	check("闻着菜香的小团子" in app.toast.text, "下次再来 shows a clear farewell toast")

	# Restore visitor and wish state cleanly for downstream tests.
	camp.visitor = saved_visitor
	camp.visitor_seen = saved_seen
	camp.visitor_gifted = saved_gifted
	camp.materials["leaf"] = saved_leaf
	camp.active_wish = saved_wish
	camp.wishes = saved_wishes
	m.camp_goals.animate("idle")
	app.open_manage_center("overview")
	await frames(6)

func check_manage_content_width(page: String) -> void:
	var center: Control = app.manage_center
	var content: Control = center.content
	var scrollbar: VScrollBar = center.scroll.get_v_scroll_bar()
	var content_edge: float = scrollbar.get_global_rect().position.x if scrollbar.visible else center.scroll.get_global_rect().end.x
	check(content.get_global_rect().end.x + 7.0 <= content_edge,
		"content leaves a gutter beside the scrollbar: " + page)
	for child in content.get_children():
		if child is Control:
			check(child.get_global_rect().end.x <= content.get_global_rect().end.x + 1.0,
				"page rows fit without horizontal scrolling: %s / %s" % [page, child.name])
	for row_name in ["CompanionActions", "CompanionExtras", "PlotActions"]:
		for row: HBoxContainer in content.find_children(row_name, "HBoxContainer", true, false):
			var column: Control = row.get_parent()
			check(row.get_global_rect().end.x <= column.get_global_rect().end.x + 1.0,
				"action rows fit inside their card: %s / %s" % [page, row_name])

func lifecycle_test() -> void:
	var m = app.model
	var camp: Dictionary = m.state.camp
	var goals = m.camp_goals
	app.set_garden_fps(60)
	for actor: String in m.state.profile.unlocked:
		check(goals.select_actor(actor), "companion can be selected: " + actor)
		check(camp.guardian == actor and camp.selected_companion_id == actor, "selection preserves saved guardian parity: " + actor)
	app.open_manage_center("planting")
	var harvests: int = m.state.profile.garden_harvests
	var coins: int = m.state.profile.coins
	var stock: int = camp.materials.get("root", 0)
	camp.crop = false
	app.desktop_view.sow_bed(0, "daikon")
	camp.remaining = 0.0
	app.desktop_view.request_bed_action(0)
	app.manage_center.pages.bed_action(0, "daikon")
	m.camp_tick(.01)
	check(m.state.profile.garden_harvests == harvests + 1 and camp.materials.root == stock + 1,
		"one crop credits stock and harvest count once across both surfaces")
	check(m.state.profile.coins == coins + m.Economy.harvest(int(m.crop("daikon").desktop_seconds)),
		"one crop credits the exact unified-wallet payout")
	var plot: Dictionary = goals.production_plots()[0]
	plot.auto = true
	var saved: bool = app.persist_economy()
	check(saved, "garden state can be saved after parallel surface actions")
	var disk: Dictionary = app.store.load_state()
	check(disk.get("settings", {}).get("garden_fps") == 60, "60 FPS setting round trips through disk")
	check(disk.get("camp", {}).get("guardian") == camp.guardian and disk.get("camp", {}).get("selected_companion_id") == camp.guardian,
		"companion selection round trips through disk")
	var saved_plots: Array = disk.get("camp", {}).get("production_plots", [])
	check(saved_plots.size() == camp.production_plots.size() and not saved_plots.is_empty()
		and saved_plots[0].auto == plot.auto and saved_plots[0].crop_id == plot.crop_id
		and saved_plots[0].cycle == plot.cycle and saved_plots[0].watered == plot.watered
		and is_equal_approx(saved_plots[0].remaining, plot.remaining)
		and disk.get("profile", {}).get("coins") == m.state.profile.coins,
		"expanded state and wallet agree with disk after the production action")
	var waiting: float = camp.remaining
	app.switch_mode("main")
	await frames(8)
	check(not app.manage_open() and Engine.max_fps == original_frame_cap, "main mode closes management and restores the original FPS cap")
	check(camp.remaining == waiting, "main mode retains its original production pause")
	for mode in ["garden", "pet", "garden", "typing", "garden"]:
		app.switch_mode(mode)
		await frames(8)
		# Native typing input can still be starting after eight rendered frames.
		if mode == "typing":
			var deadline: int = Time.get_ticks_msec() + app.TYPING_STARTUP_TIMEOUT_MS + 500
			while not is_instance_valid(app.desktop_view.typing_view) and Time.get_ticks_msec() < deadline:
				await process_frame
		if mode == "garden":
			check(m.state.mode == mode and Engine.max_fps == 60, "switch restores selected garden cap")
			continue
		# S6 gave desktop modes their own cap. Verify both sides of that
		# transition, then leave the caller's setting as we found it.
		var had_low: bool = m.state.settings.has("pet_low_power")
		var low: bool = m.state.settings.get("pet_low_power", true)
		var active_cap := mini(60, original_frame_cap) if original_frame_cap > 0 else 60
		var idle_cap := mini(30, original_frame_cap) if original_frame_cap > 0 else 30
		m.state.settings.pet_low_power = false
		app.update_garden_presentation()
		check(m.state.mode == mode and Engine.max_fps == active_cap and app.previous_frame_cap == original_frame_cap,
			"desktop active cap, with original cap saved: " + mode)
		m.state.settings.pet_low_power = true
		if mode == "typing":
			var view: Control = app.desktop_view.typing_view
			if is_instance_valid(view):
				view.reset()
				for _i in 8:
					view.advance(.09, Vector2(115,110), false)
			else:
				check(false, "typing view did not initialize before the startup deadline")
		else:
			app.desktop_view.pet_life.interrupt()
		app.update_garden_presentation()
		check(Engine.max_fps == idle_cap, "quiet desktop cap: " + mode)
		if had_low:
			m.state.settings.pet_low_power = low
		else:
			m.state.settings.erase("pet_low_power")
	app.open_manage_center("overview")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	app.manage_input(escape)
	await frames(8)
	check(not app.manage_open(), "Escape closes the independent management window")
	app.open_manage_center("overview")
	var online: float = camp.online
	app.minimize_to_tray()
	await create_timer(.35).timeout
	check(not app.manage_open() and Engine.max_fps == 15 and app.desktop_view.process_mode == Node.PROCESS_MODE_DISABLED,
		"tray mode closes management and suspends garden presentation")
	check(camp.online > online, "production clock continues while the garden is hidden")
	app.restore_from_tray()
	await frames(8)
	check(Engine.max_fps == 60 and app.desktop_view.process_mode == Node.PROCESS_MODE_INHERIT, "tray restore resumes the selected presentation")
	app.set_garden_fps(30)

func native_region_check(label: String) -> void:
	var polygon: PackedVector2Array = app.desktop_view.input_polygon()
	var bounds := Rect2(Vector2.ZERO, Vector2(app.companion_window.size))
	var finite := polygon.size() > 8
	for point in polygon:
		finite = finite and point.is_finite() and bounds.has_point(point)
	check(finite, "native hit region stays inside the window at " + label)

func capture_test() -> void:
	if DisplayServer.get_name() == "headless":
		return
	app.model.state.camp.visitor = ""
	app.model.state.camp.crop = true
	app.model.state.camp.crop_id = "tomato"
	app.model.state.camp.remaining = 96.0
	app.model.state.camp.watered = false
	var plots: Array = app.model.camp_goals.production_plots()
	while plots.size() < 3:
		plots.append({"crop_id": "", "remaining": 0.0, "watered": false, "cycle": 0, "harvested": 0, "auto": false})
	if plots.size() > 0 and String(plots[0].crop_id).is_empty():
		plots[0].crop_id = "pumpkin"
		plots[0].remaining = 190.0
	if plots.size() > 1:
		plots[1].crop_id = "leafy"
		plots[1].remaining = 0.0
	app.desktop_view.refresh()
	await frames(10)
	await shoot("garden_default", app.companion_window)
	native_region_check("the default scale")
	app.set_companion_scale("garden", .75)
	await frames(12)
	await shoot("garden_min", app.companion_window)
	native_region_check("the minimum scale")
	app.set_companion_scale("garden", 2.4)
	await frames(12)
	await shoot("garden_large", app.companion_window)
	native_region_check("the maximum scale")
	app.set_companion_scale("garden", 2.0)
	await frames(8)
	app.open_manage_center("planting")
	await frames(10)
	await shoot("centre_planting", app.manage_window)
	app.model.state.camp.visitor = app.model.rules.visitors[1].id
	app.model.state.camp.visitor_seen = [app.model.rules.visitors[0].id]
	app.model.state.camp.visitor_gifted = [app.model.rules.visitors[0].id]
	app.model.camp_goals.select_actor("bigmouth")
	app.clear_notice()
	app.manage_center.open_page("companions")
	await frames(10)
	await shoot("centre_companions", app.manage_window)
	app.manage_center.pages.select_companion_tab("visitor")
	await frames(10)
	await shoot("centre_visitor_book", app.manage_window)
	app.close_manage_center()
	await frames(6)
	app.desktop_view.visitor_menu()
	await frames(10)
	await shoot("visitor_menu_detail", app.companion_menu)
	var hello_btn := find_button(app.companion_menu, "打招呼", true)
	if hello_btn != null:
		hello_btn.pressed.emit()
		await frames(10)
		await shoot("visitor_menu_reply", app.companion_menu)
	app.close_modal()
