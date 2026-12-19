extends SceneTree
## Native verification through the real board and Start Guarding. Start at the
## selected authored wave with normal recruits; never fabricate a pending event.
const AppScene=preload("res://scenes/garden_guard/app.tscn")
var app
var report: String
var results: Array=[]
var failures: Array=[]
var checks:=0
var mixed_seen:=false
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
	if "--half-ui" in args:DisplayServer.window_set_size(Vector2i(960,540))
	for row in [["G002",1,"shell_thrower",false],["G021",1,"chestnut_slinger",false],["G023",0,"brass_beetle",true],["G053",1,"frost_moth",true]]:
		if not "--boss-only" in args:await sample(row[0],row[1],row[2],row[3])
	await boss_sample()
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
		var overlay=app.main_view.cast_origins
		if not mixed_seen and overlay.badge_rows.size()>=2:
			var types: Dictionary={}
			for chip in overlay.badge_rows:
				types[overlay.roles[chip.id].actor]=true
			var plain:=0
			for enemy in b.enemies:
				if enemy.hp>0 and not enemy.has("boss") and not enemy.has("throw_damage") and not overlay.ROLES.has(enemy.actor):
					plain+=1;ck(not overlay.roles.has(enemy.id),"ordinary enemy stays unlabelled "+str(enemy.id))
			if types.size()>=2 and plain>0:
				mixed_seen=true
				ck(root.get_texture().get_image().save_png(report.get_base_dir().path_join(id+"_mixed.png"))==OK,"two types plus ordinary no badge")
				results.append({"mixed_stage":id,"roles":types.keys(),"unlabelled":plain,"tick":b.tick})
		if not snapshots.has("idle"):
			for badge in app.main_view.cast_origins.badge_rows:
				var record: Dictionary=app.main_view.cast_origins.roles.get(badge.id,{})
				if record.get("actor")!=family or badge.active or badge.rect.size.x<21 or badge.head.x<70:continue
				ck(absf(badge.rect.get_center().x-badge.head.x)<9,"role seal belongs to visible caster "+id)
				snapshots.idle={"tick":b.tick,"label":badge.label}
				ck(root.get_texture().get_image().save_png(report.get_base_dir().path_join(id+"_idle.png"))==OK,"native idle "+id)
				break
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
			var badge_data: Dictionary={}
			for live in layer.badge_rows:
				if live.id==sid:badge_data=live;break
			if not badge_data.is_empty():
				ck(absf(badge_data.rect.get_center().x-badge_data.head.x)<9 or badge_data.head.x<65,"badge tied to actual moving head "+id)
			var name: String=id+"_"+family+"_"+phase+".png"
			ck(root.get_texture().get_image().save_png(report.get_base_dir().path_join(name))==OK,"screenshot "+phase)
			if phase=="warn" and id in ["G002","G023"] and "--compare-badges" in OS.get_cmdline_user_args():
				await replay_previous_labels(layer,id)
			snapshots[phase]={"ids":event.target_ids,"tick":event.get("tick",b.tick),"at":[node.position.x,node.position.y],"label":actual.label,"drawn_label":badge_data.get("label",""),"badge_rect":str(badge_data.get("rect",Rect2()))}
	ck(snapshots.has("warn") and snapshots.has("cast"),"natural cast and readable source "+id+" / "+family)
	results.append({"stage":id,"wave":wave+1,"speed":app.speed,"reduced":relax,"family":family,"phases":event_counts,"samples":snapshots})
	app.set_process(false);app.main_view.battle_presented.disconnect(listen)


func boss_sample() -> void:
	var m=app.model
	var id:="G100"
	m.state.settings.tutorial=false
	m.state.profile.cleared.assign(m.campaign.predecessors(id));m.install_campaign_recruits(m.state.profile)
	app.new_mission(false,id);app.close_modal();app.clear_notice();app.dismiss_resource_floats()
	var b: Dictionary=m.state.battle
	var boss_wave:=-1
	for wi in m.level().waves.size():
		if m.level().waves[wi].spawns.any(func(sp):return sp.get("boss",false)):boss_wave=wi;break
	ck(boss_wave>=0,"G100 has an actual boss wave")
	if boss_wave<0:return
	b.wave=boss_wave;b.grown_waves=range(boss_wave)
	if m.mature(0):m.farm(0)
	ck(m.place("bigmouth",0),"G100 normal recruitment before start")
	app.refresh_active_views();app.main_view.sync_actors()
	app.focused=true;app.paused=true;app.main_view.start.pressed.emit()
	ck(b.phase=="battle" and not app.paused,"G100 started through green button: "+str(b.phase)+", "+str(m.last_error))
	app.speed=3;app.set_process(true)
	var seen:=false;var arrived:=false
	var until:=Time.get_ticks_msec()+11000
	while Time.get_ticks_msec()<until and b.phase=="battle":
		await RenderingServer.frame_post_draw
		var view=app.main_view
		var timer: Dictionary=view.boss_entry_countdown(b,view.boss_arrivals)
		if not seen and not timer.is_empty():
			ck(is_instance_valid(view.mechanism_cues) and view.mechanism_cues.visible and timer.seconds>=1 and timer.seconds<=5,"G100 actual boss ETA from next spawn")
			ck(root.get_texture().get_image().save_png(report.get_base_dir().path_join("G100_boss_ETA.png"))==OK,"actual native boss warning")
			seen=true
		if b.enemies.any(func(e):return e.has("boss")):
			ck(timer.is_empty(),"no stale warning alongside boss bar");arrived=true;break
	results.append({"boss_wave":boss_wave,"phase":b.phase,"elapsed_tick":b.tick,"cursor":b.spawn_cursor,"arrivals":app.main_view.boss_arrivals.duplicate(true),"seen":seen,"arrived":arrived})
	ck(seen and arrived,"G100 verified both sides of spawn")
	app.set_process(false)

# Opt-in A/B: replay only the previous label renderer with the same live cue,
# actor transforms, viewport and combat tick. Does not modify battle or project.
func replay_previous_labels(layer: Node2D,id: String) -> void:
	var workspace := ProjectSettings.globalize_path("res://project.godot").get_base_dir().get_base_dir()
	var src := workspace.path_join("tmp/checks/enemy-badges-20261219/comparison/before_origins.txt")
	if not FileAccess.file_exists(src):return
	var prior:=GDScript.new()
	prior.source_code=FileAccess.get_file_as_string(src)
	if prior.reload()!=OK:ck(false,"load prior renderer");return
	var processing: bool=app.is_processing()
	app.set_process(false)
	var old=prior.new()
	old.font=layer.font;old.actor_nodes=layer.actor_nodes;old.crowd_badge=layer.crowd_badge
	old.protected=layer.protected;old.cues=layer.cues.duplicate(true);old.reduced=layer.reduced
	old.z_index=layer.z_index
	layer.get_parent().add_child(old)
	layer.hide();old.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(report.get_base_dir().path_join(id+"_same_tick_before.png"))==OK,"same-tick older renderer")
	old.hide();old.queue_free();layer.show();layer.queue_redraw()
	await RenderingServer.frame_post_draw
	app.set_process(processing)
