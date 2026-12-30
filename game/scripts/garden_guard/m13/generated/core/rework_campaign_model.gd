extends "res://scripts/garden_guard/m13/generated/core/treasure_model.gd"
## Generated M13 runtime projection; source of truth: tests/rework_campaign_model.gd
## Isolated T6–T9 façade. The formal battle, garden, skills, rewards, objectives,
## control resistance and wave-checkpoint implementation remain authoritative.
## None of the members below is part of state or the production save schema.
const Catalogue = preload("res://scripts/garden_guard/m13/generated/core/rework_route_catalog.gd")
const EvolutionCombat = preload("res://scripts/garden_guard/m13/generated/core/rework_route_combat.gd")
const Sites = preload("res://scripts/garden_guard/m13/generated/core/rework_treasure_sites.gd")
const PRICE := 4
const PANTRY := "rework_pantry"
const EVENT_CAP := 192

# Only installed by a signed, isolated M8 packet. Legacy/T9/Q/M67 default off.
# Explicit switch shared by the isolated M9 model, presentation and controlled probes.
# Older modes never install it.
var m9_enabled := false
func m9_active()->bool:return m9_enabled
# M10 must be installed by signed mission load, or explicitly in its own
# controlled fixture. Standalone legacy M9 does not silently gain features.
var m10_enabled := false
var m10_old_spacing := false
func m10_active()->bool:return m10_enabled
# M11 is isolated, installed only by its signed packet.
var m11_enabled := false
var m11_fx_enabled := true
func m11_active()->bool:return m11_enabled
var m12_enabled:=false
var m12_performance:=true
func m12_active()->bool:return m12_enabled
func m12_perf_enabled()->bool:return m12_active() and m12_performance
func m10_spacing_enabled()->bool:return m10_active() and not m10_old_spacing

var m8_trial := false
var m8_enabled := false # combat skills, not presentation or schedule
var m8_cards := false
var m8_fx := false
var m8_mat_limit := 2
var m8_reach_cache:Dictionary={}
var _m8_foe_cache:Dictionary={}
var _m8_foe_key:Array=[]
const M8Draft=preload("res://scripts/garden_guard/m13/generated/core/m8_draft_rules.gd")

func m8_forecast()->Dictionary:
	var b:Dictionary=state.battle
	var key:Array=[b.id,b.wave,b.get("counterraid_choice",""),b.get("sluice_lane",-1)]
	if key!=_m8_foe_key:
		_m8_foe_cache=M8Draft.future(self)
		_m8_foe_key=key
	return _m8_foe_cache

# The old shield points keep their purchased price/unlock. A point changes
# total longitudinal fire coverage, never cast radius, tick rate or damage.
func m8_fire_bonus_px()->int:
	if not m8_enabled or not active():return 0
	var b:Dictionary=state.battle
	return 4*clampi(int("paper_shield" in b.get("upgrades",[]))+int("paper_guard" in b.get("tree",[]))+growth_bonus("seal_shield"),0,4)

var rework_run := ""
var rework_level := ""
var t10_growth := false # reversible development preset; off is the T9 single-paid-stage model
var with_inheritance := false
var with_hunt := false
var chosen_routes := {} # actor type -> its single direction
var trained := {} # instance id -> {actor, route, inherited}
var _instance_state := {} # ephemeral wave-local charges
var training_receipts: Array = [] # one receipt for each actual 4-grain transaction
var selected_cards: Array = [] # trial selections only; native rewards stay native
var route_events: Array = []
var route_totals := {}
var _serial := 0 # monotonic presentation serial across rollback
var _revision := 0 # invalidate any quote created before a transaction/boundary
var _claimed_sources := {}
var _boundary := {}
var _offer_source := ""
var _offered_routes: Array = []
var _draft_seed := 0 # local to this attempt, never consumes formal combat/reward RNG
var _catalog: Dictionary = {}
var _harvest_credits := 0

func rework_treasure_sites()->Dictionary:
	return Sites.build(self)

