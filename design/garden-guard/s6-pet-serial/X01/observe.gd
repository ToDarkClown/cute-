extends "../W05/observe.gd"
## X01: AppScene + real menu, save and subscription state machine. Fake only
## the OS endpoint; it cannot register input or receive events from outside.
class SilentEndpoint extends Object:
	var responses: Array[int] = [0]
	func exchange(cmd: int) -> int:
		if cmd == -1:
			return -1 if responses.is_empty() else responses.pop_front()
		responses.append(1024 if cmd==1 else 1025)
		return 0

class ClosedLoop extends "res://scripts/garden_guard/s5_typing_input.gd":
	var starts := 0
	var stops := 0
	func supported() -> bool:
		return true
	func prepare() -> void:
		if worker != null:
			return
		starts += 1
		worker = SilentEndpoint.new()
	func stop() -> void:
		if worker != null:
			stops += 1
		super.stop()

var menu_ui: RefCounted
var fx: ClosedLoop
var pairs := []
var phase_name := ""
var labels := []
var baseline_state := {}
const PET_AT := Vector2i(248,160)
const TYPING_AT := Vector2i(615,212)
const TO_PET := "切换陪伴模式"
const TO_TYPING := "切换打字模式"

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or args.size()<3 or not "S6-X01-" in ProjectSettings.globalize_path("user://"):
		quit(2)
		return
	output = args[0].get_base_dir()
	phase_name=args[1]
	if phase_name=="matrix":
		verify_legacy_matrix(args[0])
		return
	if DisplayServer.get_name()!="headless":
		root.unfocusable=true
		root.mode=Window.MODE_MINIMIZED
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key=NoKeys.new()
	fx=ClosedLoop.new()
	app.typing_input=fx
	root.add_child(app)
	# No outside cursor or evolving farm time. The real App startup runs,
	# then drive only the app's own worker poll, scene and save operations.
	app.set_process(false)
	app.desktop_view.set_process(false)
	while app.startup_restoring:
		await process_frame
	if app.store.blocked:
		push_error(app.store.error)
		quit(1)
		return
	camp=app.model.state.camp
	settings=app.model.state.settings
	desk=app.desk_furniture
	pet=app.desktop_view.pet_life
	menu_ui=app.s4_menu.pet_menu_ui()
	check(app.store.folder=="user://test_garden_guard_s5" and app.boss_key.runner.is_empty() and fx.process_id==0,"isolated profile, no real input process")
	if phase_name=="probe":
		probe_only()
	else:
		await series()
	await synced()
	if phase_name.begins_with("native"):
		# _process is suspended to exclude user inputs and farming. Let the
		# pre-existing async cover loads and menu animations settle as well.
		app.poll_arcade_covers(true)
		app.audio.stop_all()
		await create_timer(.65).timeout
		check(app.arcade_cover_requests.is_empty() and not app.companion_menu.visible and not app.companion_window.has_focus(),"no trailing activation or undecoded request")
	var live_before_quit:=fx.worker!=null
	menu_ui=null
	app.queue_free()
	await process_frame
	await process_frame
	if phase_name.begins_with("native"):
		await create_timer(.25).timeout
	check(not is_instance_valid(app) and fx.worker==null and fx.commands_pending==0 and not fx.ready and fx.stops==fx.starts,"normal exit disposes last endpoint")
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"mode":phase_name,"starts":fx.starts,"stops":fx.stops,
			"pairs":pairs,"labels":labels,"app_before_close":live_before_quit,"worker_live":fx.worker!=null,"capture":"closed_loop_only"},"\t"))
	f.close()
	print("X01 ",phase_name," ",assertions," checks; starts ",fx.starts," stops ",fx.stops," pairs ",pairs.size()," errors ",failures.slice(0,12))
	quit(0 if failures.is_empty() else 1)

func synced() -> void:
	for i in 450:
		app.poll_save()
		if app.save_thread==null and app.pending_save.is_empty():
			break
		await create_timer(.01).timeout
	check(not app.save_failure and app.save_thread==null and app.pending_save.is_empty(),"disk settled "+str(app.store.error))

