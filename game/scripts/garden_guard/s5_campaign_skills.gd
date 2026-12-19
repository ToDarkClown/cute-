extends RefCounted
## Campaign-only active skill revision. Existing IDs keep equipped slots, paid recipes and
## old in-flight snapshots intact. All counters are simulation ticks in the battle record.
const RoadScope=preload("res://scripts/garden_guard/s7_sluice_road_scope.gd")
const REVISION := 1
const EXTRA := [{"id":"quiet_whistle","name":"收声哨","icon":"s4_command_focus","target":"ground","unlock_after":"G018"},
	{"id":"store_bolt","name":"应急修补","icon":"heart_icon","target":"objective","unlock_after":"G025"}]
const CARDS := {
	"whistle_focus":{"name":"顺垄豆车","gate":"G002","target":"lane","radius":0,"hint":"点道路。豆车撞同一路的前三个地面来客。"},
	"radish_aid":{"name":"萝卜汤","gate":"G003","target":"guardian","radius":0,"hint":"点一名受伤守卫，先回一截血，接着再慢慢回一些。"},
	"grass_hedge":{"name":"扫叶大耙","gate":"G006","node":"hedge","target":"ground","radius":107,"hint":"点路面，把小怪推回各自的来路。首领和已被拦的小怪不动。"},
	"radish_decoy":{"name":"弹弓稻草人","gate":"G009","target":"placement","radius":145,"hint":"点路旁空地，放个不占守位的临时射手。只守这一路。"},
	"bean_bomb":{"name":"开工鼓","gate":"G012","node":"bomb","target":"ground","radius":118,"hint":"点守卫群，交战中的守卫加打一发，然后普攻更快。"},
	"quiet_whistle":{"name":"收声哨","gate":"G018","target":"ground","radius":108,"hint":"点投手或支援怪，让它们收招。也能打断首领尚未发出的冲撞。"},
	"store_bolt":{"name":"应急修补","gate":"G025","target":"objective","radius":79,"hint":"点受损的仓库、护筐或菜车，恢复 1 点耐久。不超过上限。"},
}
const ORDER := ["whistle_focus","radish_aid","grass_hedge","radish_decoy","bean_bomb","quiet_whistle","store_bolt"]
const CART_LENGTH := 174.0
const STRAW_RANGE := 145.0
const STRAW_LIFE := 146
const STRAW_INTERVAL := 22
const SOUP_FIRST := 23

static func open_now(cleared: Array, tree: Array, id: String, legacy: Array = []) -> bool:
	var card: Dictionary = CARDS[id]
	return card.gate in cleared or (card.has("node") and card.node in tree) or (id in ["whistle_focus","radish_aid","radish_decoy"] and id in legacy)

static func lane_at(m: RefCounted, p: Vector2, only_lane: int=-1) -> Dictionary:
	var best := INF
	var chosen := {}
	var paths: Array = m.map_data().paths
	for lane in paths.size():
		if only_lane>=0 and lane!=only_lane:continue
		var path: Array = paths[lane]
		var d := 0.0
		for i in range(1,path.size()):
			var a := Vector2(path[i-1][0],path[i-1][1])
			var z := Vector2(path[i][0],path[i][1])
			var snap := Geometry2D.get_closest_point_to_segment(p,a,z)
			var near := snap.distance_squared_to(p)
			if near < best:
				chosen={"lane":lane,"distance":d+a.distance_to(snap),"point":snap,"gap":sqrt(near)}
				best=near
			d+=a.distance_to(z)
	return chosen

