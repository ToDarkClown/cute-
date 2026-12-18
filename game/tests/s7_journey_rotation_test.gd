extends SceneTree
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const ThemeTable := preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Vistas := preload("res://scripts/garden_guard/s7_authored_vistas.gd")
const Weather := preload("res://scripts/garden_guard/s7_4_atmosphere_weather.gd")
const Modes := ["spring", "summer", "autumn", "forest", "snow", "ancient"]
var n := 0
var failures := []
var proof := {}
var app: Node

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, label: String) -> void:
	n += 1
	if not ok:
		failures.append(label)
		push_error(label)

func frames(count: int = 2) -> void:
	for _i in count:
		await process_frame

func expected_zone(numeric: int) -> int:
	return floori(float(numeric - 1) / 5) % 6

func inspect_field(id: String, k: int, tracks: Array) -> void:
	var view = app.main_view
	var b: Dictionary = app.model.state.battle
	var theme: Dictionary = view.route_surface.theme
	var visual := str(theme.get("visual_id",""))
	var curated: bool = visual == "s74_" + str(Modes[k])
	ck(visual == "s74_" + str(Modes[k]) + "_region" or curated,id+" actual painted terrain")
	ck(view.atmosphere_pilot.mode==Modes[k],id+" actual environmental effects")
	ck(view.decor_nodes.size()>0 and not theme.ground.base.is_empty() and not theme.road.texture.is_empty(),id+" scene props and material")
	ck(b.route.paths.size() >= 1 and not app.model.map_data().pads.is_empty(),id+" retains authored routes and placements")
	if id in ["G050","G112","G150","G250","G252"]:
		ck(not curated and not theme.get("authored_vista_active",false) and theme.get("sample_sprites",[]).is_empty(),id+" never reuses a postcard from the displaced region")
	if k==4:
		ck(view.atmosphere_snow.visible and view.atmosphere_snow_tier in [0,1,2] and view.snowbank != null and view.snowbank.animals.size() in [3,4,5],id+" snow and squirrels")
	else:
		ck(not view.atmosphere_snow.visible and view.snowbank==null,id+" no snow leaked")
	if k==5: ck(view.atmosphere_ancient.visible,id+" ancient mist")
	if k==3: ck(view.atmosphere_pilot.torches.size()>0,id+" forest torch")
	if k==1: ck(view.atmosphere_summer_life.visible and view.summer_light.visible,id+" summer life and canopy")
	var safe := true
	var checked := 0
	var board: Dictionary = view._vista_board(false)
	for row in view.vista_plan.get("groups",[]):
		if row.get("id") == "authored":
			continue
		for prop in row.get("props",[]):
			checked += 1
			if not Vistas.safe_rect(prop.rect,board,[]):
				safe = false
	ck(safe,id+" fitted prop footprints leave routes, pads, entry, facilities and goals clear")
	var voice: AudioStreamPlayer = app.audio.main_story_music
	ck(voice.stream!=null and voice.stream.resource_path==tracks[k],id+" native track")
	proof[id]={"visual":visual,"weather":view.atmosphere_pilot.mode,"decor":view.decor_nodes.size(),
		"fitted_props":checked,"music":voice.stream.resource_path if voice.stream!=null else ""}

