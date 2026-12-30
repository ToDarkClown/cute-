extends "res://scripts/garden_guard/m13/generated/core/m67_guide.gd"
## Generated M13 runtime projection; source of truth: tests/m9_guide.gd
## Read-only coach: never changes the wallet, selected route, unit, pause, or wave.
## Hints are reconstructed from the live card/instance. Dismissal uses the existing
## isolated progress slot; dismissing a hint does not assert that its action happened.

func lesson(b:Dictionary)->bool:
	return b.get("level","")=="G003" and b.level not in app.model.state.profile.cleared

## The M10 first-deployment recommendation is a single source for the coach,
## its live anchor, and the native-input driver. No change to placement legality.
func m10_first_bigmouth(b:Dictionary)->bool:
	return app.model.has_method("m10_active") and app.model.m10_active() and lesson(b) and b.phase=="prep" and b.wave==0 and not b.started and not b.guardians.any(func(u):return u.actor=="bigmouth" and u.hp>0)

func m10_opening_pad()->int:
	var m=app.model
	var b:Dictionary=m.state.battle
	if not m10_first_bigmouth(b):return -1
	var lay:Dictionary=m.m1_layout()
	var preferred:int=int(lay.cell_to_pad.get(53,-1))
	if preferred>=0 and m.placement_error("bigmouth",preferred).is_empty():return preferred
	# If a legal player action occupies it, do not require that square.
	# Prefer coverage of both routes, then closeness to their actual junction.
	var incoming:Array=Rules.lanes(m)
	var junction:=Vector2(0,0)
	if lay.cell_to_pad.has(53):junction=m.pad_position(int(lay.cell_to_pad[53]))
	else:
		var p:Array=m.map_data().paths[0]
		junction=p[maxi(0,p.size()-6)]
	var best:=-1
	var hits:=-1
	var distance:=INF
	for pad in m.map_data().pads.size():
		if not m.placement_error("bigmouth",pad).is_empty():continue
		var radius:float=m.guardian_stats({"actor":"bigmouth","pad":pad}).radius
		var center:Vector2=m.pad_position(pad)
		var count:=0
		for lane:int in incoming:
			if is_finite(Rules.contact(m.map_data().paths[lane],center,radius)):count+=1
		var extent:=center.distance_squared_to(junction)
		if count>hits or (count==hits and extent<distance):
			hits=count
			distance=extent
			best=pad
	return best

## Formal M16R: two paid units, two different interceptions. A recommendation is
## not a placement constraint. Never write food, guardians, or tutorial completion.
func m16_open(b:Dictionary)->bool:
	return Engine.get_meta("garden_guard_player",false)==true and b.get("level","") in ["G002","G003"] and b.level not in app.model.state.profile.cleared and b.phase=="prep" and b.wave==0 and not b.started

func m16_live(b:Dictionary)->Array:
	return b.guardians.filter(func(g):return g.actor=="bigmouth" and g.hp>0)

func m16_opening_pad(b:Dictionary)->int:
	if not m16_open(b):return -1
	var m=app.model
	var live:=m16_live(b)
	if live.size()>=2:return -1
	var board:Dictionary=m.map_data()
	var lay:Dictionary=m.m1_layout()
	var lanes:Array=board.paths
	if lanes.size()!=2:return -1
	var common:=0
	while common<mini(lanes[0].size(),lanes[1].size()):
		if Vector2(lanes[0][-common-1][0],lanes[0][-common-1][1])!=Vector2(lanes[1][-common-1][0],lanes[1][-common-1][1]):break
		common+=1
	if common<2:return -1
	var tail:Array=lanes[0].slice(lanes[0].size()-common)
	var merge:=Vector2(tail[0][0],tail[0][1])
	# Waypoint arrays may compress a five-cell straight into one segment.
	var tip:=merge
	var remaining:=112.0
	for j in range(1,tail.size()):
		var next:=Vector2(tail[j][0],tail[j][1])
		var step:=tip.distance_to(next)
		if step>=remaining:
			tip=tip.move_toward(next,remaining)
			break
		tip=next
		remaining-=step
	var preferred:int=(54 if b.level=="G002" else 53) if live.is_empty() else (72 if b.level=="G002" else 71)
	var best:=-1
	var score:=-INF
	for pad in board.pads.size():
		if not m.placement_error("bigmouth",pad).is_empty():continue
		var pos:Vector2=m.pad_position(pad)
		var radius:float=m.guardian_stats({"actor":"bigmouth","pad":pad}).radius
		var on_both:bool=is_finite(Rules.contact(lanes[0],pos,radius)) and is_finite(Rules.contact(lanes[1],pos,radius))
		var on_tail:bool=is_finite(Rules.contact(tail,pos,radius))
		if (live.is_empty() and not on_both) or (not live.is_empty() and not on_tail):continue
		var points:float=-pos.distance_to(merge if live.is_empty() else tip)
		if not live.is_empty():
			var apart:float=pos.distance_to(m.pad_position(live[0].pad))
			points-=maxf(0.,100.-apart)*3.
		if pad==int(lay.cell_to_pad.get(preferred,-1)):points+=90.
		if points>score:
			best=pad
			score=points
	return best

