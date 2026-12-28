extends "res://tests/s5_arcade_hub_test.gd"
## Real native hub / cabinet / slot controls. The card sample is a presentation-only
## restoration of a fixed legacy receipt. Never buy a pack or place a stake.
const Art12 = preload("res://tests/m12_corgi_library.gd")
const OldArt = preload("res://scripts/garden_guard/art_library.gd")
const Identity = preload("res://scripts/garden_guard/m13_identity.gd")
const Opening = preload("res://scripts/card_pack/card_pack_opening.gd")
const SlotRules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")

var out_dir: String
var captured: Array[String] = []
var visited: Array[String] = []
var controls := {}

func toolbar_check(host: Control, id: String) -> void:
	var bar := host.find_child("ArcadeToolbar", true, false)
	var panel := host.find_child("ArcadeVolumeSettings", true, false) as Control
	check(bar != null and panel != null, id+" real toolbar and audio panel")
	if bar == null or panel == null: return
	var vol := bar.get_node_or_null("Volume") as Button
	var min_button := bar.get_node_or_null("Minimize") as Button
	check(vol != null and min_button != null, id+" volume / minimize controls present")
	var result := {"volume":false,"minimize_present":min_button!=null,"pause":"not on entry screen"}
	if vol != null:
		var start := panel.visible
		vol.pressed.emit()
		check(start != panel.visible, id+" volume toggled")
		vol.pressed.emit()
		check(start == panel.visible, id+" volume restored")
		result.volume = start == panel.visible
	var pause_button := bar.get_node_or_null("Pause") as Button
	if pause_button != null and not pause_button.disabled:
		var state: Dictionary = app.model.state.camp.activity
		var before: bool = bool(state.get("paused",false))
		pause_button.pressed.emit()
		check(bool(state.get("paused",false)) != before, id+" real pause")
		pause_button.pressed.emit()
		check(bool(state.get("paused",false)) == before, id+" real resume")
		result.pause = "pause and resume invoked"
	controls[id] = result

func snap(window: Window, key: String) -> void:
	await frames()
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	check(image != null and image.get_width() > 100 and image.get_height() > 100, key + " native framebuffer")
	if image != null and image.save_png(out_dir.path_join(key + ".png")) == OK:
		captured.append(key)
	else:
		check(false, "save " + key)

