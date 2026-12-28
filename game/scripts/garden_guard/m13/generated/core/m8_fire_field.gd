extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m8_fire_field.gd
## A lob, a ground footprint, and a carried ember are not three full attacks.
## Each throw owns a cumulative raw budget per victim; native combat owns all HP.
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const Scope=preload("res://scripts/garden_guard/s7_sluice_road_scope.gd")
const FLIGHT:=5
const FURROW:="claude_fold"
const EMBER:="claude_trap"

static func clear(s:Dictionary)->void:
	s.erase("m8_shot")
	s.erase("m8_fire")
	s.erase("m8_embers")

static func note(c,g:Dictionary,k:String,e:Dictionary,p:Vector2,n:float,req:int,unit:String,proof:String)->void:
	c.cue(g,k,e,p,n,{"effect":k,"required_tier":req,"unit":unit,"proof":proof})

static func launch(c,a:Dictionary)->int:
	var m=c.m
	var g:Dictionary=c.unit_at(a.from)
	var e:Dictionary=c.enemy(a.to)
	if g.is_empty() or not c.ready(g) or e.is_empty() or not m.targetable(e):return 0
	var t:int=m.state.battle.tick
	var route:String=c.route(g)
	var point:Vector2=c.pos(e)
	c.rt(g).m8_shot={"origin":c.pad(g),"point":point,"start":t,"until":t+FLIGHT,"target":e.id,
		"at":float(e.distance),"lane":int(e.lane),"tier":m.tier(g.id),"route":route,"d":int(a.amount)}
	note(c,g,"fire_throw",e,point,1,0,"casts","scheduled")
	return 0 # No HP loss at launch and no second ordinary hit.

static func point_on(c,lane:int,at:float)->Vector2:
	return c.m.enemy_position({"lane":lane,"distance":clampf(at,0,c.m.path_length(lane))})

static func offset(b:Dictionary,f:Dictionary,e:Dictionary)->float:
	return Scope.delta(b,f.lane,f.at,e.lane,e.distance)

static func inside(b:Dictionary,f:Dictionary,e:Dictionary)->bool:
	var d:=offset(b,f,e)
	return is_finite(d) and d>=float(f.lo)-float(f.at) and d<=float(f.hi)-float(f.at)

# Predict the same NATIVE quantizer and then resolve only the increment through it.
# E.g. a six-damage 4+1+1 shot against 60% arc resist pays 2+0+0, not 2+1+1.
static func net(c,g:Dictionary,e:Dictionary,raw:int)->int:
	if raw<=0:return 0
	var a:Dictionary=c.action(g.id,e.id,raw,g.actor,"route_extra","arcane")
	var reduced:Dictionary=c.m8_adjust_attack(a)
	var resist:int=c.m.definition(e.actor,false).get("arcane_resist_pct",0)
	return Balance.damage(int(reduced.amount),resist,a.get("penetration",0))

static func deliver(c,g:Dictionary,e:Dictionary,v:Dictionary,raw:int,leg:String)->int:
	if raw<=0 or e.is_empty() or not c.m.targetable(e):return 0
	var ledger:Dictionary=v.budget
	var before:int=ledger.get(e.id,0)
	var delta:=net(c,g,e,before+raw)-net(c,g,e,before)
	ledger[e.id]=before+raw
	if delta<=0:return 0
	# The native resistance and ward scales are monotone and never >1.
	# Usually the expected raw already yields this increment.
	var adjusted:=raw
	while adjusted>1 and net(c,g,e,adjusted)>delta:adjusted-=1
	while net(c,g,e,adjusted)<delta:adjusted+=1
	return c.extra(g,e,adjusted,{},leg)

static func bounds(c,f:Dictionary,phase2:bool)->void:
	var back:=28.
	if f.route==FURROW:
		back=42. if f.tier==0 else 70.
		if f.tier>=2 and phase2:back+=28.
	f.lo=maxf(0,float(f.at)-back-f.bonus*.5)
	f.hi=minf(c.m.path_length(f.lane),float(f.at)+28.+f.bonus*.5)

