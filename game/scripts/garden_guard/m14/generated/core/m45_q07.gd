extends RefCounted

## Isolated G201 -> generated convoy adapter. Formal files untouched.
## Supports BOTH legacy 7-stop (v3.1) AND Trial v4 7-wave 4-segment (drive W1/3/5/7, hold W2/4/6).
const Rules=preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const W:=[22,35,39,24,45,53,60]
const Effective=preload("res://scripts/garden_guard/m14/generated/core/m45_effective.gd")

static func _is_v4_four_seg(special:Dictionary)->bool:
	return str(special.get("schedule_mode",""))=="seven_waves_four_segments"

static func prepare(stage:Dictionary,spec:Dictionary,_opt:Dictionary,special:Dictionary)->String:
	if special.get("kind","")!="escort" or stage.get("goal","")!="escort" or not stage.get("mechanics",{}).has("escort"):
		return "Q07 missing original native escort mechanics"
	var cfg:Dictionary=stage.mechanics.escort
	var rows:Array=special.get("stations",[])
	var native_road:Array=spec.get("P",[])
	var lane:int=special.get("lane",-1)
	var extended:bool=true and special.get("m9_extended_escort",false) and special.get("m9_schedule_mode","")=="variable_waves_four_drives"
	if lane!=0 or native_road.size()!=2 or (stage.waves.size()<7 if extended else stage.waves.size()!=7):
		return "Q07 native route or wave count mismatch"
	var points:Array=Routes.expand(native_road[lane]);var length:float=float(points.size()-1)*56.0
	if _is_v4_four_seg(special):
		var plan:Array=special.get("wave_plan",[])
		if cfg.hp!=14 or cfg.speed!=58 or rows.size()!=4 or plan.size()!=(stage.waves.size() if extended else 7):
			return "Q07 v4 4-segment station or wave_plan count mismatch"
		var next_stops:Array=[];var previous:=0.0
		for si in rows.size():
			var a:Dictionary=rows[si]
			var dist:float=float(a.distance_px);var index:int=roundi(dist/56.0)
			if index>=points.size() or index<0 or int(a.get("index",-1))!=si:return "Q07 v4 illegal station index"
			if not is_equal_approx(dist,float(index)*56.0) or not is_equal_approx(float(a.progress),dist/length) or dist-previous<112.0:
				return "Q07 v4 station geometry mismatch"
			var p:Array=points[index]
			if int(a.cell)!=int(p[1])*15+int(p[0]):return "Q07 v4 station not on actual traversed road"
			next_stops.append({"progress":float(a.progress),"wait_ticks":int(a.wait_ticks),"name":str(a.name)})
			previous=dist
		if not is_equal_approx(previous,length):return "Q07 v4 terminal unload must end at real route end"
		if extended:
			var drives:=0
			var cursor:=0.0
			for wi:int in plan.size():
				var step:Dictionary=plan[wi]
				var ix:int=int(step.get("station_index",-1))
				var mode:String=str(step.get("mode",""))
				if int(step.get("wave",-1))!=wi+1 or ix<0 or ix>=4 or not is_equal_approx(float(step.get("from_progress",-1)),cursor):return "M9 escort non-contiguous real schedule"
				var destination:float=float(next_stops[ix].progress)
				if not is_equal_approx(float(step.get("to_progress",-1)),destination) or int(step.get("wait_ticks",0))<=0 or int(step.get("depart_delay_ticks",0))<0:return "M9 escort illegal station timing"
				if mode=="drive":
					if ix!=drives or destination<=cursor:return "M9 escort repeated or reversed drive"
					drives+=1
					cursor=destination
				elif mode=="hold":
					if drives<1 or ix!=drives-1 or not is_equal_approx(cursor,destination):return "M9 escort hold is not the current stop"
				else:return "M9 escort invalid movement mode"
			if drives!=4 or plan[-1].mode!="drive" or not is_equal_approx(cursor,1.0):return "M9 escort must reach final station on the fourth drive"
			cfg.m9_extended_escort=true
			cfg.m9_schedule_mode=special.m9_schedule_mode
		cfg.lane=lane
		cfg.stops=next_stops
		cfg.schedule_mode="seven_waves_four_segments"
		cfg.wave_plan=plan.duplicate(true)
		stage.mechanics.briefing="运菜车走四段七波：单波启程进站，双波就地驻守补给，第 7 波冲刺入仓。注意 3 秒伏击预警，提前在下一段路旁布防。"
		if extended:stage.mechanics.briefing="运菜车全程四段、共%d波。停站时驻守补给，末波冲刺入仓。注意3秒伏击预警，提前在下一段路旁布防。"%plan.size()
		stage.strategy_hint=stage.mechanics.briefing
		for wi in plan.size():
			stage.waves[wi].name=str(plan[wi].get("label" if extended else "name","第%d波"%(wi+1)))
		return ""
	# Legacy 7-stop validation path (100% preserved)
	if cfg.hp!=14 or cfg.speed!=58 or rows.size()!=7:return "Q07 native settings or stage count mismatch"
	var next_stops:Array=[];var previous:=0.0
	for wi in rows.size():
		var a:Dictionary=rows[wi]
		var dist:float=float(a.distance_px);var index:int=roundi(dist/56.)
		if index>=points.size() or index<0 or int(a.get("index",-1))!=wi:return "Q07 illegal station index"
		if not is_equal_approx(dist,float(index)*56.) or not is_equal_approx(float(a.progress),dist/length) or dist-previous<112. or int(a.wait_ticks)!=int(W[wi]):
			return "Q07 station geometry or authored timing mismatch"
		var p:Array=points[index]
		if int(a.cell)!=int(p[1])*15+int(p[0]):return "Q07 station not on actual traversed road"
		next_stops.append({"progress":float(a.progress),"wait_ticks":int(a.wait_ticks),"name":str(a.name)})
		previous=dist
	if not is_equal_approx(previous,length):return "Q07 terminal unload must end at real route end"
	cfg.lane=lane;cfg.stops=next_stops
	stage.mechanics.briefing="运菜车走七站。提前布防，优先保护下一站；伏击预警后处理追兵，终仓也要守。"
	stage.strategy_hint=stage.mechanics.briefing
	for i in rows.size():stage.waves[i].name=str(rows[i].name)
	return ""

static func finish(_stage:Dictionary,_layout:Dictionary,_special:Dictionary)->String:return "非主线护送适配器"

static func along(points:Array,d:float)->Vector2:
	var i:=mini(floori(d/56.0),points.size()-2)
	var a:Array=points[i]
	var b:Array=points[i+1]
	return Vector2(a[0],a[1]).lerp(Vector2(b[0],b[1]),d/56.0-i)*56.0

static func landing(points:Array,car:float,length:float,prior:Array[float])->float:
	var origin:=along(points,car)
	var safety:Dictionary=Effective.policy().escort
	for gap in (safety.first_lane_offsets if prior.is_empty() else safety.next_lane_offsets):
		var d:=car+float(gap)
		if d<length*float(safety.progress_window[0]) or d>length*float(safety.progress_window[1]):continue
		var pos:=along(points,d)
		if origin.distance_to(pos)<float(safety.min_cart_world_px):continue
		if prior.any(func(old):return along(points,old).distance_to(pos)<float(safety.min_adjacent_spawn_world_px)):continue
		return d
	return -1.0
