extends Node2D

## Optional presentation adapter. Reads committed simulation events; no calls to combat/rewards/RNG.
const M8Contact=preload("res://scripts/garden_guard/m14/generated/core/m8_contact_ink.gd")
var m8_ink:=false
const SkillInk=preload("res://scripts/garden_guard/m14/generated/core/m45_guard_skill_ink.gd")
var action_ink:=false
const First=preload("res://scripts/garden_guard/m14/generated/core/rework_t10_fx_first.gd")
const R2Ink=preload("res://scripts/garden_guard/m14/generated/core/rework_r2_contact_ink.gd")
const FIRST=["mushroom","longneck","healer"]
const EXTRAS=["bigmouth","deepseek","claude","bell","fog"]
var app
var more
var active:Array=[]
var ledger:Array=[]  # bounded debug tap for a real viewport capture
signal chest_contact(key:String,remaining:int)
class ChestPass extends Node2D:
	var fx_root
	func _draw():
		for effect in fx_root.active:
			if effect.age<0 or not effect.has("chip_style"):continue
			if effect.get("m8_box",false):
				M8Contact.draw(self,effect,clampf(float(effect.age)/float(effect.duration),0.,1.))
			else:
				R2Ink.treasure(self,effect,clampf(float(effect.age)/float(effect.duration),0,1))
var chest_pass
var chips_only:=false
var presentation_clock:=0.0 # Read-only monotonic clock for native frame evidence.
var serial:=0
var cursor:=-1
var chips:=0
var wave:=-1
var tick:=-1
var body:Dictionary={}
var prior:Dictionary={}
var lob:Dictionary={}
var last_numbers:Dictionary={}
var last_sound:Dictionary={}
var legacy:Array=[]
var clocks:Dictionary={}
var contacts=preload("res://scripts/garden_guard/m14/generated/core/rework_r2_contacts.gd").new()
var m11_adapter:RefCounted
var last_event_tick:=-1
var last_event_wave:=-1

func _ready():
	name="T10GuardianFX"; z_index=5
	action_ink=SkillInk.elected(app.main_view)
	m8_ink=app.model.get("m8_enabled")==true and app.model.get("m8_fx")==true
	more=load("res://scripts/garden_guard/m14/generated/core/rework_t10_fx_more.gd")
	if app.model.has_method("m11_active") and app.model.m11_active() and app.model.m11_fx_enabled:
		m11_adapter=preload("res://scripts/garden_guard/m14/generated/core/m11_attack_adapter.gd").new(self)
	if "t10_r2_hunt" in app.model and app.model.t10_r2_hunt:
		chest_pass=ChestPass.new();chest_pass.fx_root=self;chest_pass.z_index=8;add_child(chest_pass)
	reset_cursors()
func reset_cursors():
	var m=app.model
	body=m.state.battle
	wave=int(body.wave);tick=int(body.tick)
	cursor=int(m.route_events[-1].seq) if not m.route_events.is_empty() else -1
	chips=m.history.size()
func reset_view():
	if m11_adapter!=null:m11_adapter.reset()
	contacts.clear()
	active.clear();prior.clear();lob.clear();legacy.clear();last_numbers.clear();clocks.clear()
	reset_cursors();queue_redraw()
	if is_instance_valid(chest_pass):chest_pass.queue_redraw()
func sync_identity():
	var b:Dictionary=app.model.state.battle
	if not is_same(b,body) or (int(b.wave)==wave and int(b.tick)<tick):
		reset_view()
	elif int(b.wave)!=wave:
		prior.clear();lob.clear();clocks.clear();last_numbers.clear()
	wave=int(b.wave);tick=int(b.tick)
func src_actor(source)->String:
	return str(source.actor) if is_instance_valid(source) and source.guard_animation!=null else ""
func coord(id:int,fallback:Vector2)->Vector2:
	var mv=app.main_view
	var m=app.model
	var g:Dictionary=m.unit(id)
	if not g.is_empty():return m.pad_position(g.pad)
	for en in body.enemies:
		if int(en.id)==id:return m.enemy_position(en)
	for ev in m.events:
		if ev.kind=="retreat" and int(ev.get("id",-1))==id and ev.has("position"):return Vector2(ev.position[0],ev.position[1])
	var n=mv.nodes.get(id)
	return n.position if is_instance_valid(n) else fallback
