extends SceneTree
## Passive developer-only observer. Start the project's actual default, allow an
## ordinary consent/refusal, do not seed terms/coins/progress or touch personal files.
const Source=preload("res://tests/m20_formal_source.gd")
func _initialize()->void:
	var prefix:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var path:=Source.norm(OS.get_environment(key))
		if not path.is_absolute_path() or path.get_file()!=key.to_lower() or not path.get_base_dir().get_file().begins_with("isolated-level-") or (not prefix.is_empty() and prefix!=path.get_base_dir()):
			quit(2);return
		prefix=path.get_base_dir()
	if OS.get_cmdline_user_args()!=PackedStringArray(["--test-user"]) or Source.norm(ProjectSettings.globalize_path("user://"))!=Source.norm(OS.get_environment("APPDATA")).path_join("gardenguard"):
		quit(2);return
	call_deferred("_start")
func _start()->void:
	var scene:=str(ProjectSettings.get_setting("application/run/main_scene",""))
	if scene!=Source.SCENE:
		push_error("Formal project default was replaced.");quit(2);return
	if current_scene==null:
		if change_scene_to_file(scene)!=OK:quit(2);return
		await scene_changed
	var host=current_scene
	if not is_instance_valid(host) or host.scene_file_path!=scene or not host.has_signal("campaign_ready"):
		push_error("Wrong actual player root.");quit(2);return
	host.campaign_ready.connect(_identify.bind(host))
	if host.opened and not host.loading and is_instance_valid(host.app):_identify(host.current,host)
func _identify(_gid:String,host)->void:
	var receipt:=Source.inspect(host,host.app)
	if not receipt.ok:
		push_error("Formal isolated source mismatch: "+str(receipt.issues));quit(2);return
	var file:=FileAccess.open(OS.get_environment("APPDATA").get_base_dir().path_join("m20-source.json"),FileAccess.WRITE)
	if file==null:
		push_error("Formal isolated source receipt unavailable.");quit(2);return
	file.store_string(JSON.stringify(receipt,"  "));file.close()
