extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Gate=preload("res://scripts/garden_guard/s7_sluice.gd")
const SceneTheme=preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Growth=preload("res://scripts/garden_guard/s7_growth_profiles.gd")
var checks:=0
var failures:Array=[]
var data:Dictionary={}
var draft:Dictionary={}
var prototype:=false
var flight_max:=0.0
func _initialize()->void:run.call_deferred()
func ck(ok:bool, msg:String)->void:
	checks+=1
	if not ok:failures.append(msg);push_error(msg)
func make(id:String, growth:String="",use_draft:bool=true):
	var m=Model.new()
	var pred:Array=m.campaign.predecessors(id)
	m.state.profile.cleared.assign(pred)
	m.install_campaign_recruits(m.state.profile)
	if not growth.is_empty():Growth.install(m,growth,pred.size(),[])
	if use_draft and draft.has(id):m.campaign.overrides[id]=m.normalize(draft[id])
	if not m.start_mission(false,id):ck(false,id+" stage start "+m.last_error);return null
	if use_draft and draft.has(id):m.state.battle.sluice_auto=2
	return m
func point_samples(m,b:Dictionary,side:int)->PackedVector2Array:
	var points:=PackedVector2Array()
	if not Gate.automatic(b):
		for lane in b.route.lanes.size():
			if lane%2!=side:continue
			for d in range(45,int(m.path_length(lane))-40,28):
				points.append(m.enemy_position({"lane":lane,"distance":d}))
		return points
	for d in range(int(Gate.fork_distance(b,0)),int(m.path_length(side*2))-60,28):
		points.append(m.enemy_position({"lane":side*2,"distance":d}))
	return points
func coverage(p:Vector2, lane:PackedVector2Array, radius:float)->float:
	var total:=0.0
	for q in lane:
		var d:=p.distance_to(q)
		if d<=radius:total+=1.0+(1.0-d/radius)*.2
	return total
func prepare(m,b:Dictionary,style:int)->Array:
	# deterministic placement searches, not free spawns or forced damage
	var lanes:=[point_samples(m,b,0),point_samples(m,b,1)]
	var picked:Array=[]
	var used:={}
	var wishlist: Array = [
		["longneck",1.7,.25],["bigmouth",.7,1.0],["mushroom",.35,1.90],
		["longneck",1.2,.55],["healer",.8,.9],["mushroom",.6,1.55],
		["bigmouth",.95,.6],["longneck",.8,.85],["bell",.65,.85],
	] if style==0 else [
		["mushroom",.25,1.90],["bigmouth",1.1,.8],["longneck",1.65,.3],
		["mushroom",.6,1.50],["healer",1.0,1.0],["longneck",.9,.8],
		["bigmouth",.65,.95],["healer",.8,.8],["mushroom",1.05,1.05],
	]
	if style==2:
		wishlist=[["longneck",1.08,.94],["mushroom",.70,1.30],["bigmouth",.79,1.04],
			["longneck",.99,.96],["healer",1.0,1.0],["mushroom",.85,1.15],
			["bigmouth",1.15,.85],["bell",.9,1.0],["longneck",1.15,.95]]
	elif style==3:
		wishlist=[["bigmouth",1.0,.97],["longneck",1.10,.95],["mushroom",.40,1.65],
			["healer",.97,1.03],["longneck",1.44,.70],["mushroom",.60,1.30],
			["bigmouth",.75,1.20],["healer",.85,1.12],["mushroom",.9,1.2]]
	for wish in wishlist:
		var actor: String=wish[0]
		var stats:Dictionary=m.stats(actor)
		var radius:float=stats.get("radius",80.0)
		var best_score:=-100.0
		var best:=-1
		for pad in b.route.pads.size():
			if pad in used:continue
			var p:Vector2=m.pad_position(pad)
			var north:=coverage(p,lanes[0],radius)
			var south:=coverage(p,lanes[1],radius)
			if north+south<=0.01:continue
			var score:float=north*float(wish[1])+south*float(wish[2])
			if actor=="healer":
				for peer in picked:
					var gap:float=p.distance_to(m.pad_position(peer[1]))
					if gap<=radius:score+=4.0
			if actor=="bigmouth":
				score+=p.x*.006
				if north>0.1 and south>0.1:score+=3.0
			if actor=="mushroom":
				var pool:=Gate.fork_point(b)+Vector2(55,50) if Gate.automatic(b) else Vector2(722,315)
				if b.route.wetland_cells.size()==2:
					var xy:Array=b.route.wetland_cells[0]
					pool=Vector2(60+56*xy[0],88+56*xy[1])
				score+=maxf(0.0,.9-p.distance_to(pool)/180.0)*3.0
			for peer in picked:
				if peer[0]==actor:score-=maxf(0.0,2.0-p.distance_to(m.pad_position(peer[1]))/70.0)
			if score>best_score:best_score=score;best=pad
		if best!=-1:used[best]=true;picked.append([actor,best])
	return picked