func hand(g,actor:String,to:Vector2)->Vector2:
	# V2 sprites use a measured action anchor in the same 128x128 foot cell.
	# Convert the rendered (possibly mirrored / flying) source to board space.
	# This moves VFX only, never the projectile destination, range or scheduled impact.
	if is_instance_valid(g) and g.has_meta("m12_v2_hand") and is_instance_valid(g.sprite):
		var sprite:AnimatedSprite2D=g.sprite
		var point:Vector2=g.get_meta("m12_v2_hand")
		if sprite.flip_h:point.x=-point.x
		if sprite.flip_v:point.y=-point.y
		return g.get_parent().to_local(sprite.to_global(point+sprite.offset))
	var p:Vector2=g.position if is_instance_valid(g) else to
	var gr=float(g.ground_y) if is_instance_valid(g) else 0.
	var hand_scale:float=float(g.sprite_factor)/float(g.get_meta(&"m45_v5_native")) if is_instance_valid(g) and g.has_meta(&"m45_v5_native") else 1.0
	if actor=="longneck" and is_instance_valid(g) and g.has_method("head_anchor"):
		# Registered sprite/pose scale (including costumes), not a shared neck-height offset.
		var ear:Vector2=g.head_anchor()
		return ear+Vector2(-5. if to.x<p.x else 5.,6.)*hand_scale
	if m8_ink and actor=="fog" and is_instance_valid(g) and is_instance_valid(g.sprite):
		p+=g.sprite.offset*g.sprite.scale
	var v:Vector2={"mushroom":Vector2(14,-24),"longneck":Vector2(10,-41),"healer":Vector2(12,-32),"bigmouth":Vector2(14,-14),"deepseek":Vector2(13,-21),"claude":Vector2(11,-22),"bell":Vector2(8,-24),"fog":Vector2(4,-20)}.get(actor,Vector2(10,-26))
	return p+Vector2(v.x*(-1. if to.x<p.x else 1.),v.y)*hand_scale+Vector2(0,gr)
func add_fx(actor:String,kind:String,a:Vector2,b:Vector2,source_id:int,tag:String="",amount:float=0.,points:Array=[],duration:float=.40,delay:float=0.)->Dictionary:
	var m=app.model
	var g:Dictionary=m.unit(source_id)
	var tier=int(m.tier(source_id)) if m.has_method("tier") else int(m.is_trained(source_id))
	var route=str(m.route_for(source_id))
	var e={"seq":serial,"actor":actor,"kind":kind,"a":a,"b":b,"source":source_id,"tag":tag,"tier":tier,"route":route,"amount":amount,"points":points,"duration":duration,"age":-delay,"reduced":bool(m.state.settings.reduced_motion),"wave":wave,"tick":tick,"commit":true,"sounded":false}
	serial+=1
	active.append(e)
	if ledger.size()>=400:ledger.pop_front()
	ledger.append(e.duplicate(true))
	queue_redraw()
	return e
func own_legacy(ev:Dictionary)->bool:
	return legacy.has(ev)
func remember_tick(w:int,k:int):
	if last_event_tick!=k or last_event_wave!=w:
		legacy.clear()
		last_event_tick=k;last_event_wave=w