func card_demo(art: Art12, old: RefCounted) -> void:
	# Use a synthetic previously-paid record (IDs/coins only). The production
	# restoration code must reconstruct names/art at display time, not rewrite it.
	var record := {"id":"m13-preserved-sample", "style":"normal", "price":Cards.pack_price("normal"), "cards":[]}
	var dex := {}
	for id: String in ["bigmouth","healer","mushroom","fog","bell"]:
		record.cards.append({"id":id,"star":1,"coins":0,"first_copy":false})
		dex[id] = {"stars":[1],"count":1,"best_star":1}
	var frozen: Dictionary = record.duplicate(true)
	var payload := Cards.restore_pending(record, art)
	var historical := Cards.restore_pending(record, old)
	check(Cards.pending_record(payload) == record and record == frozen, "candidate round-trip preserves every legacy receipt field")
	check(Cards.pending_record(historical) == record, "old-art contrast preserves receipt")
	check(historical.cards[0].display_name != payload.cards[0].display_name, "historical and candidate display isolated in one process")
	for card in payload.cards:
		check(card.display_name == Identity.NAMES[String(card.card_id)], "restored card title: " + String(card.card_id))
	check(payload.cards[0].front_texture == art.portrait("bigmouth") and payload.cards[0].album_print == art.texture("s4_photo_bigmouth"), "F1 portrait and album on restored card")
	var opening := Opening.new()
	opening.reduced_motion = true
	app.add_child(opening)
	opening.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	opening.set_dex_context(func(): return {"card_dex":dex}, art.card_portrait, false, art)
	check(opening.open_pack(payload), "current production opening accepts presentation sample")
	await frames()
	opening.skip_to_results()
	await frames()
	check(opening._cards.size() == 5 and opening._cards[0]._title.text == "菜叶柯基", "actual current flipped card title")
	check(opening._cards[0]._art.texture == art.texture("s4_photo_bigmouth"), "actual current flipped card picture")
	await snap(root, "pack-result-controlled")
	opening._on_dex()
	await frames()
	var book = opening._dex_book
	check(is_instance_valid(book), "result -> real collection book")
	if is_instance_valid(book):
		var title: Label
		for label in book.find_children("*","Label",true,false):
			if label.text == "菜叶柯基":
				title = label
				break
		check(title != null, "owned collection cell caption")
		await snap(root, "pack-dex-controlled")
		if title != null:
			var tile = title.get_parent().get_parent()
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			tile.gui_input.emit(click)
			await frames()
			check(is_instance_valid(book._inspection), "real tile input -> inspect")
			if is_instance_valid(book._inspection):
				var inspected := false
				for child in book._inspection.find_children("*","Control",true,false):
					if child.get_script() == Opening.CardViewScript:
						inspected = child._title.text == "菜叶柯基" and child._art.texture == art.texture("s4_photo_bigmouth")
				check(inspected,"real enlarged card image and title")
				await snap(root,"pack-detail-controlled")
	opening.close_opening()
	opening.queue_free()
	await frames()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or "--m13" not in args or DisplayServer.get_name() == "headless":
		quit(2)
		return
	out_dir = args[0].get_base_dir()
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
	check(cover is Art12.ReelCover and cover.source == old.texture(Art12.SLOT_COVER), "original cabinet plus candidate F1 layer")
	check(art.portrait("bigmouth") != old.portrait("bigmouth"),"F1 differs from original")
	for line in Cards.catalog():
		var id: String = line.id
		var historical := Cards.make_card(line, 1, old)
		var shown := Cards.make_card(line, 1, art)
		check(shown.card_id == historical.card_id and historical.display_name == line.name and shown.display_name == Identity.name_for(id, line.name, line.kind == "guard"),"stable slot / display name: "+id)
	entry.pressed.emit()
	await frames()
	var hub = app.arcade_hub
	for game in Registry.entries():
		var id: String = game.id
		check(hub.stalls.has(id), "registered hub: " + id)
		if not hub.stalls.has(id):
			continue
		hub.scroll.ensure_control_visible(hub.stalls[id])
		await frames()
		if id == "play_slots":
			check(hub.stalls[id].cover == cover, "actual merged hub uses corrected cover")
			await snap(root,"hub-slots")
		launch_from_hub(id)
		if id == "play_pack":
			await wait_for_card()
			await frames()
			check(app.card_stage and is_instance_valid(app.card_opening),"actual merged pack stand launched")
			if is_instance_valid(app.card_opening):
				toolbar_check(app.modal, id)
				await snap(root, "play_pack")
				app.card_opening.close_opening()
		else:
			await frames()
			check(app.companion_window.visible and app.model.state.camp.activity.get("kind") == id, "native arcade launch: "+id)
			if app.companion_window.visible:
				toolbar_check(app.desktop_view, id)
				await snap(app.companion_window, id)
			if id == "play_slots":
				check(SlotRules.REEL_ACTORS[0] == "bigmouth", "reel permanent id unchanged")
				var machine: SlotView
				for child in app.desktop_view.get_children():
					if child.get_script() == SlotView:
						machine = child
				check(is_instance_valid(machine) and machine.portraits[0] == SlotView.trim_portrait(art.portrait("bigmouth")), "real first reel symbol uses F1")
			if id == "play_fruit":
				for i in SlotRules.FRUIT_ACTORS.size():
					check(SlotRules.fruit_label(i, old) == SlotRules.FRUIT_LABELS[i] and SlotRules.fruit_label(i, art) == Identity.name_for(SlotRules.FRUIT_ACTORS[i], SlotRules.FRUIT_LABELS[i], true), "fruit display-only symbol "+str(i))
			app.desktop_view.exit_activity()
		await frames()
		check(app.model.state.profile.coins == coins and app.arcade_hub_open, id+" returned without spending or winning")
		visited.append(id)
	check(visited.size()==9, "all nine registered games visited")
	app.close_arcade_hub()
	await frames()
	await card_demo(art,old)
	check(app.model.state.profile.coins==coins,"wallet unchanged throughout")
	var dest := FileAccess.open(args[0], FileAccess.WRITE)
	dest.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"visited":visited,"controls":controls,"captures":captured,"wagers":0,"purchases":0,"fixture":"fixed receipt rendered in actual controls, not an economic playthrough"}))
	dest.close()
	quit(0 if failures.is_empty() else 1)
