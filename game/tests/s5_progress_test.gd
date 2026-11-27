extends SceneTree

const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
const Rules=preload("res://scripts/garden_guard/s5_arcade_deluxe.gd")
var assertions := 0
var failures: Array[String]=[]
var app: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions+=1
	if ok:return
	failures.append(message)
	push_error(message)

func model_checks() -> void:
	var m := Model.new()
	var p: Dictionary=m.state.profile
	var store := Store.new()
	check(m.start_mission(false,"G001") and m.is_balance_v2(),"fresh campaign uses S5-2 balance")
	check(not m.buy_tree_talent("roots"),"cannot overspend")
	m.state.battle.phase="victory"
	check(m.settle() and not m.settle() and p.coins==12,"settlement pays once")
	check("first_clear" in p.achievements and "first_clear" in p.achievement_tips,"achievement is earned and queued")
	check(m.buy_tree_talent("roots") and p.coins==6 and not m.buy_tree_talent("roots"),"purchase pays once")
	check(m.state.battle.tree.is_empty(),"running mission keeps talent snapshot")
	check(m.start_mission(false,"G001") and "roots" in m.state.battle.tree,"tree is applied on new missions")
	check(m.stats("bigmouth").radius==m.definition("bigmouth").radius+8,"roots adds 8 pixels to actual range")
	check(not m.buy_tree_talent("orbit") and not "deepseek" in p.unlocked,"parent and recruit gating")
	m.add_coins(100)
	for id in ["watch","orbit","paper","commands","bomb"]:
		check(m.buy_tree_talent(id),"buy "+id)
	check("deepseek" in p.unlocked and "claude" in p.unlocked and "bean_bomb" in p.tools,"reward nodes register real actors and abilities")
	check(m.start_mission(false,"G001") and m.state.battle.tool_capacity==3,"tool usage bonus")
	check(m.equip_tools(["bean_bomb","radish_aid"]),"active talent skill can be equipped")
	check(store.valid(m.state),"new profile valid "+store.error)

	m.state.mode="garden"
	var before: int=p.coins
	var camp: Dictionary=m.state.camp
	check("金币 +3" in m.camp_farm() and p.coins==before+3,"desktop harvest pays three coins")
	m.camp_farm()
	check(p.coins==before+3,"sowing pays zero")
	camp.remaining=0
	camp.active_wish=""
	camp.materials.root=3
	p.supply=3
	var harvest: String = m.camp_farm()
	check("白萝卜 +1" in harvest and not camp.crop,"harvest directly adds one vegetable past the old stock limit")
	check("金币 +3" in harvest and p.coins==before+6,"vegetable harvest grants the existing coin reward")
	check(p.supply==3 and camp.materials.root==4,"full supplies do not cap vegetable stock")
	before=p.coins
	for kind in ["play_pea","play_ball","play_pinball","play_bubble","play_marble"]:
		m.camp_goals.stop_activity()
		check(m.camp_goals.start_activity(kind),"start "+kind)
		camp.activity.score=m.Companion.Arcade.GOALS[kind][1]
		if kind == "play_bubble":
			camp.activity.bubble.credit = m.Companion.Arcade.Deluxe.Bubble.COIN_GOALS[-1]
		m.camp_goals.finish_activity()
		m.camp_goals.finish_activity()
		check(camp.activity_result.coins==7,"arcade high tier "+kind)
	check(p.coins==before+35 and p.arcade_completed==5,"arcade pays once per session at full supply")
	check("all_arcade" in p.achievements and "arcade_master" in p.achievements,"cross-game achievements")
	check(store.valid(m.state),"full profile valid "+store.error)

	var old := Model.new().state
	for key in m.Progress.PROFILE_KEYS:
		old.profile.erase(key)
	old.profile.unlocked.append("deepseek")
	old.profile.settled.append("mission_1")
	check(store.valid(old),"pre-tree S5 profile is readable")
	var migrated=m.migrate(old)
	check(migrated.profile.coins==12 and "deepseek" in migrated.profile.unlocked,"migration carries victories and existing recruits")
	check(m.migrate(migrated).profile==migrated.profile,"migration is idempotent")
	var broken=m.state.duplicate(true)
	broken.profile.tree.erase("roots")
	check(not store.valid(broken),"save cannot contain branches without their parent")
	broken=m.state.duplicate(true)
	broken.profile.erase("coins")
	check(not store.valid(broken),"partial progress cannot be mistaken for a legacy save")

