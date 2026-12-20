extends "res://tests/s7_sluice_phase2_biome_native.gd"
# Isolated new fights only. Enter via real picker and play W1 to the authored switch.
const FORMATIONS := {
	"G211":[["longneck",9],["bigmouth",8],["mushroom",2],["longneck",6],["healer",10],["mushroom",3],["bigmouth",1],["longneck",11],["bell",7]],
	"G222":[["longneck",4],["bigmouth",11],["mushroom",7],["longneck",8],["healer",9],["mushroom",10],["bigmouth",3],["longneck",6],["bell",5]],
	"G292":[["mushroom",4],["bigmouth",2],["longneck",1],["mushroom",5],["healer",6],["longneck",0],["bigmouth",7],["healer",8],["mushroom",10]]
}
const REV := {"G211":7,"G222":5,"G292":5,"G224":4}

var isolated_profile:Dictionary={}

func prepare_live(m,b:Dictionary,id:String)->void:
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]<0:m.farm(i)
	for pair in FORMATIONS[id]:
		if m.GrainPads.blocked(b,pair[1]):m.GrainPads.buy(m,pair[1])
		m.place(pair[0],pair[1])

func advance_to_switch_wave(m,b:Dictionary,id:String,target:int)->bool:
	var view=app.main_view
	var loops:=0
	while not (b.phase=="prep" and int(b.wave)==target) and loops<7000:
		loops+=1
		match b.phase:
			"prep":
				prepare_live(m,b,id)
				if b.wave==0:
					view.refresh();view.start.pressed.emit();app.paused=true
					ck(b.phase=="battle",id+" authored W1 starts from its real button")
					if b.phase!="battle":break
				elif not m.start_wave():break
			"battle":m.tick()
			"reward":
				if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
			_:break
		if loops%400==0:await process_frame
	return b.phase=="prep" and int(b.wave)==target

func sample(id:String)->void:
	if not isolated_profile.is_empty():app.model.state.profile=isolated_profile.duplicate(true)
	if id in ["G211","G222"]:
		# Purchases must not depend on whether the previous native panel left a battle active.
		var budget_model=preload("res://scripts/garden_guard/s5_model.gd").new()
		var pred:Array=budget_model.campaign.predecessors(id)
		budget_model.state.profile.cleared.assign(pred)
		budget_model.install_campaign_recruits(budget_model.state.profile)
		var witness:Dictionary=preload("res://scripts/garden_guard/s7_growth_profiles.gd").install(budget_model,"C",pred.size(),[])
		app.model.state.profile=budget_model.state.profile.duplicate(true)
		evidence[id+"-budget"]={"spent":witness.spent,"budget":witness.budget}
		ck(int(witness.spent)>0 and int(witness.spent)<=int(witness.budget),id+" same normal-growth budget as the model qualification")
	if id=="G292":
		var purchased:Dictionary=preload("res://scripts/garden_guard/s7_growth_profiles.gd").install(app.model,"D",291,[])
		ck(int(purchased.spent)>0 and int(purchased.spent)<=int(purchased.budget),id+" legal late campaign purchases in isolated new profile")
	if not await enter(id):ck(false,id+" native level selection");return
	var m=app.model
	var b:Dictionary=m.state.battle
	var view=app.main_view
	ck(m.Sluice.automatic(b) and m.Sluice.valid_level(b.balance_level,b.balance_level.recipe.variants[0].paths)
		and int(b.balance_level.content_revision)==int(REV[id]),id+" installed level validated by real entry")
	if not m.Sluice.automatic(b):return
	var expected: String={"G211":"region-01","G222":"region-03","G292":"region-05"}[id]
	ck(SceneTheme.region_for_level(m.campaign,id)==expected,id+" original effective biome")
	var song: String={"G211":app.audio.MAIN_STORY_MUSIC,"G222":app.audio.AUTUMN_MUSIC,"G292":app.audio.SNOW_MUSIC}[id]
	app.audio.select_campaign_music(m)
	ck(app.audio.main_story_music.stream!=null and app.audio.main_story_music.stream.resource_path==song,id+" original music resource")
	var wi:=0
	for i in b.balance_level.sluice_waves.size():
		if b.balance_level.sluice_waves[i].has("switch_tick"):wi=i
	var reached:=await advance_to_switch_wave(m,b,id,wi)
	ck(reached,id+" play from first wave to authored gate switch wave without fixtures")
	if not reached:app.paused=false;return
	view.refresh();await frames(3)
	var row:Dictionary=m.Sluice.schedule(b)
	var labels:Array=m.Sluice.titles(b)
	ck(view.sluice_status.is_visible_in_tree() and view.sluice_status.mouse_filter==Control.MOUSE_FILTER_IGNORE and labels[int(row.open)] in view.sluice_status.text and labels[int(row.then)] in view.sluice_status.text,id+" both routes shown during preparation")
	if id=="G292":
		check_g292_forecast_clear(view,m,b,"prep")
	await picture(id+"-prep")
	prepare_live(m,b,id)
	view.refresh();view.start.pressed.emit();app.paused=true
	ck(b.phase=="battle",id+" gate wave starts from real HUD")
	# Seen-at-entry and seen-beyond-the-fork are separate: a strong bank can
	# kill an arrival before the fork. A first post-switch enemy is not proof
	# that all slower entrances had time to reach the dam.
	var entered:=[{},{}]
	while b.phase=="battle" and b.tick<int(row.switch_tick)-51:
		m.tick()
		for e in b.enemies:
			entered[int(e.lane)%2][int(e.id)]=true
	view.refresh()
	ck(m.Sluice.upcoming(b) and labels[int(row.then)] in view.sluice_status.text,id+" read-only destination warning about 2.5 seconds early")
	var sources:=[0,0]
	var old:={}
	var post:=0
	var frozen_ok:=true
	var coexist:=false
	while b.phase=="battle" and b.tick<int(row.switch_tick)+300:
		m.tick()
		var now_new:=0
		var now_prior:=0
		for enemy in b.enemies:
			entered[int(enemy.lane)%2][int(enemy.id)]=true
			if not enemy.sluice_committed:continue
			var lane:=int(enemy.lane)
			if old.has(enemy.id) and int(old[enemy.id])!=lane:frozen_ok=false
			old[enemy.id]=lane
			sources[lane%2]+=1
			if floori(lane/2.0)==int(row.then):now_new+=1
			else:now_prior+=1
		if now_new>0:
			post+=now_new
			coexist=coexist or now_prior>0
			if coexist and not entered[0].is_empty() and not entered[1].is_empty():break
	ck(not entered[0].is_empty() and not entered[1].is_empty(),id+" both map entrances spawned distinct actual enemies")
	ck(m.Sluice.destination(b)==int(row.then) and post>0 and frozen_ok and coexist,id+" switch redirected later arrivals while old committed enemies continued in the same scene")
	evidence[id+"-natural-traffic"]={"entry_units":[entered[0].size(),entered[1].size()],"source_ticks":sources,"post_switch_enemy_ticks":post,"coexisted":coexist,"wave":int(b.wave)+1,"switch_tick":row.switch_tick}
	var large:Vector2i=root.size
	root.size=Vector2i(960,540);m.state.settings.large_text=true;m.state.settings.reduced_motion=true
	view.rebuild();view.refresh()
	await picture(id+"-switch")
	if id=="G292":
		check_g292_forecast_clear(view,m,b,"compact")
	ck(root.size==Vector2i(960,540) and labels[int(row.then)] in view.sluice_status.text,id+" new route remains visible in compact client")
	root.size=large;m.state.settings.large_text=false;m.state.settings.reduced_motion=false
	view.restart_button.pressed.emit();await frames(4)
	var yes:=app.modal.find_child("RestartConfirm",true,false) as Button
	ck(is_instance_valid(yes),id+" actual restart opens confirmation")
	if is_instance_valid(yes):
		yes.pressed.emit();await frames(5)
		var fresh:Dictionary=m.state.battle
		ck(fresh.level==id and fresh.phase=="prep" and int(fresh.wave)==0 and m.Sluice.automatic(fresh),id+" restart returns to first prep as an automatic gate stage")
	app.paused=false