func configure_rework(enabled: bool=true, ledger: Dictionary={}, with_treasure: bool=true, carry: bool=false) -> bool:
	var b: Dictionary = state.battle
	if "--test-user" not in OS.get_cmdline_user_args() or not campaign.positions.has(b.get("level","")):
		return false
	if b.phase!="prep" or b.wave!=0 or b.started: return false
	if active(): return enabled # duplicate install must never erase an attempt
	var observer: Callable = combat.spawn_observer
	_clear_local()
	rework_run=""
	rework_level=""
	session_id=""
	mission=""
	claimed=ledger
	with_hunt=false
	if not enabled:
		left={}
		points={}
		paid=0
		order=""
		history=[]
		combat=S5Combat.new(self)
		combat.spawn_observer=observer
		return true
	var private_rng := RandomNumberGenerator.new()
	private_rng.randomize()
	_draft_seed=private_rng.randi()
	rework_run=b.id
	rework_level=b.level
	with_inheritance=carry
	_catalog=Catalogue.all(t10_growth)
	if m8_enabled:M8Draft.install(_catalog)
	if m11_active():preload("res://scripts/garden_guard/m13/generated/core/m11_copy.gd").route_copy(_catalog)
	if m8_enabled and bool(Engine.get_meta("garden_guard_player",false)):
		preload("res://scripts/garden_guard/campaign_player_words.gd").install_corgi_routes(_catalog)
	if m12_active():
		# Finalize display fields after all route overlays, once per run. IDs,
		# targeting/trigger rules, prices, receipts and payload fields stay intact.
		for route:Dictionary in _catalog.values():
			for field:String in ["name","base","up","up2"]:
				if route.has(field):route[field]=preload("res://scripts/garden_guard/campaign_player_words.gd").guardian_copy(str(route[field]))
	var can_seek:bool=(int(str(b.level).substr(1))>3 and data.guardians.any(func(spec):return can_recruit(spec.id))) if t10_r2_hunt else RouteUpgrades.RANGED.any(func(a):return can_recruit(a))
	if with_treasure and can_seek:
		points=rework_treasure_sites()
		with_hunt=points.size()==LIFE.size()
	if with_hunt:
		mission=b.level
		splash=true
		reset_run()
	else:
		points={}
		left={}
		paid=0
		order=""
		history=[]
		busy.clear()
	combat=EvolutionCombat.new(self)
	combat.spawn_observer=observer
	_capture_boundary()
	return true

func _clear_local()->void:
	_m8_foe_key.clear();_m8_foe_cache.clear();m8_reach_cache.clear()
	chosen_routes={}
	trained={}
	_instance_state={}
	training_receipts=[]
	selected_cards=[]
	route_events=[]
	route_totals={}
	_claimed_sources={}
	_offered_routes=[]
	_offer_source=""
	_harvest_credits=0
	_boundary={}
	_revision+=1

func active()->bool:
	return not rework_run.is_empty() and state.battle.get("id")==rework_run and state.battle.get("level")==rework_level

func capacity()->int:
	var n := int(str(state.battle.get("level","")).substr(1))
	return 3 if n>=200 else (2 if n>=100 else 1)

func unit(id:int)->Dictionary:
	for g in state.battle.get("guardians",[]):
		if g.id==id and g.hp>0:return g
	return {}

func route_for(id:int)->String:
	var g=unit(id)
	return str(chosen_routes.get(g.get("actor",""),"")) if active() and not g.is_empty() else ""

func tier(id:int)->int:
	if not active() or not trained.has(id) or unit(id).is_empty():return 0
	var rec:Dictionary=trained[id]
	# An existing T9 paid receipt has no tier; it is stage I, not a free reset.
	return clampi(int(rec.get("tier",1)),0,2 if t10_growth else 1)

func is_trained(id:int)->bool:
	return tier(id)>0

func route_runtime(id:int)->Dictionary:
	if not active() or unit(id).is_empty():return {}
	if not _instance_state.has(id):_instance_state[id]={}
	return _instance_state[id]

func route_runtime_view(id:int)->Dictionary:
	return _instance_state.get(id,{}) if active() and not unit(id).is_empty() else {}

func route_info(id:String)->Dictionary:
	return _catalog.get(id,{})

