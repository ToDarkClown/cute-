extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m10_spacing.gd
## M10-only physical crowd. Native movement owns all attacks, range, control,
## knockback, gates, tunnels, and destination decisions. Only ordinary positive
## movement may yield part of this tick; lateral feet stay on the road.
const GRID:=80.0
const STEER:=2.8
const ROAD_SIDE:=22.0
const MAX_WAIT_TICKS:=14
const BODY:={
	"slime":Vector2(49.7,39.4),"shell_slime":Vector2(49.7,39.4),
	"armadillo":Vector2(61.2,38.8),"roller":Vector2(61.2,38.8),
	"sprout_slime":Vector2(62.6,57.5),"slimelet":Vector2(62.6,57.5),
	"herb_snail":Vector2(63.2,66.3),"burrow_mole":Vector2(53.7,63.6),
	"shell_thrower":Vector2(63.9,64.6),"clover_medic":Vector2(38.5,51.2),
	"wind_hare":Vector2(44.6,49.5),"brass_beetle":Vector2(50.8,49.2),
	"frost_moth":Vector2(56.0,49.0),"chestnut_slinger":Vector2(51.0,63.2)
}
# Source: tools/m10_measure_enemy_bodies.py, nontransparent connected body,
# 1st–99th percentile projected width/height, real normal display scale.
# Bosses with authored special art are immovable yielding anchors; their
# conservative envelope is never used to shrink/reposition their actual body.
static func body(actor:String,boss:bool=false)->Vector2:
	var extent:Vector2=BODY.get(actor,Vector2(50,50))
	return extent*1.5 if boss else extent

# RegionalBoss draws 512x384 portraits into width × .75*width (not
# the ordinary ActorView scale). The values below are rounded-up maxima
# of alpha-core measurements across authored idle/cast frames, not full
# transparent canvases. Frost uses its static authored primitive bounds.
const REGIONAL_BODY:={
	"G050":["iron_shell",Vector2(91,65)],
	"G100":["furrow_ram",Vector2(91,69)],
	"G150":["bramble_caller",Vector2(101,68)],
	"G200":["lantern_warden",Vector2(101,69)],
	"G300":["root_caller",Vector2(102,84)]
}
static var _boss_art_exists:Dictionary={}
static func entity_body(m,e:Dictionary)->Vector2:
	if not e.has("boss"):return body(e.actor)
	var b:Dictionary=m.state.battle
	var level:String=b.get("level","")
	var id:String=e.boss.get("id","")
	if level=="G250" and id=="frost_ram":return Vector2(102,74)
	# Mirror the source presentation's actual profile predicate, including
	# the conditional G156/G266 art reuse; do not invent a skin by boss id.
	if level in ["G156","G266"] and b.get("balance_snapshot",{}).has("regional_boss_block_revision"):
		level="G100" if level=="G156" else "G150"
	var spec:Array=REGIONAL_BODY.get(level,[])
	if not spec.is_empty() and spec[0]==id:
		if not _boss_art_exists.has(level):
			_boss_art_exists[level]=ResourceLoader.exists("res://assets/garden_guard_s7_5b/"+level.to_lower()+"/idle.png","Texture2D")
		if _boss_art_exists[level]:return spec[1]
	# Other six signed boss nodes use ordinary ActorView at 1.02;
	# ordinary reference .68 -> 1.5 exactly. Not a boss-skill hitbox.
	return body(e.actor,true)

static func key(p:Vector2)->Vector2i:
	return Vector2i(floori(p.x/GRID),floori(p.y/GRID))

static func torso(foot:Vector2,size:Vector2)->Vector2:
	return foot-Vector2(0,size.y*.47)

static func overlap_torsos(a:Vector2,s:Vector2,b:Vector2,t:Vector2)->float:
	# Same float operations/order as overlap(); a disjoint axis makes one
	# clamped intersection span exactly zero. We can omit the remaining
	# arithmetic only in that proven zero case, no threshold approximation.
	var delta:Vector2=(a-b).abs()
	var span:Vector2=(s+t)*.5
	if delta.x>=span.x or delta.y>=span.y:return 0.
	var ix:=maxf(0.,minf(minf(s.x,t.x),span.x-delta.x))
	var iy:=maxf(0.,minf(minf(s.y,t.y),span.y-delta.y))
	return ix*iy/maxf(1.,minf(s.x*s.y,t.x*t.y))

static func overlap(a:Vector2,s:Vector2,b:Vector2,t:Vector2)->float:
	# Measured opaque-core body rect, not the transparent canvas.
	return overlap_torsos(torso(a,s),s,torso(b,t),t)

static func add(bins:Dictionary,p:Vector2,row:Dictionary)->void:
	var k:=key(p)
	if not bins.has(k):bins[k]=[]
	# Final settled position never changes again within this occupancy pass.
	# Cache exactly the projected center which overlap() would recalculate.
	row.torso_point=torso(p,row.size)
	bins[k].append(row)

