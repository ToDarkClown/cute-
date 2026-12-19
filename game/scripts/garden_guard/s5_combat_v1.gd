extends "res://scripts/garden_guard/s4_frozen/s4_combat.gd"
## S5 follows the S4 confirmed-action settlement order, with objective and skill hooks.
func spawn(s: Dictionary) -> void:
	super.spawn(s)
	var e=m.state.battle.enemies[-1];e.cart_contact=s.get("cart_contact",false);e.control_until=0;e.push_at=-1;e.push_distance=0.0;e.s5_slows=[]
	e.armor_bonus=s.get("armor_bonus",0)

func hit(from: int, to: int, amount: int, actor: String, kind: String = "normal") -> Dictionary:
	# Inherited attacks already subtract species armor. Apply extra armor once.
	if kind!="enemy":
		for enemy in m.state.battle.enemies:
			if enemy.id==to:
				amount=maxi(1,amount-int(enemy.get("armor_bonus",0)))
				break
	return super.hit(from,to,amount,actor,kind)
func move_enemies() -> void:
	var b=m.state.battle
	var original_slows=[]
	for e in b.enemies:
		original_slows.append({"entity":e,"slow":e.trap_slow,"until":e.trap_until})
		if e.trap_until<=b.tick:e.trap_slow=0.0
		e.s5_slows=e.get("s5_slows",[]).filter(func(s):return s.until>b.tick)
		for slow in e.s5_slows:e.trap_slow=maxf(e.trap_slow,slow.slow);e.trap_until=maxi(e.trap_until,b.tick+1)
		e.skip_move=false
		if e.hp<=0:e.skip_move=true
		if e.get("push_at",-1)==b.tick and e.hp>0:
			var distance=minf(e.distance,e.push_distance);e.distance-=distance;b.report.push_distance+=distance;e.push_distance=0;e.skip_move=true
		if e.get("control_until",0)>b.tick:e.skip_move=true
		if e.burrow_state!="underground" and "wetland" in m.level().enabled_terrain:
			for cell in b.route.wetland_cells:
				var p=Vector2(60+56*cell[0],88+56*cell[1])
				if pos(e).distance_to(p)<=29:e.trap_slow=maxf(e.trap_slow,.15);e.trap_until=maxi(e.trap_until,b.tick+1)
	var saved=[]
	for e in b.enemies:
		if e.skip_move:saved.append({"entity":e,"distance":e.distance})
		# Contact can trigger an enemy swing, but should not stop locomotion.
		e.target=-1
	super.move_enemies()
	for s in saved:s.entity.distance=s.distance
	for s in original_slows:s.entity.trap_slow=s.slow;s.entity.trap_until=s.until
func block_enemies() -> void:
	var b=m.state.battle
	var enemies=b.enemies
	b.enemies=enemies.filter(func(e):return e.hp>0)
	super.block_enemies()
	b.enemies=enemies
	var cart=b.goal.cart
	if b.goal.kind=="escort" and cart.spawned and not cart.arrived:
		cart.distance=minf(m.path_length(m.escort_lane()),cart.distance+24*m.STEP)
		var order=b.enemies.duplicate();order.sort_custom(func(a,c):return a.id<c.id)
		for e in order:
			if e.hp>0 and e.lane==m.escort_lane() and e.target==-1 and e.burrow_state!="underground" and not e.cart_contact and absf(e.distance-cart.distance)<=28:
				e.cart_contact=true;cart.hp=maxi(0,cart.hp-1);b.report.contacts.append({"enemy":e.id,"wave":b.wave,"tick":b.tick})
				if cart.hp==0:b.goal.result="cart_lost";b.hp=0;return
		if cart.distance >= m.path_length(m.escort_lane()):
			m.mark_escort_delivered(b.tick + 1)
