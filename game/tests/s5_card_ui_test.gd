extends SceneTree

var app: Node
var failures: Array[String]=[]
var assertions=0
var confirmed=0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:
		failures.append(message)
		push_error(message)

func frames() -> void:
	for i in range(8):await process_frame

func find_text(node: Node, value: String) -> Control:
	if (node is Label or node is Button) and value in node.text:return node
	for child in node.get_children():
		var found=find_text(child,value)
		if found!=null:return found
	return null

func cards(node: Node) -> int:
	var count=1 if node.get_meta("menu_card",false) else 0
	for child in node.get_children():count+=cards(child)
	return count

func click_control(control: Control, button := MOUSE_BUTTON_LEFT) -> void:
	if control==null:
		check(false,"expected action exists")
		return
	var scroll: ScrollContainer=app.companion_menu_scroll if app.small_mode() else app.content_scroll
	if scroll!=null and scroll.is_ancestor_of(control):
		scroll.ensure_control_visible(control)
		await frames()
	var window: Window=app.companion_menu if app.small_mode() else root
	var point=control.get_global_rect().get_center()
	var motion=InputEventMouseMotion.new();motion.position=point;window.push_input(motion,true)
	for pressed in [true,false]:
		var event=InputEventMouseButton.new();event.position=point;event.button_index=button;event.pressed=pressed
		window.push_input(event,true)
	await frames()

func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var window: Window=app.companion_menu if app.small_mode() else root
	window.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir().path_join("s5_cards_"+name+".png"))

func page_check(name: String) -> void:
	var body: VBoxContainer=app.companion_menu_body if app.small_mode() else app.content_body
	var scroll: ScrollContainer=app.companion_menu_scroll if app.small_mode() else app.content_scroll
	check(body!=null and scroll!=null,name+": opens content")
	if body==null:return
	check(cards(body)>0,name+": presents information as cards")
	check(body.size.x<=scroll.size.x+1,name+": content fits scroll width")
	check(app.modal_actions!=null and not scroll.is_ancestor_of(app.modal_actions),name+": actions stay outside scrolling content")
	check(app.modal_actions.get_global_rect().end.y<=app.active_box.get_global_rect().end.y+1,name+": footer fits dialog")
	check(app.modal_actions.get_combined_minimum_size().x<=app.active_box.size.x-30,name+": footer fits width")
	if app.small_mode():
		check(app.companion_menu.size.y<=DisplayServer.screen_get_usable_rect().size.y,name+": window fits screen")
	else:
		check(app.active_box.size.y<=660 and app.active_box.position.y>=0,name+": dialog fits viewport")
	var bar=scroll.get_v_scroll_bar()
	bar.value=maxf(0,bar.max_value-bar.page)
	await frames()
	check(absf(scroll.scroll_vertical-maxf(0,bar.max_value-bar.page))<2,name+": reaches end of content")
	bar.value=0
	await frames()

func check_screens() -> void:
	for large in [false,true]:
		app.model.state.settings.large_text=large
		app.refresh_text_size()
		for mode in ["main","garden","pet"]:
			app.switch_mode(mode)
			await frames()
			var suffix=mode+("_large" if large else "")
			for screen in [app.open_settings,app.campaign_view.legacy_levels,app.s4_menu.encounter,app.s4_menu.collections,app.s4_menu.guide,app.s4_menu.cooking,app.s4_menu.food]:
				screen.call()
				await frames()
				await page_check(str(screen.get_method())+"_"+suffix)
				if screen==app.open_settings:
					check((app.companion_menu_scroll if app.small_mode() else app.content_scroll).get_v_scroll_bar().max_value>400,"settings has scrollable content")
					await capture("settings_"+suffix)
					var settings_scroll: ScrollContainer=app.companion_menu_scroll if app.small_mode() else app.content_scroll
					settings_scroll.ensure_control_visible((app.companion_menu_body if app.small_mode() else app.content_body).find_child("Setting_reduced_motion",true,false))
					await frames()
					await capture("settings_options_"+suffix)
				if screen==app.campaign_view.legacy_levels and mode=="main" and large:await capture("legacy_large")
				app.close_modal()
			app.model.state.camp.crop=false
			app.model.state.battle.plots[0]=-1
			app.choose_seed(0,mode!="main")
			await frames()
			await page_check("seeds_"+suffix)
			await capture("seeds_"+suffix)
			app.close_modal()
			app.s4_menu.decor("B")
			await frames()
			await page_check("decor_"+suffix)
			app.close_modal()
			app.confirm("结束当前未完成的守护并进入下一关？",func():confirmed+=1)
			await frames()
			await page_check("confirm_"+suffix)
			await click_control(find_text(app.modal_actions,"取消"))
			check(not app.modal_open and confirmed==0,"cancel preserves current work")
			if mode=="pet":
				await check_pet_menu(large)

