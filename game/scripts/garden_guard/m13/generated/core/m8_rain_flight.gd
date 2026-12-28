extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m8_rain_flight.gd
## Every cloud has one physical deployment anchor. Only the weather/visual position moves.
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const Scope=preload("res://scripts/garden_guard/s7_sluice_road_scope.gd")
const CORRIDOR:="fog_corridor"
const RUNNER:="fog_runner"

static func street(c,e:Dictionary)->Vector2:
	# Isolated M67 offsets the displayed sprite sideways to reduce overlap.
	# Never let its art offset add or remove a whole section of playable road.
	return c.m.enemy_position({"lane":e.lane,"distance":e.distance})

static func moving(c,e:Dictionary)->bool:
	var t:int=c.m.state.battle.tick
	return c.m.targetable(e) and e.get("burrow_state","") not in ["dive","underground","emerging"] and e.get("target",-1)<0 and e.get("control_until",0)<=t and not Balance.frozen(e,t) and not e.get("outpost_held",false) and e.get("pose","") not in ["windup","support_windup","support_cast","interrupt","support_interrupt"] and e.distance<c.m.path_length(e.lane)

static func legal(c,g:Dictionary,e:Dictionary,chase:bool)->bool:
	return not e.is_empty() and moving(c,e) and (not chase or (not e.has("boss") and not e.get("elite",false))) and c.pad(g).distance_squared_to(street(c,e))<=pow(float(c.values(g).radius),2)

static func haste(c,e:Dictionary)->bool:
	return e.get("charged",false) or e.get("move_up_until",0)>c.m.state.battle.tick

static func pick(c,g:Dictionary,candidates:Array,chase:bool,exclude:int=-1)->Dictionary:
	var b:Dictionary=c.m.state.battle
	var best:Dictionary={}
	var best_n:=-1
	var best_eta:=INF
	var list:Array=candidates.filter(func(e):return e.id!=exclude and legal(c,g,e,chase))
	for e:Dictionary in list:
		var score:=0
		if chase:score=int(haste(c,e))
		else:
			for other:Dictionary in list:
				if absf(Scope.delta(b,e.lane,e.distance,other.lane,other.distance))<=36:score+=1
		var eta:float=c.eta(e)
		if score>best_n or (score==best_n and (eta<best_eta or (eta==best_eta and e.id<best.get("id",2147483647)))):
			best=e;best_n=score;best_eta=eta
	return best

static func note(c,g:Dictionary,k:String,e:Dictionary,p:Vector2,amount:float,req:int,unit:String,proof:String)->void:
	c.cue(g,k,e,p,amount,{"effect":k,"required_tier":req,"unit":unit,"proof":proof})

static func position(c,lane:int,d:float)->Vector2:
	return c.m.enemy_position({"lane":lane,"distance":d})

static func clipped(c,g:Dictionary,lane:int,at:float,delta:float)->float:
	var r2:float=pow(float(c.values(g).radius),2)
	var root:Vector2=c.pad(g)
	var last:=at
	var desired:=clampf(at+delta,0,c.m.path_length(lane))
	# Stop at the FIRST exit, even when the same road re-enters the guard's circle.
	var steps:=maxi(1,ceili(absf(desired-at)/6.))
	for i in range(1,steps+1):
		var d:=lerpf(at,desired,float(i)/steps)
		if root.distance_squared_to(position(c,lane,d))>r2:
			var lo:=last;var hi:=d
			for j in 6:
				var mid:float=(lo+hi)*.5
				if root.distance_squared_to(position(c,lane,mid))<=r2:lo=mid
				else:hi=mid
			return lo
		last=d
	return last

static func span(c,g:Dictionary,s:Dictionary,late:bool)->void:
	var base:=48. if s.route==CORRIDOR else 36.
	var back:=base
	if s.route==CORRIDOR and s.tier>=1:back+=48.
	if late and s.route==CORRIDOR and s.tier>=2:back+=32.
	s.lo=clipped(c,g,s.lane,s.at,-back)
	s.hi=clipped(c,g,s.lane,s.at,base)
	# At the near edge, translate unfulfilled extra upstream length into another
	# reachable part of this SAME strip; never enlarge the guard's actual radius.
	if s.route==CORRIDOR and s.tier>=1:
		var gap:=maxf(0.,s.lo-(s.at-back))
		if gap>0:s.hi=clipped(c,g,s.lane,s.at,base+gap)

static func depart(c,g:Dictionary,s:Dictionary)->void:
	var t:int=c.m.state.battle.tick
	s.phase="return";s.start=t;s.until=t+6;s.from_point=s.point
	note(c,g,"rain_return",{},s.point,1,0,"casts","presentation")

static func anchor(c,g:Dictionary,s:Dictionary,e:Dictionary)->void:
	s.at=float(e.distance);s.lane=int(e.lane);s.target=int(e.id);s.point=street(c,e)
	if s.route==RUNNER:
		s.lo=s.at;s.hi=s.at
	else:span(c,g,s,false)