func ingest(ev:Dictionary)->bool:
	sync_identity()
	var m16_leg:=str(ev.get("t10_leg",ev.get("t10_receipt",{}).get("leg","")))
	var impact=preload("res://scripts/garden_guard/m16r_corgi_impact.gd")
	if ev.kind=="s5_guard_action" and ev.get("action")=="attack" and int(ev.get("from",-1))>=0:
		var actor_node=app.main_view.nodes.get(int(ev.get("from",-1)))
		if is_instance_valid(actor_node) and src_actor(actor_node)=="bigmouth" and int(actor_node.get_meta("m45_v5_tier",0))>0 and impact.active():
			# The declaration precedes the hit in native event order, but simulation has
			# already settled this tick. Only a matching real receipt replaces its sound/pose.
			var et:=int(ev.get("tick",app.model.state.battle.tick));var ew:=int(ev.get("wave",app.model.state.battle.wave))
			for j in range(app.model.route_events.size()-1,-1,-1):
				var receipt:Dictionary=app.model.route_events[j]
				if int(receipt.get("wave",-1))!=ew+1 or int(receipt.get("tick",-1))<et:break
				if int(receipt.tick)==et and int(receipt.id)==int(ev.get("from",-1)) and int(receipt.get("target",-1))==int(ev.get("to",-2)) and str(receipt.kind) in impact.ATTACKS:
					m16_leg=str(receipt.kind);break
	if (impact.owns(m16_leg) or m16_leg=="m16_wave_tail") and ev.kind in ["hit","s5_guard_action"]:
		if ev.kind=="hit" and ev.has("t10_receipt"):
			var applied:=ev.duplicate(false);applied.t10_receipt=ev.t10_receipt.duplicate(false);applied.t10_receipt.leg=""
			var source_id:=int(ev.get("from",-1));var w:=int(ev.get("wave",wave));var k:=int(ev.get("tick",tick))
			remember_tick(w,k)
			contacts.hit(self,applied,source_id,"%d:%d:%d"%[w,k,source_id])
			legacy.append(ev)
		return true
	if m11_adapter!=null:m11_adapter.native(ev)
	if app.model.has_method("m12_active") and app.model.m12_active():load("res://scripts/garden_guard/m14/generated/core/m12_corgi_view.gd").native(app,ev)
	var m=app.model
	var mv=app.main_view
	var id=int(ev.get("from",ev.get("t10_source",-1)))
	var source=mv.nodes.get(id)
	var target=mv.nodes.get(int(ev.get("to",-1)))
	var actor=src_actor(source)
	var kind=str(ev.kind)
	var w=int(ev.get("wave",wave));var k=int(ev.get("tick",tick))
	remember_tick(w,k)
	var key="%d:%d:%d"%[w,k,id]
	var p=coord(int(ev.get("to",-1)),Vector2.INF)
	var handled=false
	if m8_ink and actor=="claude" and kind=="s5_guard_action" and str(ev.get("action",""))=="attack":
		return true # Normal guard pose already committed; fire_throw owns the physical missile.
	if m8_ink and kind=="hit" and str(ev.get("t10_receipt",{}).get("leg","")).begins_with("fire_"):
		# The real projectile has already landed. Release the damage number, including
		# a lethal contact, on this tick, not into the old deferred paper-echo queue.
		var receipt:Dictionary=ev.duplicate(false)
		receipt.t10_receipt=ev.t10_receipt.duplicate(false)
		receipt.t10_receipt.leg=""
		contacts.hit(self,receipt,id,key)
		legacy.append(ev)
		return true
	if kind=="retreat" and m.t10_r2_fx and contacts.keep_terminal(self,ev):
		legacy.append(ev)
		return false # S5 clears cast/role warnings normally; only the inherited duplicate fade is suppressed.
	if kind=="s5_guard_impact" and str(ev.get("t10_impact_actor","")) in FIRST+EXTRAS:return true # projectile owns contact
	if kind=="hit" and ev.has("t10_receipt") and str(ev.t10_receipt.actor) in FIRST+EXTRAS:
		contacts.hit(self,ev,id,key)
		legacy.append(ev);return true
	# A non-landed attempted splash may follow a lethal hit from another guard in the same tick.
	if kind=="hit" and actor=="mushroom" and not ev.get("splash_landed",true):
		legacy.append(ev);return true
	if not actor in FIRST:
		if more and (actor in EXTRAS or kind in ["s5_seal","s5_tide","s5_shield_gain","s5_skill","s5_guard_impact"]):
			if kind=="bell_pulse" and ev.has("t10_shield_ids"):
				var shown=ev.duplicate(false);shown.targets=ev.t10_shield_ids
				if not shown.targets.is_empty():more.ingest(self,shown,source,target)
				handled=true
			else:handled=more.ingest(self,ev,source,target)
		if kind=="s5_guard_action" and m.t10_r2_fx and prior.has(key) and prior[key].has("projectile"):
			prior[key].projectile.commit=false;ledger[-1].commit=false
		if actor in EXTRAS and kind=="hit" and ev.get("amount",0)>0 and p.is_finite():
			var contact=float(prior.get(key,{}).get("delay",.07))
			for fin in m.events:
				if fin.kind!="retreat" or fin.get("id",-2)!=ev.to:continue
				for j in range(active.size()-1,-1,-1):
					var fx:Dictionary=active[j]
					if fx.source==id and fx.kind=="shot" and fx.tick==tick:
						fx.age=maxf(float(fx.age),contact-.05);break
				contact=minf(contact,.05);break
			number(id,actor,p,ev.amount,false,contact);handled=true
	elif actor=="mushroom" and kind=="mushroom_attack":
		p=Vector2(ev.position[0],ev.position[1]);var a=hand(source,actor,p)
		var item=add_fx(actor,"shot",a,p,id,"",0.,[],clampf(a.distance_to(p)*.0013+.23,.33,.51))
		item.commit=false;item.radius=float(ev.splash_radius);ledger[-1].commit=false
		lob["%d:%d"%[id,int(ev.splash_tick)]]=item;handled=true
	elif kind=="s5_guard_action" and ev.action=="attack":
		if actor=="longneck" and p.is_finite():
			var g:Dictionary=m.unit(id)
			var fourth=not g.is_empty() and int(g.attack_count)%int(m.guardian_stats(g).skill.every_attacks)==0
			var end=p+Vector2(0,-17)
			var a=hand(source,actor,end)
			var item=add_fx(actor,"shot",a,end,id,"power" if fourth else "",0.,[],clampf(a.distance_to(end)*.0009+.14,.20,.29))
			if m.t10_r2_fx:item.commit=false;ledger[-1].commit=false
			prior[key]={"point":end,"delay":float(item.duration)*.62,"projectile":item}; handled=true
		elif actor=="mushroom":handled=true # declaration only: mushroom_attack owns the lob, incl. box when target==-1.
	elif kind=="hit" and actor in ["longneck","mushroom"]:
		var wait_time=.145
		if ev.has("splash_tick"):
			var item:Dictionary=lob.get("%d:%d"%[id,int(ev.splash_tick)],{})
			if not item.is_empty():
				if ev.get("splash_landed",false) and not item.commit:
					item.commit=true
					var i=ledger.size()-1-(serial-1-int(item.seq))
					if i>=0 and i<ledger.size():ledger[i].commit=true
				wait_time=item.duration*.62
				if p.is_finite() and bool(ev.get("splash_landed",false)):prior[key]={"point":item.b,"delay":wait_time}
		elif prior.has(key):wait_time=float(prior[key].delay)
		# On an immediate lethal hit keep the committed endpoint, not the next living enemy.
		if p.is_finite() and int(ev.amount)>0:
			var lethal=false
			for fin in m.events:
				if fin.kind=="retreat" and fin.get("id",-2)==ev.to:lethal=true;break
			if lethal:
				for j in range(active.size()-1,-1,-1):
					var fx:Dictionary=active[j]
					if fx.source==id and fx.kind=="shot" and fx.tick==tick:
						fx.age=maxf(float(fx.age),.50*float(fx.duration));break
				wait_time=minf(wait_time,.06)
			number(id,actor,p,ev.amount,false,wait_time)
		handled=true
	elif kind=="heal" and actor=="healer" and not ev.get("snail",false):
		if float(ev.amount)>0 and p.is_finite():
			var end=p+Vector2(0,-24)
			# Resolver emits true base heal, then actual relay heals in source order. Route receipts
			# identify actual recipients (multiple doctors/tick are keyed separately).
			var relay=false;var rescue=false
			for j in range(m.route_events.size()-1,-1,-1):
				var q:Dictionary=m.route_events[j]
				if int(q.tick)<k-1:break
				if int(q.tick)==k and int(q.wave)==w+1 and q.id==id and q.target==ev.to:
					relay=relay or q.kind=="relay";rescue=rescue or q.kind=="rescue"
			var last:Dictionary=prior.get(key,{})
			var from=last.get("point",hand(source,actor,end)) if relay else hand(source,actor,end)
			var num=int(last.get("hops",0))+1 if relay else 0
			var delay=float(last.get("delay",0.)) if relay else .0
			var dur=.34 if num==0 else .27
			add_fx(actor,"relay" if relay else ("rescue" if rescue else "shot"),from,end,id,"relay2" if num>1 else "",ev.amount,[],dur,delay)
			number(id,actor,p,ev.amount,true,delay+dur*.62)
			prior[key]={"point":end,"hops":num,"delay":delay+dur*.62}
		handled=true
	elif kind=="s5_skill" and actor=="healer" and ev.get("skill","")=="triage":handled=true
	if handled and kind in ["mushroom_attack","bell_pulse","heal","hit"]:legacy.append(ev)
	return handled

