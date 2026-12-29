extends RefCounted

## Orthogonal evidence, not another combat resolver. Every paid contribution is
## nominated at the actual successful branch, not inferred from the unit's tier.
## V4/V5 historical run receipts remain unchanged unless explicitly observed.
const VERSION:="m67.evolution-evidence/1"
const M8_VERSION:="m8.evolution-evidence/1"
# Unique route + presentation kind -> effect / minimum tier / unit / proof.
# Ambiguous shared kinds require an explicit branch nomination at the callsite.
const SPEC={
	"bigmouth_bump/charge":["reflect_ready",0,"opportunity","preparation"],
	"bigmouth_bump/bump":["reflect_contact_damage",0,"enemy_hp","realized"],
	"bigmouth_bump/push":["reflect_push_order",1,"pixels","scheduled"],
	"bigmouth_cover/cover":["intercepted_hit_loss",0,"guard_hp","realized"],
	"bigmouth_cover/brace":["interception_brace",1,"ticks","state_grant"],
	"healer_leaf/charge":["reserve_leaf",0,"opportunity","preparation"],
	"healer_leaf/shield":["leaf_rescue_shield",1,"shield_hp","state_grant"],
	"healer_leaf/rescue":["leaf_rescue_heal",0,"guard_hp","realized"],
	"longneck_snipe/aim":["aimed_primary_hit",0,"enemy_hp","primary_not_extra"],
	"longneck_snipe/interrupt":["cancel_throw",1,"interrupts","realized"],
	"fog_runner/mist":["runner_first_marker",0,"targets","marker_applied"],
	"fog_runner/slow":["runner_retarget",1,"ticks","marker_applied"],
	"fog_corridor/mist":["corridor_span",0,"pixels","state_grant"],
	"mushroom_burst/burst":["held_primary_hit",0,"enemy_hp","primary_not_extra"],
	"mushroom_burst/echo":["held_outer_explosion",1,"enemy_hp","realized"],
	"mushroom_mat/mat":["mycelium_zone",0,"pixels","state_grant"],
	"mushroom_mat/echo":["mycelium_relocation_blast",1,"enemy_hp","realized"],
	"deepseek_rebound/push":["tidal_push_order",0,"targets","scheduled"],
	"deepseek_rebound/rebound":["tidal_rebound_damage",1,"enemy_hp","realized"],
	"claude_fold/fold":["primary_seal_shield",0,"shield_hp","state_grant"],
	"claude_fold/shield":["seal_break_transfer",1,"shield_hp","state_grant"],
	"claude_trap/snare":["seal_primary_area",0,"pixels","state_grant"],
	"claude_trap/slow":["seal_trailing_markers",1,"targets","marker_applied"],
	"bell_duet/beat":["duet_aura",0,"targets","state_grant"],
	"bell_duet/duet":["duet_cooldown_saved",1,"cooldown_ticks","realized"],
	"bell_watch/shield":["calm_primary_shield",0,"shield_hp","state_grant"],
	"bell_watch/watch":["watch_cooldown_saved",1,"cooldown_ticks","realized"],
}
var battle_ref:Dictionary={}
var by_wave:Dictionary={}
var pending_push:Dictionary={}
func bind(m)->void:
	if is_same(battle_ref,m.state.battle):return
	battle_ref=m.state.battle;by_wave.clear();pending_push.clear()

static func definition(event:Dictionary,details:Dictionary)->Dictionary:
	var k:String=str(event.get("route",""))+"/"+str(event.get("kind",""))
	var row:Array=SPEC.get(k,[])
	var result:Dictionary={}
	if not row.is_empty():result={"effect":row[0],"required_tier":row[1],"unit":row[2],"proof":row[3]}
	result.merge(details,true)
	if not result.has("effect"):return {}
	result["schema"]=VERSION
	result["observed_tier"]=int(event.get("tier",0))
	result["value"]=float(result.get("value",event.get("amount",0.0)))
	result["required_tier"]=int(result.get("required_tier",0))
	result["is_paid_effect"]=result.required_tier>0
	return result

# Preserves the existing cue, order, amount, tier and all legacy consumers.
static func emit_player_cue(m,event:Dictionary,details:Dictionary={})->Dictionary:
	var row:=definition(event,details)
	if row.is_empty():return {}
	if m.m8_enabled:row.schema=M8_VERSION
	event["m67_evidence"]=row
	return row