static func cart_lane(m: RefCounted, p: Vector2, reach: float) -> Dictionary:
	var base := lane_at(m,p)
	var b: Dictionary = m.state.battle
	var sluice:=b.has("sluice_auto")
	var winner := base
	var nearest := INF
	# Exact road merges look like one lane. Prefer the nearest eligible group
	# on the shared stroke, not a lower numbering with no live targets.
	for index in m.map_data().paths.size():
		var candidate := lane_at(m,p,index)
		if candidate.is_empty() or absf(candidate.gap-base.gap)>1.5:continue
		if sluice and (not candidate.point.is_equal_approx(base.point) or not is_finite(RoadScope.delta(b,base.lane,base.distance,index,candidate.distance))):continue
		for e in b.enemies:
			if (e.lane!=index and not sluice) or not selectable(m,e):continue
			var along:float=e.distance-candidate.distance if e.lane==index else RoadScope.swept_delta(b,index,candidate.distance,e.lane,e.distance)
			if along < -20.0 or along > reach:continue
			var delta := absf(along)
			if delta < nearest:
				nearest=delta
				winner=candidate
	return winner

static func lane_span(m: RefCounted, lane: int, start: float, length: float) -> PackedVector2Array:
	var path: Array = m.map_data().paths[lane]
	var points := PackedVector2Array([m.enemy_position({"lane":lane,"distance":start})])
	var d := 0.0
	for i in range(1,path.size()):
		var z := Vector2(path[i][0],path[i][1])
		d+=Vector2(path[i-1][0],path[i-1][1]).distance_to(z)
		if d > start and d < start+length: points.append(z)
	points.append(m.enemy_position({"lane":lane,"distance":minf(start+length,m.path_length(lane))}))
	return points

static func selectable(m: RefCounted, e: Dictionary) -> bool:
	return m.targetable(e) and e.get("burrow_state","ground")=="ground"

static func aim_objective(m: RefCounted, p: Vector2, include_escort_home := true) -> Dictionary:
	var b: Dictionary = m.state.battle
	var targets: Array = []
	if b.goal.kind=="escort":
		var cart: Dictionary = b.goal.cart
		if cart.spawned and not cart.arrived:
			targets.append({"p":objective_feedback(m,-1),"which":-1,"hp":cart.hp,"maximum":cart.get("max_hp",6)})
	if b.goal.kind=="dual":
		for i in 2:
			targets.append({"p":objective_feedback(m,i),"which":i,"hp":b.goal.hp[i],"maximum":6})
	elif b.goal.kind!="escort" or include_escort_home:
		targets.append({"p":objective_feedback(m,0),"which":0,"hp":b.hp,"maximum":10})
	var best := 79.0
	var selected := {}
	for t in targets:
		var dist: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p,t.p,t.p-Vector2(0,42)))
		if dist<best:
			best=dist
			selected=t
	return selected

static func objective_feedback(m: RefCounted, which: int) -> Vector2:
	var b: Dictionary = m.state.battle
	var lane: int = which if b.goal.kind=="dual" else m.escort_lane() if b.goal.kind=="escort" else 0
	return m.enemy_position({"lane":lane,"distance":b.goal.cart.distance if which<0 else m.path_length(lane)})

static func close_first(m: RefCounted, p: Vector2, units: Array, guards: bool) -> void:
	units.sort_custom(func(a,c):
		var x: Vector2 = m.pad_position(a.pad) if guards else m.enemy_position(a)
		var y: Vector2 = m.pad_position(c.pad) if guards else m.enemy_position(c)
		var da := x.distance_squared_to(p)
		var dc := y.distance_squared_to(p)
		return da<dc if da!=dc else a.id<c.id)

static func silence_eligible(c: RefCounted, e: Dictionary) -> bool:
	var tick: int = c.m.state.battle.tick
	if e.has("boss"):
		return e.boss.skill=="charge" and e.boss.warning_until>=tick \
			and e.boss.get("quiet_phase",0)!=e.boss.phase
	return (e.actor in ["shell_thrower","chestnut_slinger","herb_snail"] or e.actor in c.m.Balance.SUPPORT_ENEMIES) \
		and e.get("quiet_until",0)<=tick

