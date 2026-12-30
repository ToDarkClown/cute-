extends "res://tests/m19_navigation_test.gd"
## Exercise the complete M19R handbook/album/honors path without weakening its original
## assertions. Only replace test fixture boot: actual configured campaign is current_scene.
const Source = preload("res://tests/m20_formal_source.gd")
var witness:Dictionary={}

func boot()->bool:
	var parent:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=Source.norm(OS.get_environment(key))
		if not d.is_absolute_path() or d.get_file()!=key.to_lower() or not d.get_base_dir().get_file().begins_with("m20-experience-") or (parent!="" and parent!=d.get_base_dir()):return rec(false,"refused non-isolated collection account")
		parent=d.get_base_dir()
	if not rec("--test-user" in OS.get_cmdline_user_args() and current_scene==null and str(ProjectSettings.get_setting("application/run/main_scene"))==Source.SCENE and Source.norm(ProjectSettings.globalize_path("user://"))==Source.norm(OS.get_environment("APPDATA").path_join("GardenGuard")),"actual project, four fresh roots and current scene, before any profile is loaded"):return false
	if not rec(change_scene_to_file(Source.SCENE)==OK,"boot default project rather than preview"):return false
	await scene_changed
	host=current_scene
	var until:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<until:
		if host.blocked:break
		if host.opened and not host.loading and is_instance_valid(host.app) and host.store.revision>0:
			app=host.app;witness=Source.inspect(host,app)
			return rec(witness.ok,"actual M20 formal campaign assembly",witness.issues)
		await create_timer(.03).timeout
	return rec(false,"no valid formal app")

func stop()->void:
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if not f:quit(2);return
	f.store_string(JSON.stringify({"scope":"M19R original UI navigation, pause and wallet assertions on M20 verified default current scene; Godot native viewport input, not human QA","source":witness,"checks":checks,"failures":failures,"frames":shots,"evidence_complete":failures.is_empty(),"product_pass":failures.is_empty(),"known_product_failures":[]},"  "))
	f.close()
	if is_instance_valid(host):host.free()
	quit(0 if failures.is_empty() else 1)

