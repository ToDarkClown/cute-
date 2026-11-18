extends RefCounted
var model_ref: WeakRef
var queue_key=""
var queue_cache: Array=[]
var m: RefCounted:
	get:return model_ref.get_ref()
func _init(model: RefCounted) -> void:model_ref=weakref(model)
func pos(e: Dictionary) -> Vector2:return m.enemy_position(e)
func pad(g: Dictionary) -> Vector2:return m.pad_position(g.pad)
func hit(from: int, to: int, amount: int, actor: String, kind: String = "normal") -> Dictionary:return {"from":from,"to":to,"amount":amount,"actor":actor,"kind":kind}

func spawn(s: Dictionary) -> void:
	var b=m.state.battle;var d=m.definition(s.enemy,false);var elite=s.get("elite",false);var hp=int(ceil(d.hp*b.hp_multiplier*(1.5 if elite else 1.0)))
	b.enemies.append({"id":b.next_id,"actor":s.enemy,"lane":s.lane,"distance":s.get("distance",0.0),"hp":hp,"max_hp":hp,"elite":elite,"crossed":s.get("crossed",false),"burrow_state":"ground","stage_ticks":0,"burrow_done":false,"heal_in":60,"trap_slow":0.0,"trap_until":0,"cooldown":0,"target":-1,"pose":"move","pose_until":0,"free_ticks":0,"charged":false,"slow":0.0});b.next_id+=1

func tick() -> void:
	var b=m.state.battle
	if b.phase!="battle":return
	m.events=[]
	var key=b.id+"_"+str(b.wave)
	if key!=queue_key:queue_key=key;queue_cache=m.wave_queue()
	var queue=queue_cache
	while b.spawn_cursor<queue.size() and queue[b.spawn_cursor].at_tick<=b.tick:spawn(queue[b.spawn_cursor]);b.spawn_cursor+=1
	for s in b.pending.duplicate():
		if s.at_tick<=b.tick:spawn(s);b.pending.erase(s)
	var attacks=[];var heals=[]
	for f in b.followups.duplicate():
		if f.at_tick>b.tick:continue
		b.followups.erase(f)
		if f.kind=="rally":
			for g in b.guardians:
				if g.hp>0:m.add_shield(g,3)
		elif f.kind=="counter":
			for e in b.enemies:
				if e.id==f.target and m.targetable(e):attacks.append(hit(f.source,e.id,maxi(1,2-m.definition(e.actor,false).get("armor",0)),"bigmouth","counter"))
		elif f.kind=="chain":
			var nearby=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(Vector2(f.x,f.y))<=54)
			nearby.sort_custom(func(a,c):return a.id<c.id)
			for e in nearby.slice(0,3):attacks.append(hit(f.source,e.id,maxi(1,2-m.definition(e.actor,false).get("armor",0)),"mushroom","chain"))
	b.zones=b.zones.filter(func(z):return z.until>b.tick)
	if b.focus_until<=b.tick:b.focus_id=-1
	move_enemies()
	block_enemies()
	for e in b.enemies:
		if b.objective.active and not b.objective.done and not e.crossed and e.lane==0 and e.distance>=m.path_length(0)*.55:
			e.crossed=true
			if e.burrow_state!="underground":b.objective.hp=maxi(0,b.objective.hp-1);m.events.append({"kind":"objective","from":e.id,"amount":1})
	facilities(attacks)
	for e in b.enemies:
		if e.actor!="herb_snail":continue
		e.heal_in=maxi(0,e.heal_in-1)
		if e.heal_in>0:continue
		var friends=b.enemies.filter(func(f):return f.actor!="herb_snail" and f.hp<f.max_hp and m.targetable(f) and pos(f).distance_to(pos(e))<=100)
		friends.sort_custom(func(a,c):return float(a.hp)/a.max_hp<float(c.hp)/c.max_hp if not is_equal_approx(float(a.hp)/a.max_hp,float(c.hp)/c.max_hp) else a.id<c.id)
		if not friends.is_empty():
			e.heal_in=60;m.pose(e,"heal",10)
			for f in friends.slice(0,2):heals.append({"from":e.id,"to":f.id,"amount":3,"snail":true})
	bells()
	guardians(attacks,heals)
	for e in b.enemies:
		e.cooldown=maxi(0,e.cooldown-1)
		if e.target!=-1 and e.cooldown==0:
			var d=m.definition(e.actor,false);e.cooldown=d.interval_ticks;m.pose(e,"attack",12)
			attacks.append(hit(e.id,e.target,d.damage+(1 if e.elite else 0),e.actor,"enemy"))
	# Confirmed heals precede simultaneous damage, including a retreating source.
	for h in heals:
		for entity in b.enemies if h.snail else b.guardians:
			if entity.id!=h.to:continue
			var cap=entity.max_hp if h.snail else m.stats(entity.actor).hp;var amount=mini(h.amount,cap-entity.hp);entity.hp+=amount
			m.metric("snail_heal" if h.snail else "heal",amount,"" if h.snail else "healer")
			if not h.snail and m.talent("overflow_shield"):m.add_shield(entity,h.amount-amount)
			m.events.append({"kind":"heal","from":h.from,"to":h.to,"amount":amount,"snail":h.snail})
	attacks.sort_custom(func(a,c):return a.from<c.from if a.from!=c.from else a.to<c.to)
	var chain_sources={}
	for attack in attacks:
		for entity in b.guardians+b.enemies:
			if entity.id!=attack.to:continue
			var amount=attack.amount
			if entity.has("pad"):
				var absorb=mini(entity.shield,amount);entity.shield-=absorb;amount-=absorb;m.metric("shield_absorbed",absorb,entity.actor)
				var lost=mini(maxi(0,entity.hp),amount);entity.hp-=lost
				if lost>0 and entity.actor=="bigmouth" and b.form=="bigmouth_counter" and attack.kind=="enemy" and entity.counter_until<=b.tick:
					entity.counter_until=b.tick+20;b.followups.append({"kind":"counter","at_tick":b.tick+1,"source":entity.id,"target":attack.from})
			else:
				var lost=mini(maxi(0,entity.hp),amount);entity.hp-=lost;m.metric("damage",lost,attack.actor)
				if entity.hp<=0 and lost>0 and attack.actor=="mushroom" and attack.kind=="normal" and attack.get("primary",false) and b.form=="mushroom_chain" and not chain_sources.has(attack.from):
					chain_sources[attack.from]=true;b.followups.append({"kind":"chain","at_tick":b.tick+1,"source":attack.from,"x":attack.x,"y":attack.y})
			m.events.append({"kind":"hit","from":attack.from,"to":attack.to,"amount":amount})
			if entity.hp>0 and amount>0 and not entity.pose in ["attack","heal","burrow","dive","emerge"]:m.pose(entity,"hurt",5)
	departures()
	var alive=[]
	for e in b.enemies:alive.append(e.id)
	for g in b.guardians:
		if g.hp>0:alive.append(g.id)
	for e in b.enemies+b.guardians:
		if not e.target in alive:e.target=-1
	if not b.focus_id in alive:b.focus_id=-1
	b.tick+=1
	if b.hp<=0:b.phase="defeat";m.archive_report();m.events.append({"kind":"defeat"})
	elif b.spawn_cursor==queue.size() and b.enemies.is_empty() and b.pending.is_empty():m.finish_wave()

