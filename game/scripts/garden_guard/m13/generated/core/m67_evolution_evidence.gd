extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m67_evolution_evidence.gd
## Orthogonal evidence, not another combat resolver. Every paid contribution is
## nominated at the actual successful branch, not inferred from the unit's tier.
## V4/V5 historical run receipts remain unchanged unless explicitly observed.
const VERSION:="m67.evolution-evidence/1"
const M8_VERSION:="m8.evolution-evidence/1"
const REQUESTED:=true
static var asked:bool=OS.get_cmdline_user_args().has("--m67") or OS.get_cmdline_user_args().has("--m67-evolution-evidence")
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
var effects:Dictionary={}
var by_wave:Dictionary={}
var native_hp:Dictionary={}
var living_by_tier:Array=[0,0,0]
var living_by_wave:Dictionary={}
var witnesses:Dictionary={}
var unclassified:Dictionary={}
var violations:Array=[]
var last_living_tick:Vector2i=Vector2i(-1,-1)
var pending_push:Dictionary={}
var pending_canceled:=0

static func elected(m)->bool:
	return asked and m.has_method("v5_evolution_active") and m.v5_evolution_active() and (OS.get_cmdline_user_args().has("--m67-evolution-evidence") or (m.has_method("m67_active") and m.m67_active()))

func bind(m)->void:
	var b:Dictionary=m.state.battle
	if is_same(b,battle_ref):return
	battle_ref=b
	effects.clear();by_wave.clear();native_hp.clear();witnesses.clear();unclassified.clear();violations.clear();pending_push.clear();pending_canceled=0
	living_by_tier=[0,0,0];living_by_wave.clear();last_living_tick=Vector2i(-1,-1)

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
func annotate(m,event:Dictionary,details:Dictionary={})->void:
	bind(m)
	var row:=definition(event,details)
	if row.is_empty():
		var key:String=str(event.get("route",""))+"/"+str(event.kind)
		unclassified[key]=int(unclassified.get(key,0))+1
		return
	if "m8_enabled" in m and m.m8_enabled:row.schema=M8_VERSION
	event["m67_evidence"]=row.duplicate(true)
	_ingest(m,event,row)

# Used only for genuine resolved receipts which have no presentation cue.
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
	if row.required_tier>row.observed_tier or row.value<0.0 or float(row.get("master_extra",0.0))>row.value+.000001 or (row.has("master_extra") and row.observed_tier<2):
		if violations.size()<16:violations.append({"event":event.duplicate(true),"row":row.duplicate(true)})
		return
	var key:String="%s/E%d/%s/%s"%[event.route,row.observed_tier,row.effect,row.proof]
	# Never merge an E0 contact with an E1-only extra on the same paid guard.
	if battle_ref.get("m12_trial",false):key+="/R%d"%int(row.required_tier)
	_add(effects,key,row)
	var wave:Dictionary=by_wave.get_or_add(str(event.wave),{})
	_add(wave,key,row)
	var examples:Array=witnesses.get_or_add(key,[])
	if examples.size()<3:examples.append({"unit_id":event.id,"target_id":event.target,"tick":event.tick,"wave":event.wave,"cue_kind":event.kind,"seq":event.get("seq",-1),"evidence":row.duplicate(true)})

# HP actually resolved by the native combat core, by tier. Includes native
# actions even without a branch, but is NOT a counterfactual damage increase.
# The effect ledger is a subset: never sum native HP with branch receipts.
func native(m,g:Dictionary,action:String,unit:String,value:int)->void:
	bind(m)
	if g.is_empty() or not g.has("pad") or value<=0:return
	var tier:int=m.tier(g.id)
	var key:String="%s/E%d/%s/%s/%s"%[g.actor,tier,m.route_for(g.id),action,unit]
	var row:Dictionary=native_hp.get_or_add(key,{"actor":g.actor,"route":m.route_for(g.id),"tier":tier,"action":action,"unit":unit,"quantity":0,"events":0})
	row.quantity+=value;row.events+=1

func observe_living(m)->void:
	bind(m)
	var b:Dictionary=m.state.battle
	if b.phase!="battle":return
	var tick:=Vector2i(int(b.wave),int(b.tick))
	if last_living_tick==tick:return
	last_living_tick=tick
	var stage:Array=living_by_wave.get_or_add(str(b.wave+1),[0,0,0])
	for g:Dictionary in b.guardians:
		if g.hp<=0:continue
		var tier:int=clampi(m.tier(g.id),0,2)
		living_by_tier[tier]+=1;stage[tier]+=1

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
		if not planned.has(id):pending_canceled+=1;continue
		var x:Dictionary=planned[id]
		var target:Dictionary={}
		for e:Dictionary in b.enemies:
			if e.id==id:target=e;break
		var source:Dictionary=m.unit(int(x.source))
		var moved:float=x.before-float(target.get("distance",x.before))
		if source.is_empty() or target.is_empty() or moved<=.000001 or target.get("push_at",-1)==b.tick:
			pending_canceled+=1;continue
		var meta:Dictionary={}
		if int(x.tier)==2:meta.master_extra=maxf(0.0,moved-minf(float(x.before),32.0))
		direct(m,source,"reflect_push_landed",int(id),moved,1,"pixels","realized",meta)

func report(m)->Dictionary:
	bind(m)
	return {"schema":M8_VERSION if ("m8_enabled" in m and m.m8_enabled) else VERSION,"scope":"native observed effects; charge/scheduled/status grants separate; paid effect means explicit conditional branch, not merely a paid guard; ordinary actual HP is not a causal E0/E1 difference; tier-II subset must never be added twice",
		"effects":effects.duplicate(true),"by_wave":by_wave.duplicate(true),"native_hp_by_stage":native_hp.duplicate(true),"living_unit_ticks":living_by_tier.duplicate(),
		"living_by_wave":living_by_wave.duplicate(true),"witnesses":witnesses.duplicate(true),"unclassified":unclassified.duplicate(true),"violations":violations.duplicate(true),
		"scheduled_push_unresolved":pending_push.size(),"scheduled_push_canceled_or_replaced":pending_canceled}

