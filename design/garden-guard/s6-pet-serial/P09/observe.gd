extends "res://tests/s6_pet_intent_test.gd"
## P09: observer only. No game monkey-patches. Engine ticks for actual sprite gait;
## bounded fixed-step time for the matrix; real time for the native viewport.
const STEP := .1
const KEY := 6109
const BOX := Rect2i(0,0,1920,1040)
const ACTORS := ["claude","bigmouth","healer","fog","bell","longneck","deepseek","mushroom"]
const PIECES := {"bell_ball":Vector2i(122,-47),"bowl":Vector2i(-177,-44),
	"plant":Vector2i(200,-161),"cushion":Vector2i(-76,48),"music_box":Vector2i(-215,25)}
var matrix := []
var gait := []
var spatial := []
var controls := []
var result := {}
var output := ""

func inc(d: Dictionary, key: String) -> void:
	d[key] = int(d.get(key,0)) + 1

func zone() -> int:
	var pos: Vector2i = app.companion_window.position-desk.area.position
	var space: Vector2i = desk.area.size-app.companion_window.size
	var q := Vector2(pos)/Vector2(space)
	return clampi(int(q.x*3),0,2) + 3*clampi(int(q.y*3),0,2) + 1

func reset_case(actor: String, policy: String, activity: String, placed: bool, key: int = KEY) -> void:
	if is_instance_valid(pet):
		pet.interrupt()
	app.clear_notice()
	settings.pet_locked = false
	settings.pet_range = policy
	settings.reduced_motion = false
	camp.sleep = false
	camp.pet_life.mode = "free"
	camp.pet_life.activity = activity
	camp.pet_life.toy = ""
	app.model.camp_goals.select_actor(actor)
	app.model.camp_goals.animate("idle")
	app.desktop_view.layout_key = ""
	app.desktop_view.refresh()
	pet = app.desktop_view.pet_life
	check(pet.actor==actor and pet.clock==0.0 and pet.active(),actor+" fresh actor")
	for id in PIECES:
		if placed and not desk.placed(id):
			desk.place(id)
		elif not placed and desk.placed(id):
			desk.store_piece(id)
	if DisplayServer.get_name()=="headless":
		desk.area = BOX
		desk._set_display_dpi(96)
		for id in desk.windows:
			desk.windows[id].size = Vector2i(Vector2(desk.ART[id][1])*desk.factor)
	check(app.desktop_view.window_factor()==1.0 and desk.area.has_area(),actor+" 1x")
	app.companion_window.position = desk.area.get_center()-app.companion_window.size/2
	app.pet_anchor = app.desktop_foot()
	desk.clock = 0.0
	desk.cooldowns.clear()
	desk.bowl_refill_at = 0.0
	for id in desk.windows:
		at(id,Vector2i(app.pet_home())+PIECES[id])
		desk.animate(id,0.0,id=="bowl")
	check(desk.windows.size()==(5 if placed else 0),actor+" window count")
	# Same draws as PetLife.setup immediately after randomize().
	pet.rng.seed = key
	pet.remaining = pet.idle_span()
	pet.reset_schedule()

func tick(dt: float) -> void:
	desk.advance(dt)
	pet.advance(dt,false,false)
	app.desktop_view.update_pet_facing(dt)

func trip_begin(start: Vector2) -> Dictionary:
	var goal: Vector2 = pet.desk_goal
	return {"from":start,"goal":goal,"at":snappedf(pet.clock,.001),"route":pet.desk_best_left,
		"target":start.distance_to(goal),"target_x":absf(start.x-goal.x),"path":0.0,
		"peak":0.0,"playing_motion":false,"zones":[zone()]}

func trip_observe(t: Dictionary, previous: Vector2, foot: Vector2) -> void:
	t.path += foot.distance_to(previous)
	t.peak = maxf(t.peak,t.from.distance_to(foot))
	var z := zone()
	if z not in t.zones:
		t.zones.append(z)
	if not previous.is_equal_approx(foot):
		var body: AnimatedSprite2D = pet.motion.body
		if body.is_playing() and body.animation==pet.walk_clip():
			t.playing_motion = true
		elif pet.config.move=="float" and pet.motion.lift>.01:
			t.playing_motion = true

func trip_finish(t: Dictionary, foot: Vector2, cutoff: bool) -> void:
	t.end = foot
	t.net = t.from.distance_to(foot)
	t.horizontal = absf(foot.x-t.from.x)
	t.seconds = snappedf(pet.clock-t.at,.001)
	t.end_gap = t.goal.distance_to(foot)
	t.moved = t.peak>=2.0
	t.status = "cutoff" if cutoff else ("no_displacement" if not t.moved else ("arrival" if t.end_gap<2.1 else "interrupted"))

