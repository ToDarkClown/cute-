extends "res://scripts/garden_guard/s2_frozen/model.gd"
## S3 transactions and 20 Hz combat. S1/S2 scenes retain the frozen loop.
const Frozen = preload("res://scripts/garden_guard/s2_frozen/model.gd")
const S3_POSE_SPECS={"attack":[6,8],"hurt":[2,8],"celebrate":[4,6]}
var old_data: Dictionary

func _init() -> void:
	old_data = normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/s2_frozen/content.json")))
	data = normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/s3_frozen/content.json")))
	state = fresh()

func fresh() -> Dictionary:
	var s = super.fresh()
	s.schema_version=3; s.content_version="GG1.1.0-s3"
	s.profile.s3_events=[]; s.profile.badges=[]
	s.camp.decor_slots={"A":"","B":"","C":""}
	return s

func is_s3() -> bool:
	return state.battle.get("ruleset", "S3")=="S3"

func level(id: String = "") -> Dictionary:
	if id.is_empty():
		id=state.battle.get("level","L01")
		return lookup(data.levels if is_s3() else old_data.levels,id)
	return lookup(data.levels,id)

func map_data() -> Dictionary:
	return lookup(data.maps if is_s3() else old_data.maps,state.battle.get("map","M01"))

func definition(actor: String, guardian: bool = true) -> Dictionary:
	var source=data if is_s3() else old_data
	return lookup(source.guardians if guardian else source.enemies,actor)

func team_cap() -> int:
	return int(state.battle.get("team_cap",4)) if is_s3() else 4

func unlock_requirement(actor: String) -> String:
	var spec=lookup(data.guardians,actor)
	if spec.has("unlock_after"):return spec.unlock_after
	for mission in data.levels:
		if actor in mission.get("first_clear_unlocks",[]):return mission.id
	return "初始"

func pose(entity: Dictionary, name: String, ticks: int) -> void:
	if is_s3() and entity.actor in ["mushroom","bell"] and S3_POSE_SPECS.has(name):
		var timing=S3_POSE_SPECS[name]
		ticks=int(ceil(timing[0]/float(timing[1])/STEP))
	super.pose(entity,name,ticks)

func start_mission(assist: bool = false, level_id: String = "L01") -> bool:
	if not super.start_mission(assist,level_id): return false
	var b=state.battle; var l=lookup(data.levels,level_id)
	b.ruleset="S3"; b.balance_revision=data.balance_revision
	b.team_cap=l.team_cap; b.hp_multiplier=l.hp_multiplier; b.facilities=[]
	grant_s3()
	return true

func migrate(old: Dictionary) -> Dictionary:
	var s=normalize(old.duplicate(true))
	if s.schema_version==1: s=Frozen.new().migrate(s)
	if s.schema_version==2:
		s.schema_version=3; s.content_version="GG1.1.0-s3"
		s.profile.s3_events=[]; s.profile.badges=[]
		s.camp.decor_slots={"A":s.camp.decor,"B":"","C":""}
	var before=state; state=s; grant_s3(); state=before
	return s

func grant_s3() -> void:
	for g in data.guardians:
		if not g.id in ["mushroom","bell"]: continue
		var event="s3_unlock_"+g.id
		if g.unlock_after in state.profile.cleared and not event in state.profile.s3_events:
			state.profile.s3_events.append(event)
			if not g.id in state.profile.unlocked: state.profile.unlocked.append(g.id)

func unlock_clear(id: String) -> void:
	super.unlock_clear(id)
	if state.schema_version==3: grant_s3()
	if id.begins_with("C"):
		var badge=lookup(data.levels,id).get("badge","")
		if not badge.is_empty() and not badge in state.profile.badges: state.profile.badges.append(badge)