func subscribe() -> void:
	for i in 5:
		fx.poll()
		if app.typing_window_wait_until>0 and fx.ready:
			app.apply_mode()
	check(app.typing_mode() and fx.requested and fx.ready and fx.worker!=null and app.typing_listening and app.typing_window_wait_until==0,"typing subscribed")
	check(is_instance_valid(app.desktop_view.typing_view) and not is_instance_valid(app.desktop_view.pet_life),"only typing view")

func worker_closed() -> bool:
	return not app.typing_listening and not fx.requested and not fx.ready and fx.worker==null and fx.launcher==null and fx.commands_pending==0 and fx.process_id==0

func menu_go(to_typing:bool) -> void:
	if to_typing:
		menu_ui.show_pet()
	else:
		menu_ui.show_typing()
	var title:=TO_TYPING if to_typing else TO_PET
	var found:=false
	for btn:Button in menu_ui.body.find_children("*","Button",true,false):
		if btn.text==title and not btn.disabled:
			found=true
			btn.pressed.emit()
			break
	check(found and app.typing_mode()==to_typing and not app.modal_open,title+" menu button")
	if not found:
		app.close_modal()
		app.switch_mode("typing" if to_typing else "pet")

func released(view:Control) -> bool:
	return (app.typing_rhythm_held.is_empty() and view.held.is_empty() and view.held_keycaps.is_empty()
			and view.mouse_buttons==0 and view.mouse_pulses==Vector3.ZERO and not view.anonymous_held
			and view.strikes[0].is_empty() and view.strikes[1].is_empty() and view.flashes.is_empty())

func fixture_base() -> void:
	for id in ["deepseek","healer"]:
		if id not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(id)
	app.model.camp_goals.select_actor("deepseek")
	app.model.camp_goals.animate("idle")
	camp.sleep=false
	camp.pet_life.mode="free"
	camp.pet_life.activity="natural"
	if "plant" not in camp.pet_life.furniture:
		camp.pet_life.furniture.append("plant")
	settings.pet_low_power=false
	settings.pet_fullscreen_hide=true
	settings.pet_locked=false
	settings.typing_locked=true
	settings.pet_scale=1.25
	settings.typing_scale=.85
	settings.pet_mute=false
	settings.typing_mute=true
	settings.pet_volume=.28
	settings.typing_volume=.76
	settings.global_mute=false
	settings.pet_range="screen"
	settings.typing_key_feedback=true
	settings.typing_feedback_level="rich"
	settings.typing_desk_theme="sport"
	settings.typing_tone="feather"
	settings.typing_companion_id="claude"
	settings.boss_key=[KEY_M,2]
	settings.topmost=false
	settings.reduced_motion=false
	app.switch_mode("pet",PET_AT)
	pet=app.desktop_view.pet_life
	check(pet.actor=="deepseek","pet selection")

func start_plant() -> void:
	desk.place("plant")
	if DisplayServer.get_name()=="headless":
		desk.area=AREA
		desk._set_display_dpi(96)
		desk.windows.plant.size=Vector2i(Vector2(desk.ART.plant[1])*desk.factor)
	var at_home: Vector2=app.pet_home()
	at("plant",Vector2i(at_home)+Vector2i(133,-roundi(desk.windows.plant.size.y*.9)))
	desk.cooldowns.clear()
	tap("plant")
	check(pet.state=="desk_travel" and pet.desk_manual and pet.interaction_id=="plant","manual visit active")
	for i in 23:
		pet.advance(DT,false,false)

func probe_only() -> void:
	check(worker_closed(),"no typing worker on non-typing boot")
	fixture_base()
	start_plant()
	var old: Node=pet
	var moved: Vector2i=app.companion_window.position
	menu_go(true)
	var route_gone: bool=old.desk_goal==Vector2.ZERO and not old.desk_manual and old.interaction_id.is_empty()
	pairs.append({"during_wait":app.typing_window_wait_until>0,"old_pet_still_drawn":is_instance_valid(app.desktop_view.pet_life) and app.companion_window.visible,
		"moved":moved,"goal_cleared":route_gone,"furniture_windows":desk.windows.size()})
	check(route_gone and desk.windows.is_empty(),"discard old visit before worker ready")
	check(not (is_instance_valid(app.desktop_view.pet_life) and app.companion_window.visible),"no stale pet during pending input")
	subscribe()
	var view:Control=app.desktop_view.typing_view
	app.dispatch_typing_events(PackedInt32Array([0x1e,2049]))
	check(not view.held.is_empty() and view.mouse_buttons!=0,"injected press")
	menu_go(false)
	check(released(view),"clear held input")
	check(worker_closed(),"worker released when leaving typing")
	pairs.append({"closed":worker_closed(),"cleared":released(view),"pet_restored":app.companion_window.position})
	settings.typing_companion_id="fog"
	menu_go(true)
	subscribe()
	check(app.desktop_view.typing_view.actor_id=="claude","locked actor fallback")
	check(app.select_typing_companion("claude") and settings.typing_companion_id=="claude","explicit selection replaces stale preference")
	menu_go(false)
	check(worker_closed(),"no worker after second cycle")

