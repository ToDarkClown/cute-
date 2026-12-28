extends RefCounted
## Generated M13 runtime projection; source of truth: tests/rework_r2_contacts.gd
## View-side transaction collector. Never advances the model, reads random numbers or reapplies damage.
var pending:Dictionary={}
var poses:Dictionary={}
var observed:Array=[]

func clear():
	pending.clear()
	for id in poses:
		var n=poses[id].view.get_ref()
		if is_instance_valid(n):
			if n.has_meta("r2_contact_pose"):n.remove_meta("r2_contact_pose")
			if poses[id].get("terminal",false):n.queue_free()
	poses.clear()
	observed.clear()

func expect(layer,id:int):
	var n=layer.app.main_view.nodes.get(id)
	if not is_instance_valid(n) or n.guard_animation!=null:return
	if not poses.has(id):poses[id]={"view":weakref(n),"waiting":0,"left":0.0}
	var s:Dictionary=poses[id]
	s.waiting+=1
	n.set_meta("r2_contact_pose",1 if s.left>0. else 0)

func keep_terminal(layer,event:Dictionary)->bool:
	var id=int(event.id)
	if not poses.has(id) or not poses[id].get("lethal",false):return false
	var n=poses[id].view.get_ref()
	if not is_instance_valid(n) or layer.app.main_view.nodes.get(id)!=n:return false
	# Keep only the original sprite until the real killing projectile lands.
	# It is no longer a target and no longer participates in the battle view's ID lookup.
	layer.app.main_view.nodes.erase(id)
	n.reparent(layer,true)
	n.show_bar=false
	n.position=Vector2(event.position[0],event.position[1])
	poses[id].terminal=true
	poses[id].end_at=Vector2(n.position)
	return true

func clock(delta:float):
	for id in poses.keys():
		var s:Dictionary=poses[id];var n=s.view.get_ref()
		if not is_instance_valid(n):
			poses.erase(id);continue
		s.left=maxf(0.,s.left-delta)
		if s.get("terminal",false) and s.waiting==0:
			var fade=clampf(s.left/.20,0.,1.)
			n.modulate.a=fade
			if not n.reduced_motion:n.position=s.end_at+Vector2.UP*(1.-fade)*7.
		if s.waiting==0 and s.left<=0.:
			if n.has_meta("r2_contact_pose"):n.remove_meta("r2_contact_pose")
			if s.get("terminal",false):n.queue_free()
			poses.erase(id)
		else:n.set_meta("r2_contact_pose",1 if s.left>0. else 0)

func advance(layer,fx:Dictionary):
	if fx.age<0. or not fx.has("r2_receipt") or fx.get("r2_released",false):return
	fx.r2_released=true
	var r:Dictionary=fx.r2_receipt
	var target:int=r.id
	var n=layer.app.main_view.nodes.get(target)
	if poses.has(target):
		var state:Dictionary=poses[target]
		state.waiting=maxi(0,state.waiting-1)
		if state.get("terminal",false):n=state.view.get_ref()
		if is_instance_valid(n) and state.view.get_ref()==n and r.hp>0:
			state.left=.20 if state.get("terminal",false) else .11
			n.set_meta("r2_contact_pose",1)
			# Do not interrupt a visible cast pose. The contact mark and number still land.
			if n.current_pose in ["idle","move","hurt"]:n.set_pose("hurt")
	if observed.size()>=200:observed.pop_front()
	observed.append({"target":target,"source":fx.source,"leg":r.leg,"hp":r.hp,"shield":r.shield,
		"delay":fx.r2_delay,"late":fx.age,"tick":fx.tick,"wave":fx.wave,"seq":fx.seq})

func commit(layer,shot:Dictionary):
	if shot.is_empty():return
	shot.commit=true
	var i:int=layer.ledger.size()-1-(layer.serial-1-int(shot.seq))
	if i>=0 and i<layer.ledger.size():layer.ledger[i].commit=true

func number_at(layer,r:Dictionary,delay:float):
	var p:Vector2=r.point
	var is_shield:bool=r.hp<=0 and r.shield>0
	var value:int=r.shield if is_shield else r.hp
	if value<=0:return
	var fx:Dictionary=layer.add_fx(r.actor,"number",p,p+Vector2(0,-47),r.source,"shield" if is_shield else "hit",value,[],.42,delay)
	fx.r2_receipt=r;fx.r2_delay=delay
	layer.ledger[-1].r2_receipt=r.duplicate(true);layer.ledger[-1].r2_delay=delay

func hit(layer,ev:Dictionary,id:int,key:String):
	var result:Dictionary=ev.t10_receipt
	if int(result.hp)<=0 and int(result.shield)<=0:return
	var r={"id":int(ev.to),"source":id,"actor":str(result.actor),"point":Vector2(result.point),
		"hp":int(result.hp),"shield":int(result.shield),"leg":str(result.leg)}
	expect(layer,r.id)
	if result.get("lethal",false) and poses.has(r.id):poses[r.id].lethal=true
	if r.leg!="":
		# Derivatives are matched to their declared route, ID and target, not to the previous normal hit.
		var bucket=key+":"+r.leg
		if not pending.has(bucket):pending[bucket]=[]
		pending[bucket].append(r)
		return
	var info:Dictionary=layer.prior.get(key,{})
	var wait_for:float=float(info.get("delay",0.0))
	var shot:Dictionary=info.get("projectile",{})
	if ev.has("splash_tick"):
		shot=layer.lob.get("%d:%d"%[id,int(ev.splash_tick)],{})
		if not shot.is_empty():
			wait_for=maxf(0.,float(shot.duration)*.62-float(shot.age))
			layer.prior[key]={"point":shot.b,"delay":wait_for,"projectile":shot}
	if not shot.is_empty():commit(layer,shot)
	number_at(layer,r,wait_for)

func leg(layer,key:String,cue:Dictionary,delay:float):
	var name_=key+":"+str(cue.kind)
	if not pending.has(name_):return
	for r in pending[name_].duplicate():
		if cue.kind=="pierce" and r.id!=int(cue.target):continue
		number_at(layer,r,delay)
		pending[name_].erase(r)
	if pending[name_].is_empty():pending.erase(name_)
