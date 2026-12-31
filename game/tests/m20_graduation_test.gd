extends "res://tests/m15_player_journey.gd"
## FORCED prior progress + end-of-final-wave boundary, not a natural 300-map clear.
## The formal result transition, A/B save, UI and replay are not mocked.
const Source20=preload("res://tests/m20_formal_source.gd")
const Nav20=preload("res://scripts/garden_guard/m19/collection_navigation.gd")
const Show20=preload("res://scripts/garden_guard/m20/graduation_show.gd")
var shots:Array[String]=[]
var detail:Dictionary={}
var emits:=0
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_absolute_path() or args[1]!="--test-user":quit(2);return
	var base:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(key).replace("\\","/").simplify_path().to_lower()
		if d.get_file()!=key.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m20_graduation_test_") or (base!="" and d.get_base_dir()!=base):quit(2);return
		base=d.get_base_dir()
	if ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/").nocasecmp_to(OS.get_environment("APPDATA").replace("\\","/").path_join("GardenGuard"))!=0:quit(2);return
	report_path=args[0]
	# The external runner supplies an isolated, previously-accepted QA fixture.
	# Never click consent or read/copy the player's receipt.
	if not FileAccess.file_exists("user://audio_terms.sha256"):push_error("M20 graduation QA requires isolated previous-acceptance fixture");quit(2);return
	call_deferred("run")