func route_event(id:int,kind:String,target:int,point:Vector2,amount:float=0.0)->void:
	if not active():return
	_serial+=1
	var b=state.battle
	var rid=route_for(id)
	# Actual post-mitigation HP deltas supplied by Fire.note; report persists
	# through archive/retry even if the short-lived visual event buffer wraps.
	if m8_enabled and amount>0 and kind in ["fire_impact","fire_tick"]:
		var key:String="m8_fire_impact_hp" if kind=="fire_impact" else "m8_fire_burn_hp"
		b.report[key]=int(b.report.get(key,0))+int(amount)
	var e={"id":id,"kind":kind,"target":target,"point":point,"amount":amount,"tick":b.tick,
		"wave":b.wave+1,"seq":_serial,"route":rid}
	if t10_growth:e["tier"]=tier(id)
	route_events.append(e)
	if route_events.size()>EVENT_CAP:route_events.pop_front()
	if not rid.is_empty() and kind not in ["train","learn_route"]:
		if not route_totals.has(rid):route_totals[rid]={}
		var counts:Dictionary=route_totals[rid]
		counts[kind]=int(counts.get(kind,0))+1

func eligible(g:Dictionary)->bool:
	return active() and state.battle.phase=="prep" and not g.is_empty() and g.hp>0 and chosen_routes.has(g.actor) and tier(g.id)<(2 if t10_growth else 1)

func quote(id:int)->Array:
	if not eligible(unit(id)):return []
	var b=state.battle
	var ticket=[b.id,b.wave,id,b.food,_revision,route_for(id)]
	if t10_growth:ticket.append_array([tier(id),tier(id)+1])
	return ticket

func train(ticket:Array)->bool:
	if ticket.size()!=(8 if t10_growth else 6) or not ticket[2] is int or ticket!=quote(ticket[2]) or state.battle.food<PRICE:return false
	var id:int=ticket[2]
	var g=unit(id)
	var receipt={"id":id,"actor":g.actor,"route":ticket[5],"wave":state.battle.wave+1,"food":PRICE}
	var rec={"actor":g.actor,"route":ticket[5],"inherited":bool(trained.get(id,{}).get("inherited",false))}
	if t10_growth:
		rec.tier=ticket[7]
		receipt.merge({"from_tier":ticket[6],"tier":ticket[7],"balance_before":ticket[3],"balance_after":int(ticket[3])-PRICE,"revision":_revision,"run":ticket[0]})
	state.battle.food-=PRICE
	trained[id]=rec
	training_receipts.append(receipt)
	_revision+=1
	route_event(id,"train",id,pad_position(g.pad),PRICE)
	return true

func place(actor:String,pad:int,moving_id:int=-1)->bool:
	if not active():return super.place(actor,pad,moving_id)
	var ids:Dictionary={}
	for g in state.battle.guardians:ids[g.id]=true
	if not super.place(actor,pad,moving_id):return false
	_revision+=1
	if with_inheritance and chosen_routes.has(actor):
		var vacancies=trained.keys()
		vacancies.sort()
		for old in vacancies:
			var ticket=trained[old]
			if ticket.actor!=actor or ticket.inherited or not unit(old).is_empty():continue
			for g in state.battle.guardians:
				if g.actor==actor and g.hp>0 and not ids.has(g.id):
					trained.erase(old)
					ticket.inherited=true
					trained[g.id]=ticket
					return true
	return true

func recall(id:int)->bool:
	if not super.recall(id):return false
	if active():
		_instance_state.erase(id)
		if not with_inheritance:trained.erase(id)
		_revision+=1
	return true

func swap_guardian(id:int,to_pad:int)->bool:
	if not super.swap_guardian(id,to_pad):return false
	if active():_revision+=1
	return true

func _present_actor(actor:String)->bool:
	return state.battle.guardians.any(func(g):return g.actor==actor and g.hp>0)