func check_pet_menu(large: bool) -> void:
	app.s4_menu.pet_menu()
	await frames()
	var body: VBoxContainer=app.companion_menu_body
	var suffix := "_large" if large else ""
	check(app.companion_menu.visible and app.companion_menu.size.x<=580,"pet menu stays compact")
	check(body.find_children("*","ScrollContainer",true,false).is_empty(),"main pet menu never scrolls")
	for action in ["摸摸","喂食","休息","更换伙伴","更换装扮","桌面家具","桌宠设置","切换打字模式","返回游戏","隐藏桌宠","退出游戏"]:
		check(find_text(body,action)!=null,"pet menu keeps "+action)
	for gone in ["相册","图鉴","小游戏","萝卜小铺","陪伴玩具","好感度"]:
		check(find_text(body,gone)==null,"pet menu drops "+gone)
	await capture("pet_menu"+suffix)
	await click_control(find_text(body,"更换伙伴"))
	check(app.companion_menu.visible and find_text(app.companion_menu_body,"当前")!=null
		and app.companion_menu_body.find_children("*","Button",true,false).size()>=8,"partner picker is a compact avatar grid")
	await capture("pet_partners"+suffix)
	app.s4_menu.pet_menu()
	await frames()
	await click_control(find_text(app.companion_menu_body,"更换装扮"))
	check(find_text(app.companion_menu_body,"皮肤")!=null and find_text(app.companion_menu_body,"光效")!=null
		and app.companion_menu_body.find_children("*","Button",true,false).size()>=6,"cosmetic panel groups by slot and lists pieces")
	await capture("pet_cosmetics"+suffix)
	app.s4_menu.pet_menu()
	await frames()
	await click_control(find_text(app.companion_menu_body,"桌面家具"))
	check(find_text(app.companion_menu_body,"软垫")!=null and find_text(app.companion_menu_body,"音乐盒")!=null,"furniture panel lists the placeable props")
	await capture("pet_furniture"+suffix)
	app.s4_menu.pet_menu()
	await frames()
	await click_control(find_text(app.companion_menu_body,"桌宠设置"))
	check(find_text(app.companion_menu_body,"桌宠大小")!=null and find_text(app.companion_menu_body,"始终置顶")!=null,
		"pet settings exposes the real toggles")
	app.close_modal()

func check_guard_tip() -> void:
	app.new_mission(false,"G001")
	await frames()
	var battle: Dictionary=app.model.state.battle
	battle.food=30
	check(app.model.place("bigmouth",0),"place guardian for card actions")
	app.s4_menu.guardian(battle.guardians[0])
	await frames()
	check(not app.modal_open and is_instance_valid(app.main_view.guard_tip),"nonmodal guardian tip")
	var paid: int=battle.guardians[0].paid
	var food: int=battle.food
	await click_control(find_text(app.main_view.guard_tip,"撤回 +%d粮" % paid))
	check(battle.guardians.is_empty() and battle.food==food+paid,"guardian card recalls with exact refund")