func reason(initial_due: float, picked: String) -> String:
	if picked=="walk":
		if pet.state=="desk_travel":
			return "start"
		return "no_destination" if pet.remaining<=0 else "path_rejected"
	if not app.pet_can_roam() or pet.life.mode!="free" or pet.life.activity=="quiet":
		return "settings"
	if not pet.can_walk():
		return "gait"
	if pet.clock < initial_due:
		return "not_due"
	if not pet.is_due("walk"):
		return "time_budget"
	return "other_action" if not picked.is_empty() else "not_chosen"

func observe(actor: String, policy: String, activity: String, placed: bool, restriction := "") -> Dictionary:
	reset_case(actor,policy,activity,placed)
	if restriction=="locked":
		settings.pet_locked = true
	if restriction=="reduced":
		settings.reduced_motion = true
	if restriction=="mode":
		pet.life.mode = "quiet"
	var home: Vector2 = app.pet_home()
	var foot := home
	var out := {"actor":actor,"range":policy,"activity":activity,"placed":placed,"restriction":restriction,
		"first_walk_due":pet.scheduled.walk,"initial_idle":pet.remaining,"home":home,"zones":[zone()],
		"decisions":0,"why":{},"rejected":[],"walks":[],"visits":[],"actions":[],"repeat":0,"zone_violations":0,
		"longest_idle":0.0,"longest_still":0.0,"max_radius":0.0,"total_path":0.0,"timing":{}}
	var bbox := Rect2(home,Vector2.ZERO)
	var still := 0
	var idle_count := 0
	var walk := {}
	var visit := {}
	for i in (3000 if restriction.is_empty() else 1800):
		var state: String = pet.state
		var previous := foot
		var choose_now: bool = state=="idle" and pet.remaining<=STEP and not pet.motion.falling
		var due: float = pet.scheduled.walk
		var old_furniture: float = pet.scheduled.furniture
		tick(STEP)
		foot = app.desktop_foot()
		var z := zone()
		if z not in out.zones:
			out.zones.append(z)
		bbox = bbox.expand(foot)
		var radius := foot.distance_to(home)
		out.max_radius = maxf(out.max_radius,radius)
		if policy=="nearby" and radius>156.0:
			out.zone_violations+=1
		if not desk.area.encloses(Rect2i(app.companion_window.position,app.companion_window.size)):
			out.zone_violations+=1
		var step := previous.distance_to(foot)
		out.total_path+=step
		still = still+1 if step==0.0 else 0
		idle_count = idle_count+1 if step==0.0 and pet.state=="idle" else 0
		out.longest_idle = maxf(out.longest_idle,idle_count*STEP)
		out.longest_still = maxf(out.longest_still,still*STEP)
		inc(out.timing,pet.state)
		if choose_now:
			out.decisions+=1
			var picked: String = pet.last_autonomous if (pet.state!="idle" or pet.scheduled.walk!=due or pet.scheduled.furniture!=old_furniture) else ""
			var why := reason(due,picked)
			inc(out.why,why)
			if why in ["path_rejected","no_destination"]:
				var rejected := {"at":snappedf(pet.clock,.1),"position":previous,"reason":why,"blocking":[]}
				if why=="path_rejected":
					rejected.goal = pet.desk_goal
					rejected.route_empty = pet.desktop_path(previous,pet.desk_goal).is_empty()
					for piece in desk.windows:
						if pet.desk_obstacle(piece).has_point(pet.desk_goal):
							rejected.blocking.append(piece)
				out.rejected.append(rejected)
			if not picked.is_empty():
				if not out.actions.is_empty() and out.actions.back()[1]==picked:
					out.repeat+=1
				out.actions.append([snappedf(pet.clock,.1),picked,pet.interaction_id,pet.state])
			if picked=="walk" and pet.state=="desk_travel":
				walk = trip_begin(previous)
			if picked=="furniture":
				visit = {"id":pet.interaction_id,"at":snappedf(pet.clock,.1),"reached":false,"stages":[],"path":0.0}
				out.visits.append(visit)
		if not walk.is_empty():
			trip_observe(walk,previous,foot)
			if pet.state!="desk_travel" or i==2999:
				trip_finish(walk,foot,pet.state=="desk_travel")
				out.walks.append(walk)
				walk = {}
		if not visit.is_empty():
			visit.path+=step
			if pet.state not in visit.stages:
				visit.stages.append(pet.state)
			if pet.state in ["desk_observe","desk_ball","desk_eat","desk_sleep"]:
				visit.reached = true
			if pet.state=="idle":
				visit = {}
	out.span = [bbox.size.x,bbox.size.y]
	out.foot = foot
	out.final = pet.state
	out.seconds = pet.clock
	out.counts = pet.activity_counts.duplicate()
	out.budget_seconds = pet.activity_seconds.duplicate()
	check(out.walks.size()==int(out.counts.get("walk",0)),actor+" all starts accounted for")
	if not restriction.is_empty():
		check(out.total_path==0.0,restriction+" no movement")
	return out