static func plan(c: RefCounted, id: String, p: Vector2, target: int) -> Dictionary:
	var m: RefCounted = c.m
	var b: Dictionary = m.state.battle
	if not CARDS.has(id) or b.phase!="battle" or not id in b.tools or not m.tool_open(id) \
			or b.commands_left<=0 or b.food<m.ACTIVE_SKILL_FOOD_COST:
		return {}
	if not p.is_finite() or not Rect2(0,0,961,541).has_point(p):return {}
	var units: Array = []
	var result := {"units":units,"at":p}
	var radius: float = CARDS[id].radius
	match id:
		"whistle_focus":
			var reach: float = CART_LENGTH + (25.0 if "whistle_duration" in b.tree else 0.0)
			var lane := cart_lane(m,p,reach)
			if lane.is_empty() or lane.gap>43:return {}
			# Cart follows one selected trace. Map co-located enemies onto the
			# same longitudinal axis (different entrances have different lengths).
			if not b.has("sluice_auto"):
				units=b.enemies.filter(func(e):return e.lane==lane.lane and e.distance>=lane.distance-20.0 and e.distance<=lane.distance+reach and selectable(m,e))
				units.sort_custom(func(a,z):return a.distance<z.distance if a.distance!=z.distance else a.id<z.id)
			else:
				var offsets: Dictionary={}
				for e in b.enemies:
					if not selectable(m,e):continue
					var along:=RoadScope.swept_delta(b,lane.lane,lane.distance,e.lane,e.distance)
					if along < -20.0 or along > reach:continue
					units.append(e)
					offsets[e.id]=along
				units.sort_custom(func(a,z):return offsets[a.id]<offsets[z.id] if offsets[a.id]!=offsets[z.id] else a.id<z.id)
			result.path=lane_span(m,lane.lane,lane.distance,reach)
			result.at=lane.point
			units=units.slice(0,3)
		"radish_aid":
			units=b.guardians.filter(func(g):return g.id==target and g.hp>0 and g.hp<m.stats(g.actor).hp and m.pad_position(g.pad).distance_to(p)<=104)
			if not units.is_empty():result.at=m.pad_position(units[0].pad)
		"grass_hedge":
			if lane_at(m,p).get("gap",INF)>54:return {}
			units=b.enemies.filter(func(e):return not e.has("boss") and e.distance>1.0 \
				and (selectable(m,e) or (e.actor=="burrow_mole" and e.burrow_state=="warning" and m.targetable(e))) \
				and c.can_control(e,true) and m.enemy_position(e).distance_to(p)<=radius)
			close_first(m,p,units,false)
			units=units.slice(0,6)
		"radish_decoy":
			var lane := lane_at(m,p)
			if lane.is_empty() or lane.gap<34 or lane.gap>105 or not b.get("skill_straw",{}).is_empty() \
					or not Rect2(22,28,916,486).has_point(p):return {}
			var pads: Array = m.map_data().pads
			for i in pads.size():
				if m.pad_position(i).distance_to(p)<29:return {}
			if not aim_objective(m,p,false).is_empty():return {}
			result.lane=lane.lane
			result.anchor=p
		"bean_bomb":
			radius=m.tool_radius(id)
			units=b.guardians.filter(func(g):return g.hp>0 and g.actor not in ["healer","bell"] and m.stats(g.actor).damage>0 and not m.Balance.frozen(g,b.tick) and g.get("drum_until",0)<=b.tick and m.pad_position(g.pad).distance_to(p)<=radius)
			close_first(m,p,units,true)
			units=units.slice(0,5)
		"quiet_whistle":
			units=b.enemies.filter(func(e):return selectable(m,e) and silence_eligible(c,e) and m.enemy_position(e).distance_to(p)<=radius)
			close_first(m,p,units,false)
			units=units.slice(0,5)
		"store_bolt":
			var goal := aim_objective(m,p)
			# Select the nearest objective first, even when full. Clicking a
			# healthy basket must never redirect a paid cast to its neighbour.
			if goal.is_empty() or goal.hp<=0 or goal.hp>=goal.maximum:return {}
			result.maximum=goal.maximum
			result.which=goal.which
			result.anchor=goal.p
			result.at=goal.p
	if units.is_empty() and not result.has("anchor"):return {}
	result.units=units
	return result

