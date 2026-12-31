extends "res://tests/m20_experience_probe.gd"
## The only real_wait arm uses unmodified gameplay time and an actual 300 seconds.
## All UI input here is a Godot viewport event, not a person or hardware mouse.
## This script is not imported by the game and never accepts actual music terms.
const PERIOD := 300000
const CASES := ["controlled","layouts","modes","cold-ready","graduation","real","cold-partial"]
var other_sources:Array=[]
var real_wait:Dictionary={}
var boot_ms:=0
var exercise_record:Dictionary={}

func _initialize()->void:
	boot_ms=Time.get_ticks_msec()
	var args:=OS.get_cmdline_user_args()
	which=OS.get_environment("GG_M21_GIFT_CASE")
	if args.size()!=2 or which not in CASES or not args[0].is_absolute_path() or args[1]!="--test-user":quit(2);return
	out=args[0]
	var base:=""
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(k).replace("\\","/").simplify_path().to_lower()
		if not d.is_absolute_path() or d.get_file()!=k.to_lower() or not d.get_base_dir().get_file().begins_with("m21-gift-") or (base!="" and d.get_base_dir()!=base):quit(2);return
		base=d.get_base_dir()
	if ProjectSettings.globalize_path("user://").replace("\\","/").trim_suffix("/").to_lower()!=OS.get_environment("APPDATA").replace("\\","/").path_join("GardenGuard").to_lower():quit(2);return
	if not FileAccess.file_exists("user://audio_terms.sha256"):quit(2);return
	run.call_deferred()

func hud():
	return host.get("_m21_gift")
func profile()->Dictionary:
	return app.model.state.profile
func progress()->int:
	return int(profile().get("m21_online_gift",{}).get("elapsed_ms",-1))
func snap()->Dictionary:
	return {"elapsed_ms":progress(),"cycle":int(profile().get("m21_online_gift",{}).get("cycle",-1)),"coins":int(profile().coins),"gid":host.current,"book":profile().get("m14_rewards",{}).duplicate(true)}
func ensure_gift()->bool:
	var g=hud()
	return check(is_instance_valid(g) and is_instance_valid(g.gift_button) and is_instance_valid(g.time_tag) and profile().has("m21_online_gift"),"actual formal gift widget and profile mounted")
func known_world()->Dictionary:
	var b:Dictionary=app.model.state.battle
	return {"run":b.id,"phase":b.phase,"grain":b.get("grain",b.get("food",-1)),"guardians":b.get("guardians",[]).duplicate(true),"wave":b.wave,"aim":app.aim_tool}
func pause_wall(ms:int)->void:
	var end:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<end:
		await create_timer(.08,true,false,true).timeout

func finish()->void:
	profile_snapshot=snap() if is_instance_valid(app) and app.model!=null and profile().has("m21_online_gift") else {}
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"kind":which,"pid":OS.get_process_id(),"checks":checks,"failures":failures,"evidence_complete":failures.is_empty(),"snapshot":profile_snapshot,"real_wait":real_wait,"source":source,"other_sources":other_sources,"frames":captures,"samples":samples,"controlled_record":exercise_record,"scope":"Default real campaign on a fictional isolated account. Test-driven viewport clicks. Only real arm is 300 seconds of unaltered monotonic gameplay time."},"  "))
	f.close()
	if failures.is_empty() and which in ["modes","real"]:
		# This is the same Exit-and-save callback used by the menu; the next
		# process, not this callback, certifies that the isolated banks recovered.
		app.quit_game()
		return
	if is_instance_valid(host):host.free()
	quit(0 if failures.is_empty() else 1)

func life()->void:
	if not ensure_gift():return
	match which:
		"real":await real_cycle()
		"layouts":await sample_layouts()
		"modes":await transitions()
		"cold-ready","cold-partial":await restored()
		"graduation":await graduation()
		"controlled":
			var suite=load("res://tests/m21_gift_controlled.gd")
			if not check(suite!=null and suite.can_instantiate(),"controlled gift boundary suite available"):return
			var prior:=checks.size()
			exercise_record=await suite.run(host,check)
			check(checks.size()>prior,"controlled suite exercised real checks")

