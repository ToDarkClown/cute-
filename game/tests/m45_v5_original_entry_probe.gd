extends SceneTree
## The historical S5 entry remains directly testable after M15's formal cutover.
## Its complete original ruleset assertions stay unchanged; M15 has a separate default-entry probe.
var failures:Array=[]
func note(ok:bool,msg:String)->void:
	if not ok:
		failures.append(msg)
		push_error(msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	var arg:=OS.get_cmdline_user_args()
	if arg.is_empty() or "--test-user" not in arg or "--m45-v5" in arg or DisplayServer.get_name()!="headless":quit(2);return
	var parent_dir:=""
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var path:=OS.get_environment(key).replace("\\","/")
		if parent_dir=="":parent_dir=path.get_base_dir()
		if path.get_base_dir()!=parent_dir or not parent_dir.get_file().begins_with("s5_m45_v5_original_entry_probe_") or path.get_file().to_upper()!=key:quit(2);return
	var scene_path:="res://scenes/garden_guard/app.tscn"
	var scene:Node=load(scene_path).instantiate()
	root.add_child(scene)
	for _i in 4:await process_frame
	var model=scene.model
	note(not model.has_method("v5_growth_active"),"Official app must not instantiate Q test model")
	note(model.start_mission(false,"G001"),"Real G001 started from empty isolated profile")
	note(model.is_s5(),"Ordinary official ruleset active")
	var b:Dictionary=model.state.battle
	var open_food:int=b.food
	var gpad:=-1
	for i in 120:
		if i>=model.map_data().pads.size():break
		if model.placement_error("bigmouth",i)=="":gpad=i;break
	note(gpad>=0 and model.place("bigmouth",gpad),"Paid ordinary recruit at legal foot")
	note(model.start_wave(),"Start actual official first wave")
	var t:=0
	while b.phase=="battle" and t<1200 and b.enemies.is_empty():
		model.tick();t+=1
	note(not b.enemies.is_empty(),"Official first direct enemy spawned")
	var target:Dictionary=b.enemies[0] if not b.enemies.is_empty() else {}
	note(not target.has("v5_native_hp") and not b.has("v5_harvest_receipts"),"No isolated V5 fields in official battle")
	var report:={"complete":true,"failures":failures,"entry":scene_path,"model":model.get_script().resource_path,"official_level":b.level,"food":open_food,"paid_foot":gpad,"first_enemy":target.get("actor",""),"hp":target.get("max_hp",0),"tick":t,"flags":arg}
	var f:=FileAccess.open(arg[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	scene.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
