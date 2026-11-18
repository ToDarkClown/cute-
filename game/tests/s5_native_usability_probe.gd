extends SceneTree
var app: Node
var elapsed=0.0
var timer=0.0
var inputs=[]
func _initialize() -> void:call_deferred("start")
func start() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);app.store.folder="user://native_usability"
	app.switch_mode("pet");await process_frame;await process_frame;app.companion_window.position=Vector2i(650,380);app.s4_menu.play_menu()
	app.companion_window.window_input.connect(func(event):
		if event is InputEventKey or event is InputEventMouseButton:inputs.append({"t":elapsed,"type":event.get_class(),"pressed":event.pressed,"key":event.keycode if event is InputEventKey else event.button_index}))
func _process(dt: float) -> bool:
	if app==null or app.desktop_view==null:return false
	elapsed+=dt;timer+=dt
	if timer>.2:
		timer=0;var win=app.companion_window;var a=app.model.state.camp.activity
		var snapshot={"elapsed":elapsed,"activity":a,"result":app.model.state.camp.get("activity_result",{}),"size":str(win.content_scale_size),"visible":win.visible,"modal":app.modal_open,"inputs":inputs}
		var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(snapshot,"\t"));f.close()
	if elapsed>600 or FileAccess.file_exists(OS.get_cmdline_user_args()[0]+".finish"):app.audio.stop_all();quit()
	return false
