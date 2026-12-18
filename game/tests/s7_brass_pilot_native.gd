extends SceneTree
## G022 wave 2 is taken from the actual campaign queue; advances through the normal App scene.
const AppScene=preload("res://scenes/garden_guard/app.tscn")
const Growth=preload("res://scripts/garden_guard/s7_growth_profiles.gd")
var failures: Array=[]
var checks:=0
var captures: Array=[]
var events_seen: Array=[]
var app
var report: String
func ck(ok: bool,what: String) -> void:
	checks+=1
	if not ok:failures.append(what)

func _initialize() -> void:call_deferred("run")

func shot(label: String) -> void:
	if DisplayServer.get_name()=="headless":return
	for i in 2:await RenderingServer.frame_post_draw
	var path:=report.get_base_dir().path_join(label+".png")
	ck(root.get_texture().get_image().save_png(path)==OK,"capture "+label)
	captures.append(path)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	report=args[0]
	Engine.max_fps=60
	app=AppScene.instantiate();root.add_child(app)
	for i in 12:await process_frame
	app.preview=true
	Growth.install(app.model,"C",299)
	app.model.state.profile.cleared=app.model.campaign.ids().duplicate()
	app.paused=true;app.close_modal();app.new_mission(false,"G022");app.close_modal();app.clear_notice()
	app.dismiss_resource_floats()
	var m=app.model;var b: Dictionary=m.state.battle
	b.wave=1
	var plan: Array=m.wave_queue().filter(func(row):return row.enemy=="brass_beetle")
	ck(plan.size()>0,"actual G022 W2 has beetle")
	if plan.is_empty():finish();return
	var lane: int=plan[0].lane
	# Choose two ordinary unlocked defenders on real pads close to this lane. Neither blocks it.
	var pads: Array=[]
	for i in range(m.map_data().pads.size()):
		var dist:=INF;var along:=0
		for t in range(10,int(m.path_length(lane)),8):
			var sep: float=m.pad_position(i).distance_to(m.enemy_position({"lane":lane,"distance":t}))
			if sep<dist:dist=sep;along=t
		if dist < 150:pads.append({"pad":i,"along":along,"dist":dist})
	pads.sort_custom(func(a,c):return absf(a.along-350.0)<absf(c.along-350.0))
	if pads.size()<2:failures.append("not enough legal pads");finish();return
	ck(m.place("healer",pads[0].pad),"place healer");ck(m.place("bigmouth",pads[1].pad),"place blocker")
	app.main_view.sync_actors();ck(m.start_wave(),"start actual second wave")
	var got_warning:=false;var got_hit:=false;var presented:=false
	for i in 2500:
		if b.phase!="battle":break
		m.tick()
		app.main_view.sync_actors()
		var outgoing: Array=m.events.duplicate(true)
		app.dispatch_battle_events(b.wave,b.tick)
		for ev in outgoing:
			if ev.kind not in ["s5_support_warning","s5_support_cast"]:continue
			var beetles: Array=b.enemies.filter(func(e):return e.actor=="brass_beetle" and e.id==ev.from)
			if beetles.is_empty():continue
			events_seen.append({"kind":ev.kind,"tick":b.tick,"event":ev.duplicate(true)})
			if ev.kind=="s5_support_warning" and not got_warning:
				got_warning=true
				await shot("g022_w2_windup")
			if ev.kind=="s5_support_cast" and not ev.targets.is_empty() and not got_hit:
				got_hit=true
				var actual: Array=[]
				for g in b.guardians:
					if g.get("attack_slow_until",-1)>b.tick:
						actual.append({"id":g.id,"until":g.attack_slow_until,"interval":m.effective_interval(g)})
				ck(not actual.is_empty(),"real guard interval status at impact")
				events_seen.append({"slowed":actual})
				if app.main_view.get("cast_origins")!=null:
					var layer=app.main_view.get("cast_origins")
					layer.advance(.08,false)
					presented=layer.cues.has(int(ev.from))
				await shot("g022_w2_hit")
		if got_hit:break
	ck(got_warning and got_hit,"genuine G022 second wave winds up and lands")
	if OS.get_environment("EXPECT_PILOT")=="1":ck(presented,"new cue visible on real hit")
	finish()

func finish() -> void:
	var f:=FileAccess.open(report,FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"captures":captures,"events":events_seen},"\t"));f.close()
	app.queue_free();quit(0 if failures.is_empty() else 1)
