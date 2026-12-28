extends "res://scripts/garden_guard/m13/generated/core/m67_combat.gd"
## Generated M13 runtime projection; source of truth: tests/m10_combat.gd
## Read-only normal-grain evidence. Never run these counters in a player's battle
## or the native pressure benchmark: explicit --m10-metrics is required.
var evidence_on:bool=OS.get_cmdline_user_args().has("--m10-metrics")
var counted_battle:Dictionary={}
var guard_instances:Dictionary={}
var guard_by_actor:Dictionary={}
var damage_sources:Dictionary={}
var healing_sources:Dictionary={}
var pad_history:Dictionary={}
var replacements:Array=[]
var healer_pair_ticks:=0
var active_ticks:=0

# Exact per-query memo for the native urgent comparator. No caching survives
# a valid_enemies call: target, slow, lane, charge and focus can change before
# the next guardian. Inside one synchronous filter/sort they cannot change.
var _eta_query:=false
var _eta_values:Dictionary={}

func valid_enemies(g:Dictionary)->Array:
	_eta_values.clear()
	_eta_query=true
	var result:Array=super.valid_enemies(g)
	_eta_query=false
	_eta_values.clear()
	return result

func eta(e:Dictionary)->float:
	if not _eta_query or not e.has("id"):return super.eta(e)
	var id:int=e.id
	if not _eta_values.has(id):_eta_values[id]=super.eta(e)
	return _eta_values[id]


func _m10_enabled()->bool:
	return evidence_on and m.m10_active()

func _m10_bind()->void:
	if is_same(counted_battle,m.state.battle):return
	counted_battle=m.state.battle
	guard_instances.clear()
	guard_by_actor.clear()
	damage_sources.clear()
	healing_sources.clear()
	pad_history.clear()
	replacements.clear()
	healer_pair_ticks=0
	active_ticks=0

func _row(table:Dictionary,key:String)->Dictionary:
	if not table.has(key):table[key]={}
	return table[key]

func _inc(row:Dictionary,key:String,value:int=1)->void:
	row[key]=int(row.get(key,0))+value

func _observe_guards(count_tick:bool)->void:
	_m10_bind()
	var medics:=0
	for g:Dictionary in counted_battle.get("guardians",[]):
		var key:=str(g.id)
		var slot:=str(g.pad)
		var actor:String=g.actor
		var alive:bool=int(g.hp)>0
		var r:=_row(guard_instances,key)
		var ar:=_row(guard_by_actor,actor)
		if r.is_empty():
			r.merge({"actor":actor,"pad":g.pad,"first_wave":int(counted_battle.wave)+1,"last_hp":int(g.hp),"died":false})
			_inc(ar,"instances")
			var old:Dictionary=pad_history.get(slot,{})
			if not old.is_empty() and old.id!=g.id:
				var former:Dictionary=guard_instances.get(str(old.id),{})
				replacements.append({"pad":g.pad,"old_id":old.id,"new_id":g.id,"old_actor":old.actor,"new_actor":actor,"old_down":former.get("died",false),"wave":int(counted_battle.wave)+1})
				_inc(ar,"replacements_after_down" if former.get("died",false) else "other_new_instance_same_pad")
		if not alive and not r.get("died",false):
			r.died=true;r.down_wave=int(counted_battle.wave)+1
			_inc(ar,"downs")
		r.last_hp=int(g.hp)
		r.last_tier=m.tier(g.id)
		pad_history[slot]={"id":g.id,"actor":actor}
		if alive and count_tick:
			_inc(r,"alive_ticks")
			_inc(ar,"alive_ticks")
			if actor=="healer":medics+=1
	if count_tick:
		active_ticks+=1
		if medics>=2:healer_pair_ticks+=1

func tick()->void:
	if not _m10_enabled():
		super.tick()
		return
	_observe_guards(m.state.battle.phase=="battle")
	super.tick()
	_observe_guards(false)

