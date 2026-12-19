extends "res://tests/s5_campaign_test.gd"
## Plan via GRAIN_PAD_PROPOSAL. This changes only the isolated model's cached level,
## not a config file or the developer's campaign. Omit when checking deployed data.
const Pads = preload("res://scripts/garden_guard/s7_grain_pads.gd")
const Scene = preload("res://scenes/garden_guard/app.tscn")
const ANCHORS := ["G017","G054","G108","G207","G253"]
var candidates := {}
var cases_log := {}
var using_plan := true
var first_formation: Array = []
var profiles := {}
var scoring_route := {}
var samples_by_lane: Array = []
var broad_batch := false

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

func profile_for(m: RefCounted, id: String) -> void:
	if profiles.has(id):
		m.state.profile.assign(profiles[id].duplicate(true))
	else:
		super.profile_for(m,id)
	if using_plan and candidates.has(id):
		var official: Dictionary = m.campaign.level(id)
		var intended: Array = candidates[id].get(Pads.FIELD, [])
		if official.get(Pads.FIELD,[]) == intended:return
		var source: Dictionary = official.duplicate(true)
		source[Pads.FIELD] = intended.duplicate()
		m.campaign.cached_levels[id] = source

func warm_profiles(ids: Array) -> void:
	# Same progress buildup as the base harness, shared across fixtures without
	# sharing mutable profiles or seeding extra talents/stock.
	var ordered:=ids.duplicate()
	ordered.sort()
	var source:=Model.new()
	var previous: Array = []
	for id in ordered:
		var want: Array=source.campaign.predecessors(id)
		if previous!=want.slice(0,previous.size()):
			source=Model.new()
			previous=[]
		for key in want.slice(previous.size()):
			if not key in source.state.profile.cleared:
				source.state.profile.cleared.append(key)
				source.unlock_clear(key)
		source.state.profile.supply=0
		source.state.profile.talent_equipped=[]
		profiles[id]=source.state.profile.duplicate(true)
		previous=want

func score_pad(m: RefCounted, actor: String, pad: int) -> float:
	var b: Dictionary=m.state.battle
	if Pads.blocked(b,pad):return -100000.0
	var d: Dictionary=m.stats(actor)
	var p: Vector2=m.pad_position(pad)
	var radius := float(d.radius)
	if actor in ["healer","bell"]:
		var score:=0.0
		for g in b.guardians:
			if p.distance_to(m.pad_position(g.pad))<=radius:score+=1.0
		return score
	if not is_same(scoring_route,b.route):
		scoring_route=b.route
		samples_by_lane=[]
		for lane in m.map_data().paths.size():
			var length:float=m.path_length(lane)
			var sampled: Array = []
			for distance in range(0,int(length),24):
				var q:Vector2=m.enemy_position({"lane":lane,"distance":distance})
				sampled.append([q,.7+float(distance)/length])
			samples_by_lane.append(sampled)
	var nearby: Array = []
	for g in b.guardians:
		var current: Dictionary=m.stats(g.actor)
		if current.get("damage",0)>0:
			nearby.append([m.pad_position(g.pad),float(current.radius)])
	var scores: Array = []
	var total := 0.0
	for lane in samples_by_lane:
		var lane_score := 0.0
		for row in lane:
			var at: Vector2=row[0]
			if p.distance_to(at)>radius:continue
			var covered:=0.0
			for guard in nearby:
				if at.distance_to(guard[0])<=guard[1]:covered+=1.0
			lane_score+=float(row[1])/(1.0+covered*.9)
		total+=lane_score
		scores.append(lane_score)
	return total+float(scores.min())*.8

func open_at(id: String) -> RefCounted:
	var m := Model.new()
	profile_for(m,id)
	check(m.start_mission(false,id),"official mission opens "+id)
	return m

func roundtrip(m: RefCounted, tag: String) -> RefCounted:
	var store := Store.new()
	store.folder="user://grain_pads_rollout_"+tag+"_"+str(Time.get_ticks_usec())
	check(store.save(m.state),"isolated save "+tag+": "+store.error)
	var state: Variant=store.load_state()
	check(state is Dictionary,"isolated read "+tag+": "+store.error)
	var resumed := Model.new()
	resumed.state=state if state is Dictionary else m.state.duplicate(true)
	return resumed

