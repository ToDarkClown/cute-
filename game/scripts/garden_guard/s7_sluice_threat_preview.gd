extends RefCounted
## Board-space range preview only. Routing, range and the one-time fork commit come from combat.
const Gate=preload("res://scripts/garden_guard/s7_sluice.gd")
const Bal=preload("res://scripts/garden_guard/s5_balance.gd")
const Ember=preload("res://scripts/garden_guard/s7_chestnut_slinger.gd")

static func cut_path(raw:Array, lo:float, hi:float)->PackedVector2Array:
	var out:=PackedVector2Array()
	var dist:=0.0
	for i in range(1,raw.size()):
		var a:=Vector2(raw[i-1][0],raw[i-1][1]);var z:=Vector2(raw[i][0],raw[i][1])
		var length:=a.distance_to(z)
		if length<=0.0:continue
		var start:=maxf(0.0,lo-dist);var stop:=minf(length,hi-dist)
		if stop>start:
			var p:=a.lerp(z,start/length)
			if out.is_empty() or not out[-1].is_equal_approx(p):out.append(p)
			out.append(a.lerp(z,stop/length))
		dist+=length
		if dist>=hi:break
	return out

static func record(b:Dictionary, into:Dictionary, unit:Dictionary, live:bool, active:int, next:int, next_only:bool)->void:
	var actor:String=unit.get("actor",unit.get("enemy",""))
	if actor not in [Bal.SHELL_THROWER,Ember.ID] and not unit.has("throw_damage"):return
	var raw_lane:=int(unit.lane)
	var local:bool=actor not in [Bal.SHELL_THROWER,Ember.ID]
	var reach:float=Bal.THROW_RANGE if local else Ember.RADIUS if actor==Ember.ID else Bal.SHELL_THROW_RANGE
	var end:float=Bal.THROW_SEGMENT if local else INF
	var lo:float=float(unit.get("distance",0)) if live else 0.0
	var committed:bool=unit.get("sluice_committed",false)
	for bucket in ["now","next"]:
		if bucket=="next" and (next<0 or committed):continue
		if bucket=="now" and next_only and not committed:continue
		var lane:int=raw_lane if committed else Gate.branch_lane(raw_lane,active if bucket=="now" else next)
		# Common approach is solid unless this thrower is first admitted after change.
		var start:float=maxf(lo,Gate.fork_distance(b,raw_lane%2)) if bucket=="next" and not next_only else lo
		if start>=end:continue
		var key:=Vector2i(lane,int(reach))
		var rows:Dictionary=into[bucket]
		if not rows.has(key) or start<float(rows[key].lo):
			rows[key]={"lane":lane,"lo":start,"hi":end,"reach":reach}

static func build(b:Dictionary, queue:Array, pads:Array)->Dictionary:
	var spans:Dictionary={"now":{},"next":{}}
	var active:=Gate.destination(b);var next:=Gate.next_destination(b)
	var switch_tick:int=Gate.schedule(b).get("switch_tick",-1)
	var live:bool=b.phase=="battle"
	var cursor:int=int(b.get("spawn_cursor",0)) if live else 0
	for i in range(cursor,queue.size()):
		var s:Dictionary=queue[i]
		record(b,spans,s,false,active,next,next>=0 and int(s.at_tick)>=switch_tick)
	if live:
		for e in b.get("enemies",[]):
			if int(e.get("hp",0))>0:record(b,spans,e,true,active,next,false)
	var result:Dictionary={"now":[],"next":[],"now_pads":[],"next_pads":[]}
	for bucket in ["now","next"]:
		var bits:Dictionary={}
		for row in spans[bucket].values():
			var pts:=cut_path(b.route.lanes[row.lane],row.lo,row.hi)
			if pts.size()<2:continue
			result[bucket].append({"lane":row.lane,"points":pts,"reach":row.reach})
			for slot in pads.size():
				if bits.has(slot):continue
				var pt:=Vector2(pads[slot][0],pads[slot][1])
				for i in range(1,pts.size()):
					if Geometry2D.get_closest_point_to_segment(pt,pts[i-1],pts[i]).distance_squared_to(pt)<=row.reach*row.reach:
						bits[slot]=true;break
		result[bucket+"_pads"]=bits.keys()
	return result
