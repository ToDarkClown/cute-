extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m12_benefit_evidence.gd
## Diagnostic-only. No damage, shield, movement, or visual is applied here.
const Rain=preload("res://scripts/garden_guard/m13/generated/core/m8_rain_flight.gd")

static func enabled(c)->bool:
	return c.m.state.battle.get("m12_trial",false) and c.m67_recording()

# After rescue has possibly added its shield, immediately before the native hit.
# Counting the consumed pool also works on later hits and ignores expired shields.
static func shield_snapshot(c,guard:Dictionary)->Dictionary:
	var before:Dictionary={}
	for k in guard.get("shield_pools",{}):
		var pool:Dictionary=guard.shield_pools[k]
		if str(k).begins_with("m8leaf_") and pool.until>c.m.state.battle.tick and pool.amount>0:before[k]=int(pool.amount)
	return before

static func shield_settled(c,guard:Dictionary,before:Dictionary)->void:
	for k in before:
		var spent:=int(before[k])-int(guard.shield_pools.get(k,{}).get("amount",0))
		if spent<=0:continue
		var owner:Dictionary=c.unit_at(int(str(k).trim_prefix("m8leaf_")))
		if not owner.is_empty() and c.route(owner)=="healer_leaf":
			c.m67_direct(owner,"leaf_shield_absorbed",guard.id,spent,1,"shield_hp","realized")

# Receipt for the *additional* travel prevented by the relocated pool.
# Old circle until its old expiry is the counterfactual, all other slows remain.
# Only independently verifiable, uncrowded, unblocked ordinary steps qualify.
static func pool_before(c)->Array:
	var frames:Array=[]
	var b:Dictionary=c.m.state.battle
	for z:Dictionary in b.zones:
		if not z.has("m12_old_pool") or int(z.until)<=b.tick:continue
		var prev:Dictionary=z.m12_old_pool
		var owner:Dictionary=c.unit_at(z.owner)
		if owner.is_empty() or c.route(owner)!="deepseek_pool":continue
		var center:=Vector2(z.x,z.y)
		var r2:=float(z.radius)*float(z.radius)
		var wet:bool="wetland" in c.m.level().enabled_terrain
		var wet_ratio:=.35 if "rain_channels" in b.get("mechanics",{}).get("rules",[]) else .15
		for e:Dictionary in b.enemies:
			if e.has("boss") or e.actor in ["roller","burrow_mole"] or e.get("cart_hunter",false) or not Rain.moving(c,e) or int(e.push_at)==b.tick:continue
			var pt:Vector2=c.pos(e)
			if pt.distance_squared_to(center)>r2 or (int(prev.until)>int(b.tick) and pt.distance_squared_to(prev.point)<=r2):continue
			var ambiguous:=false
			for other:Dictionary in b.enemies:
				if other.id!=e.id and other.hp>0 and c.pos(other).distance_squared_to(pt)<14400.:
					ambiguous=true;break
			if ambiguous:continue
			var alt:float=e.trap_slow if e.trap_until>b.tick else 0.
			for marker:Dictionary in e.s5_slows:alt=maxf(alt,float(marker.slow))
			for other:Dictionary in b.zones:
				if is_same(z,other):continue
				if pt.distance_squared_to(Vector2(other.x,other.y))<=float(other.radius)*float(other.radius):alt=maxf(alt,float(other.slow))
			if wet:
				for coord:Array in b.route.wetland_cells:
					if pt.distance_squared_to(Vector2(60+56*coord[0],88+56*coord[1]))<=841.:alt=maxf(alt,wet_ratio)
			if alt>=float(z.slow):continue
			frames.append({"g":owner,"e":e,"lane":e.lane,"at":e.distance,"tick":b.tick,"alt":alt,"slow":z.slow})
	return frames

static func pool_after(c,frames:Array)->void:
	for s:Dictionary in frames:
		var e:Dictionary=s.e
		if e.lane!=s.lane or c.m.state.battle.tick!=s.tick or e.distance>=c.m.path_length(e.lane)-.001 or not is_equal_approx(float(e.slow),float(s.slow)):continue
		var traveled:float=e.distance-s.at
		if traveled<=0 or absf(traveled-float(c.speed(e))*float(c.m.STEP))>.001:continue
		var delta:=traveled*(1.-float(s.alt))/(1.-float(s.slow))-traveled
		if delta>.0001:c.m67_direct(s.g,"tidal_relocated_step",e.id,delta,1,"road_px","realized",{"no_relocation_slow":s.alt,"actual_slow":s.slow})
