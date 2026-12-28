extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m11_sniper.gd
## M11-only projectile counter. The native resolver owns HP and projectile state.
## A follow-up is a timed gameplay ticket, not another normal attack turn.
const Chestnut=preload("res://scripts/garden_guard/s7_chestnut_slinger.gd")
const DAMAGE_FACTOR:=0.65
const QUEUE:="m11_follow_tickets"

static func active(c)->bool:
	return c.m.has_method("m11_active") and c.m.m11_active()

static func windup(c,e:Dictionary)->bool:
	if e.is_empty() or e.has("boss") or not c.m.targetable(e):return false
	var b:Dictionary=c.m.state.battle
	var guard_id:=-1
	if e.actor==c.Balance.SHELL_THROWER and int(e.get("throw_at",-1))>=0:
		if c.Balance.frozen(e,b.tick) or int(e.get("control_until",0))>b.tick or int(e.get("quiet_until",0))>b.tick:return false
		guard_id=int(e.get("throw_target",-1))
	elif e.actor==Chestnut.ID and int(e.get("ember_at",-1))>=0:
		if Chestnut.disabled(c,b,e):return false
		guard_id=int(e.get("ember_mark",-1))
	else:return false
	var recipient:Dictionary=c.unit_at(guard_id)
	return not recipient.is_empty() and int(recipient.hp)>0 and (e.actor!=Chestnut.ID or c.pos(e).distance_squared_to(c.pad(recipient))<=Chestnut.RADIUS*Chestnut.RADIUS)

static func legal(c,g:Dictionary,e:Dictionary)->bool:
	return not e.is_empty() and c.m.targetable(e) and c.pad(g).distance_to(c.pos(e))<=float(c.values(g).radius)

static func counter(c,g:Dictionary,e:Dictionary,lost:int,is_follow:bool)->bool:
	if not active(c) or lost<=0 or not c.paid(g) or not c.ready(g) or not windup(c,e) or not legal(c,g,e):return false
	var b:Dictionary=c.m.state.battle
	var shell:bool=e.actor==c.Balance.SHELL_THROWER
	var deadline:int=e.throw_at if shell else e.ember_at
	var mark:int=e.throw_target if shell else e.ember_mark
	if shell:c.interrupt_throw(e)
	else:Chestnut.interrupt(c,e)
	# The native throw state is the one-shot latch shared by every shooter.
	if int(e.throw_at if shell else e.ember_at)>=0:return false
	var effect:="follow_prelaunch_interrupt" if is_follow else "prelaunch_interrupt"
	var detail:={"effect":effect,"required_tier":2 if is_follow else 1,"unit":"interrupts","proof":"realized","cast_due":deadline,"actor":e.actor,"defended_id":mark}
	c.cue(g,"interrupt",e,c.pos(e),1,detail)
	var ev:Dictionary=c.m.route_events.back()
	ev.merge({"m8_caster":e.actor,"m8_cancelled_cast_tick":deadline,"m8_leg":"intercept","m11_leg":"follow_interrupt" if is_follow else "intercept","m11_defended_id":mark})
	b.report["m11_interrupts"]=int(b.report.get("m11_interrupts",0))+1
	if is_follow:
		b.report["m11_follow_interrupts"]=int(b.report.get("m11_follow_interrupts",0))+1
	elif c.mastered(g):
		# One quarter of the real interval, capped at .25 s. Never touch cooldown.
		var delay:int=clampi(roundi(float(c.m.effective_interval(g))*.25),2,5)
		var queue:Array=b.get_or_add(QUEUE,[])
		queue.append({"due":int(b.tick)+delay,"wave":int(b.wave),"source":int(g.id),"target":int(e.id),"cast_seq":int(ev.seq)})
	return true

static func primary(c,g:Dictionary,e:Dictionary,lost:int,fourth:bool)->void:
	if lost<=0:return
	if fourth and (windup(c,e) or e.get("cast_at",-1)>=0):c.cue(g,"aim",e,c.pos(e),lost)
	counter(c,g,e,lost,false)

static func take_target(c,g:Dictionary,previous:int)->Dictionary:
	var options:Array=c.valid_enemies(g)
	var manual:int=c.m.state.battle.focus_id
	for e:Dictionary in options:
		if e.id==manual:return e
	for e:Dictionary in options:
		if e.id!=previous and windup(c,e):return e
	for e:Dictionary in options:
		if e.id==previous:return e
	return {} if options.is_empty() else options[0]

static func settle(c,chains:Dictionary)->void:
	if not active(c):return
	var b:Dictionary=c.m.state.battle
	if not b.has(QUEUE):return
	var queue:Array=b[QUEUE]
	# Remove each due ticket before dispatch. Extra damage bypasses the primary
	# route machinery; a second real cancel earns credit but cannot mint a ticket.
	var i:=0
	while i<queue.size():
		var row:Dictionary=queue[i]
		if int(row.wave)!=int(b.wave) or b.phase!="battle":queue.remove_at(i);continue
		if int(row.due)>int(b.tick):i+=1;continue
		queue.remove_at(i)
		var g:Dictionary=c.unit_at(int(row.source))
		if g.is_empty() or not c.ready(g) or c.route(g)!="longneck_snipe" or not c.mastered(g):continue
		var e:Dictionary=take_target(c,g,int(row.target))
		if e.is_empty():continue
		var lost:int=c.extra(g,e,maxi(1,roundi(float(c.values(g).damage)*DAMAGE_FACTOR)),chains,"snipe_follow")
		if lost<=0:continue
		var begin_event:int=c.m.events.size()
		var previous_target:int=g.target
		g.target=e.id
		c.m.pose(g,"attack",5)
		g.target=previous_target
		for i_event:int in range(begin_event,c.m.events.size()):
			var declared:Dictionary=c.m.events[i_event]
			if declared.get("kind")=="s5_guard_action" and declared.get("from")==g.id:
				declared.m11_follow_action=true
		b.report["m11_follow_damage"]=int(b.report.get("m11_follow_damage",0))+lost
		b.report["m11_follow_hits"]=int(b.report.get("m11_follow_hits",0))+1
		c.cue(g,"snipe_follow",e,c.pos(e),lost,{"effect":"rapid_follow_hp","required_tier":2,"unit":"enemy_hp","proof":"realized","source_cast_seq":row.cast_seq})
		var ev:Dictionary=c.m.route_events.back()
		ev.merge({"m11_leg":"follow","m11_victim_id":e.id,"m11_source_cast_seq":row.cast_seq,"t10_src":c.pad(g)-Vector2(0,18)})
		counter(c,g,e,lost,true)
	if queue.is_empty():b.erase(QUEUE)