func move_enemies() -> void:
	var b=m.state.battle
	for e in b.enemies:
		e.slow=e.trap_slow if e.trap_until>b.tick else 0.0
		if e.burrow_state!="underground":
			for g in b.guardians:
				if g.actor=="fog" and g.hp>0 and pos(e).distance_to(pad(g))<=m.stats("fog").radius:e.slow=maxf(e.slow,m.stats("fog").slow)
			for z in b.zones:
				if pos(e).distance_to(Vector2(z.x,z.y))<=z.radius:e.slow=maxf(e.slow,z.slow)
		else:e.slow=0.0
		if e.slow>0 and not e.id in b.report.slow_targets:b.report.slow_targets.append(e.id)
		if e.actor=="burrow_mole":
			if e.burrow_state=="ground" and not e.burrow_done and e.distance>=m.path_length(e.lane)*.35:e.burrow_state="warning";e.stage_ticks=20;m.pose(e,"dive",20);m.events.append({"kind":"burrow","id":e.id})
			elif e.burrow_state=="warning":pass
			elif e.burrow_state=="underground":
				e.distance+=45*m.STEP;e.pose="burrow"
				if e.distance>=m.path_length(e.lane)*.65:e.burrow_state="emerging";e.stage_ticks=20;e.burrow_done=true;m.pose(e,"emerge",20);m.events.append({"kind":"burrow","id":e.id})
			elif e.burrow_state=="emerging":
				e.stage_ticks-=1
				if e.stage_ticks<=0:e.burrow_state="ground"
		if e.target==-1 and e.burrow_state=="ground":
			e.free_ticks+=1
			if e.actor=="roller" and e.free_ticks>=60 and not e.charged:e.charged=true;m.pose(e,"curl",15)
			var d=m.definition(e.actor,false);var speed=d.get("charge_speed",64) if e.charged else d.speed
			e.distance+=maxf(d.speed*.5,speed*(1-e.slow))*m.STEP
		if e.pose_until<=b.tick and not e.burrow_state in ["underground","warning","emerging"]:e.pose="curled" if e.charged else "move"
		e.target=-1

