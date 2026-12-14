extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
class FailingStore:
	extends "res://scripts/garden_guard/save_store.gd"
	var fail_next=true
	func save(s: Dictionary) -> bool:
		if fail_next:fail_next=false;error="故障注入：磁盘写入失败";return false
		return super.save(s)
var app: Node
var assertions=0
var failures=[]
var metrics={}
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func frames() -> void:
	await process_frame;await process_frame;await process_frame
func click(win: Window,p: Vector2) -> void:
	var motion=InputEventMouseMotion.new();motion.position=p;win.push_input(motion,true)
	var down=InputEventMouseButton.new();down.position=p;down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;win.push_input(down,true)
	var up=InputEventMouseButton.new();up.position=p;up.button_index=MOUSE_BUTTON_LEFT;win.push_input(up,true);await frames()
func click_exit() -> void:
	var toolbar=app.desktop_view.find_child("ArcadeToolbar",true,false)
	var button=toolbar.get_node("Exit") as Button if toolbar!=null else null
	check(button!=null,"arcade exit button is present")
	if button!=null:await click(app.companion_window,button.get_global_rect().get_center())
func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	app.current_window().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_usability_"+name+".png")
func find_text(node: Node,needle: String) -> bool:
	if (node is Label or node is Button) and needle in node.text:return true
	for child in node.get_children():
		if find_text(child,needle):return true
	return false
func find_button(node: Node,title: String) -> Button:
	if node is Button and node.text==title:return node
	for child in node.get_children():
		var found=find_button(child,title)
		if found!=null:return found
	return null
func fresh_game(kind: String) -> void:
	app.model.camp_goals.stop_activity();app.model.camp_goals.animate("idle");app.model.state.camp.sleep=false
	check(app.model.camp_goals.start_activity_legacy(kind),"start "+kind)
	app.resize_companion()
	app.companion_window.grab_focus()
	await frames()
func model_checks() -> void:
	var m=Model.new();m.start_mission();m.state.mode="pet";var c=m.state.camp;var goals=m.camp_goals;var store=Store.new();store.folder="user://usability_model"
	check(m.stats("bigmouth").radius==96 and m.stats("longneck").radius==224,"melee and ranged rebalance")
	goals.start_activity_legacy("play_pea");var a=c.activity
	check(store.valid(m.state),"new arcade save valid: "+store.error)
	a.pea={"x":180.0,"y":151.0};goals.activity_input(Vector2(180,151))
	check(a.score==0,"mouse moves guardian, clicking a seed cannot score")
	goals.activity_tick(.02);check(a.score==1 and a.pea.is_empty() and a.feedback_for>0,"physical catch commits score and overhead feedback")
	a.paused=true;var before=a.duplicate(true);goals.activity_tick(1);check(a==before,"pause freezes timer physics and scoring");a.paused=false
	a.score=Arcade.GOALS.play_pea[-1];a.elapsed=29.99;m.state.profile.supply=0;goals.activity_tick(.05)
	check(c.activity.is_empty() and c.activity_result.score==Arcade.GOALS.play_pea[-1] and m.state.profile.supply==2,"seed thresholds award two first-time supplies")
	check(c.activity_done.size()==1 and c.play_rewards.size()==2,"one completion and persistent reward identities")
	check(store.save(m.state),"result atomically saved: "+store.error);var loaded=store.load_state();check(loaded!=null and loaded.camp.play_rewards==c.play_rewards,"reward identities survive reload")
	goals.finish_activity();check(m.state.profile.supply==2,"completion cannot repeat")
	goals.stop_activity();goals.start_activity_legacy("play_pea");a=c.activity;a.score=Arcade.GOALS.play_pea[-1];a.elapsed=29.99;goals.activity_tick(.1)
	check(m.state.profile.supply==2 and c.activity_result.reward==0,"replaying thresholds cannot farm supplies")
	goals.stop_activity();goals.start_activity_legacy("play_ball");a=c.activity
	check(store.valid(m.state),"ball save with velocity and bricks valid: "+store.error)
	a.ball=[50.0,115.0];a.velocity=[0.0,-120.0];goals.activity_tick(.05)
	check(a.score==5 and a.bricks[8].hp==0 and a.velocity[1]>0,"ball collision destroys brick and reflects")
	a.ball=[a.pet_x,175.5];a.velocity=[0.0,130.0];goals.activity_tick(.02)
	check(a.velocity[1]<0 and a.lives==3,"paddle collision reflects upward without life loss")
	a.ball=[20.0,198.0];a.velocity=[0.0,130.0];goals.activity_tick(.02)
	check(a.lives==2 and a.ball[1]<170,"miss loses a life and relaunches")
	a.score=60;a.elapsed=29.99;goals.activity_tick(.05)
	check(not c.activity.is_empty() and a.elapsed>30,"legacy breakout continues past its old deadline")
	a.lives=1;a.ball=[20.0,198.0];a.velocity=[0.0,130.0];m.state.profile.supply=3;goals.activity_tick(.05)
	check(c.activity_result.full and not "play_ball_30" in c.play_rewards,"full supply preserves unclaimed milestones")
	goals.stop_activity();goals.start_activity_legacy("play_ball");a=c.activity;a.score=60;a.lives=1;a.ball=[20.0,198.0];a.velocity=[0.0,130.0];m.state.profile.supply=0;goals.activity_tick(.05)
	check(m.state.profile.supply==2 and c.play_rewards.size()==4,"ball milestone rewards after capacity freed")
	goals.stop_activity();goals.start_activity_legacy("play_pea");var rewards=c.play_rewards.duplicate();var records=c.activity_records.size();goals.stop_activity()
	check(c.play_rewards==rewards and c.activity_records.size()==records,"early exit gives no completion or reward")
	goals.start_activity_legacy("play_ball");check(store.save(m.state),"active game save passes validation");loaded=store.load_state();check(loaded.camp.activity==Model.normalize(c.activity),"active physics restored exactly")
	var bad=m.state.duplicate(true);bad.camp.activity.velocity=[9999,1];check(not store.valid(bad),"invalid physics rejected")
	bad=m.state.duplicate(true);bad.camp.play_rewards=["play_pea_100","play_pea_100"];check(not store.valid(bad),"duplicate milestone rejected")
	# Upgrade an actual old activity shape without granting an old completion twice.
	c.activity={"id":c.activity_counter,"kind":"play_pea","actor":"bigmouth","elapsed":5.0,"score":1,"easy":false,"paused":false,"spawn":2,"pea":{},"bowl_x":160.0,"ball":[180.0,155.0],"pet_x":80.0,"rng":12345}
	check(store.valid(m.state),"old 1.3.2 activity accepted");goals.activity_tick(.1);check(c.activity.version==2 and c.activity.score==1,"old activity upgrades in place")
	check(store.valid(m.state),"upgraded activity valid: "+store.error)