# A conservative next-preparation projection: no selling, harvesting assumptions,
# locked pads, replacing a fallen unit or extra slot promised. No live state changes.
func recruitable_route_pad(id:String)->int:
	if not active() or not _catalog.has(id):return -1
	var actor:String=_catalog[id].actor
	var b=state.battle
	if _present_actor(actor) or not can_recruit(actor) or actor not in state.profile.unlocked:return -1
	if b.guardians.size()>=team_cap() or definition(actor).is_empty() or b.food<definition(actor).cost:return -1
	for i in map_data().pads.size():
		if GrainPads.blocked(b,i) or b.guardians.any(func(g):return g.pad==i):continue
		var prospect={"actor":actor,"id":-2,"pad":i,"hp":stats(actor).hp}
		if Catalogue.feasible(self,id,prospect):return i
	return -1

func available_routes()->Array:
	if not active() or chosen_routes.size()>=capacity() or rework_level in ["G001","G002"]:return []
	var out:Array=[]
	for id in _catalog:
		var actor:String=_catalog[id].actor
		if chosen_routes.has(actor) or not can_recruit(actor):continue
		if _present_actor(actor):
			if Catalogue.feasible(self,id):out.append(id)
		elif recruitable_route_pad(id)>=0:out.append(id)
	return out

func current_route_options()->Array:
	return _offered_routes.duplicate() if _live_projection() else []

func _live_projection()->bool:
	var b=state.battle
	return active() and b.phase=="reward" and not b.reward_queue.is_empty() and _offer_source!="" and b.reward_queue[0].source==_offer_source

func _mix(items:Array,rng:RandomNumberGenerator)->void:
	for i in range(items.size()-1,0,-1):
		var j=rng.randi_range(0,i)
		var t=items[i];items[i]=items[j];items[j]=t

func _draft(ids:Array,wave:int)->Array:
	# Deterministic per attempt/wave; reopening and same-wave retries cannot reroll.
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([_draft_seed,rework_level,wave,"garden-partners-v1"])
	var grouped:Dictionary={}
	for id in ids:
		var actor:String=_catalog[id].actor
		if not grouped.has(actor):grouped[actor]=[]
		grouped[actor].append(id)
	var on_board:Array=[]
	var future:Array=[]
	for actor in grouped:
		if _present_actor(actor):on_board.append(actor)
		else:future.append(actor)
	_mix(on_board,rng)
	_mix(future,rng)
	var chosen:Array=[]
	if not on_board.is_empty():chosen.append(on_board.pop_back())
	# Only one actual recruit ever enters the draw, even with no viable current type.
	if not future.is_empty():on_board.append(future.pop_back())
	_mix(on_board,rng)
	while chosen.size()<3 and not on_board.is_empty():chosen.append(on_board.pop_back())
	var out:Array=[]
	for actor in chosen:
		var dirs:Array=grouped[actor]
		out.append(dirs[rng.randi_range(0,dirs.size()-1)])
	_mix(out,rng)
	return out

func _evolution_wave(wave:int,total:int)->bool:
	if m8_cards and _m8_ordinary_intermission():
		if wave<1 or wave>=total or chosen_routes.size()>=capacity():return false
		var times:Array=M8Draft.schedule(total,capacity())
		var used:int=int(_claimed_sources.get("m8:offered_slots",0))
		# Only a presented legal evolution choice consumes an opportunity; once
		# per boundary even if two previously empty windows have accumulated.
		return used<times.size() and wave>=int(times[used])
	var slots=mini(capacity(),total-1)
	if slots<=0:return false
	if wave==1:return true
	if slots==1:return false
	# Spread the remaining chances over playable boundaries; never after the final wave.
	for k in range(1,slots):
		if wave==1+roundi(float(k*(total-2))/float(slots-1)):return true
	return false

func _m8_ordinary_intermission()->bool:
	# The trial-session override owns the independent CHOICE schedules.
	return m9_active() or rework_level not in ["G001","G002","G003","G017","G021","G134","G200","G201","G278","G300"]

func offer_info(id:String)->Dictionary:
	if not active():return {}
	if id==PANTRY:
		return {"id":PANTRY,"name":"留粮过冬","mark":"粮","actor":"","base":"现在拿 2 粮，下次收菜再多拿 1 粮。","up":""}
	return route_info(id)