func expanded_tree_checks() -> void:
	var m := Model.new()
	var nodes: Dictionary=m.Progress.NODES
	var mechanics:=0
	check(m.start_mission(false,"G001") and m.is_balance_v2(),"expanded tree starts with S5-2 balance")
	var base_food: int=m.state.battle.food
	var base_health: int=m.stats("bigmouth").hp
	var base_radius: float=m.tool_radius("bean_bomb")
	m.add_coins(2000)
	check(not m.buy_tree_talent("harvest_shield"),"new branch requires its prerequisite")
	for id in nodes:
		var node: Dictionary=nodes[id]
		if node.has("actor") or node.has("tool") or id=="harvest_shield":mechanics+=1
		check(m.buy_tree_talent(id),"expanded tree purchase "+id)
	check(nodes.size()==28 and mechanics==5 and nodes.size()-mechanics>=4*mechanics,"mechanics stay within the requested share")
	check("full_tree" in m.state.profile.achievements,"full tree achievement covers new nodes")
	check(m.stats("bigmouth").hp==base_health,"purchases do not change current battle health")
	check(m.bomb_damage()==36,"purchases leave current battle bomb damage at 36")
	check(m.start_mission(false,"G001"),"start a new mission with the purchased talents")
	var b: Dictionary=m.state.battle
	check(b.food==base_food+3,"new mission starts with 3 extra food")
	check(m.stats("bigmouth").hp==base_health+12,"front guard adds 12 health in the new mission")
	check(m.tool_radius("bean_bomb")==base_radius+12,"bomb reach adds 12 pixels")
	check(m.bomb_damage()==42,"both bomb damage talents raise damage from 36 to 42")
	check(m.whistle_damage()==30 and m.whistle_seconds()==7,"whistle talents give 30 damage and 7 seconds of focus")
	check(m.place("bigmouth",0),"guard placed before harvest")
	var guard: Dictionary=b.guardians[0]
	var before: int=b.food
	m.farm(0)
	check(b.food==before+m.crop("daikon").main_food+1 and guard.shield==2,"first harvest grants grain bonus and shields")
	b.plots[0]=m.crop("daikon").main_waves
	m.farm(0)
	check(guard.shield==2 and b.harvest_count==2,"shield is granted only for the first harvest")
	var store := Store.new()
	check(store.valid(m.state),"expanded tree and harvest save validator "+store.error)

func pinball_checks() -> void:
	for shot in range(9):
		var game := Rules.new_game("play_pinball",91+shot,shot%2==0)
		game.ready_for=0.0
		game.shots=shot
		check(Rules.launch(game),"pinball launches")
		Rules.tick(game,.35)
		check(Rules.valid(game),"mid-launch state is valid")
		game=Model.normalize(JSON.parse_string(JSON.stringify(game)))
		Rules.tick(game,.44)
		check(not game.await_launch and game.ball[0]<395 and game.ball[1]<135,"launch exits right rail after save round trip")
	var old := Rules.new_game("play_pinball",155,false)
	old.ready_for=0.0
	old.shots=1
	old.await_launch=false
	old.ball=[432.0,276.0]
	old.velocity=[0.0,0.0]
	Rules.tick(old,.8)
	check(old.ball[0]<395 and not old.await_launch and old.lives==3,"previously stuck ball recovers without taking a life")

func frames() -> void:
	for i in range(8):await process_frame

func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].get_base_dir().path_join("s5_progress_"+name+".png")
	app.current_window().get_texture().get_image().save_png(path)

