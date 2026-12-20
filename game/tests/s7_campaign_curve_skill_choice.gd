extends "res://tests/s7_campaign_curve_audit.gd"
## Same official C0 growth, deterministic lineup policy and stage seed; only when the human elects to cast changes.
class EffectReader extends "res://scripts/garden_guard/s5_combat_v2.gd":
	var periodic:Array=[]
	func tick()->void:
		super.tick()
		for ev in m.events:
			if str(ev.get("kind",""))=="aid" and ev.get("compact_tick",false) and int(ev.get("amount",0))>0:
				periodic.append({"wave":int(m.state.battle.wave)+1,"tick":int(m.state.battle.tick),"unit":int(ev.to),"healed":int(ev.amount)})
var observed:EffectReader
var arm:=0
var records:Array=[]
func build_model(id:String,profile:String):
	var m=super.build_model(id,profile)
	if m!=null:observed=EffectReader.new(m);m.combat=observed
	return m
func cast_curve(m,acts:Array,lengths:Array)->void:
	if arm==2:return
	var b:Dictionary=m.state.battle
	if b.commands_left<=0 or b.food<2:return
	if arm==1:
		var urgent:=false
		for e in b.enemies:
			if e.hp>0 and m.targetable(e) and e.distance/maxf(float(lengths[e.lane]),1.0)>=.75:urgent=true;break
		if not urgent:
			for g in b.guardians:
				if g.hp>0 and g.hp<=.25*float(m.stats(g.actor).hp):urgent=true;break
		if not urgent:return
	var ev_start:int=m.events.size()
	var past:int=acts.size()
	var e0:Dictionary={};var g0:Dictionary={}
	for e in b.enemies:e0[e.id]=[e.hp,e.distance,e]
	for g in b.guardians:g0[g.id]=[g.hp,g]
	var food_before:int=b.food
	super.cast_curve(m,acts,lengths)
	if acts.size()==past:return
	var info:Dictionary=acts[-1]
	var enemies:Array=[];var allies:Array=[]
	var dmg:=0;var kills:=0;var heal:=0;var push:=0.0;var tagged:Array=[]
	for j in range(ev_start,m.events.size()):
		var ev:Dictionary=m.events[j]
		if str(ev.get("kind",""))=="s5_tool":
			for unit in ev.get("fx_targets",[]):tagged.append(int(unit.id))
	for id in e0:
		var old:Array=e0[id];var e:Dictionary=old[2];var lost:int=maxi(0,int(old[0])-int(e.hp));var shifted:=maxf(0.0,float(old[1])-float(e.distance))
		if lost<=0 and shifted<.01:continue
		dmg+=lost;push+=shifted;kills+=int(old[0]>0 and e.hp<=0)
		enemies.append({"id":id,"type":e.actor,"hp_before":old[0],"hp_after":e.hp,"damage":lost,"dead":e.hp<=0,"push_px":shifted})
	for id in g0:
		var old:Array=g0[id];var g:Dictionary=old[1];var gained:int=maxi(0,int(g.hp)-int(old[0]))
		if gained>0:allies.append({"id":id,"actor":g.actor,"hp_before":old[0],"hp_after":g.hp,"healed":gained});heal+=gained
	records.append({"wave":b.wave+1,"tick":b.tick,"food_before":food_before,"food_after":b.food,"spell":info.get("detail",{}).get("tool",""),"declared_targets":tagged,"actual_hp_damage":dmg,"actual_kills":kills,"direct_friendly_healing":heal,"push_px":push,"hostiles":enemies,"allies":allies})
func audit(id:String,profile:String,variant:int)->Dictionary:
	arm=variant;records=[]
	var r:=super.audit(id,profile,0)
	r.style=variant
	r["active_skill_comparison"]={"policy":["ordinary","only_guard_under_25pct_or_enemy_beyond_75pct","no_cast"][variant],"changed_rule":"when to use an equipped skill only; unspent grain may fund future purchases","actual_casts":records.duplicate(true),"periodic_heals":observed.periodic.duplicate(true)}
	observed=null
	return r
