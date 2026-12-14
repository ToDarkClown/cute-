extends "res://tests/s7_boss_plate_capture.gd"
## Real application release frames only, not a campaign clear. Stage at a
## legal pad; fast-forward waiting ticks with a healthy defender, excluding
## other enemies between windows. Both impacts run in live player time.
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	evidence_dir=args[0].get_base_dir()
	movie=DisplayServer.get_name()!="headless"
	app=AppScene.instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	app.store.folder="user://regional_contact_%s" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(15)
	check(app.boss_key.runner.is_empty() and app.typing_input.worker==null and not app.store.blocked,"isolated; bridges off")
	setup_profile_c()
	app.model.state.profile.cleared=app.model.campaign.ids().slice(0,299)
	await set_window_extent(Vector2i(1280,720))
	await set_accessibility(false,false)
	var short_only: bool="--short" in args
	for id in REGION_LEVELS+["G156","G266"]:
		if short_only and id in ["G050","G100"]: continue
		await release_pair(id,1,false)
	if not short_only:
		await set_window_extent(Vector2i(960,540))
		await set_accessibility(true,true)
		for id in ["G150","G156","G200","G250","G266","G300"]:
			await release_pair(id,3,true)
	check(app.boss_key.runner.is_empty() and app.typing_input.worker==null,"bridges remain off")
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"screenshots":screenshots,"ledger":ledger},"  "))
	file.close()
	app.audio.stop_all()
	print("REGIONAL CONTACT ",assertions," checks; ",failures)
	quit(int(not failures.is_empty()))

func legal_site(m: RefCounted,b: Dictionary,lane: int) -> Vector2i:
	var site:=Vector2i(-1,0)
	var best:=INF
	var r: float=m.stats("bigmouth").radius-3.0
	for pad_i in b.route.pads.size():
		var pad: Vector2=m.pad_position(pad_i)
		for d in range(65,int(m.path_length(lane))-75,4):
			var p: Vector2=m.enemy_position({"distance":d,"lane":lane})
			if p.distance_to(pad)>r: continue
			var ahead: Vector2=m.enemy_position({"distance":d+4,"lane":lane})
			var forward:=p.direction_to(ahead)
			var cost:=absf((pad-p).dot(forward)-63.0)+absf(p.y-pad.y-49.0)*.3+absf(p.x-440)*.07+maxf(0,206-p.y)
			if cost<best:
				site=Vector2i(pad_i,d)
				best=cost
	return site

func release_pair(id: String,index: int,quiet: bool) -> void:
	var key:=id+("_30_quiet" if quiet else "_15")
	var b:=await enter_official(id,key)
	var m: RefCounted=app.model
	var appearance:=MechanismUI.boss_appearance(m.level())
	var site:=legal_site(m,b,appearance.lane)
	check(b.level==id and site.x>=0,key+" authored legal site")
	if b.level!=id or site.x<0: return
	b.wave=appearance.wave-1
	b.food=80
	check(m.place("bigmouth",site.x),key+" legal blocker")
	app.start_or_resume()
	app.paused=true
	var queue: Array=m.wave_queue()
	b.spawn_cursor=queue.size()
	m.combat.spawn(queue.filter(func(row):return row.get("boss",false))[0])
	var e: Dictionary=b.enemies[0]
	var g: Dictionary=b.guardians[0]
	e.distance=float(site.y)
	m.state.settings.main_speed_index=index
	check(app.speed==(3.0 if quiet else 1.5),key+" player clock")
	for pair_i in 2:
		if pair_i==1: e.hp=maxi(1,floori(e.max_hp*.31))
		while b.phase=="battle" and (e.boss.warning_until<0 or e.boss.warning_until-b.tick>12) and b.tick<375:
			b.enemies=[e]
			g.hp=m.stats(g.actor).hp
			m.tick()
		var target: int=e.boss.warning_until
		check(target>b.tick and e.target==g.id and Plate.state(b,e)=="被拦截" and "破阵" not in Plate.telegraph(b,e),key+" actual warning and pre-release hold "+str(pair_i))
		if target<=b.tick or b.phase!="battle": return
		var expected:=pair_i==1 and id!="G050"
		var tag:=key+("_break" if expected else "_hold"+str(pair_i+1))
		g.hp=m.stats(g.actor).hp
		app.clear_notice()
		app.dismiss_resource_floats()
		app.accumulator=0
		app.paused=false
		sync_view_now()
		var start:=Time.get_ticks_usec()
		var done:=false
		while b.phase=="battle" and b.tick<=target+15 and Time.get_ticks_usec()-start<3000000:
			if movie: await RenderingServer.frame_post_draw
			else:
				await process_frame
				app.main_view.sync_actors()
			if b.tick<target+(5 if quiet else 3): continue
			var view=app.main_view.nodes.get(e.id)
			if not is_instance_valid(view): continue
			var visible:=false
			if id=="G250":
				visible = view.impact_left>0 and view.impact_breach==expected and view.impact_ice==expected
			else:
				visible = view.pulse("boss_cast" if id=="G050" else ("boss_breakthrough" if expected else "boss_intercepted"))>0
			var status:=Plate.state(b,e)
			check(visible and view.reduced_motion==quiet,tag+" live cue")
			check(status==("破阵" if expected else "被拦截") and e.target==(-1 if expected else g.id),tag+" status matches contact")
			check((e.distance>site.y)==expected,tag+" movement")
			ledger.append({"id":tag,"status":status,"tick":b.tick,"release":target,"target":e.target,"at":e.distance,"visible":visible,"hp":g.hp})
			if movie:
				var image:=root.get_texture().get_image()
				check(image!=null and not image.is_empty() and image.save_png(evidence_dir.path_join(tag+".png"))==OK,tag+" viewport")
				screenshots.append(tag+".png")
			done=true
			break
		app.paused=true
		check(done,tag+" reached live contact")
		if not done: return
