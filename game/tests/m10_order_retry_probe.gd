extends RefCounted
## Positive/negative controlled actual final-order failure and retry.
## Deliberately wealthy final-wave fixture; no resulting victory, budget or
## defender safety is eligible as natural-play evidence.
const Witness=preload("res://tests/m10_retry_witness.gd")
const Draft=preload("res://tests/m45_roster_trial.gd")

class SpawnWatch extends RefCounted:
	var first:Dictionary={}
	var direct:Array=[]
	var count:=0
	func record(b:Dictionary,e:Dictionary,m)->void:
		count+=1
		var context:Dictionary=m.combat.m10_birth_context()
		var ordinal:int=context.get("ordinal",-1)
		if ordinal<0:return
		var hit:Dictionary={"actor":e.actor,"lane":int(e.lane),"tick":int(b.tick),"id":e.id,"wave":int(b.wave)+1,"ordinal":ordinal,"row":context.get("row",{}).duplicate(true)}
		direct.append(hit)
		if first.is_empty():first=hit
	func exact_queue(queue:Array,expected_wave:int)->bool:
		if direct.size()!=queue.size():return false
		var seen:Dictionary={}
		for hit:Dictionary in direct:
			var i:int=hit.ordinal
			if i<0 or i>=queue.size() or seen.has(i):return false
			var row:Dictionary=queue[i]
			if hit.row!=row or hit.actor!=row.enemy or hit.lane!=int(row.lane) or hit.wave!=expected_wave or int(hit.tick)<int(row.at_tick):return false
			seen[i]=true
		return seen.size()==queue.size()

static func choose_feet(m)->Array:
	m.map_data()
	var order:Array=[]
	for p:int in m.m1_layout().pad_to_cell.size():
		if not m.placement_error("longneck",p).is_empty():continue
		var pos:Vector2=m.pad_position(p);var nearest:=INF
		for lane:PackedVector2Array in m.logical_lanes:
			for k:int in range(1,lane.size()):
				nearest=minf(nearest,Geometry2D.get_closest_point_to_segment(pos,lane[k-1],lane[k]).distance_squared_to(pos))
		order.append({"pad":p,"nearest":nearest})
	order.sort_custom(func(a,z):return float(a.nearest)<float(z.nearest) if a.nearest!=z.nearest else int(a.pad)<int(z.pad))
	return order

