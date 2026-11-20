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

func shot(name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir().path_join("recruit_"+name+".png"))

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
	var view: Control=app.main_view
	var battle: Dictionary=app.model.state.battle
	battle.food=100
	var before: Dictionary=battle.duplicate(true)
	await click(card("bigmouth").get_global_rect().get_center())
	check(view.selected=="bigmouth" and view.recruit_preview.visible,"clicking a card immediately carries the guardian")
	check(view.recruit_sprite.animation=="held" and view.recruit_sprite.sprite_frames==app.art.life_frames("bigmouth"),"preview uses the guardian's desktop held animation")
	check(view.recruit_preview.mouse_filter==Control.MOUSE_FILTER_IGNORE,"preview does not intercept placement clicks")
	move_mouse(Vector2(450,350))
	await frames()
	check(view.recruit_preview.position.distance_to(Vector2(450,350)-view.recruit_preview.size*.5+Vector2(22,-16))<1.0,"preview follows pointer across the battlefield within window pixel rounding")
	await shot("carrying")
	await click(Vector2(850,604))
	check(view.selected=="bigmouth" and view.recruit_preview.visible and battle==before,"clicking empty ground keeps carrying without changing battle state")
	await click(card("healer").get_global_rect().get_center())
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