func run() -> void:
	model_checks()
	app=load("res://scenes/garden_guard/app.tscn").instantiate();app.store.folder="user://usability_app";root.add_child(app);await frames()
	app.model.state=app.model.fresh();app.model.start_mission();app.model.state.settings.tutorial=false;app.main_view.rebuild();await frames()
	for btn in app.main_view.guard_buttons:
		var id=btn.actor_id
		if not id in app.model.state.profile.unlocked:
			var gate: String = app.model.campaign.progression.recruit_after.get(id, "")
			var number := int(gate.substr(1))
			var caption := btn.get_node_or_null("RecruitCost") as Label
			var preview := btn.get_node_or_null("GuardPreview_" + id) as Button
			check(btn.disabled and caption != null and caption.text == "通关第%d关" % number
				and "通关第 %d 关" % number in btn.tooltip_text
				and preview != null and not preview.disabled,
				"locked guardian keeps a readable prerequisite and independently clickable preview " + id)
	check(app.ui_theme.get_color("font_disabled_color","Button").a==1,"locked text stays opaque")
	app.show_levels();await frames()
	var locked_level: Dictionary = app.model.campaign.levels.G009
	var locked_cards: Array = app.modal.find_children("*", "Button", true, false).filter(func(button):
		return button.disabled and button.tooltip_text.begins_with(locked_level.name + "\n"))
	check(find_text(app.modal, locked_level.name) and locked_cards.size() == 1
		and "先通关 第 %d 关" % int(str(locked_level.unlock_after).substr(1)) in locked_cards[0].tooltip_text
		and not str(locked_level.unlock_after) in locked_cards[0].tooltip_text,
		"locked campaign level retains its name and prerequisite")
	await shot("locked_levels");app.close_modal();await frames();await shot("locked_guards")
	check(not find_text(app.main_view,"道路布局") and not app.s4_menu.has_method("gate_preview"),"no road layout selector remains");await shot("simultaneous_roads")
	app.model.farm(0);app.model.place("bigmouth",0);app.model.start_wave();app.model.state.settings.auto_aim_pause=true;app.paused=false;app.focused=true
	var tick=app.model.state.battle.tick;app.begin_aim("whistle_focus");check(not app.paused,"Q targeting ignores old auto-pause preference")
	await create_timer(.15).timeout;check(app.model.state.battle.tick>tick,"battle advances while targeting");app.cancel_aim()
	app.paused=true;app.begin_aim("radish_aid");app.cancel_aim();check(app.paused,"cancel targeting preserves explicit pause")
	app.switch_mode("pet");await frames();await fresh_game("play_pea")
	check(not app.companion_window.unfocusable,"explicit minigame accepts keyboard focus")
	var original_x=app.model.state.camp.activity.pet_x;var right=InputEventKey.new();right.keycode=KEY_RIGHT;right.pressed=true;app.companion_window.push_input(right,true)
	check(app.model.state.camp.activity.pet_x>original_x,"short keyboard tap moves guardian even within one render frame")
	var a=app.model.state.camp.activity;a.pea={"x":a.pet_x,"y":100.0};app.desktop_view.refresh();await shot("seed_game")
	check(not find_text(app.desktop_view,"暂停") and not find_text(app.desktop_view,"继续"),"legacy activity omits pause and resume controls")
	for key in [KEY_P,KEY_SPACE]:
		var event=InputEventKey.new();event.keycode=key;event.pressed=true;app.companion_window.push_input(event,true)
		check(not a.paused,"old pause shortcut leaves the activity running")
	app.minimize_to_tray();var elapsed: float=a.elapsed;app._process(.25)
	check(a.elapsed==elapsed and not a.paused,"minimizing suspends the activity clock")
	app.restore_from_tray();await frames()
	app.switch_mode("main");elapsed=a.elapsed;app._process(.25)
	check(a.elapsed==elapsed and not a.paused,"switching to main suspends the activity clock")
	app.switch_mode("pet");await frames()
	await click_exit();check(app.model.state.camp.activity.is_empty() and app.companion_window.content_scale_size==app.desktop_view.PetLife.CANVAS,"actual GUI exit restores pet size")
	await fresh_game("play_ball");await shot("ball_game")
	await click_exit();check(app.model.state.camp.activity.is_empty(),"ball exit button works")
	await fresh_game("play_pea");a=app.model.state.camp.activity;a.score=Arcade.GOALS.play_pea[-1];a.elapsed=29.99;app.model.camp_goals.activity_tick(.05);await frames();app.desktop_view.refresh();await shot("result")
	check(app.desktop_view.activity_open() and app.model.state.camp.activity.is_empty(),"completion screen remains until player leaves")
	await click_exit();check(not app.desktop_view.activity_open(),"result return closes both result and game")
	await fresh_game("play_bubble")
	check(not find_text(app.desktop_view,"暂停") and not find_text(app.desktop_view,"继续"),"version 3 arcade view omits pause and resume controls")
	var legacy: Dictionary=app.model.state.camp.activity
	var previous_coins: int=app.model.state.profile.coins
	legacy.elapsed = 59.95
	app.minimize_to_tray()
	app._process(.25);await frames()
	check(app.minimized_to_tray or app.companion_window.mode==Window.MODE_MINIMIZED,"active cabinet stays minimized")
	check(legacy.elapsed == 59.95 and app.model.state.profile.coins == previous_coins,
		"minimizing neither advances nor pays a legacy game")
	app.restore_from_tray();await frames()
	app._process(.25)
	check(legacy.elapsed > 60.0 and not legacy.ended, "legacy bubble game keeps playing past the old deadline")
	legacy.grid = [{"row": 6, "col": 5, "color": 1}]
	Arcade.attach_bubble(legacy, Arcade.bubble_position({"row": 7, "col": 5}), 0)
	app._process(.02);await frames()
	check(app.model.state.camp.activity_result.get("id") == legacy.id,
		"the legacy bubble game settles on the failure line")
	var save_deadline := Time.get_ticks_msec()+3000
	while (app.save_thread!=null or not app.pending_save.is_empty()) and Time.get_ticks_msec()<save_deadline:
		await process_frame
	var saved: Variant=app.store.load_state()
	check(saved!=null and saved.camp.activity_result.get("id")==legacy.id,"natural arcade result is saved")
	check(app.companion_window.content_scale_size == Vector2i(480,400), "window fits the legacy result")
	app.desktop_view.exit_activity()
	# Exercise real asynchronous saves while the main window renders.
	app.switch_mode("main");app.preview=false;app.paused=true;var durations=[]
	for i in range(150):
		var began=Time.get_ticks_usec()
		if i%30==0:app.model.state.settings.volume=float(i)/150;app.commit("保存性能回归","")
		await process_frame;durations.append((Time.get_ticks_usec()-began)/1000.0)
	check(app.flush_save() and app.store.save(app.model.state),"all queued saves drain before final atomic save")
	durations.sort();metrics={"save_render_frame_median_ms":durations[75],"save_render_frame_p95_ms":durations[142],"save_render_frame_max_ms":durations[-1]}
	check(durations[142]<100,"save/render p95 remains below 100ms on test machine")
	var final=app.store.load_state();check(final!=null and final.camp.activity_done==app.model.state.camp.activity_done,"last queued game completion persisted")
	check(final.settings.volume==app.model.state.settings.volume,"latest coalesced user settings persisted")
	var original_folder=app.store.folder;app.store=FailingStore.new();app.store.folder=original_folder;app.request_save()
	while app.save_thread!=null:app.poll_save();await process_frame
	await frames();check(app.save_failure and app.paused and app.modal_open,"background write failure pauses and presents recovery")
	app.store.folder=original_folder;var retry=find_button(app.modal,"重试保存");check(retry!=null,"save recovery is accessible")
	if retry!=null:retry.pressed.emit()
	check(not app.save_failure and not app.autosave_error and not app.modal_open,"successful retry clears background failure flags")
	check(app.commit() and app.flush_save(),"saving resumes after recovery")
	app.preview=true;app.audio.stop_all();var report={"assertions":assertions,"failures":failures,"metrics":metrics};var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close();print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
func _initialize() -> void:call_deferred("run")