func check_actions() -> void:
	app.switch_mode("main")
	app.model.state.settings.large_text=false
	app.refresh_text_size()
	await frames()
	var battle: Dictionary=app.model.state.battle
	battle.plots[0]=-1
	app.model.state.profile.crops = ["leafy", "carrot", "daikon", "tomato", "edamame", "pumpkin"]
	app.main_view.refresh_farm(battle)
	var plot: Button=app.main_view.plot_buttons[0]
	var hint:=plot.get_node("SeedHint") as Label
	check(hint.text=="右键换种" and hint.visible,"empty main plot shows a right-click hint")
	await click_control(hint,MOUSE_BUTTON_RIGHT)
	check(app.modal_open and battle.plots[0]==-1,"right-click opens the picker without planting")
	check(cards(app.content_body) == 7, "seed picker shows all six crops")
	for detail in ["1 波成熟 · 收获 1 粮", "1 波成熟 · 收获 2 粮", "2 波成熟 · 收获 2 粮",
			"2 波成熟 · 收获 3 粮", "3 波成熟 · 收获 4 粮", "3 波成熟 · 收获 3 粮"]:
		check(find_text(app.content_body, detail) != null, "seed picker lists " + detail)
	await page_check("six_seed_choices")
	await capture("seed_choices")
	app.close_modal()
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	app.choose_seed(0, false)
	await frames()
	await page_check("six_seed_choices_large")
	await capture("seed_choices_large")
	app.close_modal()
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	app.choose_seed(0, false)
	await frames()
	plot = app.main_view.plot_buttons[0]
	hint = plot.get_node("SeedHint") as Label
	var food: int=battle.food
	await click_control(find_text(app.content_body,"播种叶菜"))
	check(battle.plot_crops[0]=="leafy" and battle.plots[0]==0,"seed card plants chosen main crop")
	check(battle.food==food and not app.modal_open,"planting keeps food and closes picker")
	await click_control(plot,MOUSE_BUTTON_RIGHT)
	check(not app.modal_open and battle.plot_crops[0]=="leafy","occupied field rejects seed change")
	battle.plots[0]=-1
	app.choose_seed(0,false)
	await frames()
	check(find_text(app.content_body,"当前沿用的种子")!=null,"seed picker shows saved seed")
	app.close_modal()
	app.main_view.refresh_farm(battle)
	await click_control(hint)
	check(not app.modal_open and battle.plot_crops[0]=="leafy" and battle.plots[0]==0,"left-click through the hint plants the saved seed")
	battle.plots[0]=-1
	app.model.state.profile.crops=["daikon"]
	app.choose_seed(0,false)
	await frames()
	check(cards(app.content_body)==2,"single unlocked seed still opens seed card")
	await click_control(find_text(app.content_body,"播种"+app.model.crop_name("daikon")))
	check(battle.plot_crops[0]=="daikon" and battle.plots[0]==0,"single seed action works")
	app.model.state.profile.crops=["leafy","daikon","edamame"]
	app.campaign_view.legacy_levels()
	await frames()
	var locked=find_text(app.content_body,"未解锁")
	check(locked!=null,"legacy locked levels show unlock requirement")
	var before: String=battle.id
	var disabled=app.content_body.find_children("*","Button",true,false).filter(func(b):return b.disabled)
	check(not disabled.is_empty(),"legacy locked card action is disabled")
	check(battle.id==before,"viewing level cards preserves active mission")
	app.close_modal()
	app.open_settings()
	await frames()
	var reduced: CheckBox=app.content_body.find_child("Setting_reduced_motion",true,false)
	var previous: bool=app.model.state.settings.reduced_motion
	await click_control(reduced)
	check(app.model.state.settings.reduced_motion!=previous and reduced.text==("已开启" if not previous else "已关闭"),"setting checkbox updates real state and status")
	var volume: HSlider=app.content_body.find_child("VolumeSlider",true,false)
	volume.value=.35;volume.drag_ended.emit(true)
	check(is_equal_approx(app.model.state.settings.volume,.35),"volume control retains save callback")
	var large: CheckBox=app.content_body.find_child("Setting_large_text",true,false)
	await click_control(large)
	check(app.model.state.settings.large_text and app.content_body.find_child("Setting_large_text",true,false).button_pressed,"large text refresh retains settings selection")
	await page_check("settings_after_large_toggle")
	app.close_modal()
	app.model.state.profile.decor=["camp_decor_01","camp_decor_02"]
	app.model.set_decor("A","camp_decor_01")
	app.s4_menu.decor("B")
	await frames()
	await click_control(find_text(app.content_body,"挂在中间"))
	check(app.model.state.camp.decor_slots.B=="camp_decor_01" and app.model.state.camp.decor_slots.A=="","decor card moves existing item once")
	app.close_modal()
	app.confirm("确认操作",func():confirmed+=1)
	await frames()
	await click_control(find_text(app.modal_actions,"确认"))
	check(confirmed==1 and not app.modal_open,"confirmation runs callback once")
	await check_guard_tip()
	app.model.state.profile.cleared.append("L07")
	app.new_mission(false,"L08")
	await frames()
	battle=app.model.state.battle
	battle.phase="victory"
	check(app.model.settle(),"classic victory unlocks the following level")
	app.show_result()
	await frames()
	await page_check("result")
	await capture("result")
	var next := find_text(app.modal_actions,"下一关")
	check(next != null and not next.disabled,"victory makes the next classic level available")
	if next != null:
		await click_control(next)
		check(app.model.state.battle.level=="L09" and app.model.state.battle.phase=="prep","next level enters its deployment phase")
	app.close_modal()