func m16_deploy_hint(b:Dictionary,selected:String,prior:Dictionary)->Dictionary:
	if not m16_open(b):return {}
	var live:=m16_live(b)
	if live.size()>=2:
		if selected.is_empty() and not finished("m16."+b.level+".ready") and prior.get("id","") not in ["talent.entry","skill.menu","plant","harvest","fallen"]:
			return Rules.hint("m16."+b.level+".ready","start","两只柯基就位！开始守护，看看它们怎么接力。")
		return {}
	if selected!="" and selected!="bigmouth":return {}
	# Let the first-time skill, talent and planting lessons happen. Harvest
	# normally if either real hire is not yet affordable.
	if selected.is_empty() and prior.get("id","") in ["talent.entry","skill.menu","plant","harvest","fallen"]:return {}
	if not app.model.can_recruit("bigmouth"):return {}
	var pad:=m16_opening_pad(b)
	if pad<0:return {}
	var first:=live.is_empty()
	var key:="m16.%s.%s.%s"%[b.level,"front" if first else "back","pick" if selected.is_empty() else "place"]
	if first and b.level=="G003" and selected=="bigmouth":key="m10.opening"
	if finished(key):return {}
	if selected.is_empty():
		return Rules.hint(key,"bigmouth","先招一只菜叶柯基，守住两路交汇处。" if first else "再招一只菜叶柯基，让漏过去的来客再遇一道防线。")
	return Rules.hint(key,"pad","两条路在这里汇合。把第一只柯基放在路旁。" if first else "把第二只放在汇合后的路旁，接住漏网的来客。",pad,"这里是推荐位置，其他合法位置也能放。")

func action_stamp(b:Dictionary)->Array:
	var stamp:=super.action_stamp(b)
	if lesson(b):
		var tip=app.main_view.guard_tip
		stamp.append(tip.get_meta("m2_guard_id",-1) if is_instance_valid(tip) else -1)
		stamp.append(app.model.chosen_routes.size())
	return stamp

func finished(key:String)->bool:
	if key in ["evolve0","evolve1","route.info","route.recruit"] and app!=null and lesson(app.model.state.battle):
		return true # These M67 hints have M9 equivalents. Do not mask facilities/other lessons.
	return super.finished(key)

func in_modal(b:Dictionary)->Dictionary:
	var h:=super.in_modal(b)
	if lesson(b) and b.phase=="reward":
		var row:Control=app.modal.find_child("RewardCardRow",true,false)
		if row!=null and not finished("m9.pick"):
			h=Rules.hint("m9.pick","element","守卫还能成长！免费选方向，每只4粮进化。",-1,"每只单独花4粮进化；也可以不选。")
			h.element=row
		elif h.get("id","")=="route.pick":return {}
	return h

# While the actual property card is open, inherit M67's quiet surface: the
# green 4-grain button IS the action. An external acknowledge bubble would
# intercept a board click and could accidentally close the card.
func select_hint(b:Dictionary)->Dictionary:
	var normal:=super.select_hint(b)
	if app.model.has_method("m11_active") and app.model.m11_active() and not normal.is_empty():
		normal=load("res://scripts/garden_guard/m13/generated/core/m11_copy.gd").lesson(normal)
	if not normal.is_empty():return normal
	# On G003 the seed-success toast may still be visible when the player
	# selects the first guard. That benign bottom notice and the board coach
	# have separate space; do not require waiting for the toast timeout.
	# Important/save/failure notices, dragging and modal/pause ownership
	# keep every original exclusion.
	if not (m16_open(b) and m16_live(b).size()<2 or m10_first_bigmouth(b) and not finished("m10.opening")) or not encounter_allowed(b) or not app.guide_enabled("main"):return normal
	var v=app.main_view
	if app.modal_open or app.small_mode() or app.minimized_to_tray or app.arcade_hub_open or app.card_stage or not v.is_visible_in_tree():return normal
	if not app.aim_tool.is_empty() or v.dragging or get_viewport().gui_is_dragging() or v.selected_guard_id>=0 or v.selected!="bigmouth":return normal
	if v.board.has_node("BattleFailureFloat") or v.show_order_intro() or is_instance_valid(app.battle_result_effect) or is_instance_valid(v.guard_tip):return normal
	if app.notice_priority!=0 or app.toast_time<=0 or app.toast.has_meta("battle_failure"):return normal
	return preparation(b,v.selected)

