extends "res://tests/s75_campaign_promise_test.gd"
## Player plaque, real viewport mouse presses on menus/cards and real PopupMenu
## pointer events. Scope: this isolated profile only; no system input hooks.
func dropdown(key: String, wanted: int) -> bool:
	var box := get_button(key) as OptionButton
	if box == null:
		check(false, key + " missing")
		return false
	await press(box)
	if not is_instance_valid(box):
		check(false, key + " opening click unexpectedly chose a row")
		return false
	var popup := box.get_popup()
	check(popup.visible, key + " click opened")
	if not popup.visible:
		return false
	var old: int = box.selected
	var count: int = box.item_count
	popup.scroll_to_item(wanted)
	await frames(4)
	# Uniform item rows; inset the actual popup panel padding before computing row centres.
	# Local-only coordinates are scaled by the root window's actual content transform,
	# not the current monitor DPI or an assumed 1280-wide rendering size.
	var style := popup.get_theme_stylebox("panel")
	var pad_top := style.get_margin(SIDE_TOP)
	var pad_bottom := style.get_margin(SIDE_BOTTOM)
	var font := popup.get_theme_font("font")
	var row_height := font.get_height(popup.get_theme_font_size("font_size")) + popup.get_theme_constant("v_separation")
	var y := pad_top + (popup.size.y - pad_top - pad_bottom) * (wanted + .5) / count
	if wanted == count - 1:
		y = popup.size.y - pad_bottom - row_height * .5
	var mid := Vector2(popup.size.x*.45, y)
	var client: Vector2 = root.get_final_transform() * (Vector2(popup.position)+mid) if popup.is_embedded() else mid
	var win_id := root.get_window_id() if popup.is_embedded() else popup.get_window_id()
	var hwnd:=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,win_id)
	var output: Array = []
	var workspace := ProjectSettings.globalize_path("res://project.godot").get_base_dir().get_base_dir()
	var helper := workspace.path_join("tools/playtest_popup_click.py")
	var extent := Vector2(popup.size)
	if render:
		await RenderingServer.frame_post_draw
		var captured := root.get_texture().get_image()
		# On this Windows canvas-items configuration the texture metadata said
		# 2000x1125 while its actual captured bitmap and client both measured
		# 1600x900. Normalize against real pixels, not the metadata size.
		if popup.is_embedded():
			extent = Vector2(captured.get_size())
		captured.save_png(folder.path_join("menu_"+key+".png"))
	var posted := OS.execute("python.exe",PackedStringArray([helper,str(OS.get_process_id()),str(hwnd),str(roundi(client.x)),str(roundi(client.y)),str(roundi(extent.x)),str(roundi(extent.y))]),output,true)
	await frames(10)
	var next := get_button(key) as OptionButton
	var committed := posted == 0 and is_instance_valid(next) and next != box and next.selected==wanted
	print(key," old=",old," wanted=",wanted," result=",next.selected if next else -1," pos=",client," posted=",posted," ",output)
	check(committed, key + " window click chose item %d" % wanted)
	if not committed and is_instance_valid(next):
		# Keep covering paging and save isolation if the pointer bridge is unavailable.
		# The separate window-click assertion remains failed in the report.
		next.get_popup().hide()
		next.select(wanted)
		next.item_selected.emit(wanted)
		await frames(5)
	return true