func record_native() -> void:
	reset_case("claude","screen","lively",false)
	var w: Window = app.companion_window
	var initial: Vector2i = w.position
	var origin: Vector2 = app.desktop_foot()
	var due: float = pet.scheduled.walk
	var t0 := Time.get_ticks_usec()
	var next_sample := 0.0
	var started := -1.0
	var stopped := -1.0
	var frames := []
	var records := []
	var peak := 0.0
	var native_frames := []
	var limit := 75.0
	var size := Vector2i(w.size.x+240,w.size.y+80)
	app.set_process(true)
	app.desktop_view.set_process(true)
	while true:
		await RenderingServer.frame_post_draw
		var s := (Time.get_ticks_usec()-t0)/1000000.0
		if s>limit or (stopped>=0.0 and s-stopped>=2.4):
			break
		if s<next_sample:
			continue
		next_sample = s+.065
		var delta := w.position-initial
		peak = maxf(peak,Vector2(delta).length())
		if started<0 and pet.state=="desk_travel":
			started = s
		if started>=0 and stopped<0 and pet.state=="idle":
			stopped = s
		var image := w.get_texture().get_image()
		if image==null or image.get_size()!=w.size:
			check(false,"bad local viewport")
			break
		image.convert(Image.FORMAT_RGBA8)
		var shot := Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
		shot.fill(Color("758a80"))
		shot.blend_rect(image,Rect2i(Vector2i.ZERO,w.size),Vector2i(120,40)+delta)
		frames.append(shot.save_png_to_buffer())
		var body: AnimatedSprite2D = pet.motion.body
		if body.animation==pet.walk_clip() and body.frame not in native_frames:
			native_frames.append(body.frame)
		records.append({"s":s,"state":pet.state,"delta":delta,"animation":body.animation,
			"frame":body.frame,"goal":pet.desk_goal})
	app.set_process(false)
	app.desktop_view.set_process(false)
	check(peak>=2 and stopped>started and native_frames.size()>1,"real native unforced gait observed")
	for i in frames.size():
		var file := FileAccess.open(output.path_join("frame%04d.png"%i),FileAccess.WRITE)
		check(file!=null and file.store_buffer(frames[i]),"write capture")
		file.close()
	result={"start":started,"stop":stopped,"peak":peak,"seed":KEY,"first_due":due,"origin":origin,
		"window":w.size,"work_area":desk.area,"frames":records,"walk_frames":native_frames}

# Separate diagnostic controls. The matrix above never forces a choice.
func eligible_probe() -> void:
	for id in pet.scheduled:
		pet.scheduled[id] = 0.0 if id=="walk" else INF
	pet.activity_seconds.explore = 0.0
	pet.remaining = 0.0
	tick(.05)

func compare_space(actor: String, policy: String) -> void:
	reset_case(actor,policy,"natural",false)
	var row := {"actor":actor,"range":policy,"safe_width":desk.area.size.x-app.companion_window.size.x,
		"starts":[],"attempts":0,"arrivals":0,"misses":[],"zones":[zone()],"best_x":0.0}
	while row.attempts<16 and row.arrivals<10:
		row.attempts+=1
		var start: Vector2 = app.desktop_foot()
		eligible_probe()
		if pet.state!="desk_travel":
			row.misses.append([row.attempts,pet.state,app.toast.text])
			continue
		var walk := trip_begin(start)
		var foot := start
		for i in 1800:
			var previous := foot
			tick(STEP)
			foot = app.desktop_foot()
			trip_observe(walk,previous,foot)
			if pet.state!="desk_travel":
				break
		trip_finish(walk,foot,pet.state=="desk_travel")
		row.starts.append(walk)
		if walk.status=="arrival":
			row.arrivals+=1
		for z in walk.zones:
			if z not in row.zones:
				row.zones.append(z)
		row.best_x = maxf(row.best_x,walk.horizontal)
		if pet.state=="desk_travel":
			break
	row.goal_met = row.zones.size()>=3 and row.best_x>row.safe_width/3.0 and row.arrivals==10
	spatial.append(row)