static func preview(c: RefCounted, id: String, p: Vector2, target: int) -> Array:
	var picked := plan(c,id,p,target)
	if picked.is_empty():return []
	if picked.has("anchor"):return [{"id":-1,"skill_anchor":picked.anchor}]
	return picked.units

static func soup_heal(m: RefCounted, g: Dictionary, raw: int, periodic := false) -> int:
	var amount := mini(raw,m.stats(g.actor).hp-g.hp)
	if amount<=0:return 0
	g.hp+=amount
	m.metric("heal",amount)
	var p: Vector2=m.pad_position(g.pad)
	m.events.append({"kind":"aid","to":g.id,"amount":amount,"position":[p.x,p.y],"compact_tick":periodic})
	return amount

static func hit_straw(c: RefCounted) -> void:
	var m: RefCounted = c.m
	var b: Dictionary = m.state.battle
	var straw: Dictionary = b.get("skill_straw",{})
	if straw.is_empty() or straw.next>b.tick:return
	var at := Vector2(straw.x,straw.y)
	var foot:float=-1.0
	var sluice:=b.has("sluice_auto")
	var eligible:Array=[]
	for candidate in b.enemies:
		if candidate.lane!=straw.lane and not sluice:continue
		if not selectable(m,candidate) or m.enemy_position(candidate).distance_squared_to(at)>STRAW_RANGE*STRAW_RANGE:continue
		if candidate.lane!=straw.lane:
			# A ready but idle decoy needn't project onto the route every tick.
			if foot<0.0:foot=lane_at(m,at,straw.lane).distance
			if not is_finite(RoadScope.delta(b,straw.lane,foot,candidate.lane,candidate.distance)):continue
		eligible.append(candidate)
	if eligible.is_empty():return
	eligible.sort_custom(c.urgent)
	var e: Dictionary = eligible[0]
	var dst: Vector2 = m.enemy_position(e)
	straw.next=b.tick+STRAW_INTERVAL
	c.apply_attack(c.action(-97,e.id,11,"tool","straw","physical"),{})
	m.events.append({"kind":"skill_straw_shot","position":[at.x,at.y],"target":[dst.x,dst.y]})

static func tick_effects(c: RefCounted) -> void:
	var m: RefCounted = c.m
	var b: Dictionary = m.state.battle
	if not b.get("skill_straw",{}).is_empty():
		if b.skill_straw.until<=b.tick:b.skill_straw={}
		else:hit_straw(c)
	for g in b.guardians:
		if not g.has("soup_left") or g.soup_left<=0:continue
		if g.hp<=0:
			g.erase("soup_left")
			g.erase("soup_at")
		elif g.soup_at<=b.tick:
			soup_heal(m,g,3,true)
			g.soup_left-=1
			g.soup_at=b.tick+20

