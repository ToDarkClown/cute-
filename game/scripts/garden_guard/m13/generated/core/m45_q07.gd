extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m45_q07.gd
## Isolated G201 -> generated convoy adapter. Formal files untouched.
## Supports BOTH legacy 7-stop (v3.1) AND Trial v4 7-wave 4-segment (drive W1/3/5/7, hold W2/4/6).
const Rules=preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const W:=[22,35,39,24,45,53,60]
const Effective=preload("res://scripts/garden_guard/m13/generated/core/m45_effective.gd")

static func _is_v4_four_seg(special:Dictionary)->bool:
	return str(special.get("schedule_mode",""))=="seven_waves_four_segments"

static func prepare(stage:Dictionary,spec:Dictionary,_opt:Dictionary,special:Dictionary)->String:
	if special.get("kind","")!="escort" or stage.get("goal","")!="escort" or not stage.get("mechanics",{}).has("escort"):
		return "Q07 missing original native escort mechanics"
	var cfg:Dictionary=stage.mechanics.escort
	var rows:Array=special.get("stations",[])
	var native_road:Array=spec.get("P",[])
	var lane:int=special.get("lane",-1)
	var extended:bool="--m9" in OS.get_cmdline_user_args() and special.get("m9_extended_escort",false) and special.get("m9_schedule_mode","")=="variable_waves_four_drives"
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

