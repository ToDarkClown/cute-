extends SceneTree
const CardCollection = preload("res://scripts/garden_guard/s5_card_collection.gd")

var app: Node
var assertions = 0
var failures: Array = []
var captures: Array = []
var folder: String
func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	assertions += 1
	if not value: failures.append(message); push_error(message)
func settle() -> void:
	for i in range(5): await process_frame
func click(control: Control, mouse_button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	if control.name.begins_with("Product_"):
		control.get_parent().get_parent().ensure_control_visible(control)
		await settle()
	elif is_instance_valid(app.companion_menu_scroll) and app.companion_menu_scroll.is_ancestor_of(control):
		app.companion_menu_scroll.ensure_control_visible(control)
		await settle()
	var event = InputEventMouseButton.new()
	event.position = control.get_global_rect().get_center()
	event.button_index = mouse_button
	event.pressed = true
	control.get_window().push_input(event, true)
	event.pressed = false
	control.get_window().push_input(event, true)
	await settle()
func storefront_ready() -> bool:
	var deadline := Time.get_ticks_msec() + 3000
	while not app.shop_open() and Time.get_ticks_msec()<deadline:await process_frame
	if not app.shop_open():return false
	await settle()
	return true
func label_with_text(parent: Node, title: String) -> Label:
	for label in parent.find_children("*", "Label", true, false):
		if label.text == title: return label
	return null
func button_with_text(parent: Node, title: String) -> Button:
	for button in parent.find_children("*", "Button", true, false):
		if button.text == title: return button
	return null
func active_shop() -> Control:
	if is_instance_valid(app.manage_center) and is_instance_valid(app.manage_center.shop_host):
		return app.manage_center.shop_host
	return app.shop_view
func product(id: String) -> Control:
	return active_shop().grid.find_child("Product_" + id, false, false)
func capture(name: String, viewport: Viewport) -> void:
	await RenderingServer.frame_post_draw
	var path = folder + "/" + name + ".png"
	viewport.get_texture().get_image().save_png(path)
	captures.append(path)
func fit(shop: Control, description: String) -> void:
	for control in [shop.wallet, shop.targets, shop.grid.get_parent(), shop.slots, shop.buy_button, shop.apply_button, shop.clip_picker, shop.compare_button, shop.reset_button]:
		var rect: Rect2 = control.get_global_rect()
		check(rect.position.x >= -1 and rect.end.x <= shop.size.x + 1 and rect.position.y >= -1 and rect.end.y <= shop.size.y + 1, description + " control stays inside window: " + str(control))
func run() -> void:
	var report = OS.get_cmdline_user_args()[0]
	folder = report.get_base_dir() + "/shop_screenshots"
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await settle()
	app.set_process(false)
	app.close_modal()
	app.model.add_coins(300000)
	var guardian_names := {"deepseek":"鸡太美", "claude":"萝卜猫"}
	for actor in guardian_names:
		var expected: String = guardian_names[actor]
		check(app.model.lookup(app.model.data.guardians,actor).name == expected, "recruit and companion use " + expected)
		check(app.model.definition(actor).name == expected, "current battle definition uses " + expected)
	check(app.cosmetic_visuals.ready(), "all production artwork installed")
	var main_shop_button: Button = app.main_view.get_node("CosmeticShopButton")
	var talents_button := button_with_text(app.main_view, "天赋树")
	check(main_shop_button.position.y == talents_button.position.y
		and main_shop_button.get_rect().end.x < talents_button.position.x,
		"main shop and talents share the top navigation row")
	await click(main_shop_button)
	check(await storefront_ready(), "main navigation opens the storefront")
	if "--preview-only" in OS.get_cmdline_user_args():
		app.set_process(true)
		await verify_actor_preview(app.shop_view)
		await finish_report(report)
		return
	fit(app.shop_view, "main")
	await capture("main_storefront", root)
	var shop = app.shop_view
	var listed_guardians: Array = []
	for index in range(shop.targets.item_count):
		listed_guardians.append(shop.targets.get_item_metadata(index))
	check(listed_guardians == app.main_view.guard_buttons.map(func(button): return button.actor_id),
		"shop guardian dropdown follows the main field roster order")
	var expected_order := ["bigmouth", "healer", "fog", "bell", "longneck", "deepseek", "claude", "mushroom"]
	var authored_order: Array = app.model.data.guardians.map(func(row): return row.id)
	var ordered_by_live_cost := listed_guardians.size() == authored_order.size() and listed_guardians.all(func(id): return id in authored_order)
	for i in range(1, listed_guardians.size()):
		var a: String = listed_guardians[i - 1]
		var b: String = listed_guardians[i]
		var cost_a: int = app.model.stats(a).cost
		var cost_b: int = app.model.stats(b).cost
		ordered_by_live_cost = ordered_by_live_cost and (cost_a < cost_b or (cost_a == cost_b and authored_order.find(a) < authored_order.find(b)))
	check(ordered_by_live_cost and not listed_guardians.is_empty() and listed_guardians.count("bigmouth") == 1,
		"guardians sort by ascending current recruitment food with stable ties")
	var first_page: Array = CardCollection.dex_pages()[0]
	var sorted_cards := CardCollection.sort_page(first_page, {"mushroom": {"stars": [1]}})
	var card_guardians := sorted_cards.filter(func(cell): return cell.entry.kind == "guard")
	check(card_guardians.map(func(cell): return cell.id) == expected_order,
		"card dex guard order stays consistent when only the highest-cost guardian is collected")
	check(not shop.buy_button.visible and shop.apply_button.disabled, "empty selection hides purchase and disables apply")
	check(shop.preview_panel.is_ancestor_of(shop.slots) and shop.preview_panel.is_ancestor_of(shop.clip_picker)
		and not shop.preview_panel.is_ancestor_of(shop.apply_button),
		"fitting tools sit with the main character preview; the single action lives in the shelf footer")
	var detail_bounds: Rect2 = shop.detail.get_rect()
	var shelf_bounds: Rect2 = shop.scroll.get_rect()
	var product_detail: String = shop.detail.text
	shop.show_transaction_notice("操作反馈在独立图层\n即使有多行也会保留商品说明")
	await settle()
	check(app.toast.visible and shop.detail.visible and shop.detail.text == product_detail
		and shop.detail.get_rect() == detail_bounds and shop.scroll.get_rect() == shelf_bounds,
		"multiline transaction feedback leaves product details and shelf layout unchanged")
	shop.clear_transaction_notice()
	var original_coins = app.model.state.profile.coins
	var original_camp = app.model.state.camp.duplicate(true)
	await click(product("straw_hat"))
	check(shop.draft().head == "straw_hat", "actual product click immediately tries on hat")
	check(app.model.cosmetic_shop.outfit(app.model.state.profile, "bigmouth").is_empty(), "try-on does not equip")
	check(app.model.state.profile.coins == original_coins, "try-on does not spend")
	check(not shop.buy_button.disabled, "unowned affordable product can be purchased")
	var rig = shop.preview_sprite.get_meta("cosmetic_rig")
	await click(shop.compare_button)
	check(shop.comparing and not rig.head.visible and shop.draft().head == "straw_hat", "compare displays saved appearance without changing the draft")
	await click(shop.compare_button)
	check(not shop.comparing and rig.head.visible, "compare returns to the try-on")
	await click(shop.reset_button)
	check(shop.draft().is_empty() and not shop.buy_button.visible, "reset clears the draft and the purchase selection")
	app.model.state.profile.coins = 0
	await click(product("straw_hat"))
	check(shop.buy_button.disabled and "还差 5,400 金币" in shop.detail.text, "unaffordable product shows the amount missing")
	check(shop.shortage_help.visible and shop.shortage_help.tooltip_text == "通关或在小院收菜可获得金币。",
		"coin shortage explains how to earn coins")
	await capture("main_try_on", root)
	await click(shop.scope_buttons.toys)
	check(not shop.shortage_help.visible, "switching tabs clears the previous shortage hint")
	await click(product("bell_ball"))
	check(shop.buy_button.disabled and shop.shortage_help.visible and shop.shortage_help.tooltip_text == shop.COIN_SOURCE_HINT,
		"toy purchases show the same coin shortage help")
	await click(shop.scope_buttons.guardian)
	await click(product("straw_hat"))
	app.model.state.profile.coins = original_coins
	shop.refresh()
	await settle()
	check(not shop.shortage_help.visible, "restored coins hide the help before purchase")
	await click(shop.buy_button)
	check(app.model.state.profile.coins == original_coins - 5400, "actual purchase charges exactly once")
	check("straw_hat" in app.model.state.profile.cosmetics.owned, "actual purchase grants ownership")
	check(shop.buy_button.disabled, "owned purchase button disabled")
	shop.buy_selected()
	check(app.model.state.profile.coins == original_coins - 5400, "duplicate callback cannot charge twice")
	await click(shop.apply_button)
	check(app.model.cosmetic_shop.outfit(app.model.state.profile, "bigmouth").head == "straw_hat", "apply saves formal outfit")
	check(app.store.load_state().profile.cosmetics.equipped.bigmouth.head == "straw_hat", "formal outfit survives disk read")
	shop.category_picker.select(1)
	shop.category_picker.item_selected.emit(1)
	await settle()
	check(product("straw_hat") != null and shop.grid.get_child_count() > 0
		and shop.grid.get_children().all(func(tile): return app.model.cosmetic_shop.by_id[str(tile.name).trim_prefix("Product_")].kind == "hat"),
		"category filters the shelf")
	check(shop.draft().head=="straw_hat","filtering preserves try-on combination")
	shop.change_scope("owned")
	await settle()
	check(shop.grid.get_child_count()==1 and product("straw_hat")!=null,"wardrobe shows only purchased applicable products")
	shop.change_scope("guardian")
	shop.target = "claude"
	shop.change_scope("guardian")
	await settle()
	check(shop.targets.get_selected_metadata() == "claude", "guardian selection is preserved after rebuilding the ordered dropdown")
	check(shop.target_name("claude") == "萝卜猫", "shop uses the guardian display name")
	check(shop.target_name("deepseek") == "鸡太美", "shop uses the expanded guardian display name")
	await click(product("claude_garden"))
	check(shop.preview_sprite.sprite_frames == app.cosmetic_visuals.frames("claude", "life", {"skin":"claude_garden"}), "complete skin uses its actual animation resource")
	check(shop.buy_button.disabled, "locked guardian skin purchase gated")
	check(shop.apply_button.disabled, "unowned combination cannot be applied")
	shop.show_action("eat")
	await settle()
	check(shop.clip_picker.get_item_metadata(shop.clip_picker.selected)=="eat" and shop.transaction_notice.is_empty(),"action label matches preview and old transaction notices do not carry to another product")
	check(app.model.state.camp == original_camp, "preview eating and actions do not alter real camp state")
	await capture("main_claude_skin", root)
	shop.preview_sprite.pause()
	shop.preview_sprite.set_frame_and_progress(2, .35)
	await click(product("claude_coco"))
	check(shop.preview_sprite.sprite_frames == app.cosmetic_visuals.frames("claude", "life", {"skin":"claude_coco"}), "disguise uses its own life animation")
	check(shop.preview_sprite.animation == "eat" and shop.preview_sprite.frame == 2
		and is_equal_approx(shop.preview_sprite.frame_progress, .35), "same guardian try-on preserves the current action and phase")
	check(shop.buy_button.disabled, "disguise follows Claude's unlock gate")
	await capture("main_claude_coco", root)
	app.close_modal()
	await settle()
	check(not app.shop_open(), "closing shop ends preview")
	await app.open_shop()
	await settle()
	shop = app.shop_view
	shop.change_scope("monster")
	for i in range(shop.targets.item_count):
		if shop.targets.get_item_metadata(i) == "shell_slime":
			shop.targets.select(i)
			shop.targets.item_selected.emit(i)
			break
	await settle()
	check(shop.target == "shell_slime", "new monster is selectable from the normal storefront")
	await click(product("shell_slime_fieldwear"))
	check(shop.preview_sprite.get_meta("cosmetic_rig").head.visible, "new costume appears immediately")
	await click(shop.buy_button)
	await click(product("dew_charms"))
	await click(shop.buy_button)
	await click(shop.apply_button)
	var new_outfits: Dictionary = app.store.load_state().profile.cosmetics.equipped
	check(new_outfits.shell_slime == {"head":"shell_slime_fieldwear","aura":"dew_charms"}, "new costume and accessory purchase persist together")
	check(not new_outfits.has("slime"), "purchasing a shell slime outfit leaves plain slime unchanged")
	await capture("main_shell_slime_fieldwear", root)
	app.close_modal()
	await settle()
	var original_battle: Dictionary = app.model.state.battle.duplicate(true)
	app.model.combat.spawn({"enemy":"shell_slime","lane":0})
	app.model.combat.spawn({"enemy":"slime","lane":0})
	var enemies: Array = app.model.state.battle.enemies
	app.main_view.sync_actors()
	var shell_sprite: AnimatedSprite2D = app.main_view.nodes[enemies[-2].id].sprite
	var slime_sprite: AnimatedSprite2D = app.main_view.nodes[enemies[-1].id].sprite
	check(shell_sprite.sprite_frames == slime_sprite.sprite_frames, "battle sprites share the original animation timing")
	check(shell_sprite.get_meta("cosmetic_rig").head.visible and not slime_sprite.get_meta("cosmetic_rig").head.visible, "battle equips the correct logical monster type on spawn")
	app.model.state.battle = original_battle
	app.main_view.sync_actors()
	app.switch_mode("garden")
	await settle()
	var garden_title := app.desktop_view.find_child("GardenTitle", true, false) as Label
	check(is_instance_valid(garden_title) and garden_title.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
		and garden_title.vertical_alignment == VERTICAL_ALIGNMENT_CENTER, "garden title is centered in its plaque")
	await click(app.desktop_view.garden_menu_button)
	check(app.manage_open() and not app.shop_open()
		and button_with_text(app.manage_window,"萝卜小铺 · 装扮商城") == null
		and button_with_text(app.manage_window,"逛萝卜小铺") == null, "garden menu has no storefront link")
	app.close_manage_center()
	await settle()
	app.desktop_view.toggle_garden_quick_bar()
	await settle()
	await click(app.desktop_view.garden_quick_bar.get_child(4))
	var garden_shop_deadline := Time.get_ticks_msec() + 5000
	while not is_instance_valid(app.manage_center.shop_host) and Time.get_ticks_msec() < garden_shop_deadline:
		await process_frame
	var garden_shop: Control = app.manage_center.shop_host
	check(is_instance_valid(garden_shop) and app.manage_open() and not app.modal_open, "garden quick bar opens the embedded shop")
	if is_instance_valid(garden_shop):
		var drag_regions: Array = app.desktop_view.find_children("*", "Control", false, false)
		drag_regions = drag_regions.filter(func(node): return node.mouse_default_cursor_shape == Control.CURSOR_MOVE)
		check(drag_regions.size() == 1 and "拖动" in drag_regions[0].tooltip_text, "garden keeps its plaque drag handle during preview")
		var actual_sprite: AnimatedSprite2D = app.desktop_view.sprite
		var actual_frames: SpriteFrames = actual_sprite.sprite_frames
		garden_shop.change_scope("monster")
		await settle()
		await click(garden_shop.grid.find_child("Product_slime_garden", false, false))
		check(garden_shop.preview_sprite.sprite_frames == app.cosmetic_visuals.frames("slime", "battle", {"skin":"slime_garden"}), "garden previews monster in the fitting room")
		await click(garden_shop.compare_button)
		check(garden_shop.comparing and garden_shop.preview_sprite.sprite_frames == app.cosmetic_visuals.frames("slime", "battle", {}), "garden compares the saved look in the fitting room")
		await click(garden_shop.compare_button)
		check(not garden_shop.comparing and garden_shop.preview_sprite.sprite_frames == app.cosmetic_visuals.frames("slime", "battle", {"skin":"slime_garden"}), "garden restores its fitting draft")
		check(actual_sprite.sprite_frames == actual_frames, "garden partner retains its saved appearance during fitting")
		await capture("garden_storefront", app.manage_window)
		app.close_manage_center()
		await settle()
		check(not is_instance_valid(garden_shop) and actual_sprite.sprite_frames == actual_frames, "closing discards the fitting room and retains the saved garden actor")
	for mode in ["pet"]:
		app.desktop_view.toggle_garden_quick_bar()
		await settle()
		var pet_entry := app.desktop_view.garden_quick_bar.get_child(2) as Button
		check(is_instance_valid(pet_entry), "garden quick bar exposes desktop pet mode")
		if not is_instance_valid(pet_entry): break
		await click(pet_entry)
		check(app.model.state.mode == "pet", "quick bar switches directly to desktop pet mode")
		await click(app.desktop_view.character, MOUSE_BUTTON_RIGHT)
		var cosmetic_entry := label_with_text(app.companion_menu, "更换装扮")
		check(is_instance_valid(cosmetic_entry), mode + " context menu exposes the compact cosmetic entry")
		if not is_instance_valid(cosmetic_entry): break
		await click(cosmetic_entry)
		check(app.companion_menu.visible and button_with_text(app.companion_menu_body, "皮肤") != null
			and button_with_text(app.companion_menu_body, "光效") != null,
			mode + " cosmetic entry opens the thumbnail fitting panel")
		app.close_modal()
		await settle()
		await app.open_shop()
		check(await storefront_ready(), mode + " keeps the full storefront available")
		if not app.shop_open(): break
		await settle()
		shop = app.shop_view
		fit(shop, mode)
		check(shop.preview_sprite == null, mode + " reuses existing actor window")
		var real_actor = app.model.state.camp.selected_companion_id
		shop.change_scope("monster")
		await settle()
		await click(product("slime_garden"))
		check(app.desktop_view.sprite.sprite_frames == app.cosmetic_visuals.frames("slime", "battle", {"skin":"slime_garden"}), mode + " previews monster in existing actor window")
		await click(shop.compare_button)
		check(shop.comparing and app.desktop_view.sprite.sprite_frames == app.cosmetic_visuals.frames("slime", "battle", {}), mode + " compares the saved look in the actor window")
		await click(shop.compare_button)
		check(not shop.comparing and app.desktop_view.sprite.sprite_frames == app.cosmetic_visuals.frames("slime", "battle", {"skin":"slime_garden"}), mode + " restores the draft on the actor window")
		var before_feed = app.model.state.camp.duplicate(true)
		app.desktop_view.feed_selected("snack")
		check(app.model.state.camp == before_feed, mode + " ignores real feeding during preview")
		app.dismiss_unfocused_menu()
		check(app.shop_open(), mode + " store persists through focus change")
		await capture(mode + "_storefront", app.companion_menu)
		await capture(mode + "_actor", app.companion_window)
		app.close_modal()
		await settle()
		check(app.model.state.camp.selected_companion_id == real_actor, mode + " preserves real companion selection")
		check(app.desktop_view.sprite.sprite_frames == app.art.life_frames(real_actor), mode + " restores real actor after preview")
	app.switch_mode("main")
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	await settle()
	await click(app.main_view.get_node("CosmeticShopButton"))
	check(await storefront_ready(), "main navigation opens the storefront with large text")
	fit(app.shop_view, "large text")
	await capture("main_large_text", root)
	var escape=InputEventKey.new()
	escape.keycode=KEY_ESCAPE; escape.pressed=true
	root.push_input(escape,true)
	await settle()
	check(not app.shop_open(),"Escape closes storefront")
	app.model.state.settings.large_text = false
	app.model.state.settings.reduced_motion = true
	app.refresh_text_size()
	await app.open_shop()
	await settle()
	shop = app.shop_view
	await click(product("night_cap"))
	check(not shop.preview_sprite.is_playing() and shop.preview_action == shop.STILL_ACTION,"reduced motion keeps product try-on static")
	shop.show_action("play")
	check(shop.preview_sprite.is_playing() and shop.preview_sprite.speed_scale>0,"manual action remains available with reduced motion")
	var coins_before_failure = app.model.state.profile.coins
	var original_folder = app.store.folder
	var blocker = "user://shop_write_failure"
	var blocked_file = FileAccess.open(blocker,FileAccess.WRITE)
	blocked_file.store_string("occupied by test fixture")
	blocked_file.close()
	app.store.folder = blocker
	shop.buy_selected()
	await settle()
	check(app.shop_open() and app.model.state.profile.coins == coins_before_failure,
		"failed write leaves the shop open with the complete purchase rolled back")
	var disk = load("res://scripts/garden_guard/s5_save_store.gd").new()
	disk.folder = original_folder
	check(not "night_cap" in disk.load_state().profile.cosmetics.owned, "failed write leaves disk ownership intact")
	app.store.folder = original_folder
	shop.buy_selected()
	await settle()
	var night_price: int = app.model.cosmetic_shop.by_id.night_cap.price
	check("night_cap" in app.store.load_state().profile.cosmetics.owned and app.model.state.profile.coins == coins_before_failure - night_price,
		"retry commits ownership and charges the exact price once")
	await verify_scene_equipment()
	app.switch_mode("main")
	await settle()
	await verify_disguise_equipment()
	await finish_report(report)

func finish_report(report: String) -> void:
	var file = FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"captures":captures}, "  "))
	print("Shop UI: ", assertions, " assertions; ", failures)
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)

