extends "res://tests/s7_sky_report_test.gd"
## Normal menu in an isolated profile, no trial metadata and no desktop input.
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const PROFILE := "user://test_garden_guard_s5"
const OLD_GEAR := {"power":5, "energy":38, "weapons":["missile","laser","chain","wing"]}

func make_legacy() -> bool:
	var model := Model.new()
	model.state.settings.erase("s5_tutorials")
	model.state.camp.sky_progress = {"cleared":2,"best_score":270}
	if not model.camp_goals.start_activity("play_sky"): return false
	if not Progress.select_stage(model.state.camp.activity,3,3,OLD_GEAR): return false
	var store := Store.new()
	store.folder = PROFILE
	return store.save(model.state)

func boot() -> void:
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(16)
	check(not app.store.blocked and not app.save_failure and app.store.folder==PROFILE,"isolated valid profile")
	check(app.boss_key.runner.is_empty() and app.typing_input.worker==null,"no desktop hooks")
	check(not get_meta("sky_card_trial",false),"no test switch")
	var compact := "compact" in OS.get_cmdline_user_args()
	app.model.state.settings.reduced_motion=compact
	app.model.state.settings.large_text=compact
	app.model.state.settings.arcade_scale=.6 if native and compact else 1.0 if native else .8
	app.refresh_text_size()
	if compact and native:
		# A reopening test deliberately exercises the minimum window rather
		# than the valid larger size remembered by the preceding real run.
		app.model.state.settings.arcade_window_sizes={}
		if app.small_mode(): app.resize_companion()
		await frames()

func locate() -> bool:
	for i in 24:
		win=app.companion_window
		view=app.desktop_view.find_child("RadishSky",true,false)
		if is_instance_valid(view): break
		await process_frame
	check(is_instance_valid(view) and is_instance_valid(win),"real portrait air activity")
	if not (is_instance_valid(view) and is_instance_valid(win)): return false
	if win.is_embedded(): win.position=Vector2i(16,16)
	view.set_process(false)
	check(win.content_scale_size==Progress.CANVAS,"same logical window")
	if native and "compact" in OS.get_cmdline_user_args():
		check(win.size==Vector2i(240,366),"native minimum portrait")
	return true

func open_selector() -> bool:
	if not app.arcade_hub.visible:
		if not click(app.main_view.get_node_or_null("ArcadeMenuButton")): return false
		await frames(8)
	if not click(app.arcade_hub.find_child("Arcade_play_sky",true,false)): return false
	return await locate()

func launch() -> Battle:
	if not click(view.find_child("SkyLaunch",true,false)): return null
	var live: Battle=app.model.camp_goals.sky_run
	check(live!=null and live.cards!=null and view.activity().phase=="flight","V3 opens on the regular launch path")
	if live!=null and view.activity().paused: view.toggle_pause()
	return live

func pointer(index: int) -> void:
	var p: Vector2=view.get_global_transform_with_canvas()*view.card_rect(index).get_center()
	var target:=win
	if target.is_embedded():
		p=Vector2(target.position)+target.get_final_transform()*p
		target=root
	var motion:=InputEventMouseMotion.new()
	motion.position=p; motion.global_position=p; motion.relative=Vector2.ONE
	target.push_input(motion,true)
	for down: bool in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=p; event.global_position=p; event.button_index=MOUSE_BUTTON_LEFT; event.pressed=down
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		target.push_input(event,true)

func phase_values(b: Battle) -> Array:
	return [b.clock,b.phase_time,b.economy_seconds,b.economy_credit,b.player,b.next_flight,b.hull,b.energy,
		b.pending.size(),b.enemies.live.size(),b.cards.offer.duplicate(),b.cards.picks.duplicate()]

