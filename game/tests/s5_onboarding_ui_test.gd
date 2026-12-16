extends SceneTree
## Native fixture. Loads the real App scene in isolated profiles, no desktop input hooks.
const Rules = preload("res://scripts/garden_guard/s5_onboarding.gd")
const Scene = preload("res://scenes/garden_guard/app.tscn")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const PROFILE := "user://test_garden_guard_s5"

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var report: String
var evidence := {}
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)
		print("FAIL ", why)

func frames(n := 6) -> void:
	for i in n:
		await process_frame

func capture(key: String) -> void:
	await frames()
	var b: Dictionary = app.model.state.battle
	var win: Window = app.current_window()
	evidence[key] = {"level":b.level, "seed":b.seed, "wave":b.wave, "phase":b.phase, "food":b.food,
		"clears":app.model.state.profile.cleared.duplicate(), "guardians":b.guardians.size(),
		"notice":app.main_view.hint.text, "modal":app.modal_open, "dpi":DisplayServer.screen_get_dpi(),
		"size":str(win.size), "large":app.model.state.settings.large_text}
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(win.get_texture().get_image().save_png(report.get_base_dir().path_join(key + ".png")) == OK, key + " screenshot")

func boot() -> void:
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)

func prepare_old(kind: String) -> void:
	var old := Model.new()
	var store := Store.new()
	store.folder = PROFILE
	if kind == "older":
		old.state.profile.cleared.append_array(["G001","G002","G003","G004","G005"])
		check(old.start_mission(false, "G006"), "existing account starts G006")
	else:
		check(old.start_mission(false, "G001") and old.place("bigmouth", 0) and old.start_wave(), "mid first wave")
		for i in 50: old.tick()
	old.state.settings.s5_tutorials = []
	check(store.save(old.state), "save old fixture: " + store.error)

func expected(id: String, sample: String) -> void:
	await frames(10)
	var guide: Control = app.field_guide
	check(guide.current == id,sample+" expected "+id+" got "+guide.current+" notice "+app.toast.text)
	if not id.is_empty() and guide.visible:
		check(Rect2(Vector2.ZERO,guide.size).encloses(guide.bubble.get_rect()),sample+" within viewport")
		check(not guide.bubble.get_rect().intersects(guide.anchor),sample+" target free")
		check(guide.copy.get_line_count() <= 2 and guide.copy.get_rect().end.x < guide.bubble.size.x and guide.copy.get_rect().end.y <= guide.bubble.size.y,sample+" 2 lines fit")
		check(guide.skip_button.focus_mode==Control.FOCUS_NONE and guide.mouse_filter==Control.MOUSE_FILTER_IGNORE,sample+" no focus trap")
	await capture(sample)
	evidence[sample].step=guide.current
	evidence[sample].copy=guide.raw_copy
	evidence[sample].anchor=str(guide.anchor)
	evidence[sample].bubble=str(guide.bubble.get_rect())

func click(p: Vector2, key := MOUSE_BUTTON_LEFT, win: Window = null) -> void:
	if win == null: win=root
	var motion:=InputEventMouseMotion.new()
	motion.position=p
	win.push_input(motion,true)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=p
		event.button_index=key
		event.pressed=pressed
		win.push_input(event,true)
	await frames(3)

func character(id: String) -> Button:
	for item in app.main_view.guard_buttons:
		if item.actor_id == id: return item
	return null

