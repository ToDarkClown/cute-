extends RefCounted
## Source-only observer; all purchases and actual placements go through window inputs.
static func active(t)->bool:
	return Engine.get_meta("garden_guard_player",false)==true and t.app.field_guide.has_method("m16_open")
static func book(t)->Dictionary:
	return t.opening.get_or_add("m16r_corgi_course",{})
class Births extends RefCounted:
	var waves:Dictionary={}
	var direct:Dictionary={}
	var defects:Array=[]
	func _init(out:Dictionary)->void:
		waves=out
	func birth(m,e:Dictionary,s:Dictionary)->void:
		# Called at the end of production M67's actual successful spawn(), not
		# by a queue cursor poll, not by app.combat_step's transient coach hook.
		var b:Dictionary=m.state.battle
		var w:Dictionary=waves.get_or_add(str(b.wave+1),{"seen":{},"blocks":{},"cursor":0})
		if s.has("distance") or s.has("ambush_progress") or s.get("cart_hunter",false) or s.get("boss",false):
			defects.append("unexpected special birth "+str(e.id));return
		var ordinal:int=int(s.get("m10_entry_ordinal",b.spawn_cursor))
		var queue:Array=m.wave_queue()
		if ordinal<0 or ordinal>=queue.size():
			defects.append("invalid direct ordinal "+str(ordinal));return
		var expected:Dictionary=queue[ordinal]
		var source_ok:bool=s.get("enemy","")==expected.enemy and s.get("lane",-1)==expected.lane and e.actor==expected.enemy and e.lane==expected.lane and b.tick>=expected.at_tick
		var keys:Dictionary=direct.get_or_add(str(b.wave+1),{})
		if keys.has(ordinal) or not source_ok:defects.append("duplicate or wrong direct row "+str([b.wave,ordinal]))
		keys[ordinal]=true
		w.seen[str(e.id)]={"actor":e.actor,"lane":e.lane,"tick":b.tick,"queue_ordinal":ordinal,"source_ok":source_ok}
		w.cursor=maxi(w.cursor,int(b.spawn_cursor))
	# No simulation modification or expensive rendering/spacing diagnostics.
	func action_departures(_m)->void:pass
	func observe(_m,_before:Dictionary)->void:pass
	func receipt()->Dictionary:return {"raw_successful_births":direct,"defects":defects}

static func listen(t,m)->void:
	if not active(t) or m.state.battle.level not in ["G002","G003"]:return
	var w:Dictionary=book(t).get_or_add(m.state.battle.level,{}).get_or_add("combat",{})
	# Production projection retains this dormant diagnostic interface, but
	# intentionally does not auto-load development metrics or parse test flags.
	m.combat._m10_metrics=Births.new(w)
	m.combat._m10_probe_requested=true

static func sample(t,b:Dictionary)->void:
	if not active(t) or b.level not in ["G002","G003"] or b.phase!="battle":return
	var waves:Dictionary=book(t).get_or_add(b.level,{}).get_or_add("combat",{})
	var w:Dictionary=waves.get_or_add(str(b.wave+1),{"seen":{},"blocks":{},"cursor":0})
	w.cursor=maxi(w.cursor,b.spawn_cursor)
	for e:Dictionary in b.enemies:
		if int(e.get("target",-1))>=0:
			var g:Dictionary=t.app.model.unit(e.target)
			if not g.is_empty() and g.actor=="bigmouth":
				w.blocks.get_or_add(str(g.id),{})[str(e.id)]=e.lane