func check_other_dialogs() -> void:
	app.switch_mode("garden")
	await frames()
	var camp: Dictionary=app.model.state.camp
	camp.crop=true;camp.crop_id="daikon";camp.remaining=0;camp.cycle+=1
	camp.materials={"leaf":3,"root":3,"bean":3};camp.active_wish=""
	app.model.state.profile.supply=3
	var coins: int=app.model.state.profile.coins
	app.desktop_view.farm()
	await frames()
	check(not app.companion_menu.visible and not camp.crop, "harvest completes directly in the garden window")
	var expected_harvest: int = app.model.Economy.harvest(int(app.model.crop("daikon").desktop_seconds))
	check(app.model.state.profile.coins == coins + expected_harvest, "harvest credits the economy value once")
	check(camp.materials == {"leaf":3,"root":4,"bean":3} and app.model.state.profile.supply == 3,
		"harvest adds only the selected vegetable when supplies are full")
	app.s4_menu.story(app.model.rules.wishes[0])
	await frames()
	await page_check("collection_story")
	app.close_modal()
	app.model.state.profile.decor=[]
	app.model.state.camp.decor_slots={"A":"","B":"","C":""};app.model.state.camp.decor=""
	app.s4_menu.decor("A")
	await frames()
	await page_check("empty_decor")
	check(find_text(app.companion_menu_body,"还没有挂饰")!=null,"empty decor shows acquisition hint")
	app.close_modal()
	check(app.flush_save(),"finish outstanding saves before injecting a storage error")
	app.store.error="模拟保存失败，请检查存档目录。"
	app.show_storage_problem()
	await frames()
	await page_check("storage_problem")
	check(find_text(app.companion_menu_body,"模拟保存失败")!=null,"storage card preserves error reason")
	app.close_modal()
	app.store.error=""
	app.switch_mode("main")
	await frames()
	await app.open_editor("G001")
	await frames()
	var file_action=find_text(app.editor_layer,"导入 / 导出")
	await click_control(file_action)
	await page_check("editor_files")
	await capture("editor_files")
	app.close_modal();app.close_editor()
	await frames()
	check(app.flush_save(),"edited settings and UI actions can be saved")
	var restored: Variant=app.store.load_state()
	check(restored is Dictionary and is_equal_approx(restored.settings.volume,.35) and restored.settings.large_text,"settings survive save and reload")

func check_seed_terrain() -> void:
	app.model.state.profile.cleared.append("G021")
	app.model.state.profile.crops = ["daikon", "leafy"]
	app.new_mission(false, "G022")
	var battle: Dictionary = app.model.state.battle
	battle.plots[0] = -1
	app.main_view.refresh_farm(battle)
	await frames()
	check(app.model.is_fertile_plot(1) and not app.model.is_fertile_plot(0), "G022 has a fertile and an ordinary plot")
	await click_control(app.main_view.plot_buttons[1].get_node("SeedHint"), MOUSE_BUTTON_RIGHT)
	check(app.modal_open and find_text(app.content_body, "2 波成熟 · 收获 5 粮\n含沃土 +3 粮") != null,
		"fertile plot shows the increased daikon harvest")
	await page_check("fertile_seed_choices")
	app.close_modal()
	await click_control(app.main_view.plot_buttons[0].get_node("SeedHint"), MOUSE_BUTTON_RIGHT)
	check(app.modal_open and find_text(app.content_body, "2 波成熟 · 收获 2 粮") != null
		and find_text(app.content_body, "1 波成熟 · 收获 1 粮") != null
		and find_text(app.content_body, "沃土") == null, "ordinary plot shows only its own harvest after viewing fertile soil")
	await page_check("ordinary_seed_choices_after_fertile")
	app.close_modal()

func run() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder="user://card_ui_isolated"
	root.add_child(app)
	await frames()
	app.model.state.settings.tutorial=false
	app.new_mission(false,"G001")
	app.model.state.profile.crops=["leafy","daikon","edamame"]
	await frames()
	if "--guard" in OS.get_cmdline_user_args():
		await check_guard_tip()
	else:
		await check_screens()
		await check_actions()
		await check_other_dialogs()
		await check_seed_terrain()
	app.audio.stop_all()
	var result={"assertions":assertions,"failures":failures}
	var report=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	report.store_string(JSON.stringify(result));report.close()
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
