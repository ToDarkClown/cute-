extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app)
	await process_frame;await process_frame
	app.set_process(false);app.main_view.set_process(false);app.desktop_view.set_process(false)
	app.model.farm(0);app.model.place("bigmouth",0);app.main_view.selected="bigmouth";app.main_view.selected_pad=0
	var samples={};var began=Time.get_ticks_usec()
	for i in range(100):
		for lane in range(2):
			for distance in range(0,int(app.model.path_length(lane)),10):app.model.enemy_position({"lane":lane,"distance":distance})
	samples.range_queries_ms=(Time.get_ticks_usec()-began)/1000.0
	began=Time.get_ticks_usec()
	var store=load("res://scripts/garden_guard/save_store.gd").new();store.folder="user://performance_probe"
	for i in range(5):store.save(app.model.state)
	samples.five_saves_ms=(Time.get_ticks_usec()-began)/1000.0
	var frame_times=[]
	for i in range(90):
		began=Time.get_ticks_usec();app.main_view.queue_redraw();await process_frame;frame_times.append((Time.get_ticks_usec()-began)/1000.0)
	frame_times.sort();samples.frame_median_ms=frame_times[45];samples.frame_p95_ms=frame_times[85];samples.renderer=RenderingServer.get_current_rendering_method();samples.engine=Engine.get_version_info().string;samples.adapter=RenderingServer.get_video_adapter_name();samples.size=str(root.size)
	var args=OS.get_cmdline_user_args();var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify({"failures":[],"samples":samples},"\t"));f.close();print(JSON.stringify(samples));app.audio.stop_all();quit()
