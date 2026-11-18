extends SceneTree
var app: Node
var elapsed=0.0
var timer=0.0
var samples=[]
var inputs=[]
func _initialize() -> void:call_deferred("start")
func start() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);app.store.folder="user://native_polish"
	app.switch_mode("garden");await process_frame;app.companion_window.position=Vector2i(650,380)
	app.companion_window.window_input.connect(func(event):
		if event is InputEventMouseButton or event is InputEventKey:inputs.append({"time":elapsed,"type":event.get_class(),"pressed":event.pressed,"value":event.keycode if event is InputEventKey else event.button_index}))
func _process(dt: float) -> bool:
	if app==null or app.desktop_view==null:return false
	elapsed+=dt;timer+=dt
	if timer>=.05:
		timer=0;var c=app.model.state.camp;var s=app.desktop_view.sprite
		samples.append({"time":elapsed,"clip":c.life_clip,"frame":s.frame if s!=null else -1,"game":c.activity.get("kind",""),"score":c.activity.get("score",0),"modal":app.modal_open,"mode":app.model.state.mode})
		var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify({"samples":samples,"inputs":inputs,"size":str(app.companion_window.content_scale_size),"visible":app.companion_window.visible},"\t"));file.close()
	if elapsed>600 or FileAccess.file_exists(OS.get_cmdline_user_args()[0]+".finish"):app.audio.stop_all();quit()
	return false
