extends SceneTree
var app: Node
var elapsed=0.0
var sample_time=0.0
var samples=[]
var inputs=[]
func _initialize() -> void:call_deferred("start")
func start() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	var args=OS.get_cmdline_user_args()
	if "--fixture" in args:app.model.state=app.model.migrate(JSON.parse_string(FileAccess.get_file_as_string(args[args.find("--fixture")+1])))
	app.store.folder="user://native_probe"
	root.add_child(app)
	app.model.state.settings.reduced_motion=false
	app.model.state.camp.sleep=false
	if not "--fixture" in args:app.model.camp_goals.animate("idle")
	app.switch_mode("pet")
	app.companion_window.position=Vector2i(600,400)
	app.companion_window.window_input.connect(func(event):
		if event is InputEventMouseButton:inputs.append({"t":elapsed,"button":event.button_index,"pressed":event.pressed,"position":[event.position.x,event.position.y]}))
func _process(dt: float) -> bool:
	if app==null or app.desktop_view==null:return false
	elapsed+=dt;sample_time+=dt
	if sample_time>=.5:
		sample_time=0
		var win=app.companion_window;var s=app.desktop_view.sprite
		samples.append({"t":elapsed,"dt":dt,"clip":str(s.animation),"frame":s.frame,"life":app.model.state.camp.life_elapsed,"menu":app.companion_menu.visible,"dragging":app.desktop_view.dragging,"position":[win.position.x,win.position.y],"size":[win.size.x,win.size.y],"visible":win.visible,"root_mode":root.mode})
		var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify({"samples":samples,"inputs":inputs},"\t"));f.close()
	if elapsed>=180 or FileAccess.file_exists(OS.get_cmdline_user_args()[0]+".finish"):app.audio.stop_all();quit()
	return false
