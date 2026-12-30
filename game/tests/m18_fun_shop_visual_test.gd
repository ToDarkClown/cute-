extends SceneTree
## Visible-window M18 showcase & QA verification script.
## Historical S5 host (not formal M20 QA), isolated --test-user. Captures
## 8 standardized visual verification screenshots to tmp/checks/m18_showcase/.

const FunShop18 := preload("res://scripts/garden_guard/m18_fun_shop.gd")
const AbstractSkins18 := preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const BattleFlair18 := preload("res://scripts/garden_guard/m18_battle_flair.gd")
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const FONT_PATH := "res://assets/fonts/noto_sans_cjk_sc_regular.otf"

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass

class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var app: Node
var assertions := 0
var failures: Array = []
var captures: Array = []
var out_dir := ""
var report_path := ""


func check(ok: bool, label: String) -> bool:
	assertions += 1
	if not ok:
		failures.append(label)
		push_error("M18_VISUAL FAIL: " + label)
	return ok


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		push_error("Isolated --test-user is required")
		quit(2)
		return
	report_path = args[0] if args.size() > 0 and args[0].ends_with(".json") else ""
	if report_path.is_empty() or not report_path.is_absolute_path():
		push_error("Provide the isolated runner's absolute report path")
		quit(2)
		return
	out_dir = report_path.get_base_dir().path_join("m18_showcase")
	DirAccess.make_dir_recursive_absolute(out_dir)
	Engine.set_meta("garden_guard_player", true)
	call_deferred("_run")


func _settle(frames: int = 8) -> void:
	for i in frames:
		await process_frame


func _capture(filename: String, vp: Viewport) -> void:
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var full := out_dir.path_join(filename)
	img.save_png(full)
	captures.append(full)
	check(FileAccess.file_exists(full) and img.get_width() > 64, "captured " + filename)


func _render_gallery(filename: String, size: Vector2i, fn: Callable) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := Node2D.new()
	canvas.draw.connect(fn.bind(canvas))
	vp.add_child(canvas)
	root.add_child(vp)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var img := vp.get_texture().get_image()
	var full := out_dir.path_join(filename)
	img.save_png(full)
	captures.append(full)
	check(FileAccess.file_exists(full), "rendered gallery " + filename)
	vp.queue_free()
	await process_frame