func check_g292_forecast_clear(view,m,b:Dictionary,stage_name:String)->void:
	var forecast:Rect2=view.throw_preview.get_rect()
	var clean:=true
	for i in b.route.pads.size():
		var p:Vector2=m.pad_position(i)
		if forecast.intersects(Rect2(p-Vector2(30,55),Vector2(60,65))):clean=false
	ck(view.throw_preview.is_visible_in_tree() and clean and forecast.position==Vector2(430,345),"G292 ranged preview fits the neutral yard without covering a bank guardian "+stage_name)
	evidence["G292-forecast-"+stage_name]={"button_rect":str(forecast),"window":str(root.size),"pads_checked":b.route.pads.size()}
func sample_outpost()->void:
	var id:="G224"
	if not await enter(id):ck(false,id+" native level selection");return
	var m=app.model
	var view=app.main_view
	var b:Dictionary=m.state.battle
	var s:Dictionary=b.get("outpost",{})
	view.refresh();view.sync_actors();await frames(3)
	var actor=view.actor_layer.get_node_or_null("FrontlineScout")
	ck(int(b.balance_level.content_revision)==int(REV[id]) and not s.is_empty() and int(s.hp)==154 and int(s.lane)==0,id+" genuine initial frontline defender")
	ck(is_instance_valid(actor) and actor.is_visible_in_tree() and actor.attack!=null and actor.attack.resource_path.ends_with("dusk_attack.png"),id+" current on-route defender visible with approved atlas")
	if s.is_empty() or not is_instance_valid(actor):return
	var rear:=0
	for i in b.route.pads.size():
		if m.pad_position(i).x>m.pad_position(rear).x:rear=i
	ck(m.place("bigmouth",rear),id+" regular warehouse guard placed behind outpost")
	await outpost_picture(id+"-prep",actor)
	view.start.pressed.emit();app.paused=true
	ck(b.phase=="battle",id+" normal player control starts wave")
	for i in 750:
		if b.phase!="battle" or int(s.landed)>0:break
		m.tick()
	ck(int(s.landed)>0,id+" guardian hits an actual first-wave enemy")
	if int(s.landed)>0:await outpost_picture(id+"-first-hit",actor)
	app.paused=false

func outpost_picture(label:String,actor:Node)->void:
	app.main_view.refresh();app.main_view.sync_actors();await frames(3)
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	ck(img.save_png(path.path_join(label+".png"))==OK,"native snapshot "+label)
	var b:Dictionary=app.model.state.battle
	evidence[label]={"window":root.size,"tick":b.tick,"ward_hp":b.outpost.hp,"landed":b.outpost.landed,"visible":actor.is_visible_in_tree()}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()=="headless":quit(2);return
	path=args[0].get_base_dir();app=AppScene.instantiate();root.add_child(app)
	var end:=Time.get_ticks_msec()+18000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<end:await process_frame
	if app.main_view==null:ck(false,"game opens");finish();return
	app.close_modal()
	var m=app.model
	for j in range(1,292):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	isolated_profile=m.state.profile.duplicate(true)
	if "--layout-pair-only" in args:
		for id in ["G211","G222"]:await sample(id)
	elif "--g292-only" in args:
		await sample("G292")
	else:
		if "--frontline-only" not in args:
			for id in ["G211","G222","G292"]:await sample(id)
		await sample_outpost()
	finish()
