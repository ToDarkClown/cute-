extends SceneTree
## Check the configured player entry, never a CLI level override. Isolated slot only.
var fails:Array[String]=[]
var facts:Dictionary={}
func check(value:bool,description:String)->void:
	if not value:
		fails.append(description)
		push_error(description)
func _initialize()->void:call_deferred("run")
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[1]!="--test-user" or DisplayServer.get_name()!="headless":
		quit(2);return
	var siblings:={}
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var path:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not path.is_absolute_path() or path.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(path):quit(2);return
		siblings[path.get_base_dir().to_lower()]=true
	if siblings.size()!=1 or not str(siblings.keys()[0]).get_file().begins_with("s5_m15_formal_entry_probe_"):quit(2);return
	var user_path:=ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/")
	var ns:String=ProjectSettings.get_setting("application/config/custom_user_dir_name","")
	if ns!="GardenGuard" or user_path.to_lower()!=OS.get_environment("APPDATA").replace("\\","/").path_join(ns).to_lower():quit(3);return
	# We do not accept any terms. This synthetic pre-acknowledged fixture exists only in a disposable test user.
	var terms:=FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges()
	if terms.is_empty() or FileAccess.file_exists("user://audio_terms.sha256"):quit(4);return
	var receipt:=FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	if receipt==null:quit(5);return
	receipt.store_string(terms.sha256_text());receipt.close()
	var path:String=ProjectSettings.get_setting("application/run/main_scene","")
	var scene:=load(path) as PackedScene
	check(path=="res://scenes/garden_guard/campaign.tscn" and scene!=null,"Correct formal default scene")
	if scene==null:quit(6);return
	var host:Node=scene.instantiate();root.add_child(host)
	for i in 150:
		await process_frame
		if host.get("blocked")==true or (host.get("loading")==false and host.get("current")=="G001" and host.get("app")!=null):break
	var view:Variant=host.get("app")
	check(not bool(host.get("blocked")) and bool(host.get("opened")) and not bool(host.get("had_save")),"Started from real fresh formal slot")
	check(host.get("current")=="G001" and is_instance_valid(view),"Fresh official default G001")
	if is_instance_valid(view):
		var model:Variant=view.model
		var b:Dictionary=model.state.battle
		facts={"scene":path,"namespace":ns,"level":host.current,"model":model.get_script().resource_path,"wallet":model.state.profile.coins,"phase":b.get("phase"),"flags":args,"save_dir":user_path}
		check(not str(facts.model).begins_with("res://tests/"),"No test model")
		check(model.state.profile.coins==6000 and model.state.profile.cleared.is_empty(),"Confirmed original fresh wallet / no dev progress")
		check(b.get("phase")=="prep" and model.held_candidate.get("id")=="G001","Uses shipped G001 data and playable prep")
		check(not host.travel("G300"),"Locked high level cannot be opened by ordinary player")
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	if file==null:quit(7);return
	file.store_string(JSON.stringify({"complete":true,"failures":fails,"effective":facts,"scope":"Headless actual player main; synthetic terms receipt in empty isolated four-directory sandbox. Not player consent, rendered UI or level victory."},"  "))
	file.close();root.remove_child(host);host.free();await process_frame
	quit(0 if fails.is_empty() else 1)

