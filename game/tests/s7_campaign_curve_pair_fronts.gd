extends "res://tests/s7_campaign_curve_audit.gd"
## Isolated test-only exact hit attribution. No runtime hook or combat rules are changed.
class ObservedCombat extends "res://scripts/garden_guard/s5_combat_v2.gd":
	var origin:Dictionary={}
	var totals:Dictionary={}
	var deaths:Array=[]
	var affected:Dictionary={}
	var spawns:Dictionary={}
	var lane_stress:Dictionary={}
	var lengths:Dictionary={}
	var pair_geometry:Dictionary={}
	var excluded_edges:Dictionary={}
	func overlaps_other_route(cells:Array, lane:int,other:int,dist:float)->bool:
		const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
		var origin:Array=Routes.point([0,0]);var otherpoint:Array=Routes.point([1,0]);var unit:float=otherpoint[0]-origin[0]
		var key:Vector2i=Vector2i(lane,other)
		if not excluded_edges.has(key):
			var ex:Array=[]
			for i in range(cells[lane].size()-1):
				var shared:=false
				var u=cells[lane][i];var v=cells[lane][i+1]
				for j in range(cells[other].size()-1):
					var t=cells[other][j];var w=cells[other][j+1]
					if (u==t and v==w) or (u==w and v==t):shared=true;break
				ex.append(shared)
			excluded_edges[key]=ex
		var ix:int=clampi(floori(dist/maxf(1,unit)),0,excluded_edges[key].size()-1)
		return excluded_edges[key][ix]
	func tick()->void:
		var b:Dictionary=m.state.battle
		var wave:int=b.wave
		super.tick()
		if wave>=2:return
		var key:=str(wave+1)
		if not lane_stress.has(key):lane_stress[key]={"ticks":0,"two_active":0,"two_at_least_35pct":0,"two_at_least_50pct":0,"two_distinct_fronts_over_35pct":0,"max_active_lanes":0}
		var stats:Dictionary=lane_stress[key];stats.ticks+=1
		var far:Dictionary={};var xy:Dictionary={}
		for e in b.enemies:
			if e.hp<=0:continue
			var lane:int=e.lane
			if not lengths.has(lane):lengths[lane]=m.path_length(lane)
			var f:float=float(e.distance)/maxf(1.0,lengths[lane])
			if not far.has(lane) or f>float(far[lane]):far[lane]=f;xy[lane]=m.enemy_position(e)
		stats.max_active_lanes=maxi(stats.max_active_lanes,far.size())
		if far.size()>=2:stats.two_active+=1
		if far.values().filter(func(v):return v>=.35).size()>=2:stats.two_at_least_35pct+=1
		if far.values().filter(func(v):return v>=.50).size()>=2:stats.two_at_least_50pct+=1
		if not pair_geometry.has(key):pair_geometry[key]={}
		for a in far:
			for c in far:
				if int(c)<=int(a):continue
				var pair="%d-%d"%[a,c]
				if not pair_geometry[key].has(pair):pair_geometry[key][pair]={"live":0,"both35":0,"separate168":0,"both_exclusive_and_separate":0}
				var entry:Dictionary=pair_geometry[key][pair];entry.live+=1
				if far[a]<.35 or far[c]<.35:continue
				entry.both35+=1
				if xy[a].distance_to(xy[c])<168.0:continue
				entry.separate168+=1
				if not overlaps_other_route(b.route.cells,a,c,far[a]*lengths[a]) and not overlaps_other_route(b.route.cells,c,a,far[c]*lengths[c]):
					entry.both_exclusive_and_separate+=1
		var distinct:=false
		for ka in far:
			for kb in far:
				if int(kb)>int(ka) and far[ka]>=.35 and far[kb]>=.35 and xy[ka].distance_to(xy[kb])>=168.0:distinct=true;break
			if distinct:break
		if distinct:stats.two_distinct_fronts_over_35pct+=1
	var roller_rows:Dictionary={}
	var max_elapsed:=0
	func spawn(s: Dictionary) -> void:
		super.spawn(s)
		var b:Dictionary=m.state.battle
		if b.wave>=2 or s.enemy!="roller":return
		var e:Dictionary=b.enemies[-1]
		roller_rows[int(e.id)]={"actor_id":int(e.id),"wave":int(b.wave)+1,"actor":str(e.actor),"queue_tick":int(s.at_tick),"spawn_tick":int(b.tick),"lane":int(e.lane),"tag":str(s.get("vanguard_sign","")),"cues":[],"contacts":[],"hits":[]}
	func enemy_cue(actor: String, source: int, phase: String, effect: String, at: Vector2, label: String, targets: Array = [], duration: int = 0) -> Dictionary:
		if roller_rows.has(source) and effect=="charge":
			roller_rows[source].cues.append({"tick":int(m.state.battle.tick),"phase":phase,"duration":duration})
		return super.enemy_cue(actor,source,phase,effect,at,label,targets,duration)
	func block_enemies() -> void:
		var b:Dictionary=m.state.battle
		if b.wave>=2 or roller_rows.is_empty():
			super.block_enemies()
			return
		var old:Dictionary={}
		for e:Dictionary in b.enemies:
			if roller_rows.has(int(e.id)):old[int(e.id)]={"target":int(e.target),"free":int(e.free_ticks),"warning":int(e.charge_warning),"charged":bool(e.charged)}
		super.block_enemies()
		for e:Dictionary in b.enemies:
			if int(e.target)<0 or not old.has(int(e.id)) or old[int(e.id)].target==int(e.target):continue
			var guard_pad:int=-1
			for g:Dictionary in b.guardians:
				if g.id==e.target:guard_pad=int(g.pad);break
			var row:Dictionary=old[int(e.id)]
			roller_rows[int(e.id)].contacts.append({"tick":int(b.tick),"pad":guard_pad,"free":row.free,"warning":row.warning,"charged":row.charged,"queued_impact":int(e.collision_pending)})
	func seen(b:Dictionary,e:Dictionary)->void:
		var label:String=str(e.actor)+(" (elite)" if e.get("elite",false) else "")
		origin[e.id]={"id":int(e.id),"label":label,"wave":int(b.wave)+1,"lane":int(e.lane),"tick":int(b.tick)}
		var k:String="%d|%s"%[int(b.wave)+1,label]
		spawns[k]=int(spawns.get(k,0))+1
	func apply_attack(attack:Dictionary,chains:Dictionary)->int:
		var b:Dictionary=m.state.battle
		var reached:Dictionary={}
		for g in b.guardians:
			if int(g.id)==int(attack.to):
				reached=g
				break
		if reached.is_empty() or not origin.has(int(attack.from)):
			return super.apply_attack(attack,chains)
		var past_hp:int=reached.hp
		var past_shield:int=reached.shield
		var attr:Dictionary=origin[int(attack.from)]
		var action_kind:String=str(attack.kind)
		if attack.has("roller_origin"):action_kind="roller_impact"
		if attack.get("boss_impact",false):action_kind="boss_impact"
		var f:String="%d|%s|%s"%[int(b.wave)+1,attr.label,action_kind]
		if not totals.has(f):totals[f]={"attempts":0,"raw":0,"lost_hp":0,"lost_shield":0,"zero_effect":0,"kills":0}
		var tally:Dictionary=totals[f]
		var tick_no:int=b.tick
		var ret:int=super.apply_attack(attack,chains)
		var lost:int=maxi(0,past_hp-int(reached.hp));var shield:int=maxi(0,past_shield-int(reached.shield))
		tally.attempts+=1;tally.raw+=int(attack.amount);tally.lost_hp+=lost;tally.lost_shield+=shield
		if roller_rows.has(int(attack.from)):
			roller_rows[int(attack.from)].hits.append({"tick":tick_no,"kind":action_kind,"raw":int(attack.amount),"lost_hp":lost,"shield":shield,"guard":str(reached.actor),"pad":int(reached.pad)})
		if lost+shield==0:tally.zero_effect+=1
		var target:String="%s|%s@%d"%[f,reached.actor,reached.pad]
		affected[target]=int(affected.get(target,0))+lost
		if past_hp>0 and reached.hp<=0:
			tally.kills+=1
			deaths.append({"wave":int(b.wave)+1,"tick":tick_no,"guard":reached.actor,"pad":int(reached.pad),"source_id":int(attack.from),"source":attr.label,"source_lane":attr.lane,"attack":action_kind,"lethal_hp_loss":lost})
		return ret

var audit_combat:ObservedCombat
func build_model(id:String,profile:String):
	var model=super.build_model(id,profile)
	if model==null:return null
	# Fresh mission is already in prep; no enemy has spawned, attacked or moved yet.
	audit_combat=ObservedCombat.new(model)
	audit_combat.spawn_observer=audit_combat.seen
	model.combat=audit_combat
	return model
func audit(id:String,profile:String,variant:int)->Dictionary:
	var r:=super.audit(id,profile,variant)
	if audit_combat!=null:
		r["hit_attribution"]={"attacks":audit_combat.totals,"guard_hp_by_source":audit_combat.affected,"spawned":audit_combat.spawns,"deaths":audit_combat.deaths}
		r["physical_pairs"]=audit_combat.pair_geometry.duplicate(true)
		r["fronts_actual"]=audit_combat.lane_stress.duplicate(true)
		r["roller_slots"]=audit_combat.roller_rows.values().duplicate(true)
		audit_combat.spawn_observer=Callable()
		audit_combat=null
	return r
