extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m16r_corgi_strikes.gd
## Paid M16r corgi: one ordinary primary transaction, never an animation callback.
## Historical prototype sessions do not set the formal player flag.
const NONE:Dictionary={}
const Guard="m16_guard_bash"
const Bump="bigmouth_bump"
const Cover="bigmouth_cover"

static func enabled()->bool:
	return bool(Engine.get_meta("garden_guard_player",false))

static func prepare(c,a:Dictionary)->Dictionary:
	if not c.m.m8_enabled or a.actor!="bigmouth" or a.kind!="normal" or not a.get("primary",false) or not enabled():return NONE
	var g:Dictionary=c.unit_at(a.from)
	if g.is_empty() or not c.paid(g):return NONE
	var branch:String=c.route(g)
	if branch!=Bump and branch!=Cover:return NONE
	var e:Dictionary=c.enemy(a.to)
	if e.is_empty() or a.amount<=0 or not c.ready(g) or not c.m.targetable(e):return {"invalid":true}
	var reach:float=c.values(g).radius
	if c.pad(g).distance_squared_to(c.pos(e))>reach*reach:return {"invalid":true}
	var tier:int=c.m.tier(g.id)
	var r:Dictionary=c.rt(g)
	var ticket={"g":g,"e":e,"tier":tier,"branch":branch,"special":"","raw":int(a.amount)}
	if int(r.get("m16_contacts",0))<2:return ticket
	var scale:float
	if branch==Bump:
		ticket.special="m16_charge_wave" if tier>=2 else "m16_shoulder"
		scale=1.80 if tier>=2 else 1.55
	else:
		ticket.special="m16_heavy_bash" if tier>=2 else "m16_shield_bash"
		scale=1.35 if tier>=2 else 1.18
	var strike:Dictionary=a.duplicate()
	strike.amount=maxi(int(a.amount)+1,roundi(a.amount*scale))
	strike.t10_leg=ticket.special
	ticket.attack=strike
	return ticket

static func settled(c,t:Dictionary,lost:int,chains:Dictionary)->void:
	var g:Dictionary=t.g
	var r:Dictionary=c.rt(g)
	if t.special=="":
		r.m16_contacts=int(r.get("m16_contacts",0))+1
		return
	r.m16_contacts=0
	var e:Dictionary=t.e
	var b:Dictionary=c.m.state.battle
	var origin:Vector2=c.pad(g)
	var contact:Vector2=c.pos(e)
	var points:Array[Vector2]=[]
	var path:Array[Vector2]=[]
	var rear_hp=0
	var grant=0
	if t.branch==Bump:
		# Real healing optionally widens the local follow-through. It cannot
		# reschedule a paid third contact or create a second old-style bump.
		var reach:float=(108.0 if t.tier>=2 else 68.0)+(16.0 if r.get("leaf",false) else 0.0)
		var tails:Array=[]
		for target:Dictionary in b.enemies:
			if target.id==e.id or target.lane!=e.lane or not c.m.targetable(target):continue
			var gap:float=e.distance-target.distance
			if gap>0.0 and gap<=reach:tails.append(target)
		tails.sort_custom(func(x,y):return x.distance>y.distance if x.distance!=y.distance else x.id<y.id)
		var control:Dictionary={}
		for i in mini(tails.size(),2 if t.tier>=2 else 1):
			var tail:Dictionary=tails[i]
			var rate:float=(0.60 if i==0 else 0.40) if t.tier>=2 else 0.45
			var n:int=c.extra(g,tail,maxi(1,roundi(t.raw*rate)),chains,"m16_wave_tail")
			if n<=0:continue
			points.append(c.pos(tail));rear_hp+=n
			if control.is_empty() and may_push(c,tail):control=tail
		if t.tier>=2:
			path.append(contact)
			var end:float=maxf(0.0,e.distance-reach)
			var cursor:float=e.distance-12.0
			var sample={"id":-1,"lane":e.lane,"distance":0.0}
			while cursor>end:
				sample.distance=cursor;path.append(c.m.enemy_position(sample));cursor-=12.0
			sample.distance=end
			path.append(c.m.enemy_position(sample))
		r.leaf=false
		if control.is_empty() and may_push(c,e):control=e
		if not control.is_empty() and r.get("bump_count",0)<(2 if t.tier>=2 else 1) and b.tick>=r.get("bump_ready",0):
			c.reserve_control(control,true)
			control.push_at=b.tick+1
			control.push_distance=48.0 if t.tier>=2 else 32.0
			r.bump_count=int(r.get("bump_count",0))+1
			r.bump_ready=b.tick+60
			c.cue(g,"push",control,c.pos(control),minf(control.push_distance,control.distance),{"effect":"bump_scheduled","required_tier":1,"proof":"state_grant","unit":"pixels"})
			if c.m67_recording():c._m67_log().schedule_push(c.m,g,control)
	else:
		grant=c.grant_shield(g,5 if t.tier>=2 else 3,Guard)
		if g.shield_pools.has(Guard):g.shield_pools[Guard].until=b.tick+(22 if t.tier>=2 else 14)
		if t.tier>=2:g.brace_until=maxi(g.brace_until,b.tick+18)
	# Only committed HP loss and truly acquired shield points are shown;
	# this cue does NOT create another hit, heal, mitigation or bonus pulse.
	c.cue(g,t.special,e,contact,lost,{"effect":t.special,"required_tier":t.tier,"proof":"realized","unit":"enemy_hp"})
	if not c.m.route_events.is_empty():
		var ev:Dictionary=c.m.route_events.back()
		ev.t10_src=origin;ev.m16_path=path;ev.m16_rear_points=points
		ev.m16_rear_hp=rear_hp;ev.m16_guard=grant
		ev.m16_guard_until=int(g.get("shield_pools",{}).get(Guard,{}).get("until",0))
		ev.m16_primary_lost=lost

static func may_push(c,e:Dictionary)->bool:
	return e.hp>0 and not e.get("elite",false) and not e.has("boss") and e.distance>0 and e.push_at<0 and c.can_control(e,true)

static func defend(c,g:Dictionary,before:int,life:Dictionary)->void:
	if before>0:
		var absorbed:int=before-int(g.shield_pools.get(Guard,{}).get("amount",0))
		if absorbed>0:c.cue(g,"m16_guard_absorb",g,c.pad(g),absorbed,{"effect":"own_bash_absorbed","required_tier":1,"proof":"realized","unit":"shield_hp"})
	if g.hp<=0:
		# unit(id) intentionally hides fallen instances: mutate the live entry captured before damage.
		life.erase("m16_contacts");life.erase("leaf");life.erase("bites")
