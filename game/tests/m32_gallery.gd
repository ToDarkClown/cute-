extends RefCounted
## Viewport QA with the actual menu, battle phase, foot-grid input, camera and assets.
const G=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
static func climate(t,tag:String)->void:
	var v=t.app.main_view
	if v.has_method("m32_atmosphere_probe"):
		t.observations.append({"moment":tag,"atmosphere":v.m32_atmosphere_probe(),"tick":t.app.model.state.battle.tick})
	else:t.verify(false,"new theme dynamics reachable via player view")
static func run(t)->void:
	var v=t.app.main_view;var m=t.app.model;var b:Dictionary=m.state.battle
	var lay:Dictionary=m.m1_layout()
	t.verify(not v.m1_grid_visible(),"scene opens without grid")
	await t.shot("01-scene");climate(t,"prep")
	var preview=v.find_child("M3PreviewSwitch",true,false)
	t.verify(is_instance_valid(preview),"player preview button")
	if not is_instance_valid(preview):return
	for mode in ["paths","occupancy","range","scene"]:
		await t.click_control(preview);t.verify(v.preview_mode==mode,"preview "+mode)
		if mode!="scene":await t.shot("02-"+mode)
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var stress:bool="--stress" in OS.get_cmdline_user_args()
	var initial:int=b.food
	if stress:b.food=1000;v.refresh();await t.frames(2)
	var ids:Dictionary={};var free:=Shop.free_ids(m)
	var kinds=["bigmouth","longneck","mushroom","healer","fog","bell","deepseek","claude"]
	if not stress:
		free.sort_custom(func(a,b_):return G.p(a).distance_squared_to(G.p(lay.top[0]) if lay.get("top",[]).size()>0 else Vector2(450,300))<G.p(b_).distance_squared_to(G.p(lay.top[0]) if lay.get("top",[]).size()>0 else Vector2(450,300)))
	for i in free.size():
		if not stress and ids.size()>=3:break
		var who:String=kinds[i%kinds.size()] if stress else ["bigmouth","longneck","healer"][ids.size()]
		if not m.can_recruit(who) or who not in m.state.profile.unlocked:who="bigmouth"
		if b.food<int(m.definition(who).cost):break
		var uid:int=await Shop.buy(t,who,free[i])
		if uid<0:return
		ids[free[i]]=uid
	t.verify(not ids.is_empty(),"real deployment");t.opening.deployed=ids.size()
	if stress:
		t.verify(ids.size()==free.size() and m.m3_free_cells()==0,"all legal free grass cells filled (artificial)")
		await t.shot("03-artificial-full")
	if ids.is_empty():return
	var timer:=preload("res://tests/m32_view_perf.gd").new()
	var foot:int=ids.keys()[0]
	timer.begin(t,"left-foot-range")
	await G.tap(t,foot);t.verify(v.m3_inspect_id==ids[foot] and not is_instance_valid(v.guard_tip) and is_equal_approx(v.m3_inspect_radius,m.guardian_stats(m.unit(ids[foot])).radius),"left selects exact instance range")
	timer.finish();await t.shot("03-foot-range");timer.begin(t,"right-foot-card");await G.tap(t,foot,MOUSE_BUTTON_RIGHT);timer.finish()
	t.verify(is_instance_valid(v.guard_tip) and v.guard_tip.get_meta("m2_guard_id",-1)==ids[foot],"right opens exact guardian card")
	await t.shot("03-right-card")
	if stress and m.m3_sample=="P09":
		var filled:int=ids.size()
		var who:Dictionary=m.unit(ids[foot]);var refund:int=m.recall_refund(who);var before:int=b.food
		var remove=null
		if is_instance_valid(v.guard_tip):
			for btn in v.guard_tip.find_children("*","Button",true,false):
				if btn.text.begins_with("撤回"):remove=btn;break
		t.verify(is_instance_valid(remove),"%d guards: recall button reachable"%filled)
		if is_instance_valid(remove):
			await t.click_control(remove)
			t.verify(b.guardians.size()==filled-1 and b.food==before+refund and m.m3_free_cells()==1,"one less than the actual full field, exactly one refund and one freed cell")
			ids.erase(foot);foot=ids.keys()[0]
			await G.tap(t,foot);t.verify(v.m3_inspect_id==ids[foot],"remaining full-field neighbor selectable")
	v.close_guard_tip()
	if ids.size()>=2:t.verify(not m.swap_guardian(ids[foot],lay.cell_to_pad[ids.keys()[1]]),"no relocation in adjacent formation")
	await t.click_control(v.start);t.verify(b.phase=="battle","start real wave (no injected enemies)")
	if b.phase!="battle":return
	await t.click_control(v.start);var now:int=b.tick;await t.frames(5);climate(t,"paused")
	await t.create_timer(.22).timeout;climate(t,"paused_later")
	t.verify(t.app.paused and b.tick==now,"pause freezes fight")
	await t.click_control(v.start);t.verify(not t.app.paused,"resume")
	if stress and m.m3_sample=="P09":
		var was:int=m.left.box;await G.tap(t,lay.boxes.box)
		t.verify(m.order=="box" or m.left.box<was,"dense array: real chest click targets or deals first damage")
		t.observations.append({"pressure_chest":"box","before":was,"after_click":m.left.box,"command":m.order,"live_count":b.guardians.size()})
	var prev:=0.0
	var delays:Array=[0.20,0.4,0.7,1.5,2.5,4.0,6.0,8.0] if DisplayServer.get_name()!="headless" else [0.20,0.4,0.7]
	for stamp:float in delays:
		timer.begin(t,"battle-"+str(stamp));await t.create_timer(stamp-prev).timeout;timer.finish();prev=stamp
		climate(t,"t+%.2f"%stamp);await t.shot("04-live-%04d"%int(stamp*100))
		t.observations.append({"elapsed_requested":stamp,"hp":b.hp,"guards":b.guardians.size(),"enemies":b.enemies.size(),"tick":b.tick})
	var old_motion:bool=m.state.settings.reduced_motion
	m.state.settings.reduced_motion=true
	await t.frames(8);climate(t,"reduced_motion")
	m.state.settings.reduced_motion=old_motion
	await t.frames(4);climate(t,"motion_restored")
	t.verify(m.restart_campaign(),"real restart");v.rebuild();await t.frames(5)
	t.verify(m.state.battle.phase=="prep" and m.state.battle.guardians.is_empty(),"no stale actors after retry")
	climate(t,"restart")
	if m.m3_sample in ["P03","P08"] and not stress:
		var tile:int=lay.seals[0];var fresh:Dictionary=m.state.battle;var funds:int=fresh.food
		await G.select_guard(t,"bigmouth");await G.tap(t,tile)
		t.verify(fresh.food==funds and m.m1_cell_state(tile)=="sealed","early sample seal: first click explains with no spending")
		await G.tail(t,tile)
		t.verify(fresh.food==funds-2 and m.m1_cell_state(tile)=="free" and fresh.guardians.is_empty(),"early sample seal: double click buys land only, exactly 2 grain")
		if Time.get_ticks_msec()<v.seal_deploy_after:
			await G.tap(t,tile)
			t.verify(m.m1_cell_state(tile)=="free" and fresh.guardians.is_empty(),"early sample: OS triple-click guard does not buy a guardian")
		var rest_ms:int=maxi(1,v.seal_deploy_after+45-Time.get_ticks_msec())
		await t.create_timer(rest_ms/1000.0).timeout
		await G.tap(t,tile)
		t.verify(m.m1_cell_state(tile)=="occupied" and fresh.guardians.size()==1,"early sample: distinct click after 240ms triple-click safety deploys on the new land")
		await G.escape(t)
		t.verify(m.restart_campaign(),"restart after early seal interaction");v.rebuild();await t.frames(4)
		t.verify(m.m1_cell_state(tile)=="sealed" and m.state.battle.food==funds,"fresh run restores early seal and spending")
	if not stress and DisplayServer.get_name()!="headless":
		var postcard_script=load("res://tests/m32_wave_postcards.gd")
		t.verify(postcard_script!=null and postcard_script.can_instantiate(),"native objective recorder loads")
		if postcard_script==null or not postcard_script.can_instantiate():return
		await postcard_script.run(t)
		t.verify(t.observations.any(func(row):return row.has("postcards") and row.phase in ["victory","defeat"]),"natural native outcome is recorded")