func guardians(attacks: Array, heals: Array) -> void:
	var b=m.state.battle
	# Per-entity terrain range is supplied through the helper used by this loop.
	for g in b.guardians:
		if g.hp<=0 or not g.actor in ["deepseek","claude"]:continue
		g.skill_in=maxi(0,g.skill_in-1)
		if g.actor=="deepseek" and g.skill_in==0:tidal(g)
		if g.actor=="claude" and g.skill_in==0 and not g.seal_point.is_empty() and b.seals.filter(func(s):return s.owner==g.id).is_empty():
			b.seals.append({"owner":g.id,"x":g.seal_point[0],"y":g.seal_point[1],"until":b.tick+80});g.skill_in=120
	trigger_seals()
	# The inherited loop calls stats(actor), so apply highground range per guardian
	# by collecting ordinary actions in a dedicated loop using the same evaluator.
	for g in b.guardians:
		g.target=-1
		if g.pose_until<=b.tick:g.pose="idle"
		if g.hp<=0 or g.actor=="bell":continue
		g.cooldown=maxi(0,g.cooldown-1);var d=m.guardian_stats(g);var candidates=[]
		if g.actor=="healer":
			candidates=b.guardians.filter(func(f):return f.id!=g.id and f.hp>0 and (f.hp<m.stats(f.actor).hp or (m.talent("overflow_shield") and f.shield<6)) and pad(f).distance_to(pad(g))<=d.radius)
			candidates.sort_custom(func(a,c):return float(a.hp)/m.stats(a.actor).hp<float(c.hp)/m.stats(c.actor).hp if not is_equal_approx(float(a.hp)/m.stats(a.actor).hp,float(c.hp)/m.stats(c.actor).hp) else a.id<c.id)
		else:
			candidates=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(pad(g))<=d.radius)
			candidates.sort_custom(func(a,c):
				if a.target==g.id and c.target!=g.id:return true
				if c.target==g.id and a.target!=g.id:return false
				if a.id==b.focus_id and c.id!=b.focus_id:return true
				if c.id==b.focus_id and a.id!=b.focus_id:return false
				var x=a.distance/m.path_length(a.lane);var y=c.distance/m.path_length(c.lane);return x>y if not is_equal_approx(x,y) else a.id<c.id)
		if candidates.is_empty():continue
		var target=candidates[0];g.target=target.id
		if g.cooldown>0:continue
		g.cooldown=m.effective_interval(g)
		if g.actor=="healer":heals.append({"from":g.id,"to":target.id,"amount":d.heal,"snail":false});m.pose(g,"heal",13)
		else:
			if g.pose!="skill":m.pose(g,"attack",7)
			if g.buff_until>b.tick:m.metric("buffed_attacks",1)
			var targets=[target]
			if g.actor=="mushroom":
				targets=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(pos(target))<=d.splash_radius);targets.sort_custom(func(a,c):return a.id<c.id);targets=targets.slice(0,d.max_targets)
				var p=pos(target);m.events.append({"kind":"mushroom_attack","from":g.id,"position":[p.x,p.y]})
				if b.form=="mushroom_mycelium":b.zones=b.zones.filter(func(z):return z.owner!=g.id);b.zones.append({"owner":g.id,"x":p.x,"y":p.y,"radius":60,"slow":.2,"until":b.tick+40,"kind":"mycelium"})
			for e in targets:
				var a=hit(g.id,e.id,maxi(1,d.damage-m.definition(e.actor,false).get("armor",0)),g.actor);a.primary=e.id==target.id;a.x=pos(target).x;a.y=pos(target).y;attacks.append(a)
	for guardian in b.guardians:guardian.shield_before_damage=guardian.shield
func tidal(g: Dictionary) -> void:
	var b=m.state.battle;var candidates=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(pad(g))<=m.stats(g.actor).radius)
	candidates.sort_custom(func(a,c):return a.distance/m.path_length(a.lane)>c.distance/m.path_length(c.lane) if not is_equal_approx(a.distance/m.path_length(a.lane),c.distance/m.path_length(c.lane)) else a.id<c.id)
	if candidates.is_empty():return
	var target=candidates[0];var p=pos(target);var pool=b.form=="deepseek_pool"
	if pool:
		b.zones=b.zones.filter(func(z):return z.owner!=g.id);b.zones.append({"owner":g.id,"x":p.x,"y":p.y,"radius":96,"slow":.3,"until":b.tick+60,"kind":"tide"})
	else:
		var targets=b.enemies.filter(func(e):return m.targetable(e) and e.lane==target.lane and absf(e.distance-target.distance)<=96)
		targets.sort_custom(func(a,c):return a.distance>c.distance if not is_equal_approx(a.distance,c.distance) else a.id<c.id)
		if targets.is_empty():return
		for e in targets.slice(0,5 if b.form=="deepseek_fan" else 3):e.push_at=b.tick+1;e.push_distance=mini(80,(32 if b.form=="deepseek_fan" else 48)+(16 if "tidal_push" in b.upgrades else 0))
	g.skill_in=120;m.pose(g,"skill",15);m.events.append({"kind":"s5_tide","position":[p.x,p.y]})
