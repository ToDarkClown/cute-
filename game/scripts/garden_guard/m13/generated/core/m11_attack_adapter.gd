extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m11_attack_adapter.gd
## Sole view adapter. Only consumes native declarations and committed receipts.
const Layer=preload("res://scripts/garden_guard/m13/generated/core/m11_attack_layer.gd")
const Audio=preload("res://scripts/garden_guard/m13/generated/core/m11_audio_bank.gd")
var owner
var layer:Node2D
var audio:Node
var serial:=0
var last_tick:=-1
var last_wave:=-1
var seen_native:Array=[]
var healer_tail:Dictionary={}
var mushroom_landed:Dictionary={}
var mushroom_centers:Dictionary={}
func _init(parent)->void:
	owner=parent
	layer=Layer.new()
	layer.name="M11AttackLayer"
	owner.add_child(layer)
	audio=Audio.new()
	audio.bind_audio(owner.app.audio)
	owner.add_child(audio)

func reset()->void:
	layer.clear_events()
	audio.silence()
	seen_native.clear()
	healer_tail.clear();mushroom_landed.clear();mushroom_centers.clear()
	last_tick=-1
	last_wave=-1

func sync()->void:
	layer.set_motion(float(owner.app.speed),bool(owner.app.model.state.settings.reduced_motion))
	layer.set_battle_paused(owner.app.paused or owner.app.main_view.presentation_hidden())

func actor_for(id:int,fallback:String="")->String:
	var g:Dictionary=owner.app.model.unit(id)
	if not g.is_empty():return str(g.actor)
	var node=owner.app.main_view.nodes.get(id)
	return owner.src_actor(node) if is_instance_valid(node) else fallback

func tier_for(id:int)->int:
	var m=owner.app.model
	var t:int=m.tier(id)
	if t==0 and m.trained.has(id):t=int(m.trained[id].get("tier",0))
	return clampi(t,0,2)
func route_for(id:int,actor:String)->String:
	return str(owner.app.model.chosen_routes.get(actor,""))

func send(actor:String,id:int,to:int,phase:String,a:Vector2,b:Vector2,leg:String="",amount:float=0.,points:Array=[],duration:float=0.,delay:float=0.,route:String="",tier:int=-1,key:String="",extra:Dictionary={})->bool:
	if actor not in Layer.ACTORS or not a.is_finite() or not b.is_finite():return false
	var branch:=route if not route.is_empty() else route_for(id,actor)
	var rank:=tier if tier>=0 else tier_for(id)
	serial+=1
	var packet:Dictionary={"actor":actor,"route":branch,"tier":rank,"phase":phase,"origin":a,"target":b,"source_id":id,"target_id":to,"event_id":key if key!="" else str(serial),"leg":leg,"amount":amount,"points":points,"delay":delay}
	if duration>0.:packet.duration=duration
	packet.merge(extra,true)
	if phase in ["secondary","zone","absorb"]:packet.sync_cast=false
	var result:bool=layer.push_event(packet)
	if result:
		audio.battle_cue(phase,actor,rank,leg,float(packet.get("delay",0.)),float(packet.get("duration",.23)))
	return result