func ledger() -> Dictionary:
	var profile: Dictionary=app.model.state.profile
	return {"coins":profile.coins,"unlocked":profile.unlocked.duplicate(),"materials":camp.materials.duplicate(true),
		"meals":camp.meals.duplicate(true),"stock":camp.pet_life.furniture.duplicate(),
		"held":camp.pet_held,"harvest":camp.harvested.duplicate(true),"plots":camp.production_plots.duplicate(true),"claimed":camp.claimed.duplicate(true)}

func audit_surface(mode: String, tag: String) -> void:
	var writing:=mode=="typing"
	var win: Window=app.companion_window
	var view:Control=app.desktop_view
	var start:=TYPING_AT if writing else PET_AT
	var scope:=tag+" "+mode
	check(app.model.state.mode==mode and win.visible and not app.companion_menu.visible and not app.modal_open,scope+" single active surface")
	check(win.position==start,scope+" remembered physical origin "+str(win.position))
	var physical:=Vector2i(Vector2(win.content_scale_size)*(.85 if writing else 1.25))
	check(win.size==physical and app.position_locked()==writing,scope+" size and lock "+str(win.size))
	check(settings.pet_scale==1.25 and is_equal_approx(settings.typing_scale,.85) and not settings.pet_locked and settings.typing_locked,scope+" sizes independently saved")
	check(not settings.pet_mute and settings.typing_mute and is_equal_approx(settings.pet_volume,.28) and is_equal_approx(settings.typing_volume,.76),scope+" gain and local mute")
	check(is_equal_approx(app.effective_volume(mode),0.0 if writing else .28),scope+" effective gain")
	check(not settings.pet_low_power and settings.pet_fullscreen_hide and not settings.topmost and not settings.reduced_motion and not settings.global_mute and app.boss_binding()==[KEY_M,2],scope+" common switches")
	check(settings.pet_range=="screen" and settings.typing_key_feedback and settings.typing_feedback_level=="rich" and settings.typing_tone=="feather" and settings.typing_desk_theme=="sport",scope+" mode-specific preferences")
	check(camp.selected_companion_id=="deepseek" and settings.typing_companion_id=="claude",scope+" independent companions")
	if writing:
		check(view.pet_life==null and desk.windows.is_empty() and desk.rolled.is_empty() and desk.grabbed.is_empty(),scope+" no pet or independent furniture")
		check(is_instance_valid(view.typing_view) and view.typing_view.actor_id=="claude" and view.typing_view.key_feedback and view.typing_view.desk_theme=="sport" and fx.ready,scope+" typing cat and prefs")
	else:
		pet=view.pet_life
		check(view.typing_view==null and is_instance_valid(pet) and pet.actor=="deepseek" and not pet.desk_manual and pet.window_glance==null,scope+" chicken only")
		check(worker_closed(),scope+" no subscription, pending commands or worker")
	check(ledger()==baseline_state,scope+" ownership, plants and economy")
	pairs.append({"tag":tag,"mode":mode,"actor":view.typing_view.actor_id if writing and is_instance_valid(view.typing_view) else camp.selected_companion_id,
		"position":win.position,"size":win.size,"locked":app.position_locked(),"gain":app.effective_volume(mode),
		"subscribed":fx.ready,"worker":fx.worker!=null,"visible_pieces":desk.windows.size()})

