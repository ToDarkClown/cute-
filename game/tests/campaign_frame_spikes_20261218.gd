extends SceneTree
## Isolated campaign benchmark. Replays 60 identical simulation ticks at 1x/3x.
## Numbers below separate model tick, presentation+input logic, and native frame time.
const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const Profiles = preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const TICKS := 100
class TracedApp extends "res://scripts/garden_guard/s5_app.gd":
	var trace: Dictionary = {}
	func combat_step() -> bool:
		var t:=Time.get_ticks_usec()
		var keep:=super.combat_step()
		trace["tick_us"]=int(trace.get("tick_us",0))+Time.get_ticks_usec()-t
		trace["ticks"]=int(trace.get("ticks",0))+1
		return keep
	func refresh_active_views() -> void:
		var t:=Time.get_ticks_usec()
		super.refresh_active_views()
		trace["refresh_us"]=Time.get_ticks_usec()-t
var pre:=0
var post:=0
func render_pre():pre=Time.get_ticks_usec()
func render_post():post=Time.get_ticks_usec()
class TimedMist extends "res://scripts/garden_guard/s7_4_ancient_mist_demo.gd":
	var command_usec: Array=[]
	func _draw() -> void:
		var t:=Time.get_ticks_usec()
		super._draw()
		command_usec.append(Time.get_ticks_usec()-t)
class TimedSnow extends "res://scripts/garden_guard/s7_4_snow_demo.gd":
	var command_usec: Array=[]
	func _draw() -> void:
		var t:=Time.get_ticks_usec()
		super._draw()
		command_usec.append(Time.get_ticks_usec()-t)
var app
var failures: Array = []
var samples: Array = []
var outdir := ""
var native := false
var candidate := ""
var dynamic_snow: GDScript
func _initialize():call_deferred("run")
func frames(n: int):
	for k in range(n):await process_frame
func ck(ok: bool, label: String):
	if not ok:failures.append(label);push_error(label)
func percent(xs: Array) -> Dictionary:
	if xs.is_empty():return {}
	var ar := xs.duplicate();ar.sort()
	return {"p50_ms":ar[(ar.size()-1)/2]*.001,"p95_ms":ar[ceili(ar.size()*.95)-1]*.001,"max_ms":ar[-1]*.001,"n":ar.size()}
func legacy_at(path: Array,d: float) -> Vector2:
	for i in range(1,path.size()):
		var a:=Vector2(path[i-1][0],path[i-1][1]);var z:=Vector2(path[i][0],path[i][1]);var l:=a.distance_to(z)
		if d<=l:return a.lerp(z,d/l)
		d-=l
	return Vector2(path[-1][0],path[-1][1])
func geometry_check(m) -> int:
	var total:=0
	for lane in range(m.map_data().paths.size()):
		var path: Array=m.map_data().paths[lane];var ds: Array=[-0.125]
		for dx in range(0,ceili(m.path_length(lane))+12,2):ds.append(dx+.00093)
		var total_d:=0.0
		for i in range(1,path.size()):
			total_d+=Vector2(path[i-1][0],path[i-1][1]).distance_to(Vector2(path[i][0],path[i][1]))
			ds.append_array([total_d-.0001,total_d,total_d+.0001])
		for d in ds:
			if m.enemy_position({"lane":lane,"distance":d})!=legacy_at(path,d):failures.append("route %d %.6f" % [lane,d]);return total
			total+=1
	return total
func all_campaign_routes() -> Dictionary:
	var m=Model.new();var checked:=0;var pad_checks:=0;var levels:=0
	for idx in range(1,301):
		var path:="res://data/campaign_s7/s7_3/region-%02d/g%03d.json"%[(idx-1)/50+1,idx]
		var source: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		var route: Dictionary=m.Routes.resolve(source.recipe,"A",source.goal=="dual")
		m.state.battle={"ruleset":"S5","route":route,"map":source.map}
		checked+=geometry_check(m)
		for i in range(route.pads.size()):
			if m.pad_position(i)!=Vector2(route.pads[i][0],route.pads[i][1]):failures.append("pad %d/%d"%[idx,i])
			pad_checks+=1
		levels+=1
	return {"levels":levels,"positions":checked,"pads":pad_checks}
func geom_cost(m) -> Dictionary:
	var qs: Array=[]
	for lane in range(m.map_data().paths.size()):
		for dx in range(0,ceili(m.path_length(lane))+8,9):qs.append({"lane":lane,"distance":dx+.02})
	var per: Array=[];var checksum:=Vector2.ZERO
	for repeat in range(16):
		var t0:=Time.get_ticks_usec()
		for q in qs:checksum+=m.enemy_position(q)
		per.append(Time.get_ticks_usec()-t0)
	return {"batch":percent(per),"queries_per_batch":qs.size(),"sum":str(checksum)}
