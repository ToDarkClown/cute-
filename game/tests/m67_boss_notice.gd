extends "res://tests/m67_play.gd"
## Actual G025 native first/recall/imminent plaque collision and chronology.
## Uses a recorded ordinary-C winning plan with real ticks between captures;
## visual stress notices use the public notify path, not achievement grants.
const Policy=preload("res://tests/m32_test_policy.gd")
const Foot=preload("res://tests/m1_g134_gallery.gd")
const Rosters=preload("res://tests/m45_roster_trial.gd")
func must(ok:bool,label:String)->bool:
	verify(ok,label)
	if not ok:write_report(false);quit(1)
	return ok

func overlap_receipt(key:String,expect_natural:bool)->bool:
	var plaque=app.main_view.boss_alert
	if not is_instance_valid(plaque) or plaque.active_alert.is_empty() or not app.toast_back.visible or not app.toast.visible:return false
	var reserved:Rect2=plaque.get_global_transform_with_canvas()*Rect2(plaque._banner_rect())
	var toast_rect:Rect2=app.toast_back.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,app.toast_back.size)
	var ok:bool=app.notice_priority==1 and app.toast.text.begins_with("成就达成") and not reserved.grow(4.0).intersects(toast_rect)
	opening.collisions.append({"key":key,"wave":app.model.state.battle.wave+1,"source":"actual opening" if expect_natural else "visual coexistence stress via notify, no achievement grant",
		"alert":plaque.active_alert.duplicate(true),"toast":str(app.toast.text),"plaque_rect":str(reserved),"toast_rect":str(toast_rect),"history":plaque.alert_history.duplicate(true),"no_overlap":ok})
	return ok

func fold_and_recall(label:String,expected_history:int)->void:
	var plaque=app.main_view.boss_alert
	var entered:=Time.get_ticks_msec()
	var deadline:=entered+9000
	var clock_start:Dictionary=plaque.active_alert.duplicate(true)
	# _fold clears active_alert on one process frame; the original plaque's
	# next-frame else branch exposes recall_btn. Wait for both real states,
	# not a transient empty-alert frame. No call to _fold or altered timer.
	while Time.get_ticks_msec()<deadline and (not plaque.active_alert.is_empty() or not plaque.recall_btn.visible):
		await frames(3)
		plaque=app.main_view.boss_alert
	var state:Dictionary={"label":label,"elapsed_ms":Time.get_ticks_msec()-entered,"start":clock_start,"end":plaque.active_alert.duplicate(true),"visible_recall":plaque.recall_btn.is_visible_in_tree(),"history":plaque.alert_history.size(),"paused":app.paused,"modal":app.modal_open,"phase":app.model.state.battle.phase}
	if not opening.has("fold_clocks"):opening.fold_clocks=[]
	opening.fold_clocks.append(state)
	if not must(plaque.active_alert.is_empty() and plaque.recall_btn.is_visible_in_tree() and plaque.alert_history.size()==expected_history,label+" auto folds to actual recall button once: "+str(state)):return
	await shot(label+"-folded")
	await click_control(plaque.recall_btn)
	await frames(4)
	app.notify("成就达成 · 预警共存复验")
	await frames(2)
	if not must(plaque.active_alert.get("recalled",false) and plaque.alert_history.size()==expected_history and overlap_receipt(label+"-recalled",false),label+" actual recall displays unobscured alert with intact toast"):return
	await shot(label+"-recalled")

