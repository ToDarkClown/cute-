extends "res://scripts/garden_guard/m14/player.gd"
## The single normal player entry. Gameplay, navigation, economy and save IO are
## shared with the approved runtime; no developer-level selection is linked.
func uses_player_profile()->bool:return true

func _enter_tree()->void:
	super._enter_tree()
	Engine.set_meta("garden_guard_player",true)
	campaign_ready.connect(_restore_native_title)

func _ready()->void:
	# The consent window appears before campaign_ready (or any save access).
	# Set real OS chrome too: source/editor builds append a debug suffix when
	# Window.title is assigned through the usual editor path.
	_set_gate_native_title()
	call_deferred("_set_gate_native_title")
	super._ready()

func _set_gate_native_title()->void:
	if not opened and DisplayServer.get_name()!="headless":
		var label:=str(ProjectSettings.get_setting("application/config/name","守住萝卜田"))
		DisplayServer.window_set_title(label,get_window().get_window_id())

func _exit_tree()->void:
	Engine.remove_meta("garden_guard_player")
	super._exit_tree()

func _restore_native_title(_gid:String)->void:
	# Godot editor builds append "(DEBUG)" in native window chrome; use the
	# same public title for source play and templates, without touching the UI.
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_title(get_window().title,get_window().get_window_id())