func block_enemies() -> void:
	var b=m.state.battle;var occupied={};var order=b.enemies.duplicate()
	order.sort_custom(func(a,c):return a.distance/m.path_length(a.lane)>c.distance/m.path_length(c.lane) if not is_equal_approx(a.distance/m.path_length(a.lane),c.distance/m.path_length(c.lane)) else a.id<c.id)
	for e in order:
		if e.burrow_state in ["underground","emerging"]:continue
		var nearby=[]
		for g in b.guardians:
			if g.hp>0 and g.actor=="bigmouth" and occupied.get(g.id,0)<m.stats(g.actor).block:
				var distance=pos(e).distance_to(pad(g))
				if distance<=m.stats(g.actor).radius:nearby.append({"g":g,"distance":distance})
		nearby.sort_custom(func(a,c):return a.distance<c.distance if not is_equal_approx(a.distance,c.distance) else a.g.id<c.g.id)
		if not nearby.is_empty():e.target=nearby[0].g.id;occupied[e.target]=occupied.get(e.target,0)+1;e.free_ticks=0;e.charged=false
		if e.burrow_state=="warning" and e.target==-1:
			e.stage_ticks-=1
			if e.stage_ticks<=0:e.burrow_state="underground"

func guardians(attacks: Array, heals: Array) -> void:
	var b=m.state.battle
	for g in b.guardians:
		g.target=-1
		if g.pose_until<=b.tick:g.pose="idle"
		if g.hp<=0 or g.actor=="bell":continue
		g.cooldown=maxi(0,g.cooldown-1);var d=m.stats(g.actor);var candidates=[]
		if g.actor=="healer":
			for f in b.guardians:
				if f.hp>0 and (f.hp<m.stats(f.actor).hp or (m.talent("overflow_shield") and f.shield<6)) and pad(f).distance_to(pad(g))<=d.radius:candidates.append(f)
			candidates.sort_custom(func(a,c):
				var ar=float(a.hp)/m.stats(a.actor).hp;var cr=float(c.hp)/m.stats(c.actor).hp
				return ar<cr if not is_equal_approx(ar,cr) else a.shield<c.shield if a.shield!=c.shield else a.id<c.id)
		else:
			for e in b.enemies:
				if m.targetable(e) and pos(e).distance_to(pad(g))<=d.radius:candidates.append(e)
			candidates.sort_custom(func(a,c):
				if a.target==g.id and c.target!=g.id:return true
				if c.target==g.id and a.target!=g.id:return false
				if a.id==b.focus_id and c.id!=b.focus_id:return true
				if c.id==b.focus_id and a.id!=b.focus_id:return false
				var ar=a.distance/m.path_length(a.lane);var cr=c.distance/m.path_length(c.lane)
				return ar>cr if not is_equal_approx(ar,cr) else a.id<c.id)
		if candidates.is_empty():continue
		var target=candidates[0];g.target=target.id
		if g.cooldown>0:continue
		g.cooldown=m.effective_interval(g)
		if g.actor=="healer":heals.append({"from":g.id,"to":target.id,"amount":d.heal,"snail":false});m.pose(g,"heal",13)
		else:
			m.pose(g,"attack",7)
			if g.buff_until>b.tick:m.metric("buffed_attacks",1)
			var targets=[target]
			if g.actor=="mushroom":
				targets=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(pos(target))<=d.splash_radius)
				targets.sort_custom(func(a,c):return a.id<c.id);targets=targets.slice(0,d.max_targets)
				var p=pos(target);m.events.append({"kind":"mushroom_attack","from":g.id,"position":[p.x,p.y]})
				if b.form=="mushroom_mycelium":b.zones=b.zones.filter(func(z):return z.owner!=g.id);b.zones.append({"owner":g.id,"x":p.x,"y":p.y,"radius":60,"slow":.2,"until":b.tick+40,"kind":"mycelium"})
			for e in targets:
				var attack=hit(g.id,e.id,maxi(1,d.damage-m.definition(e.actor,false).get("armor",0)),g.actor)
				attack.primary=e.id==target.id;attack.x=pos(target).x;attack.y=pos(target).y;attacks.append(attack)