func component(title:String) -> Button:
	for b:Button in menu_ui.body.find_children("*","Button",true,false):
		if (b.text==title or b.tooltip_text==title) and not b.disabled:
			return b
	return null

func inspect_menu(writing:bool) -> void:
	if writing:menu_ui.show_typing()
	else:menu_ui.show_pet()
	var main:=["静音","更换伙伴","桌宠设置",TO_PET] if writing else ["摸摸","喂食","休息","更换伙伴","更换装扮","桌面家具","桌宠设置",TO_TYPING]
	for title in main:
		var b:=component(title)
		check(b!=null and b.pressed.get_connections().size()>0,"menu control "+title)
	check((component("摸摸")==null)==writing and (component("桌面家具")==null)==writing,"no life controls on typing desk")
	var go:=component("桌宠设置")
	if go!=null:
		go.pressed.emit()
		var slider:=menu_ui.body.find_child("PetVolumeSlider",true,false) as HSlider
		check(slider!=null and slider.editable!=writing and is_equal_approx(slider.value,0.0 if writing else .28),"effective gain and availability in current mode")
		for flipped in [true,false]:
			var mute:=component("静音")
			check(mute!=null,"mute toggle present")
			if mute==null:break
			mute.pressed.emit()
			var muted:bool=writing!=flipped
			slider=menu_ui.body.find_child("PetVolumeSlider",true,false) as HSlider
			check(slider!=null and slider.editable!=muted and is_equal_approx(slider.value,0.0 if muted else (.76 if writing else .28)),"muted to zero, unmuted to stored preference")
			check(settings.typing_mute==(muted if writing else true) and settings.pet_mute==(false if writing else muted) and is_equal_approx(settings.pet_volume,.28) and is_equal_approx(settings.typing_volume,.76),"mute affects one mode, no stored gain lost")
		for key in ["锁定位置","自动低功耗","始终置顶","静音","减少动作"]:
			check(component(key)!=null,"setting "+key)
		check((component("键位反馈")!=null)==writing,"feedback only on typing")
		var lock:=component("锁定位置")
		if lock!=null:
			lock.pressed.emit()
			check(app.position_locked()!=writing and settings.typing_locked==settings.pet_locked,"toggle only current lock")
			var undo:=component("锁定位置")
			if undo!=null:undo.pressed.emit()
		check(settings.typing_locked and not settings.pet_locked,"independent lock restored")
	labels.append(main)
	app.close_modal()
	if writing:
		app.sync_typing_input(true)
		subscribe()

func to_typing(tag:String) -> void:
	var outgoing:Node=app.desktop_view.pet_life
	menu_go(true)
	check(app.typing_window_wait_until>0 and not app.companion_window.visible,tag+" pending first input frame hides retired pet")
	check(desk.windows.is_empty() and outgoing.desk_goal==Vector2.ZERO and outgoing.desk_route_points.is_empty() and outgoing.window_glance==null and outgoing.interaction_id.is_empty() and not outgoing.desk_manual,tag+" old route and observations dropped before ready")
	subscribe()

func to_pet(tag:String, precise:bool) -> void:
	var old:Control=app.desktop_view.typing_view
	var endpoint:Object=fx.worker
	check(fx.ready and released(old),tag+" no stale input on entry")
	app.set_typing_key_feedback(precise)
	app.dispatch_typing_events(PackedInt32Array([0x1e,2049]))
	check(old.mouse_buttons!=0 and ((not old.held.is_empty() and app.typing_rhythm_held.is_empty()) if precise else (old.held.is_empty() and old.anonymous_held and not app.typing_rhythm_held.is_empty())),tag+" anonymous or exact held state")
	# The modal path must pause without throwing the worker away; closing
	# that menu within typing retains the old warm-entry behavior.
	menu_ui.show_typing()
	check(released(old) and not fx.ready and not fx.requested and is_instance_valid(endpoint),tag+" menu suspends input and clears actions")
	app.close_modal()
	app.sync_typing_input(true)
	subscribe()
	check(fx.worker==endpoint and fx.ready and released(old),tag+" resumed without replay")
	app.set_typing_key_feedback(true)
	app.dispatch_typing_events(PackedInt32Array([0x20,2049]))
	menu_go(false)
	check(released(old) and not is_instance_valid(endpoint) and worker_closed(),tag+" worker freed and feedback cleared")
	pet=app.desktop_view.pet_life

