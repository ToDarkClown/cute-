extends "res://scripts/garden_guard/m14/generated/core/treasure_model.gd".HuntCombat

## Scoped adapter for the real resolver. Extra hits/heals bypass the route dispatch,
## not armor, shields, growth, formal metrics or normal treasure protection.
const LOCAL_FORMS={"deepseek_rebound":"deepseek_fan","deepseek_pool":"deepseek_pool","claude_fold":"claude_fold","claude_trap":"claude_trap","bell_watch":"bell_calm","bell_duet":"bell_resonance"}
const M8Ranged=preload("res://scripts/garden_guard/m14/generated/core/m8_ranged_routes.gd")
var held_by:Dictionary={}
var choosing_attack=false
const M67Effects=preload("res://scripts/garden_guard/m14/generated/core/m67_evolution_evidence.gd")
var _m67_book
var _m14_observer:RefCounted
func install_combat_observer(observer:RefCounted)->void:
	_m14_observer=observer
func m67_recording()->bool:
	if _m14_observer!=null:return true
	var b:Dictionary=m.state.battle
	return b.get("level","")=="G003" and not "G003" in m.state.profile.cleared

func _m67_log():
	if _m14_observer!=null:return _m14_observer
	if _m67_book==null:_m67_book=M67Effects.new()
	return _m67_book
func m67_contribution_report()->Dictionary:
	if not m67_recording():return {}
	return _m67_log().report(m)
func m67_direct(g:Dictionary,effect:String,target:int,value:float,stage:int,unit:String,proof:String,details:Dictionary={})->void:
	if m67_recording():_m67_log().direct(m,g,effect,target,value,stage,unit,proof,details)

func route(g:Dictionary)->String:
	return "" if g.is_empty() or not m.active() else m.route_for(g.id)

func ready(g:Dictionary)->bool:
	return g.get("hp",0)>0 and not Balance.frozen(g,m.state.battle.tick)

func rt(g:Dictionary)->Dictionary:
	return m.route_runtime(g.id)

func paid(g:Dictionary)->bool:
	return m.is_trained(g.id)

func mastered(g:Dictionary)->bool:
	return m.t10_growth and m.tier(g.id)==2

func available(g:Dictionary)->bool:
	return paid(g) and not rt(g).get("spent",false)

func consume(g:Dictionary)->void:
	rt(g)["spent"]=true

func cue(g:Dictionary,kind:String,target:Dictionary,point:Vector2,amount:float=0,details:Dictionary={})->void:
	m.route_event(g.id,kind,target.get("id",-1),point,amount)
	if not m.route_events.is_empty():
		if m67_recording():_m67_log().annotate(m,m.route_events.back(),details)
		else:M67Effects.emit_player_cue(m,m.route_events.back(),details)

func enemy(id:int)->Dictionary:
	for e in m.state.battle.enemies:
		if e.id==id:return e
	return {}

func unit_at(id:int)->Dictionary:
	if id<0:return {}
	return m.unit(id)

# Overridden only by the M67/M8 isolated combat model. Both primary and
# non-recursive derived actions enter this hook exactly once before native armor.
func m8_adjust_attack(a:Dictionary)->Dictionary:return a

func extra(g:Dictionary,e:Dictionary,raw:int,chains:Dictionary,leg:String="")->int:
	if raw<=0 or not m.targetable(e):return 0
	var strike=action(g.id,e.id,raw,g.actor,"route_extra",values(g).damage_type)
	if leg!="" and t10_paint() and "t10_r2_fx" in m and m.t10_r2_fx:strike.t10_leg=leg
	var lost:int=super.apply_attack(m8_adjust_attack(strike) if m.m8_enabled else strike,chains)
	if m67_recording():_m67_log().native(m,g,"route_extra","enemy_hp",lost)
	return lost

func heal_once(g:Dictionary,other:Dictionary,raw:int)->int:
	if other.is_empty() or other.hp<=0 or other.id==g.id or raw<=0:return 0
	var before:int=other.hp
	super.settle_heals([{"from":g.id,"to":other.id,"amount":raw,"snail":false}])
	var gain:int=other.hp-before
	if m67_recording():_m67_log().native(m,g,"route_extra","guard_hp",gain)
	return gain

func guardian_form(g:Dictionary)->String:
	var selected=route(g)
	return str(LOCAL_FORMS.get(selected,"")) if selected!="" else super.guardian_form(g)

func rebuild_values()->void:
	super.rebuild_values()
	if not m.active():return
	for g in m.state.battle.guardians:
		var d:Dictionary=guardian_values[g.id]
		match route(g):
			"deepseek_rebound":d.push=mini(80,32+(16 if "tidal_push" in m.state.battle.upgrades else 0)+m.growth_bonus("tidal_pixels"))
			"deepseek_pool":d.push=0
			"mushroom_mat":
				# V5 already applies the route's base penalty before scaling per-instance damage.
				if not (m.has_method("v5_evolution_active") and m.v5_evolution_active()): d.damage=maxi(1,d.damage-2)
			"claude_fold":d.seal_shield=mini(10,d.seal_shield+2)
			"bell_duet":
				d.interval_multiplier=.7
				d.buff_ticks=40
				d.max_targets=2+(1 if "s3_bell_group" in m.state.battle.upgrades else 0)

func block_enemies()->void:
	super.block_enemies()
	held_by.clear()
	if not m.active():return
	for e in m.state.battle.enemies:
		if e.target<0 or e.target!=e.last_blocker or not e.first_contact or e.burrow_state in ["underground","emerging"]:continue
		var g=unit_at(e.target)
		if g.get("actor")=="bigmouth" and values(g).block>0 and m.targetable(e) and pos(e).distance_to(pad(g))<=values(g).radius:
			held_by[e.id]=g.id

func guardians(attacks:Array,heals:Array)->void:
	if m67_recording():_m67_log().observe_living(m)
	choosing_attack=true
	super.guardians(attacks,heals)
	choosing_attack=false

func valid_enemies(g:Dictionary)->Array:
	var result=super.valid_enemies(g)
	if not choosing_attack or result.is_empty():return result
	var selected=route(g)
	if selected not in ["mushroom_burst","longneck_snipe"]:return result
	var b=m.state.battle
	# A valid manual order always wins, even if a target in contact sorted first.
	var forced=result.filter(func(e):return e.id==b.focus_id)
	var preferred:Dictionary={}
	if not forced.is_empty():preferred=forced[0]
	elif selected=="mushroom_burst":
		for e in result:
			if held_by.has(e.id):
				preferred=e
				break
	elif m.m8_enabled and selected=="longneck_snipe" and M8Ranged.can_snipe(self,g) and result.any(func(e):return M8Ranged.windup(self,e)):
		for e in result:
			if M8Ranged.windup(self,e):
				preferred=e
				break
	elif (g.attack_count+1)%int(values(g).skill.every_attacks)==0:
		for e in result:
			if e.get("throw_at",-1)>=0 or e.get("ember_at",-1)>=0:
				preferred=e
				break
		if preferred.is_empty():
			for e in result:
				if e.get("cast_at",-1)>=0:
					preferred=e
					break
	if not preferred.is_empty() and result[0].id!=preferred.id:
		result.erase(preferred)
		result.push_front(preferred)
	return result

func marker_slow(e:Dictionary,source:int,strength:float,end:int)->void:
	# Only one marker per caster on the same target; formal speed caps use max, not sum.
	for mark in e.s5_slows:
		if mark.get("evo_source",-1)==source:
			mark.slow=strength
			mark.until=end
			return
	e.s5_slows.append({"slow":strength,"until":end,"evo_source":source})
