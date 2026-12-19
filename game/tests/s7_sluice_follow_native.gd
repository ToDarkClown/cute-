extends "res://tests/s7_sluice_phase2_biome_native.gd"
# Isolated new fights only. Enter via real picker and play W1 to the authored switch.
const FORMATIONS := {
	"G211":[["longneck",6],["bigmouth",5],["mushroom",1],["longneck",0],["healer",7],["mushroom",8],["bigmouth",3],["longneck",9],["bell",11]],
	"G222":[["longneck",3],["bigmouth",10],["mushroom",2],["longneck",7],["healer",8],["mushroom",9],["bigmouth",5],["longneck",4],["bell",6]],
	"G292":[["longneck",2],["bigmouth",0],["mushroom",1],["longneck",11],["healer",8],["mushroom",7],["bigmouth",9],["longneck",10],["bell",4]]
}
const REV := {"G211":6,"G222":4,"G292":4,"G224":4}

func prepare_live(m,b:Dictionary,id:String)->void:
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]<0:m.farm(i)
	for pair in FORMATIONS[id]:m.place(pair[0],pair[1])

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
	await picture(id+"-prep")
	prepare_live(m,b,id)
	view.refresh();view.start.pressed.emit();app.paused=true
	ck(b.phase=="battle",id+" gate wave starts from real HUD")
	while b.phase=="battle" and b.tick<int(row.switch_tick)-51:m.tick()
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
			if coexist:break
	ck(m.Sluice.destination(b)==int(row.then) and post>0 and frozen_ok and min(sources[0],sources[1])>0,id+" two origins played, later enemies really diverted, committed enemies not rerouted")
	evidence[id+"-natural-traffic"]={"source_ticks":sources,"post_switch_enemy_ticks":post,"coexisted":coexist,"wave":int(b.wave)+1,"switch_tick":row.switch_tick}
	var large:Vector2i=root.size
	root.size=Vector2i(960,540);m.state.settings.large_text=true;m.state.settings.reduced_motion=true
	view.rebuild();view.refresh()
	await picture(id+"-switch")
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
	if "--frontline-only" not in args:
		for id in ["G211","G222","G292"]:await sample(id)
	await sample_outpost()
	finish()
