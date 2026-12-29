extends RefCounted
## QA only. Uses real loaded windows, GUIs, normal roster, actual wallet and ordinary
## wall clock; no model edits, no injected enemy, health, seed, payout or completion.
const Seed := preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const Actions := preload("res://tests/m14_player_actions.gd")
static func snapshot(t)->Dictionary:
	var windows:Array=[]
	for w in [t.root]+t.root.find_children("*","Window",true,false):
		if is_instance_valid(w) and w.visible:windows.append({"title":w.title,"id":w.get_window_id(),"size":str(w.size)})
	var tracks:Array=[]
	for player in t.app.audio.music_players():
		if not is_instance_valid(player) or player.stream==null:continue
		tracks.append({"path":player.stream.resource_path,"db":player.volume_db,"active":player.playing and not player.stream_paused,"bus":player.bus,"seconds":player.get_playback_position()})
	var p:Dictionary=t.app.model.state.profile
	var volumes:Dictionary={}
	for k in t.app.model.state.settings:
		if "volume" in str(k) or "mute" in str(k):volumes[k]=t.app.model.state.settings[k]
	var bus:=AudioServer.get_bus_index("GardenGuardOutput")
	return {"id":t.host.current,"mode":t.app.model.state.mode,"windows":windows,"music":tracks,"paused":t.app.paused,"modal":t.app.modal_open,"wallet":p.coins,"wardrobe":p.cosmetics.duplicate(true),"volumes":volumes,"mix":{"bus_muted":AudioServer.is_bus_mute(bus) if bus>=0 else true,"audio_scope":t.app.audio.window_scope,"user_gain":t.app.audio.window_gain},"timers":t.root.find_children("*","Timer",true,false).size(),"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),"orphan_nodes":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),"memory":Performance.get_monitor(Performance.MEMORY_STATIC)}
static func button(t,node:Node,name_:String)->bool:
	var b:=node.find_child(name_,true,false) as Button
	if not t.require_(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"visible enabled player control "+name_):return false
	await t.click_control(b)
	return true
static func short_play(t)->void:
	var app=t.app
	if not await button(t,app.main_view,"ArcadeMenuButton"):return
	await t.frames(8)
	if not await button(t,app.arcade_hub,"Arcade_play_pea"):return
	await t.frames(12)
	if not t.require_(app.desktop_view.activity_open() and app.companion_window.visible,"actual minigame window, not just hub"):return
	var started:=Time.get_ticks_msec()
	var end:=started+18000
	var moves:=0;var catches:=0;var score:=0
	while Time.get_ticks_msec()<end and app.desktop_view.activity_open():
		var live:Dictionary=app.model.state.camp.activity
		if int(live.get("catches",0))>0:catches=live.catches;score=live.score;break
		if live.get("ready_for",1.0)<=0 and not live.get("ended",false):
			var best:Dictionary={}
			for seed in live.get("seeds",[]):
				if int(seed.kind)!=Seed.Kind.THORN and float(seed.y)<320 and (best.is_empty() or seed.y>best.y):best=seed
			if not best.is_empty():
				var pos:=Vector2(move_toward(float(live.pet_x),float(best.x),28),300)
				var ev:=InputEventMouseMotion.new();ev.position=pos;ev.global_position=pos
				app.companion_window.push_input(ev,true);moves+=1
				var want:int=Seed.required_color(int(best.kind))
				if want>=0 and want!=int(live.color):
					for down in [true,false]:
						var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=pos;e.global_position=pos;e.pressed=down
						app.companion_window.push_input(e,true)
		await t.frames(2)
	t.opening["actual_seed_input"]={"moves":moves,"catches":catches,"score":score,"elapsed_ms":Time.get_ticks_msec()-started}
	t.verify(moves>0 and catches>0 and score>0,"ordinary mouse input really caught a seed, without changing the minigame model")
	await Actions.mode_shot(t,"seed-catch")
	var toolbar=app.desktop_view.find_child("ArcadeToolbar",true,false)
	if not t.require_(is_instance_valid(toolbar),"actual minigame utility bar"):return
	if not await button(t,toolbar,"Exit"):return
	await t.frames(10)
	t.verify(app.arcade_hub_open and not app.desktop_view.activity_open(),"exit button returned to park and disposed the live minigame")
	app.close_arcade_hub();await t.frames(10)
static func sidebar_after(t,source:String)->void:
	await t.frames(5)
	var bar:=t.app.main_view.find_child("BattleSidebar",true,false) as Control
	if not t.require_(is_instance_valid(bar) and bar.is_visible_in_tree(),"visible main sidebar after "+source):return
	var rect:=bar.get_global_rect()
	var row:Dictionary={"sidebar":str(rect),"viewport":str(bar.get_viewport_rect()),"controls":{}}
	t.verify(rect.is_equal_approx(Rect2(990,90,266,540)),"logical sidebar frame unchanged after "+source)
	for key in ["BattleInfo","BattleFacilities"]:
		var part:=t.app.main_view.find_child(key,true,false) as Control
		if not t.require_(is_instance_valid(part) and part.is_visible_in_tree(),"visible "+key+" after "+source):return
		var r:=part.get_global_rect()
		row.controls[key]=str(r)
		t.verify(rect.grow(.51).encloses(r) and bar.get_viewport_rect().grow(.51).encloses(r),key+" visible hit region inside sidebar and viewport after "+source)
	t.opening.get_or_add("returned_sidebar",{})[source]=row
	await t.shot("sidebar-after-"+source)
static func stability(t)->void:
	var app=t.app
	var start:Dictionary=snapshot(t)
	await short_play(t)
	if not t.failures.is_empty():return
	await sidebar_after(t,"seed")
	var rounds:Array=[]
	for i in 3:
		var row:Dictionary={}
		for m in [["GardenModeButton","garden"],["PetModeButton","pet"]]:
			if not await button(t,app.main_view,m[0]):return
			await t.frames(14)
			t.verify(app.model.state.mode==m[1] and app.current_window().visible and app.current_window()!=null,"mode entered via navigation: "+str(m[1]))
			if i==0:await Actions.mode_shot(t,"warm-"+str(m[1]))
			row[m[1]]=snapshot(t)
			# Exact public callback for the OS tray command; not an OS-wide mouse or hotkey test.
			app.tray_action("main");await t.frames(10)
			if i==0 and m[1]=="garden":await sidebar_after(t,"garden")
		if not await button(t,app.main_view,"TalentButton"):return
		await t.frames(6)
		t.verify(app.modal_open and is_instance_valid(app.modal.find_child("TalentTree",true,false)),"talents loaded and clickable on return")
		app.close_modal();app.show_codex();await t.frames(6)
		t.verify(app.modal_open and is_instance_valid(app.modal.find_child("AdventureHandbook",true,false)),"actual handbook reopened")
		app.close_modal()
		if not await button(t,app.main_view,"CosmeticShopButton"):return
		for j in 120:
			if app.shop_open() and is_instance_valid(app.shop_view):break
			await t.frames(2)
		t.verify(app.shop_open(),"store reopened without buying anything")
		app.close_modal()
		if i==0:await sidebar_after(t,"shop")
		# Let genuine music crossfades settle; do not read an intermediate overlap as duplicate BGM.
		await t.create_timer(1.35).timeout
		row["returned"]=snapshot(t);rounds.append(row)
		var back:Dictionary=row.returned
		var audible:=0
		for track in back.music:
			if track.active and float(track.db)>-65.0:audible+=1
		t.verify(back.id=="G004" and back.mode=="main" and not back.paused and not back.modal and back.windows.size()==1,"ordinary player returned to single usable G004 main window")
		t.verify(audible==1 and not back.mix.bus_muted and float(back.mix.user_gain)>0,"one unmuted music source after natural crossfade")
		t.verify(not back.volumes.is_empty() and back.volumes==start.volumes,"existing user volume and mute choices unchanged by switching")
		t.verify(back.wardrobe==start.wardrobe,"paid costume persisted across transitions")
		if i>0:
			t.verify(back.wallet==rounds[0].returned.wallet,"no extra debit or payout from revisiting modes")
			t.verify(back.timers==rounds[0].returned.timers,"no multiplying Timer nodes after warmup")
	t.opening["mode_rounds"]=rounds
	await t.shot("returned-after-three-rounds")
static func switch_after_retry(t)->void:
	var app=t.app;var m=app.model
	var coins:int=m.state.profile.coins
	var prior:Dictionary=m.state.profile.cosmetics.duplicate(true)
	var b:Dictionary=m.state.battle
	var count:int=b.guardians.size()
	if b.food>=2:await t.recruit(app.main_view,m,"bigmouth")
	t.verify(b.guardians.size()>count,"actually recruited again after retry")
	app.clear_notice()
	if not await button(t,app.main_view,"BattleLevels"):return
	await t.frames(8)
	for i in 4:
		if t.host.current=="G002":break
		var choices:Array=["RestartConfirm","S72BeginDeployment","CampaignLevel_G002"]
		var pressed:=false
		for id:String in choices:
			var b2:=app.modal.find_child(id,true,false) as Button
			if b2 and b2.is_visible_in_tree() and not b2.disabled:
				await t.click_control(b2);pressed=true;break
		if not pressed:break
		await t.frames(8)
	for i in 100:
		if t.host.current=="G002" and not t.host.loading:break
		await t.frames(2)
	t.app=t.host.app
	if not t.require_(t.host.current=="G002" and not t.host.loading and t.app.model.state.battle.phase=="prep","changed to previously cleared level through ordinary selector after real loss and retry"):return
	t.verify(t.app.model.state.profile.coins==coins and t.app.model.state.profile.cosmetics==prior,"switching to replay neither re-awarded the victory nor erased the owned hat")
	await t.shot("replay-after-retry")
	Actions.keep_snapshot(t,"outgoing")