func stats(actor: String) -> Dictionary:
	var d=definition(actor).duplicate(true)
	var multiplier=1.0
	for id in state.battle.get("upgrades",[]):
		var u=lookup(data.upgrades if is_s3() else old_data.upgrades,id)
		if u.is_empty() or u.target!=actor: continue
		if u.stat=="cooldown_multiplier": multiplier*=u.amount
		else: d[u.stat]=d.get(u.stat,0)+u.amount
	if d.has("interval_ticks"): d.interval_ticks=maxi(1,int(round(d.interval_ticks*multiplier)))
	if d.has("block"): d.block=mini(2,d.block)
	if d.has("slow"): d.slow=minf(.5,d.slow)
	return d

func effective_interval(g: Dictionary) -> int:
	var base=float(definition(g.actor).interval_ticks);var multiplier=1.0
	for id in state.battle.upgrades:
		var u=lookup(data.upgrades,id)
		if u.target==g.actor and u.stat=="cooldown_multiplier": multiplier*=u.amount
	if g.get("buff_until",0)>state.battle.tick: multiplier*=g.get("buff_multiplier",1.0)
	return maxi(1,int(round(base*multiplier)))

func place(actor: String, pad: int, moving_id: int = -1) -> bool:
	if not is_s3():
		if not actor in ["bigmouth","healer","longneck","fog"]: return false
		return super.place(actor,pad,moving_id)
	if not placement_error(actor,pad,moving_id).is_empty(): return false
	var b=state.battle
	if moving_id>=0:
		for g in b.guardians:
			if g.id==moving_id and g.actor==actor: g.pad=pad; return true
		return false
	b.food-=definition(actor).cost
	b.guardians.append({"id":b.next_id,"actor":actor,"pad":pad,"hp":stats(actor).hp,"cooldown":0,"target":-1,"pose":"idle","pose_until":0,"buff_until":0,"buff_multiplier":1.0})
	b.next_id+=1
	return true

func placement_error(actor: String, pad: int, moving_id: int = -1) -> String:
	var b=state.battle
	if b.is_empty() or b.phase!="prep": return "守护进行时不能布阵"
	if not actor in state.profile.unlocked or definition(actor).is_empty(): return "伙伴尚未解锁"
	if pad<0 or pad>=map_data().pads.size(): return "请选择草垫守位"
	for g in b.guardians:
		if g.pad==pad and g.id!=moving_id: return "这个守位已有伙伴"
	if moving_id<0 and b.guardians.size()>=team_cap(): return "已满员 · 上限%d位" % team_cap()
	if moving_id<0 and b.food<definition(actor).cost: return "筹备粮不足 · 需要%d粮" % definition(actor).cost
	return ""

func can_start() -> bool:
	if not is_s3(): return super.can_start()
	for g in state.battle.guardians:
		if g.hp>0 and stats(g.actor).get("damage",0)>0: return true
	return false

func reward_candidates() -> Array:
	if not is_s3():
		var current=data;data=old_data;var result=super.reward_candidates();data=current;return result
	var b=state.battle;var pool: Array=[]
	for u in data.upgrades:
		if u.id in b.upgrades: continue
		if u.target in ["bigmouth","healer","longneck","fog","mushroom","bell"] and not u.target in state.profile.unlocked: continue
		if u.id=="repair" and b.hp>=10: continue
		pool.append(u.id)
	var rng=RandomNumberGenerator.new();rng.seed=b.seed+7919*b.wave
	var result: Array=[]
	while not pool.is_empty() and result.size()<3:
		var index=rng.randi_range(0,pool.size()-1);result.append(pool[index]);pool.remove_at(index)
	return result

func facility_position(slot: int) -> Vector2:
	var e={"lane":slot,"distance":path_length(slot)*map_data().facility_path_fraction[slot]}
	return enemy_position(e)