func annotate(m,event:Dictionary,details:Dictionary={})->void:
	bind(m)
	var row:=emit_player_cue(m,event,details)
	if not row.is_empty():_ingest(m,event,row)

func direct(m,g:Dictionary,effect:String,target:int,value:float,required:int,unit:String,proof:String,details:Dictionary={})->void:
	bind(m)
	if value<=0 or g.is_empty():return
	var e={"id":g.id,"target":target,"route":m.route_for(g.id),"kind":"observation_only","wave":m.state.battle.wave+1,"tick":m.state.battle.tick,"tier":m.tier(g.id),"amount":value}
	var row:=definition(e,{"effect":effect,"required_tier":required,"unit":unit,"proof":proof})
	row.merge(details,true)
	if "m8_enabled" in m and m.m8_enabled:row.schema=M8_VERSION
	_ingest(m,e,row)

func _add(into:Dictionary,key:String,row:Dictionary)->void:
	var first:Dictionary=into.get_or_add(key,{"effect":row.effect,"required_tier":row.required_tier,"observed_tier":row.observed_tier,
		"is_paid_effect":row.is_paid_effect,"unit":row.unit,"proof":row.proof,"events":0,"quantity":0.0,"master_extra_same_unit":0.0})
	first.events+=1
	first.quantity+=float(row.value)
	first.master_extra_same_unit+=float(row.get("master_extra",0.0))

func _ingest(_m,event:Dictionary,row:Dictionary)->void:
	if row.required_tier<1 or row.observed_tier<row.required_tier or row.proof!="realized" or row.value<=0.0:return
	if float(row.get("master_extra",0.0))>row.value+0.000001 or (row.has("master_extra") and row.observed_tier<2):return
	if row.unit not in ["pixels","guard_hp","enemy_hp","interrupts"]:return
	var key:String="%s/E%d/%s/%s/R%d"%[event.route,row.observed_tier,row.effect,row.proof,row.required_tier]
	var wave:Dictionary=by_wave.get_or_add(str(event.wave),{})
	_add(wave,key,row)

func native(_m,_g:Dictionary,_action:String,_unit:String,_value:int)->void:pass

func observe_living(_m)->void:pass

func schedule_push(m,g:Dictionary,target:Dictionary)->void:
	bind(m)
	pending_push[int(target.id)]={"source":g.id,"tier":m.tier(g.id),"wave":m.state.battle.wave,"tick":target.push_at,"pixels":target.push_distance}

func before_pushes(m)->Dictionary:
	bind(m)
	var b:Dictionary=m.state.battle
	var planned:Dictionary={}
	for e:Dictionary in b.enemies:
		if not pending_push.has(int(e.id)):continue
		var order:Dictionary=pending_push[e.id]
		if order.wave==b.wave and order.tick==b.tick and e.push_at==b.tick and is_equal_approx(float(e.push_distance),float(order.pixels)):
			planned[e.id]=order.duplicate()
			planned[e.id].before=float(e.distance)
	return planned

func resolve_pushes(m,planned:Dictionary)->void:
	bind(m)
	var b:Dictionary=m.state.battle
	for id in pending_push.keys():
		var order:Dictionary=pending_push[id]
		if order.wave==b.wave and order.tick>b.tick:continue
		pending_push.erase(id)
		if not planned.has(id):continue
		var x:Dictionary=planned[id]
		var target:Dictionary={}
		for e:Dictionary in b.enemies:
			if e.id==id:target=e;break
		var source:Dictionary=m.unit(int(x.source))
		var moved:float=x.before-float(target.get("distance",x.before))
		if source.is_empty() or target.is_empty() or moved<=.000001 or target.get("push_at",-1)==b.tick:
			continue
		var meta:Dictionary={}
		if int(x.tier)==2:meta.master_extra=maxf(0.0,moved-minf(float(x.before),32.0))
		direct(m,source,"reflect_push_landed",int(id),moved,1,"pixels","realized",meta)

func report(m)->Dictionary:
	bind(m)
	return {"by_wave":by_wave.duplicate(true)}