func close_welcome()->void:
	if not app.modal_open:return
	var keep=app.modal_actions.get_node_or_null("ContinueCampaign") if is_instance_valid(app.modal_actions) else null
	if is_instance_valid(keep):
		check(await click(keep),"click actual continue button")
	else:app.close_modal()
	await frames(5)

func move_mouse(pt:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=pt;e.global_position=pt;root.push_input(e,true)
	await frames(2)
func mouse_at(pt:Vector2)->void:
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT;e.position=pt;e.global_position=pt;e.pressed=down
		root.push_input(e,true)
		await process_frame
func hotpoint()->Vector2:
	var btn:Control=hud().gift_button
	if not btn.is_visible_in_tree():return Vector2(-1,-1)
	for fraction:Vector2 in [Vector2(.5,.58),Vector2(.5,.45),Vector2(.4,.62),Vector2(.5,.81),Vector2(.3,.51),Vector2(.52,.30)]:
		var pt:Vector2=btn.get_global_transform_with_canvas()*(fraction*btn.size)
		await move_mouse(pt)
		var hover:=root.gui_get_hovered_control()
		if hover==btn or (is_instance_valid(hover) and btn.is_ancestor_of(hover)):
			return pt
	return Vector2(-1,-1)
func copy_gate(label:String)->bool:
	var g:=Source.inspect(host,app)
	other_sources.append(g)
	return check(g.ok,"same-process current source for "+label)
func mount(gid:String)->bool:
	if not host.travel(gid):return check(false,"real travel "+gid)
	await host.campaign_ready
	app=host.app;await frames(4)
	return copy_gate(gid) and ensure_gift()

func visible_coin_labels()->Dictionary:
	var found:Dictionary={}
	for node in app.resource_badges.get_children():
		var val:Label=node.get_node_or_null("Value")
		if is_instance_valid(val) and val.is_visible_in_tree() and val.text.begins_with("\u83b7\u5f97\u91d1\u5e01"):
			found[str(node.get_instance_id())]=val.text
	return found

func real_cycle()->void:
	await close_welcome()
	if not check(not host.had_save and host.current=="G001" and profile().coins==6000 and int(snap().cycle)==1,"fresh G001, 6000, no prior gifts"):return
	var start_progress:=progress();var start:=Time.get_ticks_msec();var initial_rev:int=host.store.revision
	if not check(start_progress>=0 and start_progress<5000,"fresh timer started naturally",start_progress):return
	var next_sample:=0;var early_ready:=false;var first_ready:=-1
	if not check(is_instance_valid(hud().picture.texture) and hud().picture.texture.resource_path=="res://assets/m21/gift/closed.png" and hud().time_tag.text.contains(":"),"actual rendered closed original and ticking paper label"):return
	var button:Control=hud().gift_button
	var corner:Vector2=button.get_global_transform_with_canvas()*Vector2(.5,.5)
	await move_mouse(corner)
	check(root.gui_get_hovered_control()!=button,"transparent upper corner returns pointer to the board")
	await shot(root,"01-timer")
	while Time.get_ticks_msec()-start<325000:
		var now:=Time.get_ticks_msec()-start
		var effective:=progress()
		if now>=next_sample:
			samples.append({"wall_ms":now,"effective_ms":effective,"label":hud().time_tag.text,"wallet":profile().coins,"isolated_bank_revision":host.store.revision})
			next_sample+=15000
		if effective>=PERIOD and first_ready<0:
			first_ready=now
			samples.append({"transition_ms":now,"scale":str(hud().picture.scale),"offset_y":hud().picture.position.y,"glow":hud().sheen.flash})
			await shot(root,"02-boundary-bounce")
		if effective>=PERIOD and now+start_progress<PERIOD-250:early_ready=true
		if now>=300000 and effective>=PERIOD:break
		await create_timer(.10,true,false,true).timeout
	var waited:=Time.get_ticks_msec()-start
	var save_count:int=host.store.revision-initial_rev
	check(save_count>=1 and save_count<=25,"low-frequency saves during 300s of idle G001; neither per frame nor per second",{"bank_revisions":save_count,"wall_ms":waited})
	if not check(not early_ready and waited>=300000 and first_ready>=0 and progress()==PERIOD and profile().coins==6000,"real 300 seconds; one entitlement, no automatic credit",{"first_ready":first_ready,"start_progress":start_progress,"wall":waited}):return
	check(hud().picture.texture.resource_path=="res://assets/m21/gift/ready.png" and hud().time_tag.text=="\u9886\u53d6" and hud().sheen.is_visible_in_tree(),"ready picture, gold effect and ready ticket are genuinely rendered")
	await shot(root,"02-newly-ready")
	await pause_wall(320);await shot(root,"03-ready-loop")
	var before:=snap();var world:=known_world();var pt:=await hotpoint()
	if not check(pt.x>=0,"ready icon really hit-tests on displayed formal HUD",str(pt)):return
	await mouse_at(pt);await frames(1)
	var claim:Dictionary=hud().last_claim.duplicate(true)
	real_wait={"wall_before_click_ms":waited,"effective_on_start_ms":start_progress,"first_ready_ms":first_ready,"early_ready":early_ready,"screen_hit":str(pt),"wallet_before":before.coins,"wallet_after":profile().coins,"applied":claim.get("applied"),"pending":claim.get("pending"),"receipt":claim}
	if not check(claim.get("ok",false) and claim.get("applied")==500 and claim.get("pending")==0 and profile().coins==6500 and snap().cycle==2,"first real click credits exactly 500 and advances one cycle",real_wait):return
	check(known_world()==world,"gift click did not simultaneously deploy, aim, or start a wave")
	var gold:=visible_coin_labels()
	await pause_wall(120);gold.merge(visible_coin_labels(),true)
	var flying:=0
	for node in hud().get_children():
		if node is TextureRect and node.is_visible_in_tree() and node.modulate.a>0:flying+=1
	check(flying>0 and hud().picture.texture.resource_path=="res://assets/m21/gift/closed.png","visible coin flight starts only after payout, gift returns to closed",flying)
	await shot(root,"04-coins-in-flight")
	await mouse_at(pt);await mouse_at(pt)
	gold.merge(visible_coin_labels(),true)
	real_wait["floating_amounts"]=gold.values()
	check(gold.size()==1 and gold.values()[0]=="\u83b7\u5f97\u91d1\u5e01 +500","exactly one actual visible common currency receipt, +500",gold)
	check(profile().coins==6500 and snap().cycle==2 and progress()<5000,"fast repeated clicks do not credit again")
	await pause_wall(2200);await shot(root,"05-counting-again")
	check(progress()>500 and progress()<8000,"partial second interval before normal Exit-and-save",progress())

func check_pause(id:String)->void:
	var p0:=progress();var start:=Time.get_ticks_msec()
	await pause_wall(1050)
	check(progress()==p0 and not hud().gift_button.is_visible_in_tree(),"no accrual or gift input in "+id,{"wall":Time.get_ticks_msec()-start,"before":p0,"after":progress()})
func short_rate(label:String)->void:
	var old:=progress();var t:=Time.get_ticks_msec()
	await pause_wall(1450)
	var dt:=Time.get_ticks_msec()-t;var credit:=progress()-old
	check(absi(credit-dt)<430,"gift uses elapsed real-time at "+label,{"wall_ms":dt,"gift_ms":credit,"phase":app.model.state.battle.phase,"speed":app.speed,"paused":app.paused})
func transitions()->void:
	await close_welcome()
	app.model.state.settings.tutorial=false # controlled; do not operate an active new-player coach
	for pair:Array in [["garden","GardenModeButton"],["pet","PetModeButton"],["typing","TypingModeButton"]]:
		var b:=app.main_view.find_child(pair[1],true,false) as Button
		if not check(await click(b),"formal "+str(pair[1])+" input"):return
		await frames(8)
		if not check(app.model.state.mode==pair[0],"real companion mode = "+str(pair[0])):return
		await check_pause(pair[0])
		app.tray_action("main");await frames(6)
		if not check(app.model.state.mode=="main","return from "+str(pair[0])):return
	await short_rate("return from typing")
	var arcade:=app.main_view.find_child("ArcadeMenuButton",true,false) as Button
	if not check(await click(arcade) and app.arcade_hub_open,"open real arcade hub"):return
	await frames(6);await check_pause("arcade")
	if not check(await click(app.arcade_hub.back) and not app.arcade_hub_open,"return from arcade via actual button"):return
	app.open_settings();await frames(5)
	if not check(app.modal_open,"real global settings modal"):return
	await short_rate("main settings")
	check(not hud().gift_button.is_visible_in_tree() or hud().gift_button.disabled,"modal blocks gift")
	app.close_modal();await frames(4)
	for idx:int in [0,2,3]:
		var guard:=0
		while int(app.model.state.settings.main_speed_index)!=idx and guard<5:
			app.cycle_speed();guard+=1
		if not check(int(app.model.state.settings.main_speed_index)==idx,"player speed controls set "+str(app.speed)):return
		await short_rate(str(app.speed)+"x")
	var prev:=progress();app.model.unlock_clear("G001")
	if "G001" not in profile().cleared:profile().cleared.append("G001")
	if not await mount("G002"):return
	check(progress()>=prev-50 and progress()-prev<5000,"persisted gift progress after real map change")
	if app.modal_open:app.close_modal()
	var m=app.model
	var battle:Dictionary=m.state.battle
	var recruit:Button
	for candidate in app.main_view.guard_buttons:
		if candidate.actor_id=="bigmouth":recruit=candidate;break
	if not check(is_instance_valid(recruit) and not recruit.disabled and await click(recruit),"choose a legal basic combatant on G002"):return
	for index in m.map_data().pads.size():
		if m.placement_error("bigmouth",index).is_empty():
			var site:Vector2=app.main_view.board.get_global_transform_with_canvas()*m.pad_position(index)
			await move_mouse(site);await mouse_at(site);break
	if not check(m.can_start(),"actual deployment can start the wave"):return
	app.start_or_resume();await frames(3)
	if not check(battle.phase=="battle" and not app.paused,"actual wave running with a deployed guard"):return
	await short_rate("active battle")
	app.start_or_resume();await frames(3)
	if not check(app.paused and battle.phase=="battle","player paused a live wave"):return
	var tick_before:int=battle.tick
	await short_rate("paused battle")
	check(battle.tick==tick_before,"simulation frozen while real gift clock advanced")
	app.start_or_resume()
	# Controlled warehouse HP=0 boundary, not an assertion of a natural loss.
	# The production combat step and loss result, not this test, select defeat.
	battle.hp=0;m.tick()
	if not check(battle.phase=="defeat","real combat finalized controlled warehouse loss"):return
	app.show_result();await frames(4)
	if not check(app.modal_open and battle.phase=="defeat","real defeat result on controlled failed wave"):return
	var before_retry:=progress()
	if not host.restart_current():check(false,"real restart refused");return
	await host.campaign_ready;app=host.app;await frames(3)
	if not copy_gate("G002 retry"):return
	check(progress()>=before_retry-50 and progress()-before_retry<4500,"real failed mission restart did not reset/mint time")
	if app.modal_open:app.close_modal()
	profile().m21_online_gift.elapsed_ms=299900 # this arm explicitly controlled; never used in real_cycle
	await pause_wall(650)
	if not check(progress()==PERIOD and profile().coins==6000,"controlled boundary reaches ready with no automatic claim"):return
	await shot(root,"controlled-ready-before-normal-exit")
func visible_gift_tip()->Label:
	var btn=hud().gift_button
	if btn.tip_ref==null:return null
	var tip:=btn.tip_ref.get_ref() as Label
	return tip if is_instance_valid(tip) and tip.is_inside_tree() and tip.is_visible_in_tree() and not tip.is_queued_for_deletion() else null

func wait_visible_tip()->Label:
	var until:=Time.get_ticks_msec()+3500
	while not is_instance_valid(visible_gift_tip()) and Time.get_ticks_msec()<until:
		await frames(1)
	return visible_gift_tip()

func restored()->void:
	var expected=JSON.parse_string(OS.get_environment("GG_M21_GIFT_EXPECT"))
	if not check(host.had_save and expected is Dictionary,"fresh process with preceding run's isolated banks"):return
	var before:=snap()
	if not check(before.cycle==int(expected.cycle) and before.coins==int(expected.coins),"cold cycle/wallet preserved",{"prior":expected,"actual":before}):return
	if which=="cold-ready":
		if not check(before.elapsed_ms==PERIOD and before.coins==6000 and before.cycle==1,"cold-ready persisted, no automatic payment"):return
		await close_welcome()
		root.size=Vector2i(1280,720)
		app.model.state.settings.large_text=true;app.model.state.settings.reduced_motion=true
		await pause_wall(550)
		check(hud().picture.rotation==0 and hud().picture.scale==Vector2.ONE and hud().sheen.phase==0 and hud().time_tag.get_theme_font_size("font_size")>=15,"ready on smaller native window with large text and reduced motion: still readable and stationary")
		await shot(root,"cold-ready")
		var pt:=await hotpoint()
		if not check(pt.x>=0,"reopened ready gift is clickable"):return
		var ready_tooltip:="\u6536\u4e0b 500 \u91d1\u5e01"
		var ready_tip:=await wait_visible_tip()
		if not check(is_instance_valid(ready_tip) and ready_tip.text==ready_tooltip,"actual native hovered ready caption before the click"):return
		var old_tip:WeakRef=weakref(ready_tip)
		await mouse_at(pt);await pause_wall(300)
		var current_tip:=visible_gift_tip()
		var old_live:=old_tip.get_ref() as Label
		if not check(not is_instance_valid(old_live) or not old_live.is_visible_in_tree() or old_live.text!=ready_tooltip,"pointer stationary: no existing popup continues to promise the already paid gift"):return
		check(gift_state(false),"cold-ready claim immediately returns to half-size translucent state")
		check(not is_instance_valid(old_live) or not old_live.is_visible_in_tree(),"successful claim dismisses the old large hover popup without waiting for pointer motion")
		if not is_instance_valid(current_tip):
			# The quiet state has moved and shrunk. Old coordinates must not
			# remain a target; reacquire the actual painted widget.
			await move_mouse(pt+Vector2(95,75))
			var compact_hot:=await hotpoint()
			if not check(compact_hot.x>=0,"real hover reaches the relocated compact gift"):return
			current_tip=await wait_visible_tip()
		if not check(is_instance_valid(current_tip) and current_tip.text==hud().gift_button.tooltip_text and current_tip.text!=ready_tooltip and current_tip.text.ends_with(hud().time_tag.text),"visible post-claim caption uses current remaining time and does not offer a second claim",str(current_tip.text) if is_instance_valid(current_tip) else null):return
		await shot(root,"cold-ready-hover-after-claim")
		if not check(profile().coins==6500 and snap().cycle==2,"cold ready can be claimed precisely once"):return
		for spare:int in [1,0]:
			if not set_balance(app.model.Wallet.MAX_BALANCE-spare,"gift-ui-room-"+str(spare)):return
			app.show_resource_changes();app.dismiss_resource_floats();app.clear_notice()
			profile().m21_online_gift.elapsed_ms=299900 # separate near-cap/full fixture, NEVER in real_cycle
			await pause_wall(650)
			var hot:=await hotpoint()
			if not check(progress()==PERIOD and hot.x>=0,"ready near wallet ceiling "+str(spare)):return
			await mouse_at(hot);await frames(2)
			var c:Dictionary=hud().last_claim
			var labels:=visible_coin_labels();var message:String=app.toast.text
			var pending:int=500-spare
			check(c.get("ok",false) and c.get("applied")==spare and c.get("pending")==pending and profile().coins==app.model.Wallet.MAX_BALANCE,"at wallet cap only actual room credited "+str(spare),c)
			check(message.contains("%d \u91d1\u5e01"%spare) and message.contains("%d \u91d1\u5e01\u5df2\u8bb0\u5165\u5f85\u9886"%pending),"actual pending amount is visible in the formal UI "+str(spare),message)
			check((labels.size()==1 and labels.values()[0]=="\u83b7\u5f97\u91d1\u5e01 +1") if spare==1 else labels.is_empty(),"wallet cap never shows +500 that was not credited "+str(spare),labels)
			await shot(root,"cold-ready-cap-room-"+str(spare))
	else:
		var active_since_boot:=Time.get_ticks_msec()-boot_ms
		var gain:=int(before.elapsed_ms)-int(expected.elapsed_ms)
		check(gain>=-250 and gain<active_since_boot+750 and before.elapsed_ms>500 and before.elapsed_ms<PERIOD,"no offline credit during deliberate 6.5s closed gap; partial progress preserved",{"gain":gain,"active_process_upper_bound":active_since_boot,"elapsed":before.elapsed_ms})
		# Reports cross two OS processes as JSON. Godot parses JSON numbers as
		# floats; the actual typed bank MUST still satisfy the original contract.
		# Project the actual book through the same transport, compare EVERY key
		# and value, and prove that changing one paid coin or adding a field fails.
		var raw:Dictionary=before.book
		var transported:Dictionary=JSON.parse_string(JSON.stringify(raw))
		var id:="m21/online_gift/1"
		var valid_book:bool=preload("res://scripts/garden_guard/m14/reward_book.gd").valid(profile())
		if not check(valid_book and raw.has("awards") and raw.awards.has(id) and typeof(raw.awards[id].credited)==TYPE_INT and typeof(raw.awards[id].total)==TYPE_INT,"reopened real bank has a valid typed M14 ledger, not JSON floating-point data"):return
		var changed:=transported.duplicate(true);changed.awards[id].credited-=1
		var extra:=transported.duplicate(true);extra["unexpected_key"]=true
		check(changed!=expected.book and extra!=expected.book,"a one-coin mutation and an unrecognized top-level key both fail ledger parity")
		check(transported==expected.book,"real first gift ledger survives restart unchanged across every field")
func graduation()->void:
	await close_welcome()
	var m=app.model
	m.state.settings.tutorial=false
	for n in range(1,300):
		var gid:="G%03d"%n
		if gid not in m.state.profile.cleared:m.state.profile.cleared.append(gid)
		m.unlock_clear(gid)
	if not await mount("G300"):return
	m=app.model
	if app.modal_open:app.close_modal()
	profile().m21_online_gift.elapsed_ms=299900
	await pause_wall(650)
	if not check(progress()==PERIOD,"controlled ready gift before G300 final wave"):return
	var previous:=int(profile().coins);var cycle:=int(snap().cycle)
	var position:=await hotpoint()
	if not check(position.x>=0,"ready gift actual map position before result"):return
	var b:Dictionary=m.state.battle
	b.wave=m.level().waves.size()-1;b.phase="battle"
	m.finish_wave()
	if not check(b.phase=="victory" and b.id in profile().settled,"formal final victory really settled"):return
	app.show_result()
	var end:=Time.get_ticks_msec()+35000
	var card:Control
	while Time.get_ticks_msec()<end:
		if is_instance_valid(app.active_box):
			card=app.active_box.find_child("M20GraduationPostcard",true,false)
		if is_instance_valid(card):break
		await frames(2)
	if not check(is_instance_valid(card),"automatic G300 graduation with ready gift"):return
	await shot(root,"ready-during-graduation")
	await move_mouse(position)
	var hovered:=root.gui_get_hovered_control()
	var btn:Control=hud().gift_button
	check(not btn.is_visible_in_tree() or (hovered!=btn and (not is_instance_valid(hovered) or not btn.is_ancestor_of(hovered))),"actual visible gift never above graduation's input layer")
	await mouse_at(position);await frames(4)
	check(progress()==PERIOD and snap().cycle==cycle and profile().coins==previous+int(b.m14_reward_receipt.applied),"click at prior gift position under graduation did not claim or alter victory payout")
	samples.append({"position":str(position),"post_victory":snap(),"prior_wallet":previous,"result":b.m14_reward_receipt})

func displayed(c:Control)->Rect2:
	return c.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,c.size)

