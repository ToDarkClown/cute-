extends RefCounted
## G134 only. Scripted input through the same viewport as the player. Staged
## inventory/wounds are stress fixtures, never presented as campaign balance.
const G=preload("res://tests/m1_g134_gallery.gd")
static func motion(t,pos:Vector2):
	var e=InputEventMouseMotion.new();e.position=pos;e.global_position=pos;t.root.push_input(e,true)
	await t.frames(4)
static func free_block(m)->Array:
	for n in [3,2]:
		for c in range(120):
			if c%15+n>15 or floori(c/15.0)+n>8:continue
			var group=[]
			for y in range(n):
				for x in range(n):
					var at_id:int=c+y*15+x
					if m.m1_cell_state(at_id)=="free":group.append(at_id)
			if group.size()==n*n:return group
	return []
static func snap(t,name_:String):
	await t.shot("m2-"+name_)
static func footlist(t,group:Array)->Array:
	var out=[]
	var m=t.app.model
	for c in group:
		var g=t.app.main_view.guard_at(G.p(c))
		out.append({"cell":c,"id":int(g.get("id",-1)),"pad":int(g.get("pad",-1)),"actor":str(g.get("actor","")),"native":str(G.at(t,G.p(c))),"tier":m.tier(int(g.get("id",-1)))})
	return out
static func samples(t,count:int)->Dictionary:
	await t.frames(12)
	var deltas=[];var started=Time.get_ticks_usec();var prev=started
	for i in count:
		await t.process_frame
		var now=Time.get_ticks_usec();deltas.append(float(now-prev)/1000.);prev=now
	deltas.sort()
	return {"n":count,"p50_ms":deltas[floori((count-1)*0.5)],"p95_ms":deltas[ceili((count-1)*.95)],"max_ms":deltas[-1],"mean_ms":float(prev-started)/(1000.*count),"gt25ms":deltas.filter(func(v):return v>25).size(),"fps_cap":Engine.max_fps}
static func card_title(v)->String:
	if not is_instance_valid(v.guard_tip):return ""
	var labels=v.guard_tip.find_children("*","Label",true,false)
	return str(labels[0].text) if not labels.is_empty() else ""
static func occlusion(v)->Dictionary:
	var s=v.m2_separation
	if s==null:return {}
	var candidates=[]
	for id in s.actors:
		var a=s.actors[id]
		candidates.append({"id":id,"dense":a.dense,"focus":a.focus,"body_goal":a.body_goal,"hat_goal":a.hat_goal,"body_alpha":a.body_alpha,"hat_alpha":a.hat_alpha,"geometry":str(v.m2_actor_geometry(id)),"body_face_windows":str(a.get("body_windows",[])),"hat_face_windows":str(a.get("hat_windows",[]))})
	return {"face_windows":s.windows.active_count,"focused":s.focus,"contact_count":s.actual_contacts,"tested_parts":s.last_part_test_count,"parts":candidates}
static func hud_state(v,ids:Array)->Dictionary:
	var h=v.m2_get_hud()
	var shapes=[]
	for id in ids:
		shapes.append({"id":id,"box":str(h.plates.get(id,Rect2())),"model_state":h.display.get(id,[])})
	return {"units":shapes,"reflows":h.placement_runs}