func observation_cut(icon:bool) -> void:
	if desk.placed("plant"):desk.store_piece("plant")
	desk.area=AREA
	for key in pet.scheduled:pet.scheduled[key]=INF
	pet.remaining=5
	pet.activity_seconds.explore=0
	var started:=begin_icon([virtual_box(1,58)]) if icon else launch(1,58)
	check(started and pet.window_glance!=null and pet.window_glance.engaged,"controlled observation during approach")
	if not started:return
	for i in 400:
		if icon:refresh()
		else:renew()
		tick(DT)
		if pet.state=="desk_glance":break
	check(pet.state=="desk_glance" and app.companion_window.position!=PET_AT,"at temporary station")
	var tag:="icon" if icon else "window"
	to_typing(tag)
	audit_surface("typing",tag)
	to_pet(tag,not icon)
	audit_surface("pet",tag)

func choices() -> void:
	check("fog" not in app.model.state.profile.unlocked,"fog locked on this fixture")
	app.model.camp_goals.select_actor("healer")
	app.desktop_view.refresh()
	check(camp.selected_companion_id=="healer","companion-only guardian admitted")
	for unfit in ["healer","fog","retired_unknown"]:
		settings.typing_companion_id=unfit
		to_typing("fallback "+unfit)
		var view:Control=app.desktop_view.typing_view
		check(view.actor_id=="claude" and not app.select_typing_companion(unfit),"unavailable typing guardian safely falls back: "+unfit)
		menu_ui.typing_companions()
		var locked:=false
		var chosen:=false
		for b:Button in menu_ui.body.find_children("*","Button",true,false):
			if b.tooltip_text.begins_with(app.model.definition("fog").name):
				locked=b.disabled
			if b.tooltip_text==app.model.definition("claude").name and not b.disabled:
				b.pressed.emit()
				chosen=true
		check(locked and chosen and settings.typing_companion_id=="claude" and not app.modal_open,"manual fallback selection persists, locked card remains disabled")
		app.sync_typing_input(true)
		subscribe()
		to_pet(unfit,true)
		check(camp.selected_companion_id=="healer" and app.desktop_view.pet_life.actor=="healer" and ledger()==baseline_state,"no companion or inventory drift")
	app.model.camp_goals.select_actor("deepseek")
	app.desktop_view.refresh()
	pet=app.desktop_view.pet_life

func frozen_frame(label:String) -> void:
	var w:Window=app.companion_window
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
		check(w.unfocusable and not w.has_focus() and w.visible and not app.companion_menu.visible,"unfocused private "+label)
		if i==1:continue
		var img:=w.get_texture().get_image()
		var used:=img.get_used_rect()
		var extent:=img.get_size()
		# KEEP can reserve one pixel of transparent margin after rounding.
		var aspect:=Vector2(w.content_scale_size)
		var factor:=minf(float(w.size.x)/aspect.x,float(w.size.y)/aspect.y)
		var actual:=Vector2i(aspect*factor)
		pairs.back()["frame"+str(i)]={"content":w.content_scale_size,"texture":extent,"fitted":actual,"bounds":used}
		print(label," frame ",i," physical ",w.size," texture ",extent," fitted ",actual," used ",used)
		var ink:=used.size
		var complete:=ink.x>=150 and ink.y>=180 if app.typing_mode() else ink.x>=80 and ink.y>=115 and ink.y<150
		check(complete and Rect2i(Vector2i.ONE,extent-Vector2i(2,2)).encloses(used),"first and settled foreground uncropped "+label)
		if i==2:
			check(img.save_png(output.path_join(label+".png"))==OK,"own viewport "+label)
			check(w.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_KEEP and extent==actual,"scaled foreground in private texture "+label)

