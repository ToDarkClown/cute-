extends RefCounted
## Controlled native UI acceptance. No proof of a natural victory or human listening.
const M8Draft=preload("res://tests/m8_draft_rules.gd")
const Feedback=preload("res://tests/m11_unlock_feedback.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Tap=preload("res://tests/m11_audio_native_tap.gd")

static func live(t,empty:bool)->void:
	var m=t.app.model
	var app=t.app
	var battle:Dictionary=m.state.battle
	if not m.has_method("m11_active") or not m.m11_active() or battle.phase!="prep" or not battle.guardians.is_empty():
		t.verify(false,"new empty M11 map at first preparation");return
	if not empty:
		var legal:Array=Shop.free_ids(m)
		for cell in legal:
			var pad:int=int(m.m1_layout().cell_to_pad[cell])
			# Free randomly distant corners need not be able to attack. Use an
			# on-road approach within the actual future ordinary monster lane.
			var prospect:Dictionary={"actor":"bigmouth","id":-2,"pad":pad,"hp":1}
			if not M8Draft.lane_reach(m,prospect,0):continue
			if not m.place("bigmouth",pad):continue
			if battle.guardians.size()==2:break
		t.verify(battle.guardians.size()==2,"two legally bought real mouth defenders")
	var before_food:int=battle.food
	# Model opens the map in preparation for wave 1 with wave==0. Explicitly
	# stage the FIRST ACTUAL SIGNED intermission. No candidate, reward source,
	# trigger receipt, HP, gold or chosen route is fabricated by the fixture.
	var planned:Array=m.m9_packet.get("offer_waves",[])
	if planned.is_empty():
		t.verify(false,"signed campaign has a scheduled direction option");return
	var scheduled:=int(planned[0])
	var total:int=m.level().waves.size()
	if battle.phase!="prep" or scheduled!=1 or not battle.reward_queue.is_empty() or not m._evolution_wave(scheduled,total):
		t.verify(false,"clean first W1 intermission authorized by actual capacity and map schedule");return
	battle.wave=scheduled
	var legal_routes:Array=m.available_routes()
	if legal_routes.is_empty():
		t.verify(false,"no eligible routes at signed W%d intermission"%scheduled);return
	m._present()
	app.refresh_active_views()
	app.s4_menu.reward()
	await t.frames(8)
	var opts:Array=m.current_route_options()
	var route:=""
	for offer:String in opts:
		if empty or str(m.route_info(offer).actor)=="bigmouth":
			route=offer;break
	if route.is_empty() or route not in legal_routes or m._offer_source.is_empty() or not is_instance_valid(app.content_body):
		t.verify(false,"intermission offered an actual eligible actor direction: "+str(opts));return
	var choice:Button=app.content_body.find_child("EvolutionCard_"+route,true,false)
	if choice==null:t.verify(false,"true enabled clickable choice "+route);return
	var source:String=m._offer_source
	var node_count_before:=0
	var old=app.find_child("M11FreeDirectionFeedback",true,false)
	if old!=null:node_count_before=int(old.snapshot().events)
	app.s4_menu.select_evolution(route,source+"-stale")
	t.verify(int(old.snapshot().events) == node_count_before if old!=null else true,"stale choice produces no effects")
	await t.shot("M11-free-choice-before")
	var tap=Tap.new()
	var audio_source=app.find_child("M11FieldAudio",true,false)
	var tapped:bool=tap.start(audio_source)
	await t.click_control(choice)
	var effect=app.find_child("M11FreeDirectionFeedback",true,false)
	if effect==null:
		tap.close()
		t.verify(false,"production postcommit bridge created native visual");return
	var snap:Dictionary=effect.snapshot()
	t.verify(snap.active and snap.route==route and int(snap.events)==node_count_before+1,"one live visual after click")
	t.verify(snap.camp_only==empty,"camp fallback iff no deployed counterpart")
	if not empty:
		t.verify(snap.ids.size()==2 and snap.ids.has(battle.guardians[0].id) and snap.ids.has(battle.guardians[1].id),"all deployed counterparts simultaneously")
	var all_zero:=true
	for g:Dictionary in battle.guardians:
		all_zero=all_zero and m.tier(g.id)==0
	t.verify(int(battle.food)==before_food and all_zero,"free choice is not a four-grain stage payment")
	t.verify(snap.click_through,"overlay never consumes input")
	await t.shot("M11-free-choice-camp" if empty else "M11-free-choice-all")
	await t.create_timer(.30).timeout
	await t.shot("M11-free-choice-hold")
	app.s4_menu.select_evolution(route,source)
	t.verify(int(effect.snapshot().events)==node_count_before+1,"repeat pressed stale card never replays")
	var bank=app.find_child("M11FieldAudio",true,false)
	if bank==null:
		t.verify(false,"actual M11 audio bank connected")
	else:
		var audio:Dictionary=bank.snapshot()
		t.verify(bool(audio.loaded) and int(audio.clips)==31,"real PCM bank available")
		t.observations.append({"unlock_audio":audio,"sound_proof":"engine voice scheduling only, not loopback/human listening"})
	await t.create_timer(1.62).timeout
	if tapped:
		var meter:Dictionary=tap.finish(t.report_path.get_base_dir().path_join("M11-free-choice-sfx.wav"))
		t.observations.append({"m11_unlock_native_audio":meter})
		var muted:bool=bool(app.audio.call("playback_muted"))
		if not muted:
			t.verify(meter.saved and meter.active_stereo_samples>0 and meter.hard_clip_samples==0 and meter.discarded_frames==0,"native original unlock voice nonzero and not clipped")
		else:t.verify(meter.active_stereo_samples==0,"user-muted field stays silent")
	else:t.observations.append({"m11_unlock_native_audio":"not available, no device audio proof"})
	t.verify(not effect.snapshot().active and int(effect.snapshot().events)==node_count_before+1,"expires without extra choices")
	t.observations.append({"free_choice":{"source":source,"route":route,"ids":snap.ids,"before_food":before_food,"after_food":battle.food,"scheduled_wave":scheduled,"legal_options":opts,"scope":"explicitly staged actual signed first intermission; production candidate filtering, source, menu click and state transaction; NOT a natural W1 win"}})

static func geometry(t)->void:
	var board:Control=t.app.main_view.board
	var fx=Feedback.new()
	board.add_child(fx)
	await t.frames(1)
	var members:Array=[]
	for j in 3:
		for i in 8:
			var foot:=Vector2(65.+i*52.,55.+j*52.)
			members.append({"id":j*8+i,"foot":foot,"head":foot-Vector2(0.,26.)})
	fx.set_reserved([Rect2(0.,0.,100.,18.)])
	t.verify(fx.present("controlled-dense","bigmouth_bump",members,Vector2.ZERO),"control 24-actor first direction")
	t.verify(not fx.present("controlled-dense","bigmouth_bump",members,Vector2.ZERO) and not fx.present("other-key-same-route","bigmouth_bump",members,Vector2.ZERO),"event and route dedup guard")
	var boxes:Array=fx.snapshot().boxes
	var clip:=Rect2(Vector2.ZERO,board.size)
	var clear:=true
	for i in boxes.size():
		clear=clear and clip.encloses(boxes[i])
		for j in i:clear=clear and not boxes[i].intersects(boxes[j])
	t.verify(clear and boxes.size()==24,"24 dense text boxes stay in board and do not overlap")
	await t.create_timer(.21).timeout
	await t.shot("M11-free-geometry-controlled")
	fx.reset_feedback()
	t.verify(not fx.present("bad","not_a_route",[],Vector2.ZERO),"unknown route rejected")
	t.verify(fx.present("camp","healer_leaf",[],Vector2(22,22),true) and fx.snapshot().camp_only,"empty camp, near-edge, reduced motion")
	await t.create_timer(.12).timeout
	await t.shot("M11-free-camp-controlled")
	fx.queue_free()
	await t.frames(2)

static func run(t)->void:
	if DisplayServer.get_name()=="headless":t.verify(false,"real window required");return
	await live(t,"--m11-empty-unlock" in OS.get_cmdline_user_args())
	await geometry(t)
