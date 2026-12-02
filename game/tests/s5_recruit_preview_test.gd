extends SceneTree

var app: Node
var failures: Array[String]=[]
var assertions := 0
var previous_mouse := Vector2.ZERO

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:
		failures.append(message)
		push_error(message)

func frames(count: int=4) -> void:
	for i in range(count):await process_frame

func move_mouse(point: Vector2, held: bool=false) -> void:
	root.warp_mouse(point)
	var motion := InputEventMouseMotion.new()
	motion.position=point
	motion.relative=point-previous_mouse
	previous_mouse=point
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(motion,true)

func mouse_button(point: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position=point
	event.button_index=button
	event.pressed=down
	root.push_input(event,true)

func click(point: Vector2, button: MouseButton=MOUSE_BUTTON_LEFT) -> void:
	move_mouse(point)
	mouse_button(point,button,true)
	mouse_button(point,button,false)
	await frames()

func card(actor: String) -> Button:
	for button in app.main_view.guard_buttons:
		if button.actor_id==actor:return button
	return null

func wait_for_preview(actor: String) -> void:
	var view = app.main_view
	var deadline := Time.get_ticks_msec() + 8000
	var fallback_visible := true
	while view.selected == actor and not view.recruit_art_loaded and Time.get_ticks_msec() < deadline:
		fallback_visible = fallback_visible and view.recruit_preview.visible and view.recruit_portrait.visible
		await process_frame
	check(fallback_visible, "cold guardian still follows the pointer while its animation loads")
	check(view.selected == actor and view.recruit_art_loaded and view.recruit_sprite.visible,
		"guardian animation and equipped art are ready for " + actor)

func shot(name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir().path_join("recruit_"+name+".png"))

func check_card_types() -> void:
	var types := {"bigmouth": "近战拦截", "healer": "单体治疗", "longneck": "远程单体", "fog": "范围减速",
		"mushroom": "范围伤害", "bell": "群体辅助", "deepseek": "远程控场", "claude": "结界控场"}
	for large_text in [false, true]:
		app.model.state.settings.large_text = large_text
		app.refresh_text_size()
		await frames()
		for actor in types:
			var button := card(actor)
			var detail := button.get_node("RecruitDetails") as Label
			var cost_label := button.get_node("RecruitCost") as Label
			var cost: int = app.model.stats(actor).cost
			check(detail.text == types[actor] and cost_label.text == "%d粮" % cost, actor + " displays its cost and combat role")
			check(detail.position.x + detail.get_minimum_size().x <= button.size.x, actor + " role fits its card")
			check(cost_label.position.x + cost_label.size.x <= button.size.x, actor + " cost fits its card")
		await shot("roster_large" if large_text else "roster")
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	await frames()

func check_skin_preview() -> void:
	var view: Control=app.main_view
	var profile: Dictionary=app.model.state.profile
	var shop: RefCounted=app.model.cosmetic_shop
	var items := ["bigmouth_garden","bigmouth_palette","straw_hat","paper_ring","claude_coco"]
	var budget := 0
	for item in items:
		budget += int(shop.by_id[item].price)
	app.model.Wallet.credit(profile,maxi(0,budget-profile.coins),"legacy","recruit_preview/wardrobe_fixture")
	for item in items:
		check(shop.purchase(profile,item).is_empty(),"purchase test appearance: "+item)
	var outfit := {"skin":"bigmouth_garden","color":"bigmouth_palette","head":"straw_hat","aura":"paper_ring"}
	check(shop.apply_outfit(profile,"bigmouth",outfit).is_empty(),"equip guardian skin with palette and accessories")
	check(shop.apply_outfit(profile,"claude",{"skin":"claude_coco"}).is_empty(),"equip a distinct HD guardian skin")
	await click(card("bigmouth").get_global_rect().get_center())
	await wait_for_preview("bigmouth")
	var sprite: AnimatedSprite2D=view.recruit_sprite
	check(sprite.animation=="held" and sprite.sprite_frames==app.cosmetic_visuals.frames("bigmouth","life",outfit),"carried guardian uses the equipped skin's held animation")
	check(sprite.material!=null and sprite.get_meta("cosmetic_palette_key","")=="bigmouth/bigmouth_garden/life/bigmouth_palette","carried guardian uses its equipped palette")
	var rig: Node2D=sprite.get_meta("cosmetic_rig")
	check(rig.head.visible and rig.aura.visible and rig.missing.is_empty(),"held skin retains head and floating accessories")
	move_mouse(Vector2(450,350))
	await frames()
	await shot("skinned_carrying")
	await click(card("claude").get_global_rect().get_center())
	await wait_for_preview("claude")
	check(sprite.sprite_frames==app.cosmetic_visuals.frames("claude","life",{"skin":"claude_coco"}) and sprite.scale==Vector2.ONE*.75*app.art.life_render_scale("claude"),"switching guardian shows its own skin at the correct HD scale")
	check(sprite.material==null and not rig.head.visible and not rig.aura.visible,"switching guardian clears the previous palette and accessories")
	await click(card("healer").get_global_rect().get_center())
	await wait_for_preview("healer")
	check(sprite.sprite_frames==app.art.life_frames("healer") and not rig.head.visible and not rig.aura.visible,"unskinned guardian keeps its default look without stale accessories")
	await click(card("bigmouth").get_global_rect().get_center())
	check(shop.apply_outfit(profile,"bigmouth",{}).is_empty(),"remove the selected guardian's outfit")
	await frames()
	await wait_for_preview("bigmouth")
	check(sprite.animation=="held" and sprite.sprite_frames==app.art.life_frames("bigmouth") and sprite.material==null and not rig.head.visible and not rig.aura.visible,"changing the same guardian's equipment refreshes the pending preview")
	shop.apply_outfit(profile,"bigmouth",outfit)
	await frames()
	await wait_for_preview("bigmouth")
	var before_food: int=app.model.state.battle.food
	await click(view.MAP_ORIGIN+app.model.pad_position(3))
	var placed: Dictionary=app.model.state.battle.guardians.back()
	var actor: Node2D=view.nodes[placed.id]
	var landing: AnimatedSprite2D=actor.get_node_or_null("RecruitLanding")
	check(placed.pad==3 and landing!=null and not view.recruit_preview.visible,"place the equipped guardian and remove its pointer preview")
	if landing!=null:
		check(landing.animation=="land" and landing.sprite_frames==app.cosmetic_visuals.frames("bigmouth","life",outfit) and landing.material!=null,"landing keeps the equipped skin and palette")
		var landing_rig: Node2D=landing.get_meta("cosmetic_rig", null) if landing.has_meta("cosmetic_rig") else null
		check(landing_rig != null and landing_rig.head.visible and landing_rig.aura.visible and landing_rig.missing.is_empty(),"landing accessories follow the land pose")
	await create_timer(.4).timeout
	check(actor.sprite.visible and actor.sprite.sprite_frames==app.cosmetic_visuals.frames("bigmouth","battle",outfit),"landing returns to the same equipped battle skin")
	check(app.model.state.battle.food==before_food-app.model.stats("bigmouth").cost,"skin preview and landing spend only the single placement cost")

func run() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder="user://recruit_preview_isolated"
	root.add_child(app)
	await frames(8)
	app.model.state.settings.tutorial=false
	app.new_mission(false,"G001")
	for definition in app.model.data.guardians:
		if not definition.id in app.model.state.profile.unlocked:app.model.state.profile.unlocked.append(definition.id)
	app.main_view.rebuild()
	app.close_modal()
	app.model.state.mode="main"
	app.apply_mode()
	await frames()
	await check_card_types()
	var view: Control=app.main_view
	var battle: Dictionary=app.model.state.battle
	battle.food=100
	var before: Dictionary=battle.duplicate(true)
	await click(card("bigmouth").get_global_rect().get_center())
	check(view.selected=="bigmouth" and view.recruit_preview.visible,"clicking a card immediately carries the guardian")
	await wait_for_preview("bigmouth")
	check(view.recruit_sprite.animation=="held" and view.recruit_sprite.sprite_frames==app.art.life_frames("bigmouth"),"preview uses the guardian's desktop held animation")
	check(view.recruit_preview.mouse_filter==Control.MOUSE_FILTER_IGNORE,"preview does not intercept placement clicks")
	move_mouse(Vector2(450,350))
	await frames()
	check(view.recruit_preview.position.distance_to(Vector2(450,350)-view.recruit_preview.size*.5+Vector2(22,-16))<1.0,"preview follows pointer across the battlefield within window pixel rounding")
	await shot("carrying")
	await click(Vector2(850,604))
	check(view.selected=="bigmouth" and view.recruit_preview.visible and battle==before,"clicking empty ground keeps carrying without changing battle state")
	await click(card("healer").get_global_rect().get_center())
	await wait_for_preview("healer")
	check(view.selected=="healer" and view.recruit_sprite.sprite_frames==app.art.life_frames("healer"),"switching cards replaces the carried guardian")
	await click(card("healer").get_global_rect().get_center(),MOUSE_BUTTON_RIGHT)
	check(view.selected.is_empty() and not view.recruit_preview.visible and battle==before,"right click over the card area cancels without spending food")
	check(not view.board._can_drop_data(app.model.pad_position(0),{"actor":"healer"}),"cancelled native drag data cannot place a guardian")
	await click(card("bigmouth").get_global_rect().get_center())
	await click(view.MAP_ORIGIN+app.model.pad_position(0))
	check(battle.guardians.size()==1 and battle.food==100-app.model.stats("bigmouth").cost,"click placement commits exactly one guardian and one cost")
	if battle.guardians.is_empty():
		finish()
		return
	check(view.selected.is_empty() and not view.recruit_preview.visible,"successful placement removes the pointer preview")
	var guard_id: int=battle.guardians[0].id
	var actor: Node2D=view.nodes[guard_id]
	check(actor.has_node("RecruitLanding") and not actor.sprite.visible,"successful placement plays the land animation on the grass pad")
	await shot("landing")
	await create_timer(.4).timeout
	check(not actor.has_node("RecruitLanding") and actor.sprite.visible,"landing returns to the normal battle sprite")
	check(battle.guardians.size()==1 and battle.food==100-app.model.stats("bigmouth").cost,"finishing animation never repeats placement or cost")
	await click(card("bigmouth").get_global_rect().get_center())
	await click(view.MAP_ORIGIN+app.model.pad_position(0),MOUSE_BUTTON_RIGHT)
	check(view.selected.is_empty() and not view.recruit_preview.visible and not app.modal_open,"right click over an occupied pad cancels carrying before inspecting the guardian")
	await click(view.MAP_ORIGIN+app.model.pad_position(0))
	check(view.selected_guard_id==guard_id and not view.recruit_preview.visible,"inspecting a placed guardian does not carry a duplicate")
	await click(card("claude").get_global_rect().get_center())
	await wait_for_preview("claude")
	check(view.recruit_sprite.sprite_frames==app.art.life_frames("claude") and view.recruit_sprite.scale==Vector2.ONE*.75*app.art.life_render_scale("claude"),"HD guardian held art uses the normalized desktop scale")
	app.open_modal("测试")
	await frames()
	check(not view.recruit_preview.visible,"modal hides the carried art")
	app.close_modal()
	await frames()
	await click(Vector2(850,604),MOUSE_BUTTON_RIGHT)
	check(view.selected.is_empty() and not view.recruit_preview.visible,"right click on the battlefield cancels")
	# Native held dragging continues to use a single shared preview.
	var source: Vector2=card("healer").get_global_rect().get_center()
	move_mouse(source)
	mouse_button(source,MOUSE_BUTTON_LEFT,true)
	await frames()
	move_mouse(source-Vector2(30,0),true)
	await frames()
	var target: Vector2=view.MAP_ORIGIN+app.model.pad_position(1)
	move_mouse(target,true)
	await frames()
	check(root.gui_is_dragging() and view.recruit_preview.visible,"held dragging displays the shared carried art")
	mouse_button(target,MOUSE_BUTTON_LEFT,false)
	await frames()
	check(battle.guardians.size()==2 and battle.guardians.back().pad==1 and not view.recruit_preview.visible,"held drag places once on the intended pad")
	# A right click during native dragging must invalidate the pending drop.
	source=card("bigmouth").get_global_rect().get_center()
	move_mouse(source)
	mouse_button(source,MOUSE_BUTTON_LEFT,true)
	await frames()
	move_mouse(source-Vector2(30,0),true)
	await frames()
	target=view.MAP_ORIGIN+app.model.pad_position(2)
	move_mouse(target,true)
	await frames()
	mouse_button(target,MOUSE_BUTTON_RIGHT,true)
	mouse_button(target,MOUSE_BUTTON_RIGHT,false)
	mouse_button(target,MOUSE_BUTTON_LEFT,false)
	await frames()
	check(battle.guardians.size()==2 and view.selected.is_empty() and not view.recruit_preview.visible,"right click during a held drag cancels the pending placement")
	await click(card("bigmouth").get_global_rect().get_center())
	var food: int=battle.food
	battle.food=0
	view.drop_actor("bigmouth",2)
	check(view.recruit_preview.visible and battle.guardians.size()==2 and battle.food==0,"invalid placement retains preview and plays no landing")
	battle.food=food
	app.model.state.settings.reduced_motion=true
	await click(view.MAP_ORIGIN+app.model.pad_position(2))
	check(battle.guardians.size()==3 and not view.nodes[battle.guardians.back().id].has_node("RecruitLanding"),"reduced motion places immediately without landing animation")
	app.model.state.settings.reduced_motion=false
	await check_skin_preview()
	await click(card("bigmouth").get_global_rect().get_center())
	app.model.start_wave()
	view.refresh()
	check(view.selected.is_empty() and not view.recruit_preview.visible,"starting battle clears the pending recruit")
	finish()

func finish() -> void:
	app.audio.stop_all()
	var report := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures}))
	report.close()
	quit(0 if failures.is_empty() else 1)