func pick(b: Battle, index: int, tag: String) -> bool:
	var offer: Array=b.cards.offer.duplicate()
	check(offer.size()==3 and index>=0 and index<offer.size(),tag+": three legal choices")
	if offer.size()!=3 or index<0 or index>=offer.size(): return false
	view._process(.017)
	var before:=phase_values(b)
	for i in 25: view._process(.08)
	check(phase_values(b)==before,tag+": 2 seconds away does not progress clock or economy")
	if tag=="intro0":
		win.focus_exited.emit()
		pointer(index)
		check(view.activity().paused and phase_values(b)==before,tag+": lost focus blocks a selection")
		if not click(view.find_child("SkyPause",true,false)): return false
		check(not view.activity().paused and b.cards.offer==offer,tag+": explicitly resume, same unshuffled list")
	view._process(.017)
	pointer(index)
	pointer((index+1)%offer.size())
	if b.cards.picks.is_empty():
		check(false,tag+": regular window click did not select")
		return false
	check(b.cards.offer.is_empty() and b.cards.picks.back()==offer[index],tag+": one click matches one item")
	var active: Dictionary=view.activity()
	check(not b.choose_card(active.id,active.economy_attempt,b.cards.picks.size(),str(offer[(index+1)%offer.size()])),
		tag+": closed choice rejects a second submission")
	evidence[tag]={"offer":offer,"pick":offer[index],"live_seconds":b.economy_seconds}
	var stopped_at:=b.economy_seconds
	view._process(.025)
	check(not b.blocked() and b.economy_seconds>stopped_at,tag+": next real frame already flying")
	return not b.blocked()

func account() -> Dictionary:
	var m: RefCounted=app.model
	var who: Dictionary=m.state.profile
	var tower: Dictionary=m.state.battle
	return {"coins":int(who.coins),"rounds":int(who.arcade_completed),
		"stamp":int(who.economy.watermarks.get("arcade",0)),"progress":Progress.record(m.state.camp).duplicate(true),
		"tower":[tower.id,tower.phase,tower.food,tower.guardians.duplicate(true),who.cleared.duplicate(),who.growth_ranks.duplicate(true)]}

func shape(active: Dictionary, tag: String) -> void:
	for k in ["cards","offer","picks","shield","resume_left","briefing","intro","perks"]:
		check(not active.has(k),tag+": no stored "+k)
	for name in ["loadout","next_loadout"]:
		var gear: Dictionary=active.get(name,{})
		if gear.is_empty(): continue
		var keys:=gear.keys()
		keys.sort()
		check(keys==["energy","power","weapons"] and Progress.valid_gear(gear),tag+": original gear keys only")

func quoted(b: Battle, previous: Dictionary, win_stage: int) -> int:
	return int(previous.coins)+Progress.Registry.quote("play_sky",b.economy_credit,
		mini(int(b.economy_seconds*1000.0),Progress.Registry.MAX_ACTIVE_MS),win_stage,int(previous.progress.cleared))

func sample(b: Battle, length: int) -> void:
	var target:=b.player
	Driver.salt=1.0
	for i in length:
		if i%6==0: target=Driver.careful(b,target)
		if b.phase=="boss": b.use_super()
		b.advance(1.0/60.0,Vector2.ZERO,target)
		b.sounds.clear()
		if b.blocked() or b.phase in ["death","crash","won","lost"]: break
		if i%240==239:
			view.lesson(b,false)
			await frames(1)