func equip_facility(slot: int, id: String) -> bool:
	var b=state.battle
	if not is_s3() or b.phase!="prep" or not slot in [0,1]: return false
	var existing: Dictionary={}
	for f in b.facilities:
		if f.slot_id==slot: existing=f; break
	if not existing.is_empty() and existing.facility_id==id: return false
	var spec=lookup(data.facilities,id)
	if not id.is_empty() and spec.is_empty(): return false
	var refund=0 if existing.is_empty() else lookup(data.facilities,existing.facility_id).cost
	var cost=0 if id.is_empty() else spec.cost
	if b.food+refund<cost: return false
	if existing.is_empty() and id.is_empty(): return false
	b.food+=refund-cost
	if not existing.is_empty(): b.facilities.erase(existing)
	if not id.is_empty(): b.facilities.append({"slot_id":slot,"facility_id":id,"wave_id":b.wave,"state":"armed","trigger_event":""})
	return true

func set_decor(slot: String, id: String) -> bool:
	if not slot in ["A","B","C"] or (not id.is_empty() and not id in state.profile.decor): return false
	var slots=state.camp.decor_slots.duplicate()
	for key in slots:
		if not id.is_empty() and slots[key]==id: slots[key]=""
	slots[slot]=id
	state.camp.decor_slots=slots;state.camp.decor=slots.A
	return true

func collect_facilities(damage: Dictionary) -> void:
	var b=state.battle
	for f in b.facilities:
		if f.state!="armed": continue
		var d=lookup(data.facilities,f.facility_id); var p=facility_position(f.slot_id);var nearby: Array=[]
		for e in b.enemies:
			if e.hp>0 and enemy_position(e).distance_to(p)<=d.radius: nearby.append(e)
		nearby.sort_custom(func(a,c):
			var ad=enemy_position(a).distance_squared_to(p);var cd=enemy_position(c).distance_squared_to(p)
			return ad<cd if not is_equal_approx(ad,cd) else a.id<c.id)
		if nearby.is_empty(): continue
		f.state="used";f.trigger_event=b.id+"_w%d_f%d" % [b.wave,f.slot_id]
		var ids: Array=[]
		for e in nearby.slice(0,d.get("max_targets",nearby.size())):
			ids.append(e.id)
			if f.facility_id=="root_trap": e.trap_slow=d.slow;e.trap_until=b.tick+d.duration_ticks+1
			else: damage[e.id]=damage.get(e.id,0)+maxi(1,d.damage-definition(e.actor,false).get("armor",0))
		events.append({"kind":"facility","facility":f.facility_id,"slot":f.slot_id,"event_id":f.trigger_event,"targets":ids,"position":[p.x,p.y]})

func pulse_bells() -> void:
	var b=state.battle
	for bell in b.guardians:
		if bell.actor!="bell" or bell.hp<=0: continue
		bell.cooldown=maxi(0,bell.cooldown-1)
		if bell.cooldown>0: continue
		var d=stats("bell");var p=pad_position(bell.pad);var nearby: Array=[]
		for g in b.guardians:
			if g.hp>0 and stats(g.actor).get("damage",0)>0 and pad_position(g.pad).distance_to(p)<=d.radius: nearby.append(g)
		nearby.sort_custom(func(a,c):
			var ad=pad_position(a.pad).distance_squared_to(p);var cd=pad_position(c.pad).distance_squared_to(p)
			return ad<cd if not is_equal_approx(ad,cd) else a.id<c.id)
		var ids: Array=[]
		for g in nearby.slice(0,d.max_targets):
			g.buff_multiplier=minf(g.get("buff_multiplier",1.0) if g.get("buff_until",0)>b.tick else 1.0,d.interval_multiplier)
			g.buff_until=maxi(g.get("buff_until",0),b.tick+d.buff_ticks);ids.append(g.id)
		bell.cooldown=d.pulse_ticks;pose(bell,"attack",0)
		events.append({"kind":"bell_pulse","from":bell.id,"targets":ids,"position":[p.x,p.y]})

func finish_wave() -> void:
	var b=state.battle;var before=b.wave
	super.finish_wave()
	if not is_s3() or b.wave==before: return
	b.facilities=[]
	for g in b.guardians:
		g.buff_until=0;g.buff_multiplier=1.0
		if b.phase=="victory" and g.actor in ["mushroom","bell"]: pose(g,"celebrate",0)

func tick() -> void:
	if not is_s3(): super.tick(); return
	tick_s3()

