extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m3_wave_floor.gd
## Current M3 trial only. Lower bound counts actual arrivals, never split children.
## Drop neither old actors nor old metadata. No live roster, wallet or maximum.
const MINIMUM := 15
const GAP := 9 # initial soft spacing for ordinary reinforcements (0.45 s)
const Physical = preload("res://scripts/garden_guard/m13/generated/core/m32_spawn_cadence.gd")

static func apply(stage:Dictionary,paths:Array)->Dictionary:
	var summary:={"error":"","waves":[]}
	var kinds:Array=[]
	for w:Dictionary in stage.waves:
		for r:Dictionary in w.spawns:
			if r.enemy in ["slime","armadillo","shell_slime"] and r.enemy not in kinds:kinds.append(r.enemy)
	# Prefer this area's ordinary roster, not an extra ranged, elite or splitter.
	kinds.sort()
	for wi in stage.waves.size():
		var w:Dictionary=stage.waves[wi]
		var rows:Array=w.spawns
		if rows.is_empty():summary.error="空波不能补量";return summary
		var original:=rows.size()
		var removed:={"north":0,"south":0}
		var weights:Dictionary={};var gates:Dictionary={};var added:Dictionary={}
		var tail:=0
		for r:Dictionary in rows:
			var t:int=r.at_tick;var lane:int=r.lane
			if t<0 or lane<0 or lane>=paths.size():summary.error="非法原出场行";return summary
			tail=maxi(tail,t)
			if removed.has(r.get("counterraid_group","")):removed[r.counterraid_group]+=1
			if r.has("ambush_progress"):continue
			weights[lane]=int(weights.get(lane,0))+1
			var gate:=Physical.physical(paths,lane)
			if not gates.has(gate):gates[gate]=[]
			gates[gate].append(t)
		var source_tail:=tail
		var reserve:=maxi(int(removed.north),int(removed.south))
		var need:=maxi(0,MINIMUM+reserve-original)
		if need and (kinds.is_empty() or weights.is_empty()):
			summary.error="缺本图普通怪或有效入口";return summary
		for n in need:
			# Weighted fair increment; never activate a dormant approach.
			var lane:int=weights.keys()[0];var ratio:float=INF
			for v:int in weights:
				var cost:=float(int(added.get(v,0))+1)/int(weights[v])
				if cost<ratio:ratio=cost;lane=v
			var ticks:Array=gates[Physical.physical(paths,lane)]
			ticks.sort()
			# Use existing lulls first. Only extend the tail if no real slot
			# can keep reasonable separation at this *physical*, not logical, inlet.
			var t:int=int(ticks[-1])+GAP
			var widest:=0
			for k in range(1,ticks.size()):
				var gap:int=ticks[k]-ticks[k-1]
				if gap>=2*GAP and gap>widest:
					widest=gap;t=int(ticks[k-1])+floori(gap*.5)
			ticks.append(t);tail=maxi(tail,t)
			added[lane]=int(added.get(lane,0))+1
			var kind:String=kinds[(n+wi)%kinds.size()]
			rows.append({"enemy":kind,"lane":lane,"at_tick":t,"m3_floor_added":true})
		if need:
			# Stable merge: do not reorder equal-tick authors on different gates.
			var old:Array=rows.slice(0,original)
			var fresh:Array=rows.slice(original)
			fresh.sort_custom(func(a,b):return a.at_tick<b.at_tick or (a.at_tick==b.at_tick and a.lane<b.lane))
			var out:Array=[];var j:=0
			for r:Dictionary in old:
				while j<fresh.size() and fresh[j].at_tick<r.at_tick:out.append(fresh[j]);j+=1
				out.append(r)
			while j<fresh.size():out.append(fresh[j]);j+=1
			w.spawns=out
			w.erase("resolved_threat")
		summary.waves.append({"wave":wi+1,"before":original,"added":need,"planned":original+need,
			"minimum_actual":original+need-reserve,"raid_reserve":reserve,"old_tail":source_tail,"new_tail":tail})
	return summary