static func cast(c: RefCounted, id: String, p: Vector2, target: int) -> bool:
	var picked := plan(c,id,p,target)
	if picked.is_empty():return false
	var m: RefCounted = c.m
	var b: Dictionary = m.state.battle
	var units: Array = picked.units
	var fx: Array = []
	m.record_tool_cast(id,units)
	match id:
		"whistle_focus":
			for i in units.size():
				var e: Dictionary = units[i]
				var raw: int = [28,19,13][i] + m.whistle_damage()-24
				var hit: int = c.apply_attack(c.action(-99,e.id,raw,"tool","tool","physical",0),{})
				var at: Vector2 = m.enemy_position(e)
				fx.append({"id":e.id,"point":[at.x,at.y],"hp_change":-hit,"control_ticks":0})
		"radish_aid":
			var g: Dictionary = units[0]
			var got := soup_heal(m,g,maxi(1,SOUP_FIRST+m.aid_heal()-32))
			g.soup_left=3
			g.soup_at=b.tick+20
			fx.append({"id":g.id,"point":[picked.at.x,picked.at.y],"hp_change":got,"control_ticks":0})
		"grass_hedge":
			for e in units:
				var origin: Vector2 = m.enemy_position(e)
				c.reserve_control(e,true)
				var pushed: float = minf(e.distance,46.0 if e.elite else 92.0)
				e.distance-=pushed
				if pushed > 0.0:
					if e.actor == "burrow_mole" and e.burrow_state == "warning":
						c.cancel_mole_dive(e)
					elif e.actor == c.m.Balance.CHESTNUT:
						c.Ember.interrupt(c,e)
					elif (e.actor == c.Clover.ID and c.Clover.active(b)) or c.HareFormation.active(b,e):
						c.interrupt_support(e)
				b.report.push_distance+=pushed
				var dest: Vector2 = m.enemy_position(e)
				fx.append({"id":e.id,"point":[dest.x,dest.y],"from":[origin.x,origin.y]})
		"radish_decoy":
			b.skill_straw={"x":p.x,"y":p.y,"lane":picked.lane,"until":b.tick+STRAW_LIFE,"next":b.tick}
			hit_straw(c)
		"bean_bomb":
			for g in units:
				var at: Vector2 = m.pad_position(g.pad)
				var valid: Array = c.valid_enemies(g)
				var next: Dictionary = valid[0] if not valid.is_empty() else {}
				g.drum_until=b.tick+90+clampi(m.bomb_damage()-36,0,24)
				var shot: Dictionary = {"from":[at.x,at.y],"point":[at.x,at.y],"id":g.id}
				if not next.is_empty():
					var dst: Vector2 = m.enemy_position(next)
					shot.point=[dst.x,dst.y]
					var values: Dictionary = c.values(g)
					# A bonus normal shot; it cannot advance the guardian's own
					# sequence, reset cooldown, copy splash or trigger a special.
					var hit: int = c.apply_attack(c.action(g.id,next.id,values.damage,g.actor,"drum",values.damage_type),{})
					if hit>0:
						g.target=next.id
						m.pose(g,"attack",7)
				fx.append(shot)
		"quiet_whistle":
			for e in units:
				var at: Vector2 = m.enemy_position(e)
				if e.has("boss"):
					e.boss.quiet_phase=e.boss.phase
					e.boss.warning_until=-1
					e.boss.ready=b.tick+85
					c.notice(b,"冲锋已被打断",{"kind":"boss_interrupt","boss":e.boss.id})
				else:
					e.quiet_until=b.tick+90
					if e.actor==m.Balance.CHESTNUT:
						c.Ember.interrupt(c,e)
					if e.get("throw_at",-1)>=0:c.interrupt_throw(e)
					if e.get("cast_at",-1)>=0:c.interrupt_support(e)
					if e.actor=="herb_snail":c.interrupt_snail(e)
				fx.append({"id":e.id,"point":[at.x,at.y]})
		"store_bolt":
			if picked.which==-1:b.goal.cart.hp=mini(picked.maximum,b.goal.cart.hp+1)
			elif b.goal.kind=="dual":b.goal.hp[picked.which]=mini(picked.maximum,b.goal.hp[picked.which]+1)
			else:b.hp=mini(picked.maximum,b.hp+1)
	var impact: Vector2 = picked.at
	var event := {"kind":"s5_tool","tool":id,"position":[impact.x,impact.y],"skill_revision":REVISION,
		"fx_radius":m.tool_radius(id),"fx_targets":fx,"skill_path":picked.get("path",PackedVector2Array())}
	if id=="store_bolt":
		event.repair_which=picked.which
		event.repair_amount=1
	m.events.append(event)
	return true