func old_save() -> void:
	check(worker_closed() and app.model.state.mode=="pet" and settings.pet_window.position==[248,160] and settings.typing_window.position==[248,160],"legacy shared window copied once")
	check(settings.pet_scale==1.25 and settings.typing_scale==1.25 and settings.typing_tone=="off" and settings.typing_mute and is_equal_approx(settings.typing_volume,settings.volume),"legacy inherited size, silent gain")
	check(not settings.has("typing_actor") and settings.typing_key_feedback and settings.typing_desk_theme=="wood" and settings.typing_feedback_level=="standard","legacy actor retired, defaults installed")
	to_typing("old")
	check(app.desktop_view.typing_view.actor_id=="claude" and app.companion_window.position==PET_AT,"legacy original cat")
	app.set_companion_scale("typing",.85)
	app.companion_window.position=TYPING_AT
	app.commit("","",false)
	check(settings.pet_window.position==[248,160] and settings.typing_window.position==[615,212] and settings.pet_scale==1.25 and is_equal_approx(settings.typing_scale,.85),"legacy position copies independent")
	to_pet("old",true)
	check(app.companion_window.position==PET_AT and ledger()==baseline_state,"legacy companion home and property preserved")

func series() -> void:
	if phase_name=="write":
		check(worker_closed(),"cold game boot no ambient typing service")
		fixture_base()
	elif app.typing_mode():
		subscribe()
	baseline_state=ledger()
	if phase_name=="legacy":
		old_save()
	elif phase_name=="legacy_reboot":
		check(not settings.has("typing_actor") and worker_closed() and app.model.state.mode=="pet" and pet.actor=="deepseek" and app.companion_window.position==PET_AT and settings.pet_scale==1.25,"legacy companion retained across reboot")
		check(settings.typing_mute and is_equal_approx(settings.typing_volume,settings.volume) and settings.typing_tone=="off" and not settings.pet_mute,"legacy gain and mute retained across reboot")
		to_typing("legacy reboot")
		check(app.desktop_view.typing_view.actor_id=="claude" and app.companion_window.position==TYPING_AT and is_equal_approx(settings.typing_scale,.85),"legacy typing preference independent after reboot")
		to_pet("legacy reboot",true)
	elif phase_name=="write":
		audit_surface("pet","fresh")
		inspect_menu(false)
		start_plant()
		check(app.companion_window.position!=PET_AT,"temporary walk actually moved")
		to_typing("first")
		app.companion_window.position=TYPING_AT
		app.commit("","",false)
		inspect_menu(true)
		audit_surface("typing","first")
		to_pet("first",true)
		check(desk.windows.has("plant"),"placed furniture restored")
		audit_surface("pet","first")
		for i in 5:
			var label:="menu round "+str(i+1)
			to_typing(label)
			audit_surface("typing",label)
			to_pet(label,i%2==1)
			audit_surface("pet",label)
		# Leave immediately while waiting; an abandoned worker response
		# must neither reopen typing nor overwrite its last geometry.
		app.switch_mode("typing")
		check(app.typing_window_wait_until>0 and not fx.ready,"startup interruption")
		app.switch_mode("pet")
		check(worker_closed() and app.typing_window_wait_until==0 and settings.typing_window.position==[615,212],"pending abandoned")
		audit_surface("pet","early return")
		# Invert the shared values too, not just the defaults.
		settings.pet_low_power=true
		settings.pet_fullscreen_hide=false
		settings.topmost=true
		settings.reduced_motion=true
		settings.global_mute=true
		settings.typing_key_feedback=false
		to_typing("inverted")
		check(settings.topmost and app.companion_window.always_on_top and settings.pet_low_power and not settings.pet_fullscreen_hide and settings.reduced_motion and settings.global_mute and app.boss_binding()==[KEY_M,2],"inverted shared switches retained on typing")
		check(not app.desktop_view.typing_view.key_feedback and settings.typing_mute and not settings.pet_mute,"key off not lost on typing entry")
		to_pet("inverted",false)
		check(settings.topmost and app.companion_window.always_on_top and settings.pet_low_power and not settings.pet_fullscreen_hide and settings.reduced_motion and settings.global_mute and app.boss_binding()==[KEY_M,2] and app.effective_volume("pet")==0.0,"inverted shared switches retained on pet")
		settings.pet_low_power=false
		settings.pet_fullscreen_hide=true
		settings.topmost=false
		settings.reduced_motion=false
		settings.global_mute=false
		app.apply_mode()
		audit_surface("pet","inverted restored")
	elif phase_name=="from_pet":
		audit_surface("pet","reboot")
		check(desk.windows.has("plant"),"furniture reboot")
		observation_cut(false)
		observation_cut(true)
		choices()
		desk.place("plant")
		to_typing("finish")
		audit_surface("typing","saved")
	elif phase_name=="from_typing":
		audit_surface("typing","reboot")
		to_pet("restore",false)
		audit_surface("pet","returned")
		check(desk.windows.has("plant"),"placed piece restored after typing reboot")
		to_typing("direct")
		var old:Control=app.desktop_view.typing_view
		app.set_typing_key_feedback(false)
		app.dispatch_typing_events(PackedInt32Array([0x1e,2049]))
		check(old.anonymous_held and old.mouse_buttons!=0,"anonymous input before direct leave")
		app.switch_mode("pet")
		check(worker_closed() and released(old),"direct leave without modal")
		app.set_typing_key_feedback(true)
	elif phase_name.begins_with("native"):
		var writing:bool=app.typing_mode()
		check(writing==(phase_name=="native_typing"),"previous process mode")
		audit_surface(app.model.state.mode,"native restored")
		await frozen_frame("start")
		for i in 3:
			if app.typing_mode():
				to_pet("native",i%2==0)
			else:
				to_typing("native")
			audit_surface(app.model.state.mode,"native switch "+str(i))
			await frozen_frame("switch"+str(i))
	check(ledger()==baseline_state,"no purchase, meal, award, ownership or crop changes")
	app.commit("","",false)
	await synced()
	var disk=app.store.load_state()
	check(disk is Dictionary and disk.mode==app.model.state.mode and not app.store.blocked and app.store.error.is_empty(),"reopen written profile")
	if disk is Dictionary:
		check(disk.camp.selected_companion_id=="deepseek" and disk.settings.pet_window.position==[248,160] and disk.settings.typing_window.position==[615,212],"separate saved positions")
		check(disk.profile.coins==baseline_state.coins and disk.profile.unlocked==baseline_state.unlocked and disk.camp.pet_life.furniture==baseline_state.stock,"disk balance and ownership retained")