func number(id:int,actor:String,p:Vector2,val:float,positive:bool,delay:float):
	var key=[wave,tick,id,p,positive]
	if last_numbers.has(key):
		var same:Dictionary=last_numbers[key];same.amount+=val;return
	var anchor:=p+Vector2(0,-47)
	if app.model.has_method("m67_active") and app.model.m67_active():
		# Reserve once at contact scheduling. Only overlapping lifetimes compete.
		var best:=INF
		for offset:Vector2 in [Vector2.ZERO,Vector2(-25,-18),Vector2(25,-18),Vector2(0,-36),Vector2(-36,4),Vector2(36,4),Vector2(0,20)]:
			var slot:Vector2=(p+Vector2(0,-47)+offset).clamp(Vector2(22,23),app.main_view.board.size-Vector2(22,12))
			var cost:=0.
			for fx in active:
				if fx.kind!="number" or fx.age+delay>=fx.duration or fx.age+delay<=-.42:continue
				var gap:Vector2=(slot-fx.b).abs()
				cost+=maxf(0,34-gap.x)*maxf(0,19-gap.y)
			if cost<best:best=cost;anchor=slot
			if best==0:break
	var item=add_fx(actor,"number",p,anchor,id,"heal" if positive else "hit",val,[],.42,delay)
	last_numbers[key]=item