func verify_sheet(from_level: int, selected: int) -> void:
	var cat=app.model.campaign
	var host: Control = app.modal.find_child("CampaignGrid",true,false)
	check(host != null, "sheet present")
	if host == null: return
	var groups := host.get_children()
	check(groups.size() == 2, "two visible region blocks")
	if groups.size() != 2: return
	for j in 2:
		var block: Control = groups[j]
		var cards := block.find_children("CampaignLevel_*", "Button", true, false)
		var first := "G%03d" % (from_level+5*j)
		var reg: Dictionary = cat.journey_pages[cat.visit_index[first]]
		check(cards.size() == 5 and block.get_meta("region")==reg.region and block.get_meta("selected")==(from_level+5*j==selected),first+" actual labeled block, highlight")
		var tab:=get_button("CampaignTab_"+first)
		check(tab != null and reg.region_name in tab.text and tab.icon != null,first+" name/icon")
		for i in cards.size():
			var id := "G%03d" % (from_level+5*j+i)
			var c: Button = cards[i]
			var thumb = c.find_child("CampaignMap",true,false)
			check(c.name=="CampaignLevel_"+id and thumb.level.region_id==reg.region,id+" exact id / preview")
			check(c.disabled==not app.model.available_level(id),id+" lock from real profile")
			check(c.size.x>=196 and c.size.y>=153 and c.get_rect().encloses(Rect2(c.position+thumb.position, thumb.size)),id+" map size")
		if j == 1:
			check(groups[0].get_global_rect().end.y <= block.global_position.y, "both blocks disjoint")
	var range_box := get_button("CampaignChapterSelector") as OptionButton
	check(get_button("CampaignVisitSelector") == null, "no separate seasonal filter in header")
	check(range_box!=null and range_box.item_count==cat.chapter_rows.size() and range_box.get_selected_id()==cat.journey_pages[cat.visit_index["G%03d" % selected]].chapter_index, "current numbered sheet selected")
	if range_box != null:
		for i in range_box.item_count:
			var rows: Array=cat.chapter_rows[i].levels
			var expected := "第 %d–%d 关" % [str(rows.front().id).substr(1).to_int(),str(rows.back().id).substr(1).to_int()]
			check(range_box.get_item_text(i)==expected and range_box.get_item_id(i)==i,"range "+str(i)+" has only official level numbers")
	check(app.content_scroll.get_global_rect().grow(1).encloses(host.get_global_rect()),"ten visible cards fit scroll viewport %s vs %s" % [app.content_scroll.get_global_rect(),host.get_global_rect()])

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or "--test-user" not in args:
		quit(2)
		return
	render = DisplayServer.get_name()!="headless"
	folder=args[0].get_base_dir().path_join("shots")
	DirAccess.make_dir_recursive_absolute(folder)
	app=Scene.instantiate()
	app.store.folder="user://s7_picker_isolated"
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	await frames(16)
	app.set_process(false)
	app.close_modal()
	app.clear_notice()
	app.model.state.profile.achievement_tips.clear()
	var before:=snapshot()
	await press(app.main_view.get_node("LevelPlaque"))
	await frames(6)
	verify_sheet(1,1)
	await snap("selector_first")
	var ok:=await dropdown("CampaignChapterSelector",29)
	if ok:
		verify_sheet(291,291)
		await snap("selector_last")
		check(get_button("CampaignNext").disabled,"last page doesn't wrap")
		await hit("CampaignLevel_G300",true)
		check(app.campaign_view.chapter==29 and before==snapshot(),"clicking a locked level does not mutate battle")
		await hit("CampaignPrevious")
		verify_sheet(281,281)
		await hit("CampaignNext")
		verify_sheet(291,291)
		await hit("CampaignTab_G296")
		verify_sheet(291,296)
		await hit("CampaignRegion")
		await hit("CampaignRegion_region-01")
		await hit("CampaignRegionChapter_visit-G241")
		verify_sheet(241,241)
	app.close_modal()
	app.model.state.settings.large_text=true
	if render:
		root.size=Vector2i(960,540)
		await frames(8)
	await press(app.main_view.get_node("LevelPlaque"))
	await frames(7)
	verify_sheet(1,1)
	await snap("selector_small_large_text")
	check(before==snapshot(),"all navigation read-only; reopening chooses battle not last browsed page")
	await hit("CampaignLevel_G001")
	check(not app.modal_open and app.model.state.battle.level=="G001","click active level re-enters unchanged battle")
	check(app.boss_key.runner.is_empty() and app.typing_input.worker==null,"no input workers")
	var output:=FileAccess.open(args[0],FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"shots":pictures,"evidence":evidence},"  "))
	output.close()
	print("Two-visit sheet assertions ",assertions," failures ",failures.size())
	app.queue_free()
	await frames()
	quit(0 if failures.is_empty() else 1)
