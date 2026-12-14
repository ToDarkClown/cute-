extends SceneTree
## Cross-feature source smoke, using the same app.tscn and controls as a normal game.
## Run with --headless --script res://tests/global_qa_smoke.gd -- <report> --test-user [--restore]
## Fresh and restore share a disposable APPDATA; never use the player's default profile.

const APP = preload("res://scenes/garden_guard/app.tscn")
var app: Node
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures.append(name)
		push_error(name)

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func press(name: String) -> void:
	var button := app.main_view.find_child(name, true, false) as Button
	check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, name + " is available")
	if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled:
		button.pressed.emit()
	await frames()

func mode_is(expected: String) -> void:
	check(app.model.state.mode == expected, expected + " model mode")
	if expected == "main":
		check(not app.small_mode() and app.main_view.is_visible_in_tree(), "main owns the board")
	else:
		check(app.small_mode() and app.companion_window.visible, expected + " owns the companion window")
		check(not app.main_view.is_visible_in_tree(), expected + " hides the old board")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not "--test-user" in args or DisplayServer.get_name() != "headless":
		quit(2)
		return
	var restore := "--restore" in args
	app = APP.instantiate()
	root.add_child(app)
	await frames(12)
	var b: Dictionary = app.model.state.battle
	check(b.level == "G001", "normal fresh / restored G001")
	check(app.model.state.profile.coins == 6000, "starting / restored wallet")
	check(not app.store.blocked and not app.save_failure, "isolated save available")
	app.close_modal()
	if restore:
		mode_is("typing")
		check(b.phase == "battle" and b.tick > 0 and app.paused, "restored active wave waits for Continue")
		var old_tick: int = b.tick
		app.switch_mode("main")
		await frames()
		mode_is("main")
		await frames(10)
		check(b.tick == old_tick, "no silent advancement of the restored wave")
		await press("StartGuardButton")
		await create_timer(0.20).timeout
		check(not app.paused and b.tick > old_tick, "Continue resumes the restored wave")
	else:
		mode_is("main")
		check(b.phase == "prep", "fresh prep")
		await press("GardenModeButton")
		mode_is("garden")
		app.switch_mode("main")
		await frames()
		mode_is("main")
		await press("PetModeButton")
		mode_is("pet")
		app.switch_mode("main")
		await frames()
		await press("ArcadeMenuButton")
		check(app.arcade_hub_open and app.arcade_hub.is_visible_in_tree(), "arcade opens from main")
		check(not app.main_view.is_visible_in_tree() and app.arcade_hub.stalls.size() == 9, "arcade replaces board, has all nine entries")
		app.close_arcade_hub()
		await frames()
		check(not app.arcade_hub_open and not app.arcade_hub.is_visible_in_tree(), "arcade closes cleanly")
		mode_is("main")
		app.open_settings()
		await frames()
		check(app.modal_open, "main settings opens after returning from arcade")
		app.close_modal()
		app.main_view.plot_action(0)
		check(app.model.place("bigmouth", 0), "place G001 guardian after mode transitions")
		app.main_view.refresh()
		await press("StartGuardButton")
		await create_timer(0.20).timeout
		check(b.phase == "battle" and b.tick > 0, "starts real wave")
		await press("TypingModeButton")
		mode_is("typing")
		var old_tick: int = b.tick
		await create_timer(0.20).timeout
		check(old_tick == b.tick and app.paused, "typing freezes the wave")
		check(app.model.state.profile.coins == 6000, "switching alone does not change wallet")
	# The normal quit handler drains the worker then writes the latest live
	# state. Calling flush_save alone is not a substitute for the final write.
	app.quit_game()
	check(app.quitting and not app.save_failure, "normal quit committed disposable profile")
	var out := FileAccess.open(args[0], FileAccess.WRITE)
	if out == null:
		push_error("Cannot write global QA smoke report")
		quit(2)
		return
	out.store_string(JSON.stringify({"checks": checks, "failures": failures, "restore": restore}, "\t"))
	out.close()
	print("GLOBAL_QA_SMOKE ", checks, " checks, ", failures.size(), " failures")
	if not app.quitting:quit(1)