func button_with_text(parent: Node, caption: String) -> Button:
	for child in parent.find_children("*","Button",true,false):
		if child.text==caption:return child
	return null

func resource_change_count(caption: String) -> int:
	return app.resource_badges.find_children("*","Label",true,false).filter(func(value):return value.text==caption).size()

func sortie_checks() -> void:
	var m: RefCounted=app.model
	for large in [false,true]:
		m.state.settings.large_text=large
		app.campaign_view.show_levels()
		button_with_text(app.modal_actions,"高级出征").pressed.emit()
		await frames()
		check(app.content_body.find_children("*","PanelContainer",true,false).size()==6,"advanced expedition has six cards")
		check(app.active_box.get_global_rect().encloses(app.modal_actions.get_global_rect()),"advanced expedition actions fit in both text sizes")
		check(button_with_text(app.modal_actions,"带1份补给 · 出征").disabled,"no supply leaves assisted expedition locked")
		await capture("advanced_large" if large else "advanced")
	app.s4_menu.pending_modifier=""
	m.state.profile.cleared.append("G001")
	m.state.profile.cleared.append("L03")
	app.s4_menu.mission("G001")
	await frames()
	var grid: GridContainer=app.content_body.find_children("*", "GridContainer", true, false)[0]
	button_with_text(grid.get_child(2),"选择").pressed.emit()
	check(app.s4_menu.pending_modifier=="rich","modifier card selects rich expedition")
	button_with_text(app.content_body,"已关闭 · 点击开启").pressed.emit()
	check(app.s4_menu.pending_elite,"elite card toggles")
	button_with_text(app.content_body,"查看天赋树").pressed.emit()
	await frames()
	button_with_text(app.modal_actions,"返回高级出征").pressed.emit()
	check(app.s4_menu.pending_modifier=="rich" and app.s4_menu.pending_elite,"return from tree retains expedition options")
	button_with_text(app.modal_actions,"不带补给 · 出征").pressed.emit()
	check(m.state.battle.modifier=="rich" and m.state.battle.elite,"footer submits selected options")
	m.state.profile.cleared.erase("G001")
	m.state.profile.cleared.erase("L03")
	m.state.settings.large_text=false
	app.s4_menu.pending_modifier=""
	app.s4_menu.pending_elite=false
	app.new_mission(false,"G001")