static func land(c,g:Dictionary,s:Dictionary,shot:Dictionary)->void:
	var b:Dictionary=c.m.state.battle
	var e:Dictionary=c.enemy(shot.target)
	var ok:=not e.is_empty() and bool(c.m.targetable(e)) and is_finite(offset(b,shot,e))
	var t:int=b.tick
	var v:Dictionary={"serial":shot.start,"d":shot.d,"budget":{}}
	var direct:=roundi(float(shot.d)*2./3.)
	var remainder:=maxi(0,int(shot.d)-direct)
	v.parts=[floori(remainder*.5),remainder-floori(remainder*.5)]
	var f:Dictionary={"point":shot.point,"at":shot.at,"lane":shot.lane,"born":t,"until":t+26,
		"route":shot.route,"tier":shot.tier,"main":shot.target,"v":v,"bonus":c.m.m8_fire_bonus_px()}
	bounds(c,f,false)
	s.m8_fire=f
	var lost:=deliver(c,g,e,v,direct,"fire_direct") if ok else 0
	if lost>0:c.play_beat(g)
	note(c,g,"fire_impact",e if ok else {},f.point,lost,0,"enemy_hp","realized")
	# Presentation-only identity for a real HP receipt. M9 gameplay and its
	# old receipt layout stay unchanged with the separately gated M10 arm off.
	if lost>0 and c.m.has_method("m10_active") and c.m.m10_active():
		c.m.route_events.back().m10_fire_serial=int(v.serial)
	if ok and f.route==EMBER and lost>0:
		s.get_or_add("m8_embers",[]).append({"target":e.id,"lane":e.lane,"at":e.distance,"point":c.pos(e),
			"v":v,"body":e,"born":t,"tier":f.tier,"jump":false,"left":false,"done":false})
		if c.m.get("m9_enabled")==true:
			# This immutable original footprint survives its visual/field expiry. A replacement
			# is NOT a movement by the victim. Ownership stays with the throwing instance.
			var carrier:Dictionary=s.m8_embers.back()
			carrier.m9_origin={"lane":f.lane,"at":f.at,"lo":f.lo,"hi":f.hi}
			carrier.m9_inside=inside(b,f,e)

static func jump(c,g:Dictionary,h:Dictionary,reg:Array,t:int)->void:
	if h.tier<2 or h.jump:return
	var b:Dictionary=c.m.state.battle
	var other:Dictionary={}
	var nearest:=INF
	for e:Dictionary in b.enemies:
		if e.id==h.target or not c.m.targetable(e):continue
		var d:=absf(offset(b,h,e))
		if d>56:continue
		if d<nearest or (is_equal_approx(d,nearest) and e.id<other.get("id",2147483647)):
			nearest=d;other=e
	if other.is_empty():return
	reg.append({"target":other.id,"lane":other.lane,"at":other.distance,"point":c.pos(other),
		"v":h.v,"body":other,"born":t,"tier":2,"jump":true,"left":true,"done":false})
	note(c,g,"ember_spread",other,c.pos(other),1,2,"targets","scheduled")
	if not c.m.route_events.is_empty():c.m.route_events.back().t10_src=h.point

static func claim(pending:Dictionary,g:Dictionary,e:Dictionary,v:Dictionary,raw:int,req:int,leg:String)->void:
	if raw<=0:return
	var jobs:Dictionary=pending.get_or_add(e.id,{})
	var prior:Dictionary=jobs.get(g.id,{})
	# One target, one source, one tick, even while standing in its carrier's fire.
	# Prefer the carried effect (stage-specific attribution) over an equal field.
	if prior.is_empty() or raw>int(prior.raw) or (raw==prior.raw and req>prior.req):
		jobs[g.id]={"g":g,"e":e,"v":v,"raw":raw,"req":req,"leg":leg}

static func service_field(c,g:Dictionary,f:Dictionary,pending:Dictionary)->void:
	var b:Dictionary=c.m.state.battle
	var age:int=b.tick-f.born
	if age not in [10,20]:return
	var second:=age==20
	if second:bounds(c,f,true)
	var targets:Array=[]
	for e:Dictionary in b.enemies:
		if c.m.targetable(e) and inside(b,f,e):targets.append(e)
	targets.sort_custom(func(a,d):
		if (a.id==f.main)!=(d.id==f.main):return a.id==f.main
		var aa:=absf(offset(b,f,a));var dd:=absf(offset(b,f,d))
		return aa<dd if aa!=dd else a.id<d.id)
	var cap:=4 if f.route==FURROW and f.tier>=2 and second else 3
	var i:=0
	for e:Dictionary in targets.slice(0,cap):
		var req:=0
		var d:=offset(b,f,e)
		if f.route==FURROW and d < -42.-f.bonus*.5:req=1
		if f.route==FURROW and (d < -70.-f.bonus*.5 or i>=3):req=2
		claim(pending,g,e,f.v,int(f.v.parts[1 if second else 0]),req,"fire_ground")
		i+=1