func boundary_cases() -> void:
	var m=open_at("G017")
	var b:Dictionary=m.state.battle
	var p:Dictionary=m.state.profile
	var money:int=p.coins
	var grain:int=b.food
	check(Pads.sealed(b)==[2] and b.campaign_snapshot.level[Pads.FIELD]==[2],"first lesson has exactly one configured central raised pad")
	m.economy_persist=func():return false
	check(not Pads.buy(m,2).is_empty() and b.food==grain and Pads.blocked(b,2),"failed store changes neither seal nor grain")
	m.economy_persist=Callable()
	check(Pads.buy(m,2).is_empty() and Pads.sealed(b).is_empty() and b.food==grain-2 and p.coins==money,"two battle grain only")
	check(b.campaign_snapshot.level[Pads.FIELD]==[2],"opening seal does not change frozen layout")
	check(m.place("bigmouth",2),"opened central pad accepts placement")
	m=roundtrip(m,"revised")
	check(Pads.sealed(m.state.battle).is_empty() and m.state.battle.guardians[0].pad==2,"open pad and stationed defender survive disk")
	check(m.start_wave(),"start true wave for retry")
	m.state.battle.hp=0;m.tick()
	check(m.can_retry_wave() and m.retry_wave(),"defeat boundary resumes")
	check(Pads.sealed(m.state.battle)==[2] and m.state.battle.food==grain and m.state.profile.coins==money,"same-wave retry restores only wave resources")
	check(m.restart_campaign() and Pads.sealed(m.state.battle)==[2],"whole fresh revised replay recreates one configured seal")
	var invalid: Dictionary=m.state.battle.duplicate(true)
	invalid.grain_sealed_pads=[4]
	check(not Pads.valid(invalid),"revised save refuses seals outside frozen list")
	var loose: Dictionary=m.level().duplicate(true)
	loose[Pads.FIELD]=[2,2]
	check(not Pads.valid_level(loose),"invalid duplicate config rejected")
	loose[Pads.FIELD]=[2,90]
	check(not Pads.valid_level(loose),"out-of-bounds config rejected")
	loose[Pads.FIELD]=[2,4,9];loose.team_cap=10
	check(not Pads.valid_level(loose),"config cannot suppress full eligible roster")
	# Preserve pre-rollout G017 variants. Simulate the gameplay state from the
	# original 3-seal pilot and keep its snapshot independent of today's list.
	var old:=Model.new()
	super.profile_for(old,"G017")
	var historical: Dictionary=old.campaign.base_level("G017",3)
	if historical.is_empty():
		var raw: Dictionary=old.campaign.level("G017").duplicate(true)
		raw.erase(Pads.FIELD)
		historical=raw
	old.campaign.cached_levels["G017"]=historical
	check(old.start_mission(false,"G017"),"pilot G017 can start in isolated fixture")
	check(Pads.sealed(old.state.battle)==[2,4,9],"historical pilot has original three seals")
	check(Pads.buy(old,4).is_empty() and old.place("bigmouth",4),"historic run has an opened pad and deployed guardian")
	old=roundtrip(old,"old_partial")
	check(Pads.sealed(old.state.battle)==[2,9] and old.state.battle.guardians[0].pad==4,"old partially opened sortie and its guard retained")
	check(old.start_mission(false,"G017","",false,true) and Pads.sealed(old.state.battle)==[2,4,9],"legacy full replay sticks to original rules")
	old.state.battle.erase("grain_sealed_pads")
	old._remember_wave_start()
	old=roundtrip(old,"old_no_seals")
	check(old.start_mission(false,"G017","",false,true) and Pads.sealed(old.state.battle).is_empty(),"pre-pilot started campaign cannot acquire new seals")
	var plain=open_at("G016")
	check(Pads.sealed(plain.state.battle).is_empty(),"neighbor G016 remains unsealed")

func order_action(m: RefCounted) -> void:
	var b:Dictionary=m.state.battle
	var orders:Dictionary=b.get("mechanics",{}).get("orders",{})
	if orders.is_empty():return
	for index in b.plots.size():
		if m.can_ship_order(index):m.ship_order(index)
	if b.phase!="prep":return
	var assigned:=Dictionary()
	for i in b.plots.size():
		if b.plots[i]>=0:assigned[b.plot_crops[i]]=int(assigned.get(b.plot_crops[i],0))+1
	for i in b.plots.size():
		if b.plots[i]>=0:continue
		for crop in orders:
			if int(assigned.get(crop,0))>=m.order_remaining(crop):continue
			m.farm(i,false,crop)
			if b.plots[i]>=0:
				assigned[crop]=int(assigned.get(crop,0))+1
				break

