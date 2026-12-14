extends "res://tests/s7_4a_battle_capture.gd"
## Formal lane / single boss. Record the game's viewport only, no external input.
const Visual = preload("res://scripts/garden_guard/s7_5b_regional_boss.gd")
const Walk = preload("res://scripts/garden_guard/s7_5b_walk_autumn_forest.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var native := DisplayServer.get_name() != "headless"
	if not "--test-user" in args or not "S75B-walkaf-" in ProjectSettings.globalize_path("user://"):
		quit(2)
		return
	if native and not OS.get_environment("S6_PRIVATE_DESKTOP").begins_with("S6_X03_"):
		quit(2)
		return
	var id := args[1]
	var autumn := id == "G150"
	assert(autumn or id=="G200")
	var baseline := "--before" in args
	var quiet := "--quiet" in args
	Visual.legacy_walk_for_test = baseline
	evidence_dir = args[0].get_base_dir()
	root.unfocusable = true
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(16)
	setup_profile_c()
	app.model.state.profile.cleared = app.model.campaign.ids().slice(0,299)
	await set_window_extent(Vector2i(1280,720))
	await set_accessibility(false,quiet)
	var b := await enter_official(id,"walk")
	var m = app.model
	var appearance := MechanismUI.boss_appearance(m.level())
	check(b.level==id and not appearance.is_empty(),"official level")
	check(app.store.folder=="user://test_garden_guard_s5" and app.boss_key.runner.is_empty() and app.typing_input.worker==null,"test profile and no hooks")
	b.wave = appearance.wave-1
	b.food = 80
	check(m.place("claude",8 if autumn else 0),"required attacker away from recorded route")
	app.start_or_resume()
	app.paused = true
	var q: Array = m.wave_queue()
	var bosses := q.filter(func(r):return r.get("boss",false))
	check(b.phase=="battle" and bosses.size()==1 and b.guardians.size()==1 and b.guardians[0].actor=="claude","real boss wave, no Bigmouth")
	if not failures.is_empty():
		print(failures)
		quit(2)
		return
	b.spawn_cursor = q.size()
	m.combat.spawn(bosses[0])
	var e: Dictionary = b.enemies.back()
	e.distance = 130.0 if autumn else 340.0
	var end := 640.0 if autumn else 720.0
	check(e.boss.id==("bramble_caller" if autumn else "lantern_warden") and e.lane==(1 if autumn else 0),"official boss and lane")
	var speed_index:=3 if "--fast" in args else (0 if "--one" in args else 1)
	m.state.settings.main_speed_index=speed_index
	app.accumulator=0.0
	app.clear_notice()
	app.dismiss_resource_floats()
	sync_view_now()
	await frames(3)
	var view=app.main_view.nodes[e.id]
	check(view is Visual and view.sprite.flip_h,"regional boss with correct face")
	var traces: Array=[]
	var tick_rows: Array=[]
	var last: int=-1
	var start:=Time.get_ticks_usec()
	var target:=start
	var seen: Dictionary={}
	var supports := [0,0] if autumn else [0,0,0]
	var contact := [0,0]
	var last_shift := PackedVector2Array()
	var previous_screen := Vector2.INF
	var count:=0
	var state_errors:=0
	var warning_frames:=0
	var special_frames:=0
	var shown:=0
	app.paused=false
	while b.phase=="battle" and e.distance<end and Time.get_ticks_usec()-start<18000000:
		if native:
			await RenderingServer.frame_post_draw
		else:
			for step in (3 if speed_index==3 else 1):
				m.tick()
			app.main_view.sync_actors()
		var stamp:=Time.get_ticks_usec()
		if b.tick!=last:
			tick_rows.append([b.tick,e.distance,e.hp,e.target,e.boss.phase,e.boss.summoned,e.boss.warning_until,e.boss.active_until])
			last=b.tick
		if native and stamp<target:
			continue
		var pt: Vector2=view.position
		var special: bool = view.exposed or (autumn and view.pulse("boss_cast")>.18)
		var visible: bool = view.regional_walk_visible
		shown += int(visible)
		warning_frames += int(view.warning)
		special_frames += int(special)
		if view.warning!=(e.boss.warning_until>=b.tick) or view.exposed!=(not autumn and e.boss.active_until>b.tick):
			state_errors+=1
		var row: Array=[stamp-start,b.tick,e.distance,pt.x,pt.y,int(view.sprite.flip_h),e.pose,int(view.warning),int(special),int(visible)]
		if not baseline and not quiet:
			var shifts := Walk.foot_offsets(id,view.regional_walk_distance,view.regional_walk_axis(),visible)
			for shift in shifts:
				row.append([shift.x,shift.y])
			row.append(view.regional_walk_distance)
			if previous_screen.is_finite():
				var travel:=pt-previous_screen
				var along_y:=absf(travel.x)<.001 and absf(travel.y)>.1
				if travel.length()>.1 and travel.length()<4.5 and (along_y or absf(travel.y)<.001):
					var planted:=false
					for foot in shifts.size():
						var delta:=shifts[foot]-last_shift[foot]
						if (travel+Vector2(-delta.x,delta.y)).length()<.15:
							supports[foot]+=1
							planted=true
					contact[int(along_y)]+=int(planted)
			previous_screen=pt
			last_shift=shifts
		traces.append(row)
		seen[app.main_view.route_surface.actor_routes[e.lane].segment(e.distance)]=true
		if native:
			var im:=root.get_texture().get_image()
			check(im!=null and im.save_jpg(evidence_dir.path_join("shot-%04d.jpg"%count),.95)==OK,"saved own frame")
			target=start+roundi((stamp-start)/40000.0+1.0)*40000
		count+=1
	app.paused=true
	check(e.distance>=end and seen.size()>=3,"both turns reached")
	check(tick_rows.all(func(r):return r[3]==-1) and traces.all(func(r):return r[5]==1),"unobstructed, no spurious flip")
	check(absf(traces[-1][3]-traces[0][3])>200 and absf(traces[-1][4]-traces[0][4])>(212 if autumn else 100),"presented motion on both axes")
	check(warning_frames>0 and special_frames>0 and state_errors==0,"telegraph and skill synchronized")
	check(b.report.mechanics.filter(func(r):return r.kind=="boss_cast").size()==2,"both casts occurred")
	if autumn:
		check(e.boss.summoned==4,"two summon pairs")
	else:
		check(tick_rows.any(func(r):return r[7]==126 and r[0]>126) and e.boss.active_until==310 and view.exposed,"first exposure closed; second open")
	if not baseline and not quiet:
		check(shown>count*.90 and supports.min()>=10 and contact.min()>=8,"both axes supported and all feet plant")
		var at_rest: float = view.regional_walk_distance
		view.sample(b,e)
		check(view.regional_walk_distance==at_rest,"no motion without displacement")
		var stationary:=e.duplicate(true)
		stationary.pose="attack"
		view.sample(b,stationary)
		check(not view.regional_walk_visible and view.regional_walk_distance==at_rest,"attack pose stops stepping")
		var frozen:=Walk.foot_offsets(id,at_rest,Vector2.RIGHT,false)
		check(frozen.count(Vector2.ZERO)==supports.size(),"rest pose identical to source")
	elif quiet:
		check(shown==0,"reduced motion suppresses walking")
	var body: Dictionary={"id":id,"support":supports,"planted":contact,"samples":traces,"ticks":tick_rows,"events":b.report.mechanics,"speed":app.speed,"lane":e.lane,"native":native,"before":baseline,"quiet":quiet,"shown":shown,"warning":warning_frames,"special":special_frames,"state_errors":state_errors}
	app.audio.stop_all()
	app.poll_arcade_covers(true)
	app.queue_free()
	await frames(5)
	body["assertions"]=assertions
	body["failures"]=failures
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify(body))
	out.close()
	print(id,": ",count," samples, ",seen," segments, ",assertions," checks, ",failures," support ",supports," on ",contact," warning/special/sync ",warning_frames,"/",special_frames,"/",state_errors)
	quit(int(not failures.is_empty()))