func departures() -> void:
	var b=m.state.battle
	for g in b.guardians:
		if g.hp<=0 and not g.get("retreated",false):
			g.hp=0;g.retreated=true;var p=pad(g);m.events.append({"kind":"retreat","id":g.id,"actor":g.actor,"position":[p.x,p.y]})
			if m.talent("rally") and not b.talent_used.has("rally_wave"):b.talent_used.rally_wave=true;b.followups.append({"kind":"rally","at_tick":b.tick+1})
	for i in range(b.enemies.size()-1,-1,-1):
		var e=b.enemies[i];var p=pos(e)
		if e.hp<=0:
			b.kills+=1
			if e.elite:b.elite_killed=true
			if e.actor=="sprout_slime":
				for child in range(2):b.pending.append({"enemy":"slimelet","lane":e.lane,"distance":maxf(0,e.distance-8),"crossed":e.crossed,"at_tick":b.tick+1})
				m.events.append({"kind":"split","position":[p.x,p.y]})
			m.events.append({"kind":"retreat","id":e.id,"actor":e.actor,"position":[p.x,p.y]});b.enemies.remove_at(i)
		elif e.distance>=m.path_length(e.lane):
			var amount=m.definition(e.actor,false).leak+(1 if e.elite else 0);var absorb=mini(amount,b.shield);b.shield-=absorb;var lost=mini(b.hp,amount-absorb);b.hp-=lost;b.leaks+=1
			b.report.leaks.append({"actor":e.actor,"lane":e.lane,"wave":b.wave,"tick":b.tick,"amount":lost})
			if lost>0 and m.talent("granary_rescue") and not b.talent_used.has("granary_rescue"):b.food+=2;b.talent_used.granary_rescue=true
			m.events.append({"kind":"leak","lane":e.lane,"amount":lost});b.enemies.remove_at(i)

func facilities(attacks: Array) -> void:
	var b=m.state.battle
	for f in b.facilities:
		if f.state!="armed":continue
		var d=m.lookup(m.data.facilities,f.facility_id);var p=m.facility_position(f.slot_id)
		var nearby=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(p)<=d.radius)
		nearby.sort_custom(func(a,c):return pos(a).distance_squared_to(p)<pos(c).distance_squared_to(p) if not is_equal_approx(pos(a).distance_squared_to(p),pos(c).distance_squared_to(p)) else a.id<c.id)
		if nearby.is_empty():continue
		f.state="used";f.trigger_event=b.id+"_w%d_f%d" % [b.wave,f.slot_id];var ids=[]
		for e in nearby.slice(0,d.get("max_targets",nearby.size())):
			ids.append(e.id)
			if f.facility_id=="root_trap":e.trap_slow=d.slow;e.trap_until=b.tick+d.duration_ticks+1
			else:attacks.append(hit(-2+f.slot_id,e.id,maxi(1,d.damage-m.definition(e.actor,false).get("armor",0)),"pod_trap","facility"))
		if f.facility_id=="pod_trap" and m.talent("pod_afterglow"):b.zones.append({"owner":-1,"x":p.x,"y":p.y,"radius":70,"slow":.2,"until":b.tick+40,"kind":"pod"})
		m.events.append({"kind":"facility","facility":f.facility_id,"slot":f.slot_id,"event_id":f.trigger_event,"targets":ids,"position":[p.x,p.y]})

func bells() -> void:
	var b=m.state.battle
	for bell in b.guardians:
		if bell.actor!="bell" or bell.hp<=0:continue
		bell.cooldown=maxi(0,bell.cooldown-1)
		if bell.cooldown>0:continue
		var d=m.stats("bell");var p=pad(bell);var calm=b.form=="bell_calm"
		var nearby=b.guardians.filter(func(g):return g.hp>0 and g.actor!="bell" and (calm or m.stats(g.actor).get("damage",0)>0) and pad(g).distance_to(p)<=d.radius)
		nearby.sort_custom(func(a,c):
			if calm and a.shield!=c.shield:return a.shield<c.shield
			return pad(a).distance_squared_to(p)<pad(c).distance_squared_to(p) if not is_equal_approx(pad(a).distance_squared_to(p),pad(c).distance_squared_to(p)) else a.id<c.id)
		var ids=[]
		for g in nearby.slice(0,3 if calm else d.max_targets):
			if calm:m.add_shield(g,3)
			else:g.buff_multiplier=minf(g.buff_multiplier if g.buff_until>b.tick else 1.0,d.interval_multiplier);g.buff_until=maxi(g.buff_until,b.tick+d.buff_ticks)
			ids.append(g.id)
			if not g.id in b.report.buff_coverage:b.report.buff_coverage.append(g.id)
		bell.cooldown=60 if calm else d.pulse_ticks;m.pose(bell,"attack",0);m.events.append({"kind":"bell_pulse","from":bell.id,"targets":ids,"position":[p.x,p.y]})