func tick_s3() -> void:
	var b = state.battle
	if b.is_empty() or b.phase != "battle": return
	events = []
	var queue = level().waves[int(b.wave)].spawns
	while b.spawn_cursor < queue.size() and queue[int(b.spawn_cursor)].at_tick <= b.tick:
		var spawn = queue[int(b.spawn_cursor)]; var d = definition(spawn.enemy,false)
		b.enemies.append({"id":b.next_id,"actor":spawn.enemy,"lane":spawn.lane,"distance":0.0,"hp":int(ceil(d.hp*b.hp_multiplier)),"trap_slow":0.0,"trap_until":0,"cooldown":0,"target":-1,"pose":"move","pose_until":0,"free_ticks":0,"charged":false,"slow":0.0})
		b.next_id += 1; b.spawn_cursor += 1
	for e in b.enemies:
		e.slow=e.get("trap_slow",0.0) if e.get("trap_until",0)>b.tick else 0.0
		for g in b.guardians:
			if g.actor=="fog" and g.hp>0 and enemy_position(e).distance_to(pad_position(g.pad))<=stats("fog").radius: e.slow=maxf(e.slow,stats("fog").slow)
		if e.target == -1:
			e.free_ticks=e.get("free_ticks",0)+1
			if e.actor=="roller" and e.free_ticks>=60 and not e.charged: e.charged=true;pose(e,"curl",15)
			var speed=definition(e.actor,false).get("charge_speed",64) if e.get("charged",false) else definition(e.actor,false).speed
			e.distance += maxf(definition(e.actor,false).speed*.5,speed*(1.0-e.slow))*STEP
		if e.pose_until <= b.tick: e.pose = "move"
		if e.get("charged",false) and e.pose_until<=b.tick: e.pose="curled"
		e.target = -1
	# Recompute blockers by distance, then stable ID. One visitor per bigmouth.
	var occupied = {}
	var blocking_order=b.enemies.duplicate()
	blocking_order.sort_custom(func(a,c):
		var ap=a.distance/path_length(a.lane);var cp=c.distance/path_length(c.lane)
		return ap>cp if not is_equal_approx(ap,cp) else a.id<c.id)
	for e in blocking_order:
		var nearby: Array = []
		for g in b.guardians:
			if g.hp > 0 and g.actor == "bigmouth" and occupied.get(g.id,0)<stats("bigmouth").block:
				var distance = enemy_position(e).distance_to(pad_position(g.pad))
				if distance <= stats("bigmouth").radius: nearby.append({"g":g,"distance":distance})
		nearby.sort_custom(func(a,c): return a.distance < c.distance if not is_equal_approx(a.distance,c.distance) else a.g.id < c.g.id)
		if not nearby.is_empty():
			e.target = nearby[0].g.id; occupied[e.target] = occupied.get(e.target,0)+1
			e.free_ticks=0;e.charged=false
	var damage = {}; var heals = {}
	collect_facilities(damage)
	pulse_bells()
	for g in b.guardians:
		g.target = -1
		if g.pose_until <= b.tick: g.pose = "idle"
		if g.hp <= 0 or g.actor=="bell": continue
		g.cooldown = maxi(0,g.cooldown-1)
		var d = stats(g.actor)
		var candidates: Array = []
		if g.actor == "healer":
			for friend in b.guardians:
				if friend.hp > 0 and friend.hp < stats(friend.actor).hp and pad_position(friend.pad).distance_to(pad_position(g.pad)) <= d.radius: candidates.append(friend)
			candidates.sort_custom(func(a,c):
				var ar = float(a.hp)/stats(a.actor).hp; var cr = float(c.hp)/stats(c.actor).hp
				return ar < cr if not is_equal_approx(ar,cr) else a.id < c.id)
		else:
			for e in b.enemies:
				if enemy_position(e).distance_to(pad_position(g.pad)) <= d.radius: candidates.append(e)
			candidates.sort_custom(func(a,c):
				if a.target == g.id and c.target != g.id: return true
				if c.target == g.id and a.target != g.id: return false
				var ar = a.distance/path_length(a.lane); var cr = c.distance/path_length(c.lane)
				return ar > cr if not is_equal_approx(ar,cr) else a.id < c.id)
		if candidates.is_empty(): continue
		var target = candidates[0]; g.target = target.id
		if g.cooldown > 0: continue
		g.cooldown = effective_interval(g)
		if g.actor == "healer":
			heals[target.id] = heals.get(target.id,0)+d.heal
			pose(g,"heal",13); events.append({"kind":"heal","from":g.id,"to":target.id,"amount":d.heal})
		else:
			var targets: Array=[target]
			if g.actor=="mushroom":
				var center=enemy_position(target);var others: Array=[]
				for e in b.enemies:
					if e.id!=target.id and enemy_position(e).distance_to(center)<=d.splash_radius: others.append(e)
				others.sort_custom(func(a,c):
					var ad=enemy_position(a).distance_squared_to(center);var cd=enemy_position(c).distance_squared_to(center)
					return ad<cd if not is_equal_approx(ad,cd) else a.id<c.id)
				targets.append_array(others.slice(0,d.max_targets-1))
				events.append({"kind":"mushroom_attack","from":g.id,"to":target.id,"position":[center.x,center.y]})
			for victim in targets:
				var amount=maxi(1,d.damage-definition(victim.actor,false).get("armor",0))
				damage[victim.id]=damage.get(victim.id,0)+amount
				events.append({"kind":"hit","from":g.id,"to":victim.id,"amount":amount})
			pose(g,"attack",7)
	for e in b.enemies:
		e.cooldown = maxi(0,e.cooldown-1)
		if e.target != -1:
			e.pose = "idle" if e.pose_until <= b.tick else e.pose
			if e.cooldown == 0:
				var d = definition(e.actor,false)
				e.cooldown = d.interval_ticks; damage[e.target] = damage.get(e.target,0)+d.damage
				pose(e,"attack",12); events.append({"kind":"hit","from":e.id,"to":e.target,"amount":d.damage})
	for g in b.guardians:
		if g.hp <= 0: continue
		g.hp = mini(stats(g.actor).hp,g.hp+heals.get(g.id,0))-damage.get(g.id,0)
		if g.hp > 0 and damage.get(g.id,0) > 0 and g.pose != "attack" and g.pose != "heal": pose(g,"hurt",5)
		if g.hp <= 0:
			g.hp = 0; events.append({"kind":"retreat","id":g.id,"actor":g.actor,"position":[pad_position(g.pad).x,pad_position(g.pad).y]})
	for i in range(b.enemies.size()-1,-1,-1):
		var e = b.enemies[i]; e.hp -= damage.get(e.id,0)
		if e.hp > 0 and damage.get(e.id,0) > 0 and e.pose != "attack": pose(e,"hurt",5)
		if e.hp <= 0:
			var p = enemy_position(e)
			events.append({"kind":"retreat","id":e.id,"actor":e.actor,"position":[p.x,p.y]})
			b.kills += 1; b.enemies.remove_at(i)
		elif e.distance >= path_length(e.lane):
			var amount = definition(e.actor,false).leak
			var absorbed = mini(amount,b.shield); b.shield -= absorbed; b.hp = maxi(0,b.hp-(amount-absorbed))
			b.leaks += 1; events.append({"kind":"leak","lane":e.lane,"amount":amount-absorbed}); b.enemies.remove_at(i)
	# Remove references to departed entities before saving.
	var alive: Array = []
	for e in b.enemies: alive.append(e.id)
	for g in b.guardians:
		if g.hp > 0: alive.append(g.id)
	for entity in b.enemies+b.guardians:
		if not entity.target in alive: entity.target = -1
	b.tick += 1
	if b.hp <= 0:
		b.phase = "defeat"; events.append({"kind":"defeat"})
	elif b.spawn_cursor == queue.size() and b.enemies.is_empty(): finish_wave()

