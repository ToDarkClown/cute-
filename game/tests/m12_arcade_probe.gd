extends "res://tests/s5_arcade_hub_test.gd"
## M12 art in the real arcade controls. No wager, purchase or reward operation.
const Art12 = preload("res://tests/m12_corgi_library.gd")
const OldArt = preload("res://scripts/garden_guard/art_library.gd")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var folder := args[0].get_base_dir()
	app = AppScene.instantiate()
	app.art = Art12.new()
	root.add_child(app)
	await frames()
	app.close_modal()
	var entry := await wait_for_entry()
	if entry == null:
		quit(1)
		return
	var coins: int = app.model.state.profile.coins
	var old := OldArt.new()
	var art: Art12 = app.art
	var cover := art.texture(Art12.SLOT_COVER)
	check(cover is Art12.ReelCover and cover.source == old.texture(Art12.SLOT_COVER), "frozen source with isolated reel layer")
	check(art.portrait("bigmouth") != old.portrait("bigmouth"), "F1 symbol")
	for item in Cards.catalog():
		if item.id == "bigmouth":
			var card := Cards.make_card(item, 1, art)
			check(card.front_texture == art.portrait("bigmouth") and card.album_print == art.texture("s4_photo_bigmouth"), "card both sides")
	entry.pressed.emit()
	await frames()
	var hub = app.arcade_hub
	if not hub.stalls.has("play_slots"):
		quit(1)
		return
	hub.scroll.ensure_control_visible(hub.stalls.play_slots)
	await frames()
	check(hub.stalls.play_slots.cover == cover, "prewarm preserves current cover")
	check(root.get_texture().get_image().save_png(folder.path_join("hub.png")) == OK, "cover screenshot")
	launch_from_hub("play_slots")
	await frames()
	check(app.model.state.camp.activity.get("kind") == "play_slots", "real machine")
	if app.companion_window.visible:
		check(app.companion_window.get_texture().get_image().save_png(folder.path_join("reels.png")) == OK, "reels screenshot")
	else:
		check(false, "machine viewport")
	app.desktop_view.exit_activity()
	await frames()
	check(hub.stalls.play_slots.cover == cover, "cover retained after return")
	check(coins == app.model.state.profile.coins, "wallet unchanged")
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures}))
	report.close()
	quit(0 if failures.is_empty() else 1)
