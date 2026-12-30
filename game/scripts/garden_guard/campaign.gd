extends "res://scripts/garden_guard/m14/player.gd"
## The single normal player entry. Gameplay, navigation, economy and save IO are
## shared with the approved runtime; no developer-level selection is linked.
const GraduationShow = preload("res://scripts/garden_guard/m20/graduation_show.gd")
var _graduation_run:=""
func uses_player_profile()->bool:return true

func _enter_tree()->void:
	super._enter_tree()
	Engine.set_meta("garden_guard_player",true)
	campaign_ready.connect(_restore_native_title)
	campaign_ready.connect(_listen_for_graduation)
	set_process(false)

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


# Only a fresh, successfully committed transition can schedule the automatic
# performance; merely loading a graduated save or reopening a result cannot.
func _listen_for_graduation(_gid:String)->void:
	_graduation_run=""
	set_process(false)
	if is_instance_valid(app) and app.model.has_signal("graduation_committed"):
		app.model.graduation_committed.connect(_queue_graduation)
func _queue_graduation(run_id:String)->void:
	_graduation_run=run_id
	set_process(not run_id.is_empty())
func _process(_dt:float)->void:
	if loading or blocked or not is_instance_valid(app) or _graduation_run!=str(app.model.state.battle.get("id","")):
		_graduation_run="";set_process(false);return
	# Do not cover the last monster, the usual victory effect, a blocking
	# storage error or a different modal. Wait for the *actual* result sheet.
	if not app.modal_open or not is_instance_valid(app.modal_actions) or not app.modal_actions.is_visible_in_tree():return
	var result:=app.modal_actions.get_node_or_null("ResultLevels") as Button
	if not is_instance_valid(result) or not result.is_visible_in_tree():return
	_graduation_run="";set_process(false)
	if app.model.state.battle.get("phase")=="victory" and not app.save_failure and not app.store.blocked:
		GraduationShow.present(app,app.show_result,false)
