extends RefCounted
## Single real window. All ordinary transactions; no points, damage or roster grants.
const G=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Evo=preload("res://tests/m3c_field_probe.gd")
const Policy=preload("res://tests/m32_test_policy.gd")
const FrameClock=preload("res://tests/m3_dense_qa.gd")
static func run(t)->void:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout()
	await t.shot("01-start")
	var switch=v.find_child("M3PreviewSwitch",true,false)
	if not is_instance_valid(switch):t.verify(false,"实机预览按钮");return
	for mode in ["paths","occupancy","range","scene"]:
		await t.click_control(switch);t.verify(v.preview_mode==mode,"真实预览 "+mode)
		if mode!="scene":await t.shot("02-"+mode)
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	if lay.seals.is_empty():t.verify(false,"缺少封禁格");return
	var seal:int=lay.seals[0];var before:int=b.food
	await G.tap(t,seal);await t.shot("03-sealed")
	await G.tail(t,seal)
	t.verify(m.m1_cell_state(seal)=="free" and before-b.food==2,"实际双击2粮开格")
	await t.frames(4);await t.shot("04-opened")
	await t.create_timer(.28).timeout
	var key:="";var cell:=-1;var rank:=-INF
	var r:float=m.stats("longneck").radius
	for q:String in ["box","hay","vault"]:
		for k:int in Shop.free_ids(m):
			var spot:=G.p(k);var d:float=spot.distance_to(m.points[q])
			if d>r-7:continue
			var closest:=INF
			for lane in lay.lane_meta:closest=minf(closest,spot.distance_to(G.p(lane.start_cell.x+lane.start_cell.y*15)))
			var score:float=closest*.8-d
			if score>rank:rank=score;key=q;cell=k
	if key=="" or b.food<int(m.definition("longneck").cost):t.verify(false,"正常粮有可开箱的远程脚格");return
	if await Shop.buy(t,"longneck",cell)<0:return
	await G.tap(t,cell);t.verify(v.m3_inspect_id==b.guardians.back().id,"左键真实射程");await t.shot("05-range")
	await G.tap(t,cell,MOUSE_BUTTON_RIGHT);t.verify(is_instance_valid(v.guard_tip),"右键实际属性");await t.shot("06-guard");v.close_guard_tip()
	await G.tap(t,int(lay.boxes[key]));await t.shot("07-treasure-inspect")
	await t.click_control(v.start);await G.tap(t,int(lay.boxes[key]))
	var hp:int=m.left[key];var start:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<8500 and b.phase=="battle" and m.left[key]==hp:await t.frames(2)
	t.verify(b.phase=="battle" and m.left[key]<hp,"实际指令、在射程内的长颈发射并命中宝物")
	t.observations.append({"treasure":key,"guard_foot":cell,"hp_before":hp,"real_hp_after":m.left[key],"wave":b.wave+1,"tick":b.tick})
	await t.shot("08-treasure-hit")
	# A separate new match for evolution. Independent of the deliberate chest investment.
	# Q02 has no unlocked mushroom. Buy two legal longnecks rather than testing a lone defender.
	if t.opening.sample=="Q02":await Evo.evolution(t,["longneck","longneck"])
	else:await Evo.evolution(t)

static func fight(t)->void:
	var m=t.app.model;var app=t.app;var v=app.main_view;var b:Dictionary=m.state.battle
	app.set_process(false);app.paused=false;var fit:Array=[];var states:Array=[]
	for wi in m.level().waves.size():
		if b.phase!="prep":break
		Policy.tend(m,wi,"spread",[])
		for n in range(b.guardians.filter(func(g):return g.hp>0).size(),3+2*wi):
			var placed:=false
			for k:String in [["mushroom","longneck","bigmouth","longneck","mushroom","healer"][n%6],"longneck","mushroom","bigmouth","healer"]:
				if not m.can_recruit(k) or k not in m.state.profile.unlocked or b.food<int(m.definition(k).cost):continue
				var pad:=Policy.score_pad(m,k,"spread",wi)
				if pad>=0 and m.place(k,pad):placed=true;break
			if not placed:break
		for g in b.guardians:
			if wi>0 and m.eligible(g) and m.train(m.quote(g.id)):break
		v.rebuild();v.sync_actors();await t.frames(2)
		if not m.start_wave():t.verify(false,"实际开战W"+str(wi+1));return
		var previous:=0;var limit:=false
		for k in 8000:
			if b.phase!="battle":break
			if m.order=="" and k%40==0:
				for key in ["box","hay","vault"]:
					if m.left.get(key,0)>0 and m.command_box(b.id,b.wave,key):break
			var stamp:int=b.tick;m.events.clear();m.tick()
			var n:int=b.enemies.size()
			if n>=4 and n>previous+2:
				previous=n;v.refresh();v.sync_actors();app.dispatch_battle_events(wi,stamp);await t.frames(4)
				await t.shot("09-W%02d-%02d-live"%[wi+1,n]);states.append([wi+1,b.tick,n,b.guardians.size()])
			if not limit and n>=8 and wi>=1:
				# Time only live engine frames; never label accelerated model frames FPS.
				limit=true;v.refresh();v.sync_actors();app.set_process(true);await t.frames(3)
				var bench:=await FrameClock.clock_frames(t,60);app.set_process(false)
				bench["wave"]=wi+1;bench["tick"]=b.tick;fit.append(bench)
				await t.shot("10-W%02d-native-clock"%(wi+1))
			if k%180==0:await t.frames(1)
		Policy.cards(t,m,"spread");b=m.state.battle
		if b.phase=="goal":m.complete_goal()
	t.verify(b.phase in ["victory","defeat"],"自然粮实战抵达真正结算")
	t.opening["dense_samples"]=states;t.opening["natural_short_frame_metrics"]=fit;t.opening["reached"]=b.phase
	if b.phase in ["victory","defeat"]:
		app.show_result();await t.frames(6);await t.shot("11-result")