func pick_tick(m) -> Dictionary:
	var scout=Model.new();scout.state=m.state.duplicate(true)
	var counts: Array[int]=[]
	for i in range(1400):
		if scout.state.battle.phase!="battle":break
		counts.append(scout.state.battle.enemies.size())
		scout.tick()
	var best:=0;var score:=-1
	for k in range(maxi(1,counts.size()-TICKS-3)):
		var sum_e:=0
		for j in range(k,mini(counts.size(),k+TICKS)):sum_e+=counts[j]
		if sum_e>score:score=sum_e;best=k
	return {"from":best,"mean":float(score)/TICKS,"len":counts.size(),"peak":counts.max() if not counts.is_empty() else 0}
func snapshot(m) -> int:
	var b:Dictionary=m.state.battle;var f:Array=[b.tick,b.phase,b.wave,b.hp,b.goal,b.food,b.spawn_cursor,b.get("kill_count",0),b.get("leaks",0),b.get("hit_log",[]),b.report]
	for e in b.enemies:f.append(e)
	for g in b.guardians:f.append(g)
	return int(f.hash())
func stage(level: String, rate: int, round_id: int):
	app.close_modal();app.new_mission(false,level);app.close_modal();app.clear_notice();app.dismiss_resource_floats()
	var m=app.model;var b:Dictionary=m.state.battle
	if level=="G250":
		app.atmosphere_weather._active_battle=b;app.atmosphere_weather._active_tier=2;app.main_view.sync_scene()
	var waves:Array=m.level().waves
	var wave:int=waves.find_custom(func(row):return row.spawns.any(func(spawn):return spawn.get("boss",false)))
	ck(wave>=0,level+" boss wave")
	b.wave=maxi(wave,0)
	b.food=120
	for a in [[0,"bigmouth"],[1,"healer"],[2,"longneck"],[3,"mushroom"],[4,"deepseek"],[5,"claude"]]:
		if a[0]<b.route.pads.size():m.place(a[1],a[0])
	app.start_or_resume();app.close_modal();app.paused=true
	var region_seed:int=b.seed
	var geom_n:=geometry_check(m);var geom:=geom_cost(m);var win:=pick_tick(m)
	for st in range(win.from):
		if b.phase=="battle":m.tick()
	var ref=Model.new();ref.state=m.state.duplicate(true)
	var tick_times:Array=[];var digests:Array=[]
	for step in range(TICKS):
		var start:=Time.get_ticks_usec();ref.tick();tick_times.append(Time.get_ticks_usec()-start)
		digests.append(snapshot(ref))
	var start_tick:int=b.tick
	app.main_view.sync_scene();app.main_view.sync_actors();app.main_view.refresh()
	app.model.state.settings.main_speed_index=3 if rate==3 else 0;ck(app.speed==rate,"actual multiplier");app.accumulator=0.0;app.battle_clock.reset();app.paused=true
	await frames(30)
	app.refresh_timer=0.0
	app.paused=false
	var weather=app.main_view.atmosphere_snow if level=="G250" else app.main_view.atmosphere_ancient
	var fields := {}
	for prop in weather.get_property_list():
		if (int(prop.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE)!=0:fields[prop.name]=weather.get(prop.name)
	if level=="G250":
		weather.set_script(TimedSnow if candidate.is_empty() else dynamic_snow)
	else:
		weather.set_script(TimedMist)
	for field in fields:weather.set(field,fields[field])
	if level=="G250" and not candidate.is_empty() and weather.has_method("_setup_flakes"):weather._setup_flakes()
	weather.command_usec.clear()
	var wall:Array=[];var process_us:Array=[];var view_us:Array=[];var seen:Array=[];var draw:Array=[]
	var rows: Array=[]
	var last:=Time.get_ticks_usec()
	var render_in:=0
	var render_out:=0
	var before_mem:=int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var before_res:=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	for fr in range(TICKS*3/rate):
		app.trace={}
		var t0:=Time.get_ticks_usec()
		app._process(1.0/60.0)
		var t1:=Time.get_ticks_usec()
		app.main_view._process(1.0/60.0)
		var t2:=Time.get_ticks_usec()
		process_us.append(t1-t0);view_us.append(t2-t1)
		if b.tick>start_tick+seen.size():seen.append(snapshot(m))
		await process_frame
		var now:=Time.get_ticks_usec();wall.append(now-last);last=now
		if native:
			draw.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			render_in=pre;render_out=post
		var mem:=int(Performance.get_monitor(Performance.MEMORY_STATIC))
		var res:=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		rows.append({"n":fr,"tick":b.tick,"tick_us":app.trace.get("tick_us",0),"ticks":app.trace.get("ticks",0),
			"refresh_us":app.trace.get("refresh_us",0),"app_us":t1-t0,"view_us":t2-t1,
			"pre_us":render_in-t2,"draw_us":render_out-render_in,"tail_us":now-render_out,
			"weather_us":weather.command_usec[-1] if not weather.command_usec.is_empty() else 0,
			"weather_n":weather.command_usec.size(),"wall_us":now-t0,"mem_delta":mem-before_mem,"resources_delta":res-before_res,"draw_calls":draw[-1] if not draw.is_empty() else 0})
		before_mem=mem;before_res=res
	app.paused=true
	ck(seen.size()>=TICKS-1,level+" advanced %d at %dx"%[seen.size(),rate])
	ck(b.phase=="battle",level+" finished early")
	ck(level!="G250" or app.main_view.atmosphere_snow_tier==2,"heavy snow active")
	var notes:Dictionary={"level":level,"round":round_id,"speed":rate,"raw_frames":rows,"seed":region_seed,"wave":wave+1,"fixed_window":win,"start_tick":start_tick,"end_tick":b.tick,"state_sequence":seen.hash(),"model_sequence":digests.hash(),"guards":b.guardians.size(),"simulation_tick":percent(tick_times),"app_process":percent(process_us),"main_view_process":percent(view_us),"frame_wall":percent(wall),"geometry":geom,"geometry_exact_points":geom_n,"snow_tier":app.main_view.atmosphere_snow_tier,"ancient_visible":app.main_view.atmosphere_ancient.visible,"snow_visible":app.main_view.atmosphere_snow.visible}
	notes["weather_draw_submission"]=percent(weather.command_usec)
	if native:ck(not weather.command_usec.is_empty(),"weather layer rendered")
	if not draw.is_empty():
		draw.sort();notes["draw_calls_p50"]=draw[draw.size()/2]
	if native:
		await RenderingServer.frame_post_draw
		var screen:=root.get_texture().get_image()
		if screen!=null:ck(screen.save_png(outdir.path_join("%s-%dx-r%d.png"%[level,rate,round_id]))==OK,"screenshot")
	samples.append(notes)
	print("CAMPAIGN_PERF ",level," ",rate,"x ",win," ",notes.frame_wall)
func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or not "--test-user" in args:quit(2);return
	outdir=args[0].get_base_dir();native=DisplayServer.get_name()!="headless"
	for key in ["hybrid","retained","legacy"]:
		if key in args:candidate=key
	if not candidate.is_empty():
		var source:=FileAccess.get_file_as_string(outdir.get_base_dir().path_join("snow_"+candidate+".gdsource"))
		dynamic_snow=GDScript.new()
		dynamic_snow.source_code=source.replace("func _draw() -> void:","var command_usec: Array=[]\nfunc _draw() -> void:\n\tvar start:=Time.get_ticks_usec()\n\tdraw_body()\n\tcommand_usec.append(Time.get_ticks_usec()-start)\nfunc draw_body() -> void:")
		if dynamic_snow.reload()!=OK:quit(2);return
	app=AppScene.instantiate();app.set_script(TracedApp);root.add_child(app);await frames(10)
	RenderingServer.frame_pre_draw.connect(render_pre)
	RenderingServer.frame_post_draw.connect(render_post)
	app.set_process(false);app.main_view.set_process(false)
	Profiles.install(app.model,"C",299)
	app.model.state.profile.cleared=app.model.campaign.ids().duplicate()
	app.model.state.profile.campaign_recruits=["bigmouth","healer","longneck","fog","mushroom","bell","deepseek","claude"]
	if native:
		app.main_size=Vector2i(1280,720);app.last_main_window_size=app.main_size;root.size=app.main_size
	var route_sweep:={}
	var seq:={"G300":3,"G250":7}
	for round_id in range(3):
		for level in (seq.keys() if round_id%2==0 else ["G250","G300"]):
			app.model.state.mission_counter=seq[level]
			await stage(level,3,round_id)
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"failures":failures,"candidate":candidate,"route_sweep":route_sweep,"samples":samples,"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),"backend":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"window":str(root.size),"vsync":DisplayServer.window_get_vsync_mode() if native else -1},"\t"));f.close()
	app.audio.stop_all()
	RenderingServer.frame_pre_draw.disconnect(render_pre)
	RenderingServer.frame_post_draw.disconnect(render_post)
	app.queue_free()
	await frames(8)
	quit(0 if failures.is_empty() else 1)