static func service_embers(c,g:Dictionary,s:Dictionary,pending:Dictionary,finish:Array)->void:
	var b:Dictionary=c.m.state.battle
	var reg:Array=s.get("m8_embers",[])
	for h:Dictionary in reg.duplicate():
		var age:int=b.tick-h.born
		var e:Dictionary=c.enemy(h.target)
		if e.is_empty() or not c.m.targetable(e):
			# Never jump from an escaped or underground enemy: only a confirmed
			# death. Keep the original live dictionary for its last HP even after native departures erase it.
			var confirmed_dead:bool=h.body.hp<=0
			if confirmed_dead:jump(c,g,h,reg,b.tick)
			reg.erase(h);continue
		h.point=c.pos(e);h.at=e.distance;h.lane=e.lane
		var f:Dictionary=s.get("m8_fire",{})
		if h.has("m9_origin"):
			var in_original:=inside(b,h.m9_origin,e)
			if in_original:
				h.left=false # Returning to this footprint cancels the current departure.
			elif h.m9_inside and not f.is_empty() and int(f.v.serial)==int(h.v.serial) and int(b.tick)<int(f.until):
				h.left=true # Must cross the boundary WHILE the same field is alive.
			h.m9_inside=in_original
		elif f.is_empty() or int(f.v.serial)!=int(h.v.serial) or not inside(b,f,e):h.left=true
		var req:=2 if h.jump else 0
		if age==10 or age==20:
			claim(pending,g,e,h.v,int(h.v.parts[0 if age==10 else 1]),req,"fire_spark" if h.jump else "fire_ember")
		if age==30 and h.tier>=1 and h.left and not h.jump:
			claim(pending,g,e,h.v,int(h.v.parts[1]),1,"fire_afterburn")
		var end:=20 if h.jump or h.tier==0 else 30
		if age>=end:
			h.done=true;finish.append({"g":g,"h":h,"reg":reg})

static func potency(c,e:Dictionary,source:Dictionary)->int:
	var b:Dictionary=c.m.state.battle
	var best:=0
	var f:Dictionary=source.get("m8_fire",{})
	if not f.is_empty() and int(b.tick)<int(f.until) and inside(b,f,e):best=int(f.v.d)
	for h:Dictionary in source.get("m8_embers",[]):
		if h.target==e.id:best=maxi(best,int(h.v.d))
	return best

static func step(c,cats:Array)->void:
	if cats.is_empty():return
	var b:Dictionary=c.m.state.battle
	var pending:Dictionary={}
	var finish:Array=[]
	var sources:Dictionary={}
	for g:Dictionary in cats:
		var s:Dictionary=c.rt(g)
		var shot:Dictionary=s.get("m8_shot",{})
		if not shot.is_empty():
			var e:Dictionary=c.enemy(shot.target)
			if not e.is_empty() and c.m.targetable(e) and is_finite(offset(b,shot,e)):
				shot.at=e.distance;shot.lane=e.lane;shot.point=c.pos(e)
			if int(b.tick)>=int(shot.until):
				land(c,g,s,shot)
				s.erase("m8_shot")
		var f:Dictionary=s.get("m8_fire",{})
		if not f.is_empty():
			if int(b.tick)>=int(f.until):s.erase("m8_fire")
			else:service_field(c,g,f,pending)
		service_embers(c,g,s,pending,finish)
		if s.has("m8_fire") or not s.get("m8_embers",[]).is_empty():sources[g.id]=s
	# Strength competition includes fields which are NOT ticking this frame.
	# Otherwise staggering three cats by one tick would erase the two-source cap.
	for id in pending:
		var jobs:Dictionary=pending[id]
		var e:Dictionary=c.enemy(id)
		if e.is_empty() or not c.m.targetable(e):continue
		var rank:Array=[]
		for owner in sources:
			var power:=potency(c,e,sources[owner])
			if power>0:rank.append([power,int(owner)])
		rank.sort_custom(func(a,d):return a[0]>d[0] if a[0]!=d[0] else a[1]<d[1])
		for pair:Array in rank.slice(0,2):
			if not jobs.has(pair[1]) or e.hp<=0:continue
			var j:Dictionary=jobs[pair[1]]
			var lost:=deliver(c,j.g,e,j.v,j.raw,j.leg)
			if lost>0:
				note(c,j.g,"fire_tick",e,c.pos(e),lost,j.req,"enemy_hp","realized")
				c.m.route_events.back().m8_leg=j.leg
				if c.m.has_method("m10_active") and c.m.m10_active():
					c.m.route_events.back().m10_fire_serial=int(j.v.serial)
	for row:Dictionary in finish:
		jump(c,row.g,row.h,row.reg,b.tick)
		row.reg.erase(row.h)
