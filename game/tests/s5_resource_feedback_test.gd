extends SceneTree

var app: Node
var failures: Array[String]=[]
var assertions := 0
var samples: Array=[]

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)

func clear_floats() -> void:
	for child in app.resource_badges.get_children():
		app.resource_badges.remove_child(child)
		child.queue_free()

func sample(node: Control, stage: String) -> void:
	samples.append({"stage":stage,"position":[node.position.x,node.position.y],"alpha":node.modulate.a,"scale":node.scale.x})
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var folder := OS.get_cmdline_user_args()[0].get_base_dir()
	app.current_window().get_texture().get_image().save_png(folder.path_join("resource_"+stage+".png"))

func animated_case(large: bool) -> void:
	clear_floats()
	app.model.state.settings.large_text=large
	app.resource_badge("金币",12)
	var value: Control=app.resource_badges.get_child(0)
	var center: Vector2=app.resource_badges.size*.5
	var suffix := "large" if large else "normal"
	check(value.get_global_transform().origin.distance_to(app.main_view.board.get_global_rect().get_center())<1,"new value starts at battle area center "+suffix)
	check(value.modulate.a==0,"new value starts transparent "+suffix)
	await create_timer(.06).timeout
	check(value.modulate.a>0 and value.modulate.a<1,"value fades in "+suffix)
	await sample(value,"enter_"+suffix)
	await create_timer(.35).timeout
	check(value.modulate.a>.98 and absf(value.scale.x-1)<.02,"text settles fully visible after its gentle pop "+suffix)
	check(value.position.y<center.y-8,"text rises from center "+suffix)
	var readable_y: float=value.position.y
	await sample(value,"read_"+suffix)
	await create_timer(1.42).timeout
	check(value.modulate.a>0 and value.modulate.a<.8,"value fades out "+suffix)
	check(value.position.y<readable_y-20,"value keeps rising while visible "+suffix)
	await sample(value,"exit_"+suffix)
	await create_timer(.6).timeout
	check(not is_instance_valid(value),"completed float cleans itself up "+suffix)

func run() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder="user://resource_feedback_test"
	app.model.state.mode="main"
	root.add_child(app)
	for i in range(6):await process_frame
	app.paused=true
	var food: int=app.model.state.battle.food
	var coins: int=app.model.state.profile.coins
	await animated_case(false)
	await animated_case(true)
	app.resource_badge("粮",3)
	app.resource_badge("金币",-6)
	await create_timer(.35).timeout
	var first: Control=app.resource_badges.get_child(0)
	var second: Control=app.resource_badges.get_child(1)
	check(first.position.y+first.text_extent.y*.5<second.position.y-second.text_extent.y*.5,"consecutive changes make room above the new value")
	await sample(second,"consecutive")
	for amount in range(5):app.resource_badge("粮",amount+1)
	check(app.resource_badges.get_child_count()==3,"rapid changes retain a bounded number of floats")
	check(app.resource_badges.mouse_filter==Control.MOUSE_FILTER_IGNORE,"overlay lets gameplay clicks pass through")
	clear_floats()
	app.model.state.settings.reduced_motion=true
	app.resource_badge("粮",-2)
	var still: Control=app.resource_badges.get_child(0)
	var origin: Vector2=still.position
	await create_timer(.4).timeout
	check(still.position.distance_to(origin)<1 and still.scale==Vector2.ONE,"reduced motion keeps the label stationary")
	check(still.modulate.a>.98,"reduced motion still reveals the change")
	await sample(still,"reduced_motion")
	clear_floats()
	app.model.state.settings.reduced_motion=false
	app.switch_mode("garden")
	for i in range(4):await process_frame
	app.resource_badge("金币",3)
	var companion: Control=app.resource_badges.get_child(0)
	await create_timer(.4).timeout
	check(app.resource_badges.get_parent()==app.companion_root,"companion float uses its own window")
	check(absf(companion.position.x-app.companion_root.size.x*.5)<1,"companion float stays horizontally centered")
	await sample(companion,"garden")
	check(app.model.state.battle.food==food and app.model.state.profile.coins==coins,"animation, replacement and cleanup never change balances")
	app.flush_save()
	app.audio.stop_all()
	var report := {"assertions":assertions,"failures":failures,"samples":samples}
	var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
