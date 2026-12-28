extends "res://scripts/garden_guard/m13/generated/core/m45_combat.gd"
## Generated M13 runtime projection; source of truth: tests/m67_combat.gd

const M10Perf=preload("res://tests/m32_perf_clock.gd")
const M10Spacing=preload("res://scripts/garden_guard/m13/generated/core/m10_spacing.gd")
var _m10_metrics:RefCounted
var _m10_probe_requested:bool=OS.get_cmdline_user_args().has("--m10-spacing-probe")

func m10_spacing_on()->bool:
	return m.has_method("m10_spacing_enabled") and m.m10_spacing_enabled()

func m10_measuring()->bool:
	return m.has_method("m10_active") and m.m10_active() and _m10_probe_requested

func _m10_stats_log():
	if _m10_metrics==null and "--test-user" in OS.get_cmdline_user_args() and "--m10-spacing-probe" in OS.get_cmdline_user_args():
		var hook=ResourceLoader.load("res://tests/"+"m10_spacing_metrics.gd")
		if hook!=null:_m10_metrics=hook.new()
	return _m10_metrics

func m10_spacing_report()->Dictionary:
	return _m10_metrics.receipt() if _m10_metrics!=null else {}

var _m10_birth_context:Dictionary={}
func m10_birth_context()->Dictionary:return _m10_birth_context

func spawn(s:Dictionary)->void:
	var enabled:=m10_spacing_on()
	var b:Dictionary=m.state.battle
	var request:Dictionary=s
	# Explicit metadata only for M10; the signed native queue is not mutated.
	# A delayed direct row carries its original ordinal in native pending.
	# The source and exact payload are available synchronously to native
	# spawn_observer (which runs inside super.spawn), never guessed by actor.
	_m10_birth_context={}
	if m.has_method("m10_active") and m.m10_active():
		var cursor:int=b.spawn_cursor
		var ordinal:int=int(s.get("m10_entry_ordinal",-1))
		if ordinal<0 and cursor>=0 and cursor<queue_cache.size() and is_same(s,queue_cache[cursor]):ordinal=cursor
		if ordinal>=0 and ordinal<queue_cache.size():
			var original:Dictionary=queue_cache[ordinal]
			_m10_birth_context={"ordinal":ordinal,"row":original}
			if enabled and not s.has("m10_entry_ordinal"):
				request=s.duplicate()
				request.m10_entry_ordinal=ordinal
	if enabled and M10Spacing.entry_defer(m,request):
		_m10_birth_context={}
		return
	var count:int=b.enemies.size()
	super.spawn(request)
	_m10_birth_context={}
	if b.enemies.size()<=count:return
	var e:Dictionary=b.enemies[-1]
	if enabled and not s.has("distance") and not s.has("ambush_progress"):
		e.m10_birth_tick=b.tick
		e.m10_birth_mouth=m.centerline({"lane":s.lane,"distance":0.})
		M10Spacing.spawn_side(m,e)
	if m10_measuring():_m10_stats_log().birth(m,e,s)

func departures()->void:
	if m10_measuring():_m10_stats_log().action_departures(m)
	super.departures()

# Reserve physical room on the actual polyline. Never move a stopped unit or
# undo a push. Only shorten the forward portion of this tick, before contact.
func move_enemies()->void:
	var b:Dictionary=m.state.battle
	var enabled:=m10_spacing_on()
	var measuring:=m10_measuring()
	var before:Dictionary={}
	for e:Dictionary in b.enemies:
		e.m67_before=e.distance
		if enabled or measuring:before[e.id]=Vector2(e.lane,e.distance)
	super.move_enemies()
	if enabled:
		var start_m10:=M10Perf.clock()
		M10Spacing.settle(m,before)
		M10Perf.count("m10_spacing",start_m10)
		if measuring:_m10_stats_log().observe(m,before)
		if m.m8_enabled and m.active() and m67_recording():M8FireRain.resolve_delay(self)
		return
	var occupied:Array[Vector2]=[]
	for e:Dictionary in b.enemies:
		if e.hp<=0 or e.burrow_state=="underground":continue
		var center:Vector2=m.centerline(e)
		var step:float=e.distance-e.get("m67_before",e.distance)
		var old:Vector2=e.get("m67_side",Vector2.ZERO)
		var near:Array[Vector2]=[]
		for p in occupied:
			if center.distance_squared_to(p)<3600:near.append(p)
		if step>0 and step<12 and not e.has("boss") and not e.get("cart_hunter",false):
			var offset:=Vector2.ZERO
			var debt:float=e.get("m67_debt",0.)
			if near.is_empty() and debt>0 and not b.has("sluice_auto"):
				var repay:=minf(debt,minf(step*.12,m.path_length(e.lane)-e.distance))
				e.distance+=repay
				e.m67_debt=debt-repay
			if not near.is_empty():
				var prior:Vector2=m.centerline({"distance":maxf(0,e.distance-6),"lane":e.lane})
				var forward:=prior.direction_to(center)
				var side:=forward.orthogonal()*16.0
				var best:=-INF
				for slot:Vector2 in [Vector2.ZERO,side,-side]:
					var gap:=34.0
					for p in near:gap=minf(gap,(center+slot).distance_to(p))
					var score:=gap-.19*old.distance_to(slot)
					if score>best:best=score;offset=slot
				var brake:=1.0
				for p in near:
					var diff:Vector2=p-center-old
					if diff.dot(forward)<=0:continue
					var space:=diff.length()
					if space<29 and absf(diff.cross(forward))<14:
						brake=minf(brake,clampf((space-15)/14,.12,1))
				# Bound the accumulated delay even for a stationary blocker.
				var lost:=minf(step*(1.-brake),maxf(0.,38.-debt))
				if lost>0 and e.distance>step and e.get("m67_lane",e.lane)==e.lane:
					e.distance-=lost
					e.m67_debt=debt+lost
			e.m67_side=old.move_toward(offset,2.8)
		elif step<0 or step>=12:e.m67_side=Vector2.ZERO
		e.m67_lane=e.lane
		occupied.append(m.enemy_position(e))
	# Observe only after spacing/repayment and the final side offset are settled.
	if measuring:_m10_stats_log().observe(m,before)
	if m.m8_enabled and m.active() and m67_recording():M8FireRain.resolve_delay(self)