func read_routes():
	var m=app.model
	if m.route_events.is_empty() or int(m.route_events[-1].seq)<=cursor:return
	var rows:Array=[]
	for j in range(m.route_events.size()-1,-1,-1):
		var e:Dictionary=m.route_events[j]
		if int(e.seq)<=cursor:break
		rows.push_front(e)
	for e in rows:
		cursor=int(e.seq)
		var kind=str(e.kind)
		# On the last settled tick the resolver may already have advanced the wave.
		if int(e.wave)!=wave+1 and not (int(e.wave)==wave and body.phase!="battle"):continue
		if m8_ink and e.has("m67_evidence") and int(e.get("tier",0))>0:
			var event_body=app.main_view.nodes.get(int(e.id))
			if is_instance_valid(event_body):
				var registered=event_body.get_node_or_null("M8EvolutionBody")
				if is_instance_valid(registered):registered.confirmed_branch(e)
		if kind in ["train","learn_route","relay","rescue"]:continue
		var id=int(e.id);var g:Dictionary=m.unit(id)
		var definition:Dictionary=m.route_info(str(e.route))
		var actor=str(g.get("actor",definition.get("actor","")))
		if actor=="" and m8_ink:
			if kind.begins_with("fire_") or kind=="ember_spread":actor="claude"
			elif kind.begins_with("rain_"):actor="fog"
		if actor not in FIRST and actor not in EXTRAS:continue
		var source=app.main_view.nodes.get(id)
		var b:Vector2=e.point
		var a:Vector2=e.get("t10_src",hand(source,actor,b) if is_instance_valid(source) else b)
		# Source can have fallen in the same settled tick. Keep its committed impact,
		# never draw a transfer from an unrelated surviving guardian.
		var delay=.0;var time=.43;var tag=str(e.route)
		var key="%d:%d:%d"%[int(e.wave)-1,int(e.tick),id]
		if m8_ink and kind=="fire_throw" and is_instance_valid(source):a=hand(source,actor,b)
		if kind=="cover" and actor=="bigmouth" and int(e.get("tier",0))>0 and preload("res://scripts/garden_guard/m16r_corgi_impact.gd").active():
			# Existing successful ally interception is not the new self-shield absorption.
			var cover_packet:Dictionary=e.duplicate(false);cover_packet.kind="m16_ally_cover"
			load("res://scripts/garden_guard/m14/generated/core/m12_corgi_view.gd").settled(app,cover_packet)
			continue
		if actor=="bigmouth" and preload("res://scripts/garden_guard/m16r_corgi_impact.gd").owns(kind):
			load("res://scripts/garden_guard/m14/generated/core/m12_corgi_view.gd").settled(app,e)
			continue
		if m11_adapter!=null:m11_adapter.route(e,actor,a,b)
		if app.model.has_method("m12_active") and app.model.m12_active() and actor=="bigmouth":load("res://scripts/garden_guard/m14/generated/core/m12_corgi_view.gd").route(app,e)
		if m8_ink and M8Contact.add_receipt(self,e,a,b,actor):
			if kind=="echo":contacts.leg(self,key,e,0.)
			continue
		if kind=="pierce":
			a=prior.get(key,{}).get("point",a)
			b+=Vector2(0,-17)
			delay=float(prior.get(key,{}).get("delay",.12))
			time=.20
			prior[key]={"point":b,"delay":delay+time*.62}
		elif actor=="mushroom":
			if kind=="burst":
				# Associate only the original landed shell, via the resolver receipt for this ID/tick.
				# Do not create another explosion or reveal the result early.
				if action_ink:
					var shell:Dictionary=prior.get(key,{}).get("projectile",{})
					if shell.get("commit",false) and shell.get("actor","")=="mushroom" and shell.get("kind","")=="shot":
						shell["held_burst"]=true
						var n:int=ledger.size()-1-(serial-1-int(shell.seq))
						if n>=0 and n<ledger.size():ledger[n]["held_burst"]=true
				continue
			delay=float(prior.get(key,{}).get("delay",.22))
		var fx=add_fx(actor,kind,a,b,id,tag,float(e.amount),e.get("t10_points",[]),time,delay)
		fx.route=str(e.route);fx.tier=int(e.get("tier",fx.tier))
		ledger[-1].route=fx.route;ledger[-1].tier=fx.tier
		if m.t10_r2_fx:
			var fraction=float({"pierce":.62,"bump":.65,"rebound":.58}.get(kind,0.0))
			if kind=="echo" and fx.route=="mushroom_mat":fraction=.42
			contacts.leg(self,key,e,delay+time*fraction)
