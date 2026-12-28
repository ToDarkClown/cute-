extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m8_ranged_routes.gd
## M8 only. All paid reactions use real instance state, a live attack tick and the
## same native damage/cancel routines as the original wave. No wall-clock timers.
const Chestnut=preload("res://scripts/garden_guard/s7_chestnut_slinger.gd")

const M11Sniper=preload("res://scripts/garden_guard/m13/generated/core/m11_sniper.gd")

static func windup(c,e:Dictionary)->bool:
	if M11Sniper.active(c):return M11Sniper.windup(c,e)
	if e.is_empty() or e.has("boss") or not c.m.targetable(e):return false
	return (e.actor==c.Balance.SHELL_THROWER and e.get("throw_at",-1)>=0) or (e.actor==Chestnut.ID and e.get("ember_at",-1)>=0)

static func can_snipe(c,g:Dictionary)->bool:
	if M11Sniper.active(c):return c.paid(g)
	return c.paid(g) and int(c.rt(g).get("m8_snipes",0))<(2 if c.mastered(g) else 1)

static func snipe(c,g:Dictionary,e:Dictionary,damage:int,fourth:bool)->void:
	if M11Sniper.active(c):
		M11Sniper.primary(c,g,e,damage,fourth)
		return
	if damage<=0:return
	var live_cast:=windup(c,e)
	if fourth and (live_cast or e.get("cast_at",-1)>=0):
		c.cue(g,"aim",e,c.pos(e),damage)
	if not live_cast or not can_snipe(c,g):return
	# The normal arrow has already landed. An enemy killed by it is not a cancel.
	var token:int=e.get("throw_at",-1) if e.actor==c.Balance.SHELL_THROWER else e.get("ember_at",-1)
	if e.actor==c.Balance.SHELL_THROWER:c.interrupt_throw(e)
	else:Chestnut.interrupt(c,e)
	if windup(c,e):return
	var state:Dictionary=c.rt(g)
	var used:int=state.get("m8_snipes",0)+1
	state.m8_snipes=used
	c.cue(g,"interrupt",e,c.pos(e),1,{"effect":"prelaunch_interrupt","required_tier":2 if used>1 else 1,"unit":"interrupts","proof":"realized"})
	var receipt:Dictionary=c.m.route_events.back()
	receipt.m8_caster=e.actor
	receipt.m8_cancelled_cast_tick=token
	receipt.m8_leg="intercept"

static func plant(c,g:Dictionary,front:Dictionary)->void:
	var b:Dictionary=c.m.state.battle
	var r:Dictionary=c.rt(g)
	var pending:Dictionary=r.get("m8_mat",{})
	var tick:int=b.tick
	if not pending.is_empty() and tick<int(pending.end) and pending.wave==b.wave:
		return # a faster second throw cannot move an armed or ripening mat
	r.erase("m8_mat")
	var p:Vector2=c.pos(front)
	b.zones=b.zones.filter(func(z):return not (z.owner==g.id and z.get("kind")=="mycelium"))
	b.zones.append({"owner":g.id,"x":p.x,"y":p.y,"radius":60,"slow":.2,"until":tick+40,"kind":"mycelium"})
	var armed:bool=c.paid(g) and tick>=int(r.get("m8_mat_ready",0)) and int(r.get("m8_mat_success",0))<c.m.m8_mat_limit
	if armed:
		r.m8_mat={"point":p,"born":tick,"end":tick+40,"ripe":tick+28,"wave":b.wave,"second":-1,"seen":{},"hit":[]}
	c.cue(g,"mat",front,p,60)
	var receipt:Dictionary=c.m.route_events.back()
	receipt.m8_mat_armed=armed
	receipt.m8_ripe_tick=tick+28
	receipt.m8_end_tick=tick+40

static func mats(c,chains:Dictionary)->void:
	var b:Dictionary=c.m.state.battle
	var tick:int=b.tick
	for g:Dictionary in b.guardians:
		if g.actor!="mushroom":continue
		if g.hp<=0:
			# Discard this instance only. No fresh array per tick while it stays down.
			for i in range(b.zones.size()-1,-1,-1):
				if b.zones[i].owner==g.id and b.zones[i].get("kind")=="mycelium":b.zones.remove_at(i)
			c.rt(g).erase("m8_mat")
			continue
		if c.route(g)!="mushroom_mat" or not c.paid(g):continue
		var r:Dictionary=c.rt(g)
		var trap:Dictionary=r.get("m8_mat",{})
		if trap.is_empty():continue
		if trap.wave!=b.wave or tick>=trap.end:
			r.erase("m8_mat")
			continue
		if not c.ready(g):continue
		var second:bool=int(trap.second)>=0
		if tick<(int(trap.second) if second else int(trap.ripe)):continue
		var p:Vector2=trap.point
		var inside:Array=[]
		for e:Dictionary in b.enemies:
			if not c.m.targetable(e) or c.pos(e).distance_squared_to(p)>3600.0:continue
			if second and trap.seen.has(e.id):continue
			inside.append(e)
		inside.sort_custom(c.urgent)
		var left:int=(5-trap.hit.size()) if second else 3
		var total:=0
		var positions:Array=[]
		var ids:Array=[]
		for e:Dictionary in inside:
			if ids.size()>=left:break
			var n:int=c.extra(g,e,maxi(1,roundi(float(c.values(g).damage)*.5)),chains,"echo")
			if n<=0:continue
			ids.append(e.id)
			positions.append(c.pos(e))
			total+=n
		if not second and total==0:continue # an empty circle costs neither charge nor CD
		if total>0:
			trap.hit.append_array(ids)
			c.cue(g,"echo",{"id":ids[0]},p,total,{"effect":"mature_aftershock" if second else "mature_blast","required_tier":2 if second else 1,"unit":"enemy_hp","proof":"realized"})
			var ev:Dictionary=c.m.route_events.back()
			ev.m8_leg="aftershock" if second else "mature"
			ev.m8_targets=positions
			ev.m8_victim_ids=ids
		if not second:
			r.m8_mat_success=int(r.get("m8_mat_success",0))+1
			r.m8_mat_ready=tick+120
			if c.mastered(g):
				# A second burst is for newcomers only, never targets that already
				# stood in this circle. Its timer does not extend the 40t slow.
				for e:Dictionary in inside:trap.seen[e.id]=true
				trap.second=tick+12
				trap.end=tick+13
				continue
		r.erase("m8_mat")
