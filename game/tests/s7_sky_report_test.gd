extends SceneTree
## Launch via the real main menu and lobby. All mouse events target only the test viewport.
const Scene = preload("res://scenes/garden_guard/app.tscn")
const Battle = preload("res://scripts/garden_guard/sky_battle.gd")
const Progress = preload("res://scripts/garden_guard/sky_progress.gd")
const Driver = preload("res://tests/sky_driver.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var view: Control
var win: Window
var checks := 0
var failures: Array[String] = []
var evidence := {}
var report: String
var native := false
var baseline := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		print("FAIL: ", label)

func frames(n := 4) -> void:
	for i in n:
		await process_frame

func click(node: BaseButton) -> bool:
	var ok: bool = node != null and node.is_visible_in_tree() and not node.disabled
	check(ok, "enabled player button: " + str(node))
	if not ok: return false
	var point := node.get_global_transform_with_canvas() * (node.size * .5)
	var viewport := node.get_window()
	if viewport.is_embedded():
		point = Vector2(viewport.position) + viewport.get_final_transform() * point
		viewport = root
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = Vector2.ONE
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = point
		event.global_position = point
		viewport.push_input(event, true)
	return true

func enter() -> bool:
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(16)
	app.close_modal()
	if not native:
		app.model.state.settings.arcade_scale = .75
	if "compact" in OS.get_cmdline_user_args():
		app.model.state.settings.reduced_motion = true
		app.model.state.settings.arcade_scale = 1.0 if native else .75
	check(app.store.folder == "user://test_garden_guard_s5" and not app.store.blocked and
		app.boss_key.runner.is_empty() and app.typing_input.worker == null, "isolated profile, no desktop input")
	if not click(app.main_view.get_node("ArcadeMenuButton")): return false
	await frames()
	if not click(app.arcade_hub.find_child("Arcade_play_sky", true, false)): return false
	await frames(6)
	win = app.companion_window
	if win.is_embedded(): win.position = Vector2i(16, 16)
	view = app.desktop_view.find_child("RadishSky", true, false)
	check(view != null and win.content_scale_size == Progress.CANVAS, "sky activity in portrait window")
	if view == null: return false
	view.set_process(false)
	if "compact" in OS.get_cmdline_user_args():
		check(view.art.reduced and (not native or win.size == Progress.CANVAS), "reduced motion and 1x native")
	await before_launch()
	return click(view.find_child("SkyLaunch", true, false))

func before_launch() -> void:
	pass

func snap(tag: String) -> void:
	if not native: return
	await RenderingServer.frame_post_draw
	var image := win.get_texture().get_image()
	check(image != null and image.save_png(report.get_base_dir() + "/" + tag + ".png") == OK, "game image " + tag)

func inspect_report(tag: String, sample := {}) -> void:
	var active: Dictionary = sample if not sample.is_empty() else view.activity()
	var won := str(active.phase) == "clear"
	view.queue_redraw()
	await frames()
	var action: Button = view.find_child("SkyContinue", true, false)
	var back: Button = view.find_child("SkySelect", true, false)
	check(action != null and back != null and not action.get_rect().intersects(back.get_rect()), tag + " actions separate")
	if action == null or back == null: return
	check(action.text == ("下一关" if won else "重新出发") and back.text == "返回选关", tag + " button captions")
	var row := {"stage": active.stage, "score": active.score, "coins": active.coins, "phase": active.phase,
		"wallet": app.model.state.profile.coins, "gear": active.next_loadout.duplicate(true), "size": str(win.size),
		"floats": app.resource_badges.get_child_count()}
	evidence[tag] = row
	if not baseline:
		var plate: Control = view.find_child("SkyReport", true, false)
		check(plate != null and row.floats == 0, tag + " result, no duplicate coin overlay")
		if plate == null: return
		check(plate.get_index() < mini(action.get_index(), back.get_index()), tag + " readings under both buttons")
		if won and int(active.stage) % 5 == 0:
			check("大型目标已击毁" in plate.get_node("Stage").text, tag + " major clear")
		check(plate.get_node("Outcome").text == ("航线已守住" if won else "航线失守"), tag + " explicit outcome")
		check(plate.get_node("Stage").text.begins_with("第 %d 关" % int(active.stage)), tag + " correct stage")
		check(plate.get_node("Score").text == app.model.Economy.format(active.score), tag + " score")
		check(plate.get_node("Coins").text == "+" + app.model.Economy.format(app.model.Economy.presented_amount(active, "coins")), tag + " shown credit")
		var boxes := [action.get_rect(), back.get_rect()]
		var widths := {}
		var rects := {}
		for label in plate.get_children():
			var face: Font = label.get_theme_font("font")
			var px: int = label.get_theme_font_size("font_size")
			var width: float = face.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var box: Rect2 = label.get_rect()
			var fits: bool = width <= box.size.x and box.end.x <= 350.0 and box.position.x >= 50.0
			for existing in boxes:
				fits = fits and not box.intersects(existing)
			check(fits and label.mouse_filter == Control.MOUSE_FILTER_IGNORE, tag + " contents fit: " + label.name + " " + str(box))
			rects[label.name] = [box.position.x, box.position.y, box.size.x, box.size.y]
			boxes.append(box)
			widths[label.name] = [label.text, width, px]
		row.labels = widths
		row.rects = rects
	await snap(tag)

# Visual boundary cases use a detached record; never put fixture values into gameplay or saves.
func inspect_sample(tag: String, sample: Dictionary) -> void:
	var plate: Control = view.controls.get_node_or_null("SkyReport")
	if plate == null: return
	plate.free()
	# A legacy report is a saved activity without a live battle object.
	# Do not lend temporary choices from the current sortie to the sample.
	var live: Battle = app.model.camp_goals.sky_run
	app.model.camp_goals.sky_run = null
	view.build_report(sample, sample.phase == "clear")
	view.controls.move_child(view.controls.get_node("SkyReport"), 0)
	await inspect_report(tag, sample)
	app.model.camp_goals.sky_run = live
	view.build_controls()
	await frames()

func pilot(b: Battle, time: float) -> void:
	Driver.salt = 1.0
	var target := Battle.HOME
	for i in int(time * 60):
		# Use the same authenticated Battle selection as the normal view.
		# The report fixture may also run against a card-free comparator.
		if b.cards != null and not b.cards.offer.is_empty():
			var want := "beam" if b.cards.picks.is_empty() else "beam_pair"
			var choice: String = want if want in b.cards.offer else b.cards.offer.front()
			var turn := b.cards.picks.size() + 1
			var chosen := b.choose_card(b.cards.activity_id,b.cards.attempt,turn,choice)
			check(chosen, "report pilot explicitly applies legal choice %d" % turn)
			if not chosen: return
		if i % 6 == 0: target = Driver.careful(b, target) if b.cards != null else Driver.choose(b, target)
		if b.phase == "boss": b.use_super()
		b.advance(1.0 / 60.0, Vector2.ZERO, target)
		b.sounds.clear()
		if b.phase in ["death", "crash", "won", "lost"]: break

func finish_loss(b: Battle) -> void:
	for i in 4:
		if b.hull == 0: break
		b.invincible = 0
		b.damage_player("test")
	check(b.phase == "crash" and view.find_child("SkyContinue", true, false) == null, "crash before result")
	for i in 55: view._process(.09)
	check(b.phase == "lost" and view.activity().phase == "lost", "defeat settled")

func exercise() -> void:
	var active: Dictionary = view.activity()
	var profile: Dictionary = app.model.state.profile
	var balance: int = profile.coins
	var completed: int = profile.arcade_completed
	var b: Battle = app.model.camp_goals.sky_run
	check(b != null and active.phase == "flight" and active.stage == 1, "launch stage one")
	if b == null: return
	finish_loss(b)
	check(profile.coins == balance and active.score == 0 and active.coins == 0, "zero loss")
	await inspect_report("lost_zero")
	if not click(view.find_child("SkyContinue", true, false)): return
	b = app.model.camp_goals.sky_run
	check(b.hull == 3 and b.power == 1 and active.phase == "flight" and active.stage == 1, "retry resets loadout")
	pilot(b, 205)
	check(b.phase == "death", "full campaign stage 1 flight")
	if b.phase != "death": return
	view._process(.017)
	check(active.phase == "clear" and view.find_child("SkyContinue", true, false) == null, "commit before death animation")
	for i in 55: view._process(.09)
	check(b.phase == "won" and active.score == b.score and active.coins > 0 and profile.coins == balance + active.coins, "clear paid once")
	await inspect_report("clear")
	if not baseline:
		var legacy := active.duplicate(true)
		legacy.stage = 5
		legacy.coins = 3
		legacy.erase("economy_version")
		await inspect_sample("major_legacy", legacy)
	var next_gear: Dictionary = active.next_loadout.duplicate(true)
	balance = profile.coins
	if not click(view.find_child("SkyContinue", true, false)): return
	b = app.model.camp_goals.sky_run
	check(next_gear.power > 1 and active.stage == 2 and active.phase == "flight"
		and b.loadout() == {"power":1,"weapons":[],"energy":0}, "stage 2 resets after real prior upgrades")
	if b.cards != null:
		check(b.cards.picks.is_empty() and b.cards.shield == 0, "stage 2 never inherits temporary perks")
	pilot(b, 14)
	finish_loss(b)
	check(active.score == b.score and active.coins > 0 and profile.coins == balance + active.coins, "legitimate credit on loss")
	balance = profile.coins
	await inspect_report("lost")
	if native and baseline:
		await create_timer(2.1).timeout
		await snap("lost_stable")
	if not baseline:
		# View-only boundary fixture. These numbers never enter the activity, settlement or save.
		var sample := active.duplicate(true)
		sample.score = Progress.SAVE_LIMIT
		sample.coins = Progress.Registry.Wallet.MAX_BALANCE
		sample.stage = Progress.SAVE_LIMIT
		await inspect_sample("max_digits", sample)
		if "compact" in OS.get_cmdline_user_args():
			app.adjust_arcade_scale(-.4)
			await frames()
			if win.is_embedded(): win.position = Vector2i(16, 16)
			check(win.size == Vector2i(240, 366), "minimum portrait size")
			await inspect_report("small_loss")
	check(profile.arcade_completed == completed + 3 and profile.coins == balance, "no extra completion or money on redraw")
	if not click(view.find_child("SkySelect", true, false)): return
	await frames()
	check(active.phase == "select" and view.find_child("SkyReport", true, false) == null and
		view.find_child("SkyStage2", true, false) != null and profile.coins == balance, "return to stage selector without rewards")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	native = DisplayServer.get_name() != "headless"
	baseline = "before" in args
	var data_root := OS.get_user_data_dir().replace("\\", "/").to_lower()
	if "--test-user" not in args or not ("/s5_s7_sky_report_test_" in data_root or "/sky_report_" in data_root):
		quit(2)
		return
	if native and not OS.get_environment("S6_PRIVATE_DESKTOP").begins_with("S6_X03_"):
		quit(2)
		return
	report = args[0]
	if await enter(): await exercise()
	app.audio.stop_all()
	check(app.flush_save() and not app.save_failure, "isolated save remains valid")
	app.queue_free()
	await frames()
	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": checks, "failures": failures, "cases": evidence}, "\t"))
	file.close()
	print("Sky report assertions: ", checks, "; failures: ", failures)
	quit(int(not failures.is_empty()))