func trigger_seals() -> void:
	var b=m.state.battle;b.seals=b.seals.filter(func(s):return s.until>b.tick)
	for s in b.seals.duplicate():
		var g={}
		for guardian in b.guardians:
			if guardian.id==s.owner and guardian.hp>0:g=guardian
		if g.is_empty():b.seals.erase(s);continue
		var radius=80 if b.form=="claude_trap" else 48 if b.form=="claude_fold" else 64;var p=Vector2(s.x,s.y)
		var enemies=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(p)<=radius)
		if enemies.is_empty():continue
		enemies.sort_custom(func(a,c):return pos(a).distance_squared_to(p)<pos(c).distance_squared_to(p) if not is_equal_approx(pos(a).distance_squared_to(p),pos(c).distance_squared_to(p)) else a.id<c.id)
		for e in enemies.slice(0,4 if b.form=="claude_trap" else 3):e.s5_slows.append({"slow":.4 if b.form=="claude_trap" else .3,"until":b.tick+(60 if b.form=="claude_trap" else 40)})
		if b.form!="claude_trap":
			var friends=b.guardians.filter(func(f):return f.hp>0 and pad(f).distance_to(p)<=radius)
			friends.sort_custom(func(a,c):return pad(a).distance_squared_to(p)<pad(c).distance_squared_to(p) if not is_equal_approx(pad(a).distance_squared_to(p),pad(c).distance_squared_to(p)) else a.id<c.id)
			var shield_amount: int=(4 if b.form=="claude_fold" else 3)+(1 if "paper_shield" in b.upgrades else 0)+(1 if "paper_guard" in b.get("tree",[]) else 0)
			for f in friends.slice(0,2 if b.form=="claude_fold" else 3):
				var before=f.shield;m.add_shield(f,shield_amount);b.report.seal_shield+=f.shield-before;f.seal_shield_pool=f.get("seal_shield_pool",0)+f.shield-before
		b.seals.erase(s);m.pose(g,"skill",15);m.events.append({"kind":"s5_seal","position":[s.x,s.y]})
func departures() -> void:
	var b=m.state.battle
	for guardian in b.guardians:
		var absorbed=mini(guardian.get("seal_shield_pool",0),maxi(0,guardian.get("shield_before_damage",guardian.shield)-guardian.shield));guardian.seal_shield_pool=guardian.get("seal_shield_pool",0)-absorbed;b.report.seal_absorbed=b.report.get("seal_absorbed",0)+absorbed;guardian.erase("shield_before_damage")
	# Let S4 handle kills/splits/retreats. Resolve S5 exits first, removing them
	# so S4 cannot debit the shared granary a second time.
	for i in range(b.enemies.size()-1,-1,-1):
		var e=b.enemies[i]
		if e.hp<=0 or e.distance<m.path_length(e.lane):continue
		var amount=m.definition(e.actor,false).leak+(1 if e.elite else 0);var absorb=mini(amount,b.shield);b.shield-=absorb;var lost=amount-absorb
		if b.goal.kind=="dual":
			var basket=int(e.lane)%2
			lost=mini(b.goal.hp[basket],lost);b.goal.hp[basket]-=lost;b.report.basket_damage.append({"basket":basket,"amount":lost,"enemy":e.id,"wave":b.wave})
			if b.goal.hp[basket]<=0:b.goal.result="basket_lost";b.hp=0
		else:lost=mini(b.hp,lost);b.hp-=lost
		b.leaks+=1;b.report.leaks.append({"actor":e.actor,"lane":e.lane,"wave":b.wave,"tick":b.tick,"amount":lost})
		if lost>0:
			if m.talent("granary_rescue") and not b.talent_used.has("granary_rescue"):b.food+=2;b.talent_used.granary_rescue=true
			if "last_basket" in b.upgrades and not b.last_basket_used:b.last_basket_used=true;b.followups.append({"kind":"rally","at_tick":b.tick+1})
		m.events.append({"kind":"leak","lane":e.lane,"amount":lost});b.enemies.remove_at(i)
	var parents=[]
	for e in b.enemies:
		if e.hp<=0 and e.actor=="sprout_slime":parents.append({"lane":e.lane,"distance":maxf(0,e.distance-8),"contact":e.cart_contact})
	var pending_start=b.pending.size();super.departures()
	for i in range(pending_start,b.pending.size()):
		# Children share the parent's physical body contact history.
		for parent in parents:
			if parent.lane==b.pending[i].lane and is_equal_approx(parent.distance,b.pending[i].distance):b.pending[i].cart_contact=parent.contact;break