func auto_spend(m: RefCounted, strategy: int) -> void:
	var b:Dictionary=m.state.battle
	order_action(m)
	if strategy>=4 and b.wave==0 and b.guardians.is_empty():
		var anchor_sets: Array=candidates.get(b.level,{}).get("free_anchor_plans",[])
		if anchor_sets.size()==2:
			for raw in anchor_sets[(strategy-4)%2]:
				var pad:=int(raw)
				if not Pads.blocked(b,pad):m.place("bigmouth",pad)
		if strategy>=6:
			# Explicitly vary physical staffing in the reserve strategy, not
			# the order of otherwise identical recruit operations.
			for plot in b.plots.size():
				if m.mature(plot):m.farm(plot)
			var actor := "longneck" if strategy==6 else "mushroom"
			if not m.can_recruit(actor):actor="healer"
			var best_pad := -1
			var best_score := -100000.0
			for pad in m.map_data().pads.size():
				if m.placement_error(actor,pad).is_empty():
					var score := score_pad(m,actor,pad)
					if best_pad<0 or score>best_score:
						best_pad=pad
						best_score=score
			if best_pad>=0:m.place(actor,best_pad)
	super.spend(m,3 if strategy>=4 else strategy)
	if b.wave==0:first_formation=physical_formation(b)

func physical_formation(b: Dictionary) -> Array:
	var result: Array=b.guardians.filter(func(g):return g.hp>0).map(func(g):return [g.actor,g.pad])
	result.sort_custom(func(a,c):return int(a[1])<int(c[1]))
	return result

func simulation(id: String, strategy: int, without_seals: bool = false) -> Dictionary:
	var m:=Model.new()
	profile_for(m,id)
	if not m.start_mission(false,id):return {"strategy":strategy,"outcome":"invalid","error":m.last_error}
	var b:Dictionary=m.state.battle
	if without_seals:b.grain_sealed_pads=[]
	var opening_wallet:int=m.state.profile.coins
	var waves:=0
	var visited := {}
	var formation_sequence: Array = []
	var beginning_seals:Array=Pads.sealed(b).duplicate()
	while b.phase=="prep" and not visited.has(b.wave):
		visited[b.wave]=true
		auto_spend(m,strategy)
		formation_sequence.append(physical_formation(b))
		if not m.start_wave():return {"strategy":strategy,"outcome":"invalid","error":m.last_error}
		var ticks:=0
		while b.phase=="battle" and ticks<10000:
			m.tick()
			ticks+=1
		if ticks>=10000:return {"strategy":strategy,"outcome":"invalid","error":"wave step bound"}
		waves+=1
		var count:=0
		while b.phase=="reward" and count<8:
			count+=1
			if not m.choose_upgrade(upgrade(m),b.reward_queue[0].source):break
		if b.phase=="goal":
			order_action(m)
			if b.get("mechanics",{}).get("orders",{}).is_empty():
				for i in b.plots.size():
					if m.mature(i):m.farm(i)
				m.complete_goal()
	if Pads.sealed(b)!=beginning_seals or m.HarvestWater.stock(m.state.profile)>0 or b.get("assist_used",false):
		return {"strategy":strategy,"outcome":"invalid","error":"test used a subsidy or purchased a pad"}
	if m.state.profile.coins<opening_wallet:return {"strategy":strategy,"outcome":"invalid","error":"test spent permanent money"}
	if not Store.new().valid(m.state):return {"strategy":strategy,"outcome":"invalid","error":"final save validation failed"}
	return {"strategy":strategy,"outcome":b.phase,"hp":b.hp,"leaks":b.leaks,"waves":waves,"shipped":b.goal.get("shipped",{}),"start_formation":first_formation,"wave_formations":formation_sequence}

