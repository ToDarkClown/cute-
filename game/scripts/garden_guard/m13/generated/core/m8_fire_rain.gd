extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m8_fire_rain.gd
## M8-only adapter. The caller gates this class; E0 still uses the new base attacks.
## All durations are model ticks, all footprints use real path arclength.
const Fire=preload("res://scripts/garden_guard/m13/generated/core/m8_fire_field.gd")
const Rain=preload("res://scripts/garden_guard/m13/generated/core/m8_rain_flight.gd")

static func launch(c,a:Dictionary)->int:
	return Fire.launch(c,a)

static func step(c)->void:
	var b:Dictionary=c.m.state.battle
	# Native fog_fields normally performs this upkeep (including non-fog slow sources).
	for e:Dictionary in b.enemies:
		e.s5_slows=e.s5_slows.filter(func(s):return s.until>b.tick)
	var cats:Array=[]
	for g:Dictionary in b.guardians:
		if g.actor=="fog":
			if c.ready(g):Rain.tick(c,g)
			else:c.m._instance_state.get(g.id,{}).erase("m8_cloud")
		elif g.actor=="claude":
			if c.ready(g):cats.append(g)
			else:Fire.clear(c.m._instance_state.get(g.id,{}))
	Fire.step(c,cats)
	if c.m67_recording():capture_delay(c)

# Receipt only; does not affect movement or target choice. We deliberately
# skip crowded, pushed, clamped, blocked and other ambiguous movements.
static func capture_delay(c)->void:
	var b:Dictionary=c.m.state.battle
	var wet:bool="wetland" in c.m.level().enabled_terrain
	var wet_ratio:=.35 if "rain_channels" in b.get("mechanics",{}).get("rules",[]) else .15
	for e:Dictionary in b.enemies:
		var marks:Dictionary=e.get("m8_delay_marks",{})
		if marks.is_empty():continue
		e.erase("m8_delay_marks")
		if marks.size()!=1 or e.get("push_at",-1)==b.tick or e.get("cart_hunter",false) or not Rain.moving(c,e):continue
		if e.get("m67_debt",0.)>.001 or e.has("boss") or e.get("charged",false):continue
		var p:Vector2=c.pos(e)
		var crowded:=false
		for other:Dictionary in b.enemies:
			if other.id!=e.id and other.hp>0 and c.pos(other).distance_squared_to(p)<3600.:
				crowded=true;break
		if crowded:continue
		var owner:int=int(marks.keys()[0])
		var alt:=float(e.trap_slow) if e.trap_until>b.tick else 0.
		for s:Dictionary in e.s5_slows:
			if int(s.get("evo_source",-1))!=owner:alt=maxf(alt,float(s.slow))
		for z:Dictionary in b.zones:
			if p.distance_squared_to(Vector2(z.x,z.y))<=float(z.radius)*float(z.radius):alt=maxf(alt,float(z.slow))
		if wet:
			for coord:Array in b.route.wetland_cells:
				if p.distance_squared_to(Vector2(60+56*coord[0],88+56*coord[1]))<=841:alt=maxf(alt,wet_ratio)
		var cap:=.35 if e.elite else .5
		var effect:=minf(.4,cap)
		if alt>=effect:continue
		e.m8_delay_frame={"at":e.distance,"lane":e.lane,"tick":b.tick,"owner":owner,"req":marks[owner],"other":alt,"strong":effect}

static func resolve_delay(c)->Array:
	var b:Dictionary=c.m.state.battle
	var realized:Array=[]
	if b.get("m12_trial",false) and not c._m12_pool_frames.is_empty():
		c.M12Benefit.pool_after(c,c._m12_pool_frames)
		c._m12_pool_frames.clear()
	for e:Dictionary in b.enemies:
		var rec:Dictionary=e.get("m8_delay_frame",{})
		if rec.is_empty():continue
		e.erase("m8_delay_frame")
		if rec.tick!=b.tick or e.lane!=rec.lane or e.distance>=c.m.path_length(e.lane)-.001:continue
		var actual:float=e.distance-rec.at
		if actual<=0. or not is_equal_approx(e.slow,rec.strong):continue
		# Compare against the actual native step after all spacing/route work. A
		# local no-rain movement has identical speed flags and only alt slow.
		if absf(actual-float(c.speed(e))*float(c.m.STEP))>.001:continue
		var px:float=actual*(1.-float(rec.other))/(1.-float(rec.strong))-actual
		var g:Dictionary=c.unit_at(rec.owner)
		if px>.0001 and not g.is_empty():
			c.m67_direct(g,"rain_net_step",e.id,px,rec.req,"road_px","realized",{"no_rain_slow":rec.other,"with_rain_slow":rec.strong})
			realized.append({"source":g.id,"target":e.id,"net_px":px})
	return realized
