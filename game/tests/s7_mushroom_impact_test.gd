extends SceneTree
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const SceneTheme := preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Fx := preload("res://scripts/garden_guard/s5_battle_fx.gd")
const Model := preload("res://scripts/garden_guard/s5_model.gd")
var app:Node
var assertions:=0
var failures:Array=[]
var evidence:Dictionary={}
var path: String
func _initialize() -> void: run.call_deferred()
func ck(ok:bool,msg:String) -> void:
	assertions+=1
	if not ok:
		failures.append(msg)
		push_error(msg)
func frames(n:int) -> void:
	for _i in n: await process_frame

func enter(id: String) -> bool:
	app.close_modal()
	var level_plaque: Button = app.main_view.find_child("LevelPlaque",true,false)
	level_plaque.pressed.emit()
	await frames(3)
	if not preload("res://tests/s7_range_picker_driver.gd").select_for(app,id):
		return false
	await frames(3)
	var card := app.modal.find_child("CampaignLevel_"+id,true,false) as Button
	if card == null or card.disabled:
		return false
	card.pressed.emit()
	await frames(3)
	for i in 3:
		if app.model.state.battle.level == id:
			break
		var yes := app.modal.find_child("RestartConfirm",true,false) as Button
		if yes == null:
			for raw in app.modal_actions.find_children("*","Button",true,false):
				if raw.text in ["进入布阵","确认","继续出征"]:
					yes = raw
		if yes == null:
			break
		yes.pressed.emit()
		await frames(3)
	app.close_modal()
	await frames(4)
	return app.model.state.battle.level == id



func footprints(fx) -> Array:
	return fx.bursts.filter(func(e):return e.style=="spore_footprint")

func contracts() -> void:
	var fx=Fx.new()
	var p:=Vector2(240,175)
	for red in [false,true]:
		fx.reduced_motion=red
		fx.launch_spore(Vector2.ZERO,p,.3,59.,14,11)
		fx.confirm_spore(14,11); fx.confirm_spore(14,11)
		fx.advance(.299)
		ck(footprints(fx).is_empty(),"no early ring")
		fx.advance(.031)
		var f:=footprints(fx)
		ck(f.size()==1 and f[0].point==p and f[0].radius==59. and absf(f[0].time-.03)<.0001,"one true center/radius with fractional arrival")
		fx.advance(.53);ck(footprints(fx).is_empty(),"fades")
		fx.launch_spore(Vector2.ZERO,p,.2,59.,14,12)
		fx.confirm_spore(14,11);fx.confirm_spore(17,12)
		fx.launch("leaf",Vector2.ZERO,p,.2)
		fx.advance(.21);ck(footprints(fx).is_empty(),"miss and unrelated projectile make no ring")
		for i in 9:
			fx.launch_spore(Vector2.ZERO,p+Vector2(i,0),.2,59.,i,19)
			fx.confirm_spore(i,19)
		for _i in 5:fx.advance(3./60.)
		ck(footprints(fx).size()==4 and fx.shots.is_empty(),"3x same-frame crowd bounded")
		fx.advance(.6)
	for j in 3:
		ck(Fx.spore_wave_phase(Fx.SPORE_PULSE_DELAYS[j]-.001,j)<0.0,"wave not emitted early")
		ck(is_equal_approx(Fx.spore_wave_radius(1.0),1.0),"wave terminal edge at authoritative radius")
		ck(Fx.spore_wave_alpha(.90)<Fx.spore_wave_alpha(.25)*.12,"rim dims before expiry")
	ck(Fx.spore_wave_phase(.216,2)>0.0 and Fx.spore_wave_phase(.216,0)<1.0,"all three wavefronts visible in the same genuine landing")
	ck(Fx.spore_ink()==Fx.spore_ink(),"feather is shared; no texture per pulse")
	fx.cast("spore_footprint",p,59.)
	for j in Fx.MAX_BURSTS-1:fx.cast("warn",p,10.,[],.7,true,j)
	fx.cast("dust",p,10.)
	ck(footprints(fx).is_empty() and fx.bursts.size()==Fx.MAX_BURSTS,"global overflow evicts landed footprint without displacing warnings")
	fx.free()