static func nearby(bins:Dictionary,p:Vector2)->Array:
	var k:=key(p);var a:Array=[]
	for x in range(-1,2):
		for y in range(-1,2):
			var cell:=Vector2i(k.x+x,k.y+y)
			if bins.has(cell):a.append_array(bins[cell])
	return a

static func direction(m,e:Dictionary)->Vector2:
	var d:float=e.distance;var lane:int=e.lane
	var a:Vector2=m.centerline({"lane":lane,"distance":maxf(0.,d-5.)})
	var z:Vector2=m.centerline({"lane":lane,"distance":minf(m.path_length(lane),d+5.)})
	return a.direction_to(z) if not a.is_equal_approx(z) else Vector2.RIGHT

static func projected(row:Dictionary)->Vector2:
	# entry_defer/spawn_side build their own rows, not grid rows.
	if row.has("torso_point"):return row.torso_point
	return torso(row.p,row.size)

static func max_overlap(p:Vector2,size:Vector2,neighbors:Array)->float:
	var worst:=0.
	var a_point:=torso(p,size)
	for a:Dictionary in neighbors:
		worst=maxf(worst,overlap_torsos(a_point,size,projected(a),a.size))
		# Both clamped spans can never exceed the smaller corresponding
		# side, hence ratio <=1. A following body cannot exceed this max.
		if worst>=1.:break
	return worst

static func exact_candidate_overlap(p:Vector2,size:Vector2,neighbors:Array,cache:Dictionary)->float:
	# Only exactly identical world feet are reused, never quantized coords.
	# Grid/neighbor set remains stable throughout the candidate loop.
	if neighbors.is_empty():return 0.
	if cache.has(p):return cache[p]
	var amount:=max_overlap(p,size,neighbors)
	cache[p]=amount
	return amount

static func entry_defer(m,s:Dictionary)->bool:
	# Pending is native, and a closed/crowded entrance only defers a truly
	# ordinary direct arrival. Real warnings and scripted births are immutable.
	if s.get("boss",false) or s.has("counterraid_group") or s.get("cart_hunter",false) or s.has("ambush_progress") or s.has("distance") or s.enemy in ["shell_thrower","chestnut_slinger","burrow_mole"]:return false
	if not s.has("at_tick"):return false
	var b:Dictionary=m.state.battle
	var due:int=s.get("m10_entry_due",s.at_tick)
	var lane:int=s.lane
	var mouth:Vector2=m.centerline({"lane":lane,"distance":0.})
	# Native processes scheduled rows before deferred rows. If an older
	# ordinary cohort is already waiting at this same physical mouth, let
	# it go first; reserve scripted bosses/ambushes/throws at their signed time.
	var ordered_wait:=false
	for pending:Dictionary in b.pending:
		if pending.has("m10_entry_due") and int(pending.m10_entry_due)<due and m.centerline({"lane":int(pending.lane),"distance":0.}).is_equal_approx(mouth):
			ordered_wait=true;break
	for e:Dictionary in b.enemies:
		if int(e.get("m10_birth_tick",-1))==b.tick and e.get("m10_birth_mouth",Vector2.INF).is_equal_approx(mouth):
			ordered_wait=true;break
	if ordered_wait:
		var later:=s.duplicate(true)
		later.at_tick=b.tick+1
		later.m10_entry_due=due
		b.pending.append(later)
		return true
	if b.tick-due>=MAX_WAIT_TICKS:return false
	var f:=direction(m,{"lane":lane,"distance":0.})
	var perp:=f.orthogonal()
	var size:=body(s.enemy)
	var nearby_rows:Array=[]
	for e:Dictionary in b.enemies:
		if e.hp<=0 or e.burrow_state=="underground":continue
		var p:Vector2=m.enemy_position(e)
		if p.distance_squared_to(mouth)>4900.:continue
		nearby_rows.append({"p":p,"size":entity_body(m,e)})
	if nearby_rows.is_empty():return false
	for side:float in [-ROAD_SIDE,0.,ROAD_SIDE]:
		if max_overlap(mouth+perp*side,size,nearby_rows)<.62:return false
	var later:=s.duplicate(true)
	later.at_tick=b.tick+1
	later.m10_entry_due=due
	b.pending.append(later)
	return true

static func spawn_side(m,e:Dictionary)->void:
	# At the instant of normal birth the unit has not yet become visible. A
	# free lateral foot gives room to an already moving leader at this entry.
	# Never move a boss/pending split/ambush to a new spawn point.
	if e.has("boss") or e.get("cart_hunter",false) or float(e.distance)>1.:return
	var center:Vector2=m.centerline(e);var f:=direction(m,e)
	var near:Array=[]
	for a:Dictionary in m.state.battle.enemies:
		if a.id==e.id or a.hp<=0 or a.burrow_state=="underground":continue
		var p:Vector2=m.enemy_position(a)
		if p.distance_squared_to(center)<4900.:near.append({"p":p,"size":entity_body(m,a)})
	if near.is_empty():return
	var chosen:=Vector2.ZERO;var best:=INF
	for s:float in [0.,-ROAD_SIDE,ROAD_SIDE]:
		var off:=f.orthogonal()*s
		var score:=max_overlap(center+off,body(e.actor),near)+absf(s)*.0012
		if score<best:best=score;chosen=off
	e.m67_side=chosen
	e.m10_side_goal=chosen