func native(ev:Dictionary)->void:
	var m=owner.app.model
	var wave:int=int(ev.get("wave",m.state.battle.wave))
	var tick:int=int(ev.get("tick",m.state.battle.tick))
	if wave!=last_wave or tick!=last_tick:
		seen_native.clear();healer_tail.clear();mushroom_landed.clear();mushroom_centers.clear();last_wave=wave;last_tick=tick
	for old in seen_native:
		if is_same(old,ev):return
	seen_native.append(ev)
	var k:String=str(ev.get("kind",""))
	var id:int=int(ev.get("from",-1))
	var to:int=int(ev.get("to",-1))
	var r:Dictionary=ev.get("t10_receipt",{})
	var who:String=actor_for(id,str(r.get("actor","")))
	var source=owner.app.main_view.nodes.get(id)
	var p:Vector2=owner.coord(to,Vector2.INF)
	if k=="s5_guard_action" and not ev.get("m11_follow_action",false) and ev.get("action")=="attack" and who in ["bigmouth","deepseek","longneck"] and p.is_finite():
		var a:Vector2=owner.hand(source,who,p)
		var end:Vector2=p+Vector2(0,-12)
		var dur:float=.10 if who=="bigmouth" else clampf(a.distance_to(end)*.0009+.14,.20,.29)*.62
		var aiming:=false
		if who=="longneck" and route_for(id,who)=="longneck_snipe":
			for receipt:Dictionary in m.route_events:
				if int(receipt.get("id",-1))==id and int(receipt.get("target",-1))==to and int(receipt.get("tick",-99))==tick and receipt.get("kind") in ["aim","interrupt"]:aiming=true
		send(who,id,to,"cast",a,end,"normal",0.,[],dur,0.,"",-1,"",{"aiming":aiming})
	elif k=="mushroom_attack" and who=="mushroom":
		var point:=Layer.xy(ev.get("position"))
		var a:Vector2=owner.hand(source,who,point)
		var g:Dictionary=m.unit(id)
		mushroom_centers[id]=point
		send(who,id,int(g.get("target",-1)),"cast",a,point,"normal",0.,[],clampf(a.distance_to(point)*.0013+.23,.33,.51)*.62)
	elif k=="hit" and not r.is_empty():
		var hp:int=int(r.get("hp",0))
		var shield:int=int(r.get("shield",0))
		var point:=Layer.xy(r.get("point"))
		var leg:=str(r.get("leg",""))
		if hp<=0 and shield<=0:return
		if not bool(r.get("guardian_target",false)) and who in Layer.ACTORS and who!="claude" and not leg.begins_with("fire_"):
			if leg=="snipe_follow" or (who=="mushroom" and leg=="echo"):return
			if who=="mushroom" and ev.has("splash_tick"):
				if mushroom_landed.has(id):return
				mushroom_landed[id]=true
				point=mushroom_centers.get(id,point)
			var phase:="secondary" if not leg.is_empty() else "hit"
			var a:Vector2=owner.hand(source,who,point)
			send(who,id,to,phase,a,point,leg,hp)
		# Actual shield absorption is attributed only to the shield event/route.
	elif k=="heal" and who=="healer" and not ev.get("snail",false) and int(ev.get("amount",0))>0 and p.is_finite():
		var end:=p+Vector2(0,-24)
		var a:Vector2=healer_tail.get(id,owner.hand(source,who,end))
		var relay:bool=healer_tail.has(id)
		var dur:=.17 if relay else .21
		send(who,id,to,"cast",a,end,"relay" if relay else "normal",0.,[],dur)
		send(who,id,to,"heal",a,end,"relay" if relay else "normal",ev.amount,[],.34)
		healer_tail[id]=end
	elif k=="bell_pulse" and who=="bell":
		var ids:Array=ev.get("t10_shield_ids",ev.get("targets",[])) if ev.get("effect")=="shield" else ev.get("targets",[])
		var a:Vector2=owner.hand(source,who,Layer.xy(ev.get("position")))
		for target in ids:
			var q:Vector2=owner.coord(int(target),Vector2.INF)
			if not q.is_finite():continue
			var point:=q+Vector2(0,-20)
			send(who,id,int(target),"cast",a,point,"normal",0.,[],.18)
			send(who,id,int(target),"shield" if ev.get("effect")=="shield" else "buff",a,point,"normal",0.,[],.48)

func route(ev:Dictionary,actor:String,a:Vector2,b:Vector2)->void:
	var k:=str(ev.get("kind",""))
	var phase:=""
	var points:Array=ev.get("m8_targets",ev.get("t10_points",[]))
	var leg:=str(ev.get("m8_leg",k))
	var dur:=0.
	match k:
		"fire_throw":phase="cast";dur=.25
		"fire_impact":phase="hit"
		"ember_spread":phase="secondary"
		"rain_lift":phase="cast";dur=.50
		"rain_start","rain_extend","rain_relay":phase="zone"
		"m8_watch_absorb":phase="absorb"
		"m8_leaf_saved":phase="shield"
		"m8_duet_return":phase="buff"
		"interrupt":phase="control";leg="follow_interrupt" if ev.get("m11_leg","")=="follow_interrupt" else "interrupt"
		"snipe_follow":phase="secondary";leg="snipe_follow"
		"echo":
			if actor=="mushroom" and float(ev.get("amount",0))>0:phase="secondary"
		"push","cover","brace","rebound":phase="control"
	if phase.is_empty():return
	# Other real damage, including pierce/echo/aftershock, is already emitted
	# from t10_receipt. Do not double-draw the same damage.
	var enemy:=str(ev.get("m8_caster",""))
	for unit:Dictionary in owner.app.model.state.battle.enemies:
		if unit.id==int(ev.get("target",-1)):enemy=str(unit.actor);break
	var delay:=0.
	if k=="snipe_follow":
		delay=.105
		send(actor,int(ev.id),int(ev.get("target",-1)),"cast",a,b,leg,0.,[],delay,0.,str(ev.get("route","")),int(ev.get("tier",0)),"follow-cast:"+str(ev.get("seq",-1)),{"enemy":enemy})
	send(actor,int(ev.id),int(ev.get("target",-1)),phase,a,b,leg,float(ev.get("amount",0)),points,dur,delay,str(ev.get("route","")),int(ev.get("tier",0)),"route:"+str(ev.get("seq",-1)),{"enemy":enemy})

func suppress_old(fx:Dictionary)->bool:
	# Keep original damage numbers, treasure interactions, field-state art and
	# unmatched special feedback. Only visuals explicitly owned above are replaced.
	var k:=str(fx.get("kind",""))
	if k in ["number","box"] or fx.has("chip_style"):return false
	return k in ["shot","relay","rescue","charge","pierce","echo","fire_throw","fire_impact","ember_spread","rain_relay","rebound","push","cover","brace","m8_watch_absorb","m8_leaf_saved","m8_duet_return","snipe_follow","interrupt"]
