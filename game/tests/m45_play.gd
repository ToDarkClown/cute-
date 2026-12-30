extends "res://tests/m32_play.gd"
const QInput=preload("res://tests/m45_input.gd")
func run()->void:
	var c:=QInput.read(self,"m45_play")
	if c.is_empty():push_error("使用 python -B -X utf8 tools/play_m45.py --legacy-test 选择冻结图");quit(2);return
	var m=QInput.model(c)
	if m==null:verify(false,"真实Q模型拒绝该版本");write_report(false);quit(1);return
	var args:=OS.get_cmdline_user_args();probe="--probe" in args
	var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout()
	m.update_achievements();m.state.profile.achievement_tips.clear()
	app=AppScene.instantiate();app.model=m;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	root.add_child(app);TrialUI.install(app);app.focused=true;Engine.max_fps=60
	root.size=Vector2i(1280,720);await frames(12);root.size=Vector2i(1280,720);await frames(4)
	root.title="守住萝卜田 · %s %s · %s | F9 选图 | 隔离试玩"%[c.id,lay.name,c.candidate_id]
	var keyboard:=MenuKey.new();keyboard.host=self;root.add_child(keyboard)
	opening={"sample":c.qid,"shortlist":c.id,"candidate_id":c.candidate_id,"source":m.m3_level_id(),"scenery":lay.scenery,"revision":lay.revision,"seed":b.seed,"region":app.main_view.m3c_region(),"seeds":c.seeds,"waves":m.level().waves.map(func(w):return w.spawns.size()),"queue_hash":JSON.stringify(m.wave_queue()).sha256_text(),"food":b.food,"free":lay.initial_free,"native":DisplayServer.get_name()!="headless","actual_switches":Array(args),"window":str(root.size)}
	verify(m.m3_free_army() and m.m2_fixed_formation() and app.main_view.m3c_enabled(),"Q真实B2/M3C/固定脚格/无限人数")
	verify(app.preview and not m.allow_campaign_defeat_rewards and b.phase=="prep" and b.wave==0 and not m.m3_level_id() in m.state.profile.cleared,"独立新档与实际备战")
	verify(m.campaign.wave_floor and QInput.Effective.approx_value(m.wave_queue(),QInput.effective.native.wave_spawns[0]),"实际开波前队列与签名关联的有效队列完全一致")
	write_report(false)
	if not probe:return
	var mode:=option_("--check=","world")
	var tests={"guard-size":"m45_v5_guard_size_probe","guard-fx":"m45_guard_fx_probe","large-treasure":"m45_large_treasure_probe","world":"m3c_world_probe","field":"m3c_field_probe","hunt":"m3c_hunt_probe","gate":"m3c_gate_probe","waves":"m32_wave_postcards"}
	if mode=="batch3":
		await preload("res://tests/m45_batch3_window.gd").run(self)
	elif mode=="special":
		var special_probes:Dictionary={"Q04":"res://tests/m45_q04_probe.gd","Q05":"res://tests/m45_q05_probe.gd","Q06":"res://tests/m45_q06_probe.gd","Q07":"res://tests/m45_q07_probe.gd","Q08":"res://tests/m45_q08_probe.gd"}
		var probe_name:String=special_probes.get(QInput.C.reference_key(str(c.qid)),"")
		if ResourceLoader.exists(probe_name):
			var fixture:Script=load(probe_name)
			if fixture!=null:await fixture.run(self)
			else:verify(false,"Special fixture failed to load")
		else:verify(false,"No special fixture for this candidate")
	elif mode in ["pressure18","pressure24"]:
		await preload("res://tests/m45_pressure_probe.gd").run(self,18 if mode=="pressure18" else 24)
	elif mode=="tour":await preload("res://tests/m45_ui_probe.gd").run(self)
	elif mode=="dense":await preload("res://tests/m45_ui_probe.gd").fight(self)
	elif not tests.has(mode):verify(false,"未知专项")
	else:
		var fixture=load("res://tests/"+str(tests[mode])+".gd")
		if fixture!=null:await fixture.run(self)
		else:verify(false,"专项未加载")
	write_report(true);quit(0 if failures.is_empty() else 1)