func verify_legacy_matrix(path:String) -> void:
	var store:=preload("res://scripts/garden_guard/s5_save_store.gd").new()
	var model:=preload("res://scripts/garden_guard/model.gd").new()
	var source:Dictionary=store.read_file("user://test_garden_guard_s5/save.json")
	var observations:={}
	check(store.valid(source),"unmodified fixture accepted")
	for key in ["typing_mute","typing_volume","both"]:
		var absent:=source.duplicate(true)
		if key!="typing_mute":absent.settings.erase("typing_volume")
		if key!="typing_volume":absent.settings.erase("typing_mute")
		var ok:bool=store.valid(absent)
		observations[key]="valid" if ok else store.error
		check(ok,"allow missing "+key)
		if ok:
			var old:Dictionary=model.migrate(absent)
			check(old.settings.typing_mute and is_equal_approx(old.settings.typing_volume,.76 if key=="typing_mute" else old.settings.volume),"migration only fills missing "+key)
	for row in [["typing_mute",null],["typing_mute",0],["typing_mute","true"],["typing_volume",null],["typing_volume",-0.01],["typing_volume",1.01],["typing_volume","1"],["typing_volume",false]]:
		var invalid:=source.duplicate(true)
		invalid.settings[row[0]]=row[1]
		check(not store.valid(invalid),"reject explicit "+row[0]+" "+JSON.stringify(row[1]))
	for key in ["pet_mute","pet_volume","volume","garden_volume","global_mute"]:
		var required:=source.duplicate(true)
		required.settings.erase(key)
		check(not store.valid(required),"preserve required "+key)
	var valid_zero:=source.duplicate(true)
	valid_zero.settings.typing_volume=0.0
	valid_zero.settings.typing_mute=false
	check(store.valid(valid_zero),"zero gain and explicit unmute valid")
	var kept:Dictionary=model.migrate(valid_zero)
	check(not kept.settings.typing_mute and kept.settings.typing_volume==0.0,"no reset of valid values")
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"missing":observations},"\t"))
	f.close()
	print("X01 matrix ",assertions," missing ",observations," errors ",failures)
	quit(0 if failures.is_empty() else 1)
