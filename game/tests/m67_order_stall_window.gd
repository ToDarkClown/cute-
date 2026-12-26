extends "res://tests/m67_play.gd"
## Actual G035 resource decision reproduced under a real native window.
## No free money, forced state, defeat injection or test-only resource rescue.
const FarmPolicy=preload("res://tests/m32_test_policy.gd")
const Seals=preload("res://scripts/garden_guard/s7_grain_pads.gd")
func require_(ok:bool,label:String)->bool:
	verify(ok,label)
	if not ok:write_report(false);quit(1)
	return ok

func run()->void:
	var c:=MInput.read(self,"m67_order_stall_window")
	if c.is_empty() or c.id!="G035" or DisplayServer.get_name()=="headless":quit(2);return
	var m=MInput.model(c)
	if m==null:quit(2);return
	checkpoint_file=report_path.get_base_dir()+"/progress.json"
	opening={"id":c.id,"candidate_id":c.candidate_id,"effective_id":MInput.effective.effective_id,"scope":"real model resource stall + native UI restart; no purchase/no human play"}
	app=preload("res://tests/m67_app.gd").new();app.model=m;app.campaign_host=self;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	app.m67_plan=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_plan.json")).maps
	root.add_child(app);TrialUI.install(app);app.focused=true;Engine.max_fps=60;root.size=Vector2i(1280,720);await frames(12)
	app.set_process(false);app.paused=false
	var b:Dictionary=m.state.battle
	var acts:Array=[]
	FarmPolicy.tend(m,0,"forward",acts)
	var paid:int=b.food
	if not require_(Seals.buy(m,int(m.m1_layout().cell_to_pad[85])).is_empty(),"real 2-grain sealed slot prior to W1"):return
	for foot:Array in [["longneck",87],["bigmouth",85],["bigmouth",47]]:
		var pad:int=m.m1_layout().cell_to_pad[int(foot[1])]
		if not require_(m.placement_error(foot[0],pad).is_empty() and m.place(foot[0],pad),"real recruitment W1 "+str(foot)):return
	opening.w1_grain={"after_harvest":paid,"after_purchase":b.food,"actions":acts}
	if m.tool_open("store_bolt") and m.tool_open("whistle_focus"):m.equip_tools(["whistle_focus","store_bolt"])
	elif m.tool_open("whistle_focus") and m.tool_open("radish_aid"):m.equip_tools(["whistle_focus","radish_aid"])
	if not require_(m.start_wave(),"real W1 starts"):return
	var tick:=0
	while b.phase=="battle" and tick<8000:
		if m.order=="" and tick%35==0:
			for box:String in ["box","hay","vault"]:
				if m.left.get(box,0)>0 and m.command_box(b.id,b.wave,box):break
		m.events.clear();m.tick();tick+=1
	if not require_(b.phase=="reward" and "repair" in b.candidates,"actual post-wave repair card"):return
	if not require_(m.choose_upgrade("repair",b.reward_queue[0].source),"real repair selection"):return
	b=m.state.battle
	var shipped:Array=[]
	FarmPolicy.tend(m,1,"forward",shipped)
	var coins:int=m.state.profile.coins
	var proven:bool=b.phase=="prep" and int(b.wave)==1 and b.food==0 and not m.can_start() and not b.guardians.any(func(g):return g.hp>0)
	if not require_(proven,"actual 0-grain no-attackers W2, not a synthetic defeat"):return
	opening.stall={"food":b.food,"warehouse":b.hp,"wave":b.wave+1,"coins":coins,"actions":shipped}
	app.clear_notice();app.main_view.rebuild();app.main_view.sync_actors();app.set_process(true)
	await frames(12)
	var v=app.main_view
	# Native start CTA remains clickable by design: app.start_or_resume
	# rejects the illegal operation and provides feedback. Check actual
	# input and unchanged preparation, not a nonexistent disabled flag.
	opening.stall.hint=v.hint.text
	opening.stall.hint_visible=v.hint.is_visible_in_tree()
	opening.stall.start_widget_disabled=v.start.disabled
	opening.stall.can_start=m.can_start()
	await shot("01-resource-stall")
	if not require_(v.hint.is_visible_in_tree() and v.hint.text.contains("重开本关") and v.hint.text.contains("水壶") and v.hint.text.contains("收菜") and not m.can_start(),"real helpful hint and model refuses start: "+str(opening.stall)):return
	if not v.start.disabled:
		await click_control(v.start);await frames(6)
		b=m.state.battle
		if not require_(b.phase=="prep" and b.wave==1 and b.food==0 and m.state.profile.coins==coins,"actual click cannot advance or charge the resource-stalled wave"):return
		opening.stall.actual_click_phase=b.phase
		opening.stall.actual_click_feedback=app.toast.text
		await shot("01b-start-refused")
		app.clear_notice();await frames(4)
	await click_control(v.restart_button)
	var confirm:=app.modal.find_child("RestartConfirm",true,false) as Button
	if not require_(confirm!=null and confirm.is_visible_in_tree() and not confirm.disabled,"actual full level restart confirmation reachable"):return
	await shot("02-restart-confirm")
	await click_control(confirm);await frames(10)
	b=m.state.battle
	if not require_(b.phase=="prep" and b.wave==0 and b.food==7 and b.hp==10 and m.state.profile.coins==coins and app.m67_resource_hint.is_empty(),"actual restart restores legal first preparation, no extra currency, hint clears"):return
	opening.restarted={"food":b.food,"warehouse":b.hp,"wave":b.wave+1,"coins":m.state.profile.coins,"hint":app.main_view.hint.text}
	await shot("03-restarted")
	write_report(true);quit(0)