func preparation(b:Dictionary,selected:String)->Dictionary:
	var h:=super.preparation(b,selected)
	var deploy:=m16_deploy_hint(b,selected,h)
	if not deploy.is_empty():return deploy
	if selected=="bigmouth" and m10_first_bigmouth(b) and not finished("m10.opening"):
		var pad:=m10_opening_pad()
		if pad>=0:return Rules.hint("m10.opening","pad","把大嘴放在汇合处旁，守住两条来路。位置仍可自由选。",pad)
	if not lesson(b) or not selected.is_empty() or b.wave<1:return h
	if h.get("id","")=="fallen":return h
	# Cashing a mature bed empties it. Keep growth continuous, regardless of
	# route selection; a player can dismiss and freely spend instead.
	if b.wave<app.model.level().waves.size()-1 and not finished("m9.replant"):
		for i in b.plots.size():
			if b.plots[i]<0 and b.harvest_count>0:
				return Rules.hint("m9.replant","plot","收完记得再播种！留4粮，伙伴还能继续成长。",i)
	# Do not reissue M67's equivalent hint after a player dismissed the M9 step.
	if h.get("id","") in ["evolve0","evolve1","route.recruit","route.info"]:h={}
	if app.model.chosen_routes.is_empty():return h
	var owner:String=str(app.model.chosen_routes.keys()[0])
	var g:Dictionary={}
	for candidate:Dictionary in b.guardians:
		if candidate.actor!=owner or candidate.hp<=0 or app.model.route_for(candidate.id).is_empty():continue
		if g.is_empty() or app.model.tier(candidate.id)>app.model.tier(g.id):g=candidate
	var price:int=app.model.PRICE
	if g.is_empty():
		if not finished("m9.recruit") and Rules.deployable(app.model,owner):return Rules.hint("m9.recruit",owner,"方向没有丢。招一只同类，就能单独进化。")
		return grain_hint(b,h)
	var tier:int=app.model.tier(g.id)
	if tier==2:
		if not finished("m9.free"):return Rules.hint("m9.free","guard","已经成型！接下来扩军、补防，自己选。",g.pad)
		return h
	if tier==1:
		if b.wave>=2 and not finished("m9.fought"):
			var report:Dictionary=app.model.combat.m67_contribution_report()
			for row:Dictionary in report.get("by_wave",{}).get(str(b.wave),{}).values():
				if int(row.get("observed_tier",0))<1 or int(row.get("required_tier",0))<1 or row.get("proof","")!="realized" or float(row.get("quantity",0))<=0:continue
				var text_by_unit:Dictionary={"pixels":"上一波的进化反撞真的把怪推后了！","guard_hp":"上一波的进化治疗真的帮到了伙伴！","enemy_hp":"上一波的进化招式打出了实际伤害！","interrupts":"上一波的进化招式打断了来客投掷！"}
				var line:String=str(text_by_unit.get(row.get("unit",""),""))
				if not line.is_empty():return Rules.hint("m9.fought","guard",line,g.pad)
		if b.wave<2 and not finished("m9.watch"):return Rules.hint("m9.watch","guard","第一进完成。开战看看它怎么用新本领。",g.pad)
		if b.wave<2:return h
		if not finished("m9.pay2") and b.food>=price:return Rules.hint("m9.pay2","guard","不用再选方向，右键点超级进化，再花4粮。" if app.model.has_method("m10_active") and app.model.m10_active() else "不用再选方向，右键它，可再花4粮二进。",g.pad)
	elif b.food>=price and not finished("m9.pay1"):
		return Rules.hint("m9.pay1","guard","它已有方向。右键脚下，点进化，花4粮。" if app.model.has_method("m10_active") and app.model.m10_active() else "它已有方向。右键脚下，再点4粮进化。",g.pad)
	if b.food<price:return grain_hint(b,h)
	return h

func grain_hint(b:Dictionary,fallback:Dictionary)->Dictionary:
	for i in b.plots.size():
		if app.model.mature(i) and not finished("m9.harvest"):
			return Rules.hint("m9.harvest","plot","这块菜成熟了！收粮，给进化留4粮。",i)
	if not finished("m9.save"):
		for i in b.plots.size():
			if b.plots[i]<0:return Rules.hint("m9.save","plot","粮不够也能继续。右键空田选种，下波再收。",i)
		return Rules.hint("m9.save","start","粮不够也能继续。等菜成熟，再留4粮。")
	return fallback

func in_battle(b:Dictionary)->Dictionary:
	var h:=super.in_battle(b)
	if not h.is_empty() or not lesson(b) or b.wave<1 or app.paused or not app.aim_tool.is_empty() or finished("m9.fought"):return h
	# Only announce a resolved result, never a paid tier, activation cue, available
	# charge, emitted particle, applied status, or an unspent shield. Bounded trail.
	var events:Array=app.model.route_events
	for i in range(events.size()-1,maxi(-1,events.size()-7),-1):
		var e:Dictionary=events[i]
		var row:Dictionary=e.get("m67_evidence",{})
		if int(e.get("wave",0))!=b.wave+1 or int(e.get("tier",0))<1 or row.get("proof","")!="realized" or row.get("value",0)<=0:continue
		var g:Dictionary=app.model.unit(int(e.get("id",-1)))
		if g.is_empty() or g.hp<=0:continue
		var copy:String={"guard_hp":"看！它刚刚为队友恢复了生命。","enemy_hp":"看！它的路线招式刚刚打中了来客。","interrupts":"看！它刚刚打断了来客的投掷。","pixels":"看！这次反撞真的把来客推后了。"}.get(str(row.get("unit","")),"")
		if row.get("unit")=="guard_hp" and not str(e.get("route","")).begins_with("healer_"):continue
		if not copy.is_empty():return Rules.hint("m9.fought","guard",copy,g.pad)
	return h