func genuine_waves_to_boss(m,strategy:Dictionary)->bool:
	var v=app.main_view
	var b:Dictionary=m.state.battle
	var boss_wave:int=int(m.held_candidate.goal.special.boss_wave)
	var plays:Array=strategy.placements
	var wave_records:Array=[]
	# No advancing the wave counter, HP injection or spawning a boss. This
	# replays the same documented normal-grain opening through W4 at accelerated
	# engine ticks. Native rendering resumes before the real W5 warning.
	app.set_process(false);app.paused=false
	if m.tool_open("store_bolt") and m.tool_open("whistle_focus"):m.equip_tools(["whistle_focus","store_bolt"])
	elif m.tool_open("whistle_focus") and m.tool_open("radish_aid"):m.equip_tools(["whistle_focus","radish_aid"])
	for wi:int in range(boss_wave-1):
		if b.phase!="prep" or b.wave!=wi:return false
		var ledger:Dictionary={"wave":wi+1,"opening":int(b.food),"actions":[],"begin_hp":b.hp}
		Policy.tend(m,wi,"boss_focus",ledger.actions)
		for row:Array in plays:
			if int(row[0])!=wi+1:continue
			var actor:String=row[1];var cell:int=int(row[2]);var pad:int=m.m1_layout().cell_to_pad.get(cell,-1)
			if pad<0 or not m.placement_error(actor,pad).is_empty():return false
			var before:int=b.food
			if not m.place(actor,pad):return false
			ledger.actions.append(["recruit",actor,cell,before-int(b.food)])
		if not m.start_wave():return false
		var tick:=0
		while b.phase=="battle" and tick<8000:
			if m.order=="" and tick%35==0:
				for box:String in ["box","hay","vault"]:
					if m.left.get(box,0)>0 and m.command_box(b.id,b.wave,box):break
			if tick%12==0 and m.active_skill_ready_to_pay() and "whistle_focus" in b.tools:
				var mark:Dictionary={};var progress:=0.4
				for e:Dictionary in b.enemies:
					var at:float=float(e.distance)/maxf(1.0,m.path_length(int(e.lane)))
					if at>progress and m.targetable(e):progress=at;mark=e
				if not mark.is_empty():
					var before:int=b.food
					if m.use_tool("whistle_focus",m.enemy_position(mark),mark.id):ledger.actions.append(["tool","whistle_focus",tick,before-int(b.food)])
			m.events.clear();m.tick();tick+=1
		if tick>=8000 or b.phase=="defeat":return false
		while b.phase=="reward":
			var source:String=b.reward_queue[0].source
			var rewards:Array=strategy.waves[wi].rewards
			var chosen:=""
			for row:Array in rewards:
				if str(row[1]) in b.candidates:chosen=str(row[1]);break
			if chosen=="" or not m.choose_upgrade(chosen,source):return false
			ledger.actions.append(["card",chosen])
		b=m.state.battle
		ledger.after_hp=b.hp;ledger.closing=b.food;ledger.ticks=tick
		wave_records.append(ledger)
		v.rebuild();v.sync_actors();await frames(1)
	opening.real_waves=wave_records
	app.set_process(true);app.paused=false
	v.rebuild();v.sync_actors();await frames(12)
	return b.wave+1==boss_wave and b.phase=="prep"

func run()->void:
	var c:=MInput.read(self,"m67_boss_notice")
	if c.is_empty() or c.get("id")!="G025" or DisplayServer.get_name()=="headless":quit(2);return
	var sf:String=report_path.get_base_dir()+"/strategy.json"
	var want_sha:=option_("--strategy-sha=","")
	if want_sha.length()!=64 or FileAccess.get_sha256(sf)!=want_sha:quit(2);return
	var strategy:Variant=JSON.parse_string(FileAccess.get_file_as_string(sf))
	if not strategy is Dictionary or strategy.get("candidate_id")!=c.candidate_id or strategy.get("effective_id")!=MInput.effective.effective_id:quit(2);return
	var m=MInput.model(c)
	if m==null:quit(2);return
	checkpoint_file=report_path.get_base_dir()+"/progress.json"
	opening={"id":c.id,"candidate_id":c.candidate_id,"effective_id":MInput.effective.effective_id,"collisions":[],"strategy_origin":strategy.get("origin",""),"proof":"actual separate UI clock and normal-C waves, not human play"}
	app=preload("res://tests/m67_app.gd").new()
	app.model=m;app.campaign_host=self;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	app.m67_plan=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_plan.json")).maps
	root.add_child(app);TrialUI.install(app);app.focused=true;Engine.max_fps=60
	root.size=Vector2i(1280,720);await frames(12)
	var plaque=app.main_view.boss_alert
	if not must(is_instance_valid(plaque) and plaque.alert_history.size()==1 and plaque.active_alert.get("key","")=="first","one actual first-prep alert"):return
	# Natural achievement is expected in the G025 signed quick opening; no
	# artificial state is used for this first receipt.
	if not must(overlap_receipt("01-first",true),"opening actual achievement and alert do not overlap"):return
	await shot("01-first")
	await fold_and_recall("02-first",1)
	if not failures.is_empty():return
	app.clear_notice()
	if not must(await genuine_waves_to_boss(m,strategy),"four normal-budget real waves reached W5"):return
	plaque=app.main_view.boss_alert
	if not must(plaque.alert_history.size()==2 and plaque.active_alert.get("key","")=="imminent","actual W5 prep auto alert second time"):return
	app.notify("成就达成 · 预警共存复验")
	await frames(4)
	if not must(overlap_receipt("03-imminent",false),"W5 automatic warning remains readable with achievement"):return
	await shot("03-imminent")
	await fold_and_recall("04-imminent",2)
	if not failures.is_empty():return
	opening.alert_events=plaque.alert_history.duplicate(true)
	if not must(m.start_wave(),"signed boss wave starts"):return
	app.paused=true
	var b:Dictionary=m.state.battle
	for i in 2500:
		if b.phase!="battle":break
		m.tick()
		if b.enemies.any(func(e):return e.get("boss",{}).has("warning")):
			app.main_view.sync_actors()
			await frames(3)
			await shot("05-live-windup")
			opening.windup_tick=b.tick
			break
	verify(opening.has("windup_tick"),"actual warned pattern")
	write_report(true);quit(0)