func _run() -> void:
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.preview = true
	root.add_child(app)
	await _settle(16)

	var m = app.model
	m.state.profile.coins = 999999
	m.state.profile.unlocked.assign(m.cosmetic_shop.guardians)
	# Buy flagship M18 items for full live showcase
	var buy_ids := [
		"m18_skin_corgi_stickdog", "m18_skin_cat_tissuebox", "m18_skin_chicken_ballhead",
		"m18_skin_bell_muyu", "m18_skin_longneck_laser", "m18_skin_slime_roomba",
		"m18_finish_holo", "m18_finish_missing", "m18_finish_fakepng",
		"m18_comp_fairy", "m18_comp_words", "m18_weather_stars", "m18_weather_money",
		"m18_over_vip", "m18_over_wifi", "m18_back_disco", "m18_back_magic",
		"m18_home_word3d", "m18_plot_excel", "m18_cart_shopping", "m18_basket_noodle",
		"m18_proj_slipper", "m18_ko_merit", "m18_sfx_muyu", "m18_cursor_stars",
	]
	for id in buy_ids:
		check(m.buy_cosmetic(id).is_empty(), "buy " + id)
	check(m.camp_goals.buy_toy(FunShop18.TOY_MUYU).is_empty(), "buy desktop muyu")
	check(m.camp_goals.buy_furniture(FunShop18.FURN_BOX).is_empty(), "buy desktop box")

	# Equip full stacked QQ-show on bigmouth & other guards + universal 3D WordArt home + global flair!
	check(m.cosmetic_shop.apply_outfit(m.state.profile, "bigmouth", {
		"skin": "m18_skin_corgi_stickdog",
		"color": "m18_finish_holo",
		"companion_fx": "m18_comp_fairy",
		"weather_fx": "m18_weather_stars",
		"overhead_fx": "m18_over_vip",
		"backdrop_fx": "m18_back_disco",
	}).is_empty(), "equip 6-slot stacked bigmouth")
	check(m.cosmetic_shop.apply_outfit(m.state.profile, "claude", {
		"skin": "m18_skin_cat_tissuebox",
		"companion_fx": "m18_comp_words",
		"weather_fx": "m18_weather_money",
		"overhead_fx": "m18_over_wifi",
		"backdrop_fx": "m18_back_magic",
	}).is_empty(), "equip stacked claude")
	check(m.cosmetic_shop.apply_outfit(m.state.profile, "slime", {"skin": "m18_skin_slime_roomba"}).is_empty(), "equip roomba slime")
	check(m.cosmetic_shop.apply_outfit(m.state.profile, "scene_home", {"global_skin": "m18_home_word3d"}).is_empty(), "equip 3D word home")
	check(m.cosmetic_shop.apply_outfit(m.state.profile, "scene_plot", {"skin": "m18_plot_excel"}).is_empty(), "equip excel plot")
	check(m.cosmetic_shop.apply_outfit(m.state.profile, FunShop18.GLOBAL_TARGET, {
		"projectile_fx": "m18_proj_slipper",
		"ko_fx": "m18_ko_merit",
		"sfx_pack": "m18_sfx_muyu",
		"cursor_fx": "m18_cursor_stars",
	}).is_empty(), "equip global flair")
	app.sync_m18_global_flair()

	# --- Shot 01: Main shop "抽象精选" tab ---
	app.open_shop()
	var deadline := Time.get_ticks_msec() + 5000
	while not app.shop_open() and Time.get_ticks_msec() < deadline:
		await process_frame
	app.clear_notice()
	await _settle(24)
	check(is_instance_valid(app.shop_view), "main shop opened")
	if is_instance_valid(app.shop_view):
		app.shop_view.change_scope("featured")
		await _settle(12)
		await _capture("01_shop_featured.png", get_root())

		# --- Shot 02: Fitting room 6-slot stacking + random button ---
		app.shop_view.change_scope("guardian")
		app.shop_view.target = "bigmouth"
		app.shop_view.drafts.erase("bigmouth")
		app.shop_view.refresh()
		await _settle(14)
		check(app.shop_view.slots.get_child_count() >= 6, "fitting room shows 6 stacked slot chips (actual %d)" % app.shop_view.slots.get_child_count())
		check(is_instance_valid(app.shop_view.random_button) and app.shop_view.random_button.visible, "random abstract button visible")
		await _capture("02_fitting_stacking.png", get_root())

		app.close_modal()
		await _settle(8)

	# --- Shot 03: 8 Guardians Abstract Skin Gallery (clean side-by-side comparison) ---
	var font := load(FONT_PATH) as Font
	var g_skins := [
		["m18_skin_corgi_stickdog", "菜叶柯基·发光火柴狗"],
		["m18_skin_corgi_cabbage", "菜叶柯基·咬人大白菜"],
		["m18_skin_cat_tissuebox", "萝卜猫·猫耳抽纸盒"],
		["m18_skin_chicken_ballhead", "鸡太美·中分假发篮球"],
		["m18_skin_healer_thermos", "叶帽医师·多喝热水杯"],
		["m18_skin_longneck_laser", "长颈哨兵·发光激光线"],
		["m18_skin_fog_word3d", "雾团守护·3D大字雾"],
		["m18_skin_mushroom_cooker", "蘑菇投手·喷孢子电饭煲"],
		["m18_skin_bell_muyu", "铃铛团子·电子功德木鱼"],
		["m18_skin_slime_roomba", "史莱姆·扫地机器人"],
	]
	var g_tex: Array[Texture2D] = []
	for pair in g_skins:
		g_tex.append(AbstractSkins18.item_icon(pair[0]))
	await _render_gallery("03_guard_abstract_gallery.png", Vector2i(1180, 520), func(c: CanvasItem) -> void:
		c.draw_rect(Rect2(0, 0, 1180, 520), Color("f5eedc"))
		for i in g_skins.size():
			var gx := i % 5
			var gy := i / 5
			var ox := 20 + gx * 230
			var oy := 18 + gy * 246
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("fffaf0")
			sb.border_color = Color("c9b392")
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(12)
			c.draw_style_box(sb, Rect2(ox, oy, 214, 230))
			if g_tex[i] != null:
				c.draw_texture_rect(g_tex[i], Rect2(ox + 22, oy + 10, 170, 170), false)
			c.draw_string(font, Vector2(ox + 14, oy + 210), g_skins[i][1], HORIZONTAL_ALIGNMENT_CENTER, 186, 16, Color("3b241c")))

	# --- Shot 04: Abstract Scenes & Dual-State 3D Granary Gallery ---
	var s_items := [
		[AbstractSkins18.scene_texture("m18_home_word3d", "default"), "3D彩虹大字「仓库」(完好)"],
		[AbstractSkins18.scene_texture("m18_home_word3d", "damaged"), "3D彩虹大字「仓库」(受损)"],
		[AbstractSkins18.scene_texture("m18_home_winpopup", "default"), "弹窗「仓库.exe」"],
		[AbstractSkins18.scene_texture("m18_plot_excel", "default"), "Excel 表格田"],
		[AbstractSkins18.scene_texture("m18_cart_shopping", "default"), "超市购物车"],
		[AbstractSkins18.scene_texture("m18_basket_noodle", "default"), "巨型泡面桶"],
	]
	await _render_gallery("04_scene_abstract_gallery.png", Vector2i(1140, 620), func(c: CanvasItem) -> void:
		c.draw_rect(Rect2(0, 0, 1140, 620), Color("eef2e6"))
		for i in s_items.size():
			var gx := i % 3
			var gy := i / 3
			var ox := 24 + gx * 370
			var oy := 22 + gy * 292
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("fffdf6")
			sb.border_color = Color("b6c4a4")
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(14)
			c.draw_style_box(sb, Rect2(ox, oy, 350, 272))
			var tex: Texture2D = s_items[i][0]
			if tex != null:
				var sz := tex.get_size()
				var fit := minf(318.0 / maxf(1.0, sz.x), 210.0 / maxf(1.0, sz.y))
				var ds := sz * fit
				c.draw_texture_rect(tex, Rect2(Vector2(ox + 175 - ds.x * 0.5, oy + 116 - ds.y * 0.5), ds), false)
			c.draw_string(font, Vector2(ox + 16, oy + 252), s_items[i][1], HORIZONTAL_ALIGNMENT_CENTER, 318, 17, Color("35251c")))

	# --- Shot 05: Live Battle with 3D WordArt Home + Stacked QQ-show + Flying Slipper + Merit KO ---
	m.start_mission(false, "G001")
	m.state.battle.food = 40
	m.place("bigmouth", 0)
	m.place("claude", 1)
	m.start_wave()
	app.paused = false
	for step_i in 45:
		m.tick()
	app.main_view.refresh()
	app.main_view.sync_actors()
	# Inject live visible projectile & KO burst so the screenshot freezes mid-action!
	app.main_view.battle_fx.custom_projectile_skin = "m18_proj_slipper"
	app.main_view.battle_fx.launch("leaf", Vector2(430, 230), Vector2(610, 250), 0.8)
	app.main_view.battle_fx.launch("paper", Vector2(460, 320), Vector2(640, 280), 0.8)
	app.main_view.battle_fx.advance(0.35)
	app.main_view.ko_overlay.spawn_ko("m18_ko_merit", Vector2(560, 220), false)
	app.main_view.ko_overlay.spawn_ko("m18_ko_duang", Vector2(650, 315), false)
	app.main_view.ko_overlay.advance(0.22)
	await _settle(12)
	await _capture("05_battle_live_flair.png", get_root())

	# --- Shot 06: Same Battle in Compact FX Mode ---
	m.state.settings["battle_cosmetic_fx_compact"] = true
	app.main_view.sync_actors()
	await _settle(10)
	await _capture("06_battle_compact_mode.png", get_root())
	m.state.settings["battle_cosmetic_fx_compact"] = false

	# --- Shot 07: S6 Desktop Pet with Stacked QQ-Show & Zero-Expansion Passthrough Proof ---
	m.state.camp.selected_companion_id = "bigmouth"
	m.state.camp.guardian = "bigmouth"
	m.state.mode = "pet"
	app.apply_mode()
	await _settle(14)
	if is_instance_valid(app.desktop_view) and is_instance_valid(app.companion_window):
		var poly_stacked: PackedVector2Array = app.desktop_view.input_polygon()
		await _capture("07_desktop_pet_qqshow.png", app.companion_window)
		# Compare against baseline (no dynamic QQ-show layers): polygon must be identical!
		var saved_bm: Dictionary = m.state.profile.cosmetics.equipped.get("bigmouth", {}).duplicate(true)
		m.cosmetic_shop.apply_outfit(m.state.profile, "bigmouth", {"skin": "m18_skin_corgi_stickdog"})
		app.desktop_view.refresh()
		await _settle(6)
		var poly_plain: PackedVector2Array = app.desktop_view.input_polygon()
		check(poly_stacked.size() >= 3 and poly_stacked == poly_plain,
			"M18 dynamic QQ-show layers add ZERO pixels to S6 pet passthrough polygon (%d pts)" % poly_stacked.size())
		m.cosmetic_shop.apply_outfit(m.state.profile, "bigmouth", saved_bm)
		app.desktop_view.refresh()

	# --- Shot 08: Embedded Garden Shop with Global FX Live Demo ---
	m.state.mode = "garden"
	app.apply_mode()
	await _settle(10)
	app.open_manage_center("shop")
	await _settle(14)
	if is_instance_valid(app.manage_center) and is_instance_valid(app.manage_center.shop_host):
		var eshop = app.manage_center.shop_host
		eshop.change_scope("global")
		if eshop.app.model.cosmetic_shop.by_id.has("m18_proj_slipper"):
			eshop.selected = eshop.app.model.cosmetic_shop.by_id["m18_proj_slipper"]
			eshop.refresh()
		await _settle(12)
		await _capture("08_embedded_garden_shop.png", app.manage_window)
		app.close_manage_center()
		await _settle(6)

	Engine.remove_meta("garden_guard_player")
	if not report_path.is_empty():
		var f := FileAccess.open(report_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({
				"assertions": assertions,
				"failures": failures,
				"captures": captures,
				"passed": failures.is_empty(),
			}, "  "))
			f.close()
	print("M18_VISUAL assertions=%d failures=%d captures=%d" % [assertions, failures.size(), captures.size()])
	quit(0 if failures.is_empty() else 1)