func verify_actor_preview(shop: Control) -> void:
	var sprite: AnimatedSprite2D = shop.preview_sprite
	check(not sprite.is_playing() and sprite.animation == "idle" and sprite.frame == 0,
		"opening the shop shows the stationary idle pose")
	check(shop.clip_picker.selected == 0 and shop.clip_picker.get_selected_metadata() == shop.STILL_ACTION,
		"stationary is the default action selection")
	shop.target = "claude"
	shop.refresh()
	await click(product("paper_bow"))
	var rig: Node2D = sprite.get_meta("cosmetic_rig")
	var head: Sprite2D = rig.head
	check(head.visible, "paper bow is visible during the try-on")
	verify_cat_ear_clip(sprite, rig)
	var picker: OptionButton = shop.clip_picker
	var finished: Array[StringName] = []
	sprite.animation_finished.connect(func(): finished.append(sprite.animation))
	select_preview_action(picker, "pet_start")
	var deadline := Time.get_ticks_msec() + 3000
	while finished.size() < 2 and Time.get_ticks_msec() < deadline:
		await process_frame
	check(finished == [&"pet_start", &"pet_start"] and sprite.is_playing()
		and picker.get_selected_metadata() == "pet_start",
		"one-shot preview repeats the selected clip through two completions")
	await click(product("claude_coco"))
	check(sprite.animation == "pet_start" and sprite.is_playing() and picker.get_selected_metadata() == "pet_start",
		"trying on a skin keeps the chosen action playing")
	verify_cat_ear_clip(sprite, rig)
	var frames: SpriteFrames = sprite.sprite_frames
	check(not frames.get_animation_loop("pet_start"), "shop leaves the source clip's one-shot setting intact")
	select_preview_action(picker, "walk")
	await create_timer(1.5).timeout
	check(sprite.animation == "walk" and sprite.is_playing() and picker.get_selected_metadata() == "walk",
		"native loop keeps playing after the previous preview time limit")
	select_preview_action(picker, shop.STILL_ACTION)
	await create_timer(0.25).timeout
	check(not sprite.is_playing() and sprite.animation == "idle" and sprite.frame == 0 and sprite.frame_progress == 0.0,
		"choosing stationary stops motion and shows the first idle frame")
	select_preview_action(picker, "walk")
	shop.change_scope("monster")
	check(not sprite.is_playing() and picker.get_selected_metadata() == shop.STILL_ACTION,
		"switching to a different character starts at the stationary pose")
	select_preview_action(picker, "move")
	shop.change_scope("scene")
	check(not sprite.is_playing() and not sprite.visible, "scene previews pause the hidden character animation")