static func settle(m,before:Dictionary)->void:
	var rows:Array=[];var grid:Dictionary={}
	var b:Dictionary=m.state.battle
	for e:Dictionary in b.enemies:
		if e.hp<=0 or e.burrow_state=="underground":continue
		var old:Vector2=e.get("m67_side",Vector2.ZERO)
		var past:Vector2=before.get(e.id,Vector2(e.lane,e.distance))
		var d:float=e.distance;var step:=d-past.y
		var center:Vector2=m.centerline(e)
		var f:=direction(m,e)
		var row:Dictionary={"unit":e,"center":center,"p":center+old,"size":entity_body(m,e),"dir":f,"step":step,"past":past,"remaining":m.path_length(e.lane)-d}
		# Stopped bodies have priority as actual obstacles. Bosses, native
		# push/charge, cart hunters and emerging moles keep native distance.
		row.anchor=step<=0.00001 or int(past.x)!=e.lane or step>=12. or e.has("boss") or e.get("cart_hunter",false) or e.burrow_state!="ground"
		if row.anchor:
			# Keep the existing lateral foot stable through control. Do not
			# snap a pushed, casting, blocked or gate-switching unit to center.
			add(grid,row.p,row)
		else:
			rows.append(row)
	# Most advanced actual destination first. Shared tails therefore honor
	# the leader regardless of its birth index or which entrance it used.
	rows.sort_custom(func(a,c):
		return a.remaining<c.remaining if not is_equal_approx(a.remaining,c.remaining) else a.unit.id<c.unit.id)
	for row:Dictionary in rows:
		var e:Dictionary=row.unit
		var center:Vector2=row.center;var old:Vector2=e.get("m67_side",Vector2.ZERO)
		var f:Vector2=row.dir;var side:=f.orthogonal();var size:Vector2=row.size
		var close:Array=nearby(grid,center)
		var chosen:=Vector2.ZERO;var best:=INF
		# Reuse the previous lane commitment to avoid weave/jitter. Evaluate
		# both the fully reached foot and the next continuous movement.
		var goal:Vector2=e.get("m10_side_goal",old)
		var carry:=clampf(goal.dot(side),-ROAD_SIDE,ROAD_SIDE)
		var scores:Dictionary={}
		var candidates:Array[float]=[carry,0.,-ROAD_SIDE,ROAD_SIDE]
		for i:int in candidates.size():
			var t:float=candidates[i]
			# Duplicate scalar candidates have identical score and the
			# original strict less-than never preferred the later tie.
			if i>0 and t==carry:continue
			var offset:Vector2=side*t
			var next:=old.move_toward(offset,STEER)
			var score:=exact_candidate_overlap(center+offset,size,close,scores)*1.25+exact_candidate_overlap(center+next,size,close,scores)*.75+offset.distance_to(goal)*.003+absf(t)*.001
			if score<best:best=score;chosen=offset
		e.m10_side_goal=chosen
		var next:=old.move_toward(chosen,STEER)
		var lost:=0.
		var debt:float=e.get("m10_lane_debt",0.)
		# Bounded courtesy braking only behind a same-direction leader,
		# even if the source lane of the shared exit differs. A slow/blocked
		# body already exerted its native movement rule; we never move it.
		# Do not reduce a destination-reaching tick (avoids delayed leaks).
		if row.remaining>2. and not close.is_empty():
			var scale:=1.0
			var next_foot:=center+next
			var next_core:=torso(next_foot,size)
			var choice_core:=torso(center+chosen,size)
			for lead:Dictionary in close:
				var delta:Vector2=lead.p-next_foot;var forward:=delta.dot(f)
				if forward<0 or forward>70. or lead.dir.dot(f)<.65:continue
				var lead_core:=projected(lead)
				var gap:=overlap_torsos(next_core,size,lead_core,lead.size)
				if gap>.25:
					# A free passing flank is allowed to proceed at native pace.
					var escape:=overlap_torsos(choice_core,size,lead_core,lead.size)
					if escape>.24:
						scale=minf(scale,clampf(1.-(gap-.25)*1.35,.12,1.))
			var step:float=row.step
			# A strict lifetime displacement budget, repaid only in clear
			# road. Never indefinitely queue behind a caster or interceptor.
			lost=minf(step*(1.-scale),maxf(0.,56.-debt))
			if lost>0.0001:
				e.distance-=lost
				debt+=lost
				center=m.centerline(e)
		elif close.is_empty() and debt>0. and not b.has("sluice_auto"):
			var repay:=minf(debt,minf(float(row.step)*.12,maxf(0.,float(row.remaining)-1.0)))
			if repay>0.:
				e.distance+=repay;debt-=repay;center=m.centerline(e)
		e.m10_lane_debt=debt
		e.m67_side=next
		row.p=center+next
		row.center=center
		add(grid,row.p,row)

