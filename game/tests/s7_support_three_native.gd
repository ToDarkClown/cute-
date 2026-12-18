extends SceneTree
## Isolated three-pilot view regression; legal campaign queues, real actors, normal App scene.
const Scene=preload("res://scenes/garden_guard/app.tscn")
var app
var report: String
var rows: Array=[]
var failures: Array=[]
var checks:=0
func _initialize() -> void:call_deferred("run")
func ck(ok: bool,what: String) -> void:
	checks+=1
	if not ok:failures.append(what)
func snap(label: String) -> void:
	if DisplayServer.get_name()=="headless":return
	for i in 2:await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(report.get_base_dir().path_join(label+".png"))==OK,"screen "+label)

func sample(id: String,actor: String,wave: int,reduced: bool) -> void:
	var m=app.model
	m.state.settings.tutorial=false;m.state.settings.reduced_motion=reduced
	m.state.profile.cleared.assign(m.campaign.predecessors(id));m.install_campaign_recruits(m.state.profile)
	app.new_mission(false,id);app.close_modal();app.clear_notice();app.dismiss_resource_floats()
	app.speed=3.0 if reduced else 1.0
	app.paused=true
	var b: Dictionary=m.state.battle
	b.wave=wave;b.grown_waves=range(wave)
	var lineup: Array
	match id:
		"G008":lineup=[["bigmouth",2],["bigmouth",5],["longneck",4]]
		"G041":lineup=[["bigmouth",0],["bigmouth",1],["bigmouth",6],["healer",9]]
		_:
			var pads: Array=[]
			var queue: Array=m.wave_queue().filter(func(e):return e.enemy==actor)
			if queue.is_empty():ck(false,"queue "+id);return
			var lane: int=queue[0].lane
			for i in range(m.map_data().pads.size()):
				var dd:=INF;var pos:=0
				for t in range(10,int(m.path_length(lane)),8):
					var distance: float=m.pad_position(i).distance_to(m.enemy_position({"lane":lane,"distance":t}))
					if distance<dd:dd=distance;pos=t
				if dd<150:pads.append({"i":i,"d":absf(pos-350.0)})
			pads.sort_custom(func(a,z):return a.d<z.d)
			lineup=[["healer",pads[0].i],["bigmouth",pads[1].i]]
	if id=="G008" and m.mature(0):m.farm(0)
	for pair in lineup:ck(m.place(pair[0],pair[1]),"legal "+id+str(pair))
	if id=="G041" and m.mature(0):m.farm(0)
	app.refresh_active_views()
	app.main_view.sync_actors()
	var events: Array=[]
	var listen:=func(evt: Dictionary):
		if evt.get("actor")==actor and evt.kind in ["s5_support_warning","s5_support_cast"]:events.append(evt.duplicate(true))
	app.main_view.battle_presented.connect(listen)
	app.focused=true;app.main_view.start.pressed.emit()
	ck(b.phase=="battle" and not app.paused,"actual start button "+id)
	var wanted:=3.0 if reduced else 1.0
	for i in 5:
		if is_equal_approx(app.speed,wanted):break
		app.main_view.speed_button.pressed.emit()
	ck(is_equal_approx(app.speed,wanted),"actual speed button "+id)
	app.set_process(true)
	var found_warn:=false;var found_cast:=false
	var row: Dictionary={"stage":id,"reduced":reduced,"speed":app.speed}
	var until:=Time.get_ticks_msec()+35000
	while Time.get_ticks_msec()<until and b.phase=="battle" and not found_cast:
		await RenderingServer.frame_post_draw
		if events.is_empty():continue
		var pulled:=events.duplicate();events.clear()
		for ev in pulled:
			var layer=app.main_view.cast_origins
			var wind: bool=ev.kind=="s5_support_warning" and not found_warn
			var hit: bool=ev.kind=="s5_support_cast" and not ev.target_ids.is_empty() and not found_cast
			if not wind and not hit:continue
			if wind:
				found_warn=true;row["warning_tick"]=ev.tick;row["source"]=ev.source_id;row["locked"]=ev.target_ids
				ck(layer.cues.has(ev.source_id) and layer.cues[ev.source_id].phase=="warn","live warning "+id)
			if hit:
				found_cast=true;row["cast_tick"]=ev.tick;row["actual"]=ev.target_ids
				ck(layer.cues.has(ev.source_id) and layer.cues[ev.source_id].ids==ev.target_ids,"live actual target "+id)
			var node=app.main_view.nodes.get(ev.source_id)
			if not is_instance_valid(node):ck(false,"missing actual source view "+id);continue
			var anchor:=Vector2(ev.position[0],ev.position[1])
			var err: float=node.position.distance_to(anchor)
			ck(err<=47.0,"actual actor is near real combat position "+id+"/"+str(err))
			var key: String="prepare" if wind else "impact"
			row[key+"_view_offset"]=err
			if DisplayServer.get_name()!="headless":
				var at:=report.get_base_dir().path_join(id+"_"+key+".png")
				ck(root.get_texture().get_image().save_png(at)==OK,"screen "+id)
	ck(found_warn and found_cast,"normal authored wave actually shows "+actor)
	app.set_process(false);app.main_view.battle_presented.disconnect(listen)
	rows.append(row)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	report=args[0];Engine.max_fps=60
	app=Scene.instantiate();root.add_child(app)
	for i in 12:await process_frame
	app.set_process(false);app.preview=true
	for sample_case in [["G008","wind_hare",2,false],["G041","clover_medic",1,true],["G022","brass_beetle",1,true]]:
		await sample(sample_case[0],sample_case[1],sample_case[2],sample_case[3])
	var f:=FileAccess.open(report,FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"samples":rows},"\t"));f.close()
	app.queue_free();quit(0 if failures.is_empty() else 1)
