extends "res://tests/m14_journey.gd"
## Source-only observer. It resolves the project's real main scene, never the candidate scene
## or developer host. Original UI and natural-combat input recipes are reused, not their facts.
const FORMAL_SCENE := "res://scenes/garden_guard/campaign.tscn"
const NAMESPACE := "GardenGuard"
const Modes := preload("res://tests/m15_mode_checks.gd")
var guide_samples:Dictionary={}
func _initialize()->void:
	task=option_("--qa=")
	var dir:=OS.get_environment("GG_M15_EVIDENCE")
	if "--test-user" not in OS.get_cmdline_user_args() or task not in ["course","resume","loss","after-switch","modes"] or not dir.is_absolute_path() or not DirAccess.dir_exists_absolute(dir):
		quit(2);return
	report_path=dir.path_join("native.json")
	call_deferred("run")
func write_report(ok:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"schema":"gg.formal.native-flow/1","task":task,"complete":ok,"scope":"real default source scene; observer-driven UI and accelerated production battle steps, not human QA","ready":opening,"guide_samples":guide_samples,"failures":failures,"checks":observations},"  "))
func run()->void:
	var scene:=str(ProjectSettings.get_setting("application/run/main_scene",""))
	var ns:=str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))
	var userdata:=ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/")
	var sandbox:=(OS.get_environment("APPDATA").replace("\\","/").path_join(NAMESPACE)).simplify_path().trim_suffix("/")
	opening={"entry_check":{"scene":scene,"namespace":ns,"user_dir":userdata,"isolated_expected":sandbox,"old_override_absent":OS.get_environment("GG_M14_PROFILE_ROOT").is_empty()}}
	if not require_(scene==FORMAL_SCENE and ns==NAMESPACE and userdata.nocasecmp_to(sandbox)==0 and OS.get_environment("GG_M14_PROFILE_ROOT").is_empty(),"actual default scene and fresh formal account; no candidate slot"):return
	if current_scene==null:
		if not require_(change_scene_to_file(scene)==OK,"resolve project main scene like a normal launch"):return
		await scene_changed
	host=current_scene
	if not require_(host!=null and host.scene_file_path==FORMAL_SCENE,"formal root actually instantiated"):return
	var until:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<until and not host.blocked:
		if is_instance_valid(host.app) and host.app.model!=null and is_instance_valid(host.app.main_view) and not host.loading:break
		await frames(2)
	if not require_(not host.blocked and not host.loading and is_instance_valid(host.app) and host.app.model!=null and is_instance_valid(host.app.main_view),"default player initialized without debug override"):return
	app=host.app;await frames(10)
	var enter:=player_menu_button()
	if enter!=null:await click_control(enter)
	var m=app.model
	opening.merge({"id":host.current,"scene":scene,"namespace":ns,"actual_user_dir":userdata,"host":host.get_script().resource_path,"model":m.get_script().resource_path,"initial_wallet":m.state.profile.coins,"cleared":m.state.profile.cleared.duplicate(),"engine":Engine.get_version_info(),"fresh_slot":not host.had_save})
	if not require_(not m.m67_quick and not opening.host.begins_with("res://tests/") and not opening.model.begins_with("res://tests/"),"normal wallet, no dev/quick/QA host or model"):return
	var live:Dictionary=preload("res://tests/m20_formal_source.gd").inspect(host,app)
	opening["source_witness"]=live
	if not require_(live.ok,"same-process M20 formal source: "+str(live.issues)):return
	await observe_game()
	write_report(failures.is_empty());quit(0 if failures.is_empty() else 1)
func expected_journey_model()->String:
	return "res://scripts/garden_guard/m19/honor_model.gd"
func observe_game()->void:
	var m=app.model
	match task:
		"course":
			if not require_(not host.had_save and host.current=="G001" and m.state.profile.cleared.is_empty() and m.state.profile.coins==6000,"new formal account starts G001 with confirmed price table and 6000, not migrated"):return
			await super.observe_game()
			if not failures.is_empty():return
			verify(guide_samples.has("G001") and guide_samples.G001.values().any(func(s):return "菜叶柯基" in s),"actual G001 coach text uses 菜叶柯基")
			verify(guide_samples.has("G003") and not guide_samples.G003.is_empty(),"actual G003 evolution coach text captured")
			for id in guide_samples:
				for label in guide_samples[id].values():verify("大嘴" not in label,"no retired guardian name in visible "+id+" guidance")
		"resume":
			if not require_(host.had_save and host.current=="G004","G004 from naturally generated formal saves after independent cold start"):return
			await Actions.compare_assets(self)
		"modes":
			if not require_(host.had_save and host.current=="G004","real G004 save with owned wardrobe, not enriched"):return
			await Modes.stability(self)
		"loss":
			if not require_(host.had_save and host.current=="G004","actual prior G004 natural save for loss"):return
			await Actions.loss(self)
			if failures.is_empty():await Modes.switch_after_retry(self)
		"after-switch":
			if not require_(host.had_save and host.current=="G002","intentional replay selection retained across independent process"):return
			await Actions.compare_assets(self)
func capture_guide()->void:
	if not is_instance_valid(app) or not is_instance_valid(app.field_guide):return
	var g=app.field_guide
	if not g.visible or g.current.is_empty() or not is_instance_valid(g.copy) or not g.copy.is_visible_in_tree():return
	var label:String=str(g.copy.text).replace("\n","").replace("\r","").replace(" ","")
	if not label.is_empty():guide_samples.get_or_add(str(host.current),{})[g.current]=label
func acknowledge()->void:
	capture_guide()
	await super.acknowledge()
func shot(name_:String)->void:
	capture_guide()
	await super.shot(str(host.current)+"-"+name_)
func recruit(view,model,actor:String)->void:
	# The legacy fast recipe clicked Recruit immediately after sowing. Let the
	# actual UI offer its "choose first guardian" instruction before that input.
	if model.m3_level_id()=="G001" and actor=="bigmouth" and model.state.battle.guardians.is_empty() and not guide_samples.get("G001",{}).has("M01"):
		var until:=Time.get_ticks_msec()+7000
		while Time.get_ticks_msec()<until:
			await frames(4);capture_guide()
			if guide_samples.get("G001",{}).has("M01"):break
		var actual:String=str(guide_samples.get("G001",{}).get("M01",""))
		if not require_(actual.contains("先选菜叶柯基") and not actual.contains("大嘴"),"visible first G001 recruit instruction M01 exactly uses approved name"):return
		await shot("first-recruit-instruction")
	await super.recruit(view,model,actor)
