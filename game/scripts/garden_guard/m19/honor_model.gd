extends "res://scripts/garden_guard/m14/economy_model.gd"
## Formal host only. No battle rolls, visibility, input or economic policy are replaced.
signal graduation_committed(run_id:String)

const Honors19 = preload("res://scripts/garden_guard/m19/honors.gd")

func m19_honor_snapshot()->Dictionary:
	return Honors19.snapshot(self)

func _m19_live()->bool:
	# A gallery model, candidate factory and untouched test double cannot record a discovery.
	# Real isolated QA may use the same source model and sandboxed profile, never the player bank.
	return Engine.get_meta("garden_guard_player",false)==true and economy_persist.is_valid() and state.has("battle") and state.has("profile")

var _m19_messages:Array[String]=[]

func m19_take_new_honors()->Array[String]:
	var output:Array[String]=_m19_messages.duplicate()
	_m19_messages.clear()
	return output

func _m19_queue_checkpoint()->void:
	var host:Object=economy_persist.get_object()
	if is_instance_valid(host) and host.has_method("queue_save"):host.call("queue_save")

func _m19_new_message(line:String)->void:
	if not line.is_empty() and line not in _m19_messages:_m19_messages.append(line)

func _m19_note(group:String,key:String,flag:int)->void:
	if not _m19_live() or not Honors19.record(state.profile,group,key,flag):return
	# The same owner places the ordinary typed snapshot in its atomic A/B store.
	# Do not call commit_economy(): showing/earning an honor must not redeem any outstanding currency.
	# Existing queue_save surfaces write failure and keeps the old verified bank intact.
	if group=="routes" and flag in [Honors19.FIRST,Honors19.SECOND]:
		var row:Dictionary=route_info(key)
		var actor:=str(row.get("actor",""))
		var complete:=true
		for rid:String in Honors19.Routes.ROUTES:
			if Honors19.Routes.ROUTES[rid].actor==actor and (int(state.profile[Honors19.KEY].routes.get(rid,0)) & 6)!=6:complete=false
		if complete:
			_m19_new_message("%s · 四种进化形态已入册"%str(Honors19.ACTORS.get(actor,actor)))
		else:
			_m19_new_message("%s · %s形态已入册"%[row.get("name",key),"一进" if flag==Honors19.FIRST else "二进"])
	elif group=="bosses" and flag==Honors19.DEFEAT:
		var id:String=Honors19.Index.BOSSES[key][0]
		_m19_new_message("%s · %s讨伐纪念"%[key,Honors19.Mechanics.boss_definition(id).get("name",id)])
	_m19_queue_checkpoint()

func _m19_finish_state(gid:String)->Dictionary:
	if not Honors19.Index.MAPS.has(gid):return {}
	var region:String=Honors19.Index.MAPS[gid][0]
	var snapshot:=m19_honor_snapshot()
	for row:Dictionary in snapshot.regions:
		if row.id==region:return {"region":row.name,"complete":row.complete,"treasure_complete":row.treasure_complete,"graduate":snapshot.graduation.earned}
	return {}

func settle()->bool:
	if not _m19_live():return super.settle()
	var gid:=str(state.battle.get("level",""))
	var before:=_m19_finish_state(gid)
	if not super.settle():return false
	var after:=_m19_finish_state(gid)
	if after.is_empty() or before.is_empty():return true
	if after.complete and not before.complete:_m19_new_message("%s · 守护纪念章"%str(after.region))
	if after.treasure_complete and not before.treasure_complete:_m19_new_message("%s · 寻宝全收集"%str(after.region))
	if after.graduate and not before.graduate:
		_m19_new_message("毕业合影已入册")
		# super.settle() already committed this victory via the canonical wallet.
		# A duplicate call or a failed write never reaches this transition.
		graduation_committed.emit(str(state.battle.id))
	if not _m19_messages.is_empty():_m19_queue_checkpoint()
	return true

func choose_balance_upgrade(id:String,source:String)->bool:
	if not super.choose_balance_upgrade(id,source):return false
	var route:Dictionary=route_info(id)
	if not route.is_empty() and chosen_routes.get(route.get("actor",""))==id:
		_m19_note("routes",id,Honors19.CHOSEN)
	return true

func train(ticket:Array)->bool:
	var initial:int=int(state.get("battle",{}).get("food",0))
	if not super.train(ticket):return false
	# Read the authoritative paid receipt produced by this exact transaction, not the arrow, choice or preview.
	if not training_receipts.is_empty():
		var rec:Dictionary=training_receipts.back()
		var stage:int=int(rec.get("tier",0))
		if stage in [1,2] and rec.get("run")==state.battle.id and rec.get("id")==ticket[2] and rec.get("route")==ticket[5] and rec.get("balance_before")==initial and rec.get("balance_after")==state.battle.food and initial-int(state.battle.food)==PRICE:
			_m19_note("routes",str(rec.route),Honors19.FIRST if stage==1 else Honors19.SECOND)
	return true

func m19_boss_event(b:Dictionary,e:Dictionary,killed:bool)->void:
	if not _m19_live() or not is_same(b,state.battle) or b.get("phase")!="battle":return
	var gid:=str(b.get("level",""))
	if not Honors19.Index.BOSSES.has(gid) or not e.get("boss") is Dictionary or e.boss.get("id")!=Honors19.Index.BOSSES[gid][0]:return
	if killed:
		if float(e.get("hp",1))<=0 and b.get("goal",{}).get("boss_defeated")==true:_m19_note("bosses",gid,Honors19.DEFEAT)
	elif float(e.get("hp",0))>0:_m19_note("bosses",gid,Honors19.ENCOUNTER)