func normalized(xs:Array) -> Array:
	var out=xs.duplicate(true)
	for e in out:
		e.erase("splash_tick");e.erase("splash_landed");e.erase("splash_radius")
	return out

func still(label:String,p:Vector2) -> void:
	var image:=root.get_texture().get_image()
	var f=app.main_view.battle_fx
	var box:Rect2=f.get_global_transform_with_canvas()*Rect2(p-Vector2(101,111),Vector2(277,200))
	var scale:=Vector2(image.get_size())/Vector2(app.main_view.get_viewport_rect().size)
	var area:=Rect2i(Rect2(box.position*scale,box.size*scale)).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	ck(image.get_region(area).save_png(path.path_join(label+"-detail.png"))==OK,"native crop "+label)
	if label=="02-land":ck(image.save_png(path.path_join("board.png"))==OK,"full rendered board")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name()=="headless":quit(1);return
	path=args[0].get_base_dir()
	contracts()
	app=AppScene.instantiate();root.add_child(app)
	var deadline:=Time.get_ticks_msec()+15000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<deadline:await process_frame
	if app.main_view==null:ck(false,"main view");finish();return
	var m=app.model
	app.close_modal()
	for id in m.campaign.predecessors("G083"):
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	if not await enter("G083"):ck(false,"natural G083 selection");finish();return
	var b:Dictionary=m.state.battle
	var view=app.main_view
	for j in b.plots.size():
		if m.mature(j):m.farm(j)
	var pads:Array=[]
	for j in m.map_data().pads.size():pads.append(j)
	pads.sort_custom(func(a,c):return m.pad_position(a).distance_to(Vector2(280,260))<m.pad_position(c).distance_to(Vector2(280,260)))
	var chosen:=-1
	for j in pads:
		if m.place("mushroom",j):chosen=j;break
	ck(chosen>=0,"real purchase available")
	if chosen<0:finish();return
	view.refresh();app.close_modal()
	view.start.pressed.emit()
	ck(b.phase=="battle","start through HUD")
	if b.phase!="battle":finish();return
	# Compare copy-on-write models while no frame is yielded. The real app and
	# render clock below are untouched; never drive its FX or freeze its actors.
	var after=Model.new();after.state=m.state.duplicate(true)
	var baseline=Model.new();baseline.state=after.state.duplicate(true)
	var paired:=false
	var baseline_path:=""
	for arg in args:
		if arg.begins_with("--previous="):baseline_path=arg.trim_prefix("--previous=")
	if baseline_path.is_empty() and args.size()>2 and args[1]=="--test-user":baseline_path=args[2]
	if not baseline_path.is_empty():
		var previous=GDScript.new()
		previous.source_code=FileAccess.get_file_as_string(baseline_path)
		if previous.reload()==OK:baseline.combat=previous.new(baseline);paired=true
		ck(paired,"pre-change source loaded")
	var casts:=0;var hits:=0;var multi:=0;var matched:=0
	for t in 1600:
		if after.state.battle.phase!="battle":break
		after.events.clear();baseline.events.clear()
		after.tick();baseline.tick()
		if after.state.battle!=baseline.state.battle or normalized(after.events)!=normalized(baseline.events):
			ck(false,"A/B state or events diverged tick "+str(t));break
		matched+=1
		for e in after.events:
			if e.kind!="mushroom_attack":continue
			casts+=1
			var landed:int=after.events.filter(func(h):return h.get("splash_tick",-1)==e.splash_tick and h.get("from",-1)==e.from and h.get("splash_landed",false)).size()
			hits+=landed
			if landed>1:multi+=1
	ck(matched>20 and casts>0 and hits>0,"A/B mixed natural contacts")
	evidence["wave"]={"level":"G083","matched_ticks":matched,"before_source_loaded":paired,"casts":casts,"positive_hits":hits,"multihit_casts":multi,"final_phase":after.state.battle.phase}
	var fx=view.battle_fx
	ck(fx.spore_floor.get_index()<view.actor_layer.get_index() and fx.spore_floor.get_parent()==view.actor_layer.get_parent(),"ground rim below live actors and health bars")
	var stage:=0;var shot:Dictionary={};var center:=Vector2.ZERO
	var frame_age:Dictionary={}
	var live_hits:Dictionary={}
	view.battle_presented.connect(func(e):
		if e.kind=="hit" and e.get("splash_landed",false):
			var key:="%d/%d"%[e.from,e.splash_tick]
			live_hits[key]=int(live_hits.get(key,0))+1)
	var until:=Time.get_ticks_msec()+22000
	while stage<6 and b.phase=="battle" and Time.get_ticks_msec()<until:
		await RenderingServer.frame_post_draw
		var rings:=footprints(fx)
		if stage==0:
			for item in fx.shots:
				if item.get("splash_landed",false) and item.time>=item.seconds*.30:
					shot=item;center=shot.to
					ck(rings.is_empty() and is_equal_approx(shot.splash_radius,m.stats("mushroom").splash_radius),"airborne with no premature ring and real radius")
					still("01-air",center);stage=1;break
		elif stage in [1,2,3,4]:
			for ring in rings:
				if ring.point!=center or ring.source!=shot.splash_source:continue
				if stage==1 and ring.time>=.065:
					ck(rings.size()==1,"real-time landing one footprint")
					still("02-land",center)
					frame_age["02-first"]=ring.time
					var nearest:=INF
					for en in b.enemies:
						if en.hp>0 and view.nodes.has(en.id):
							nearest=minf(nearest,view.nodes[en.id].position.distance_to(center))
					ck(nearest<shot.splash_radius,"on-screen target inside true footprint")
					var key:="%d/%d"%[shot.splash_source,shot.splash_tick]
					evidence["impact"]={"center":[center.x,center.y],"radius":shot.splash_radius,"travel":shot.seconds,"contacts":live_hits.get(key,0),"tick":shot.splash_tick,"pad":chosen,"nearest_rendered_enemy":nearest}
					stage=2
				elif stage==2 and ring.time>=.128:
					still("03-double",center);stage=3
					frame_age["03-double"]=ring.time
				elif stage==3 and ring.time>=.206:
					still("04-triple",center);stage=4
					frame_age["04-triple"]=ring.time
					var visible:=0
					for j in 3:
						var p:=Fx.spore_wave_phase(ring.time,j)
						if p>0.0 and p<1.0 and Fx.spore_wave_alpha(p)>.025:visible+=1
					ck(visible==3,"three distinct real-time wavefronts, still one burst")
				elif stage==4 and ring.time>=.285:
					still("05-rim",center);stage=5
					frame_age["05-rim"]=ring.time
					m.state.settings.reduced_motion=true;app.speed=3.
				break
		else:
			for ring in rings:
				if fx.reduced_motion and ring.source==shot.splash_source and ring.point!=center and ring.time<.44:
					still("06-reduced",ring.point);stage=6;break
	ck(stage==6,"live renderer captured first/second/third wavefront and 3x reduced impact")
	evidence["frame_age"]=frame_age

	# No impact is injected into the photo evidence. Exercise the real canvas
	# cache separately after all gameplay frames have been captured.
	if stage==6:
		app.set_process(false);view.set_process(false)
		fx.shots.clear();fx.bursts.clear()
		fx.cast("spore_footprint",center,84.0)
		await RenderingServer.frame_post_draw
		var floor_draw:Dictionary={"n":0}
		fx.spore_floor.draw.connect(func():floor_draw.n+=1)
		for j in Fx.MAX_BURSTS-1:
			fx.cast("move_up",center,12.,[],.7,true,j)
		await RenderingServer.frame_post_draw
		ck(floor_draw.n==0,"non-spore busy effects do not invalidate the ground cache")
		fx.cast("dust",center,10.)
		await RenderingServer.frame_post_draw
		ck(floor_draw.n==1 and footprints(fx).is_empty(),"evicted spore rim invalidates and clears actual native ground canvas")
		evidence["ground_cache_draws_after_eviction"]=floor_draw.n
	finish()

func finish() -> void:
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":assertions,"failures":failures,"evidence":evidence},"  "));f.close()
	print("MUSHROOM IMPACT ",assertions," ",failures," ",evidence)
	quit(0 if failures.is_empty() else 1)