func compare_case(id: String) -> void:
	var m:=Model.new()
	var entry: Dictionary=m.campaign.entries[id]
	var current_sha:=FileAccess.get_sha256(entry.path)
	var screening: Dictionary=candidates.get(id,{})
	if OS.get_environment("GRAIN_PAD_ENFORCE_SOURCE")=="1" and (screening.is_empty() or entry.revision!=int(screening.source_revision) or entry.path!=screening.source or current_sha!=screening.source_sha256):
		cases_log[id]={"skipped":"source or revision changed after preflight","tested_source_revision":entry.revision,"tested_source_sha256":current_sha}
		print(id," stale after preflight")
		return
	profile_for(m,id)
	if not m.start_mission(false,id):
		check(false,"official mission cannot open "+id+": "+m.last_error)
		cases_log[id]={"skipped":"actual mission entry failed","tested_source_revision":entry.revision,"tested_source_sha256":current_sha}
		return
	check(true,"official mission opens "+id)
	var level: Dictionary=m.level()
	var config: Array=level.get(Pads.FIELD,[])
	check(not config.is_empty() and Pads.sealed(m.state.battle)==config and Pads.valid(m.state.battle),"declared seals and saved snapshot match "+id)
	check(m.map_data().pads.size()-config.size()>=m.team_cap(),"free pad count supports original full roster "+id)
	var slots := []
	var lost := []
	var baseline := []
	var distinct := {}
	var strategies := [0,3] if id in ["G017","G207"] else ([4,5,6,7,3,0] if id in ["G039","G049"] else [4,5,3,0])
	for strategy in strategies:
		# Entire real waves, no active ability, supplies, talents or purchases.
		var result:=simulation(id,strategy)
		slots.append(result)
		if result.outcome=="victory":
			distinct[JSON.stringify(result.wave_formations)]=true
		else:
			lost.append(strategy)
		if distinct.size()>=2:break
	if not broad_batch or distinct.size()<2:
		for fail_strategy in lost:
			baseline.append(simulation(id,fail_strategy,true))
			if broad_batch and baseline.size()>=1:break
	check(distinct.size()>=2,"two distinct free clear formations "+id)
	cases_log[id]={"grain_pad_ids":config,"free_pads":m.map_data().pads.size()-config.size(),"formal_snapshot":m.campaign.base_level(id).get(Pads.FIELD,[])==config,"tested_source_revision":entry.revision,"tested_source_sha256":current_sha,"no_purchase_wins":distinct.size(),"simulations":slots,"unsealed_loss_controls":baseline}
	print(id," ",JSON.stringify(cases_log[id]))

func frames(n: int) -> void:
	for i in n:await process_frame

func ui_case(dir: String) -> void:
	var app:Node=Scene.instantiate()
	app.boss_key=NoKeys.new();app.typing_input=NoTyping.new();root.add_child(app)
	await frames(15)
	app.model.state.settings.tutorial=false
	app.model.state.settings.reduced_motion=true
	profile_for(app.model,"G017")
	app.close_modal();app.new_mission(false,"G017");await frames(7)
	var v=app.main_view
	check(app.store.folder=="user://test_garden_guard_s5" and Pads.sealed(app.model.state.battle)==[2],"real player G017 opens exactly one seal")
	check(v.hint.text.contains("叶芽木签") and v.hint.text.contains("蓝色草垫"),"first prep dock teaches that purchasing is optional")
	app.model.state.settings.large_text=true
	app.main_size=Vector2i(960,540);root.size=app.main_size;app.refresh_text_size();await frames(8)
	app.clear_notice()
	await frames(3)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dir.path_join("G017-one-leaf-sign-960x540.png"))==OK,"captured 960 teaching sign")
	app.queue_free()
	await frames(4)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(1);return
	var plan_path:=OS.get_environment("GRAIN_PAD_PROPOSAL")
	if not plan_path.is_empty():
		var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(plan_path))
		if not parsed is Dictionary or not parsed.get("eligible") is Array:
			check(false,"cannot read isolated proposal");quit(1);return
		for row in parsed.eligible:
			row[Pads.FIELD]=row[Pads.FIELD].map(func(x):return int(x))
			candidates[row.id]=row
	var selection:=OS.get_environment("GRAIN_PAD_IDS").strip_edges()
	var ids:Array=Array(selection.split(",",false)) if not selection.is_empty() else ANCHORS
	if selection=="all":
		ids=candidates.keys()
		ids.sort()
	var prior:=OS.get_environment("GRAIN_PAD_PRIOR")
	if not prior.is_empty():
		var done: Variant=JSON.parse_string(FileAccess.get_file_as_string(prior))
		if done is Dictionary and done.get("cases") is Dictionary:
			ids=ids.filter(func(id):return not done.cases.has(id))
	var budget:=int(OS.get_environment("GRAIN_PAD_BUDGET_SECONDS"))
	var opened:=Time.get_ticks_msec()
	broad_batch=ids.size()>8
	warm_profiles(ids)
	if "G017" in ids:boundary_cases()
	for id in ids:
		if budget>0 and not cases_log.is_empty() and Time.get_ticks_msec()-opened>=budget*1000:break
		compare_case(id)
		var partial:=FileAccess.open(args[0]+".partial",FileAccess.WRITE)
		if partial != null:
			partial.store_string(JSON.stringify({"complete":false,"cases":cases_log,"assertions":assertions,"failures":failures},"\t"))
			partial.close()
	if "G017" in ids and DisplayServer.get_name()!="headless":
		await ui_case(args[0].get_base_dir())
	var report={"complete":cases_log.size()==ids.size(),"assertions":assertions,"failures":failures,"cases":cases_log,"isolated_catalog_plan":not plan_path.is_empty()}
	var f:=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print("assertions=",assertions," failures=",failures)
	quit(0 if failures.is_empty() else 1)
