extends SceneTree
## Real project main -> live pet/garden view, isolated fixture ownership for eight roles.
## No implication of native paint or human QA; no change to an actual save.
const Profiles = preload("res://scripts/garden_guard/s5_pet_profiles.gd")
var failures:Array[String] = []
var facts:Dictionary = {}
var assertions := 0

func check(v:bool, label:String) -> void:
	assertions += 1
	if not v:
		failures.append(label)
		push_error(label)

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[1]!="--test-user" or DisplayServer.get_name()!="headless": quit(2);return
	var tmp_parent := ""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var value := OS.get_environment(key).replace("\\","/").simplify_path()
		if not value.is_absolute_path() or value.get_file().to_upper()!=key or not DirAccess.dir_exists_absolute(value):quit(2);return
		if tmp_parent.is_empty(): tmp_parent = value.get_base_dir().to_lower()
		if tmp_parent!=value.get_base_dir().to_lower():quit(2);return
	if not tmp_parent.get_file().begins_with("s5_m16_pet_scale_probe_"):quit(2);return
	var ns := str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))
	var user_dir := ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/")
	if ns!="GardenGuard" or user_dir.to_lower()!=OS.get_environment("APPDATA").replace("\\","/").path_join(ns).to_lower() or FileAccess.file_exists("user://audio_terms.sha256"):quit(3);return
	var terms := FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges()
	if terms.is_empty():quit(4);return
	var synthetic := FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	if synthetic==null:quit(4);return
	synthetic.store_string(terms.sha256_text());synthetic.close()
	var main_path := str(ProjectSettings.get_setting("application/run/main_scene",""))
	var scene := load(main_path) as PackedScene
	if scene==null or main_path!="res://scenes/garden_guard/campaign.tscn":quit(5);return
	var host := scene.instantiate()
	root.add_child(host)
	for i in 180:
		await process_frame
		if host.get("blocked")==true or (host.get("loading")==false and host.get("current")=="G001" and host.get("app")!=null): break
	var app=host.get("app")
	check(is_instance_valid(app) and not bool(host.get("blocked")),"fresh formal host")
	if is_instance_valid(app):
		await sample(app)
	var out := FileAccess.open(args[0],FileAccess.WRITE)
	if out==null:quit(6);return
	out.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"facts":facts,"scope":"headless actual formal main + controlled role and furniture ownership; no real user save, native image or independent QA"}, "  "))
	out.close();root.remove_child(host);host.free();await process_frame
	quit(0 if failures.is_empty() else 1)

func sample(app) -> void:
	check(app.art.has_method("m16_life_anchor"),"shipped art knows new life atlas")
	if not app.art.has_method("m16_life_anchor"):return
	var camp:Dictionary=app.model.state.camp
	for actor:String in Profiles.LIFE_BODY:
		if actor not in app.model.state.profile.unlocked:app.model.state.profile.unlocked.append(actor)
	app.switch_mode("pet", Vector2i(160,165))
	await process_frame
	await process_frame
	var desk=app.desk_furniture
	if "cushion" not in camp.pet_life.furniture:camp.pet_life.furniture.append("cushion")
	desk.place("cushion")
	for actor:String in Profiles.LIFE_BODY:
		check(app.model.camp_goals.select_actor(actor),"existing selector "+actor)
		app.desktop_view.refresh()
		var pet=app.desktop_view.pet_life
		var body:AnimatedSprite2D=app.desktop_view.sprite
		var scale_px:float=app.desktop_view.window_factor()
		var ratio:float=desk.bounds("cushion").size.x / scale_px / float(pet.fit.body.x)
		check(ratio>=1.23 and ratio<=2.05,actor+" sofa/pet body ratio "+str(ratio))
		pet.motion.advance(0.1,pet.config,pet.foot(),true,false,false)
		facts[actor]={"body":str(pet.fit.body),"sofa_ratio":ratio,"pet_zoom":scale_px}
		if actor!="bigmouth": continue
		app.desktop_view.feed_selected("snack")
		check(pet.meal_left>0.0 and camp.life_clip=="eat","actual feeding dispatched")
		var frame_set:=body.sprite_frames
		var hits:=0
		for i in frame_set.get_frame_count("eat"):
			body.pause();body.animation=&"eat";body.frame=i
			var texture:=frame_set.get_frame_texture("eat",i)
			var registered:Vector2=app.art.m16_life_anchor(actor,"eat",i,"mouth")
			check(registered.is_finite() and registered.length() < 80,"registered mouth "+str(i))
			if not registered.is_finite(): continue
			for flipped in [false,true]:
				body.flip_h=flipped
				var at:Vector2=body.to_local(pet.to_global(pet.food_contact()))-body.offset
				if flipped: at.x=-at.x
				var uv:=at/texture.get_size()
				check((uv*128-registered).length()<.06,"feeding at rendered mouth/frame/flip "+str([i,flipped]))
				hits+=1
		facts[actor].feeding_frame_facings=hits
	for zoom:float in [1.0,1.5,2.0,3.0]:
		for dpi:int in [96,120,144,192,240]:
			desk._set_display_dpi(dpi,zoom)
			check(is_equal_approx(desk.factor/zoom,desk.ART_SCALE) and is_equal_approx(desk.pointer_scale,float(dpi)/96.),"same relative furniture size; real-DPI gestures")
	app.switch_mode("garden")
	await process_frame
	for actor:String in Profiles.LIFE_BODY:
		app.model.camp_goals.select_actor(actor)
		app.desktop_view.refresh()
		var s:AnimatedSprite2D=app.desktop_view.sprite
		var check_scale:float=app.desktop_view.garden_actor_scale(actor)*app.art.life_render_scale(actor)
		check(s.scale.distance_to(Vector2.ONE*check_scale)<.001 and s.get_parent()==app.desktop_view,actor+" garden body has fixed world calibration")