func first() -> void:
	check(app.guide_enabled("main") and app.guide_enabled("sky"),"new user starts with both sections on")
	var before:=account()
	if not await open_selector(): return
	check(view.activity().phase=="select" and app.model.camp_goals.sky_run==null,"no simulation before launch")
	if not click(view.get_node_or_null("ArcadeToolbar/Exit")): return
	await frames(6)
	check(app.guide_enabled("sky") and account()==before,"selector exit does not consume first flight or pay")
	if not await open_selector(): return
	var b:=launch()
	if b==null or b.cards==null:return
	view._process(.03)
	check(b.clock>0 and b.cards.offer.is_empty() and view.lesson_id=="S01","first flight teaches movement without opening freeze")
	var offers:=0
	for i in 3:
		await sample(b,10500)
		if b.cards.offer.is_empty(): break
		if offers==0:
			check(b.cards.offer==["fan","beam","guard"],"three recognizable introductory builds")
			view._process(.017)
			await snap("first_pick")
		var want: String="beam" if offers==0 else "beam_pair"
		if not await pick(b,b.cards.offer.find(want),"intro%d"%offers): return
		offers+=1
	check(offers==2 and b.cards.picks==["beam","beam_pair"],"two intro offers build a coherent style")
	evidence["flight_1"]={"seed":b.route_seed,"time":b.clock,"phase":b.phase,"hull":b.hull,"hits":b.hits.duplicate(),"picks":b.cards.picks.duplicate()}
	check(b.phase=="death" and view.activity().phase=="flight","first stage won using scripted steering and real combat rules")
	if b.phase!="death":return
	var active: Dictionary=view.activity()
	view._process(.017)
	check(b.phase=="death" and active.phase=="clear" and view.find_child("SkyContinue",true,false)==null,"one settlement precedes animation")
	var after:=account()
	check(after.coins==quoted(b,before,1) and active.coins==after.coins-before.coins,"real wallet uses the unchanged price formula")
	check(after.stamp==before.stamp+1 and after.rounds==before.rounds+1 and after.tower==before.tower and after.progress.cleared==1,"once only and no tower edits")
	check(not Progress.settle(app.model,true,b.score,b.loadout(),b.economy_credit,int(b.economy_seconds*1000.0)) and account()==after,"second payment rejected")
	check(app.guide_seen("sky.done") and app.guide_enabled("main") and not app.guide_enabled("sky"),"only sky teaching retired")
	shape(active,"clear")
	var receipt: Dictionary=active.next_loadout.duplicate(true)
	for i in 58:view._process(.09)
	await inspect_report("clear")
	if not click(view.find_child("SkyContinue",true,false)):return
	b=app.model.camp_goals.sky_run
	if b==null:return
	check(account()==after and view.activity().stage==2,"continue neither pays nor alters tower")
	check(receipt.power > 1 and b.loadout()=={"power":1,"weapons":[],"energy":0} and b.cards.picks.is_empty() and b.cards.shield==0,"next launch resets actual prior gear")
	check(b.clock==0.0 and b.cards.offer.size()==3,"later sortie briefs before exposure")
	await snap("preflight")
	if not await pick(b,0,"stage2_brief"):return
	check(b.economy_seconds<.2 and b.clock<.2,"planned choice completed before live enemy exposure")
	check(view.lesson_id.is_empty() and not app.guide_enabled("sky"),"no repeat lesson")
	shape(view.activity(),"midflight")
	evidence["resume_contract"]={"stage":2,"account":after,"gear":view.activity().loadout.duplicate(true),"attempt":int(view.activity().economy_attempt)}

func reopened(legacy: bool, saved: Dictionary) -> void:
	var active: Dictionary=app.model.state.camp.activity
	var prior:=account()
	check(active.get("kind")=="play_sky" and active.get("phase")=="flight" and app.model.camp_goals.sky_run==null,"saved phase keeps replay source but no live perks")
	if active.get("kind")!="play_sky" or active.get("phase")!="flight": return
	if app.small_mode():
		if not await locate():return
	elif not await open_selector(): return
	check(not app.guide_enabled("sky") and not app.field_guide.visible,"old/reopened profile keeps tips quiet")
	if legacy:
		check(not app.guide_enabled("main") and app.model.state.settings.s5_tutorials.is_empty(),"missing old marker not activated")
		check(active.stage==3 and active.loadout==OLD_GEAR and prior.progress=={"cleared":2,"best_score":270},"legacy progress, high score and four gear types read")
	else:
		var disk_gear: Dictionary=active.loadout
		var prior_gear: Dictionary=saved.gear
		evidence["disk_gear"]=disk_gear.duplicate(true)
		check(int(active.stage)==int(saved.stage) and disk_gear==prior_gear and disk_gear.is_empty(),
			"restart reads stage and canonical stock-gear checkpoint")
		check(prior.coins==int(saved.account.coins) and prior.rounds==int(saved.account.rounds) and prior.stamp==int(saved.account.stamp),"no payment on process restart")
	shape(active,"disk")
	var b:=launch()
	if b==null or b.cards==null:return
	var expected_gear: Dictionary=OLD_GEAR if legacy else {"power":1,"energy":0,"weapons":[]}
	check(b.loadout()==expected_gear and b.cards.picks.is_empty() and b.cards.shield==0,"start has no stale combat modifiers")
	if not legacy: check(int(active.economy_attempt)==int(saved.attempt)+1,"fresh attempt after explicit relaunch")
	check(b.clock==0.0 and b.cards.offer.size()==3,"regular re-launch offers before live action")
	if b.cards.offer.size()!=3:return
	check(not b.choose_card(active.id,active.economy_attempt-1,1,str(b.cards.offer[0])),"older attempt cannot select")
	if not await pick(b,0,"restart_brief"):return
	check(view.lesson_id.is_empty(),"first-flight hints not replayed")
	await sample(b,11000)
	check(b.cards.issued==2 and b.cards.picks.size()==1 and not b.cards.offer.is_empty()
		and b.economy_seconds>0 and not b.cards.briefing,"one in-flight interruption after the opening plan")
	if b.cards.offer.is_empty():return
	view._process(.017)
	await snap("exit_during_only_live_pick")
	var expected:=quoted(b,prior,0)
	app.companion_window.close_requested.emit()
	await frames(8)
	check(app.model.camp_goals.sky_run==null and app.model.state.camp.activity.is_empty(),"window close disposes flight and pending options")
	var after:=account()
	check(after.coins==expected and after.rounds==prior.rounds+1 and after.stamp==prior.stamp+1,"close has one exactly quoted settlement")
	check(after.tower==prior.tower and after.progress.cleared==prior.progress.cleared,"no campaign or flight unlock on exit")
	evidence["closed"]=after