func screen(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func play_t1(large: bool) -> void:
	if large:
		app.model.state.settings.large_text=true
		app.model.state.settings.reduced_motion=true
		app.main_size=Vector2i(960,540)
		root.size=app.main_size
		app.refresh_text_size()
		await frames(8)
	var m: RefCounted=app.model
	var v: Control=app.main_view
	var guide=app.field_guide
	var b: Dictionary=m.state.battle
	check(b.tools==["",""],"fresh player enters G001 with no equipped skills")
	await expected("M01","01_select")
	var focus: bool=app.focused
	app.focused=false
	var hold: float=guide.hint_time
	guide.update_guide(.2)
	check(is_equal_approx(hold,guide.hint_time),"focus loss freezes idle clock")
	app.focused=true
	guide.hint_time=12.1
	guide.update_guide(.1)
	check("右边" in guide.raw_copy,"second hint, not another popup")
	guide.hint_time=.3
	guide.update_guide(.01)
	app.focused=focus
	app.show_levels()
	await expected("M00","00_select_level")
	app.close_modal()
	await frames()
	await click(screen(v.start))
	check(v.board.has_node("BattleFailureFloat") and not guide.visible,"start error owns feedback")
	await create_timer(2.1).timeout
	check(not v.board.has_node("BattleFailureFloat"),"game feedback retired")
	await click(screen(character("healer")))
	await expected("healer_first","01_wrong")
	await click(screen(character("bigmouth")))
	await expected("M02","02_pad")
	await click(Vector2(360,320),MOUSE_BUTTON_RIGHT)
	check(guide.current=="M01" and v.selected.is_empty(),"right click cancels")
	await click(screen(character("bigmouth")))
	var pick: Dictionary=Rules.recommend(m,"bigmouth",Rules.lanes(m))
	if pick.pad<0: return
	var point: Vector2=v.board.get_global_transform_with_canvas()*m.pad_position(pick.pad)
	await click(point)
	check(b.guardians.size()==1 and b.guardians.front().pad==pick.pad,"first actual deployment")
	await expected("M03","03_start")
	var start: Rect2 = guide.control_rect(v.start)
	var bubble: Rect2 = guide.bubble.get_rect()
	var start_tail: PackedVector2Array = guide.tail
	check(guide.anchor==start and start_tail.size()==3,"Start uses a single three-vertex pointer")
	if start_tail.size()==3:
		var base := (start_tail[0]+start_tail[2])*.5
		var tip := start_tail[1]
		check(absf(tip.x-start.get_center().x)<=1.0 and absf(tip.x-base.x)<=1.0,"Start pointer goes straight down toward button center")
		check(absf(bubble.end.y-base.y)<=2.0 and tip.y-base.y<=14.0 and tip.y>base.y,"Start pointer is short and joins the bubble")
		check(start.position.y-tip.y>0 and start.position.y-tip.y<=8.0,"Start pointer reaches but doesn't cover the button")
		evidence["03_start"].tail = str(start_tail)
	check(bubble.end.y<=start.position.y-16.0 and bubble.position.x<start.get_center().x and bubble.end.x>start.get_center().x,"Start bubble sits directly over the button")
	check(not bubble.intersects(guide.control_rect(v.speed_button)),"Start bubble keeps the speed button clear")
	if b.guardians.is_empty():return
	await click(screen(v.start))
	check(b.phase=="battle" and not app.paused,"actual start via view")
	await expected("M04","04_watch")
	guide.opening_age=2.51
	guide.update_guide(.05)
	await expected("speed","04b_speed")
	var speed_rect: Rect2 = guide.control_rect(v.speed_button)
	var speed_bubble: Rect2 = guide.bubble.get_rect()
	var speed_tail: PackedVector2Array = guide.tail
	check(guide.anchor==speed_rect and speed_tail.size()==3,"Speed guide targets speed button with 3-vertex pointer")
	if speed_tail.size()==3:
		var sbase := (speed_tail[0]+speed_tail[2])*.5
		var stip := speed_tail[1]
		check(absf(stip.x-speed_rect.get_center().x)<=1.0 and absf(stip.x-sbase.x)<=1.0,"Speed pointer goes straight down toward button center")
		check(absf(speed_bubble.end.y-sbase.y)<=2.0 and stip.y-sbase.y<=14.0 and stip.y>sbase.y,"Speed pointer joins bubble")
		check(speed_rect.position.y-stip.y>0 and speed_rect.position.y-stip.y<=8.0,"Speed pointer stops cleanly above button")
		evidence["04b_speed"].tail = str(speed_tail)
	check(not speed_bubble.intersects(guide.control_rect(v.start)) and not speed_bubble.intersects(guide.control_rect(v.restart_button)),"Speed bubble keeps adjacent dock buttons clear")
	await click(screen(v.speed_button))
	check(m.state.settings.main_speed_index==1 and app.guide_seen("speed") and not guide.visible,"Clicking speed advances speed and completes speed guide")
	app.clear_notice()
	await frames()
	while b.phase=="battle" and b.kills==0 and b.tick<3500: m.tick()
	guide.update_guide(.05)
	if b.kills>0 and app.focused:
		check(not guide.bubble.is_visible_in_tree(),"kill without a second bubble")
		if large: check(not guide.nod_badge.visible,"reduced motion no nod")
	while b.phase=="battle" and b.tick<3500: m.tick()
	if b.phase=="reward":
		app.show_reward()
		await expected("route.pick", "route_choice")
		var cards_row := app.modal.find_child("RewardCardRow", true, false) as Control
		check(cards_row != null and guide.anchor == guide.control_rect(cards_row), "G001 route guide uses FieldGuide on card row")
		for card_btn in app.reward_buttons:
			check(not guide.bubble.get_rect().intersects(guide.control_rect(card_btn)), "Route guide does not cover reward cards")
		for act_btn in app.modal_actions.get_children():
			if act_btn is Button:
				check(not guide.bubble.get_rect().intersects(guide.control_rect(act_btn)), "Route guide keeps modal actions clear")
		check("强化" in guide.raw_copy or "改造" in guide.raw_copy, "Route guide explains what route upgrades do")
		check(not b.candidates.any(func(id):return id in ["route_whistle","route_aid","route_facility","route_bomb"]),"actual G001 offer does not propose unavailable systems")
		var option: String = b.candidates[0]
		while Time.get_ticks_msec() < app.reward_ready_at: await process_frame
		await click(screen(app.reward_buttons[0]))
		check(b.form==option and b.phase=="prep" and app.guide_seen("route.pick"),"take first improvement via card")
		app.clear_notice()
		await expected("route.info", "route_review")
		check(guide.anchor==guide.control_rect(v.route_upgrade_icon) and not "尚未选择" in v.route_upgrade_icon.tooltip_text,"actual choice in sprout")
		await click(screen(guide.close_button))
	app.refresh_active_views()
	await expected("M05","05_next")
	check(guide.anchor==guide.control_rect(v.forecast),"M05 aims at the flag")
	var flag_tail: PackedVector2Array = guide.tail
	if flag_tail.size()==3:
		var source := (flag_tail[0]+flag_tail[2])*.5
		var tip := flag_tail[1]
		var next_flag: Rect2 = guide.control_rect(v.forecast)
		check((tip-source).dot(next_flag.get_center()-source)>0 and next_flag.grow(8.0).has_point(tip),"flag pointer still reaches its actual flag")
	else:
		check(false,"flag pointer has three vertices")
	await click(screen(v.forecast))
	check(app.modal_open and app.guide_seen("wave.info") and not guide.visible,"open wave details")
	app.close_modal()
	await expected("harvest","pick")
	check(guide.anchor==guide.control_rect(v.plot_buttons[0]),"ripe plot targeted before leafy unlock")
	var food: int = b.food
	await click(screen(v.plot_buttons[0]))
	check(b.food>food and b.plots[0]<0 and app.guide_seen("harvest"),"harvested through field button")
	check(app.toast_time<=0 and guide.current=="plant","plant guide appears immediately after harvest without toast delay")
	await expected("plant","plant")
	check(guide.anchor==guide.control_rect(v.plot_buttons[0]),"open plot targeted")
	await click(screen(v.plot_buttons[0]))
	check(b.plots[0]==0 and app.guide_seen("plant"),"planted, no seed selection required")
	check(app.toast_time<=0 and guide.current=="heal","healer guide appears immediately after plant without toast delay")
	await expected("heal","05b_heal_pick")
	check(guide.anchor==guide.control_rect(character("healer")),"heal guide targets healer recruit card")
	await click(screen(character("healer")))
	await expected("heal.pad","05c_heal_pad")
	var heal_pick: Dictionary = Rules.recommend_healer(m)
	check(heal_pick.pad>=0 and heal_pick.bigmouth and "大嘴守卫" in guide.raw_copy,"healer pad guide recommends pad beside bigmouth")
	check(guide.anchor==guide.point_rect(m.pad_position(heal_pick.pad),Vector2(31,23)),"healer pad guide highlights exact recommended pad")
	check(not guide.bubble.get_rect().intersects(guide.point_rect(m.pad_position(b.guardians[0].pad)-Vector2(0,25),Vector2(40,42))),"healer pad bubble keeps bigmouth visible")
	await click(Vector2(360,320),MOUSE_BUTTON_RIGHT)
	await frames()
	check(guide.current=="heal" and v.selected.is_empty(),"right click cancels healer back to healer card")
	await click(screen(character("healer")))
	await frames()
	check(guide.current=="heal.pad","re-selecting healer restores pad guide")
	if heal_pick.pad>=0:
		var heal_point: Vector2 = v.board.get_global_transform_with_canvas()*m.pad_position(heal_pick.pad)
		await click(heal_point)
		check(b.guardians.any(func(g):return g.actor=="healer" and g.pad==heal_pick.pad) and app.guide_seen("heal") and guide.current=="heal.start","placing healer completes heal onboarding and prompts start wave")
		await expected("heal.start","05d_heal_start")
		var hs_rect: Rect2 = guide.control_rect(v.start)
		var hs_bubble: Rect2 = guide.bubble.get_rect()
		check(guide.anchor==hs_rect and guide.tail.size()==3 and not hs_bubble.intersects(guide.control_rect(v.speed_button)),"post-healer start guide points at start button cleanly")
		await click(screen(v.start))
		check(b.phase=="battle" and app.guide_seen("heal.start") and not guide.visible,"clicking start begins wave 2 and retires post-healer start guide")
		app.clear_notice()
	var guard:=0
	while b.phase in ["prep","battle","reward"] and guard<20:
		guard+=1
		if b.phase=="prep":
			for i in b.plots.size():
				if m.mature(i): m.farm(i)
			for i in m.map_data().pads.size():
				if m.placement_error("bigmouth",i).is_empty(): check(m.place("bigmouth",i),"legal extra guard")
			if not m.start_wave(): break
		elif b.phase=="reward":
			if not m.choose_upgrade(b.candidates[0]):break
		else:
			for i in 4000:
				m.tick()
				if b.phase!="battle":break
	check(b.phase=="victory" and b.id in m.state.profile.settled,"G001 natural victory paid")
	if b.phase=="victory":
		app.show_result()
		await frames()
		while app.toast_time>0: await process_frame
		await expected("M06","06_result")
		var amount:int=m.state.profile.coins
		var next: Control=app.modal_actions.get_node_or_null("ResultContinue")
		if next!=null: await click(screen(next))
		check(m.state.profile.coins==amount,"no second payout")
	app.close_modal()
	app.new_mission(false,"G002")
	app.clear_notice()
	await expected("lanes","G002")
	check(not app.guide_seen("talent.entry"),"second level never teaches the talent tree")
	for id in ["G002","G003","G004","G005"]:
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id)
	app.new_mission(false,"G006")
	check(m.equip_tools(["whistle_focus",""]),"G006 fixture has explicitly equipped whistle")
	app.clear_notice()
	m.state.battle.wave=1
	app.refresh_active_views()
	await expected("thrower","G006")
	await click(screen(guide.close_button))
	check(not guide.visible and not app.guide_seen("skip.main"),"only folds this step")
	b=m.state.battle
	var pick2:=Rules.recommend(m,"bigmouth",Rules.lanes(m))
	check(m.place("bigmouth",pick2.pad) and m.start_wave(),"start genuine two-lane wave")
	for i in 200:
		if not b.enemies.is_empty(): break
		m.tick()
	app.paused=false
	app.refresh_active_views()
	app.clear_notice()
	await expected("whistle_focus","G006_Q")
	var casts: int=b.report.commands.size()
	await keyboard(KEY_Q)
	check(app.aim_tool=="whistle_focus" and b.report.commands.size()==casts,"G006 Q enters aim without firing")
	await click(unit_cursor(v,b.enemies.front()))
	check(b.report.commands.size()==casts+1 and app.guide_seen("whistle_focus") and guide.current!="whistle_focus","only successful use completes Q")

