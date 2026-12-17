extends SceneTree
## S7 campaign navigation. Real AppScene and isolated persistent profile; no desktop hooks.
const Scene = preload("res://scenes/garden_guard/app.tscn")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var app: Node
var failures := []
var assertions := 0
var trace := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, name: String) -> void:
	assertions+=1
	if not ok:
		failures.append(name)
		print("FAIL: ",name)

func find_button(text: String) -> Button:
	for button in app.modal.find_children("*","Button",true,false):
		if button.text==text and not button.disabled:
			return button
	return null

func click(text: String) -> void:
	var btn:=find_button(text)
	check(btn!=null,"enabled: "+text)
	if btn!=null:
		btn.pressed.emit()

func card(id: String) -> void:
	app.main_view.get_node("LevelPlaque").pressed.emit()
	var title: String = app.model.level(id).name
	for button in app.modal.find_children("*","Button",true,false):
		if button.tooltip_text.begins_with(title+"\n"):
			check(not button.disabled,"unlocked: "+id)
			if not button.disabled:
				button.pressed.emit()
			return
	check(false,"level card: "+id)

func first_clear() -> void:
	var m=app.model
	var view=app.main_view
	var b: Dictionary=m.state.battle
	var coins: int=m.state.profile.coins
	check(b.level=="G001" and b.phase=="prep" and b.route.paths.size()==1 and m.campaign.ids().size()==300,"new player starts on single-route G001")
	view.start.pressed.emit()
	check(b.phase=="prep","no start without an attacker")
	view.plot_action(0)
	check(b.harvest_count==1 and b.food>4,"first harvest")
	for pad in [0,2,4,6]:
		if b.food<m.definition("bigmouth").cost:
			break
		check(view.select_recruit("bigmouth"),"select attacker")
		view.drop_actor("bigmouth",pad)
	check(b.guardians.size()>=2,"deploy from recruit panel")
	var waves:=0
	for n in 16:
		if b.phase=="prep":
			view.start.pressed.emit()
			if b.phase!="battle":
				break
			waves+=1
			if waves==1:
				view.start.pressed.emit()
				check(app.paused,"pause")
				view.start.pressed.emit()
				check(not app.paused,"resume")
			while b.phase=="battle" and b.tick<1800:
				if not app.combat_step():
					break
		elif b.phase=="reward":
			app.reward_ready_at=0
			if not app.reward_buttons.is_empty():
				app.reward_buttons.front().pressed.emit()
			else:
				break
		else:
			break
	trace.first={"phase":b.phase,"waves":waves,"hp":b.hp,"coins":m.state.profile.coins-coins,"food":b.food}
	check(b.phase=="victory" and waves==m.level().waves.size(),"actual G001 clear")
	check(m.state.profile.coins-coins==b.get("coins_earned",-1) and b.id in m.state.profile.settled,"single first-clear payment")
	check(app.next_level_id()=="G002" and m.available_level("G002"),"next mission unlocked")
	app.clear_battle_result()
	app.close_modal()
	app.start_or_resume()
	click("下一关")
	check(m.state.battle.level=="G002","result to G002")

func navigation() -> void:
	var m=app.model
	var view=app.main_view
	check(view.select_recruit("bigmouth"),"carry recruit")
	card("G001")
	trace.carry={"id":m.state.battle.id,"level":m.state.battle.level,"selected":view.selected,"preview":view.recruit_preview.visible}
	check(m.state.battle.level=="G001" and view.selected=="" and not view.recruit_preview.visible,"no carried recruit after card change")
	view.cancel_drag()
	check(view.select_recruit("bigmouth"),"carry before retry")
	app.show_levels()
	var before_retry: Dictionary = m.state.battle
	click("重玩本关")
	check(is_same(before_retry,m.state.battle) and find_button("取消")!=null, "ordinary replay waits for confirmation")
	click("确认")
	check(m.state.battle.id!=before_retry.id and m.state.battle.level=="G001", "confirmed ordinary restart")
	check(view.selected.is_empty() and not view.recruit_preview.visible,"no carried recruit after retry")
	view.cancel_drag()
	app.show_levels()
	click("挑战重打")
	var changed:=false
	for btn in app.modal.find_children("*","Button",true,false):
		if btn.text=="选择" and btn.get_parent().find_children("*","Label",true,false).any(func(l):return l.text=="丰收忙碌"):
			btn.pressed.emit()
			changed=true
			break
	check(changed and app.s4_menu.pending_modifier=="rich","select rich in advanced menu")
	click("取消")
	card("G002")
	card("G001")
	var b: Dictionary=m.state.battle
	trace.normal={"modifier":b.modifier,"queue":m.wave_queue().size(),"food":b.food}
	check(b.modifier=="" and m.wave_queue()==m.campaign.level("G001").waves[0].spawns,"cancelled challenge does not leak into ordinary entry")
	app.show_levels()
	click("挑战重打")
	m.state.profile.supply=1
	app.s4_menu.pending_modifier="rich"
	app.s4_menu.mission("G001")
	click("带1份补给 · 出征")
	b=m.state.battle
	check(b.modifier=="rich" and m.wave_queue().size()==4 and b.assist_used and m.state.profile.supply==0,"explicit modifier with supply")
	card("G002")
	trace.supply={"before":b.id,"after":m.state.battle.id,"confirm":find_button("确认")!=null}
	check(is_same(b,m.state.battle) and find_button("确认")!=null,"protect spent supply when leaving prep")
	if find_button("取消")!=null:
		click("取消")
		check(is_same(b,m.state.battle) and b.shield==1 and m.state.profile.supply==0,"cancel keeps shield and battle")
		card("G002")
		click("确认")
	check(m.state.battle.level=="G002","intentional switch")
	app.close_modal()
	app.new_mission(false,"L01")
	check(m.state.battle.level=="L01","legacy battle reachable")
	var legacy: Dictionary=m.state.battle
	app.campaign_view.legacy_levels()
	app.campaign_view.enter("L01")
	check(not app.modal_open and is_same(legacy,m.state.battle),"same legacy level returns to active battle")
	app.close_modal()

