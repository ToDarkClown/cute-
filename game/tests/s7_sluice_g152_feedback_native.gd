extends "res://tests/s7_sluice_g124_native.gd"
const InsetPaint = preload("res://scripts/garden_guard/s7_sluice_inset_art.gd")
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()=="headless":quit(2);return
	path=args[0].get_base_dir()
	app=AppScene.instantiate();root.add_child(app)
	var end:=Time.get_ticks_msec()+18000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<end:await process_frame
	if app.main_view==null:ck(false,"entry scene");finish();return
	app.close_modal()
	var m=app.model
	for j in range(1,153):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	if not await enter("G152"):ck(false,"select G152 in real range dropdown");finish();return
	var view=app.main_view
	var b:Dictionary=m.state.battle
	if not b.has("sluice_auto"):ck(false,"G152 is an actual sluice");finish();return
	var center:Vector2=m.Sluice._pool_center(b)
	ck(center.is_equal_approx(Vector2(424,368)),"paint center coincides with actual wet cells")
	ck(InsetPaint.FILM_EXTENT.y*.5<18,"flat rain film stays clear of both road lips")
	ck(m.Sluice.uses_inset_art(b) and InsetPaint.gates.get_size()==Vector2(336,76),"native G152 inset open/closed art imported")
	ck(InsetPaint.film!=null and InsetPaint.film.get_size()==Vector2(296,78),"native G152 semi-clear road-water-mask imported")
	var other:Dictionary=b.duplicate(true)
	other.level="G124"
	ck(not m.Sluice.uses_inset_art(other),"new composition is scoped to G152 only")
	ck(m.Sluice.destination(b)==0,"W1 keeps actual north branch")
	await capture("G152-00-north-open")
	b.wave=1;b.grown_waves=[0];m._remember_wave_start()
	var best:=0
	for pad in b.route.pads.size():
		if m.pad_position(pad).x>m.pad_position(best).x:best=pad
	ck(m.place("bigmouth",best),"place distant guard; no slow/haste sources")
	view.refresh()
	ck(m.Sluice.destination(b)==1,"W2 actually opens short wet route")
	await capture("G152-01-preparation")
	view.start.pressed.emit()
	ck(b.phase=="battle" and is_equal_approx(app.speed,1.0),"normal guard button and natural 1x speed")
	app.paused=false
	var who:=-1
	var prev_tick:=-1
	var prev_distance:=0.0
	var prev_slow:=false
	var hit_before:=false
	var hit_wet:=false
	var hit_after:=false
	var shot:=false
	var rows:Dictionary={}
	var limit:=Time.get_ticks_msec()+65000
	while b.phase=="battle" and Time.get_ticks_msec()<limit and not hit_after:
		await process_frame
		var guide=app.field_guide
		if guide and guide.owns_encounter_pause() and is_instance_valid(guide.encounter_ok) and guide.encounter_ok.is_visible_in_tree():guide.encounter_ok.pressed.emit()
		if b.tick==prev_tick:continue
		var enemy:Dictionary={}
		for e in b.enemies:
			if who<0 and e.actor=="slime" and int(e.lane)%2==1:who=e.id
			if e.id==who:enemy=e;break
		if enemy.is_empty():continue
		var wet:bool=float(enemy.slow)>0.0
		var pt:Vector2=m.enemy_position(enemy)
		var dt:int=b.tick-prev_tick
		if prev_tick>=0 and dt>0 and dt<=4 and wet==prev_slow and int(enemy.lane)>=2 and pt.y==center.y:
			var vel:float=(float(enemy.distance)-prev_distance)/float(dt)
			if vel>0 and not wet and pt.x<center.x-60 and not hit_before:
				rows["before"]={"distance_per_tick":vel,"tick":b.tick,"point":pt,"slow":enemy.slow};hit_before=true
			if vel>0 and wet and pt.x>=center.x-36 and not hit_wet:
				rows["inside"]={"distance_per_tick":vel,"tick":b.tick,"point":pt,"slow":enemy.slow};hit_wet=true
			if vel>0 and not wet and hit_wet and pt.x>center.x+62:
				rows["after"]={"distance_per_tick":vel,"tick":b.tick,"point":pt,"slow":enemy.slow};hit_after=true
		prev_tick=b.tick;prev_distance=enemy.distance;prev_slow=wet
		if hit_wet and not shot and pt.x>=center.x-23:
			app.paused=true
			view.refresh();view.sync_actors();await frames(4);await RenderingServer.frame_post_draw
			var found:=false
			for row in view.cast_origins.badge_rows:
				if row.id==who and row.label=="减速" and row.rect.size.x>21:found=true
			ck(found,"visible full-text slow directly on observed ordinary slime")
			await capture("G152-02-live-slime-wading")
			var prev_size:Vector2i=root.size;root.size=Vector2i(960,540);m.state.settings.large_text=true;m.state.settings.reduced_motion=true
			view.rebuild();view.refresh();await capture("G152-03-small-reduced")
			var small_badge:bool=view.cast_origins.badge_rows.any(func(row):return row.label=="减速")
			ck(small_badge,"small reduced-motion wet status")
			root.size=prev_size;m.state.settings.large_text=false;m.state.settings.reduced_motion=false;view.rebuild();view.refresh()
			app.paused=false;shot=true
	ck(hit_before and hit_wet and hit_after,"observe same walking slime across dry -> wet -> dry, no forced teleport")
	if hit_after:
		var ratio:float=rows.inside.distance_per_tick/float(rows.before.distance_per_tick)
		ck(absf(ratio-.85)<.001,"actual observed displacement 85%")
		ck(absf(rows.after.distance_per_tick-rows.before.distance_per_tick)<.001,"full dry speed restored")
		view.sync_actors();await frames(3)
		ck(not view.cast_origins.roles.has(who),"ordinary slime loses badge outside water")
	evidence["same_enemy"]={"id":who,"rows":rows,"speed":app.speed}
	await verify_other_sluice()
	finish()