func _valid_ordinary(id:String)->bool:
	var b=state.battle
	if id in b.upgrades or id in ["field_rations","food_bonus"] or not Balance.upgrade_allowed(self,id):return false
	var s=lookup(data.upgrades,id)
	if s.is_empty():return false
	if s.target in s5.companions and not b.guardians.any(func(g):return g.hp>0 and g.actor==s.target):return false
	if id=="double_block" and stats("bigmouth").block>=3:return false
	if id=="repair" and (int(b.goal.hp.min())>=6 if b.goal.kind=="dual" else b.hp>=10):return false
	if id=="tidal_push" and chosen_routes.get("deepseek")=="deepseek_pool":return false
	if id=="paper_shield":
		if m8_enabled and m8_fire_bonus_px()>=16:return false
		if not m8_enabled and chosen_routes.get("claude")=="claude_trap":return false
	if id in ["harvest_bonus","harvest_guard"] and not _future_harvest():return false
	if id=="last_basket" and b.goal.kind!="dual":return false
	var rarity=lookup(s5.rarities,s5.rarity_by_upgrade.get(id,"common"))
	var gate=rarity.get("unlock_after")
	return gate==null or gate in state.profile.cleared

func _future_harvest()->bool:
	var b=state.battle
	var left_waves:int=level().waves.size()-int(b.wave)-1
	for i in b.plots.size():
		if mature(i):return true
		if b.plots[i]>=0 and crop(b.plot_crops[i]).main_waves-int(b.plots[i])<=left_waves:return true
		if b.plots[i]<0 and left_waves>=crop("daikon").main_waves:return true
	return false

func _present()->void:
	if not active():return
	var b=state.battle
	var total:int=level().waves.size()
	if b.phase not in ["reward","prep"] or b.wave<1 or b.wave>=total or b.level in ["G001","G002"]:return
	if _claimed_sources.has(_wave_receipt()):return
	if _live_projection():return # the player's three cards are final; no cycling/rerolls
	_offered_routes=[]
	var stock=b.id+"_ordinary_"+str(b.wave)
	var form=b.id+"_form"
	var extra=b.id+"_rework_"+str(b.wave)
	for item in b.reward_queue:
		# Do not insert an evolution/stock screen on top of an earned side objective.
		if item.source not in [stock,form,extra]:return
	if _evolution_wave(b.wave,total):_offered_routes=_draft(available_routes(),b.wave)
	if b.reward_queue.is_empty():
		# Offer one lightweight supply stop in the first free intermission, never
		# append a second screen after finishing or skipping the current event.
		if _offered_routes.is_empty() and not (b.wave==2 or _evolution_wave(b.wave,total)):return
		if _claimed_sources.has(extra):return
		b.reward_queue.append({"source":extra,"kind":"ordinary","candidates":[],"rarities":[]})
	var entry:Dictionary=b.reward_queue[0]
	var source:String=entry.source
	if _claimed_sources.has(source):return
	_offer_source=source
	var options:Array=_offered_routes.duplicate()
	# The old form modal is replaced, not queued beneath the new draft. When no
	# eligible partner exists, provide real economy/tactics or a skip instead.
	entry.kind="ordinary"
	if options.is_empty():
		for c in entry.candidates:
			if _valid_ordinary(c) and c not in options:options.append(c)
			if options.size()==2:break
		for def in data.upgrades:
			if options.size()>=2:break
			if def.id not in options and _valid_ordinary(def.id):options.append(def.id)
		options.append(PANTRY if _future_harvest() else "field_rations")
	entry.candidates=options
	entry.rarities=options.map(func(id):return s5.rarity_by_upgrade.get(id,"common"))
	next_reward()

func _wave_receipt()->String:
	return "intermission:%s:%d"%[rework_run,state.battle.wave]

