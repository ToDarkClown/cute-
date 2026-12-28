extends "res://tests/m14_native_driver.gd"
## Additional short real-window scenes. Not shipped. Real C ledger, real recruitment and start button.
## Boss uses an explicitly selected signed wave -- never report this as a natural victory.
const Wave=preload("res://tests/m45_qualification.gd")
const Free=preload("res://tests/m3_play_gallery.gd")
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Summary=preload("res://tests/m8_pressure_probe.gd")
const Observer=preload("res://tests/m14_pressure_probe.gd")
func _initialize()->void:
	task=option_("--qa=")
	var gid:=OS.get_environment("GG_M14_DEV_LEVEL")
	if "--test-user" not in OS.get_cmdline_user_args() or task!="scene-perf" or gid not in ["G017","G299","G200","G201"]:quit(2);return
	report_path=OS.get_environment("GG_M14_EVIDENCE").path_join("native.json")
	call_deferred("scene_run")
func scene_run()->void:
	root.size=Vector2i(1280,720)
	host=preload("res://tests/m14_developer_host.tscn").instantiate();root.add_child(host);current_scene=host
	var boot:=Time.get_ticks_msec()
	while (not is_instance_valid(host.app) or host.app.model==null or not is_instance_valid(host.app.main_view)) and Time.get_ticks_msec()-boot<12000:
		var enter:=player_menu_button()
		if enter!=null:await click_control(enter)
		await frames(2)
	if not is_instance_valid(host.app) or host.app.model==null or not is_instance_valid(host.app.main_view):
		verify(false,"M14 C fixture could not enter named level");write_report(false);quit(1);return
	app=host.app;await frames(6)
	var m=app.model;var b:Dictionary=m.state.battle;var v=app.main_view
	var gid:=str(m.m3_level_id());var kind:=str(b.goal.kind)
	var wi:=0;var boss_seen:=false
	if gid=="G200":
		var located:=false
		for j in m.level().waves.size():
			Wave.selected_wave_boundary(m,j)
			if m.wave_queue().any(func(row):return bool(row.get("boss",false))):
				wi=j;located=true;break
		verify(located,"boss wave selected from actual signature (not hardcoded final)")
		if not located:write_report(false);quit(1);return
	else:Wave.selected_wave_boundary(m,0)
	var cells:Array=Free.free_ids(m)
	cells.sort_custom(func(a,b_):return Grid.p(a).distance_squared_to(Vector2(460,292))<Grid.p(b_).distance_squared_to(Vector2(460,292)))
	var opening_food:=int(b.food)
	var purchased:Array=[]
	for actor in ["longneck","bigmouth","healer","deepseek","fog","mushroom","bigmouth"]:
		if cells.is_empty() or not m.can_recruit(actor) or b.food<int(m.definition(actor).cost):continue
		var at:int=cells.pop_front()
		var before:=int(b.food)
		if m.place(actor,m.m1_layout().cell_to_pad[at]):purchased.append([actor,at,before-int(b.food)])
	verify(not purchased.is_empty() and int(b.food)<=opening_food,"ordinary starting food -- no resource or unit injection")
	v.rebuild();v.sync_actors();await frames(6)
	var q:Array=m.wave_queue().duplicate(true);var queue_sig:=JSON.stringify(q).sha256_text()
	var memory_before:=Observer.monitors()
	app.paused=false;app.set_process(true);await click_control(v.start)
	b=m.state.battle
	verify(b.phase=="battle" and JSON.stringify(m.wave_queue()).sha256_text()==queue_sig,"original queue and real Start button")
	if b.phase!="battle":write_report(false);quit(1);return
	var start:=Time.get_ticks_msec()
	var prev:=Time.get_ticks_usec();var last:=int(b.tick);var first_tick:=last
	var rows:Array=[];var wall:Array=[];var step:Array=[];var zero:Array=[];var lanes:Dictionary={};var peak:=0
	var cart_lo:=INF;var cart_hi:=-INF;var first_boss:=-1
	while b.phase=="battle" and Time.get_ticks_msec()-start<22000:
		await process_frame
		var now:=Time.get_ticks_usec();var delta:float=(now-prev)*.001;prev=now
		if not b.enemies.is_empty():
			var advance:=int(b.tick)>last
			rows.append([b.tick,delta,advance,b.enemies.size(),int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
			wall.append(delta)
			if advance:step.append(delta)
			else:zero.append(delta)
			peak=maxi(peak,b.enemies.size())
			for e:Dictionary in b.enemies:
				lanes[str(e.get("lane",0))]=true
				if e.get("boss",false) and e.hp>0:
					boss_seen=true
					if first_boss<0:first_boss=int(b.tick)
			if kind=="escort":
				var dist:=float(b.goal.get("cart",{}).get("distance",0.0))
				cart_lo=minf(cart_lo,dist);cart_hi=maxf(cart_hi,dist)
		last=int(b.tick)
		if step.size()>=100 and (gid!="G200" or boss_seen and int(b.tick)-first_boss>=48) and (gid!="G201" or cart_hi>cart_lo):break
	verify(rows.size()>40 and step.size()>=15,"nonempty real battle and advancing frame samples")
	if gid=="G200":verify(boss_seen,"real living boss on signed arrival wave")
	if gid=="G201":verify(cart_hi>cart_lo,"cart physically moves during timed samples")
	opening={"id":gid,"kind":kind,"scope":"real normal C purchase budget, controlled representative wave/start state, no victory claim","render_opt":v.m14_enabled,"runtime":m.get_script().resource_path,"window":str(root.size),"vsync":DisplayServer.window_get_vsync_mode(),"opening_food":opening_food,"purchases":purchased,"wave":wi+1,"direct":q.size(),"queue":queue_sig,"ticks":[first_tick,last],"wall":Summary.stats(wall),"advancing":Summary.stats(step),"zero":Summary.stats(zero),"peak_enemies":peak,"live_lanes":lanes.keys(),"boss_seen":boss_seen,"first_boss_tick":first_boss,"cart_distance":[cart_lo,cart_hi] if kind=="escort" and cart_lo!=INF else [],"memory_before":memory_before,"memory_after":Observer.monitors(),"frame_columns":["tick","wall_ms","advanced","enemies","drawcalls","primitives"],"frames":rows}
	await shot("M14-"+gid+"-actual")
	write_report(failures.is_empty());quit(0 if failures.is_empty() else 1)