static func try_stale_moves(t,group:Array,spare:int,ids:Array)->Dictionary:
	var v=t.app.main_view;var m=t.app.model;var b=m.state.battle
	var own:int=group[0];var neighbor:int=group[1];var id:int=ids[0]
	var level_before:Dictionary=m.chosen_routes.duplicate(true)
	var before:Array=footlist(t,group);var food:int=b.food;var n:int=b.guardians.size()
	var paid:Dictionary=m.trained.duplicate(true)
	await G.tap(t,own)
	var tip=v.guard_tip
	t.verify(is_instance_valid(tip) and tip.get_meta("m2_guard_id",-1)==id and not v.m1_grid_visible(),"left foot opens correct paid inspection without movement mode")
	if is_instance_valid(tip):
		t.verify(tip.find_child("M1MoveGuard",true,false)==null and tip.find_children("*","Button",true,false).all(func(btn):return "换位" not in btn.text),"paid inspection has no Move action")
		await snap(t,"04b-paid-card-no-move")
	await G.tap(t,spare);await G.tap(t,spare)
	t.verify(not v.m1_grid_visible() and m.m1_cell_state(spare)=="free" and before==footlist(t,group),"clicking former free destination twice does not relocate")
	await G.tap(t,own,MOUSE_BUTTON_RIGHT);await G.tap(t,neighbor);await G.tap(t,neighbor)
	t.verify(before==footlist(t,group) and b.guardians.size()==n,"right then repeated adjacent left clicks do not exchange, remove or buy")
	await G.escape(t)
	var pad:int=m.m1_layout().cell_to_pad[spare];var other:int=m.m1_layout().cell_to_pad[neighbor]
	var moved_empty:bool=m.swap_guardian(id,pad)
	var exchanged:bool=m.swap_guardian(id,other)
	t.verify(not moved_empty,"a stale programmatic free-cell move cannot bypass the removed UI")
	t.verify(not exchanged,"a stale programmatic occupied-cell exchange cannot bypass the removed UI")
	t.verify(not m.place(m.unit(id).actor,pad,id),"legacy placement API cannot reuse an instance to relocate")
	v.selected=m.unit(id).actor;v.selected_guard_id=id;v.selected_pad=m.unit(id).pad
	v.drop_actor(v.selected,pad)
	t.verify(v.selected_guard_id<0 and v.selected.is_empty(),"stale viewport move state clears rather than triggering placement")
	t.verify(b.food==food and m.trained==paid and m.chosen_routes==level_before and before==footlist(t,group),"failed native/API moves preserve feet, food, routes and paid tiers")
	return {"source":own,"empty_candidate":spare,"occupied_candidate":neighbor,"expected_instance":id,"grain_before":food,"grain_after":b.food,"tiers_before":before,"tiers_after":footlist(t,group)}