func read_chips():
	var m=app.model
	if chips==m.history.size():return
	if chips>m.history.size():chips=m.history.size()
	for j in range(chips,m.history.size()):
		var row=m.history[j]
		if row.size()<8 or row[2]!="hit" or not m.points.has(row[4]):continue
		var g:Dictionary=m.unit(row[3]);var source=app.main_view.nodes.get(row[3])
		var style:=str(row[8]) if row.size()>=9 else ""
		if style=="" and (not is_instance_valid(source) or g.is_empty()):continue
		var p:Vector2=m.points[row[4]]
		var actor:=str(g.get("actor",m.HUNT_ACTION.find_key(style) if style!="" else ""))
		if actor=="":continue
		var launch:Vector2=hand(source,actor,p) if is_instance_valid(source) else Vector2(row[7])+Vector2(0,-16)
		var fx=add_fx(actor,"box",launch,p,int(row[3]),str(row[4]),1.,[],.41)
		if row.size()>=9 and str(row[8]) in ["bite","mist","leaf","resonate","arrow","bomb","bounce","charm"]:
			fx.chip_style=str(row[8]);fx.chip_remaining=int(row[5]);ledger[-1].chip_style=fx.chip_style
		if m8_ink and actor=="claude":
			fx.m8_box=true
			ledger[-1].m8_box=true
		fx.radius=27.
	chips=m.history.size()
func _process(delta):
	var at:=preload("res://scripts/garden_guard/m14/generated/core/m32_perf_clock.gd").clock()
	_process_body(delta)
	preload("res://scripts/garden_guard/m14/generated/core/m32_perf_clock.gd").count("q_guard_fx_process",at)

