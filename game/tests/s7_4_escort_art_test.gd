extends SceneTree
## Presentation only. Construct states in an isolated QA profile, never the player's save.
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Profiles := preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const Cart := preload("res://scripts/garden_guard/s7_2_escort_cart.gd")
var app: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("S74_ESCORT_ART " + label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(tag: String) -> void:
	var output := OS.get_environment("S74_ATMO_EVIDENCE")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and image.save_png(output.path_join(tag + ".png")) == OK, "capture " + tag)


func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(12)
	Profiles.install(app.model,"C",299)
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	if DisplayServer.get_name() != "headless":
		app.main_size = Vector2i(1280,720)
		app.last_main_window_size = app.main_size
		root.size = app.main_size
	for id in ["G067","G174","G204","G225","G228","G245","G264"]:
		app.paused = true
		app.new_mission(false,id)
		app.close_modal()
		app.clear_notice()
		await frames(4)
		var v: Node = app.main_view
		var b: Dictionary = app.model.state.battle
		var escort: Dictionary = b.get("mechanics",{}).get("escort",{})
		check(b.level == id,id + " opens official level")
		if escort.is_empty():
			continue
		var cart := v.escort_cart as Cart
		check(is_instance_valid(cart),id + " valid wagon")
		if not is_instance_valid(cart):
			continue
		var mat := v.escort_road_mark_layer.material as ShaderMaterial
		check(mat != null and "board_xy" in mat.shader.code and v.escort_road_mark_layer.get_index() < v.actor_layer.get_index(),id + " dry ink on the ground canvas")
		var marks: Array[Dictionary] = v.escort_road_marks()
		check(marks.front().tag == "装货" and marks[escort.stops.size()-1].tag == "卸货",id + " station meanings preserved")
		check(cart.garden_art_active and cart.sprite.material == null and cart.sprite.texture.get_size() == Vector2(320,224),id + " new wagon as default")
		check(cart.near_wheel.visible and cart.far_wheel.visible and cart.near_wheel.texture.get_size() == Vector2(130,130),id + " two independently rolling wheels")
		var original_rotation := cart.near_wheel.rotation
		b.goal.cart.distance += 27.0
		cart.update_cart(.15,true)
		check(absf(cart.near_wheel.rotation - original_rotation) > .01,id + " wheels roll when cart advances")
		b.goal.cart.hp = 1
		cart.update_cart(0.0,false)
		check(cart.low and cart.observed_hp == 1 and cart.hit_time > 0.0,id + " visual state records hit and low health")
		app.model.state.settings.reduced_motion = true
		cart.update_cart(.2,true)
		check(is_zero_approx(cart.near_wheel.rotation), id + " reduced motion keeps wheel still")
		app.model.state.settings.reduced_motion = false
		if id == "G067":
			await shot(id + "_cart_low_and_ground_stamp")
			b.goal.cart.hp = cart.maximum
			cart.update_cart(.6,true)
			await shot(id + "_cart_full_and_ground_stamp")
	print("S74_ESCORT_ART_RESULT ",checks," checks ",failures," failures")
	app.queue_free()
	await frames(3)
	quit(int(failures>0))
