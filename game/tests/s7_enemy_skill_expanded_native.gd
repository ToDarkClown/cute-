extends SceneTree
## Native verification through the real board and Start Guarding. Start at the
## selected authored wave with normal recruits; never fabricate a pending event.
const AppScene=preload("res://scenes/garden_guard/app.tscn")
var app
var report: String
var results: Array=[]
var failures: Array=[]
var checks:=0
func _initialize() -> void:call_deferred("run")
func ck(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures.append(label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	report=args[0]
	Engine.max_fps=60
	app=AppScene.instantiate();root.add_child(app)
	for i in 12:await process_frame
	app.set_process(false);app.preview=true
	for row in [["G002",1,"shell_thrower",false],["G021",1,"chestnut_slinger",false],["G023",0,"brass_beetle",true],["G053",1,"frost_moth",true]]:
		await sample(row[0],row[1],row[2],row[3])
	var file:=FileAccess.open(report,FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"samples":results},"\t"));file.close()
	app.queue_free();quit(0 if failures.is_empty() else 1)

func sample(id: String,wave: int,family: String,relax: bool) -> void:
	var m=app.model
	m.state.settings.tutorial=false;m.state.settings.reduced_motion=relax
	m.state.profile.cleared.assign(m.campaign.predecessors(id));m.install_campaign_recruits(m.state.profile)
	app.new_mission(false,id);app.close_modal();app.clear_notice();app.dismiss_resource_floats()
	app.paused=true
	var b: Dictionary=m.state.battle
	b.wave=wave;b.grown_waves=range(wave)
	var pick: Array=m.wave_queue().filter(func(row):return row.enemy==family)
	ck(not pick.is_empty(),"real queue actor "+id)
	if pick.is_empty():return
	var lane: int=pick[0].lane
	var rank: Array=[]
	for i in m.map_data().pads.size():
		var pad: Vector2=m.pad_position(i)
		var near:=INF;var along:=0
		for t in range(10,int(m.path_length(lane)),6):
			var sep: float=pad.distance_to(m.enemy_position({"lane":lane,"distance":t}))
			if sep<near:near=sep;along=t
		if near<149.0:
			var desirability: float=absf(along-340.0) + absf(near-77.0)*3.
			rank.append({"id":i,"score":desirability})
	rank.sort_custom(func(a,z):return a.score<z.score)
	if m.mature(0):m.farm(0)
	if rank.size()<2:
		ck(false,"actual nearby pads "+id)
		return
	ck(m.place("healer",rank[0].id),"normal healer "+id)
	ck(m.place("bigmouth",rank[1].id),"normal blocker "+id)
	app.refresh_active_views();app.main_view.sync_actors()
	var seen: Array=[]
	var listen:=func(e: Dictionary):
		if e.get("actor")==family and e.has("source_id"):seen.append(e.duplicate(true))
	app.main_view.battle_presented.connect(listen)
	app.focused=true;app.main_view.start.pressed.emit()
	ck(b.phase=="battle" and not app.paused,"normal main button "+id)
	for i in 5:
		if app.speed==(3.0 if relax else 1.5):break
		app.main_view.speed_button.pressed.emit()
	ck(app.speed==(3.0 if relax else 1.5),"normal speed button "+id)
	app.set_process(true)
	var snapshots: Dictionary={}
	var event_counts: Dictionary={}
	var until:=Time.get_ticks_msec()+24000
	while Time.get_ticks_msec()<until and b.phase=="battle" and not snapshots.has("cast"):
		await RenderingServer.frame_post_draw
		if seen.is_empty():continue
		var batch:=seen.duplicate();seen.clear()
		for event in batch:
			var phase: String=event.get("cue_phase",event.get("phase",""))
			if phase.is_empty():phase={"s5_support_warning":"warn","s5_support_cast":"cast","s5_support_interrupt":"cancel"}.get(event.kind,"")
			if phase.is_empty():continue
			event_counts[phase]=event_counts.get(phase,0)+1
			if phase not in ["warn","cast"] or snapshots.has(phase):continue
			if phase=="cast" and event.get("target_ids",[]).is_empty():continue
			var sid: int=event.source_id
			var node: Node2D=app.main_view.nodes.get(sid)
			var layer=app.main_view.cast_origins
			if not is_instance_valid(node) or not layer.cues.has(sid):continue
			var actual: Dictionary=layer.cues[sid]
			if actual.phase!=phase:continue
			ck(actual.ids==event.target_ids,"visual uses true "+phase+" roster "+id)
			var all_clear:=true
			for rect in layer.landed:
				for avoid in layer.protected:
					if rect.intersects(avoid):all_clear=false
				for badge in app.main_view.crowd_badge.boxes:
					if rect.intersects(badge.rect):all_clear=false
			ck(all_clear,"health and crowd readout clear "+id+"/"+phase)
			var name: String=id+"_"+family+"_"+phase+".png"
			ck(root.get_texture().get_image().save_png(report.get_base_dir().path_join(name))==OK,"screenshot "+phase)
			snapshots[phase]={"ids":event.target_ids,"tick":event.get("tick",b.tick),"at":[node.position.x,node.position.y],"label":actual.label}
	ck(snapshots.has("warn") and snapshots.has("cast"),"natural cast and readable source "+id+" / "+family)
	results.append({"stage":id,"wave":wave+1,"speed":app.speed,"reduced":relax,"family":family,"phases":event_counts,"samples":snapshots})
	app.set_process(false);app.main_view.battle_presented.disconnect(listen)
