extends SceneTree
## S6 桌宠菜单取证：按顺序打开两个模式与三个二级面板，截图并检查尺寸。
## 只读界面，不改业务数据（购买类按钮不点击）。
var app: Node
var assertions := 0
var failures := []
var folder := ""

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func desktop_grab(name: String, window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var path: String = folder.path_join(name + ".png")
	var script := "from PIL import ImageGrab; im=ImageGrab.grab(); im.save(r'%s'); print('ok')" % path
	OS.execute("python", ["-c", script])
	var rect := {"x": window.position.x, "y": window.position.y, "w": window.size.x, "h": window.size.y}
	var file := FileAccess.open(folder.path_join(name + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(rect))
	file.close()

func shot(name: String, window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	if image != null:
		image.save_png(folder.path_join(name + ".png"))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0].get_base_dir().path_join("s6_pet_menu")
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(6)
	app.switch_mode("pet")
	await frames(4)

	app.s4_menu.pet_menu()
	await frames(4)
	var pet_size: Vector2i = app.companion_menu.size
	check(app.companion_menu.visible, "pet menu opens")
	check(pet_size.x <= 560 and pet_size.y <= 620, "pet menu stays compact (%s)" % pet_size)
	check(not is_instance_valid(app.companion_menu_scroll), "pet menu has no scroll container")
	await shot("01_pet_menu", app.companion_menu)
	if "--viewport-only" not in args:
		desktop_grab("desktop_pet_menu", app.companion_menu)

	app.s4_menu.pet_menu()
	await frames(2)
	app.s4_menu.pet_menu_ui().companions()
	await frames(4)
	check(app.companion_menu.visible, "companion picker opens")
	await shot("02_companions", app.companion_menu)

	app.s4_menu.pet_menu_ui().cosmetics("head")
	await frames(4)
	check(app.companion_menu.visible, "cosmetic panel opens")
	await shot("03_cosmetics", app.companion_menu)
	var scroll: ScrollContainer = app.companion_menu_scroll
	app.menu_height = 150
	app.menu_fitted_height = 150
	app.place_companion_menu()
	await frames(4)
	var scrollbar := scroll.get_v_scroll_bar()
	check(scrollbar.max_value > scrollbar.page, "cosmetic rows scroll inside a short window")
	scroll.scroll_vertical = ceili(scrollbar.max_value)
	await frames(2)
	check(is_equal_approx(scrollbar.value + scrollbar.page, scrollbar.max_value),
		"scrolling reaches the cosmetic panel's bottom padding")

	app.s4_menu.pet_menu_ui().furniture()
	await frames(4)
	check(app.companion_menu.visible, "furniture panel opens")
	await shot("04_furniture", app.companion_menu)

	app.s4_menu.pet_menu_ui().settings()
	await frames(4)
	check(app.companion_menu.visible, "settings panel opens")
	await shot("05_settings", app.companion_menu)
	app.close_modal()

	app.switch_mode("typing")
	await frames(6)
	app.s4_menu.typing_menu()
	await frames(4)
	var typing_size: Vector2i = app.companion_menu.size
	check(app.companion_menu.visible, "typing menu opens")
	check(typing_size.y <= pet_size.y, "typing menu is not taller than the pet menu (%s vs %s)" % [typing_size, pet_size])
	check(app.companion_menu_body.find_child("typing_scale_slider", true, false) != null, "typing size slider is inline")
	await shot("06_typing_menu", app.companion_menu)

	app.s4_menu.pet_menu_ui().typing_companions()
	await frames(4)
	var picker: GridContainer = app.companion_menu_body.get_child(1)
	check(picker.columns == 3 and picker.get_child_count() == 3, "typing picker has one compact row")
	check(picker.get_combined_minimum_size().x <= picker.size.x and picker.get_child(0).size.x >= 80.0,
		"the cards fit across the available width")
	check(app.companion_menu.size.y < typing_size.y, "typing picker is shorter than its main menu")
	await shot("08_typing_companions", app.companion_menu)

	app.s4_menu.pet_menu_ui().settings()
	await frames(4)
	check(app.companion_menu.visible, "typing settings opens")
	await shot("07_typing_settings", app.companion_menu)
	app.close_modal()

	var report := {"assertions": assertions, "failures": failures, "pet_menu": [pet_size.x, pet_size.y],
		"typing_menu": [typing_size.x, typing_size.y]}
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