func select_preview_action(picker: OptionButton, clip: String) -> void:
	for index in picker.item_count:
		if picker.get_item_metadata(index) == clip:
			picker.select(index)
			picker.item_selected.emit(index)
			return
	check(false, "preview picker offers " + clip)

func verify_cat_ear_clip(sprite: AnimatedSprite2D, rig: Node2D) -> void:
	var anchor: Array = rig.poses[str(sprite.animation)][str(sprite.frame)].head.position
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var units := texture.get_width() / 128.0
	var ear_base := (Vector2(anchor[0], anchor[1]) + Vector2(-14, 4)) * units + sprite.offset
	check(rig.head.position.is_equal_approx(ear_base), "paper bow follows the current frame's ear base")

func verify_disguise_equipment() -> void:
	app.close_modal()
	app.model.state.settings.reduced_motion = false
	for actor in ["deepseek", "claude"]:
		if not actor in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(actor)
	await app.open_shop()
	await settle()
	var shop = app.shop_view
	shop.target = "deepseek"
	shop.change_scope("guardian")
	await settle()
	for id in ["deepseek_gqt", "deepseek_gamini"]:
		await click(product(id))
		check(shop.preview_sprite.sprite_frames == app.cosmetic_visuals.frames("deepseek", "life", {"skin":id}), "DeepSeek preview equips " + id)
	var coins = app.model.state.profile.coins
	await click(shop.buy_button)
	check(app.model.state.profile.coins == coins - 30000, "disguise purchase charges 60 coins")
	await click(shop.apply_button)
	var outfit = {"skin":"deepseek_gamini"}
	check(app.store.load_state().profile.cosmetics.equipped.deepseek == outfit, "purchased disguise survives reload")
	app.close_modal()
	# Use classic recruitment for a cross-mode cosmetic check. The campaign
	# recruitment snapshot on a fresh G001 correctly excludes DeepSeek.
	check(app.model.start_mission(false, "L01"), "open a battle with the test guardian unlocked")
	app.main_view.rebuild()
	app.model.state.battle.food = 100
	var placed: bool = app.model.place("deepseek", 0)
	check(placed, "place equipped guardian in battle")
	if not placed:
		return
	app.main_view.sync_actors()
	var guard: Dictionary = app.model.state.battle.guardians.back()
	var battle_sprite: AnimatedSprite2D = app.main_view.nodes[guard.id].sprite
	check(battle_sprite.sprite_frames == app.cosmetic_visuals.frames("deepseek", "battle", outfit), "main field renders the purchased disguise")
	app.model.camp_goals.select_actor("deepseek")
	app.switch_mode("garden")
	await settle()
	check(app.desktop_view.sprite.sprite_frames == app.cosmetic_visuals.frames("deepseek", "life", outfit), "garden renders the saved disguise")
	app.switch_mode("pet")
	await settle()
	check(app.desktop_view.sprite.sprite_frames == app.cosmetic_visuals.frames("deepseek", "life", outfit), "desktop pet renders the saved disguise")

