extends SceneTree
## S7 campaign result. Real AppScene and isolated persistent profile; no desktop hooks.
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


const Summary = preload("res://scripts/garden_guard/s7_campaign_result.gd")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
var folder: String
var shots: Array[String] = []
var native := false

# Headless DisplayServer can report an invisible/minimized window. Exercise the same
# dispatcher and journal geometry explicitly there; only native asserts automatic dispatch.
func dispatch_in_headless() -> void:
	if not native and not app.modal_open:
		if app.toast_time <= 0:
			app.dispatch_growth_toast()
		await frames(2)
		app.confirm_growth_toast()

func frames(n: int = 9) -> void:
	for i in n:
		await process_frame

func key(code: int) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		root.push_input(ev,true)

func point(text: String) -> void:
	var btn := find_button(text)
	check(btn != null and btn.is_visible_in_tree(), "mouse target: " + text)
	if not btn:
		return
	var at := btn.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move,true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = at
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		root.push_input(ev,true)

func readout() -> String:
	var words := PackedStringArray()
	for label in app.active_box.find_children("*","Label",true,false):
		if label.is_visible_in_tree():
			words.append(label.text)
	return " | ".join(words)

func capture(tag: String) -> void:
	trace[tag] = readout()
	check(app.resource_badges.get_child_count() == 0 and app.observed_coins == app.model.state.profile.coins,
		tag + ": wallet observation updated without floating text over the result")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(folder.path_join(tag + ".png")) == OK, "save " + tag)
		shots.append(tag)

func mission(id: String) -> Dictionary:
	var m = app.model
	for stage in m.campaign.ids().slice(0, m.campaign.positions[id]):
		if stage not in m.state.profile.cleared:
			m.state.profile.cleared.append(stage)
			m.unlock_clear(stage)
	app.new_mission(false,id)
	check(m.state.battle.level == id and m.state.battle.phase == "prep", "enter " + id)
	app.clear_notice()
	return m.state.battle

# Only the last wave is shortened. The transaction, report, storage and UI are the production ones.
func terminal(b: Dictionary) -> void:
	b.wave = app.model.level().waves.size()
	b.goal.result = "success"
	b.phase = "victory"
	if b.goal.has("boss_defeated"):
		b.goal.boss_defeated = true

func legacy() -> void:
	var m := Model.new()
	var p: Dictionary = m.state.profile
	p.campaign_legacy_systems = {"tools":["radish_aid"],"crops":["leafy"],"third_plot":true}
	p.growth_notices.append("tool/whistle_focus")
	for id in ["G001","G002"]:
		if id not in p.cleared:
			p.cleared.append(id)
			m.unlock_clear(id)
	check(m.start_mission(false,"G003"),"legacy entitlement setup")
	m.state.battle.phase = "victory"
	check(m.settle() and Summary.Goals.opened_items(m,m.state.battle).is_empty(),"existing access is not an opening")
	check(p.growth_notices == ["tool/whistle_focus"],"already owned tool and crop are not queued; old item stays")