func gift_state(ready:bool)->bool:
	var g=hud()
	var expected:=1. if ready else .5
	var button:Control=g.gift_button
	var painted:Texture2D=g.picture.texture
	return button.scale.is_equal_approx(Vector2.ONE*expected) and is_equal_approx(button.modulate.a,expected) and painted.resource_path==("res://assets/m21/gift/ready.png" if ready else "res://assets/m21/gift/closed.png") and g.sheen.visible==ready

func observe_layout(gid:String,ready:bool)->void:
	await pause_wall(400)
	var v=app.main_view
	var btn:Control=hud().gift_button
	var reserved:Dictionary={}
	for item:Array in [["currency",v.coin_label],["goal",v.objective_hud],["ranged warning",v.throw_preview],["sluice",v.sluice_status],["route",v.route_upgrade_icon]]:
		if is_instance_valid(item[1]) and item[1].is_visible_in_tree():reserved[item[0]]=displayed(item[1])
	var guide=app.field_guide
	if is_instance_valid(guide) and guide.is_visible_in_tree() and is_instance_valid(guide.bubble) and guide.bubble.is_visible_in_tree():
		reserved.coach=displayed(guide.bubble)
		if guide.anchor.has_area() and guide.anchor.size.x<400:reserved.coach_target=guide.get_global_transform_with_canvas()*guide.anchor
	var boss=v.boss_alert
	if is_instance_valid(boss) and boss.is_visible_in_tree() and boss.has_method("_banner_rect") and not boss.active_alert.is_empty():
		reserved.boss=boss.get_global_transform_with_canvas()*boss._banner_rect()
	var banner=v.outpost_banner
	if is_instance_valid(banner) and banner.is_visible_in_tree() and not app.modal_open:
		if banner.close_btn.is_visible_in_tree():reserved.outpost=banner.get_global_transform_with_canvas()*banner._card_rect()
		elif banner.pill_btn.is_visible_in_tree():reserved.outpost=displayed(banner.pill_btn)
	var warehouse:Dictionary=v.active_granary_layout()
	if warehouse.get("visible_rect",Rect2()).has_area():
		reserved.home=v.board.get_global_transform_with_canvas()*warehouse.visible_rect
	reserved.home_hp=v.get_global_transform_with_canvas()*Rect2(v.m1_warehouse_plate_center()-Vector2(65,21),Vector2(130,42))
	if gid=="G278":
		for i:int in 2:
			var obj:Dictionary=v.m32_basket_body(i)
			reserved["basket%d"%i]=v.board.get_global_transform_with_canvas()*Rect2(obj.body)
	var r:=displayed(btn);var overlap:Array=[]
	for k in reserved:
		if r.intersects(reserved[k]):overlap.append(k)
	var blocked:bool=app.modal_open or (is_instance_valid(guide) and is_instance_valid(guide.encounter_blocker) and guide.encounter_blocker.is_visible_in_tree())
	var state_name:="ready" if ready else "quiet"
	var line:=gid+" "+state_name
	if blocked:
		check(not btn.is_visible_in_tree(),"modal/mandatory teaching suppresses gift on "+line)
	else:
		check(btn.is_visible_in_tree() and root.get_visible_rect().grow(1).encloses(r) and overlap.is_empty(),"gift safely separate from visible HUD/warehouse/lesson geometry "+line,overlap)
		check(gift_state(ready),"real texture, scale, opacity and gleam match "+line)
		var hot:=await hotpoint()
		check(hot.x>=0,"actual painted icon or time ticket hit-tests "+line)
		var outer:=btn.get_global_transform_with_canvas()*Vector2(btn.size.x+2.,btn.size.y-14.)
		await move_mouse(outer)
		var hover:=root.gui_get_hovered_control()
		check(hover!=btn and (not is_instance_valid(hover) or not btn.is_ancestor_of(hover)),"outside the actual scaled rectangle does not capture input "+line)
	var src_kind:String=app.model.held_candidate.goal.kind
	samples.append({"gid":gid,"kind":src_kind,"state":state_name,"visible":btn.is_visible_in_tree(),"overlap":overlap,"gift":r,"scale":str(btn.scale),"alpha":btn.modulate.a,"reserved":reserved,"covered_by_modal":blocked})
	await shot(root,"hud-"+gid+("-ready" if ready else ""))
