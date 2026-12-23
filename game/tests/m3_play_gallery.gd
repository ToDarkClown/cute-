extends RefCounted
## A bounded driver for the exact manual launcher, not an engine-side mock.
const G=preload("res://tests/m1_g134_gallery.gd")
const Perf=preload("res://tests/m2_g134_gallery.gd")
static func free_ids(m)->Array:
	var a:=[]
	for c in 120:
		if m.m1_cell_state(c)=="free":a.append(c)
	return a

static func buy(t,k:String,c:int)->int:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle
	var before:int=b.food;var n:int=b.guardians.size()
	if not await G.select_guard(t,k):t.verify(false,"roster button "+k);return -1
	await G.tap(t,c)
	var g:Dictionary=v.guard_at(G.p(c))
	var ok:bool=int(g.get("id",-1))>=0 and g.get("actor","")==k and b.guardians.size()==n+1 and b.food==before-int(m.definition(k).cost)
	t.verify(ok,"one real purchase "+k+" @"+str(c))
	return int(g.get("id",-1)) if ok else -1

static func run(t,stress:String)->void:
	var m=t.app.model;var b:Dictionary=m.state.battle;var v=t.app.main_view
	var lay:Dictionary=m.m1_layout();var sample:String=m.m3_sample
	for c in 120:
		var at:Vector2=G.p(c)
		var k:String=m.m1_cell_state(c)
		t.verify(m.m1_cell_at(at)==c and v.nearest_pad(at)==lay.cell_to_pad.get(c,-1) and ((k in ["road","goal","prop"])==lay.permanent.has(c)),"foot grid "+str(c))
	t.verify(not v.m1_grid_visible(),"default pristine scene has no deployment grid")
	var audit:Dictionary=v.m3_render_audit()
	t.opening.visible_geometry=audit
	t.verify(audit.get("errors",["missing"]).is_empty(),"resolved geometry agrees with real drawn map")
	await t.shot("01-scene")
	var preview=v.find_child("M3PreviewSwitch",true,false)
	if not is_instance_valid(preview):t.verify(false,"preview control exists");return
	for mode in ["paths","occupancy","range","scene"]:
		await t.click_control(preview)
		t.verify(v.preview_mode==mode,"native preview switch: "+mode)
		if mode=="range":
			await G.over(t,free_ids(m)[0])
		if mode!="scene":await t.shot("02-"+mode)
	if "--natural-pressure" in OS.get_cmdline_user_args():
		await load("res://tests/m3_pressure_late.gd").run(t,"natural")
		return
	if m.m3_lane_mix!="base" and stress.is_empty() and DisplayServer.get_name()!="headless":
		await load("res://tests/m3_ranged_receipt.gd").run(t)
		return
	if not stress.is_empty():
		if "--late-pressure" in OS.get_cmdline_user_args():await load("res://tests/m3_pressure_late.gd").run(t,stress)
		else:await load("res://tests/m3_dense_qa.gd").run(t,stress)
		return
	var initial:int=b.food
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var natural:int=b.food
	# Route preview chooses recommended legal foot, not a handpicked combat override.
	for k in ["mushroom","bigmouth","longneck","healer"]:
		if b.food<int(m.definition(k).cost):continue
		if not await G.select_guard(t,k):continue
		var rec:Array=v.m1_recommendations()
		var ids:=free_ids(m)
		if ids.is_empty():break
		var c:int=ids[0] if rec.is_empty() else int(rec[0].cell_id)
		t.verify(m.m1_cell_state(c)=="free","recommended initial land is free")
		await G.over(t,c)
		if b.guardians.is_empty():await t.shot("03-deployment")
		var nf:int=b.food;var n:int=b.guardians.size()
		await G.tap(t,c)
		t.verify(b.guardians.size()==n+1 and b.food==nf-int(m.definition(k).cost),"natural grain and roster for "+k)
		if b.guardians.size()==n:return
		if b.guardians.size()>=3:break
	t.opening.natural={"initial":initial,"after_harvest":natural,"after_recruits":b.food,"guardians":b.guardians.size()}
	await t.click_control(v.start)
	t.verify(b.phase=="battle","native Start begins actual battle")
	if b.phase!="battle":return
	await t.click_control(v.start)
	var halt:int=b.tick
	await t.frames(5)
	t.verify(t.app.paused and b.tick==halt,"pause freezes battle without changing geometry")
	await t.click_control(v.start)
	t.verify(not t.app.paused,"resume from actual pause button")
	await t.click_control(v.speed_button)
	var peak:=0
	for i in 5:
		await t.create_timer(.60).timeout
		peak=maxi(peak,b.enemies.size())
		await t.shot("04-battle-%02d"%i)
		t.observations.append({"sample":sample,"frame":i,"tick":b.tick,"enemies":b.enemies.size(),"hp":b.hp,"guards":b.guardians.size()})
	t.verify(peak>0,"real enemies reached scene")
	if sample=="S3" and DisplayServer.get_name()!="headless":
		await central_contact(t)

static func central_contact(t)->void:
	# New, intentionally undefended flank. One normally paid attacker starts W1;
	# no spawn, distance, HP, food, reward, path or damage value is manipulated.
	var m=t.app.model;var v=t.app.main_view
	if not m.restart_campaign():
		t.verify(false,"new central contact attempt available");return
	v.rebuild();await t.frames(10)
	var b:Dictionary=m.state.battle
	var c:int=StoreFreeFar(m)
	if c<0 or await buy(t,"bigmouth",c)<0:return
	var hp:int=b.hp
	t.app.paused=false
	await t.click_control(v.start)
	t.verify(b.phase=="battle","one ordinary defender starts independent central contact")
	# Stay on the native moving timeline so both sprite interpolation and
	# model state reach the warehouse together. A frozen screenshot is not proof.
	t.app.paused=false
	var nearest:=INF;var before_shot:=false;var ticks:=0
	var started:=Time.get_ticks_msec()
	while b.phase=="battle" and Time.get_ticks_msec()-started<25000 and b.hp==hp:
		await t.process_frame;ticks+=1
		for e:Dictionary in b.enemies:
			var at:Vector2=m.enemy_position(e)
			nearest=minf(nearest,at.distance_to(G.p(4*15+7)))
		if nearest<60.0 and not before_shot:
			await t.shot("08-central-approach");before_shot=true
	if b.hp<hp:
		await t.frames(2);await t.shot("09-central-hit")
	t.observations.append({"actual_central_leak":b.hp<hp,"first_damage_tick":b.tick,"hp_before":hp,"hp_after":b.hp,"defender_cell":c,"before_shot":before_shot,"steps":ticks})
	t.verify(b.hp<hp and before_shot,"real approach and HUD loss at central warehouse")

static func StoreFreeFar(m)->int:
	var cells:=free_ids(m)
	cells.sort_custom(func(a,b):return G.p(a).distance_squared_to(G.p(67))>G.p(b).distance_squared_to(G.p(67)))
	return cells[0] if not cells.is_empty() else -1