func select_scene(id: String) -> void:
	var shop = active_shop()
	for i in range(shop.targets.item_count):
		if shop.targets.get_item_metadata(i) == id:
			shop.targets.select(i)
			shop.targets.item_selected.emit(i)
			await settle()
			return
	check(false, "scene category contains "+id)

func verify_scene_equipment() -> void:
	app.switch_mode("main")
	await settle()
	var plot: Button = app.main_view.plot_buttons[0]
	var default_field: Texture2D = app.cosmetic_visuals.scene_texture("scene_plot", "")
	check(default_field.resource_path.ends_with("/field_default.svg"), "fresh outfits resolve to the new open field")
	check(app.art.texture("planter") == default_field, "the shared planter alias resolves to the same default field")
	check(plot.get_node("ScenePlotSkin").texture == default_field, "default artwork appears on battle plots")
	await capture("field_default_battle",root)
	app.switch_mode("garden")
	await settle()
	var garden_default_field: Texture2D = app.cosmetic_visuals.garden_scene_texture("scene_plot", "")
	check(garden_default_field != null and garden_default_field != default_field, "garden default plot resolves to V2 plot bed")
	check(app.desktop_view.garden_scene.beds[0].bed_texture() == garden_default_field, "default artwork appears in the garden")
	await capture("field_default_garden",app.companion_window)
	app.switch_mode("main")
	await settle()
	plot = app.main_view.plot_buttons[0]
	await app.open_shop()
	await settle()
	var shop = app.shop_view
	await click(shop.scope_buttons.scene)
	check(shop.target=="scene_plot" and shop.targets.item_count==5, "scene tab filters to five scene types")
	check(shop.scene_preview.texture == default_field, "main shop default plot preview matches battlefield appearance")
	var materials: Dictionary = app.model.state.camp.materials
	var material: String = app.model.Garden.material("daikon")
	var previous_stock: int = materials.get(material, 0)
	materials[material] = 0
	await click(product("scene_plot_keyhole"))
	check(shop.buy_button.disabled and "白萝卜不足" in shop.detail.text and shop.shortage_help.visible
		and shop.shortage_help.tooltip_text == "去小院种植白萝卜，成熟后收获。",
		"crop exchange shortage points to the specific crop in the garden")
	var help_position: Vector2 = shop.shortage_help.get_global_rect().get_center()
	root.warp_mouse(help_position)
	await create_timer(1.2).timeout
	check(root.gui_get_hovered_control() == shop.shortage_help, "shortage help receives the mouse hover")
	await capture("scene_exchange_help", root)
	materials[material] = 3
	await settle()
	check(not shop.shortage_help.visible and not shop.buy_button.disabled, "newly available crops hide the hint and enable exchange")
	materials[material] = previous_stock
	var profile: Dictionary = app.model.state.profile
	await click(product("scene_plot_sundial"))
	check(shop.buy_button.disabled and (shop.buy_button.text.contains("徽章") or shop.buy_button.tooltip_text.contains("砖阵徽章"))
		and shop.shortage_help.tooltip_text.contains("60 分"), "arcade exchange lists its price and source")
	profile.arcade_tokens.play_ball = 2
	await settle()
	check(not shop.buy_button.disabled and shop.detail.text.contains("库存 2 枚"), "arcade exchange refreshes stock")
	var balance: int = profile.coins
	await click(shop.buy_button)
	check("scene_plot_sundial" in profile.cosmetics.owned and profile.arcade_tokens.play_ball == 0
		and profile.coins == balance, "storefront exchanges the arcade items and keeps the coin balance")
	var battle_before: Dictionary = app.model.state.battle.duplicate(true)
	for row in [["scene_plot","scene_plot_terraces","skin"],["scene_seed","scene_seed_jar","skin"],["scene_home","s74_landmark_home_snow_aurora_cold","region-05"],["scene_cart","scene_cart_barrow","skin"],["scene_basket","scene_basket_hamper","skin"]]:
		var target_id: String = row[0]
		var id: String = row[1]
		var slot_key: String = row[2]
		await select_scene(target_id)
		await click(product(id))
		check(shop.scene_preview.visible and not shop.preview_sprite.visible, "static art replaces the character preview")
		check(shop.scene_preview.texture == app.cosmetic_visuals.item_texture(id), "selected scene art appears in preview")
		check(String(app.model.cosmetic_shop.outfit(app.model.state.profile,target_id).get(slot_key,"")) != id,
			"unbought scene preview leaves the official appearance unchanged")
		await click(shop.buy_button)
		check(id in app.model.state.profile.cosmetics.owned, "scene purchase succeeds from the storefront: "+id)
		await click(shop.apply_button)
		var stored = app.store.load_state().profile.cosmetics.equipped
		check(stored.get(target_id, {}).get(slot_key, "") == id, "scene appearance persists after disk reload: "+id+" · "+app.toast.text)
	check(app.model.state.battle == battle_before, "equipping static visuals does not change battle state")
	await select_scene("scene_home")
	await capture("scene_models_shop",root)
	shop.clip_picker.select(1)
	shop.clip_picker.item_selected.emit(1)
	check(shop.scene_preview.modulate != Color.WHITE, "warehouse damaged preview is distinct")
	app.close_modal()
	await settle()
	check(plot.get_node("ScenePlotSkin").texture == app.cosmetic_visuals.scene_texture("scene_plot","scene_plot_terraces"), "main field renders equipped terrain design")
	var crop_id: String = app.model.state.battle.plot_crops[0]
	app.model.state.battle.plots[0] = -1
	app.main_view.refresh()
	check(plot.get_node("CropArt").texture == app.cosmetic_visuals.scene_texture("scene_seed","scene_seed_jar",crop_id),"empty battle field shows its selected seed packet")
	app.choose_seed(0)
	await settle()
	check(app.modal_open, "normal seed-picker opens with the equipped packets")
	await capture("scene_models_seed_picker",root)
	app.close_modal()
	await capture("scene_models_battle",root)
	var snapshot: Dictionary = app.model.state.duplicate(true)
	for id in ["G037", "G020"]:
		var gate: String = app.model.level(id).unlock_after
		if not gate in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(gate)
	check(app.model.start_mission(false, "G037"), "scene fixture opens a real escort map")
	app.model.state.battle.goal.cart = {"spawned":true,"hp":0,"distance":45.0,"arrived":false}
	app.main_view.rebuild()
	await settle()
	await capture("scene_models_cart_damaged",root)
	check(app.model.start_mission(false, "G020"), "scene fixture opens a real dual map")
	app.model.state.battle.goal.hp = [6,2]
	app.main_view.rebuild()
	await settle()
	await capture("scene_models_baskets",root)
	app.model.state = snapshot
	app.main_view.rebuild()
	app.switch_mode("garden")
	await settle()
	check(app.desktop_view.garden_scene.beds[0].bed_texture() == app.cosmetic_visuals.scene_texture("scene_plot","scene_plot_terraces"),"garden renders the saved field design")
	await app.open_shop()
	var garden_shop_deadline := Time.get_ticks_msec() + 5000
	while not is_instance_valid(app.manage_center.shop_host) and Time.get_ticks_msec() < garden_shop_deadline:
		await process_frame
	await settle()
	shop = app.manage_center.shop_host
	check(is_instance_valid(shop), "garden scene shop lives in the management centre")
	if not is_instance_valid(shop):
		return
	await click(shop.scope_buttons.scene)
	var equipped_plot: Texture2D = app.cosmetic_visuals.scene_texture("scene_plot", "scene_plot_terraces")
	check(shop.scene_preview.texture == equipped_plot, "embedded garden shop shows equipped plot skin")
	shop.restore_default()
	await settle()
	check(shop.scene_preview.texture == garden_default_field, "embedded garden shop default preview matches garden bed")
	check(app.desktop_view.garden_scene.beds[0].bed_texture() == garden_default_field, "restoring default from garden shop restores V2 garden bed")
	await click(product("scene_plot_terraces"))
	await click(shop.apply_button)
	await settle()
	check(shop.scene_preview.texture == equipped_plot and app.desktop_view.garden_scene.beds[0].bed_texture() == equipped_plot,
		"re-equipping plot skin from garden shop updates both preview and garden bed")
	await select_scene("scene_seed")
	await click(product("scene_seed_honey"))
	check(shop.embedded and shop.wallet == null, "garden scene shop shares the centre header and wallet")
	check(is_instance_valid(shop.scene_preview) and shop.scene_preview.visible,
		"wide garden shop keeps its scene preview panel")
	var filter_row: HBoxContainer = shop.targets.get_parent()
	var sort := filter_row.get_child(-1) as OptionButton
	check(sort != null and sort.is_visible_in_tree() and sort.get_item_text(0) == "推荐",
		"sort shares the scene selector row")
	check(shop.find_children("*", "LineEdit", true, false).all(func(input): return input.placeholder_text != "搜装扮"),
		"shop has no product search box")
	check(app.model.cosmetic_shop.outfit(app.model.state.profile,"scene_seed").get("skin") == "scene_seed_jar","garden shop also keeps trial state separate")
	var bounds: Rect2 = shop.get_global_rect().grow(1)
	for control in [shop.targets, shop.grid.get_parent(), shop.slots, shop.buy_button, shop.apply_button, shop.clip_picker, shop.compare_button, shop.reset_button]:
		if control == null:
			continue
		check(bounds.encloses(control.get_global_rect()),
			"garden shop control stays inside its page: " + str(control))
	await capture("scene_models_small_shop",app.manage_window)
	app.close_manage_center()