static func run(t):
	var v=t.app.main_view;var m=t.app.model;var b=m.state.battle;var on:bool=m.m2_enabled
	var rows:Dictionary={"baseline":not on,"staging":"prep food=90, isolated hats, injected chosen route for mixed paid states; actors bought with native input, upgrades paid; not campaign balance","input":[]}
	t.root.size=Vector2i(1280,720);await t.frames(8)
	if on and m.m1_mode=="new-road":
		t.app.s4_menu.guide();await t.frames(4)
		var copy:Array=[]
		for label in t.app.content_body.find_children("*","Label",true,false):copy.append(label.text)
		var text:= "\\n".join(copy)
		t.verify("上阵和撤回" in text and "上阵后位置固定" in text and "换位和撤回" not in text,"G134 guide correctly teaches deployment and recall, not former movement")
		t.app.close_modal();await t.frames(4)
	var group=free_block(m)
	t.verify(group.size()==(4 if m.m1_mode=="new-road" else 9),"natural density no scenery removed")
	if group.size()<4:return
	rows.group=group;rows.free_before=0
	for i in range(120):
		if m.m1_cell_state(i)=="free":rows.free_before+=1
	t.verify(m.m1_mode!="new-road" or rows.free_before==58,"C2 natural 58 initial ordinary squares")
	b.food=90
	var hats={"bigmouth":"straw_hat","mushroom":"mushroom_fieldwear","longneck":"longneck_fieldwear","healer":"healer_fieldwear"}
	for actor in hats:
		if hats[actor] not in m.state.profile.cosmetics.owned:m.state.profile.cosmetics.owned.append(hats[actor])
		m.state.profile.cosmetics.equipped[actor]={"head":hats[actor]}
	var kinds=["bigmouth","mushroom","longneck","healer","bell","claude","fog","deepseek","bigmouth"]
	var ids=[];var cost:int=b.food
	for idx in group.size():
		var c:int=group[idx]
		t.verify(await G.select_guard(t,kinds[idx]),"roster "+kinds[idx])
		if idx==0:
			await G.over(t,c);await snap(t,"00-picker")
		await G.tap(t,c)
		var g=v.guard_at(G.p(c));var got_id:int=g.get("id",-1)
		t.verify(g.get("actor","")==kinds[idx] and got_id>=0,"native recruit at foot "+str(c))
		if got_id<0:return
		ids.append(got_id)
		if idx==0:
			await motion(t,G.at(t,Vector2(22,40)));await snap(t,"01-solitary")
	t.verify(ids.size()==group.size(),"all desired feet occupied")
	rows.recruit_food=cost-int(b.food);rows.feet1280=footlist(t,group)
	await motion(t,G.at(t,Vector2(22,40)));await t.frames(9);await snap(t,"02-idle-natural")
	if on:
		rows.idle_occlusion=occlusion(v)
		t.verify(rows.idle_occlusion.get("focused",-99)==-1,"idle has no false selection")
	rows.prep_perf=await samples(t,90)
	var shot_touch=false
	var watch=0
	for idx in group.size():
		var cell:int=group[idx]
		await G.over(t,cell);await t.frames(12)
		var g=v.guard_at(G.p(cell))
		rows.input.append({"event":"hover","cell":cell,"expected":ids[idx],"actual":int(g.get("id",-1))})
		t.verify(g.get("id",-1)==ids[idx],"hover foot "+str(cell))
		if on:
			rows.input[-1].occlusion=occlusion(v)
			if not shot_touch and rows.input[-1].occlusion.parts.any(func(u):return u.body_goal<1 or u.hat_goal<1):
				shot_touch=true;await snap(t,"03b-actual-part-fade")
			t.verify(rows.input[-1].occlusion.get("focused",-99)==int(ids[idx]),"front/back focus matches requested instance "+str(cell))
		if idx==watch:await snap(t,"03-hover-rear")
		if is_instance_valid(v.guard_tip):v.close_guard_tip()
		await G.tap(t,cell,MOUSE_BUTTON_RIGHT)
		var title=card_title(v)
		var card_id=int(v.guard_tip.get_meta("m2_guard_id",-1)) if on and is_instance_valid(v.guard_tip) else -1
		rows.input.append({"event":"right","cell":cell,"actor":kinds[idx],"expected":ids[idx],"actual":card_id,"title":title})
		if on:t.verify(card_id==ids[idx],"right-click exact independent instance "+str(cell))
		t.verify(title==m.definition(kinds[idx]).name,"right card belongs to foot "+str(cell))
		if idx==watch and is_instance_valid(v.guard_tip):
			var size_before:int=b.guardians.size();var food_before:int=b.food
			var rect:Rect2=v.guard_tip.get_global_rect()
			rows.card1280={"rect":str(rect),"covers_target":rect.has_point(G.at(t,G.p(cell)))}
			await t.click_point(v.guard_tip.get_global_transform_with_canvas()*Vector2(9,9))
			if on:t.verify(int(v.guard_tip.get_meta("m2_guard_id",-1))==ids[idx] and not v.m2_get_hud().card_rect.has_point(G.p(cell)),"card deliberately avoids own heel and tracks actual instance")
			t.verify(b.food==food_before and b.guardians.size()==size_before and is_instance_valid(v.guard_tip),"card absorbs body click")
			await snap(t,"04-card-rear")
			if on:
				await G.tap(t,group[1],MOUSE_BUTTON_RIGHT)
				t.verify(is_instance_valid(v.guard_tip) and int(v.guard_tip.get_meta("m2_guard_id",-1))==ids[1],"right next foot changes open card once")
				var foot_before=footlist(t,group)
				await t.click_point(G.at(t,Vector2(25,40)))
				t.verify(not is_instance_valid(v.guard_tip) and b.food==food_before and foot_before==footlist(t,group),"blank dismissal does not execute a board action")
		v.close_guard_tip();v.cancel_drag();v.refresh();await t.frames(2)
	if not on:
		# True older UI: retain the previous occupied exchange regression.
		await G.tap(t,group[0]);await t.frames(2)
		var move_button=v.guard_tip.find_child("M1MoveGuard",true,false) if is_instance_valid(v.guard_tip) else null
		t.verify(is_instance_valid(move_button),"legacy move action exists")
		if is_instance_valid(move_button):await t.click_control(move_button)
		await G.tap(t,group[1]);await t.frames(3)
		rows.swap_result=footlist(t,group)
		t.verify(v.guard_at(G.p(group[0])).get("id",-1)==ids[1] and v.guard_at(G.p(group[1])).get("id",-1)==ids[0],"legacy exchange preserves exact instance IDs")
		v.close_guard_tip();v.cancel_drag();v.refresh()
	m.chosen_routes["bigmouth"]="bigmouth_bump"
	var balance:int=b.food
	var paid_ok:bool=m.train(m.quote(ids[0])) and m.train(m.quote(ids[0]))
	t.verify(paid_ok and m.tier(ids[0])==2 and int(b.food)==balance-8,"one paid II cost eight in isolated stress formation")
	if group.size()==9:
		var one_ok:bool=m.train(m.quote(ids[-1]))
		t.verify(one_ok and m.tier(ids[-1])==1 and m.tier(ids[0])==2,"adjacent roster same type paid I vs II independent")
	if on:
		var spare:int=-1
		for c in range(120):
			if m.m1_cell_state(c)=="free":spare=c;break
		t.verify(spare>=0,"native retry has a genuinely free candidate")
		if spare>=0:
			rows.no_move=await try_stale_moves(t,group,spare,ids)
	v.refresh()
	var injured=m.unit(ids[0]);injured.hp=maxi(1,int(injured.hp)*.2)
	injured.shield=3
	await motion(t,G.at(t,Vector2(22,40)));await t.frames(22)
	if on:
		rows.hud=hud_state(v,ids)
		var h=v.m2_get_hud();var val=h.display.get(ids[0],[])
		t.verify(val.size()>=8 and val[0]<0.36 and val[1]>0 and val[3]==2,"HUD low health, shield and correct paid tier on same instance")
		var frozen:Dictionary=h.plates.duplicate(true);await t.frames(12)
		t.verify(frozen==h.plates,"all stable feet keep the same HUD position")
	await snap(t,"05-hud-low-shield")
	t.root.size=Vector2i(960,540);m.state.settings.large_text=true;v.refresh();await t.frames(9)
	await snap(t,"06-small-idle")
	await G.tap(t,group[1],MOUSE_BUTTON_RIGHT);await t.frames(4)
	if is_instance_valid(v.guard_tip):
		if on:
			var overlap:Array=[]
			for c in group:
				if v.m2_get_hud().card_rect.has_point(G.p(c)):overlap.append(c)
			rows.card_covers_feet_small=overlap
			t.verify(overlap.is_empty(),"M2 small large-text card keeps all dense physical feet clear")
		rows.small_title=card_title(v)
		rows.small_rect=str(v.guard_tip.get_global_rect())
		await snap(t,"07-small-card")
		if on:
			var f_before:int=b.food;var n_before:int=b.guardians.size();var old_feet=footlist(t,group)
			await G.escape(t)
			t.verify(not is_instance_valid(v.guard_tip) and b.food==f_before and n_before==b.guardians.size() and old_feet==footlist(t,group),"Esc closes small card without moving/removing/training")
		v.close_guard_tip()
	v.cancel_drag();v.refresh()
	await G.select_guard(t,"healer");await G.escape(t)
	t.verify(not v.m1_grid_visible(),"Esc cancels deployment in large text")
	t.root.size=Vector2i(1280,720);m.state.settings.large_text=false;v.refresh()
	t.app.paused=false;await t.click_control(v.start)
	t.verify(b.phase=="battle","native start button enters battle")
	if b.phase=="battle":
		rows.real_fight_frame_intervals=await samples(t,90)
		if group.size()==9:
			for i in 6:
				await t.create_timer(.15).timeout;await snap(t,"08-live-%02d"%i)
		else:await snap(t,"08-live-00")
	if on:
		rows.fight_occlusion=occlusion(v)
		t.verify(rows.fight_occlusion.get("focused",-99)==-1,"entering battle clears focus and does not erase HUD")
	rows.final_ids=footlist(t,group)
	var file=FileAccess.open(t.report_path.get_base_dir().path_join("m2-visual.json"),FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(rows,"\t"));file.close()
	t.observations.append({"visual_evidence":"m2-visual.json","group":group,"prep_perf":rows.prep_perf,"m2":on})