func write_report(ok:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"complete":ok,"host":opening,"scope":"Controlled prior G001-299 clear IDs; forced G300 end-of-final-wave boundary; real formal result/settle/save and modal replay. No claim of natural G300 win or human QA.","checks":observations,"failures":failures,"shots":shots,"observed":detail},"  "))
func source_capture(tag:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var fp:=report_path.get_base_dir().path_join(tag+".png")
	verify(root.get_texture().get_image().save_png(fp)==OK,"native capture "+tag);shots.append(fp.get_file())
func view_node(tag:String)->Node:
	return app.active_box.find_child(tag,true,false) if is_instance_valid(app.active_box) else null
func escape_real()->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=KEY_ESCAPE;e.physical_keycode=KEY_ESCAPE;e.pressed=down
		root.push_input(e,true);await process_frame
	await frames(3)
func press_item(tag:String)->bool:
	var btn:=view_node(tag) as Button
	if not require_(btn!=null and btn.is_visible_in_tree(),"live button "+tag):return false
	if is_instance_valid(app.content_scroll) and app.content_scroll.is_ancestor_of(btn):
		app.content_scroll.ensure_control_visible(btn);await frames(3)
	await click_control(btn)
	return true
func observe_game()->void:
	var m=app.model
	detail["G001_source"]=Source20.inspect(host,app)
	if not require_(detail.G001_source.ok,"verified live G001 source before any controlled setup"):return
	var stage:Dictionary=m.m19_honor_snapshot()
	if not require_(stage.graduation.cleared==0 and not stage.graduation.earned and not Show20.present(app,app.close_modal,true),"no unearned screening or fabricated progress"):return
	for n in range(1,300):
		var gid:="G%03d"%n
		if gid not in m.state.profile.cleared:m.state.profile.cleared.append(gid)
		m.unlock_clear(gid)
	m.state.settings.tutorial=false
	if not require_(host.travel("G300"),"real formal travel to unlocked G300 using seeded prior progress"):return
	await host.campaign_ready
	app=host.app;m=app.model
	if not require_(host.current=="G300" and m.m1_active() and m.m12_active() and m.m19_honor_snapshot().graduation.cleared==299,"G300 real current map, 299 clear receipts before final"):return
	detail.merge({"model":m.get_script().resource_path,"art":app.art.get_script().resource_path,"renderer":app.main_view.get_script().resource_path,"gid":host.current})
	detail["G300_source"]=Source20.inspect(host,app)
	if not require_(detail.G300_source.ok and detail.G300_source.gid=="G300","verified G300 source before end-of-wave control"):return
	m.graduation_committed.connect(func(_run_id):emits+=1)
	app.close_modal()
	var b:Dictionary=m.state.battle
	var initial_coins:int=m.state.profile.coins
	# Inject a failed storage callback before the valid final-wave transition.
	# No replacement save on failure, no celebration allowed before durable pay.
	var persist:Callable=m.economy_persist
	var original_profile:Dictionary=m.state.profile.duplicate(true)
	b.phase="victory";m.economy_persist=func()->bool:return false
	var failed:bool=not m.settle()
	m.economy_persist=persist;b=m.state.battle;b.phase="prep"
	if not require_(failed and emits==0 and m.state.profile==original_profile and not m.m19_honor_snapshot().graduation.earned,"failed write rolls back victory, no new reward or graduation event"):return
	var n_waves:int=m.level().waves.size()
	# No boss/treasure discovery is minted: jump to the already-cleared end
	# of its final scheduled wave; use the actual formal wave/settle functions.
	b.wave=n_waves-1;b.phase="battle"
	m.finish_wave()
	if not require_(b.phase=="victory" and b.id in m.state.profile.settled and "G300" in m.state.profile.cleared,"real last-wave transition commits G300 victory"):return
	if not require_(emits==1 and m.m19_honor_snapshot().graduation.earned,"graduation transition occurs once after commit"):return
	var total:int=m.state.profile.coins
	var receipt:Dictionary=b.m14_reward_receipt.duplicate(true)
	verify(total-initial_coins==int(receipt.applied),"sole currency change is the existing victory receipt")
	var profile:Dictionary=m.state.profile.duplicate(true)
	var state_keys:Array=profile.keys()
	var profile_sample_ms:=Time.get_ticks_msec()
	detail.merge({"wave_count":n_waves,"initial_wallet":initial_coins,"post_wallet":total,"receipt":receipt,"graduation":m.m19_honor_snapshot().graduation})
	verify(not m.settle() and emits==1 and m.state.profile==profile,"duplicate settlement rejected, no duplicate honor/economy")
	app.show_result()
	# M21: the same live positive float must finish (not be hidden or killed)
	# before a photograph is allowed. Seven arbitrary frames checked the old bug.
	var seen_float:=false;var collision:=false;var gold_capture:=false
	var settle_start:=Time.get_ticks_msec();var deadline:=settle_start+35000
	var seen_amounts:Array[String]=[]
	var handoff_trace:Array=[]
	var next_trace:=0
	var show=view_node("M20GraduationPostcard")
	while not is_instance_valid(show) and Time.get_ticks_msec()<deadline:
		if Time.get_ticks_msec()-settle_start>=next_trace:
			handoff_trace.append({"ms":Time.get_ticks_msec()-settle_start,"queued":host._graduation_run,"seen_result":host._graduation_result_seen,"host_process":host.is_processing(),"scheduled":host.scheduled,"mode":app.model.state.mode,"window":app.current_window().mode,"minimized":app.minimized_to_tray,"small":app.small_mode(),"result":view_node("ResultLevels")!=null,"modal":app.modal_open,"active_badges":app.resource_badges.get_child_count(),"notice_priority":app.notice_priority,"notice_seconds":app.toast_time,"wallet":m.state.profile.coins,"observer":app.observed_coins,"observer_profile_current":is_same(app.observed_profile,m.state.profile)})
			next_trace+=1000
		for node in app.resource_badges.get_children():
			var val:Label=node.get_node_or_null("Value")
			if val!=null and val.text.begins_with("获得金币"):
				seen_float=true
				if val.text not in seen_amounts:seen_amounts.append(val.text)
				if not gold_capture and node.modulate.a>.92:
					await source_capture("graduation-committed-payout");gold_capture=true
		await frames(1);show=view_node("M20GraduationPostcard")
		if is_instance_valid(show) and app.resource_badges.get_child_count()>0:collision=true
	detail["M21_handoff"]={"trace":handoff_trace,"gold_texts":seen_amounts,"observed_float":seen_float,"float_in_first_photo_frame":collision,"receipt_already_committed":str(b.id) in m.state.profile.settled,"real_ms_to_photo":Time.get_ticks_msec()-settle_start}
	if not require_(is_instance_valid(show),"committed result triggers real automatic show"):return
	verify(not collision and app.resource_badges.get_child_count()==0,"real rendered badge lifetime completed before photograph, no gold overlay")
	verify(seen_float and seen_amounts.size()==1,"one distinct visible gold amount on real result before ceremony")
	verify(show.emblems.size()==6 and show.companions.size()==8 and not show.companions.has(null) and show.trophy!=null,"six earned regional stamps, eight real portraits, original trophy")
	verify(show.companions[0]==app.art.portrait("bigmouth"),"approved current Corgi portrait from formal provider")
	await source_capture("graduation-entrance")
	var mid_limit:=Time.get_ticks_msec()+3500
	while Time.get_ticks_msec()<mid_limit and float(show.reveal)<.42:await frames(1)
	detail["mid_motion_fraction"]=float(show.reveal)
	await source_capture("graduation-golden-leaves")
	var until:=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<until and show.animation.is_running():await frames(2)
	detail["end_motion"]={"fraction":float(show.reveal),"still_running":show.animation.is_running()}
	verify(float(show.reveal)>=.999 and not show.animation.is_running(),"brief reveal finishes and stops")
	await source_capture("graduation-group")
	var rr:Rect2=show.get_global_rect()
	var vv:Rect2=app.active_box.get_global_rect()
	verify(rr.size.x>200 and rr.size.y>=200 and vv.grow(1).encloses(rr),"native postcard fits active sheet")
	if not await press_item("M20GraduationReturn"):return
	verify(view_node("ResultLevels")!=null and view_node("M20GraduationPostcard")==null,"dismiss returns to actual committed results")
	app.show_result();await frames(4)
	verify(view_node("M20GraduationPostcard")==null and emits==1,"reopening result does not autoplay")
	m.state.settings.reduced_motion=true
	Nav20.open_honors(app,app.show_result,{"tab_id":"graduation"})
	await frames(6)
	if not await press_item("M20GraduationReplay"):return
	show=view_node("M20GraduationPostcard")
	if not require_(is_instance_valid(show) and float(show.reveal)==1 and show.animation==null,"real replay input; reduced motion opens complete still without Tween"):return
	await source_capture("graduation-replay-still")
	await escape_real()
	var book=view_node("M19HonorBook")
	verify(is_instance_valid(book) and book.tab_id=="graduation","ESC restores graduation bookmark")
	# M21 permits precisely elapsed_ms to tick while a mainline result/book is open.
	# Keep the exact legacy assertion when absent, and validate the timer itself
	# against real elapsed time. No economic, entitlement, or extra field ignored.
	var observed:Dictionary=m.state.profile.duplicate(true)
	var before_readonly:Dictionary=profile.duplicate(true)
	if profile.has("m21_online_gift"):
		var new_state:Dictionary=observed.get("m21_online_gift",{}).duplicate(true)
		var old_state:Dictionary=before_readonly["m21_online_gift"].duplicate(true)
		var a:int=old_state.get("elapsed_ms",-1)
		var z:int=new_state.get("elapsed_ms",-1)
		var wall:=Time.get_ticks_msec()-profile_sample_ms
		var expected_growth:=mini(wall,300000-a)
		verify(a>=0 and z>=a and z<=300000 and absi(z-a-expected_growth)<800,"only real, bounded online gift elapsed time advanced during the ceremony")
		old_state.erase("elapsed_ms");new_state.erase("elapsed_ms")
		verify(new_state==old_state,"gift version, cycle and any other fields unchanged: no hidden claim")
		observed.erase("m21_online_gift");before_readonly.erase("m21_online_gift")
	verify(observed==before_readonly and state_keys==m.state.profile.keys() and emits==1,"view, skip and replay are strictly read-only on every non-clock field")
	verify(m.m19_honor_snapshot().forms.owned==0,"graduation never fabricates paid evolution")
	verify(host.save_checkpoint(),"normal isolated checkpoint remains valid")
	detail["after_replay_source"]=Source20.inspect(host,app)
	if not require_(detail.after_replay_source.ok and detail.after_replay_source.gid=="G300","final replay uses identical signed G300 source"):return