func clear_and_skip() -> void:
	var m = app.model
	var p: Dictionary = m.state.profile
	app.model.state.settings.tutorial = false
	var b := mission("G003")
	await frames()
	var prior := "tool/whistle_focus"
	var first := "tool/radish_aid"
	var other := "crop/leafy"
	p.growth_notices.append(prior)
	var before: int = p.coins
	terminal(b)
	check(m.settle() and b.id in p.settled and b.report_saved, "actual first-clear transaction")
	var after: int = p.coins
	check(after - before == b.coins_earned and after > before and b.first_clear,"single credit")
	var pending: Array = p.growth_notices.duplicate()
	check(prior in pending and first in pending and other in pending,"mixed prior and both new notices")
	m.economy_persist = func():return false
	check(m.take_growth_notices([first]).is_empty() and p.growth_notices == pending and first not in p.growth_seen and p.coins == after,"ack failure rolls back just read changes")
	m.economy_persist = app.persist_economy
	trace.pre = [app.modal_open,app.small_mode(),app.main_view.is_visible_in_tree(),app.can_present_battle_result(),root.mode,root.visible,app.minimized_to_tray,app.growth_retry_after,app.store.blocked]
	if native:
		app.play_battle_result()
		check(is_instance_valid(app.battle_result_effect),"result animation")
		key(KEY_SPACE)
	else:
		app.start_or_resume()
	check(app.modal_open and not is_instance_valid(app.battle_result_effect) and p.growth_notices == pending,"skip does not acknowledge before render")
	var unobscured := true
	for frame in 14:
		await process_frame
		unobscured = unobscured and app.resource_badges.get_child_count() == 0
	check(unobscured, "no delayed generic reward on the first 14 frames")
	if not native:
		app.dispatch_result_notices()
	var shown = app.content_body.get_node_or_null("ResultOpened")
	trace.present = [p.growth_notices.duplicate(), p.growth_seen.duplicate(), app.growth_retry_after, str(app.content_scroll.get_global_rect()), str(shown.get_global_rect()) if shown else "", root.mode, root.visible,app.modal_open,app.store.error,app.model.last_error,app.model.trial_level]
	var text := readout()
	var header: Array[Dictionary] = Summary.Goals.opened_items(m,b)
	check(header.size()==2 and text.contains("这次开放") and text.contains("另有 1 项") and text.contains("下次出征可使用"),"main opening only")
	check(text.contains("接下来") and text.contains("再通关 1 关") and text.contains("到账 +" + m.Economy.format(b.coins_earned)), "updated next gate and posted coins")
	check(first in p.growth_seen and first not in p.growth_notices and other in p.growth_notices and prior in p.growth_notices, "only actually shown row read")
	await capture("A03-first")
	point("本局详情")
	await frames(12)
	var details = app.content_body.get_node_or_null("ResultDetails")
	check(details and details.visible and readout().contains("目标表现"),"mouse opens current report")
	if details and details.visible:
		app.content_scroll.ensure_control_visible(details.get_child(1))
		await frames(6)
	if not native:
		app.dispatch_result_notices()
	trace.after_open = [p.growth_notices.duplicate(),p.growth_seen.duplicate(),app.growth_retry_after,root.visible,app.store.error]
	check(other in p.growth_seen and p.growth_notices == [prior],"scrolled detail read; prior unconsumed")
	await capture("A03-expanded")
	key(KEY_ESCAPE)
	await frames()
	check(details and not details.visible and app.modal_open,"Esc folds without leaving")
	point("查看成长")
	await frames()
	check(find_button("返回结算") != null, "talent route")
	# Present a pending positive delta outside the result without mutating the actual wallet.
	app.observed_coins -= 1
	app.show_resource_changes()
	check(app.resource_badges.get_child_count() == 1, "normal wallet floats survive outside the result")
	key(KEY_ESCAPE)
	await frames()
	check(app.modal_open and readout() == text and root.gui_get_focus_owner() == find_button("查看成长"),"Esc restores same result and focus")
	check(app.resource_badges.get_child_count() == 0, "returning to the result clears earlier floating text")
	check(b.id == m.state.battle.id and p.coins == after and p.growth_notices == [prior],"no double award or lost old reminder")
	p.achievement_tips.clear()
	app.clear_notice()
	app.close_modal()
	await frames(6)
	await dispatch_in_headless()
	check(prior in p.growth_seen and p.growth_notices.is_empty() and app.toast.text.contains("开放"),"previous notification actually announced")
	trace.old_tip = [app.toast.text,p.growth_notices.duplicate(),p.growth_seen.duplicate(),app.store.error,app.growth_retry_after]
	check(app.flush_save(), "isolated commit flush")
	var disk: Variant = app.store.load_state()
	check(disk is Dictionary and disk.battle.id == b.id and disk.profile.coins == after and disk.profile.growth_notices.is_empty(),"isolated profile reloaded through S5 store")
	if not disk is Dictionary:
		return
	p = disk.profile
	for id in [prior,first,other]:
		check(p.growth_seen.count(id)==1,"one receipt "+id)
	app.close_modal()
	app.start_or_resume()
	await frames()
	check(readout().contains("这次开放") and app.model.state.profile.coins==after,"static result after reload")
	point("下一关")
	await frames()
	if find_button("进入布阵") != null:
		click("进入布阵")
	check(app.model.state.battle.level=="G004" and app.model.state.battle.phase=="prep","next through original player flow")

func first_wave_leak(b: Dictionary) -> void:
	var m = app.model
	app.paused = true
	check(m.place("bigmouth",0) and m.start_wave(),"production defence")
	b.hp = 1
	b.shield = 0
	m.combat.spawn({"enemy":m.wave_queue()[0].enemy,"lane":0,"distance":m.path_length(0)})
	app.combat_step()
	key(KEY_SPACE)
	await frames()
	check(b.phase=="defeat" and m.defeat_pending() and not b.get("report_saved", false)
		and readout().contains("萝卜仓失守") and readout().contains("第 1 路")
		and not readout().contains("金币") and not readout().contains("本次获得"), "actual warehouse leak; no payout text")