func run() -> void:
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(1)
		return
	app = AppScene.instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec()+12000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<until:
		await process_frame
	await frames(3)
	app.close_modal()
	var cat = app.model.campaign
	var tracks := [app.audio.MAIN_STORY_MUSIC, app.audio.SUMMER_MUSIC, app.audio.AUTUMN_MUSIC,
		app.audio.FOREST_MUSIC, app.audio.SNOW_MUSIC, app.audio.ANCIENT_MUSIC]
	ck(cat.journey_pages.size()==60, "60 five-stop pages")
	var histogram := [0,0,0,0,0,0]
	for i in range(1,301):
		var id := "G%03d" % i
		var k := expected_zone(i)
		histogram[k] += 1
		var r := "region-%02d" % (k+1)
		ck(ThemeTable.region_for_level(cat,id)==r, id+" theme mapping")
		ck(cat.journey_pages[cat.visit_index[id]].region==r, id+" page agrees")
		ck(cat.chapter_number(id)==ceili(float(i)/10), id+" canonical chapter unchanged")
	ck(histogram==[50,50,50,50,50,50], "50 levels per region")
	ck(ThemeTable.Journey.override_for("G000")=="" and ThemeTable.Journey.override_for("G301")=="" and ThemeTable.Journey.override_for("S7M01")=="",
		"non-campaign/malformed IDs not assigned")
	var restored_weather := Weather.new()
	var restored := {"level":"G291"}
	restored_weather.restore(restored)
	ck(restored_weather.tier_for(restored)==1 and restored_weather.tier_for({"level":"G250"})==-1,
		"restored rotated winter gets neutral fallback and former winter gets none")
	# Unlock fixtures in this isolated profile only; enter via real level plaque/card/briefing.
	for i in range(1, 301):
		var prev := "G%03d" % i
		app.model.state.profile.cleared.append(prev)
		app.model.unlock_clear(prev)
	var native := DisplayServer.get_name()!="headless"
	if not native:
		for i in range(1,301):
			var id := "G%03d" % i
			ck(app.model.start_mission(false,id),id+" starts through normal mission constructor")
			app.main_view.sync_scene()
			app.audio.select_campaign_music(app.model)
			inspect_field(id, expected_zone(i), tracks)
			if i%5==0:
				await process_frame
			if i%30==0:
				print("journey coverage ",i)
		finish_report()
		return
	for i in [1, 5, 6, 30, 31, 50, 100, 112, 150, 200, 250, 252, 290, 291, 295, 296, 300]:
		var id := "G%03d" % i
		var k := expected_zone(i)
		app.close_modal()
		var sign: Button = app.main_view.find_child("LevelPlaque",true,false)
		sign.pressed.emit()
		await frames()
		var selector := app.modal.find_child("CampaignChapterSelector",true,false) as OptionButton
		if selector == null:
			ck(false, id+" missing level browser")
			break
		var page: int = cat.visit_index[id]
		var chosen := -1
		for row in selector.item_count:
			if selector.get_item_metadata(row) == cat.journey_pages[page].region:
				chosen = row
		if chosen < 0:
			ck(false, id+" regional picker")
			break
		selector.select(chosen)
		selector.item_selected.emit(chosen)
		await frames()
		var visit := app.modal.find_child("CampaignVisitSelector",true,false) as OptionButton
		var visit_row := visit.get_item_index(page) if visit!=null else -1
		if visit_row < 0:
			ck(false, id+" scheduled regional visit picker")
			break
		visit.select(visit_row)
		visit.item_selected.emit(visit_row)
		await frames()
		var card: Button = app.modal.find_child("CampaignLevel_"+id,true,false)
		ck(card!=null and not card.disabled,id+" available actual card")
		if card == null: break
		var thumb = card.find_child("CampaignMap",true,false)
		ck(thumb.level.region_id == "region-%02d" % (k+1), id+" thumbnail matches")
		card.pressed.emit()
		await frames()
		# Confirm the authored mechanics briefing and battle replacement if applicable.
		for attempt in 3:
			if app.model.state.battle.level == id: break
			var buttons: Array = app.modal_actions.find_children("*","Button",true,false)
			var target: Button = null
			for raw in buttons:
				var button := raw as Button
				if button.text in ["进入布阵", "确认", "确定", "确认切换", "进入新关卡", "确认开始", "继续", "开始新关卡", "继续出征"]:
					target = button
			if target == null:
				print("confirm labels: ", buttons.map(func(b): return b.text))
				break
			target.pressed.emit()
			await frames()
		if app.model.state.battle.level != id:
			ck(false,id+" player entry")
			app.close_modal()
			app.new_mission(false,id)
		app.close_modal()
		await frames(4)
		var view=app.main_view
		inspect_field(id,k,tracks)
		ck(view.level_chapter.text.contains(cat.journey_pages[page].region_name), id+" battle HUD names the rotated region")
		if i in [50,100,150,200,250,300]:
			var reacted := false
			for raw in view.decor_nodes:
				var sprite := raw as Sprite2D
				if sprite == null or sprite.texture == null or not sprite.visible:
					continue
				var rect := sprite.get_rect()
				for point: Vector2 in [Vector2(.5,.5), Vector2(.5,.72), Vector2(.42,.83)]:
					var local := rect.position + rect.size * point
					var global := sprite.to_global(local)
					if view.scenery_feedback.pick_sprite(view.decor_nodes,global) != sprite:
						continue
					var original := sprite.transform
					if view._scenery_click(view.board.get_global_transform().affine_inverse() * global):
						view.scenery_feedback.advance(.085)
						reacted = sprite.transform != original
						for _step in 5:
							view.scenery_feedback.advance(.095)
						reacted = reacted and sprite.transform==original
					if reacted:
						break
				if reacted:
					break
			ck(reacted,id+" actual prop responds to click and settles at original position")
			proof[id].interactive = reacted
		var voice: AudioStreamPlayer = app.audio.main_story_music
		if native:
			await frames()
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/journey_"+id+".png")
			var enter: Button = view.get_node("ArcadeMenuButton")
			enter.pressed.emit()
			await frames(2)
			app.audio._process(1.0)
			var lobby: AudioStreamPlayer = app.audio.lobby_music
			var pos := lobby.get_playback_position()
			await create_timer(.20).timeout
			ck(lobby.playing and not lobby.stream_paused and lobby.get_playback_position()>pos and voice.stream_paused,id+" lobby resume")
			app.arcade_hub.back.pressed.emit()
			await frames(2)
			app.audio._process(1.0)
			pos = voice.get_playback_position()
			await create_timer(.20).timeout
			ck(voice.playing and not voice.stream_paused and voice.get_playback_position()>pos and lobby.stream_paused,id+" world resume")
	finish_report()

func finish_report() -> void:
	var report := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":n,"failures":failures,"actual":proof},"  "))
	report.close()
	print("journey ",n," checks; ",failures)
	quit(0 if failures.is_empty() else 1)
