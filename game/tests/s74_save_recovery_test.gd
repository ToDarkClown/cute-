extends SceneTree
## Replays the real "keep original, use independent new save" button in an isolated profile.
const Scene = preload("res://scenes/garden_guard/app.tscn")
const Store = preload("res://scripts/garden_guard/save_store.gd")
const PRIMARY := "user://test_garden_guard_s5"
const BUTTON_TEXT := "保留原档，使用独立新档"
var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("RECOVERY: " + message)

func search_button(node: Node) -> Button:
	if node is Button and node.text == BUTTON_TEXT:
		return node
	for child in node.get_children():
		var result := search_button(child)
		if result != null:
			return result
	return null

func run() -> void:
	var user_dir := OS.get_user_data_dir().simplify_path().replace("\\", "/").to_lower()
	if "--test-user" not in OS.get_cmdline_user_args() or not "/s74_recovery_" in user_dir:
		push_error("Requires --test-user and the isolated s74_recovery_* environment.")
		quit(2)
		return
	if DirAccess.dir_exists_absolute(PRIMARY) or DirAccess.make_dir_recursive_absolute(PRIMARY) != OK:
		push_error("Requires a fresh isolated test directory.")
		quit(2)
		return
	var primary := PRIMARY + "/save.json"
	var backup := PRIMARY + "/save.bak.json"
	for path in [primary, backup]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("[]")
		file.close()
	var primary_hash := FileAccess.get_sha256(primary)
	var backup_hash := FileAccess.get_sha256(backup)
	var app: Node = Scene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	check(app.store.blocked and app.modal_open, "unreadable primary and backup show recovery modal")
	check(str(app.model.state.battle.level) == "G001", "normal startup background is G001")
	var button := search_button(app)
	check(button != null, "actual recovery button exists")
	if button != null:
		button.pressed.emit()
		await process_frame
		check(not app.modal_open and not app.store.blocked, "recovery button exits modal normally")
		check(app.store.folder != PRIMARY and str(app.store.folder).begins_with("user://garden_guard_recovery_"), "recovery uses a separate profile")
		check(str(app.model.state.battle.level) == "G001", "recovery starts at official G001")
		check(str(app.model.state.battle.phase) == "prep" and not app.paused, "fresh battle preparation is not left paused")
		check(app.main_view.route_surface.visual_theme_id == "s74_spring_region", "spring visuals active immediately")
		check(app.main_view.atmosphere_pilot.mode == "spring", "G001 petal pilot active immediately")
		check(app.model.state.profile.cleared.is_empty(), "genuinely fresh progression")
		check(app.flush_save(), "recovery save completes")
		var reader := Store.new()
		reader.folder = app.store.folder
		var saved: Variant = reader.load_state()
		check(saved is Dictionary and str(saved.battle.level) == "G001", "new file reads back as G001")
		check(FileAccess.get_sha256(primary) == primary_hash and FileAccess.get_sha256(backup) == backup_hash,
			"original primary and backup bytes are unchanged")
	print("RECOVERY_TEST ", checks, " checks, ", failed, " failures")
	quit(int(failed > 0))