# The runner copies both bytes from the archived pre-card s7_sky_report_test;
# this is an actual save/result from earlier source, not a rewritten player save.
func historic_result() -> void:
	var prior:=account()
	var active: Dictionary=app.model.state.camp.activity
	check(prior.coins==7240 and prior.rounds==3 and prior.progress=={"best_score":3536,"cleared":1},"actual V2 wallet and records read")
	check(not app.guide_enabled("main") and not app.guide_enabled("sky"),"actual V2 account receives no added lessons")
	check(active.get("phase")=="lost" and active.get("coins")==147 and active.get("score")==1189,"actual V2 final report read")
	if active.get("phase")!="lost":return
	check(active.loadout.power==5 and active.loadout.weapons==OLD_GEAR.weapons,"old four-weapon snapshot stays readable")
	if app.small_mode():
		if not await locate():return
	elif not await open_selector():return
	await inspect_report("old_result")
	var plate := view.find_child("SkyReport",true,false)
	check(plate!=null and not plate.get_node("Equipment").text.begins_with("本关"),"no invented temporary perk statistics in an old report")
	check(account()==prior and app.model.camp_goals.sky_run==null,"reading past result does not settle again")
	if not click(view.find_child("SkyContinue",true,false)):return
	var retry: Battle=app.model.camp_goals.sky_run
	check(retry!=null and retry.cards!=null and retry.cards.picks.is_empty()
		and retry.loadout()=={"power":1,"energy":0,"weapons":[]},
		"real V2 loss restarts stock gear, just as its old report says")
	if retry==null or retry.cards==null:return
	check(retry.cards.offer.size()==3 and retry.clock==0.0 and not app.guide_enabled("sky"),"new choice before exposure without welcome replay")
	shape(view.activity(),"historic retry")
	check(account()==prior,"retry does not duplicate historical credit")
	evidence["old_account"]=prior

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	native=DisplayServer.get_name()!="headless"
	var path:=OS.get_user_data_dir().replace("\\","/").to_lower()
	if args.size()<3 or not "--test-user" in args or "--preview" in args or not ("/s5_s5_sky_v3_integration_test_" in path or "/v3_play_resume_" in path):
		quit(2)
		return
	report=args[0]
	var lane: String=args[1]
	if (lane in ["resume","history"])!=DirAccess.dir_exists_absolute(PROFILE) or lane not in ["fresh","legacy","resume","history"]:
		quit(3)
		return
	if lane=="legacy" and not make_legacy():
		quit(4)
		return
	var saved: Dictionary={}
	if lane=="resume":
		var data: Variant=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
		if not data is Dictionary or not data.cases.has("resume_contract") or not data.failures.is_empty():
			quit(5)
			return
		saved=data.cases.resume_contract
	await boot()
	if lane=="fresh":await first()
	elif lane=="history":await historic_result()
	else:await reopened(lane=="legacy",saved)
	check(app.flush_save() and not app.save_failure,"joined disk write")
	var file:=FileAccess.open(report,FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":checks,"failures":failures,"cases":evidence,"lane":lane},"\t"))
	file.close()
	print("SKY_V3_ENTRY ",lane," ",checks," tests ",failures)
	if lane=="fresh" and failures.is_empty():
		app.quit_game()
	else:
		app.audio.stop_all()
		app.queue_free()
		await frames()
		quit(int(not failures.is_empty()))
