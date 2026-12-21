extends RefCounted
## Deliberately separate stress examples. All rows refer to the playable grid.
const G=preload("res://tests/m1_g134_gallery.gd")
const V=preload("res://tests/m2_g134_gallery.gd")
static func run(t):
	var v=t.app.main_view;var m=t.app.model;var rows=[]
	var group=V.free_block(m)
	if group.size()<4:t.verify(false,"natural 2x2 required");return
	var side=3 if group.size()==9 else 2
	var combos=[[0,1,"horizontal"],[0,side,"vertical"],[0,side+1,"diagonal"]]
	for pair in combos:
		t.verify(m.restart_campaign(),"fresh formation geometry "+pair[2]);t.app.paused=false;v.rebuild();await t.frames(7)
		var b=m.state.battle;b.food=64
		for item in [["longneck","longneck_fieldwear"],["bigmouth","straw_hat"],["mushroom","mushroom_fieldwear"]]:
			if item[1] not in m.state.profile.cosmetics.owned:m.state.profile.cosmetics.owned.append(item[1])
			m.state.profile.cosmetics.equipped[item[0]]={"head":item[1]}
		var cells=[group[pair[0]],group[pair[1]]]
		for i in 2:
			await G.select_guard(t,["mushroom","longneck"][i]);await G.tap(t,cells[i])
		await V.motion(t,G.at(t,Vector2(20,41)));await t.frames(15)
		await t.shot("pair-"+pair[2]+"-idle")
		var rear=v.guard_at(G.p(cells[0]));var front=v.guard_at(G.p(cells[1]))
		t.verify(not rear.is_empty() and not front.is_empty(),"actual paired feet "+pair[2])
		await G.over(t,cells[0]);await t.frames(15);await t.shot("pair-"+pair[2]+"-focus")
		var contact=V.occlusion(v) if m.m2_enabled else {}
		await G.over(t,cells[1]);await t.frames(12)
		if m.m2_enabled:t.verify(v.m2_focus_guard()==front.id,"fast focus follows other actual foot "+pair[2])
		await V.motion(t,G.at(t,Vector2(20,40)));await t.frames(26)
		if m.m2_enabled:
			var clean=V.occlusion(v)
			t.verify(clean.focused<0 and clean.parts.all(func(r):return r.body_alpha>=.99 and r.hat_alpha>=.99),"hover leave fully restores only opacity "+pair[2])
		rows.append({"pair":pair[2],"cells":cells,"observed":contact})
	# Real recall command once. Only the labelled single button can transact.
	var b=m.state.battle;var cell:int=group[0];var old=v.guard_at(G.p(cell))
	await G.tap(t,cell,MOUSE_BUTTON_RIGHT)
	var remove=null
	if is_instance_valid(v.guard_tip):
		for btn in v.guard_tip.find_children("*","Button",true,false):
			if btn.text.begins_with("撤回"):remove=btn;break
	t.verify(is_instance_valid(remove),"native recall control")
	if not is_instance_valid(remove):return
	var money:int=b.food;var refund:int=m.recall_refund(old)
	await t.click_control(remove)
	t.verify(m.unit(old.id).is_empty() and b.food==money+refund and not is_instance_valid(v.guard_tip),"recall refunds once clears card")
	await G.select_guard(t,"bigmouth");await G.tap(t,cell)
	var replacement=v.guard_at(G.p(cell))
	t.verify(not replacement.is_empty() and replacement.id!=old.id,"same foot a fresh ID; no stale portrait after recall")
	if replacement.is_empty():return
	await G.tap(t,cell,MOUSE_BUTTON_RIGHT)
	t.verify(V.card_title(v)==m.definition("bigmouth").name,"right card is replacement not previous instance")
	await G.escape(t);v.close_guard_tip();v.cancel_drag();v.refresh()
	# Simulate a wounded downed defender (fixture only), run view and replace via normal roster.
	replacement.hp=0;v.refresh();v.sync_actors();await V.motion(t,G.at(t,Vector2(20,41)));await t.frames(12)
	t.verify(v.guard_at(G.p(cell)).is_empty(),"fallen guard not a live click target")
	await t.shot("lifecycle-down")
	await G.select_guard(t,"healer");await G.tap(t,cell)
	var alive=v.guard_at(G.p(cell))
	t.verify(not alive.is_empty() and alive.actor=="healer" and alive.id!=replacement.id,"replace a downed guardian through roster click")
	v.close_guard_tip();v.cancel_drag();v.refresh()
	await t.click_control(v.start);t.verify(b.phase=="battle","lifecycle start")
	await t.click_control(v.start);t.verify(t.app.paused,"user pause button pauses battle")
	var tick:int=b.tick;await t.frames(12);t.verify(tick==b.tick,"paused ticks do not advance")
	await t.click_control(v.start);t.verify(not t.app.paused,"resume using same button")
	var old_run=str(b.id)
	t.verify(m.restart_campaign(),"restart from combat");t.app.paused=false;v.rebuild();await t.frames(12)
	t.verify(m.state.battle.phase=="prep" and m.state.battle.guardians.is_empty() and not is_instance_valid(v.guard_tip) and v.guard_at(G.p(cell)).is_empty(),"retry clears all old handles, hints and instance feet")
	if m.m2_enabled:t.verify(v.m2_focus_guard()<0,"no stale M2 focus after retry")
	await t.shot("lifecycle-retry")
	var file=FileAccess.open(t.report_path.get_base_dir().path_join("m2-lifecycle.json"),FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(rows,"\t"));file.close()