func verify_other_sluice() -> void:
	if not await enter("G124"):ck(false,"real comparison entrance G124");return
	var m=app.model
	var b:Dictionary=m.state.battle
	ck(b.has("sluice_auto") and not m.Sluice.uses_inset_art(b),"G124 still uses both legacy assets")
	var views:Array[SubViewport]=[]
	for use_current in [false,true]:
		var cell:=SubViewport.new()
		cell.size=Vector2i(960,544)
		cell.transparent_bg=true
		cell.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(cell);views.append(cell)
		var map:=Node2D.new();cell.add_child(map)
		map.draw.connect(func():
			if use_current:
				m.Sluice.paint_pool(map,b,Vector2.ZERO)
				m.Sluice.paint_auto_water(map,m,b,0.0)
				m.Sluice.paint_auto_dam(map,b,false,-1.0)
			else:
				const LegacyWater=preload("res://scripts/garden_guard/s7_sluice_water_art.gd")
				const LegacyGate=preload("res://scripts/garden_guard/s7_sluice_dam_art.gd")
				var pivot:Vector2=m.Sluice.fork_point(b)
				var side:int=m.Sluice.destination(b)
				var center:Vector2=m.Sluice._pool_center(b)
				LegacyWater.surface(map,center)
				LegacyWater.current(map,b.route.lanes[side*2],pivot,center,side,0.0)
				LegacyGate.paint(map,pivot,side,false,-1.0))
	await frames(5);await RenderingServer.frame_post_draw
	var old:Image=views[0].get_texture().get_image()
	var current:Image=views[1].get_texture().get_image()
	ck(old.get_used_rect().has_area(),"nonblank legacy overlay frame")
	ck(current.get_data()==old.get_data(),"G124 actual legacy vs current sluice rendering is pixel-identical")
	evidence["unaffected_g124"]={"pixels":current.get_width()*current.get_height(),"unchanged":current.get_data()==old.get_data()}
	for v in views:v.queue_free()