func screen_checks() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder="user://progress_ui_test"
	root.add_child(app)
	await frames()
	app.paused=true
	await sortie_checks()
	var harvested: int=app.model.crop("daikon").main_food
	app.main_view.plot_action(0)
	check(resource_change_count("粮+%d" % harvested)==1,"harvest shows prominent positive grain")
	check(app.model.place("bigmouth",0),"recruit uses grain")
	app.commit()
	check(resource_change_count("粮-2")==1,"recruit shows prominent negative grain")
	app.commit()
	check(resource_change_count("粮-2")==1,"repeated refresh doesn't create another badge")
	app.model.add_coins(72)
	await frames()
	check(resource_change_count("金币+72")==1,"coin grant shows positive badge")
	app.s4_menu.talents()
	await frames()
	var purchase := app.modal.find_child("BuyTalent",true,false) as Button
	check(purchase!=null and not purchase.disabled,"root purchase visible")
	purchase.pressed.emit()
	check(purchase.disabled and "roots" in app.model.state.profile.tree,"root purchase UI commits")
	check(resource_change_count("金币-6")==1,"talent purchase shows negative badge")
	await frames()
	var tree_scroll := app.modal.find_child("TalentBranches",true,false) as ScrollContainer
	check(tree_scroll.scroll_vertical>0,"talent tree opens scrolled to its root")
	var root_talent := tree_scroll.find_child("Talent_roots",true,false) as Button
	check(root_talent.get_global_rect().end.y+22<=tree_scroll.get_global_rect().end.y,"the root node caption fits")
	check(app.active_box.get_global_rect().encloses(app.modal_actions.get_global_rect()),"achievement tip leaves modal actions inside")
	await capture("tree")
	app.close_modal()
	app.model.state.settings.large_text=true
	app.s4_menu.talents()
	await frames()
	tree_scroll=app.modal.find_child("TalentBranches",true,false) as ScrollContainer
	var talent_tree := tree_scroll.get_parent()
	var tree_bounds: Rect2 = app.active_box.get_rect()
	for entry in [["watch","守卫伙伴"],["reach","阵地强化"],["commands","战斗工具"]]:
		var branch_button := tree_scroll.find_child("Talent_"+entry[0],true,false) as Button
		branch_button.pressed.emit()
		check(talent_tree.detail_title.text.begins_with(entry[1]),"branch detail identifies "+entry[1])
		await frames()
		check(app.active_box.get_rect() == tree_bounds,"talent details preserve the modal bounds")
	talent_tree.select("orbit")
	await frames()
	check(talent_tree.buy.disabled and app.active_box.get_rect() == tree_bounds,"locked talent details preserve the same modal bounds")
	app.notify("天赋树提示")
	await frames()
	check(app.active_box.get_rect() == tree_bounds, "talent notifications preserve the modal bounds")
	check(app.content_scroll.get_global_rect().encloses(talent_tree.detail_status.get_global_rect()), "the requirement stays visible below long details")
	check(app.content_scroll.get_global_rect().encloses(talent_tree.buy.get_global_rect()), "the purchase button remains visible below long details")
	tree_scroll.scroll_vertical=0
	await frames()
	await capture("tree_large_tips")
	check(app.active_box.get_global_rect().encloses(app.modal_actions.get_global_rect()),"large tree leaves modal actions visible")
	app.close_modal()
	app.model.state.settings.large_text=false

	for id in ["watch","orbit","paper"]:
		app.model.buy_tree_talent(id)
	var m: RefCounted=app.model
	m.start_mission(false,"G001")
	m.state.battle.food=20
	m.place("deepseek",0)
	m.place("claude",1)
	app.main_view.rebuild()
	await frames()
	var actor: Node=app.main_view.nodes[m.state.battle.guardians[0].id]
	check(actor.grounded and actor.sprite.position.y>-40 and actor.animation_pace<=.5,"guard feet and playback")
	await capture("board")

	var battle: Dictionary=m.state.battle
	battle.phase="reward"
	battle.reward_kind="form"
	battle.candidates=["bigmouth_bastion","deepseek_fan","claude_trap"]
	battle.reward_queue=[{"source":"qa_layout","kind":"form","candidates":battle.candidates}]
	for large in [false,true]:
		m.state.settings.large_text=large
		app.show_reward()
		await frames()
		for card in app.reward_buttons:
			var margin: MarginContainer=card.get_child(0)
			check(margin.get_combined_minimum_size().y<=card.size.y+.01,"card height contains wrapped text")
			var last := margin.get_child(0).get_child(-1) as Label
			check(last.get_global_rect().end.y<=card.get_global_rect().end.y-10,"card keeps bottom inset")
		if large:await capture("cards")
		app.close_modal()

	app.switch_mode("garden")
	await frames()
	app.toast_time=0
	app.desktop_view.interact("pet")
	app.desktop_view.sprite.set_frame_and_progress(1,.6)
	app.desktop_view.interact("pet")
	check(app.desktop_view.sprite.frame==1 and is_equal_approx(app.desktop_view.sprite.frame_progress,.6)
		and app.toast_time==0,"repeated petting leaves the active clip running without a toast")
	m.camp_goals.start_activity("play_pinball")
	app.resize_companion()
	m.state.camp.activity.score=150
	m.camp_goals.finish_activity()
	app.resize_companion()
	app.commit()
	await frames()
	check("成就达成" in app.toast.text and app.toast.visible,"arcade achievement appears on settlement")
	await capture("arcade")

func run() -> void:
	model_checks()
	expanded_tree_checks()
	pinball_checks()
	await screen_checks()
	app.flush_save()
	app.audio.stop_all()
	var report={"assertions":assertions,"failures":failures}
	var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

