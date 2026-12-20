extends "res://tests/s7_campaign_curve_audit.gd"
## Isolated test-only exact hit attribution. No runtime hook or combat rules are changed.
class ObservedCombat extends "res://scripts/garden_guard/s5_combat_v2.gd":
	var origin:Dictionary={}
	var totals:Dictionary={}
	var deaths:Array=[]
	var affected:Dictionary={}
	var spawns:Dictionary={}
	var max_elapsed:=0
	func seen(b:Dictionary,e:Dictionary)->void:
		var label:String=str(e.actor)+(" (elite)" if e.get("elite",false) else "")
		origin[e.id]={"id":int(e.id),"label":label,"wave":int(b.wave)+1,"lane":int(e.lane),"tick":int(b.tick)}
		var k:String="%d|%s"%[int(b.wave)+1,label]
		spawns[k]=int(spawns.get(k,0))+1
	func apply_attack(attack:Dictionary,chains:Dictionary)->int:
		var b:Dictionary=m.state.battle
		var reached:Dictionary={}
		for g in b.guardians:
			if int(g.id)==int(attack.to):
				reached=g
				break
		if reached.is_empty() or not origin.has(int(attack.from)):
			return super.apply_attack(attack,chains)
		var past_hp:int=reached.hp
		var past_shield:int=reached.shield
		var attr:Dictionary=origin[int(attack.from)]
		var action_kind:String=str(attack.kind)
		if attack.has("roller_origin"):action_kind="roller_impact"
		if attack.get("boss_impact",false):action_kind="boss_impact"
		var f:String="%d|%s|%s"%[int(b.wave)+1,attr.label,action_kind]
		if not totals.has(f):totals[f]={"attempts":0,"raw":0,"lost_hp":0,"lost_shield":0,"zero_effect":0,"kills":0}
		var tally:Dictionary=totals[f]
		var tick_no:int=b.tick
		var ret:int=super.apply_attack(attack,chains)
		var lost:int=maxi(0,past_hp-int(reached.hp));var shield:int=maxi(0,past_shield-int(reached.shield))
		tally.attempts+=1;tally.raw+=int(attack.amount);tally.lost_hp+=lost;tally.lost_shield+=shield
		if lost+shield==0:tally.zero_effect+=1
		var target:String="%s|%s@%d"%[f,reached.actor,reached.pad]
		affected[target]=int(affected.get(target,0))+lost
		if past_hp>0 and reached.hp<=0:
			tally.kills+=1
			deaths.append({"wave":int(b.wave)+1,"tick":tick_no,"guard":reached.actor,"pad":int(reached.pad),"source_id":int(attack.from),"source":attr.label,"source_lane":attr.lane,"attack":action_kind,"lethal_hp_loss":lost})
		return ret

var audit_combat:ObservedCombat
func build_model(id:String,profile:String):
	var model=super.build_model(id,profile)
	if model==null:return null
	# Fresh mission is already in prep; no enemy has spawned, attacked or moved yet.
	audit_combat=ObservedCombat.new(model)
	audit_combat.spawn_observer=audit_combat.seen
	model.combat=audit_combat
	return model
func audit(id:String,profile:String,variant:int)->Dictionary:
	var r:=super.audit(id,profile,variant)
	if audit_combat!=null:
		r["hit_attribution"]={"attacks":audit_combat.totals,"guard_hp_by_source":audit_combat.affected,"spawned":audit_combat.spawns,"deaths":audit_combat.deaths}
		audit_combat.spawn_observer=Callable()
		audit_combat=null
	return r