func layout_pair(gid:String)->void:
	profile().m21_online_gift.elapsed_ms=0
	await observe_layout(gid,false)
	var compact:=displayed(hud().gift_button)
	# The full native screenshot above can itself cost >700 ms. Let those
	# real elapsed intervals settle before positioning the controlled boundary.
	await frames(3)
	profile().m21_online_gift.elapsed_ms=PERIOD-1600 # controlled boundary; no claim or clock modification
	await frames(2)
	check(progress()<PERIOD and gift_state(false),"still compact before earned threshold "+gid,progress())
	var limit:=Time.get_ticks_msec()+4500
	while progress()<PERIOD and Time.get_ticks_msec()<limit:await process_frame
	check(progress()==PERIOD and gift_state(true),"actual threshold restores full original gift "+gid,progress())
	await observe_layout(gid,true)
	var grown:=displayed(hud().gift_button)
	check(compact.size.is_equal_approx(grown.size*.5),"actual scene-space width and height each exactly half on "+gid,{"quiet":compact,"ready":grown})
	check(compact.position.x<=grown.position.x+.1 and compact.position.y<=grown.position.y+.1,"quiet gift stays at or closer to legal upper-left corner "+gid,{"quiet":compact,"ready":grown})

func test_layout_claim()->void:
	var quiet_before:Rect2=samples[0].gift
	var wallet_before:=int(profile().coins)
	var cycle_before:=int(snap().cycle)
	var known:=known_world()
	var hot:=await hotpoint()
	if not check(hot.x>=0,"controlled ready state can be clicked through real viewport input"):return
	var g=hud()
	var start:Vector2=g.gift_button.get_transform()*Vector2(32,24)
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT;e.position=hot;e.global_position=hot;e.pressed=down
		root.push_input(e,true)
		if down:await process_frame
	var origins:Array=[]
	for node in g.get_children():
		if node is TextureRect:origins.append(node.position+node.pivot_offset)
	check(origins.size()==5 and origins.all(func(pos:Vector2)->bool:return pos.is_equal_approx(start)),"all five coins start at the pre-shrink ready box",{"origin":start,"actual":origins})
	check(gift_state(false) and displayed(g.gift_button).size.is_equal_approx(quiet_before.size),"successful real click shrinks and fades immediately")
	check(profile().coins==wallet_before+500 and snap().cycle==cycle_before+1 and known_world()==known,"one actual award, no simultaneous placement, skills or combat change")
	await frames(3)
	await shot(root,"hud-G001-after-click")
	var compact_hot:=await hotpoint()
	if not check(compact_hot.x>=0,"relocated small gift has its own real hit region"):return
	await mouse_at(compact_hot)
	check(profile().coins==wallet_before+500 and snap().cycle==cycle_before+1 and gift_state(false),"clicking quiet art cannot duplicate an award")
	await pause_wall(400)
	await shot(root,"hud-G001-quiet-after-click")

func sample_layouts()->void:
	await close_welcome()
	await layout_pair("G001")
	await test_layout_claim()
	var m=app.model
	for n in range(1,300):
		var gid:="G%03d"%n
		if gid not in m.state.profile.cleared:m.state.profile.cleared.append(gid)
		m.unlock_clear(gid)
	for gid:String in ["G003","G041","G051","G143","G200","G201","G278"]:
		if not await mount(gid):return
		await layout_pair(gid)
	check(samples.size()==16,"actual source and both display states observed on eight representative maps")