# The native shell / charge / call cycle remains authoritative. Each signed
# stage adds one readable windup with a fixed centre and a real counter.
func tick_bosses(b:Dictionary,attacks:Array)->void:
	super.tick_bosses(b,attacks)
	var script:Array=m.m67_slot.boss_pattern
	for e:Dictionary in b.enemies:
		if not e.has("boss") or e.hp<=0:continue
		var state:Dictionary=e.boss
		if b.tick<state.get("next_pattern",0):continue
		if not state.has("warning"):
			var kind:String=script[0]
			var at:Vector2=pos(e)
			var targets:Array=b.guardians.filter(func(g):return g.hp>0)
			if kind in ["cluster","back","cross","storm","silence"] and not targets.is_empty():
				var most:=-INF
				for g in targets:
					var score:float=pad(g).distance_to(at)
					if kind!="back":score=targets.filter(func(other):return pad(g).distance_to(pad(other))<90).size()
					if score>most:most=score;state.mark=pad(g)
				at=state.mark
			state.warning={"at":at,"text":script[1],"radius":float(script[2]),"until":b.tick+40,"hp":e.hp}
			state.next_pattern=b.tick+40
			continue
		var w:Dictionary=state.warning
		state.erase("warning")
		state.next_pattern=b.tick+170
		var kind:String=script[0]
		var amount:=0
		var cut:bool=charge_disabled(e,b.tick) or w.hp-e.hp>=38
		var allies:Array=b.enemies.filter(func(a):return a!=e and a.hp>0 and pos(a).distance_to(pos(e))<=175)
		var radius:float=w.radius
		var at:Vector2=w.at
		if kind in ["heal","chorus","bloom"] and not cut:
			var gain:=mini(e.max_hp-e.hp,18 if kind=="heal" else mini(24,allies.size()*8))
			e.hp+=gain;amount+=gain
		if kind in ["rush","escort","bloom"] and not cut:
			for a in allies:
				a.move_up_until=maxi(a.get("move_up_until",0),b.tick+55)
				amount+=1
		if kind=="guard" and not allies.is_empty() and not cut:
			state.ward=b.tick+56;amount+=1
		if kind in ["cluster","back","cross","storm","silence","pulse","frost","ring","quake"] and not cut:
			for g:Dictionary in b.guardians:
				if g.hp<=0:continue
				var d:Vector2=pad(g)-at
				if kind=="cross":
					if minf(absf(d.x),absf(d.y))>26:continue
				elif d.length()>radius or (kind=="ring" and d.length()<84):continue
				if kind in ["frost","silence","storm"]:g.cooldown+=8
				if kind!="silence":attacks.append(action(e.id,g.id,7 if kind!="back" else 11,e.actor,"enemy","arcane"))
				amount+=1
				if kind=="back":break
		if kind in ["quake","escort"] and not cut:
			e.move_up_until=b.tick+36;amount+=1
		var result:="已打断" if cut else ("已发动" if amount>0 else "落空")
		notice(b,script[1].split("·")[0]+result,{"kind":"m67_cast","effect":kind,"amount":amount,"result":result})
		m.pattern_log.append([b.tick,kind,result,amount])

func m8_adjust_attack(a:Dictionary)->Dictionary:
	if m.state.battle.level!="G125" or int(a.get("amount",0))<=0:return a
	# model.unit() is intentionally guardian-only. Resolve the actual enemy
	# here, before armor/low fog; route extras must also pass this ward once.
	var e:Dictionary=enemy(a.to)
	if e.get("boss",{}).get("ward",-1)<=m.state.battle.tick:return a
	var reduced:=a.duplicate()
	reduced.amount=maxi(1,roundi(float(a.amount)*.72))
	return reduced

func apply_attack(a:Dictionary,chains:Dictionary)->int:
	if m.m8_enabled:return super.apply_attack(a,chains)
	if m.state.battle.level!="G125":return super.apply_attack(a,chains)
	var target:Dictionary=m.unit(a.to)
	if target.get("boss",{}).get("ward",-1)>m.state.battle.tick:
		a=a.duplicate()
		a.amount=maxi(1,roundi(a.amount*.72))
	return super.apply_attack(a,chains)