func simulate(id:String,style:int,growth:String="",use_draft:bool=true)->Dictionary:
	var m=make(id,growth,use_draft)
	if m==null:return {}
	var b:Dictionary=m.state.battle
	var plan:=prepare(m,b,style)
	var left:=0;var loop:=0;var time:=0;var peak:=0;var cast_count:=0
	var real:Array=[]
	while b.phase not in ["victory","defeat"] and loop<9000:
		loop+=1
		match b.phase:
			"prep":
				for j in b.plots.size():
					if m.mature(j):m.farm(j)
					if b.plots[j]<0:m.farm(j)
				for p in plan:
					if m.place(p[0],p[1]):real.append(p)
				if not m.start_wave():break
			"reward":
				if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
			"battle":
				m.tick();time+=1;peak=maxi(peak,b.enemies.size())
				if b.wave!=left:left=int(b.wave)
				for ev in m.events:
					if ev.get("kind")=="mushroom_attack":cast_count+=1
			_:break
	return {"phase":b.phase,"warehouse_hp":b.hp,"w":b.wave,"ticks":time,"peak_total":peak,
		"mushroom_casts":cast_count,"actors":b.report.actors,"plan":plan,"deployed":real,"growth":growth,"style":style}
func set_wave(m,b:Dictionary,wi:int)->void:
	b.wave=wi;b.grown_waves=[]
	for j in wi:b.grown_waves.append(j)
	var pad:=0
	for i in b.route.pads.size():
		if m.pad_position(i).x>m.pad_position(pad).x:pad=i
	# A genuinely eligible biter lives at the far rear, not on either side of the dam.
	m.place("bigmouth",pad)
	m._remember_wave_start()
func flight(id:String,wi:int)->Dictionary:
	var m=make(id)
	if m==null:return {}
	var b:Dictionary=m.state.battle
	set_wave(m,b,wi)
	if not m.start_wave():ck(false,id+" cannot run validation wave "+str(wi+1));return {}
	var prior:={}
	var ledger:Array=[]
	var motion:=0.0
	var stuck:=0
	var wrong:=0
	var origin:=[0,0]
	var crowd:=0
	var dam:=Gate.fork_point(b)
	var actual_phase:Dictionary=Gate.schedule(b)
	var has_switch:=actual_phase.has("switch_tick")
	var slot:=int(actual_phase.get("switch_tick",1100))
	for _i in 1450:
		if b.phase!="battle":break
		var option:=Gate.destination(b)
		m.tick()
		var carry:={}
		var caught:=0
		for e in b.enemies:
			var point: Vector2=m.enemy_position(e)
			var lane:=int(e.lane)
			var source:=lane%2
			if point.distance_to(dam)<30:caught+=1
			if not prior.has(e.id):
				if float(e.distance)<10:origin[source]+=1
			else:
				var last:Array=prior[e.id]
				if e.sluice_committed and not last[1]:
					ledger.append({"id":e.id,"enemy":e.actor,"source":source,"branch":floori(lane/2.0),"tick":int(b.tick)-1})
					wrong+=0 if floori(lane/2.0)==option else 1
					motion=maxf(motion,point.distance_to(last[0]))
				elif e.sluice_committed and last[1]:
					wrong+=0 if lane==last[2] else 1
					if b.tick>slot and floori(lane/2.0)==int(actual_phase.open):stuck+=1
			carry[e.id]=[point,e.sluice_committed,lane]
		prior=carry
		crowd=maxi(crowd,caught)
		if b.tick>=slot+510 and has_switch:break
	var votes:=[ [0,0],[0,0] ]
	for row in ledger:votes[0 if row.tick<slot else 1][row.source]+=1
	ck(wrong==0 and motion<5.0,id+" trajectory crosses dam continuously")
	ck(origin[0]>0 and origin[1]>0,id+" each real entrance creates enemies")
	var peak_window:=0
	for row in ledger:
		var begin:int=row.tick
		peak_window=maxi(peak_window,ledger.filter(func(q):return q.tick>=begin and q.tick<=begin+8).size())
	if has_switch:
		ck(votes[0][0]>0 and votes[0][1]>0 and votes[1][0]>0 and votes[1][1]>0 and stuck>0,id+" switched wave captures both arrivals from each origin")
	flight_max=maxf(flight_max,motion)
	return {"peak_near_dam_30px":crowd,"arrivals_in_point4s_peak":peak_window,"ledger":ledger,"counts":votes,
			"continued_pre_switch_steps":stuck,"largest_cross_step_px":motion,"switch_tick":slot,"switched":has_switch,"wave":wi+1}
func formal_saved(id:String)->void:
	var m=make(id)
	if m==null:return
	var b:Dictionary=m.state.battle
	var wi:=0
	for i in b.balance_level.sluice_waves.size():
		if b.balance_level.sluice_waves[i].has("switch_tick"):wi=i
	set_wave(m,b,wi)
	if not m.start_wave():return
	for j in range(int(Gate.schedule(b).switch_tick)+55):m.tick()
	var store=Store.new();store.folder="user://sluice-batch-"+id
	ck(store.save(m.state),id+" save routed late wave: "+store.error)
	var disk=store.load_state()
	if disk is Dictionary:
		var resumed=Model.new();resumed.state=resumed.migrate(disk)
		ck(Gate.destination(resumed.state.battle)==Gate.destination(b) and resumed.state.battle.tick==b.tick
			and b.enemies.map(func(e):return [e.lane,e.sluice_committed])==resumed.state.battle.enemies.map(func(e):return [e.lane,e.sluice_committed]),id+" reload gate and old committed paths")
	else:ck(false,id+" cannot load routed save")
	if b.phase=="battle":b.hp=0;m.tick()
	ck(m.can_retry_wave() and m.retry_wave() and int(m.state.battle.wave)==wi and m.state.battle.phase=="prep",id+" deterministic wave restart")
