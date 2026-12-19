extends "res://tests/s7_sluice_auto_native.gd"
const WaterArt := preload("res://scripts/garden_guard/s7_sluice_water_art.gd")

func capture(label: String) -> void:
	await super.capture(label)
	if label.begins_with("01-"):
		ck(app.main_view.route_surface.external_wet_art and app.main_view.route_surface.wet_road_marks.size()==2, "one textured wetland, original two terrain marks retained for placement")
		ck(ResourceLoader.exists(WaterArt.POOL_PATH) and WaterArt._pool_art != null, "actual registered water art loaded, not fallback")
		ck(WaterArt._canals.size() == 1 and not WaterArt._canals.values()[0].data.is_empty(), "north generated one cached flowing mesh")
	elif label.begins_with("04-"):
		ck(WaterArt._canals.size() == 2 and WaterArt._canals.values().all(func(q):return not q.data.is_empty()), "north and south each have their own cached geometry")
		var old_index: int = app.model.state.settings.main_speed_index
		for i in range(8):
			if is_equal_approx(app.speed,3.0):break
			app.cycle_speed()
		ck(is_equal_approx(app.speed,3.0), "real speed button reached 3x")
		var start_tick: int = app.model.state.battle.tick
		app.paused = false
		await create_timer(0.60).timeout
		ck(app.model.state.battle.tick > start_tick, "timeline really advanced live at 3x")
		await super.capture("06-three-times-flow")
		evidence["06-three-times-flow"]["speed"] = app.speed
		evidence["06-three-times-flow"]["tick_delta"] = app.model.state.battle.tick - start_tick
		app.paused = true
		app.model.state.settings.main_speed_index = old_index
		app.main_view.refresh()
	elif label.begins_with("05-"):
		ck(app.model.state.settings.reduced_motion and app.model.state.battle.phase == "battle", "small screenshot confirms battle reduced motion")