func losses() -> void:
	var m = app.model
	var b := mission("G001")
	var p: Dictionary = m.state.profile
	var balance: int = p.coins
	var ledger: Dictionary = p.economy.duplicate(true)
	var reports: Array = p.reports.duplicate(true)
	await first_wave_leak(b)
	check(m.can_retry_wave() and m.retry_wave_number()==1 and find_button("重打第 1 波")!=null
		and p.coins==balance and p.economy==ledger and p.reports==reports, "retry offered before committing history")
	await capture("A07-leak")
	var snapshot := {"phase":"defeat","hp":0,"goal":{}}
	var report := {"leaks":[{"lane":1,"wave":3,"amount":2},{"lane":0,"wave":0,"amount":4},{"lane":1,"wave":2,"amount":2}]}
	var advice := Summary.failure(m,snapshot,app.s4_menu.report_loss(report))
	check(advice.fact.contains("第 2 路损失 4 点") and advice.tip.contains("第 3 波前补强第 2 路"),"tie by lane hits then earlier wave")
	for info in [{},{"leaks":[{"lane":0,"wave":0,"amount":0}]}]:
		check(Summary.failure(m,snapshot,app.s4_menu.report_loss(info)).tip.is_empty(),"no invented lane advice")
	click("查看成长")
	await frames()
	click("返回结算")
	await frames()
	check(readout()==trace["A07-leak"] and is_same(b,m.state.battle),"loss talent returns without starting")
	point("重打第 1 波")
	await frames()
	var retry: Dictionary = m.state.battle
	check(retry.id==b.id and retry.phase=="prep" and retry.wave==0 and retry.guardians.is_empty()
		and p.coins==balance and p.economy==ledger and p.reports==reports and not app.modal_open,
		"first-wave rollback is pre-deployment, without a report or reward")
	if retry.phase!="prep":
		return
	b = retry
	await first_wave_leak(b)
	point("重新开始本关")
	await frames()
	check(find_button("取消")!=null and find_button("确认")!=null and is_same(b,m.state.battle)
		and p.reports==reports and m.defeat_pending(), "loss restart awaits a decision")
	point("确认")
	await frames()
	check(m.state.battle.id!=b.id and m.state.battle.route==b.route and m.state.battle.seed==b.seed
		and p.coins==balance and p.economy==ledger and not p.reports.is_empty() and p.reports[0].mission==b.id
		and p.reports.count(b.report)==1, "same route after loss, one report, no reward")
	for level in ["G025","G035","G067","G125"]:
		b = mission(level)
		p = m.state.profile
		var before: int = p.coins
		ledger = p.economy.duplicate(true)
		reports = p.reports.duplicate(true)
		b.kills = 3
		match level:
			"G025","G035":
				b.phase = "goal"
				b.goal_deferred = true
				b.wave = m.level().waves.size()
				b.harvest_count = 1
				b.plots.fill(-1)
				if level=="G035":
					b.goal.shipped = b.mechanics.orders.duplicate()
					b.goal.shipped.leafy -= 1
					b.plot_crops[0] = "leafy"
					b.plots[0] = m.crop("leafy").main_waves
					app.start_or_resume()
					check(b.phase=="goal" and not app.modal_open and not b.get("report_saved",false),"still deliverable, not failed")
					b.plots[0] = -1
				app.start_or_resume()
			"G067","G125":
				b.phase = "defeat"
				b.hp = 0
				if level=="G067":
					b.goal.cart.hp = 0
					b.goal.result = "cart_lost"
				else:
					b.goal.hp = [6,0]
					b.goal.result = "basket_lost"
				m.archive_report()
				app.play_battle_result()
		key(KEY_SPACE)
		await frames()
		var text := readout()
		match level:
			"G025":check(text.contains("已收获 1 / 2 株") and text.contains("补种"),"normal harvest")
			"G035":check(text.contains("订单未交齐") and text.contains(m.crop_name("leafy")+" 1 株") and text.contains("1/2"),"missing crop and shipped amount")
			"G067":check(text.contains("运菜车耐久 0") and text.contains("已完成 0 / 3 站"),"escort evidence")
			"G125":check(text.contains("南粮筐失守") and text.contains("北粮筐耐久 6") and text.contains("南粮筐耐久 0"),"dual evidence")
		check(b.phase=="defeat" and m.defeat_pending() and not b.get("report_saved",false) and not b.has("coins_earned")
			and p.coins==before and p.economy==ledger and p.reports==reports
			and not text.contains("金币") and not text.contains("本次获得"), "unposted defeat "+level)
		await capture("A08-"+level)
		point("结束本局")
		await frames()
		check(app.modal_open and find_button("重玩本关")!=null and not m.defeat_pending()
			and m.state.battle.get("report_saved",false) and m.state.battle.id==b.id
			and not p.reports.is_empty() and p.reports[0].mission==b.id and p.reports[0].outcome=="defeat"
			and not p.reports[0].has("defeat_reward") and p.coins==before and p.economy==ledger,
			"finish records defeat without payout and returns to selector "+level)
		app.close_modal()