func _process_body(delta):
	if not is_instance_valid(app) or not is_instance_valid(app.main_view) or app.model.state.battle.is_empty():return
	sync_identity()
	if m11_adapter!=null:m11_adapter.sync()
	if app.paused or app.main_view.presentation_hidden():return
	if not chips_only:read_routes()
	read_chips()
	var had_active=not active.is_empty()
	var chest_dirty:=false
	var elapsed=minf(.12,delta)*clampf(float(app.speed),.1,3.)
	presentation_clock+=elapsed
	if app.model.t10_r2_fx:contacts.clock(elapsed)
	for j in range(active.size()-1,-1,-1):
		var fx:Dictionary=active[j];fx.age+=elapsed
		if m8_ink and fx.kind=="fire_throw":
			var shot:Dictionary=app.model.route_runtime_view(int(fx.source)).get("m8_shot",{})
			if not shot.is_empty() and int(shot.start)==int(fx.get("m8_birth",-1)):
				fx.b=Vector2(shot.point)
				var dtick:int=int(app.model.state.battle.tick)-int(shot.start)
				fx.age=clampf(float(fx.age),dtick*.05,(dtick+1)*.05)
			else:
				active.remove_at(j)
				continue
		if fx.has("chip_style"):chest_dirty=true
		if app.model.t10_r2_fx:contacts.advance(self,fx)
		if fx.has("chip_remaining") and not fx.get("chest_arrived",false) and float(fx.age)>=float(fx.duration)*.62:
			fx.chest_arrived=true;chest_contact.emit(str(fx.tag),int(fx.chip_remaining))
		if m11_adapter==null and more and fx.actor=="deepseek":more.impact_sound(self,fx)
		if (m11_adapter==null or fx.kind=="box") and fx.kind in ["shot","box"] and fx.actor=="mushroom" and fx.commit and not fx.sounded and fx.age>=fx.duration*.62:
			var now=Time.get_ticks_msec()
			if int(last_sound.get("spore",-1000))+105<now:
				var pitch:float=[.94,.83,.73][clampi(int(fx.tier),0,2)] if app.model.t10_r2_fx else .84
				app.audio.sound("spore_pop",false,pitch);last_sound.spore=now
			fx.sounded=true
		if fx.age>float(fx.duration)+(R2Ink.tail(fx) if app.model.t10_r2_fx else 0.):active.remove_at(j)
	if prior.size()>180:prior.clear()
	if lob.size()>70:lob.clear()
	if last_numbers.size()>180:last_numbers.clear()
	if had_active:
		queue_redraw()
		if chest_dirty and is_instance_valid(chest_pass):chest_pass.queue_redraw()
func _draw():
	var at:=preload("res://scripts/garden_guard/m14/generated/core/m32_perf_clock.gd").clock()
	_draw_body()
	preload("res://scripts/garden_guard/m14/generated/core/m32_perf_clock.gd").count("q_guard_fx_draw",at)

func _draw_body():
	for fx in active:
		if fx.age<0.:continue
		if m11_adapter!=null and m11_adapter.suppress_old(fx):continue
		var t=clampf(float(fx.age)/float(fx.duration),0,1)
		if fx.kind=="number":
			var pos:Vector2=fx.b-Vector2(0,0 if fx.reduced else 9*t);var label=("+" if fx.tag=="heal" else "−")+str(int(fx.amount))
			var fade=clampf((1.-t)*2.6,0.,1.);var font=app.ui_theme.default_font
			draw_string_outline(font,pos+Vector2(-25,0),label,HORIZONTAL_ALIGNMENT_CENTER,50,15,3,Color(Color("#fff4d8"),fade))
			draw_string(font,pos+Vector2(-25,0),label,HORIZONTAL_ALIGNMENT_CENTER,50,15,Color(Color("#42724f") if fx.tag=="heal" else Color("#7d4240"),fade))
		elif fx.get("m8_event",false):
			M8Contact.draw(self,fx,t)
		elif fx.get("m8_box",false):
			if not is_instance_valid(chest_pass):M8Contact.draw(self,fx,t)
		elif action_ink and fx.actor=="bigmouth" and fx.kind=="charge":
			SkillInk.charged_bite(self,fx,t)
		elif fx.has("chip_style"):
			if not is_instance_valid(chest_pass):R2Ink.treasure(self,fx,t)
		elif app.model.t10_r2_fx:
			if fx.kind=="shot" and not fx.commit:
				var cut=.62 if fx.actor in FIRST else more.contact_fraction(fx.actor)
				if t>=cut:continue # No contact ink if another unit already took the final HP.
			if fx.actor=="mushroom" and fx.kind in ["shot","box"]:
				R2Ink.mushroom(self,fx,t)
				if fx.get("held_burst",false):SkillInk.held_burst(self,fx,t)
			elif fx.actor=="mushroom" and fx.kind=="echo" and fx.route!="mushroom_mat":
				R2Ink.ground_impact(self,fx.b,float(fx.age),int(fx.tier),48.,bool(fx.reduced),true)
			else:
				if fx.actor in FIRST:First.draw(self,fx,t)
				elif more:more.draw(self,fx,t)
				R2Ink.detail(self,fx,t)
				if action_ink and fx.actor=="healer" and fx.kind=="rescue":SkillInk.rescue(self,fx,t)
		elif fx.actor in FIRST:First.draw(self,fx,t)
		elif more:more.draw(self,fx,t)