func keyboard(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.pressed=down
		event.keycode=code
		root.push_input(event,true)
	await frames(3)

func unit_cursor(v: Control, unit: Dictionary) -> Vector2:
	return v.board.get_global_transform_with_canvas()*(v.skill_actor_anchor(unit)-Vector2(0,24))

func mouse_move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position=at
	root.push_input(event,true)
	await frames(3)

func practice_course(kind: String) -> void:
	var large := kind=="course_large"
	if large:
		app.model.state.settings.large_text=true
		app.model.state.settings.reduced_motion=true
		app.main_size=Vector2i(960,540)
		root.size=app.main_size
		app.refresh_text_size()
		await frames(8)
	var m: RefCounted=app.model
	var v: Control=app.main_view
	var g: Control=app.field_guide
	m.state.profile.cleared.append_array(["G001","G002"])
	m.unlock_clear("G001")
	m.unlock_clear("G002")
	app.new_mission(false,"G003")
	app.clear_notice()
	var b: Dictionary=m.state.battle
	check(b.level=="G003" and b.tools==["",""] and m.tool_open("whistle_focus") and not m.tool_open("radish_aid"),"G003 start: empty slots, normal unlock gates")
	await expected("talent.entry","G003_01_talent")
	var gold: int=m.state.profile.coins
	await click(screen(v.get_node("TalentButton")))
	await frames()
	check(app.modal_open and app.modal.find_child("TalentTree",true,false)!=null and m.state.profile.coins==gold,"talent opens without spending")
	app.close_modal()
	await expected("skill.menu","G003_02_skill_button")
	await click(screen(v.find_child("ActiveSkillsButton",true,false)))
	await expected("skill.equip","G003_03_equip")
	var equip: Button=app.modal.find_child("Equip_whistle_focus",true,false)
	var locked: Button=app.modal.find_child("Equip_radish_aid",true,false)
	check(equip!=null and not equip.disabled and locked!=null and locked.disabled,"can equip whistle, not locked aid")
	if equip==null: return
	check(not g.bubble.get_rect().intersects(g.control_rect(equip.get_parent())),"equip pointer does not cover the highlighted skill's explanation")
	if large:
		var w_slot: Button=app.modal.find_child("EquipSlot_W",true,false)
		check(w_slot!=null,"W slot reachable")
		if w_slot!=null: await click(screen(w_slot))
		equip=app.modal.find_child("Equip_whistle_focus",true,false)
	await click(screen(equip))
	var slot:=1 if large else 0
	check(b.tools[slot]=="whistle_focus" and b.tools[1-slot]=="" and app.guide_seen("skill.equip"),"a real equip teaches this step and uses chosen slot")
	await expected("skill.ready","G003_04_equipped")
	app.close_modal()
	await expected("skill.place","G003_05_recruit")
	await click(screen(character("bigmouth")))
	await expected("skill.pad","G003_06_pad")
	var p: int=Rules.recommend(m,"bigmouth",Rules.lanes(m)).pad
	await click(v.board.get_global_transform_with_canvas()*m.pad_position(p))
	check(m.can_start() and b.guardians.size()==1,"placed via input")
	await expected("skill.start","G003_07_start")
	if kind=="course_short": b.food=m.ACTIVE_SKILL_FOOD_COST-1
	await click(screen(v.start))
	check(b.phase=="battle" and not app.paused and b.spawn_cursor<2,"starts normally before spawn 2")
	app.set_process(false)
	for tick in 400:
		if b.phase!="battle" or app.paused or b.spawn_cursor>=2: break
		app.combat_step()
	check(b.spawn_cursor==2 and b.wave==0,"real simulator produced exactly two opponents in wave 1")
	if kind=="course_short":
		check(not app.paused and b.report.commands.is_empty(),"insufficient grain does not trap the battle")
		app.set_process(true)
		return
	check(app.paused and g.owns_skill_pause(),"tutorial, not a manual pause, owns the freeze")
	app.set_process(true)
	await expected("skill.cast","G003_08_paused")
	check(g.anchor==g.control_rect(v.tool_buttons[slot]),"pause points to actual equipped slot")
	check(b.enemies.size()==2 and not g.bubble.get_rect().intersects(g.point_rect(m.enemy_position(b.enemies.back()),Vector2(35,32))),"second opponent remains visible next to the pointer")
	check(not app.toast.text.begins_with("第1波开始") or app.toast_time<=0,"old start notice no longer competes with paused lesson")
	var old_tick: int=b.tick
	var food: int=b.food
	var uses: int=b.commands_left
	var old_casts: int=b.report.commands.size()
	await keyboard(KEY_Q if large else KEY_W)
	check(app.paused and b.tick==old_tick and b.food==food and b.commands_left==uses and b.report.commands.size()==old_casts,"empty slot neither spends nor resumes")
	if large: await click(screen(v.tool_buttons[slot]))
	else: await keyboard(KEY_Q)
	check(app.aim_tool=="whistle_focus" and app.paused and g.owns_skill_pause() and b.tick==old_tick and b.food==food and b.commands_left==uses and not app.guide_seen("skill.cast"),"arming isn't a cast and keeps lesson paused")
	if kind in ["course_skip","course_skip_click"]:
		if kind=="course_skip_click": await click(screen(g.close_button))
		else: await keyboard(KEY_SPACE)
		check(not app.paused and app.aim_tool.is_empty() and app.guide_seen("skill.pass") and b.food==food and b.commands_left==uses,"manual resume dismisses aim and the exercise for free")
		return
	var empty: Vector2=v.board.get_global_transform_with_canvas()*Vector2(850,350)
	await click(empty)
	check(app.paused and app.aim_tool=="whistle_focus" and b.food==food and b.commands_left==uses and b.report.commands.size()==old_casts,"empty ground retains lesson and lets player try again")
	await keyboard(KEY_ESCAPE)
	check(app.aim_tool.is_empty() and app.paused and g.owns_skill_pause(),"Esc cancels aim, not the tutorial pause")
	await keyboard(KEY_W if large else KEY_Q)
	var second: Dictionary=b.enemies.back()
	var target := unit_cursor(v,second)
	await mouse_move(target)
	await expected("skill.cast","G003_085_aimed")
	check(v.skill_aim_sample.get("id",-1)==second.id and g.anchor==g.control_rect(v.tool_buttons[slot]),"lesson shows real reticle and second enemy")
	await click(target)
	await frames()
	check(not app.paused and not g.owns_skill_pause() and app.guide_seen("skill.cast") and b.tick>old_tick,"successful cast unfreezes simulation")
	check(b.food==food-m.ACTIVE_SKILL_FOOD_COST and b.commands_left==uses-1 and b.report.commands.size()==old_casts+1 and b.report.commands.back().targets==[second.id],"cost charged exactly once for the selected enemy")
	await capture("G003_09_resumed")
	app.request_save()
	for i in 100:
		app.poll_save()
		if app.save_thread==null and app.pending_save.is_empty(): break
		await process_frame
	check(app.flush_save(),"save the completed exercise")
	var load_check: Dictionary=app.store.load_state()
	check(not load_check.is_empty() and load_check.battle.tools==b.tools and "guide1.skill.cast" in load_check.settings.s5_tutorials,"stored both slot configuration and learning progress")
	if kind=="course_retry":
		# Exercise the production defeat transition using an isolated low-HP fixture.
		b.hp=0
		app.combat_step()
		check(b.phase=="defeat" and m.retry_wave_number()==1,"first-wave retry exists with the new slot format")
		app._retry_failed_wave()
		b=m.state.battle
		check(b.phase=="prep" and b.wave==0 and b.tools==["whistle_focus",""] and b.report.commands.is_empty(),"wave retry retains chosen skill but rewinds spent resources")
		check(not app.paused and app.guide_seen("skill.cast"),"finished lesson survives rollback with no stuck pause")
		check(m.place("bigmouth",p),"rebuild first-wave guardian")
		app.start_or_resume()
		app.set_process(false)
		for i in 120:
			if b.spawn_cursor>=2 or app.paused:break
			app.combat_step()
		check(b.spawn_cursor==2 and not app.paused,"already learnt lesson never pauses the replay")
		app.set_process(true)
		await keyboard(KEY_SPACE)
		var manually_paused_tick: int=b.tick
		await keyboard(KEY_Q)
		await click(unit_cursor(v,b.enemies.back()))
		check(app.paused and not g.owns_skill_pause() and b.tick==manually_paused_tick and b.report.commands.size()==1,"casting normally cannot dismiss a manual pause")
		return
	m.state.profile.cleared.append("G003")
	m.unlock_clear("G003")
	app.new_mission(false,"G004")
	app.clear_notice()
	check(m.state.battle.tools[slot]=="whistle_focus","equipped choice carries")
	await expected("leafy","G004_01_switch_seed")
	var seed: Vector2=g.get_global_transform_with_canvas()*g.anchor.get_center()
	await click(seed,MOUSE_BUTTON_RIGHT)
	check(app.modal_open,"right click empty field opens real seed sheet")
	var choices: Array = app.modal.find_children("*","Button",true,false)
	for choice: Button in choices:
		if choice.text=="播种叶菜" and not choice.disabled:
			await click(screen(choice))
			break
	check(m.state.battle.plot_crops.has("leafy") and app.guide_seen("leafy"),"select and plant unlocked alternate seed")
	await capture("G004_02_leafy")

func aim_contract() -> void:
	var m: RefCounted=app.model
	var v: Control=app.main_view
	var b: Dictionary=m.state.battle
	await keyboard(KEY_Q)
	check(app.aim_tool.is_empty(),"no aiming while preparing with an empty slot")
	for id in ["G001","G002","G003","G004","G005"]:
		m.state.profile.cleared.append(id)
		m.unlock_clear(id)
	app.new_mission(false,"G006")
	m.state.settings.tutorial=false
	b=m.state.battle
	m.farm(0)
	check(m.equip_tools(["whistle_focus","radish_aid"]) and m.place("bigmouth",0) and m.place("bigmouth",1),"authored level with both skills and actual placements")
	await keyboard(KEY_Q)
	check(app.aim_tool.is_empty(),"even equipped slots cannot aim in preparation")
	check(m.start_wave(),"start combat fixture")
	app.clear_notice()
	m.state.settings.auto_aim_pause=true
	app.paused=false
	app.set_process(false)
	await keyboard(KEY_Q)
	check(not app.paused and app.aim_tool=="whistle_focus","old auto-pause preference never stops live battle when aiming")
	await keyboard(KEY_Q)
	app.paused=true
	app.set_process(true)
	var row: Dictionary=m.wave_queue().front()
	m.combat.spawn(row)
	m.combat.spawn(row)
	var first: Dictionary=b.enemies[0]
	var second: Dictionary=b.enemies[1]
	first.distance=160.0
	second.distance=220.0
	v.refresh()
	v.sync_actors()
	await frames()
	var food: int=b.food
	var charges: int=b.commands_left
	var aim_at := unit_cursor(v,second)
	await keyboard(KEY_Q)
	check(app.aim_tool=="whistle_focus" and app.paused and b.food==food and b.commands_left==charges and b.report.commands.is_empty(),"Q only arms, manual pause preserved")
	var echo := InputEventKey.new()
	echo.keycode=KEY_Q
	echo.pressed=true
	echo.echo=true
	root.push_input(echo,true)
	check(app.aim_tool=="whistle_focus","held-key echoes never toggle aim")
	await mouse_move(aim_at)
	check(v.skill_aim_sample.get("id",-1)==second.id,"nearest enemy by visible point, not next exit")
	second.distance=first.distance
	v.sync_actors()
	b.enemies.reverse()
	await mouse_move(unit_cursor(v,first))
	check(v.skill_aim_sample.get("id",-1)==first.id,"equal distances choose lower ID, independent of list order")
	var prior_burrow: String=first.burrow_state
	first.burrow_state="underground"
	v.sync_actors()
	await mouse_move(unit_cursor(v,second))
	check(v.skill_aim_sample.get("id",-1)==second.id,"ignores burrowed nearer enemy")
	first.burrow_state=prior_burrow
	await keyboard(KEY_Q)
	check(app.aim_tool.is_empty() and app.paused,"repeat same Q cancels")
	await click(screen(v.tool_buttons[0]))
	check(app.aim_tool=="whistle_focus","slot starts same targeting as the key")
	await keyboard(KEY_W)
	check(app.aim_tool=="radish_aid" and b.food==food and b.commands_left==charges,"switching slots does not fire")
	var near_guard: Dictionary=b.guardians[0]
	var other_guard: Dictionary=b.guardians[1]
	var guard_at := unit_cursor(v,near_guard)
	await click(guard_at)
	check(app.aim_tool=="radish_aid" and b.report.commands.is_empty() and b.food==food,"a full-health guard isn't a valid healing target")
	await click(guard_at,MOUSE_BUTTON_RIGHT)
	check(app.aim_tool.is_empty() and not app.modal_open and b.guardians.size()==2,"right click cancels first, no inspection or removal")
	await keyboard(KEY_W)
	await keyboard(KEY_ESCAPE)
	check(app.aim_tool.is_empty() and app.paused and not app.modal_open,"Esc cancels without resuming")
	near_guard.hp-=7
	other_guard.hp-=13
	var old: int=near_guard.hp
	await keyboard(KEY_W)
	await mouse_move(guard_at)
	check(v.skill_aim_sample.get("id",-1)==near_guard.id,"heals the closest hurt guard, not lowest HP elsewhere")
	await capture("W_aim")
	await click(guard_at)
	check(near_guard.hp>old and b.report.commands.size()==1 and b.report.commands[0].targets==[near_guard.id] and b.food==food-m.ACTIVE_SKILL_FOOD_COST and b.commands_left==charges-1,"left press/release applies healing and charges exactly once")
	check(app.paused and app.aim_tool.is_empty(),"successful normal healing respects manual pause")
	await keyboard(KEY_Q)
	await click(screen(v.get_node("SettingsButton")))
	check(app.modal_open and app.aim_tool.is_empty() and b.report.commands.size()==1,"toolbar UI does not cast and opening modal clears aim")
	app.close_modal()
	await keyboard(KEY_Q)
	await click(screen(v.restart_button))
	check(app.modal_open and app.aim_tool.is_empty(),"restart confirmation clears aim")
	await keyboard(KEY_ESCAPE)
	check(app.aim_tool.is_empty() and not app.modal_open,"cancelling restart doesn't restore stale aim")
	await keyboard(KEY_Q)
	await keyboard(KEY_SPACE)
	check(not app.paused and app.aim_tool.is_empty(),"resume clears stale aim")
	app.paused=true
	var backed_up: int=b.food
	b.food=0
	await keyboard(KEY_Q)
	check(app.aim_tool.is_empty(),"no food prevents aim")
	b.food=backed_up
	var left: int=b.commands_left
	b.commands_left=0
	await keyboard(KEY_Q)
	check(app.aim_tool.is_empty(),"no charges prevents aim")
	b.commands_left=left
	await keyboard(KEY_Q)
	check(app.aim_tool=="whistle_focus","ready again after resource fixture")
	app.on_focus_exited()
	check(app.aim_tool.is_empty(),"focus loss cancels reticle")
	await keyboard(KEY_Q)
	b.hp=0
	app.combat_step()
	check(b.phase=="defeat" and app.aim_tool.is_empty(),"result clears reticle")
	app.clear_battle_result()
	app.new_mission(false,"G005")
	check(m.state.battle.level=="G005" and app.aim_tool.is_empty(),"change of level preserves no aiming state")
	b=m.state.battle
	if "bean_bomb" not in m.state.profile.tools: m.state.profile.tools.append("bean_bomb")
	m.farm(0)
	check(m.equip_tools(["bean_bomb","radish_decoy"]) and m.place("bigmouth",0) and m.start_wave(),"ground and road skills equipped through valid loadout")
	app.paused=true
	var area_row: Dictionary=m.wave_queue().front()
	m.combat.spawn(area_row)
	b.enemies[0].distance=45.0
	v.refresh()
	v.sync_actors()
	var road: Vector2=m.enemy_position(b.enemies[0])
	var road_screen: Vector2=v.board.get_global_transform_with_canvas()*road
	var initial_cost: int=b.food
	var initial_uses: int=b.commands_left
	await keyboard(KEY_W)
	await click(v.board.get_global_transform_with_canvas()*Vector2(720,500))
	check(app.aim_tool=="radish_decoy" and b.food==initial_cost and b.commands_left==initial_uses and b.report.commands.is_empty(),"road skill rejects off-road confirmation without spending")
	await click(road_screen)
	check(b.report.commands.size()==1 and b.report.commands[0].id=="radish_decoy" and b.food==initial_cost-m.ACTIVE_SKILL_FOOD_COST,"road-targeted skill casts on a legal click")
	await keyboard(KEY_Q)
	await mouse_move(road_screen)
	await capture("Q_area_aim")
	await click(road_screen)
	check(b.report.commands.size()==2 and b.report.commands[1].id=="bean_bomb" and b.commands_left==initial_uses-2,"ground skill uses original confirmed area and one charge")

func refresh_walk(large: bool) -> void:
	var m: RefCounted = app.model
	var v: Control = app.main_view
	var g: Control = app.field_guide
	if large:
		m.state.settings.large_text=true
		m.state.settings.reduced_motion=true
		app.main_size=Vector2i(960,540)
		root.size=app.main_size
		app.refresh_text_size()
		await frames(8)
	await expected("M01","initial")
	app.open_settings()
	check(not g.visible, "opening modal retires the old hitbox synchronously")
	await frames()
	for control in app.modal.find_children("*","Button", true,false):
		check(control.text!="地图编辑器","no player editor in settings")
	await capture("no_editor")
	app.close_modal()
	app.clear_notice()
	app.notify("成就达成 · 小院开场")
	await frames()
	var rect: Rect2 = app.toast_back.get_rect()
	var board: Rect2 = v.board.get_rect()
	check(board.encloses(rect) and is_equal_approx(rect.position.y,board.position.y + 12),"achievement inside board near top")
	check(absf(rect.get_center().x-board.get_center().x)<1 and v.command_note.visible,"achievement centred over board, not in dock")
	await capture("achievement")
	app.clear_notice()
	app.notify("守位已调整")
	check(app.toast_back.get_rect()==v.command_note.get_rect(),"ordinary notice still in command dock")
	app.clear_notice()
	app.open_arcade_hub()
	await frames()
	app.notify("成就达成 · 花园试手")
	check(app.toast_back.position.y == 12 and Rect2(Vector2.ZERO,app.root.size).encloses(app.toast_back.get_rect()),"arcade top safe")
	await capture("achievement_hub")
	app.clear_notice()
	app.close_arcade_hub()
	for id in ["G001"]:
		if not id in m.state.profile.cleared: m.state.profile.cleared.append(id)
	app.new_mission(false,"G002")
	app.clear_notice()
	await frames()
	var b: Dictionary = m.state.battle
	check(b.level=="G002","fixture enters G002")
	await click(screen(character("bigmouth")))
	var pad: int = Rules.recommend(m,"bigmouth", Rules.lanes(m)).pad
	await click(v.board.get_global_transform_with_canvas()*m.pad_position(pad))
	await expected("shift","G002_guard")
	if b.guardians.is_empty(): return
	var cost: int=b.food
	var actor: Dictionary=b.guardians[0]
	await click(v.board.get_global_transform_with_canvas()*m.pad_position(pad))
	await expected("destination","G002_move")
	if not g.visible: return
	var to: Vector2 = g.get_global_transform_with_canvas()*g.anchor.get_center()
	await click(to)
	check(actor.pad!=pad and b.food==cost and app.guide_seen("shift"),"move via highlighted empty pad, no charge")
	app.clear_notice()
	await expected("recall","G002_refund_tip")
	await click(v.board.get_global_transform_with_canvas()*m.pad_position(actor.pad),MOUSE_BUTTON_RIGHT)
	await expected("refund","G002_refund")
	var sell:=app.modal_actions.get_node_or_null("RecallGuardian") as Button
	if sell==null:
		check(false,"missing refund action")
		return
	check(g.anchor==g.control_rect(sell) and b.food==cost and b.guardians.size()==1,"menu tutorial does not sell")
	for sibling in app.modal_actions.get_children():
		if sibling is Button: check(not g.bubble.get_rect().intersects(g.control_rect(sibling)), "all actions stay readable including Close")
	var close: Button
	for control in app.modal_actions.get_children():
		if control is Button and control!=sell: close=control
	check(close!=null,"close is available without selling")
	if close!=null: await click(screen(close))
	check(not app.modal_open and b.guardians.size()==1 and b.food==cost and app.guide_seen("recall"),"view refund then close without selling")
	await expected("lanes","G002_after_refund")
	await click(v.board.get_global_transform_with_canvas()*m.pad_position(actor.pad),MOUSE_BUTTON_RIGHT)
	var refund: int=m.recall_refund(actor)
	sell=app.modal_actions.get_node_or_null("RecallGuardian")
	await click(screen(sell))
	check(b.guardians.is_empty() and b.food==cost+refund,"explicit release refunds exactly once")
	for id in ["G002","G003","G004"]: m.state.profile.cleared.append(id)
	app.new_mission(false,"G005")
	app.clear_notice()
	await expected("levels.entry","G005_intro")
	var entry := v.find_child("BattleLevels",true,false) as Button
	check(g.anchor==g.control_rect(entry),"real levels button")
	await click(screen(entry))
	await frames()
	check(app.modal_open and app.guide_seen("levels.entry") and app.modal.find_child("CampaignLevel_G005",true,false)!=null,"entry opens chapter grid")
	for control in app.modal_actions.get_children():
		if control is Button: check(control.text!="地图编辑器","no player editor in campaign")
	await capture("G005_levels")
	app.close_modal()
	await frames()
	check(g.current!="levels.entry","does not loop when returning from grid")
	for mode in ["garden","pet"]:
		app.switch_mode(mode)
		await frames()
		app.clear_notice()
		app.notify("成就达成 · 小院开场")
		await frames()
		var canvas:=Rect2(Vector2.ZERO,Vector2(app.companion_window.content_scale_size))
		check(app.toast_back.position.y==12 and canvas.encloses(app.toast_back.get_rect()),mode+" achievement top safe")
		await capture("achievement_"+mode)
		app.clear_notice()
	app.switch_mode("main")
	await frames()
	check(Rules.valid_list(m.state.settings.s5_tutorials),"newly observed steps remain valid")

func failed_restart() -> void:
	var m: RefCounted = app.model
	var guide: Control = app.field_guide
	for attempt in 2:
		var b: Dictionary=m.state.battle
		if b.phase!="prep": break
		check(m.place("bigmouth",0) and m.start_wave(),"start retry fixture")
		b.hp=1
		app.paused=true
		for i in 120:
			m.tick()
			if not b.enemies.is_empty(): break
		if b.enemies.is_empty():
			check(false,"enemy for leak")
			return
		b.enemies.front().distance=m.path_length(b.enemies.front().lane)-.01
		m.tick()
		check(b.phase=="defeat" and m.defeat_pending(),"actual endpoint and pending retry")
		if b.phase!="defeat": return
		check(app.commit("",""),"defeat saved")
		app.show_result()
		await expected("M07","07_retry_"+str(attempt))
		check(("挪" in guide.raw_copy)==(attempt>0),"only advise after two failures")
		var retry: Control=app.modal_actions.get_node_or_null("ResultRetryWave")
		if retry == null:
			check(false,"retry available")
			return
		await click(screen(retry))
		app.clear_notice()
		await frames()
		check(m.state.battle.phase=="prep" and m.state.battle.guardians.is_empty(),"restored deployment")
		check(guide.current=="M01","retry derives current state")
	await click(screen(guide.skip_button))
	check(not guide.visible and app.guide_seen("skip.main"),"skip chapter persists for attempt")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" in args or DirAccess.dir_exists_absolute(PROFILE):
		quit(2)
		return
	report = args[0]
	var kind := str(args[1]) if args.size() > 2 else "new"
	if kind in ["older", "mid"]:
		prepare_old(kind)
	await boot()
	var b: Dictionary = app.model.state.battle
	check(not app.modal_open and not app.store.blocked, "player entry")
	check(b.level == ("G006" if kind == "older" else "G001"), "expected level")
	check(b.phase == ("battle" if kind == "mid" else "prep"), "expected phase")
	if kind in ["older","mid"]:
		check(not app.field_guide.visible and not app.guide_enabled("main"),"old save untouched")
	if kind in ["t1","large"]:
		await play_t1(kind=="large")
	elif kind in ["refresh","refresh_large"]: await refresh_walk(kind=="refresh_large")
	elif kind.begins_with("course"): await practice_course(kind)
	elif kind=="aim_contract": await aim_contract()
	elif kind == "loss": await failed_restart()
	else: await capture(kind)
	check(app.flush_save(), "worker stopped")
	var result := {"assertions":checks,"failures":failures,"evidence":evidence}
	var out := FileAccess.open(report,FileAccess.WRITE)
	out.store_string(JSON.stringify(result, "  "))
	out.close()
	print("GUIDE ", checks, " checks ", failures.size(), " failures")
	quit(int(not failures.is_empty()))
