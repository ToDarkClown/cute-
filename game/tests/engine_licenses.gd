extends SceneTree
func _initialize() -> void:
	var output = FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	output.store_string("Godot Engine "+Engine.get_version_info().string+"\n\n"+Engine.get_license_text()+"\n\n")
	output.store_string(JSON.stringify(Engine.get_copyright_info(),"\t")+"\n\n")
	output.store_string(JSON.stringify(Engine.get_license_info(),"\t"))
	output.close(); quit()
