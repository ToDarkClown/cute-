extends SceneTree
const TalentInput := preload("res://tests/s7_talent_input.gd")
var assertions=0
var failures=[]
var app: Node
var timings=[]
func check(ok: bool,message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func frames() -> void:
	await process_frame;await process_frame;await process_frame
func find(node: Node,needle: String) -> Node:
	if (node is Button or node is Label) and needle in node.text:return node
	for child in node.get_children():
		var result=find(child,needle)
		if result!=null:return result
	return null
func press(needle: String, exact: bool = false) -> void:
	# Card headings may repeat the action's crop name. Select the clickable
	# control rather than stopping at the first matching Label.
	var matches=app.modal.find_children("*","Button",true,false).filter(func(button):return button.text == needle if exact else needle in button.text)
	var button=matches[0] if not matches.is_empty() else null
	check(button is Button,"button exists: "+needle)
	if button is Button:button.pressed.emit();await frames()
func run() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate();app.store.folder="user://flow_test";root.add_child(app);await frames()
	app.close_modal();app.model.state=app.model.fresh();app.model.start_mission(false,"G001");app.main_view.rebuild()
	app.model.state.settings.tutorial=true;app.model.farm(0);app.model.place("bigmouth",0);app.start_or_resume();await frames()
	check(app.model.state.battle.phase=="battle" and not app.modal_open,"start never requires a second tutorial confirmation")
	var old_tick=app.model.state.battle.tick;app.open_settings();await frames();check(not app.paused and app.modal_open,"settings modal pauses through modal state only")
	await press("关闭",true);await create_timer(.2).timeout;check(app.model.state.battle.tick>old_tick and not app.paused,"closing settings resumes previous running state")
	app.paused=true;app.open_settings();app.close_modal();check(app.paused,"explicit pause survives settings close")
	app.model.state=app.model.fresh();app.model.start_mission();app.model.state.profile.crops=["daikon","leafy","edamame"];app.main_view.rebuild();app.main_view.plot_action(1)
	check(not app.modal_open and app.model.state.battle.plots[1]>=0,"left click empty plot sows without picker")
	app.model.state.battle.plots[1]=-1;app.choose_seed(1,false);await frames();await press("毛豆")
	check(app.model.state.battle.plot_crops[1]=="edamame","right-click chooser changes and sows seed")
	app.model.state.battle.plots[1]=-1;app.main_view.plot_action(1);check(app.model.state.battle.plot_crops[1]=="edamame" and not app.modal_open,"next sow remembers chosen crop")
	var c=app.model.state.camp;var r=app.model.s5.recipes[0]
	for material in r.materials:c.materials[material]=r.materials[material]
	var before=c.materials.duplicate(true);check(app.model.camp_goals.cook_once(r.id),"one action cooks")
	for material in r.materials:check(c.materials[material]==before[material]-r.materials[material],"ingredients deducted exactly once "+material)
	check(c.meals[r.id]==1 and not app.model.camp_goals.cook_once(r.id),"failed second cook does not duplicate inventory")
	app.s4_menu.cooking();await frames();check(find(app.modal,"搅拌一次")==null,"manual stirring gate removed")
	app.close_modal();var previous_message=app.toast.text;app.main_view.find_child("BattleInfo",true,false).pressed.emit();await frames();await press("关闭",true);check(app.toast.text==previous_message,"closing read-only menu never fakes a save")
	var fresh_wallet: Dictionary = app.model.fresh().profile
	check(fresh_wallet.coins==6000,"new Economy V3 profile starts with 6000 coins")
	var root_price: int = app.model.talent_price("roots")
	app.model.add_coins(root_price-1-int(app.model.state.profile.coins))
	check(app.model.talent_tree_status("roots").begins_with("还差") and not app.model.buy_tree_talent("roots"),"root talent rejects an explicitly insufficient balance")
	app.s4_menu.talents();await frames()
	var talent: Button = app.modal.find_child("Talent_roots", true, false)
	TalentInput.click(talent, true)
	check(app.model.state.profile.coins == root_price - 1 and app.model.state.profile.tree.is_empty(), "unaffordable talent cannot be purchased by double click")
	app.close_modal();app.model.state.battle.food=0;var food=app.model.state.battle.food
	check(not app.model.equip_facility(0,"root_trap") and app.model.state.battle.food==food,"failed facility is atomic")
	app.model.state.battle.food=20;app.model.state.profile.tools=app.model.s5.tools.map(func(t):return t.id);app.s4_menu.tool_slot_selected=0;app.s4_menu.tools();await frames()
	var bomb=app.modal.find_child("Equip_bean_bomb",true,false)
	check(bomb is Button and not bomb.disabled,"bean bomb card can be equipped")
	if bomb is Button:bomb.pressed.emit();await frames()
	check(app.model.state.battle.tools[0]=="bean_bomb","chosen tool replaces Q slot directly")
	app.close_modal();app.model.state.settings.large_text=true;app.refresh_text_size()
	for mode in ["garden","pet"]:
		app.switch_mode(mode);await frames();var body=app.s4_menu.page("长中文提示检查")
		var button=app.s4_menu.choice(body,"这是用于检查中文自动换行的较长选项，应该完整显示而不会把整个窗口撑到屏幕之外。",func():app.notify("已响应"))
		await frames()
		var menu_width: int=app.companion_menu.content_scale_size.x
		check(button.size.x<=menu_width-48 and button.get_viewport()==app.companion_menu,"long choice remains inside the floating menu "+mode)
		var tip=button._make_custom_tooltip(button.text);check(tip.custom_minimum_size.x<menu_width,"tooltip also stays bounded "+mode);tip.free()
		check(button.size.y>=50 and button.get_theme_font_size("font_size")==21,"long choice gets a large, readable target "+mode);app.close_modal()
	app.switch_mode("main");await frames()
	for i in range(30):
		var start=Time.get_ticks_usec();app.open_settings();app.close_modal();timings.append((Time.get_ticks_usec()-start)/1000.0);await process_frame
	check(not app.modal_open and app.modal.get_child_count()==0,"30 repeated modal replacements leave no stale click-blocking nodes")
	for id in app.model.campaign.levels:
		if not id in app.model.state.profile.cleared:app.model.state.profile.cleared.append(id);app.model.unlock_clear(id)
	app.model.start_mission(false,"G100");app.main_view.rebuild()
	for lane in range(4):check(app.model.equip_facility(lane,"root_trap"),"four-lane facility placement "+str(lane))
	check(app.store.valid(app.model.state),"four-lane facilities save correctly: "+app.store.error)
	app.main_view.refresh();await frames()
	var forecast: Button=app.main_view.forecast
	var queue: Array=app.model.wave_queue()
	check(forecast.text=="第 1/%d 波 · %d 只 ›" % [app.model.level().waves.size(),queue.size()]
		and forecast.tooltip_text.begins_with("未来8秒入口预告"),"forecast shows wave, total and the current entry preview")
	var roster: Control = app.main_view.find_child("RecruitRoster", true, false)
	check(forecast.get_global_rect().end.y <= roster.get_global_rect().position.y
		and forecast.get_global_rect().end.x <= app.root.size.x, "large-text forecast fits above recruit cards")
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=forecast.get_global_rect().get_center()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		root.push_input(click,true)
	await frames()
	var displayed_total:=0
	var groups:=0
	for card in get_nodes_in_group("wave_enemy_cards"):
		if not app.modal.is_ancestor_of(card):continue
		groups+=1
		var heading: HBoxContainer=card.get_child(0).get_child(0)
		var counter: Label=heading.get_child(-1)
		displayed_total+=counter.text.trim_prefix("× ").to_int()
		check(heading.get_child(0) is TextureRect and heading.get_child(0).texture!=null,"enemy card uses an existing portrait")
		var stats: Label=card.find_child("WaveCombatStats",true,false)
		check(stats != null and "生命" in stats.text and "物抗" in stats.text and "术抗" in stats.text,
			"wave card shows current life and both resistances")
		check(find(card, "应对：") != null, "wave card explains how to counter the enemy")
	var scroll_bounds: Rect2 = app.content_scroll.get_global_rect()
	for lane in range(4):
		var section: Control = app.modal.find_child("Lane%d" % (lane+1),true,false)
		check(section != null and section.get_global_rect().position.x >= scroll_bounds.position.x
			and section.get_global_rect().end.x <= scroll_bounds.end.x, "forecast lane fits the scroll area "+str(lane+1))
	check(groups>0 and displayed_total==queue.size(),"enemy card counts agree with schedule")
	check(app.active_box.get_global_rect().encloses(app.modal_actions.get_global_rect()),"wave modal footer fits")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_flow_wave_cards.png")
	await press("关闭", true)
	check(not app.modal_open, "the wave modal closes from its footer")
	var route: Dictionary=app.model.state.battle.route
	check(app.main_view.route_surface.centers.size()==route.masks.size(),"road surface covers each shared route cell once")
	app.preview=false;app.request_save()
	var save_start=Time.get_ticks_msec()
	check(app.flush_save(),"background writer completes before a synchronous write")
	check(app.store.save(app.model.state),"direct save uses the sequence published by the background writer: "+app.store.error)
	check(Time.get_ticks_msec()-save_start<2000,"concurrent save completes without a stalled UI")
	var restored=app.store.load_state();check(restored!=null and restored.battle.level=="G100","concurrent saves leave readable complete JSON")
	app.preview=true
	await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_flow_main.png")
	var b: Dictionary=app.model.state.battle
	b.wave=app.model.level().waves.size()
	app.main_view.refresh()
	check(app.main_view.forecast.disabled,"no more waves leaves no empty details popup")
	app.model.state.settings.large_text=false
	check(app.model.start_mission(false,"L04"),"two-lane bamboo map available")
	for id in ["roots","watch","orbit"]:
		var price: int = app.model.talent_price(id)
		app.model.add_coins(maxi(0, price - app.model.state.profile.coins))
		check(app.model.buy_tree_talent(id),"high ground fixture unlocks "+id+": "+app.model.last_error)
	app.model.state.battle.food=30
	var elevated: int=app.model.state.battle.route.highground_pad
	check(app.model.place("deepseek",elevated),"guardian can stand on the high ground")
	check(app.model.state.battle.guardians.any(func(guard):return guard.actor=="deepseek" and guard.pad==elevated),"high ground assertion measures DeepSeek on the authored pad")
	app.model.place("bigmouth",1 if elevated==0 else 0)
	app.main_view.rebuild()
	await frames()
	var first_guard: Dictionary=app.model.state.battle.guardians[0]
	var view: Node2D=app.main_view.nodes[first_guard.id]
	check(is_equal_approx(view.sprite.position.y+view.foot_offset*view.sprite.scale.y,view.ground_y),"sprite feet track the ground during idle")
	check(not app.main_view.route_surface.wetland_cells.is_empty() and app.main_view.decor_nodes.size()>10,"wetland and composed scenery is derived from the route")
	check(app.main_view.route_surface.surface_id=="M02","bamboo roadway uses its own surface")
	var shots: String=OS.get_cmdline_user_args()[0].get_base_dir()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots+"/s5_flow_bamboo.png")
	app.main_view.forecast.pressed.emit()
	await frames()
	check(find(app.modal,"上路入口")!=null and find(app.modal,"下路入口")!=null,"two lanes use the matching board labels")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots+"/s5_flow_wave_cards_two_lanes.png")
	app.close_modal()
	app.audio.stop_all();var report={"assertions":assertions,"failures":failures,"modal_open_close_max_ms":timings.max(),"manual_play_performed":false};var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close();print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