static func finish(stage:Dictionary,layout:Dictionary,special:Dictionary)->String:
	var cfg:Dictionary=stage.mechanics.escort
	var points:Array=Routes.expand(layout.paths[0])
	var length:float=float(points.size()-1)*56.
	var expected:Array=special.get("ambushes",[])
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m45_reference/Q07.json"))
	if not raw is Dictionary or raw.waves.size()!=7:return "Q07 actual origin reference missing"
	if _is_v4_four_seg(special):
		if cfg.stops.size()!=4 or cfg.get("wave_plan",[]).size()!=7 or layout.paths.size()!=2 or stage.waves.size()!=7:
			return "Q07 v4 missing 4-segment two-route topology"
		var seen:Array=[]
		for wi in stage.waves.size():
			var w:Dictionary=stage.waves[wi];var src:Array=raw.waves[wi].spawns
			if w.spawns.size()<15 or w.spawns.size()!=src.size():return "Q07 v4 real monster inventory count mismatch"
			var matched:Array=[]
			for row:Dictionary in w.spawns:
				if row.get("cart_hunter",false) and int(row.lane)!=int(cfg.lane):return "Q07 v4 hunter off route"
				if not row.has("ambush_progress"):continue
				var match_idx:=-1
				for j in expected.size():
					var event:Dictionary=expected[j]
					if j in seen or int(event.wave)!=wi+1 or int(event.at_tick)!=int(row.at_tick) or str(event.enemy)!=str(row.enemy):continue
					if not is_equal_approx(float(event.progress),float(row.ambush_progress)):continue
					match_idx=j;break
				if match_idx<0:return "Q07 v4 unmatched safe ambush receipt"
				var event:Dictionary=expected[match_idx]
				var idx:int=int(event.source_index)
				if idx in matched or idx<0 or idx>=src.size() or not src[idx].has("ambush_progress") or str(src[idx].enemy)!=str(row.enemy) or int(src[idx].at_tick)!=int(row.at_tick):
					return "Q07 v4 ambush source lost or duplicated"
				if int(event.warning_tick)!=int(row.at_tick)-int(Effective.policy().escort.warning_ticks):
					return "Q07 v4 3-second warning not preserved"
				var spawn_d:float=float(row.ambush_progress)*length
				if spawn_d<0.0 or spawn_d>length+0.5:return "Q07 v4 ambush distance out of bounds"
				seen.append(match_idx);matched.append(idx)
			var nr:int=src.filter(func(r):return r.has("ambush_progress")).size()
			if nr!=matched.size():return "Q07 v4 missing original ambush events"
		if seen.size()!=expected.size():return "Q07 v4 incomplete ambush proof"
		layout["escort_stations"]=special.stations.duplicate(true)
		layout["escort_wave_plan"]=special.wave_plan.duplicate(true)
		return ""
	# Legacy 7-stop finish path (100% preserved)
	var invalid:String=Rules.validate(stage)
	if not invalid.is_empty():return invalid
	if cfg.stops.size()!=7 or layout.paths.size()!=2 or stage.waves.size()!=7:return "Q07 missing seven-stop two-route topology"
	var seen:Array=[]
	var claimed_cues:Array=[]
	for wi in stage.waves.size():
		var w:Dictionary=stage.waves[wi];var src:Array=raw.waves[wi].spawns
		if w.spawns.size()<15 or w.spawns.size()!=src.size():return "Q07 real monster inventory count mismatch"
		var previous:float=0.0 if wi==0 else float(cfg.stops[wi-1].progress)
		var target:float=float(cfg.stops[wi].progress)
		var matched:Array=[]
		var landings:Array[float]=[]
		for row:Dictionary in w.spawns:
			if row.get("cart_hunter",false) and int(row.lane)!=int(cfg.lane):return "Q07 hunter off route"
			if not row.has("ambush_progress"):continue
			var match_idx:=-1
			for j in expected.size():
				var event:Dictionary=expected[j]
				if j in seen or int(event.wave)!=wi+1 or int(event.at_tick)!=int(row.at_tick) or str(event.enemy)!=str(row.enemy) or not is_equal_approx(float(event.progress),float(row.ambush_progress)):continue
				match_idx=j;break
			if match_idx<0:return "Q07 unmatched native ambush receipt"
			var event:Dictionary=expected[match_idx]
			var idx:int=int(event.source_index)
			if idx in matched or idx<0 or idx>=src.size() or not src[idx].has("ambush_progress") or str(src[idx].enemy)!=str(row.enemy) or int(src[idx].at_tick)!=int(row.at_tick):
				return "Q07 ambush source lost or duplicated"
			if int(event.warning_tick)!=int(row.at_tick)-int(Effective.policy().escort.warning_ticks) or not is_equal_approx(float(src[idx].ambush_progress),float(event.source_progress)):
				return "Q07 original ambush warning not preserved"
			if not is_equal_approx(float(event.distance_px),float(row.ambush_progress)*length) or not (previous<float(row.ambush_progress) and float(row.ambush_progress)<target):
				return "Q07 remapped ambush outside real station segment"
			var car:=minf(target*length,previous*length+float(row.at_tick)*float(cfg.speed)*0.05)
			var spawn:=landing(points,car,length,landings)
			if spawn<0:return "Q07 no safe local ambush"
			landings.append(spawn)
			row.ambush_progress=spawn/length
			var cell:Array=points[roundi(spawn/56.0)]
			event.cell=int(cell[1])*15+int(cell[0])
			for mark:Dictionary in special.markers:
				if mark.id=="ambush-%d-%d"%[wi+1,idx]:
					mark.cell=event.cell
					mark.progress=row.ambush_progress
			var cue_found:=false
			for ci in special.events.size():
				if ci in claimed_cues:continue
				var cue:Dictionary=special.events[ci]
				if cue.kind!="ambush" or cue.wave!=wi+1 or cue.tick!=row.at_tick:continue
				if cue.has("source_index"):
					if int(cue.source_index)!=idx:continue
				elif not is_equal_approx(float(cue.progress),float(event.progress)):continue
				cue.cell=event.cell;cue.progress=row.ambush_progress
				cue.source_index=idx;cue.enemy=event.enemy
				claimed_cues.append(ci);cue_found=true
				break
			if not cue_found:return "escort ambush cue missing or duplicated"
			event.distance_px=spawn
			event.progress=row.ambush_progress
			seen.append(match_idx);matched.append(idx)
		var nr:int=src.filter(func(r):return r.has("ambush_progress")).size()
		if nr!=matched.size():return "Q07 missing original ambush events"
	if seen.size()!=expected.size():return "Q07 incomplete ambush proof"
	layout["escort_stations"]=special.stations.duplicate(true)
	return Rules.validate(stage)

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