static func tick(c,g:Dictionary)->void:
	var m=c.m
	var b:Dictionary=m.state.battle
	var t:int=b.tick
	var passive:Array=c.valid_enemies(g)
	var d:Dictionary=c.values(g)
	for e:Dictionary in passive.slice(0,6):
		e.s5_slows.append({"slow":d.slow,"until":t+1})
	c.observe(g.id,"passive_slow_target_ticks",mini(6,passive.size()))
	var local:Dictionary=c.rt(g)
	var s:Dictionary=local.get("m8_cloud",{})
	if s.get("phase","")=="return":
		if t>=int(s.until):local.erase("m8_cloud")
		return
	if s.is_empty() and g.skill_in>0:return
	var center:Vector2=c.pad(g)
	var r2:float=pow(float(d.radius),2)
	var candidates:Array=b.enemies.filter(func(e):return m.targetable(e) and center.distance_squared_to(street(c,e))<=r2)
	if s.is_empty():
		if candidates.is_empty():return
		var rid:String=c.route(g)
		var e:=pick(c,g,candidates,rid==RUNNER)
		if e.is_empty():return
		s={"phase":"lift","origin":c.pad(g),"point":street(c,e),"from_point":c.pad(g),"start":t,
			"until":t+4,"target":e.id,"lane":e.lane,"at":e.distance,"lo":e.distance,"hi":e.distance,
			"tier":m.tier(g.id),"route":rid,"retried":false,"transferred":false,"extended":false}
		local.m8_cloud=s
		m.pose(g,"aura",10)
		note(c,g,"rain_lift",e,s.point,1,0,"casts","preparation")
		return
	var chase:bool=s.route==RUNNER
	if s.phase in ["lift","travel"]:
		var target:Dictionary=c.enemy(s.target)
		if not legal(c,g,target,chase):
			if s.retried:depart(c,g,s);return
			s.retried=true
			target=pick(c,g,candidates,chase,s.target)
			if target.is_empty():depart(c,g,s);return
		s.target=target.id;s.at=target.distance;s.lane=target.lane;s.point=street(c,target)
		if t<int(s.until):return
		if s.phase=="lift":
			s.phase="travel";s.start=t;s.until=t+6;return
		s.phase="rain";s.start=t
		var duration:=40+int(m.growth_bonus("mist_ticks"))
		if s.route==CORRIDOR and s.tier>=2:duration+=20
		s.duration=duration;s.until=t+duration
		anchor(c,g,s,target)
		g.skill_in=160
		m.pose(g,"aura",12)
		note(c,g,"rain_start",target,s.point,duration,0,"ticks","state_grant")
	if t>=int(s.until):depart(c,g,s);return
	var victims:Array=[]
	if chase:
		var e:Dictionary=c.enemy(s.target)
		if not legal(c,g,e,true):
			if s.tier<1 or s.transferred:depart(c,g,s);return
			e=pick(c,g,candidates,true,s.target)
			if e.is_empty():depart(c,g,s);return
			var from:Vector2=s.point
			s.transferred=true
			var remain:int=s.until-t
			if s.tier>=2:s.until=t+mini(int(s.duration),maxi(remain,20))
			anchor(c,g,s,e)
			note(c,g,"rain_relay",e,s.point,s.until-t,1,"ticks","state_grant")
			c.m.route_events.back().t10_src=from
		else:anchor(c,g,s,e)
		victims.append(e)
	else:
		if s.route==CORRIDOR and s.tier>=2 and t-int(s.start)>=20 and not s.extended:
			span(c,g,s,true);s.extended=true
			note(c,g,"rain_extend",{},s.point,s.hi-s.lo,2,"pixels","state_grant")
		var still_near:=false
		for e:Dictionary in candidates:
			if not legal(c,g,e,false):continue
			var rel:=Scope.delta(b,s.lane,s.at,e.lane,e.distance)
			if not is_finite(rel):continue
			still_near=true
			if rel>=s.lo-s.at and rel<=s.hi-s.at:victims.append(e)
		if not still_near:depart(c,g,s);return
		victims.sort_custom(func(a,dst):return c.urgent(a,dst))
	for e:Dictionary in victims.slice(0,4):
		# Ephemeral strength only. Native movement applies max(wetland, slow,
		# rain, other markers) and its original elite cap; this is not a stun.
		c.marker_slow(e,g.id,.4,t+1)
		var req:=1 if chase and s.transferred else 0
		if not chase and s.route==CORRIDOR:
			var rel:=Scope.delta(b,s.lane,s.at,e.lane,e.distance)
			if absf(rel)>48:req=1
			if rel < -96 or t-int(s.start)>=40+int(m.growth_bonus("mist_ticks")):req=2
		if chase and s.transferred and s.tier>=2 and t-int(s.start)>=s.duration:req=2
		c.m67_direct(g,"rain_contact",e.id,1,req,"target_ticks","marker_applied")
		if c.m67_recording():
			var marks:Dictionary=e.get_or_add("m8_delay_marks",{})
			marks[g.id]=req