func old_g124()->void:
	# Construct a real r3 battle from its own archived shipped source, without
	# borrowing any r4 fields, route, reports, or compiled battle data.
	var m=Model.new()
	var old:Dictionary=m.campaign.base_level("G124",3)
	ck(not old.is_empty() and not old.has("sluice_revision"),"G124 prior authored source archive present")
	if old.is_empty():return
	m.state.profile.cleared.assign(m.campaign.predecessors("G124"))
	m.install_campaign_recruits(m.state.profile)
	m.campaign.overrides["G124"]=old
	var started:bool=m.start_mission(false,"G124")
	m.campaign.overrides.erase("G124")
	ck(started and m.state.battle.campaign_snapshot.level.content_revision==3 and not Gate.automatic(m.state.battle),"old battle is built directly with r3, not relabelled r4")
	if not started:return
	ck(m.place("bigmouth",0) and m.start_wave(),"legacy G124 normal combat")
	for i in 30:m.tick()
	var store=Store.new();store.folder="user://sluice-batch-g124-r3"
	var wrote:bool=store.save(m.state)
	ck(wrote,"legacy G124 saved midwave: "+store.error)
	var saved=store.load_state()
	if not saved is Dictionary:
		ck(false,"legacy G124 load yielded no state")
		return
	m.state=m.migrate(saved)
	ck(not Gate.automatic(m.state.battle) and m.state.battle.phase=="battle" and m.state.battle.tick==30 and m.state.battle.campaign_snapshot.level.content_revision==3,"legacy G124 remains ordinary when resumed")
	ck(m.start_mission(false,"G124","",false,true) and not Gate.automatic(m.state.battle) and m.state.battle.campaign_snapshot.level.content_revision==3,"legacy G124 retry remains r3")
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args:quit(2);return
	var ids: PackedStringArray=PackedStringArray(["G124"])
	var published_only: bool="--published-checks-only" in args
	if args.size()>2:ids=String(args[1]).split(",")
	if args.size()>3 and String(args[2]).ends_with(".json"):
		var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
		if raw is Dictionary:draft=raw
	for id in ids:
		print("Sluice candidate beginning ",id)
		var m=make(id)
		if m==null:continue
		var b:Dictionary=m.state.battle
		if id=="G176" and draft.has(id):
			# Explicit unapproved replacement evaluated in a scratch harness only.
			ck(not Gate.allowed_auto(b.balance_level),id+" alternate is not live-listed during the scratch trial")
		else:
			ck(Gate.automatic(b) and Gate.valid_level(b.balance_level,b.balance_level.recipe.variants[0].paths),id+" geometry and authored switch")
		var report:={"region":SceneTheme.region_for_level(m.campaign,id),"flights":[],"sim":[]}
		data[id]=report
		for i in b.balance_level.sluice_waves.size():
			if b.balance_level.sluice_waves[i].has("switch_tick") or id=="G138" and i==1 or id in ["G138","G194","G222"] and i==3:
				report.flights.append(flight(id,i))
		if published_only and not draft.has(id):
			formal_saved(id)
			print("Sluice stored installed release ",id)
			continue
		for i in 2:report.sim.append(simulate(id,i))
		var compare_current: bool=draft.get("__compare_baseline__",false) and draft.has(id)
		if compare_current:
			report.base_zero=[]
			for i in 2:report.base_zero.append(simulate(id,i,"",false))
			if not report.base_zero.any(func(x):return x.get("phase")=="victory"):
				report.base_normal=[]
				for i in 2:report.base_normal.append(simulate(id,i,"C",false))
			if report.sim.filter(func(x):return x.get("phase")=="victory").size()<2:
				for i in [2,3]:report.sim.append(simulate(id,i))
		if not report.sim.any(func(x):return x.get("phase")=="victory") or compare_current:
			report.sim.append(simulate(id,0,"C"));report.sim.append(simulate(id,1,"C"))
		ck(report.sim.any(func(x):return x.get("phase")=="victory"),id+" at least one viable fallback without extra purchases or input")
		if not draft.has(id):formal_saved(id)
		print("Sluice candidate end ",id,"  ",report.sim.map(func(x):return [x.get("phase"),x.get("warehouse_hp"),x.get("growth")]))
	if "G124" in ids and not draft.has("G124"):old_g124()
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"cases":data,"max_cross_step_px":flight_max,"draft":not draft.is_empty()},"  "));f.close()
	print("SLUICE PHASE2 ",checks," ",failures);quit(0 if failures.is_empty() else 1)
