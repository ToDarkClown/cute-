extends "res://tests/s7_sluice_g152_feedback_native.gd"
# Through the actual source game and its picker; no draw-call substitution.
const SIX_BIOMES := ["G152","G190","G101","G138","G292","G148","G222"]
var wet: Vector2

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()=="headless":quit(2);return
	path=args[0].get_base_dir()
	app=AppScene.instantiate();root.add_child(app)
	var end:=Time.get_ticks_msec()+18000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<end:await process_frame
	if app.main_view==null:ck(false,"actual title entry");finish();return
	var m=app.model
	app.close_modal()
	for i in range(1,293):
		var id:="G%03d"%i
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	var rollout:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(m.Sluice.ROLLOUT))
	var official:Dictionary=rollout["official_revisions"]
	ck(official.size()==20,"all twenty official gate entries")
	var rows:={}
	var biomes:={}
	for key in official:
		var id:=str(key)
		if not await enter(id):ck(false,id+" through actual picker");continue
		var b:Dictionary=m.state.battle
		var view=app.main_view
		var river=view.sluice_river
		ck(m.Sluice.automatic(b) and m.Sluice.uses_inset_art(b) and int(b.balance_level.content_revision)==int(official[id]),id+" official route and approved gate atlas")
		ck(is_instance_valid(river),id+" formal river view constructed")
		if not is_instance_valid(river):continue
		var raw:Array=b.route.wetland_cells
		var center:Vector2=m.Sluice._pool_center(b)
		var pa:Array=m.Sluice.ROUTES.point(raw[0])
		var pd:Array=m.Sluice.ROUTES.point(raw[1])
		var side_mesh:Dictionary=river.south
		ck(raw.size()==2 and pa[1]==pd[1] and absf(pa[0]-pd[0])==56 and center==Vector2((pa[0]+pd[0])*.5,pa[1]),id+" exact historic wet cells")
		ck(side_mesh.mesh.get_surface_count()==1 and side_mesh.water_width>39. and side_mesh.water_width/side_mesh.run_width>2.4,id+" wide and narrow water use one mesh surface")
		ck(side_mesh.bank_min>center.y-24. and side_mesh.bank_max<center.y+24.,id+" bank stays inside road")
		ck(river.basin.mesh.get_surface_count()==1 and river.north.mesh.get_surface_count()==1 and river.north.wet_samples==0,id+" no duplicate puddle attached to north; south has still water")
		ck(river.common_exit.is_finite() and river.north_last.distance_to(river.common_exit)>=9. and river.south_last.distance_to(river.common_exit)>=9.,id+" both ends stop before the exact merge")
		var n:=-1
		var s:=-1
		var switching:=-1
		for j in b.balance_level.sluice_waves.size():
			var gate:Dictionary=b.balance_level.sluice_waves[j]
			if n<0 and int(gate.open)==0:n=j
			if s<0 and int(gate.open)==1:s=j
			if gate.has("switch_tick"):switching=j
		ck(n>=0 and s>=0 and switching>=0,id+" both openings and one switch are authored")
		if mini(n,s)<0 or switching<0:continue
		m.state.settings.reduced_motion=true
		b.wave=n
		view.refresh_sluice_river()
		ck(river.open_side==0 and river.clock_s==0.0,id+" north flows, south basin standing, reduced phase frozen")
		b.wave=s
		view.refresh_sluice_river()
		ck(river.open_side==1 and river.clock_s==0.0,id+" south running surface replaces still one")
		var region:=SceneTheme.region_for_level(m.campaign,id)
		if id in SIX_BIOMES:
			biomes[region]=true
			m.state.settings.reduced_motion=false
			await capture(id+"-south")
		var state_before:Variant=b.phase
		var tick_before:Variant=b.tick
		b.wave=switching
		var row:Dictionary=b.balance_level.sluice_waves[switching]
		b.phase="battle"
		b.tick=int(row.switch_tick)-1
		view.refresh_sluice_river()
		var before:int=river.open_side
		b.tick+=1
		view.refresh_sluice_river()
		ck(before==int(row.open) and river.open_side==int(row.then),id+" native water follows exact automatic switch tick")
		b.phase=state_before
		b.tick=tick_before
		rows[id]={"region":region,"short_width":side_mesh.run_width,"wet_width":side_mesh.water_width,"common_exit":river.common_exit,
			"north_last":river.north_last,"south_last":river.south_last,"south_wave":s+1,"switch_tick":row.switch_tick}
		if id in ["G152","G292"]:
			b.wave=n
			root.size=Vector2i(960,540)
			m.state.settings.reduced_motion=true
			m.state.settings.large_text=true
			view.rebuild();view.refresh();await frames(3)
			ck(root.size==Vector2i(960,540) and view.sluice_river.open_side==0 and view.sluice_river.clock_s==0.0,id+" 960x540 reduced-motion with large text")
			await capture(id+"-north-small")
			m.state.settings.large_text=false
			root.size=Vector2i(1600,900);view.rebuild();view.refresh();await frames(2)
		m.state.settings.reduced_motion=false
	evidence["official"]=rows
	ck(rows.size()==20 and biomes.size()==6,"all 20 verified and native screenshots in all six regions")
	ck(InsetPaint.film==null,"old puddle resource never loaded by formal gate views")
	if await enter("G152"):
		var b: Dictionary=m.state.battle
		wet=m.Sluice._pool_center(b)
		m.state.settings.reduced_motion=true
		await wet_witness(int(rows.get("G152",{}).get("south_wave",2))-1)
		app.paused=false
	else:ck(false,"G152 actual start validation")
	await verify_other_sluice()
	if await enter("G293"):
		ck(not m.Sluice.uses_contiguous_water(m.state.battle) and not is_instance_valid(app.main_view.sluice_river),"ordinary game has no sluice water")
	else:ck(false,"ordinary gate-negative control")
	finish()

