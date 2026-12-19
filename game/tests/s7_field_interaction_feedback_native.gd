extends "res://tests/s7_two_visit_selector_test.gd"
## Isolated player path: plaque -> numbered sheet -> card -> confirm -> pad & plot.
const RangeDriver = preload("res://tests/s7_range_picker_driver.gd")

func photo(label: String) -> void:
	if not render: return
	await RenderingServer.frame_post_draw
	var bitmap := root.get_texture().get_image()
	var file := label+".png"
	check(bitmap.save_png(folder.path_join(file))==OK,"capture "+label)
	pictures.append(file)

func point_at(at: Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=at;e.global_position=at;e.relative=Vector2.ONE
	root.push_input(e,true)
	await frames(2)

func tap_at(at: Vector2, twice:=false) -> void:
	await point_at(at)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		e.position=at;e.global_position=at;e.double_click=twice and down
		root.push_input(e,true)
		await frames(1)
	await frames(2)

func check_hint(needles: Array, what: String) -> bool:
	var board:Control=app.main_view.board
	var label:=board.get_node_or_null("BattleFailureFloat/Value") as Label
	check(label!=null,what+" created one field float")
	if label==null: return false
	var anchor: Vector2=board.get_global_transform_with_canvas()*(board.size*label.get_parent().anchor_ratio)
	var extent:=label.get_global_rect()
	check(anchor.distance_to(board.get_viewport_rect().get_center()) < 1.5,what+" at screen center")
	check(board.get_global_rect().grow(1).encloses(extent),what+" fits field, including both lines")
	check(label.mouse_filter==Control.MOUSE_FILTER_IGNORE and label.get_parent().mouse_filter==Control.MOUSE_FILTER_IGNORE,what+" does not capture clicks")
	for needle in needles:check(needle in label.text,what+" includes "+str(needle))
	evidence.append({"notice":label.text,"anchor":str(anchor),"label_rect":str(extent)})
	return true

func navigate(id: String) -> void:
	if not app.modal_open:await press(app.main_view.get_node("LevelPlaque"))
	check(RangeDriver.select_for(app,id),id+" selectable range");await frames(5)
	await hit("CampaignLevel_"+id)
	var start:=get_button("S72BeginDeployment")
	if start: await press(start)
	await frames(4)

func ui_feedback() -> void:
	var m:RefCounted=app.model
	m.state.settings.tutorial=false
	m.state.profile.cleared=m.campaign.ordered_ids.duplicate()
	m.install_campaign_recruits(m.state.profile)
	app.close_modal()
	app.new_mission(false,"G001")
	app.close_modal()
	var planted_guard:bool=m.place("bigmouth",0)
	check(planted_guard,"first level contains a real layout before switching")
	var mission:String=m.state.battle.id
	await navigate("G253")
	var yes:=get_button("RestartConfirm")
	var no:=get_button("RestartCancel")
	check(yes!=null and no!=null,"switch asks rather than discarding existing play")
	if yes==null or no==null:return
	check(yes.global_position.x>no.get_global_rect().end.x-1 and yes.theme_type_variation=="JournalPrimaryAction" and not no.theme_type_variation=="JournalPrimaryAction" and (yes.has_focus() or not render),"switch confirms on right with primary style and initial focus")
	await photo("switch-confirm")
	await keypress(KEY_ESCAPE)
	check(m.state.battle.id==mission and get_button("CampaignLevel_G253")!=null,"Escape returns to selected card without replacement")
	await hit("CampaignLevel_G253")
	var start:=get_button("S72BeginDeployment")
	if start:await press(start)
	await frames(4)
	await hit("RestartConfirm")
	check(m.state.battle.level=="G253","confirmation opens selected official G253")
	if m.state.battle.level!="G253":return
	app.close_modal();app.clear_notice()
	var v:Control=app.main_view
	var pad:int=m.GrainPads.sealed(m.state.battle)[0]
	m.state.settings.large_text=true;m.state.settings.reduced_motion=true
	app.main_size=Vector2i(960,540);root.size=app.main_size;app.refresh_text_size()
	await frames(8)
	var coords:Vector2=v.board.get_global_transform_with_canvas()*m.pad_position(pad)
	await point_at(coords+Vector2(0,45))
	await photo("g253-seal-idle")
	await point_at(coords)
	check(v.hovered_pad==pad and v.nearest_pad(m.pad_position(pad))!=pad,"sealed pad has a hover without becoming deployable")
	await photo("g253-seal-hover")
	var initial:int=m.state.battle.food
	await tap_at(coords)
	check(m.GrainPads.blocked(m.state.battle,pad) and m.state.battle.food==initial and not app.modal_open,"single press never buys")
	await check_hint(["双击","2","解锁"],"sealed pad")
	await frames(10);await photo("g253-pad-middle")
	await tap_at(coords,true)
	check(not m.GrainPads.blocked(m.state.battle,pad) and m.state.battle.food==initial-2 and not app.modal_open,"double press buys only this pad, no confirmation")
	check(v.board.get_node_or_null("BattleFailureFloat")==null,"old purchase hint retired")
	var empty_id:int=m.state.battle.plots.find(-1)
	check(empty_id>=0,"has an empty plot")
	if empty_id >= 0:
		var plot:Button=v.plot_buttons[empty_id]
		await press(plot)
		var growth:int=m.state.battle.plots[empty_id]
		var crop:String=m.state.battle.plot_crops[empty_id]
		var remaining:int=m.crop(crop).main_waves-growth
		check(growth>=0 and remaining>0 and m.HarvestWater.stock(m.state.profile)==0,"planted using ordinary UI and no watering item")
		await press(plot)
		await check_hint(["还有 %d 波才能收菜"%remaining,"可从商城购买田园浇水壶","提前一波"],"no watering item")
		check(m.state.battle.plots[empty_id]==growth and m.HarvestWater.stock(m.state.profile)==0,"no early harvest or auto purchase")
		await frames(10);await photo("g253-water-middle")
	app.confirm_restart()
	await frames(6)
	var cancel:=get_button("RestartCancel")
	check(cancel!=null and cancel.theme_type_variation=="JournalPrimaryAction" and (cancel.has_focus() or not render),"deliberate restart still defaults to cancel")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or "--test-user" not in args:quit(2);return
	render=DisplayServer.get_name()!="headless"
	folder=args[0].get_base_dir().path_join("shots")
	DirAccess.make_dir_recursive_absolute(folder)
	app=Scene.instantiate();app.store.folder="user://playtest_ui_1219"
	app.boss_key=NoKeys.new();app.typing_input=NoTyping.new();root.add_child(app)
	await frames(16);app.set_process(false);app.close_modal();app.clear_notice()
	app.model.state.settings.tutorial=false
	app.model.state.profile.achievement_tips.clear()
	await press(app.main_view.get_node("LevelPlaque"));await frames(6)
	verify_sheet(1,1)
	if await dropdown("CampaignChapterSelector",29):
		verify_sheet(291,291)
		await photo("last-sheet")
		check(get_button("CampaignLevel_G300")!=null and get_button("CampaignNext").disabled, "terminal page has G300 and no next page")
	await ui_feedback()
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"shots":pictures,"observations":evidence},"\t"));out.close()
	print("Playtest interaction: ",assertions," checks, failures: ",failures)
	app.queue_free();await frames()
	quit(0 if failures.is_empty() else 1)