func choose_balance_upgrade(id:String,source:String)->bool:
	if not _live_projection():return super.choose_balance_upgrade(id,source)
	var b=state.battle
	if source!=_offer_source or _claimed_sources.has(source) or id not in b.candidates:return false
	var custom=id==PANTRY or id in _offered_routes
	if custom:
		if id!=PANTRY:
			if id not in available_routes():return false
			if m8_cards and _m8_ordinary_intermission():_claimed_sources["m8:offered_slots"]=int(_claimed_sources.get("m8:offered_slots",0))+1
			chosen_routes[_catalog[id].actor]=id
			for g in b.guardians:
				if g.actor==_catalog[id].actor and g.hp>0:route_event(g.id,"learn_route",g.id,pad_position(g.pad))
		else:
			b.food+=2
			_harvest_credits+=1
		var record=offer_info(id).duplicate()
		record.merge({"id":id,"source":source,"wave":int(b.wave),"kind":"rework"},true)
		selected_cards.append(record)
		_claimed_sources[source]=true
		b.reward_queue.pop_front()
		_offer_source=""
		continue_after_balance_reward()
	else:
		if not super.choose_balance_upgrade(id,source):return false
		_claimed_sources[source]=true
		_offer_source=""
	_revision+=1
	_claimed_sources[_wave_receipt()]=true
	# Any remaining objective reward belongs to the native queue, not a new offer.
	_offered_routes=[]
	return true

func decline_balance_reward(source:String)->bool:
	if not _live_projection():return super.decline_balance_reward(source)
	if source!=_offer_source or _claimed_sources.has(source):return false
	var consumed_draft:bool=m8_cards and _m8_ordinary_intermission() and not _offered_routes.is_empty()
	if not super.decline_balance_reward(source):return false
	if consumed_draft:_claimed_sources["m8:offered_slots"]=int(_claimed_sources.get("m8:offered_slots",0))+1
	_claimed_sources[source]=true
	_claimed_sources[_wave_receipt()]=true
	_offer_source=""
	_offered_routes=[]
	_revision+=1
	return true

func farm(index:int,clear:bool=false,crop_id:String="daikon")->String:
	if not active() or _harvest_credits==0:return super.farm(index,clear,crop_id)
	var b=state.battle
	var n:int=b.harvest_count
	var result=super.farm(index,clear,crop_id)
	if b.harvest_count>n:
		b.food+=_harvest_credits
		result+=" · 额外 +%d 粮"%_harvest_credits
		_harvest_credits=0
	return result

func _capture_boundary()->void:
	_boundary={"routes":chosen_routes.duplicate(),"paid":trained.duplicate(true),
		"receipts":training_receipts.duplicate(true),"cards":selected_cards.duplicate(true),"totals":route_totals.duplicate(true),"events":route_events.duplicate(true),
		"sources":_claimed_sources.duplicate(),"credits":_harvest_credits,
		"treasure":left.duplicate(),"marks":history.size()}

func finish_wave()->void:
	var b=state.battle
	var old_wave=int(b.wave)
	super.finish_wave()
	if active() and old_wave!=int(b.wave) and b.phase in ["reward","prep"]:
		_instance_state.clear()
		_capture_boundary()
		_present()

func start_wave()->bool:
	if not super.start_wave():return false
	if active():
		_instance_state.clear()
		_offered_routes=[]
		_offer_source=""
		_revision+=1
	return true

func retry_wave()->bool:
	var enabled=active()
	if not super.retry_wave():return false
	if enabled and active() and not _boundary.is_empty():
		chosen_routes=_boundary.routes.duplicate()
		trained=_boundary.paid.duplicate(true)
		training_receipts=_boundary.receipts.duplicate(true)
		selected_cards=_boundary.cards.duplicate(true)
		route_totals=_boundary.totals.duplicate(true)
		route_events=_boundary.events.duplicate(true)
		_claimed_sources=_boundary.sources.duplicate()
		_harvest_credits=_boundary.credits
		if with_hunt:
			left=_boundary.treasure.duplicate()
			history.resize(mini(_boundary.marks,history.size()))
			order=""
			last_blast.clear()
		_instance_state.clear()
		_revision+=1
		_offer_source=""
		_offered_routes=[]
		_present()
	return true

func restart_campaign()->bool:
	var enabled=active()
	var ledger=claimed
	var hunt=with_hunt
	var carry=with_inheritance
	if not super.restart_campaign():return false
	if enabled and not active():configure_rework(true,ledger,hunt,carry)
	return true

func settle()->bool:
	var ok=super.settle()
	if ok and active() and hunt_active():settle_trial()
	return ok