func apply_attack(a:Dictionary,chains:Dictionary)->int:
	if not _m10_enabled():return super.apply_attack(a,chains)
	_m10_bind()
	var g:Dictionary=unit_at(int(a.get("to",-1)))
	if g.is_empty() or not g.has("pad") or int(g.hp)<=0:return super.apply_attack(a,chains)
	var from:int=a.get("from",-1)
	var id:int=g.id
	var before:int=g.hp
	var start:int=m.events.size()
	var lost:int=super.apply_attack(a,chains)
	var hp_loss:=0
	var absorb:=0
	var found:=false
	for i:int in range(start,m.events.size()):
		var e:Dictionary=m.events[i]
		if e.get("kind")!="hit" or int(e.get("to",-1))!=id or int(e.get("from",-2))!=from:continue
		if e.get("t10_receipt",{}).has("hp"):
			hp_loss+=maxi(0,int(e.t10_receipt.hp));found=true
		absorb+=maxi(0,int(e.get("shield_lost",0)))
	if not found:hp_loss=maxi(0,lost)
	if hp_loss<=0 and absorb<=0:return lost
	var ar:=_row(guard_by_actor,g.actor)
	var ir:=_row(guard_instances,str(id))
	var source:=str(a.get("actor","unknown"))+"/"+str(a.get("kind","unknown"))
	var sr:=_row(damage_sources,source)
	for row in [ar,ir,sr]:
		_inc(row,"contacts")
		if hp_loss>0:_inc(row,"hp_damage_hits");_inc(row,"hp_damage",hp_loss)
		if absorb>0:_inc(row,"shield_absorbed",absorb)
	_inc(_row(sr,"target_actors"),g.actor,hp_loss)
	if before>0 and g.hp<=0:_inc(sr,"downs")
	return lost

func _heal_key(source:int,target:int)->String:return str(source)+":"+str(target)

func _record_heal_batch(heals:Array,start:int,mode:String)->void:
	var offered:Dictionary={}
	for h:Dictionary in heals:
		if h.get("snail",false):continue
		var from:int=h.get("from",-1)
		var to:int=h.get("to",-1)
		var who:Dictionary=unit_at(from)
		if who.get("actor","")!="healer":continue
		var k:=_heal_key(from,to)
		if not offered.has(k):offered[k]={"from":from,"to":to,"raw":0,"attempts":0}
		offered[k].raw+=maxi(0,int(h.get("amount",0)))
		offered[k].attempts+=1
	var realized:Dictionary={}
	for i:int in range(start,m.events.size()):
		var e:Dictionary=m.events[i]
		if e.get("kind")!="heal" or e.get("snail",false):continue
		var k:=_heal_key(int(e.get("from",-1)),int(e.get("to",-1)))
		if offered.has(k):realized[k]=int(realized.get(k,0))+maxi(0,int(e.get("amount",0)))
	for k:String in offered:
		var h:Dictionary=offered[k]
		var healed:int=realized.get(k,0)
		var source:=str(h.from)+"/"+mode
		var r:=_row(healing_sources,source)
		_inc(r,"attempts",h.attempts)
		_inc(r,"requested",h.raw)
		_inc(r,"effective",healed)
		var target:Dictionary=unit_at(h.to)
		# Unspent request on a living, now-full target is cap spill. Otherwise
		# mark separately rather than pretending a canceled target was overhealed.
		var unspent:int=maxi(0,h.raw-healed)
		var full:bool=not target.is_empty() and target.hp>=m.stats(target.actor).hp
		_inc(r,"cap_spill" if full else "unrealized_other",unspent)
		_inc(_row(r,"targets"),str(h.to),healed)

func settle_heals(heals:Array)->void:
	if not _m10_enabled():super.settle_heals(heals);return
	_m10_bind()
	var start:int=m.events.size()
	super.settle_heals(heals)
	_record_heal_batch(heals,start,"normal")

func heal_once(g:Dictionary,other:Dictionary,raw:int)->int:
	if not _m10_enabled():return super.heal_once(g,other,raw)
	_m10_bind()
	if other.is_empty() or other.get("hp",0)<=0 or other.id==g.id or raw<=0:return super.heal_once(g,other,raw)
	var start:int=m.events.size()
	var gain:int=super.heal_once(g,other,raw)
	_record_heal_batch([{"from":g.id,"to":other.id,"amount":raw,"snail":false}],start,"route_extra")
	return gain

func m10_metrics_report()->Dictionary:
	if not _m10_enabled():return {}
	_observe_guards(false)
	return {"schema":"m10.guard-natural-evidence/1","scope":"real attack and heal settlement; requested but unlanded is distinct from effective; no hypothetical damage","guard_by_actor":guard_by_actor.duplicate(true),"instances":guard_instances.duplicate(true),"sources":damage_sources.duplicate(true),"healing":healing_sources.duplicate(true),"replacements":replacements.duplicate(true),"battle_ticks":active_ticks,"two_or_more_live_healer_ticks":healer_pair_ticks}