func wet_witness(wi:int)->void:
	var view=app.main_view
	var m=app.model;var b:Dictionary=m.state.battle
	b.wave=wi;b.grown_waves=[]
	for i in range(wi):b.grown_waves.append(i)
	var best:=-1
	var score:=-INF
	for j in m.map_data().pads.size():
		var p:Vector2=m.pad_position(j)
		if p.x>score and not m.GrainPads.blocked(b,j):
			score=p.x;best=j
	ck(best>=0 and m.place("bigmouth",best),"normal distant defender placement")
	view.refresh()
	await frames(2)
	view.start.pressed.emit();app.paused=true
	ck(b.phase=="battle","real Start Defense launched actual wave")
	var prior:={}
	var sample_before:=0.;var sample_water:=0.;var sample_after:=0.;var has_status:=false;var about:=0
	for i in 970:
		if b.phase!="battle":break
		m.tick()
		for e:Dictionary in b.enemies:
			if not e.has("slow") or e.get("actor")!="slime" or int(e.lane)<2:continue
			var p:Vector2=m.enemy_position(e)
			if absf(p.y-wet.y)>2. or about>0 and e.id!=about:continue
			var previous:float=float(prior.get(e.id,e.distance));var speed0:float=float(e.distance)-previous;prior[e.id]=e.distance
			if speed0<=0.:continue
			if p.x<wet.x-61 and p.x>wet.x-100 and float(e.slow)==0.:
				about=e.id
				sample_before=speed0
			if sample_before>0. and absf(p.x-wet.x)<28. and float(e.slow)>0.:
				sample_water=speed0
				if not has_status:
					view.refresh();view.sync_actors();await frames(3)
					has_status=view.cast_origins.badge_rows.any(func(row):return row.id==about and row.label=="\u51cf\u901f")
					# Capture one genuinely wading enemy at the simulation position.
					if view.nodes.has(e.id):view.nodes[e.id].position=p
					await capture("G152-live-slime")
			if sample_water>0. and p.x>wet.x+61 and float(e.slow)==0.:
				sample_after=speed0
				break
		if sample_after>0:break
		if i%200==0:await process_frame
	var ratio:=sample_water/maxf(.0001,sample_before)
	ck(sample_before>0. and sample_water>0. and sample_after>0. and absf(ratio-.85)<.005 and is_equal_approx(sample_before,sample_after),"same unmodified enemy dry/wet/dry ratio actual 85%")
	ck(has_status,"actual slowed slime shows native text tag")
	evidence["wet_witness"]={"dry":sample_before,"wet":sample_water,"after":sample_after,"ratio":ratio,"tag":has_status,"actor":about}