static func run(t,c:Dictionary,eff:Dictionary)->Dictionary:
	var m=t.model_for("","N")
	if m==null:return {}
	var b:Dictionary=m.state.battle
	var total:int=m.level().waves.size()
	var result:Dictionary={"scope":"controlled final wave prep, real native wave/order failure/rollback/replay; not normal grain","id":c.id,"total":total}
	if c.goal.kind!="harvest" or b.goal.kind!="harvest" or not b.get("mechanics",{}).has("orders"):
		t.verify(false,"M10 order probe requires authored order goal");return result
	# Selected-wave fixture, not a claimed earlier-wave victory. Empty plots
	# logically omit every real requested crop. Costs remain native.
	b.wave=total-1;b.grown_waves=range(total-1);b.started=true
	b.plots.fill(-1);b.food=600
	var bought:Array=[]
	for row:Dictionary in choose_feet(m):
		var role:String="mushroom" if bought.size()%3!=1 else "longneck"
		if m.place(role,int(row.pad)):bought.append({"actor":role,"pad":int(row.pad),"paid":m.definition(role).cost})
		if bought.size()>=28:break
	result.controlled_recruits=bought
	t.verify(bought.size()>=12 and m.can_start() and not m.orders_complete(),"controlled legal defenders, actual native order omitted")
	# Real checkpoint capture uses the fully prepared actual field. All later
	# mandatory checks use its original payload/checksum and actual wave queue.
	m._capture_boundary();m._remember_wave_start()
	var original_coins:int=m.state.profile.coins
	var original_wallet_clears:Array=m.state.profile.cleared.duplicate(true)
	var start:bool=m.start_wave()
	t.verify(start and b.phase=="battle","controlled last wave actually started")
	if not start:return result
	var queue:Array=m.wave_queue().duplicate(true)
	t.verify(queue==eff.native.wave_spawns[total-1],"real final wave of the signed native queue")
	var watch:=SpawnWatch.new();m.combat.spawn_observer=watch.record.bind(m)
	var ticks:=0
	while b.phase=="battle" and ticks<8000:m.tick();ticks+=1
	m.combat.spawn_observer=Callable()
	# Native s5_model.finish_wave() calls complete_goal() synchronously after
	# advancing the final cursor. Empty/unfillable order plots therefore may
	# produce the genuine failed_harvest terminal DURING the last combat tick.
	# Only that exact native terminal (or the real pending goal state) is
	# admitted; correct battle progress, omitted order and all actual signed
	# direct births are independently required.
	var end_phase:String=b.phase
	var result_word:String=b.goal.get("result","")
	var deferred:bool=bool(b.get("goal_deferred",false))
	var actual_queue:bool=watch.exact_queue(queue,total)
	var impossible_order:bool=not m.orders_complete() and not m.orders_can_finish()
	var grace:bool=deferred and b.wave==total and b.grown_waves==range(total) and b.hp>0 and ticks>0 and ticks<8000 and actual_queue and impossible_order and ((end_phase=="goal" and result_word=="needs_harvest") or (end_phase=="defeat" and result_word=="failed_harvest"))
	result.completion={"native_phase_after_combat":end_phase,"goal_result":result_word,"goal_deferred":deferred,"cursor":int(b.wave),"grown_waves":b.grown_waves.duplicate(true),"warehouse":int(b.hp),"ticks":ticks,"actual_ordinal_queue_matches":actual_queue,"direct_births":watch.direct.duplicate(true),"total_spawn_observations":watch.count,"omitted_order":not m.orders_complete(),"no_legal_delivery_remaining":impossible_order}
	t.verify(grace,"actual final wave completed, exact direct queue, live warehouse and genuine deferred/failed order")
	if not grace:
		result.failure=result.completion.duplicate(true);return result
	if end_phase=="goal":m.complete_goal()
	t.verify(b.phase=="defeat" and b.goal.result=="failed_harvest" and m.state.profile.coins==original_coins and m.state.profile.cleared==original_wallet_clears,"actual omitted order terminal defeat, no success settlement")
	result.terminal={"phase":b.phase,"goal":b.goal.duplicate(true),"warehouse":b.hp,"cursor":b.wave,"ticks":ticks,"first_enemy":watch.first,"observed_spawns":watch.count,"queue_count":queue.size()}
	if b.phase!="defeat":return result
	result.rejected=Witness.negative_cases(m)
	t.verify(result.rejected.pass,"actual checkpoint rejects bad checksum and impossible terminal cursor")
	result.retry=Witness.capture(m,{"wave":total,"ticks":ticks,"phase":"defeat"})
	t.verify(result.retry.pass and result.retry.final_harvest_grace and result.retry.actual_wave==total,"native last-wave retry restored exact boundary, not fictitious extra wave")
	b=m.state.battle
	if not result.retry.pass:return result
	var repeated:bool=m.can_retry_wave() or m.retry_wave()
	t.verify(not repeated,"retry immediately again while in restored preparation is refused")
	if b.phase=="reward":Draft._choose_cards_v4(t,m,[],["longneck","mushroom"],true)
	t.verify(b.phase=="prep" and int(b.wave)+1==total and m.start_wave(),"restored real last wave can start again")
	if b.phase!="battle":return result
	var real_again:Array=m.wave_queue().duplicate(true)
	var replay:=SpawnWatch.new();m.combat.spawn_observer=replay.record.bind(m)
	var advance:=0
	while b.phase=="battle" and replay.first.is_empty() and advance<1200:m.tick();advance+=1
	m.combat.spawn_observer=Callable()
	var matches:bool=not replay.first.is_empty() and replay.first.ordinal==0 and replay.first.row==real_again[0] and replay.first.actor==real_again[0].enemy and replay.first.lane==real_again[0].lane and replay.first.wave==total
	var wallet_safe:bool=m.state.profile.coins==original_coins and m.state.profile.cleared==original_wallet_clears
	t.verify(real_again==queue and matches and wallet_safe,"actual same final queue and first real enemy replay; no duplicate progression credit")
	result.replay={"queue_equal":real_again==queue,"first_enemy":replay.first,"ticks":advance,"wallet_unchanged":wallet_safe,"cleared_unchanged":m.state.profile.cleared==original_wallet_clears}
	result.pass=result.retry.pass and result.rejected.pass and matches and wallet_safe and real_again==queue
	return result
