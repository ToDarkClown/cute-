extends "res://tests/s7_4a_battle_capture.gd"
## G300 walk: real main view & app clock. Off-route attacker only; no Bigmouth, input hooks or real player data.
const Visual = preload("res://scripts/garden_guard/s7_5b_regional_boss.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or not "S75B-root-" in ProjectSettings.globalize_path("user://"):
		quit(2)
		return
	var native := DisplayServer.get_name() != "headless"
	if native and not OS.get_environment("S6_PRIVATE_DESKTOP").begins_with("S6_X03_"):
		quit(2)
		return
	var baseline := "--before" in args
	var quiet := "--quiet" in args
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
	var b := await enter_official("G300","walk")
	var m = app.model
	var appearance := MechanismUI.boss_appearance(m.level())
	check(b.level=="G300" and not appearance.is_empty(),"official level")
	check(app.store.folder=="user://test_garden_guard_s5" and app.boss_key.runner.is_empty() and app.typing_input.worker==null,"test profile and no hooks")
	b.wave = appearance.wave-1
	b.food=80
	check(m.place("claude",8),"required attacker away from recorded route")
	app.start_or_resume()
	app.paused = true
	check(b.phase=="battle","official boss wave")
	var q: Array = m.wave_queue()
	var bosses := q.filter(func(r):return r.get("boss",false))
	check(bosses.size()==1 and b.guardians.size()==1 and b.guardians[0].actor=="claude","one boss; no Bigmouth")
	if bosses.size()!=1 or b.phase!="battle":
		quit(2)
		return
	b.spawn_cursor = q.size()
	m.combat.spawn(bosses[0])
	var e: Dictionary = b.enemies.back()
	e.distance = 204.0
	check(e.boss.id=="root_caller" and e.lane==1,"actual root middle lane")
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
	var supports := [0,0,0,0]
	var contact_samples := [0,0]
	var last_shift := PackedVector2Array()
	var previous_screen := Vector2.INF
	var count:=0
	# Headless drives the model by ticks, but still needs the presentation awake.
	app.paused=false
	check(app.main_view.battle_presentation_awake(),"presentation awake")
	while b.phase=="battle" and e.distance<625 and Time.get_ticks_usec()-start<18000000:
		if native:
			await RenderingServer.frame_post_draw
		else:
			for step in (3 if speed_index==3 else 1):
				m.tick()
			app.main_view.sync_actors()
		var stamp:=Time.get_ticks_usec()
		if b.tick!=last:
			tick_rows.append([b.tick,e.distance,e.hp,e.target,e.boss.phase,e.boss.summoned])
			last=b.tick
		var pt: Vector2=view.position
		if not native or stamp>=target:
			var row: Array=[stamp-start,b.tick,e.distance,pt.x,pt.y,int(view.sprite.flip_h),e.pose]
			if not baseline:
				var deltas: PackedVector2Array=view.root_offsets()
				for shift in deltas:
					row.append([shift.x,shift.y])
				row.append(view.root_distance)
				if quiet:
					check(view.root_distance==0.0,"reduced mode stays still")
				elif previous_screen.is_finite():
					var travel:=pt-previous_screen
					if travel.length()>.1 and travel.length()<4.5:
						var along_y:=absf(travel.x)<.001 and absf(travel.y)>.1
						if along_y or absf(travel.y)<.001:
							var planted:=false
							for foot in 4:
								var delta:=deltas[foot]-last_shift[foot]
								if (travel+Vector2(-delta.x,delta.y)).length()<.15:
									supports[foot]+=1
									planted=true
							if planted:
								contact_samples[int(along_y)]+=1
				previous_screen=pt
				last_shift=deltas
			traces.append(row)
			seen[app.main_view.route_surface.actor_routes[e.lane].segment(e.distance)]=true
			if native:
				var im:=root.get_texture().get_image()
				check(im!=null and im.save_jpg(evidence_dir.path_join("shot-%04d.jpg"%count),.95)==OK,"saved own frame")
				target=start+roundi((stamp-start)/40000.0+1.0)*40000
			count+=1
	app.paused=true
	check(e.distance>=625 and seen.size()>=3,"straight-up-straight; both turns")
	check(b.guardians.size()==1 and b.guardians[0].actor=="claude" and tick_rows.all(func(r):return r[3]==-1),"walk unobstructed")
	check(traces.all(func(r):return r[5]==1),"no spurious horizontal flipping")
	check(absf(traces[-1][3]-traces[0][3])>170 and absf(traces[-1][4]-traces[0][4])>215,"presented motion along both axes")
	check(e.boss.summoned>0,"normal summon cycle")
	if not baseline and not quiet:
		check(supports.min()>=6 and contact_samples.min()>=8,"each paw plants; horizontal and vertical support")
		var at_rest: float=view.root_distance
		view.sample(b,e)
		check(view.root_distance==at_rest,"no movement without displacement")
	var body: Dictionary={"support":supports,"planted":contact_samples,"samples":traces,"ticks":tick_rows,"events":b.report.mechanics,"speed":app.speed,"lane":e.lane,"native":native,"before":baseline,"quiet":quiet}
	app.audio.stop_all()
	app.poll_arcade_covers(true)
	app.queue_free()
	await frames(5)
	body["assertions"]=assertions
	body["failures"]=failures
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify(body))
	out.close()
	print("G300: ",count," samples, ",seen," segments, ",assertions," checks, ",failures)
	quit(int(not failures.is_empty()))
