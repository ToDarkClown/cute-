extends "res://scripts/garden_guard/app.gd"
## Only the retired S5 scene uses this wrapper. Never installed in the campaign.
## No save read or inherited ready/teardown on rejection. Non-mutating checks.
var _legacy_started := false
static func isolation_ok(user_args:PackedStringArray, dirs:Dictionary, user_dir:String) -> bool:
	if not "--test-user" in user_args:return false
	var parent:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=str(dirs.get(key,"")).replace("\\","/").simplify_path().trim_suffix("/").to_lower()
		if not d.is_absolute_path() or d.get_file()!=key.to_lower() or (not parent.is_empty() and parent!=d.get_base_dir()):return false
		parent=d.get_base_dir()
	return user_dir.replace("\\","/").simplify_path().trim_suffix("/").to_lower().begins_with(parent.path_join("appdata")+"/")
static func allowed(user_args:PackedStringArray,dirs:Dictionary,user_dir:String,driver:String)->bool:
	if not isolation_ok(user_args,dirs,user_dir):return false
	if "--legacy-test" in user_args:return true
	# A bound historical SceneTree driver counts as explicit legacy intent. An
	# arbitrary --preview flag, F6, scene path, title or user directory does not.
	return driver.begins_with("res://tests/") and driver.ends_with(".gd") and not driver.contains("..") and not driver.get_file().begins_with("m20_") and not driver.get_file().begins_with("m15_player")
func _ready()->void:
	var dirs:Dictionary={}
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:dirs[k]=OS.get_environment(k)
	var driver:Script=get_tree().get_script()
	var bound:=driver.resource_path if driver!=null else ""
	if not allowed(OS.get_cmdline_user_args(),dirs,ProjectSettings.globalize_path("user://"),bound):
		# Constructor allocation normally adopted by the inherited ready.
		if is_instance_valid(tooltip_style) and tooltip_style.get_parent()==null:add_child(tooltip_style)
		process_mode=Node.PROCESS_MODE_DISABLED
		printerr("M20_RETIRED_SCENE: historical component only; use tools/play_fresh.cmd for isolated current gameplay. No legacy gameplay or save initialized.")
		get_tree().quit(78)
		return
	_legacy_started=true
	print("M20_LEGACY_COMPONENT: approved isolated historical test; not formal QA")
	super._ready()
func _exit_tree()->void:
	if _legacy_started:super._exit_tree()
