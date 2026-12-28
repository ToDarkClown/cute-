extends "res://tests/m45_combat.gd"
## G041 ablation only. Mirrors field-2 move_enemies with orthogonal switches.
## Compare all-on against live before interpreting any row from this class.
var flags:Dictionary={}
var audit:Dictionary={}
func move_enemies()->void:
	var b:Dictionary=m.state.battle
	for e:Dictionary in b.enemies:e.m67_before=e.distance
	super.move_enemies()
	var occupied:Array=[]
	var a:Dictionary=audit.get_or_add(str(b.wave+1),{"brake_events":0,"brake_px":0.,"nonparallel_only":0,"nonparallel_px":0.,"local_bend_only":0,"physical_join":0,"no_shared_approach":0,"unshared_px":0.,"unshared_witnesses":[],"unrelated_only":0,"unrelated_px":0.,"unrelated_examples":[],"examples":[],"max_debt":0.,"repay_max_frac":0.,"max_side":0.,"stopped_changed":0,"overshot":0,"orthogonal_transient":0})
	for e:Dictionary in b.enemies:
		if e.hp<=0 or e.burrow_state=="underground":continue
		var center:Vector2=m.centerline(e)
		var step:float=e.distance-e.get("m67_before",e.distance)
		var old:Vector2=e.get("m67_side",Vector2.ZERO)
		var near:Array=[]
		for it:Dictionary in occupied:
			if center.distance_squared_to(it.pos)<3600:near.append(it)
		if step>0 and step<12 and not e.has("boss") and not e.get("cart_hunter",false):
			var offset:=Vector2.ZERO
			var debt:float=e.get("m67_debt",0.)
			if flags.repay and near.is_empty() and debt>0 and not b.has("sluice_auto"):
				var repay:=minf(debt,minf(step*.12,m.path_length(e.lane)-e.distance))
				e.distance+=repay
				e.m67_debt=debt-repay
				a.repay_max_frac=maxf(a.repay_max_frac,repay/step)
			if not near.is_empty():
				var prior:Vector2=m.centerline({"distance":maxf(0,e.distance-6),"lane":e.lane})
				var forward:=prior.direction_to(center)
				var side:=forward.orthogonal()*16.
				var best:=-INF
				if flags.side:
					for slot:Vector2 in [Vector2.ZERO,side,-side]:
						var gap:=34.
						for it:Dictionary in near:gap=minf(gap,(center+slot).distance_to(it.pos))
						var score:=gap-.19*old.distance_to(slot)
						if score>best:best=score;offset=slot
				var brake:=1.
				var parallel:=false
				var coherent:=false
				var local_path:=false
				var merge_zone:=false
				var sources:Array=[]
				for it:Dictionary in near:
					var diff:Vector2=it.pos-center-old
					if diff.dot(forward)<=0:continue
					var space:=diff.length()
					if space<29 and absf(diff.cross(forward))<14:
						var alignment:=forward.dot(it.heading)
						# A leader immediately ahead around a corner is still on this lane;
						# two distant lobes of a U must not qualify simply for having the same lane ID.
						var gap_on_route:float=it.at-e.distance
						var same_turn:bool=it.lane==e.lane and gap_on_route>=0 and gap_on_route<=42.
						var same_corridor:bool=it.lane==e.lane and absf(gap_on_route)<=84.
						# G041 has exactly one shared tail edge. path_length()-56 locates
						# its real join on each lane, rather than comparing unrelated lane progress.
						var shared_entry:bool=it.lane!=e.lane and absf(e.distance-(m.path_length(e.lane)-56.))<=84. and absf(it.at-(m.path_length(it.lane)-56.))<=84.
						if flags.get("unshared_gate",false) and alignment<.7 and not same_corridor and not shared_entry:continue
						if flags.align and alignment<.7 and not (flags.get("keep_turn",false) and same_turn):continue
						if same_corridor:local_path=true
						if shared_entry:merge_zone=true
						if alignment>=.7:parallel=true
						if alignment>=.7 or same_turn:coherent=true
						sources.append({"id":it.id,"lane":it.lane,"at":it.at,"alignment":snappedf(alignment,.001)})
						brake=minf(brake,clampf((space-15)/14,.12,1))
				var lost:=minf(step*(1.-brake),maxf(0.,38.-debt))
				if flags.brake and lost>0 and e.distance>step and e.get("m67_lane",e.lane)==e.lane:
					e.distance-=lost;e.m67_debt=debt+lost
					a.brake_events+=1;a.brake_px+=lost
					if not parallel:
						if local_path:a.local_bend_only+=1
						elif merge_zone:a.physical_join+=1
						else:
							a.no_shared_approach+=1;a.unshared_px+=lost
							if a.unshared_witnesses.size()<8:a.unshared_witnesses.append({"tick":b.tick,"id":e.id,"lane":e.lane,"at":e.distance,"sources":sources,"loss":lost})
					if not coherent:
						a.unrelated_only+=1;a.unrelated_px+=lost
						if a.unrelated_examples.size()<6:a.unrelated_examples.append({"tick":b.tick,"id":e.id,"lane":e.lane,"at":e.distance,"sources":sources,"loss":lost})
					if not parallel:
						a.nonparallel_only+=1;a.nonparallel_px+=lost
						if a.examples.size()<6:a.examples.append({"tick":b.tick,"id":e.id,"lane":e.lane,"at":e.distance,"sources":sources,"loss":lost})
			e.m67_side=old.move_toward(offset,2.8) if flags.side else Vector2.ZERO
		elif step<0 or step>=12:e.m67_side=Vector2.ZERO
		e.m67_lane=e.lane
		var previous:Vector2=m.centerline({"distance":maxf(0,e.distance-6),"lane":e.lane})
		var heading:=previous.direction_to(m.centerline(e))
		var disp:Vector2=e.get("m67_side",Vector2.ZERO)
		if absf(disp.dot(heading))>3:a.orthogonal_transient+=1
		a.max_side=maxf(a.max_side,disp.length())
		a.max_debt=maxf(a.max_debt,e.get("m67_debt",0.))
		if is_zero_approx(step) and (not is_equal_approx(e.distance,e.m67_before) or old!=disp):a.stopped_changed+=1
		if e.distance>m.path_length(e.lane)+.001:a.overshot+=1
		occupied.append({"pos":m.enemy_position(e),"heading":heading,"lane":e.lane,"id":e.id,"at":e.distance})