func cap_and_retry() -> void:
	var m = app.model
	var p: Dictionary = m.state.profile
	var b := mission("G010")
	m.add_coins(m.Wallet.MAX_BALANCE - p.coins - 123)
	var previous: int = p.coins
	terminal(b)
	m.economy_persist = func():return false
	check(not m.settle() and m.terminal_payment_pending and p.coins == previous and "G010" not in p.cleared and not b.has("coins_earned"), "failed save restores wallet and clearance")
	m.economy_persist = app.persist_economy
	app.show_result()
	check(find_button("重试保存")!=null and not readout().contains("到账") and not readout().contains("这次开放"),"no result before save")
	click("重试保存")
	await frames()
	app.clear_notice()
	var text:= readout()
	check(not m.terminal_payment_pending and b.id in p.settled and p.coins == m.Wallet.MAX_BALANCE and b.coins_earned==123,"retry pays only remaining capacity")
	check(text.contains("到账 +123") and text.contains("原定") and text.contains("首通") and text.contains("章末") and text.count("余额封顶")==1,"quoted split vs cap")
	await capture("A04-credit")
	point("原路重试")
	await frames()
	check(find_button("确认")!=null and find_button("取消")!=null and is_same(b,m.state.battle)
		and p.coins==m.Wallet.MAX_BALANCE, "victory replay awaits confirmation, no second credit")
	point("确认")
	await frames()
	var replay: Dictionary = m.state.battle
	check(b.id != replay.id and b.route==replay.route and replay.seed==b.seed,"same route after victory")
	terminal(replay)
	check(m.settle() and not replay.first_clear and replay.coins_earned==0,"real replay at max")
	app.start_or_resume()
	await frames()
	text = readout()
	check(text.count("到账 +0")==1 and text.count("余额封顶")==1 and text.contains("重打") and not text.contains("这次开放") and text.contains("接下来"),"capped replay once, no unlock")
	await capture("A04-replay")

func end_of_campaign() -> void:
	var m = app.model
	var b := mission("G300")
	terminal(b)
	check(m.settle(),"last battle committed")
	app.start_or_resume()
	await frames()
	check(not readout().contains("接下来") and find_button("下一关")==null and find_button("原路重试")!=null,"final has no invented destination")
	await capture("A11-final")
	point("返回选关")
	await frames()
	check(app.modal_open and app.next_level_id().is_empty() and find_button("重玩本关")!=null,"return to levels")
	app.close_modal()


func briefing_and_queue() -> void:
	var m = app.model
	var b := mission("G014")
	var p: Dictionary = m.state.profile
	terminal(b)
	check(m.settle(), "G014 settlement")
	app.start_or_resume()
	await frames()
	var balance: int = p.coins
	point("本局详情")
	await frames()
	for escape in [true,false]:
		point("下一关")
		await frames()
		check(find_button("进入布阵") != null and find_button("返回") != null,"G015 briefing")
		if escape:
			key(KEY_ESCAPE)
		else:
			point("返回")
		await frames()
		check(is_same(b,m.state.battle) and p.coins==balance and find_button("收起详情")!=null and root.gui_get_focus_owner()==find_button("下一关"),"briefing restores open report and next focus: "+str(escape))
	point("下一关")
	await frames()
	point("进入布阵")
	await frames()
	check(m.state.battle.level=="G015" and m.state.battle.phase=="prep","briefing still enters offered stage")
	# Simulate an earlier unread batch. The dispatcher may only consume the single name that fits.
	p.achievement_tips.clear()
	app.interrupted_achievement = ""
	app.clear_notice()
	p.growth_notices = ["tool/whistle_focus","tool/radish_aid","crop/leafy"]
	for id in p.growth_notices:
		p.growth_seen.erase(id)
	var old := []
	app.dispatch_growth_toast()
	check(not app.growth_toast.is_empty() and p.growth_notices.size()==3, "same-frame enqueue does not mark read")
	app.clear_notice()
	app.confirm_growth_toast()
	check(p.growth_notices.size()==3, "interrupted reminder retained")
	for left in [2,1,0]:
		await frames(4)
		await dispatch_in_headless()
		check(p.growth_notices.size()==left and app.toast.text.begins_with("开放 · ") and app.toast.text not in old and not app.toast.text.contains("、"),"one notice at a time: "+str(left))
		old.append(app.toast.text)
		app.clear_notice()
	trace.individual = old

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" in args:
		quit(2)
		return
	folder = args[0].get_base_dir()
	native = DisplayServer.get_name() != "headless"
	trace.mode = "private native" if native else "headless, explicit dispatcher calls"
	if not native:
		legacy()
	await start_app()
	await clear_and_skip()
	if not native:
		await cap_and_retry()
		app.model.add_coins(-100000)
	await briefing_and_queue()
	if not native:
		await losses()
		await end_of_campaign()
	await close_app()
	var out := FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"trace":trace,"shots":shots},"\t"))
	out.close()
	print("RESULT checks ",assertions," failures ",failures.size())
	quit(0 if failures.is_empty() else 1)