static func recruit(t,v,m)->void:
	var g=t.app.field_guide
	var b:Dictionary=m.state.battle
	var stage:=str(b.level)
	var live:Array=g.m16_live(b)
	var index:=live.size()
	var rows:Array=book(t).get_or_add(stage,{}).get_or_add("purchases",[])
	var preferred:int=g.m16_opening_pad(b)
	if not t.require_(preferred>=0 and index<2,"real legal blocking pad available "+stage):return
	var card:Button
	for opt in v.guard_buttons:
		if opt.actor_id=="bigmouth":card=opt
	if not t.require_(card!=null and not card.disabled,"real paid corgi card available "+stage):return
	await t.click_control(card)
	var h:Dictionary=g.preparation(b,"bigmouth")
	var key:=str(h.get("id",""))
	if not t.require_(key==("m10.opening" if stage=="G003" and index==0 else "m16.%s.%s.place"%[stage,"front" if index==0 else "back"]) and h.index==preferred,"recommendation and player input foot coincide "+stage+str(index)):return
	var until:=Time.get_ticks_msec()+6000
	while Time.get_ticks_msec()<until and (g.current!=key or not g.visible or not g.anchor.has_area()):await t.frames(3)
	if not t.require_(g.current==key and g.visible and g.anchor==g.target_rect(h),"actual recommended foot highlighted "+key):return
	await t.shot("corgi-"+key)
	await t.acknowledge()
	var before:int=b.food
	var old:Array=live.map(func(x):return x.id)
	await t.click_point(v.board.get_global_transform_with_canvas()*m.pad_position(preferred))
	var now:Array=g.m16_live(b)
	var made:Array=now.filter(func(x):return not old.has(x.id) and x.pad==preferred)
	if not t.require_(now.size()==index+1 and made.size()==1 and before-b.food==2,"actual card/board debits 2 for a new corgi "+stage):return
	# Release and click the already occupied foot a second time. This is the
	# regular board event, not another model transaction or a forced double.
	var paid:int=b.food
	await t.click_point(v.board.get_global_transform_with_canvas()*m.pad_position(preferred))
	t.verify(b.food==paid and g.m16_live(b).size()==index+1,"duplicate occupied-foot input did not hire/charge again "+stage)
	var alternatives:=0
	for pad in m.map_data().pads.size():
		if pad!=preferred and m.placement_error("bigmouth",pad).is_empty():alternatives+=1
	book(t)[stage].get_or_add("free_alternative_cells",[]).append(alternatives)
	if b.food>=2:t.verify(alternatives>0,"recommendations do not replace valid free placement "+stage)
	var cell:int=m.m1_cell_at(m.pad_position(preferred))
	rows.append({"uid":made[0].id,"cell":cell,"food_before":before,"food_after":b.food,"pad":preferred,"live_hint":key})
	if stage=="G003" and index==0:
		t.verify(cell==53,"G003 kept validated merge foot 53")
		t.opening.first_bigmouth={"cell":cell,"pad":preferred,"coach":key,"visible":true}
static func payments(t,m,stage:String)->void:
	if stage!="G003":return
	var q:Dictionary=t.opening.get("m9_teaching",{})
	var buys:Array=q.get("payments",[])
	if not t.require_(buys.size()==2,"one E1 and one E2 genuine payment"):return
	var first:Dictionary=buys[0]
	t.verify(first.uid==buys[1].uid and first.route==buys[1].route and first.food_before-first.food_after==4 and buys[1].food_before-buys[1].food_after==4,"same corgi paid 4+4, no new direction")
	var opens:Array=book(t).G003.purchases
	for row:Dictionary in opens:
		var u:Dictionary=m.unit(row.uid)
		t.verify(not u.is_empty() and m.route_for(row.uid)==first.route and m.tier(row.uid)==(2 if row.uid==first.uid else 0),"two actual corgis share direction, training is individual")
static func finish(t,stage:String)->void:
	var w:Dictionary=book(t).get(stage,{}).get("combat",{})
	var receipt:Dictionary=t.app.model.combat.m10_spacing_report()
	book(t)[stage]["native_birth_receipt"]=receipt
	t.verify(receipt.has("raw_successful_births") and receipt.get("defects",[]).is_empty(),"native successful birth rows match signed direct ordinals "+stage)
	var sizes:Array=[5,7] if stage=="G002" else [5,5,5,7]
	t.verify(w.size()==sizes.size(),"exact course wave count "+stage)
	var rows:Array=book(t)[stage].get("purchases",[])
	var b:Dictionary=t.app.model.state.battle
	book(t)[stage]["settlement"]={"phase":b.phase,"hp":b.hp,"food":b.food,"natural":true}
	if rows.size()==2:
		var front:Dictionary={}
		var rear:Dictionary={}
		for r:Dictionary in w.values():
			for lane in r.get("blocks",{}).get(str(rows[0].uid),{}).values():front[int(lane)]=true
			for lane in r.get("blocks",{}).get(str(rows[1].uid),{}).values():rear[int(lane)]=true
		t.verify(front.size()==2,"front corgi physically intercepted both real lanes "+stage)
		t.verify(rear.size()==2,"rear corgi physically intercepted both through-lanes "+stage)
		book(t)[stage]["blocking_lanes"]={"front":front.keys(),"rear":rear.keys()}
	for i in sizes.size():
		var r:Dictionary=w.get(str(i+1),{})
		t.verify(r.get("seen",{}).size()==sizes[i] and r.get("cursor",0)==sizes[i] and receipt.get("raw_successful_births",{}).get(str(i+1),{}).size()==sizes[i],"real observed unique direct arrivals "+stage+" W"+str(i+1))