func start_app() -> void:
	app=Scene.instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	for n in 16:
		await process_frame
	check(app.store.folder=="user://test_garden_guard_s5" and app.boss_key.runner.is_empty() and app.typing_input.worker==null and not app.store.blocked,"isolated profile")

func close_app() -> void:
	app.audio.stop_all()
	check(app.flush_save() and not app.save_failure,"persistence healthy "+app.store.error)
	app.queue_free()
	for n in 4:
		await process_frame

func saved_challenge() -> void:
	# Exercise the real load path using an archived two-lane recipe, not a player's save.
	var m=app.model
	for id in ["G002","G003"]:
		m.state.profile.cleared.append(id)
		m.unlock_clear(id)
	var old: Dictionary=m.Campaign.read_json("res://data/campaign100/g001.json")
	m.Balance.WaveTuning.apply(old,m.Balance.tuning())
	m.campaign.overrides.G001=old
	app.new_mission(false,"G001")
	check(m.state.battle.modifier=="" and not m.state.battle.elite,"ordinary mission is not advanced")
	app.show_levels()
	click("挑战重打")
	if app.s4_menu.pending_modifier!="rich":
		for btn in app.modal.find_children("*","Button",true,false):
			if btn.text=="选择" and btn.get_parent().find_children("*","Label",true,false).any(func(l):return l.text=="丰收忙碌"):
				btn.pressed.emit()
				break
	click("已关闭 · 点击开启")
	click("不带补给 · 出征")
	var b: Dictionary=m.state.battle
	var seed_value: int=b.seed
	var spawns: Array=b.balance_level.waves.duplicate(true)
	var route: Dictionary=b.route.duplicate(true)
	check(b.modifier=="rich" and b.elite and b.route.paths.size()==2,"explicit advanced launch on two-lane route")
	var saved: bool=app.flush_save() and app.store.save(m.state)
	check(saved,"write isolated challenge "+app.store.error)
	if not saved:
		return
	await close_app()
	await start_app()
	m=app.model
	check(m.state.battle.id==b.id and m.state.battle.modifier=="rich" and m.state.battle.elite and m.state.battle.route==route,"load archived challenge snapshot in new AppScene")
	app.show_levels()
	click("重玩本关")
	check(m.state.battle.id==b.id and find_button("取消")!=null, "restored challenge awaits confirmation")
	click("确认")
	var replay: Dictionary=m.state.battle
	trace.challenge={"previous":b.id,"retry":replay.id,"modifier":replay.modifier,"elite":replay.elite,"lanes":replay.route.paths.size(),"waves":replay.balance_level.waves.size()}
	check(replay.id!=b.id and replay.modifier=="rich" and replay.elite and replay.seed==seed_value and replay.route==route and replay.balance_level.waves==spawns,"real retry retains seed, challenge, route and frozen waves")
	card("G001")
	check(is_same(m.state.battle,replay) and find_button("确认")!=null,"old route replacement requires confirmation")
	click("确认")
	check(m.state.battle.level=="G001" and m.state.battle.route.paths.size()==1 and m.state.battle.modifier=="" and not m.state.battle.elite,"switch from old challenge to current default")

func cross_regions() -> void:
	# Seed progression only. Enter all five next-region gates through the player UI.
	var m=app.model
	for id in m.campaign.ids().slice(3,299):
		m.state.profile.cleared.append(id)
		m.unlock_clear(id)
	trace.regions=[]
	var view=app.main_view
	for n in [50,100,150,200,250,300]:
		var id:="G%03d"%n
		var target:="" if n==300 else "G%03d"%(n+1)
		app.new_mission(false,id)
		check(m.state.battle.level==id and app.next_level_id()==target,id+" next gate")
		if target=="":
			break
		var prior_key: String=view.scene_key
		check(view.select_recruit("bigmouth"),id+" carry fixture")
		app.mission_prompt(target)
		if find_button("进入布阵")!=null:
			click("进入布阵")
		var b: Dictionary=m.state.battle
		trace.regions.append([id,target,b.level,view.scene_key,b.route.paths.size()])
		check(b.level==target and view.scene_key!=prior_key and is_same(view.sample_route,b.route) and view.selected.is_empty() and not view.recruit_preview.visible,target+" route and clear selection")
		check(b.phase=="prep" and b.modifier=="" and not b.elite and m.wave_queue()==m.campaign.level(target).waves[0].spawns,target+" unchanged queue")
		check(view.select_recruit("bigmouth"),target+" select")
		view.drop_actor("bigmouth",0)
		view.start.pressed.emit()
		for step in 20:
			app.combat_step()
		check(b.phase=="battle" and b.tick==20 and b.spawn_cursor>0,target+" deployment and first spawns")
		app.paused=true
		await process_frame
	check(not app.save_failure,"no cross-region profile error "+app.store.error)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name()!="headless" or "--preview" in args:
		quit(2)
		return
	await start_app()
	first_clear()
	if app.model.state.battle.level=="G002":
		navigation()
		await saved_challenge()
		await cross_regions()
	await close_app()
	var report:={"assertions":assertions,"trace":trace,"failures":failures}
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify(report,"\t"))
	out.close()
	print(JSON.stringify(report))
	quit(int(not failures.is_empty()))