func gait_checks() -> void:
	var shop = app.model.cosmetic_shop
	var profile: Dictionary = app.model.state.profile
	for actor in ACTORS:
		var outfits: Array = [{}]
		for item in shop.items:
			if actor in item.get("targets",[]) and item.get("slot","") in ["skin","head","color","aura"]:
				if item.id not in profile.cosmetics.owned:
					profile.cosmetics.owned.append(item.id)
				outfits.append({item.slot:item.id})
		for outfit in outfits:
			var problem: String = shop.apply_outfit(profile,actor,outfit)
			if not problem.is_empty():
				gait.append({"actor":actor,"outfit":outfit,"status":"shop_rejected","reason":problem})
				continue
			reset_case(actor,"screen","natural",false)
			check(shop.outfit(profile,actor)==outfit,actor+" applied outfit")
			var start: Vector2 = app.desktop_foot()
			var row := {"actor":actor,"outfit":outfit,"can_walk":pet.can_walk(),"type":pet.config.move,
				"clip":pet.walk_clip(),"rate":pet.walk_rate(),"frames":[],"min_lift":INF,"max_lift":0.0}
			eligible_probe()
			var body: AnimatedSprite2D = pet.motion.body
			row.started = pet.state=="desk_travel"
			for f in 23:
				tick(.05)
				await process_frame
				if pet.state=="desk_travel" and start.distance_to(app.desktop_foot())>2:
					if body.is_playing() and body.animation==row.clip and body.frame not in row.frames:
						row.frames.append(body.frame)
					row.min_lift = minf(row.min_lift,pet.motion.lift)
					row.max_lift = maxf(row.max_lift,pet.motion.lift)
			if is_inf(row.min_lift):
				row.min_lift=0.0
			row.distance = start.distance_to(app.desktop_foot())
			row.status = "gait_disabled" if not row.can_walk else ("no_start" if not row.started else (
				"no_motion" if row.distance<2 else ("drift" if row.type=="float" and row.max_lift-row.min_lift>.01 else (
				"animated" if row.frames.size()>=2 else "no_animation"))))
			gait.append(row)
		shop.apply_outfit(profile,actor,{})

func simulate() -> void:
	for placed in [false,true]:
		for actor in ACTORS:
			for policy in ["nearby","screen"]:
				for activity in ["natural","lively"]:
					matrix.append(observe(actor,policy,activity,placed))
			await process_frame
	for stop in ["locked","fixed","reduced","mode","quiet"]:
		controls.append(observe("claude","fixed" if stop=="fixed" else "screen","quiet" if stop=="quiet" else "lively",false,stop))
	for actor in ACTORS:
		for policy in ["nearby","screen"]:
			compare_space(actor,policy)
	await gait_checks()
	check(matrix.size()==64 and gait.size()>=8 and spatial.size()==16,"full matrix")
	result = {"seed":KEY,"step":STEP,"work_area":BOX,"placements":PIECES,"matrix":matrix,
		"isolated_decisions":spatial,"settings":controls,"gait":gait}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size()<2:
		quit(2)
		return
	output = args[0].get_base_dir()
	var visible := DisplayServer.get_name()!="headless"
	if visible:
		root.unfocusable = true
		root.mode = Window.MODE_MINIMIZED
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	camp = app.model.state.camp
	settings = app.model.state.settings
	settings.pet_scale = 1.0
	settings.pet_fullscreen_hide = false
	settings.pet_locked = false
	settings.pet_mute = true
	settings.global_mute = true
	settings.reduced_motion = false
	settings.pet_range = "screen"
	for actor in ACTORS:
		if actor not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(actor)
	camp.pet_life.furniture.assign(PIECES.keys())
	if "bell_ball" not in camp.companion_affection.toys:
		camp.companion_affection.toys.append("bell_ball")
	app.switch_mode("pet",Vector2i(180,220))
	await process_frame
	await process_frame
	app.set_process(false)
	app.desktop_view.set_process(false)
	desk = app.desk_furniture
	pet = app.desktop_view.pet_life
	if visible:
		await record_native()
	else:
		await simulate()
	app.audio.stop_all()
	result.assertions = assertions
	result.failures = failures
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(result,"\t"))
	f.close()
	print("P09 ",assertions," checks; errors:",failures.slice(0,12)," matrix:",matrix.size()," gait:",gait.size())
	quit(0 if failures.is_empty() else 1)
