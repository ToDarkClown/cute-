extends SceneTree
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
var app: Node
var assertions=0
var failures=[]
var gameplay=[]
func check(ok: bool,message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func frames() -> void:await process_frame;await process_frame;await process_frame
func find_button(node: Node,title: String) -> Button:
	if node is Button and title in node.text:return node
	for child in node.get_children():
		var found=find_button(child,title)
		if found!=null:return found
	return null
func find_label(node: Node,value: String) -> Label:
	if node is Label and value in node.text:return node
	for child in node.get_children():
		var found=find_label(child,value)
		if found!=null:return found
	return null
func find_text(node: Node,value: String) -> bool:
	if node is Label and value in node.text:return true
	for child in node.get_children():
		if find_text(child,value):return true
	return false
func shot_window(name: String, window: Window) -> void:
	await RenderingServer.frame_post_draw
	window.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_polish_"+name+".png")
func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var window=app.manage_window if app.manage_open() else app.companion_menu if app.companion_menu.visible else app.current_window()
	window.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_polish_"+name+".png")
func click(win: Window,p: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var motion=InputEventMouseMotion.new();motion.position=p;win.push_input(motion,true)
	var down=InputEventMouseButton.new();down.button_index=button;down.pressed=true;down.position=p;win.push_input(down,true)
	var up=InputEventMouseButton.new();up.button_index=button;up.position=p;win.push_input(up,true);await frames()

func garden_plot_cards() -> void:
	# The plot detail moved into the management centre; drive the same
	# operations through the shipped planting page instead of the old modal.
	var model = app.model
	var camp: Dictionary = model.state.camp
	var original_camp := camp.duplicate(true)
	var original_profile: Dictionary = model.state.profile.duplicate(true)
	var window: Window = app.companion_window
	var plot: Button = app.desktop_view.garden_plot_button
	camp.auto_care = false
	camp.auto_mode = "wish"
	camp.crop = false
	model.state.profile.crops = ["daikon", "leafy", "edamame"]
	await click(window, plot.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	var center = app.manage_center
	var pages = center.pages
	check(app.manage_open() and center.page_id == "planting", "right-clicking the plot opens the planting page")
	check(pages.plot_widgets.size() == 1 and String(pages.plot_widgets[0].name.text).contains("空田"),
		"the plot card opens on its empty state")
	var stray: Array = app.manage_window.find_children("*", "Button", true, false).filter(func(node):
		return node.text == "料理台" or node.text == "伙伴" or node.text == "仓库")
	check(stray.is_empty() and not find_text(app.manage_window, "料理台"),
		"plot page excludes the general categories and cooking")
	await shot_window("garden_plot_empty", app.manage_window)
	var plan: OptionButton = null
	for option in app.manage_window.find_children("*", "OptionButton", true, false):
		if option.accessibility_name == "自动种植方案":
			plan = option
	check(plan != null, "the planting page offers the automatic plan")
	if plan == null:
		return
	for i in plan.item_count:
		if String(plan.get_item_metadata(i)) == "leafy":
			plan.select(i)
			plan.item_selected.emit(i)
			break
	await frames()
	check(camp.auto_mode == "fixed" and camp.auto_seed == "leafy", "automatic care plan updates to the chosen crop")
	check(String(plan.get_item_text(plan.selected)).contains("叶菜"), "the plan marks the chosen crop")
	var toggle := find_button(app.manage_window, "开启自动种植")
	check(toggle != null, "automatic planting can be enabled from the plot")
	if toggle != null:
		await click(app.manage_window, toggle.get_global_rect().get_center())
		check(camp.auto_care, "automatic planting is on after the toggle")
		toggle = find_button(app.manage_window, "关闭自动种植")
	if toggle != null:
		await click(app.manage_window, toggle.get_global_rect().get_center())
		check(not camp.auto_care, "automatic care can be disabled from the plot")
	camp.crop = false
	camp.remaining = 0.0
	center.open_page("planting")
	await frames()
	var card: Dictionary = pages.plot_widgets[0]
	for i in card.seed.item_count:
		if String(card.seed.get_item_metadata(i)) == "daikon":
			card.seed.select(i)
			break
	await click(app.manage_window, card.button.get_global_rect().get_center())
	check(camp.crop and camp.crop_id == "daikon", "seed selection sows the chosen crop from the plot card")
	await click(window, plot.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	card = pages.plot_widgets[0]
	var before: float = camp.remaining
	await click(app.manage_window, card.button.get_global_rect().get_center())
	check(camp.watered and camp.remaining <= before - 15.0 and card.button.disabled,
		"watering keeps its effect and disables the card action")
	camp.remaining = 0.0
	await create_timer(0.35).timeout
	check(String(card.button.text) == "收获" and not card.button.disabled,
		"the open card changes to harvest when the crop matures")
	var harvested: int = model.state.profile.garden_harvests
	var material: String = model.rules.camp.crop_materials[camp.crop_id]
	camp.materials[material] = 0
	await click(app.manage_window, card.button.get_global_rect().get_center())
	check(not camp.crop and model.state.profile.garden_harvests == harvested + 1,
		"plot-card harvest awards the existing result once")
	camp.active_wish = ""
	camp.materials.leaf = 3
	model.state.profile.supply = 3
	model.camp_farm("leafy")
	camp.remaining = 0.0
	center.refresh()
	await frames()
	card = pages.plot_widgets[0]
	await click(app.manage_window, card.button.get_global_rect().get_center())
	check(not camp.crop and camp.materials.leaf == 4 and app.manage_open(),
		"plot-card harvest adds to existing stock with full supplies")
	app.close_manage_center()
	model.state.camp = original_camp
	model.state.profile = original_profile
	app.desktop_view.refresh()
func leaf_drag(win: Window, from: Vector2, to: Vector2) -> void:
	var button := InputEventMouseButton.new()
	button.position = from
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	win.push_input(button, true)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.relative = to - from
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	win.push_input(motion, true)
	button = button.duplicate()
	button.position = to
	button.pressed = false
	win.push_input(button, true)
	await frames()

func companion_pilot() -> void:
	var m = app.model
	var c: Dictionary = m.state.camp
	var view = app.desktop_view
	var goals = m.camp_goals
	check(m.s5.companions.size() == m.data.guardians.size()
		and m.s5.companions.all(func(actor): return goals.REACTIONS.has(actor)), "every current guardian has a companion reaction profile")
	for actor in m.s5.companions:
		if actor not in m.state.profile.unlocked:
			m.state.profile.unlocked.append(actor)
		check(goals.select_actor(actor), "pilot actor can be selected " + actor)
		await frames()
		view.interact("pet")
		var revision: int = goals.animation_revision
		view.interact("pet")
		check(c.life_clip == "pet_start" and goals.animation_revision == revision, "rapid petting does not restart the pilot reaction " + actor)
		var food: String = m.s5.favorite_meals[actor]
		c.tastes.erase(actor + "|" + food)
		check(not goals.knows_favorite(actor), "favorite is hidden before discovery " + actor)
		c.meals[food] = 1
		view.feed_selected(food)
		check(c.meals[food] == 0 and goals.knows_favorite(actor) and goals.reaction_food == food, "favorite feeding records taste and consumes one portion " + actor)
		view.feed_selected(food)
		check(c.meals[food] == 0 and c.tastes.count(actor + "|" + food) == 1, "empty inventory cannot spend or duplicate the taste " + actor)
		app.toast_time = 0
		for i in range(40):
			if c.life_clip != "eat":
				break
			m.camp_tick(.05)
		check(c.life_clip == "celebrate" and view.favorite_celebration(), "favorite has a follow-up reaction " + actor)
		await shot("pilot_favorite_" + actor)
		app.s4_menu.food()
		check(find_text(app.modal, "最喜欢"), "known favorite appears on the food menu " + actor)
		app.close_modal()

		for mode in ["pet", "garden"]:
			app.switch_mode(mode)
			await frames()
			app.s4_menu.play_menu()
			await frames()
			await select_arcade_tab(app.companion_menu, "陪伴互动")
			var leaf_button := find_button(app.modal, "拿出叶片")
			check(leaf_button != null, "play menu offers the toy in " + mode)
			if leaf_button == null:
				app.close_modal()
				continue
			await click(app.companion_menu, leaf_button.get_global_rect().get_center())
			var toy: Control = view.pet_life.item if mode == "pet" else view.play_leaf
			check(is_instance_valid(toy), "toy appears inside the companion window in " + mode)
			if not is_instance_valid(toy):
				continue
			var start: Vector2 = toy.get_global_rect().get_center()
			var target: Vector2 = view.foot_position() + Vector2(40, -70)
			var purse: int = m.state.profile.coins
			var window_position: Vector2i = app.companion_window.position
			await leaf_drag(app.companion_window, start, target)
			var responding: bool = view.pet_life.state in ["approach_toy", "play"] if mode == "pet" else c.life_clip == "play" and view.leaf_side > 0
			check(responding, "drag triggers %s's play response in %s (%s)" % [actor, mode, view.pet_life.state + "/" + c.life_clip if mode == "pet" else c.life_clip])
			check(c.activity.is_empty() and m.state.profile.coins == purse and app.companion_window.position == window_position, "playing with the leaf leaves the window and wallet alone")
			if actor == "bell":
				await shot("pilot_leaf_" + mode)
			var put_away := InputEventMouseButton.new()
			put_away.button_index = MOUSE_BUTTON_RIGHT
			put_away.position = toy.get_global_rect().get_center()
			put_away.pressed = true
			app.companion_window.push_input(put_away, true)
			await frames()
			var recovered: bool = view.pet_life.item == null if mode == "pet" else view.play_leaf == null
			check(recovered and not app.modal_open, "right-click puts the leaf away without opening the menu in " + mode)

	app.switch_mode("pet")
	goals.select_actor("bell")
	check(goals.start_activity("play_pea", true), "pilot arcade starts")
	app.resize_companion()
	goals.finish_activity()
	app.resize_companion()
	await frames()
	# 零金币结算不再报喜：伙伴只给一句轻量的安慰，不播庆祝文案。
	check(find_text(view, "团子轻轻摇了下铃"), "zero-score completion receives a calm pilot reply")
	check(not find_text(view, "团子摇铃回应"), "zero-score completion does not celebrate")
	var coins: int = m.state.profile.coins
	view.exit_activity()
	check(c.life_clip == "play" and m.state.profile.coins == coins, "return plays the pilot pose without another settlement")

func open_partner_card(mode: String) -> void:
	if mode == "pet":
		app.s4_menu.pet_menu()
	else:
		# S6 third-stage A: the garden partner card lives in the management centre.
		app.s4_menu.garden_menu("伙伴")
	await frames()

func companion_affection() -> void:
	var m = app.model
	var goals = m.camp_goals
	var camp: Dictionary = m.state.camp
	var view = app.desktop_view
	var old := Model.new().state.duplicate(true)
	old.camp.erase("companion_affection")
	old.camp.tastes = ["bigmouth|root_bun"]
	check(Store.new().valid(old), "older S5 save without affection block still validates")
	check(m.migrate(old).camp.companion_affection.photos.is_empty(), "old S5 save receives empty photos")

	for actor in m.s5.companions:
		goals.select_actor(actor)
		var before: int = goals.affection(actor)
		check(before >= 3 and before < goals.AFFECTION_MAX, "petting, favorite, and free toy count once per actor")
		check(not goals.take_photo(actor), "photos are locked before max affection")
		goals.record_experience(actor, "leaf")
		check(goals.affection(actor) == before, "repeated toy does not farm affection")
		for mode in ["pet", "garden"]:
			app.switch_mode(mode)
			goals.animate("idle")
			await frames()
			check(goals.affection_pose == "greet" and view.presence == mode + "/" + actor, "familiar partner greets when entering " + mode)
			if mode == "pet":
				app.s4_menu.pet_menu()
				await frames()
				check(find_text(app.companion_menu_body, "更换伙伴") != null
					and app.companion_menu_body.find_child("AffectionProgress", true, false) == null,
					"pet menu keeps partner switching and drops the affection panel")
				app.close_modal()
			else:
				await open_partner_card(mode)
				var bar := app.manage_window.find_child("AffectionProgress", true, false) as ProgressBar
				check(bar != null and bar.value == before and bar.max_value == 5 and find_text(app.manage_window, "好感度"),
					"affection meter lives in the garden management centre")
				if actor == "bigmouth":
					await shot("affection_progress")
				app.close_manage_center()
		goals.care("feed")
		if goals.affection(actor) < goals.AFFECTION_MAX:
			check(goals.start_activity("play_bubble"), "free arcade can contribute a new experience")
			goals.finish_activity()
			goals.stop_activity()
		check(goals.affection(actor) == 5 and goals.pending_affection == "close", "varied free experiences unlock the last stage")
		goals.animate("idle")
		m.camp_tick(.05, true)
		check(goals.affection_pose == "close", "new stage automatically previews its affection pose")
		await open_partner_card("garden")
		var action := find_button(app.manage_window, "亲昵互动")
		check(action != null, "max stage offers a repeatable affectionate interaction")
		app.manage_center.scroll.ensure_control_visible(action)
		await frames()
		await click(app.manage_window, action.get_global_rect().get_center())
		check(not app.manage_open() and not app.modal_open and goals.affection_pose == "close", "clicking the affection action plays the unlocked pose")
		await open_partner_card("garden")
		var photo := find_button(app.manage_window, "拍合照")
		check(photo != null, "max stage offers a photo")
		app.manage_center.scroll.ensure_control_visible(photo)
		await frames()
		await click(app.manage_window, photo.get_global_rect().get_center())
		check(find_text(app.modal, "与团子兔") and actor in camp.companion_affection.photos, "taking a photo opens and records the portrait")
		await shot("affection_photo_" + actor)
		check(goals.take_photo(actor) and camp.companion_affection.photos.count(actor) == 1, "retakes do not duplicate the album entry")
		app.close_modal()
		goals.animate("idle")
		view.encounter_delay = 0.0
		view.update_ambient(.1)
		var guest := view.encounter_sprite as AnimatedSprite2D
		check(is_instance_valid(guest) and guest.sprite_frames == app.art.life_frames(goals.REACTIONS[actor].neighbor),
			"the preferred unlocked guardian visits " + actor)
		view.update_ambient(2.1)
		check(view.encounter_sprite == null, "garden visitors leave after the short encounter")
	check(camp.companion_affection.photos.size() == m.s5.companions.size(), "the album contains one photo for each guardian")

	app.model.state.settings.large_text = true
	app.refresh_text_size()
	app.open_shop()
	var deadline := Time.get_ticks_msec() + 5000
	while not is_instance_valid(app.manage_center.shop_host) and Time.get_ticks_msec() < deadline:
		await process_frame
	var shop: Control = app.manage_center.shop_host
	var shop_window: Window = app.manage_window
	check(is_instance_valid(shop), "garden toy shop is available in the management centre")
	if not is_instance_valid(shop):
		return
	await frames()
	var tabs: Control = shop.scope_buttons.toys.get_parent()
	check(tabs.get_global_rect().end.x <= shop_window.content_scale_size.x + 1, "all shop tabs fit the large text companion window")
	await click(shop_window, shop.scope_buttons.toys.get_global_rect().get_center())
	check(shop.scope == "toys", "the real shop toy tab opens")
	m.state.profile.coins = 1
	var ball := shop.find_child("Product_bell_ball", true, false) as Button
	await click(shop_window, ball.get_global_rect().get_center())
	check(shop.selected.get("id") == "bell_ball" and shop.buy_button.disabled and m.state.profile.coins == 1,
		"insufficient coins leave the selected toy and wallet unchanged (%s)" % str(shop.selected))
	m.state.profile.coins = 100000
	shop.refresh()
	await frames()
	for id in goals.TOYS:
		var product := shop.grid.find_child("Product_" + id, false, false) as Button
		shop.scroll.ensure_control_visible(product)
		await frames()
		var target_point := product.get_global_rect().get_center()
		await click(shop_window, target_point)
		var balance: int = m.state.profile.coins
		check(shop.selected.get("id") == id and shop.buy_button.visible and not shop.buy_button.disabled,
			"purchase is actionable for %s at %s (selection %s)" % [id, target_point, shop.selected.get("id", "")])
		if id == "bell_ball":
			await shot("affection_shop_purchase")
		await click(shop_window, shop.buy_button.get_global_rect().get_center())
		check(id in camp.companion_affection.toys and m.state.profile.coins == balance - m.Economy.shop_price(goals.TOYS[id].price),
			"purchases save permanent ownership and exact price for %s (%s / %d)" % [id, app.toast.text, m.state.profile.coins])
		if id in camp.companion_affection.toys:
			check(shop.buy_button.is_visible_in_tree() and shop.buy_button.disabled and shop.buy_button.text == "已拥有",
				"owned toys show a disabled ownership action")
			var duplicate_error: String = goals.buy_toy(id)
			check(not duplicate_error.is_empty() and m.state.profile.coins == balance - m.Economy.shop_price(goals.TOYS[id].price),
				"owned toys cannot be charged again")
	await shot("affection_toy_shop")
	app.close_manage_center()
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	for mode in ["pet", "garden"]:
		app.switch_mode(mode)
		await frames()
		for id in goals.TOYS if mode == "pet" else ["bell_ball", "pinwheel"]:
			app.s4_menu.play_menu()
			await frames()
			await select_arcade_tab(app.companion_menu, "陪伴互动")
			var get_toy := find_button(app.modal, "拿出" + goals.TOYS[id].name)
			check(get_toy != null, "owned toys appear in the play menu")
			if get_toy == null:
				app.close_modal()
				continue
			app.companion_menu_scroll.ensure_control_visible(get_toy)
			await frames()
			await click(app.companion_menu, get_toy.get_global_rect().get_center())
			var balance: int = m.state.profile.coins
			if mode == "pet":
				var pet: Node2D = view.pet_life
				check(is_instance_valid(pet.item) and pet.item.id == id, "the purchased toy can be taken out in pet mode")
				if is_instance_valid(pet.item):
					pet.item.release()
					check(pet.state == "approach_toy", id + " attracts the desktop pet")
					pet.remove_prop(false)
			else:
				check(view.toy_kind == id and is_instance_valid(view.toy_art), "the existing toy can be taken out in the garden")
				if is_instance_valid(view.play_leaf):
					var target: Vector2 = view.foot_position() + Vector2(40, -70)
					await leaf_drag(app.companion_window, view.play_leaf.get_global_rect().get_center(), target)
					view._process(.18)
					check(absf(view.toy_art.angle) > .01 and camp.life_clip == "play", id + " keeps its garden response")
					await shot("affection_" + id)
					view.stop_leaf_play()
			check(m.state.profile.coins == balance and camp.companion_affection.toys.size() == goals.TOYS.size(), "using a toy is free and does not consume it")
	for actor in m.s5.companions:
		goals.select_actor(actor)
		view.refresh()
		for id in ["bell_ball", "pinwheel"]:
			view.start_leaf_play(id)
			var active_toy: TextureRect = view.play_leaf
			check(is_instance_valid(active_toy) and view.toy_kind == id, "%s can use %s" % [actor, id])
			if is_instance_valid(active_toy):
				var target: Vector2 = view.foot_position() + Vector2(36, -75)
				await leaf_drag(app.companion_window, active_toy.get_global_rect().get_center(), target)
				check(camp.life_clip == "play", "%s reacts to %s" % [actor, id])
				view.stop_leaf_play()
	app.commit("", "")
	check(app.flush_save(), "all guardian affection records can be saved")
	var saved: Dictionary = app.store.load_state()
	check(saved.camp.companion_affection == camp.companion_affection, "progress, photos, and permanent toys survive reloading")
	var invalid := saved.duplicate(true)
	invalid.camp.companion_affection.toys.append("unknown_toy")
	check(not Store.new().valid(invalid), "save validation rejects unrecognized toys")

func settle(a: Dictionary) -> void:
	for i in range(70):
		if a.shot.is_empty() or a.ended:break
		Arcade.tick(a,.025)
func aiming_trajectory(kind: String) -> void:
	var a=Arcade.legacy_new_game(kind,12345,false);var shots=0
	while a.score<90 and not a.ended and shots<14:
		var best={};var merit=-INF
		var points=a.grid.map(func(b):return Arcade.bubble_position(b)) if kind=="play_bubble" else range(a.chain.size()).map(func(i):return Arcade.path_point(a.progress-i*30))
		for swap in [false,true]:
			for p in points:
				var trial=a.duplicate(true)
				if swap:Arcade.input(trial,p,false,true)
				if not Arcade.input(trial,p,true):continue
				settle(trial);var score=trial.score-a.score-(100 if trial.ended and not trial.won else 0)
				if score>merit:merit=score;best=trial
		if best.is_empty():break
		a=best;shots+=1
	check(a.score>=90,"real aiming trajectory reaches first reward "+kind+str([a.score,shots]))
	gameplay.append({"kind":kind,"score":a.score,"shots":shots,"elapsed":a.elapsed})
func near_legacy_end(activity: Dictionary) -> void:
	if activity.kind == "play_pinball":
		activity.lives = 1
		activity.ball = [240.0, 354.0]
		activity.velocity = [0.0, 250.0]
	elif activity.kind == "play_marble":
		activity.progress = Arcade.path_length() - .1
	else:
		activity.grid = [{"row": 6, "col": 5, "color": 1}]
		var lowest := Arcade.bubble_position({"row": 7, "col": 5})
		Arcade.attach_bubble(activity, lowest, 0)

func rules() -> void:
	var b=Arcade.legacy_new_game("play_bubble",1,false)
	b.grid=[{"row":0,"col":2,"color":0},{"row":1,"col":2,"color":1},{"row":1,"col":3,"color":1},{"row":2,"col":3,"color":2}]
	Arcade.attach_bubble(b,Arcade.bubble_position({"row":1,"col":1}),1)
	check(b.score==50 and b.grid.size()==1,"bubble match removes three and drops detached bubble")
	check(b.color==0 and b.next==0,"launcher colors follow surviving board")
	b=Arcade.legacy_new_game("play_bubble",2,false);Arcade.input(b,Vector2(20,250),true);var old_vx=b.shot.vx;Arcade.tick(b,.65)
	check(not b.shot.is_empty() and b.shot.vx>old_vx,"shot reflects off side wall")
	var p=Arcade.legacy_new_game("play_marble",3,false);p.chain=[0,0,1,1,0,0];Arcade.insert_marble(p,3,1)
	check(p.score==70 and p.chain.is_empty() and p.won,"inserted marble causes a true two-stage chain reaction")
	p=Arcade.legacy_new_game("play_marble",3,false);var positions=[]
	for i in range(p.chain.size()):positions.append(Arcade.path_point(p.progress-i*30))
	check(positions.size()==18 and positions[16]!=positions[17],"initial chain has distinct physical positions")
	var f=Arcade.legacy_new_game("play_pinball",4,false);f.ball=[155.0,108.0];f.velocity=[0.0,160.0];Arcade.tick(f,.02)
	check(f.score==10 and f.velocity[1]<0,"bumper grants score and reflects ball")
	f=Arcade.legacy_new_game("play_pinball",4,false);f.ball=[170.0,309.0];f.velocity=[0.0,180.0];Arcade.input(f,Vector2(140,310),true);Arcade.tick(f,.02)
	check(f.velocity[1]<-300 and f.left_for>0 and f.right_for==0,"left flipper launches independently")
	f.ball=[310.0,309.0];f.velocity=[0.0,180.0];Arcade.input(f,Vector2(340,310),true);Arcade.tick(f,.02);check(f.velocity[1]<-300 and f.right_for>0,"right flipper launches independently")
	f.ball=[240.0,354.0];f.velocity=[0.0,250.0];Arcade.tick(f,.03);check(f.lives==2,"center drain consumes one chance")
	for kind in Arcade.KINDS:
		var a=Arcade.legacy_new_game(kind,23,false);var snapshot=a.duplicate(true);a.paused=true;snapshot.paused=true;Arcade.tick(a,1);check(a==snapshot,"pause freezes all game state "+kind)
		a.paused=false;check(Arcade.valid(a),"fresh state valid "+kind)
		var m=Model.new();m.start_mission();m.state.mode="pet";var c=m.state.camp;m.camp_goals.start_activity_legacy(kind);var store=Store.new();store.folder="user://polish_"+kind
		check(store.save(m.state),"active state persists "+kind+store.error)
		var loaded=store.load_state();check(loaded!=null and loaded.camp.activity==Model.normalize(c.activity),"active state reload exact "+kind)
		c.activity.score=Arcade.GOALS[kind][1];near_legacy_end(c.activity);m.state.profile.supply=0;m.camp_goals.activity_tick(.05)
		check(c.activity.is_empty() and c.activity_result.reward==2 and m.state.profile.supply==2,"new game milestone rewards committed "+kind)
		check(store.save(m.state),"result and reward persist "+kind+store.error)
		m.camp_goals.animate("idle");m.camp_goals.start_activity_legacy(kind);c.activity.score=Arcade.GOALS[kind][1];near_legacy_end(c.activity);m.camp_goals.activity_tick(.05)
		check(c.activity_result.reward==0 and m.state.profile.supply==2,"new game replay cannot duplicate rewards "+kind)
		check(c.arcade_best[kind]==Arcade.GOALS[kind][1],"highest score persists separately "+kind)
		var bad=m.state.duplicate(true);bad.camp.arcade_best[kind]=-1;check(not store.valid(bad),"invalid highest score rejected "+kind)
	aiming_trajectory("play_bubble");aiming_trajectory("play_marble")
	var table=Arcade.legacy_new_game("play_pinball",63,false)
	for i in range(3600):
		if table.ended:break
		Arcade.input(table,Vector2(240,310),true);Arcade.tick(table,1.0/60)
	check(table.score>=Arcade.GOALS.play_pinball[0],"real bumper and flipper trajectory reaches first pinball reward "+str(table.score))
	gameplay.append({"kind":"play_pinball","score":table.score,"elapsed":table.elapsed,"lives":table.lives})
	var real_model=Model.new();real_model.start_mission();real_model.state.mode="pet";real_model.state.profile.supply=0;real_model.camp_goals.start_activity_legacy("play_pinball");table.id=real_model.state.camp.activity.id;table.actor=real_model.state.camp.selected_companion_id;real_model.state.camp.activity=table;real_model.camp_goals.finish_activity()
	check(real_model.state.profile.supply==1 and real_model.state.camp.activity_result.score==80,"real pinball trajectory awards exactly one earned milestone")
	var malformed=Arcade.legacy_new_game("play_bubble",1,false);malformed.erase("duration");check(not Arcade.valid(malformed),"missing required game field is safely rejected")
func select_arcade_tab(window: Window, section: String) -> void:
	var tabs: Control = app.modal.find_child("ArcadeTabs", true, false)
	var button := find_button(tabs, section)
	check(button != null, "小游戏分类入口可见 " + section)
	if button != null:
		await click(window, button.get_global_rect().get_center())

func run() -> void:
	rules()
	app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);await frames()
	var battle: Dictionary=app.model.state.battle.duplicate(true)
	var arcade_entry:=app.main_view.get_node("ArcadeMenuButton") as Button
	await click(root,arcade_entry.get_global_rect().get_center())
	check(app.arcade_hub.visible and not app.modal_open and not app.small_mode(),"main toolbar opens the dedicated arcade hub in the main window")
	await shot("main_arcade_cabinets")
	var start_game:=app.arcade_hub.find_child("Arcade_play_pea",true,false) as Button
	check(start_game!=null,"main arcade card has a start action")
	await shot("main_game_library")
	if start_game!=null:
		app.arcade_hub.scroll.ensure_control_visible(start_game)
		await frames()
		await click(root,start_game.get_global_rect().get_center())
		check(app.companion_window.visible and app.model.state.camp.activity.get("kind")=="play_pea","main arcade card opens the existing game window")
		app.desktop_view.exit_activity();await frames()
		check(not app.small_mode() and root.visible and not app.companion_window.visible,"exiting a game launched from the main window restores it")
		check(app.model.state.battle==battle and app.arcade_hub.visible,"the arcade round preserves battle state and returns to the hub")
	app.close_arcade_hub()
	app.switch_mode("garden");await frames()
	# S6 third-stage A: the idle garden keeps the sign, the beds, the companion,
	# one status chip and one management entry. Mode buttons moved to the hover bar.
	check(app.desktop_view.buttons.size()==0 and find_button(app.desktop_view, "浇水") == null,
		"garden drops the permanent mode buttons and the bottom watering button")
	var menu_entry: Button = app.desktop_view.garden_menu_button
	var plot_chip: Button = app.desktop_view.production_button
	check(is_instance_valid(menu_entry) and is_instance_valid(plot_chip), "garden keeps its menu entry and field chip")
	for control: Control in [menu_entry, plot_chip]:
		check(control.get_global_rect().end.x<=480 and control.get_global_rect().end.y<=300, "garden chrome stays within the viewport")
	check(plot_chip.text.contains("田地"), "the field chip reports the real plot count")
	await click(app.companion_window, plot_chip.get_global_rect().get_center())
	check(app.manage_open() and app.manage_center.page_id=="planting", "the field chip opens 种植与托管")
	app.close_manage_center();await frames()
	await click(app.companion_window, menu_entry.get_global_rect().get_center())
	check(app.manage_open() and app.manage_center.page_id=="overview", "the menu entry opens 小院总览")
	check(app.model.state.mode=="garden", "the centre opens without leaving the garden")
	await shot_window("manage_overview", app.manage_window)
	app.close_manage_center();await frames()
	check(not app.desktop_view.garden_quick_bar.visible, "the mode bar stays hidden while idling")
	app.desktop_view.toggle_garden_quick_bar();await frames()
	check(app.desktop_view.garden_quick_bar.visible and app.desktop_view.garden_quick_bar.get_child_count()==5,
		"the hover tab expands five mode entries")
	var typing_button := app.desktop_view.garden_quick_bar.get_child(3) as Button
	await click(app.companion_window, typing_button.get_global_rect().get_center())
	check(app.model.state.mode == "typing" and is_instance_valid(app.desktop_view.typing_view), "quick bar enters typing mode")
	app.switch_mode("garden");await frames()
	var visitors=app.model.rules.visitors.duplicate();visitors.sort_custom(func(a,b):return a.name.length()>b.name.length())
	app.model.state.camp.visitor=visitors[0].id;app.desktop_view.refresh();await shot("garden_clean")
	await garden_plot_cards()
	app.s4_menu.garden_menu("伙伴");await frames()
	var visitor=app.model.lookup(app.model.rules.visitors,app.model.state.camp.visitor)
	check(app.manage_open() and app.manage_center.page_id=="companions", "garden sections route to the matching centre page")
	check(find_text(app.manage_window,visitor.name),"complete visitor name appears in the centre")
	await shot_window("visitor_list", app.manage_window)
	app.desktop_view.visitor_menu();await frames();check(find_text(app.modal,visitor.name),"visitor detail preserves full name")
	await shot("visitor_detail");app.close_modal()
	app.close_manage_center();await frames()
	app.s4_menu.play_menu();await frames()
	for kind in Arcade.Slots.NAMES:
		var title: String = Arcade.Slots.NAMES[kind]
		check(find_text(app.modal,title) and app.modal.find_child("Arcade_"+kind,true,false)!=null,"game library includes a cabinet and action for "+title)
	check(app.modal.find_child("Arcade_play_pack",true,false)!=null and app.modal.find_child("Arcade_play_pea",true,false)==null,"机台页单独展示金币项目")
	await shot("game_library")
	await select_arcade_tab(app.companion_menu, "分数挑战")
	for kind in Arcade.NAMES:
		var title: String = Arcade.NAMES[kind]
		check(find_text(app.modal,title) and app.modal.find_child("Arcade_"+kind,true,false)!=null,"game library includes a challenge and action for "+title)
	check(app.modal.find_child("Arcade_play_pack",true,false)==null,"挑战页不混入金币机台")
	app.close_modal()
	app.model.state.settings.large_text=true
	app.refresh_text_size()
	var unlocked_crops: Array = app.model.state.profile.crops
	app.model.state.profile.crops = ["daikon", "leafy", "edamame"]
	var plot: Button = app.desktop_view.garden_plot_button
	await click(app.companion_window, plot.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	var center = app.manage_center
	check(app.manage_open() and center.page_id == "planting" and find_text(app.manage_window, "自动种植"),
		"large-text plot cards keep the automatic plan on the planting page")
	check(center.scroll.get_global_rect().end.y <= center.footer.get_global_rect().position.y,
		"large-text plot cards keep the footer action clear")
	await shot_window("garden_plot_large", app.manage_window)
	app.close_manage_center()
	app.model.state.profile.crops = unlocked_crops
	app.s4_menu.garden_menu("种植");await frames()
	for section in [["种植与托管","生产地"],["伙伴与访客","当前伙伴"],["心愿与收藏","收藏"],["系统设置","窗口与显示"]]:
		var nav:=find_button(app.manage_window,section[0])
		check(nav != null, "centre navigation lists " + str(section[0]))
		if nav == null:continue
		await click(app.manage_window,nav.get_global_rect().get_center())
		check(find_text(app.manage_window,section[1]),
			"large-text centre page keeps its content for "+section[0])
		await shot_window("centre_large_"+str(section[0]), app.manage_window)
	app.close_manage_center();await frames()
	app.s4_menu.play_menu();await frames()
	await shot("game_library_large_cabinets")
	await select_arcade_tab(app.companion_menu, "分数挑战")
	var scroll: ScrollContainer=app.companion_menu_scroll
	var scrollbar:=scroll.get_v_scroll_bar()
	check(scrollbar.max_value>scrollbar.page,"large-text arcade library scrolls")
	scroll.scroll_vertical=roundi(scrollbar.max_value);await frames()
	var easy:=find_button(app.modal,"轻松模式")
	var tabs: Control = app.modal.find_child("ArcadeTabs",true,false)
	check(tabs.get_global_rect().end.y <= scroll.get_global_rect().position.y,"滚动挑战列表时分类保持可点击")
	check(scroll.get_global_rect().has_point(easy.get_global_rect().get_center()),"light mode action is reachable by scrolling")
	var easy_before: bool=app.model.state.settings.easy_play
	await shot("game_library_large_bottom")
	await click(app.companion_menu,easy.get_global_rect().get_center())
	check(app.model.state.settings.easy_play!=easy_before,"light mode card updates the existing setting")
	app.close_modal()
	app.model.state.settings.large_text=false
	app.refresh_text_size()
	app.desktop_view.toggle_garden_quick_bar();await frames()
	var main_button := app.desktop_view.garden_quick_bar.get_child(0) as Button
	await click(app.companion_window, main_button.get_global_rect().get_center())
	check(app.model.state.mode == "main" and app.model.state.battle == battle, "tower defense action restores the existing battle")
	app.switch_mode("pet");await frames()
	app.notify("伙伴已放下")
	await frames()
	var foreground: Color = app.toast.get_theme_color("font_color")
	var background: Color = app.toast_back.get_theme_stylebox("panel").bg_color
	check(app.toast_back.visible and absf(foreground.get_luminance() - background.get_luminance()) > .45, "pet notification is visible and readable")
	var canvas := Vector2(app.desktop_view.PetLife.CANVAS)
	check(Rect2(Vector2.ZERO, canvas).encloses(app.toast_back.get_rect()), "notification stays inside pet window")
	await shot("pet_readable_notice")
	app.toast_time = 0
	app.model.camp_goals.animate("idle")
	var pet: Node2D = app.desktop_view.pet_life
	pet.set_mode("quiet")
	var quiet_position: Vector2 = pet.foot()
	for i in range(140):
		app.model.camp_tick(.05)
		app.desktop_view._process(.05)
	check(pet.foot() == quiet_position and pet.state not in ["walk", "special", "approach_toy"], "quiet mode stays still while its poses animate")
	app.model.camp_goals.animate("idle");app.model.state.camp.care_in=0;app.desktop_view.interact("pet");check(app.model.state.camp.life_clip=="pet_start","tap does not cut off pet-start animation")
	for i in range(10):app.model.camp_tick(.05)
	app.desktop_view.refresh();check(app.model.state.camp.life_clip=="pet_loop","tap reaches full pet reaction")
	await shot("pet_reaction")
	for i in range(32):app.model.camp_tick(.05)
	check(app.model.state.camp.life_clip=="idle","pet reaction returns naturally to idle")
	app.model.care("pet");app.model.state.camp.pet_held=true
	for i in range(70):app.model.camp_tick(.05)
	check(app.model.state.camp.life_clip=="pet_loop","held petting sustains loop without repeated business action")
	app.model.camp_goals.end_pet()
	for i in range(24):app.model.camp_tick(.05)
	check(app.model.state.camp.life_clip=="idle","release ends held loop normally")
	app.s4_menu.pet_menu();await frames()
	var feeding := find_label(app.companion_menu_body,"喂食")
	check(feeding != null,"compact menu keeps the quick feed action")
	if feeding != null:
		await click(app.companion_menu,feeding.get_global_rect().get_center())
	check(app.model.state.camp.life_clip=="eat" and not app.modal_open,"the quick feed action plays eating and dismisses the window")
	await shot("eat_reaction")
	for i in range(65):app.model.camp_tick(.05)
	check(app.model.state.camp.life_clip=="idle","eating and the first affection unlock finish naturally")
	# Cabinet exit can settle arcade experience. Keep these input checks out of
	# the following companion pilot's affection fixture.
	var affection: Dictionary = app.model.state.camp.companion_affection.duplicate(true)
	var goals = app.model.camp_goals
	var pending_pose: String = goals.pending_affection
	var pending_actor: String = goals.pending_affection_actor
	for kind in ["play_ball","play_pea"]+Arcade.KINDS:
		app.model.camp_goals.stop_activity();app.model.camp_goals.animate("idle");app.model.camp_goals.start_activity_legacy(kind);app.resize_companion();await frames()
		check(app.desktop_view.sprite==null if kind!="play_pea" else not app.desktop_view.sprite.is_playing(),"game avatar rule "+kind)
		if kind in Arcade.KINDS:
			check(app.companion_window.content_scale_size==Vector2i(480,400),"new game has dedicated playfield "+kind)
			await click(app.companion_window,Vector2(210,150));check(not app.model.state.camp.activity.shot.is_empty() or kind=="play_pinball","mouse fires through real input pipeline "+kind)
		await shot(kind)
		var exit_button := app.desktop_view.find_child("Exit",true,false) as Button
		await click(app.companion_window,exit_button.get_global_rect().get_center())
		check(app.model.state.camp.activity.is_empty(),"exit icon closes "+kind)
	app.model.state.camp.companion_affection = affection
	goals.pending_affection = pending_pose
	goals.pending_affection_actor = pending_actor
	await companion_pilot()
	await companion_affection()
	app.audio.stop_all();var report={"assertions":assertions,"failures":failures,"gameplay":gameplay};var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close();print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
func _initialize() -> void:call_deferred("run")
