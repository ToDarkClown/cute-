extends "res://tests/s6_pet_intent_test.gd"
## P04 reuses the P03 isolated live scene and Window input helpers.
const NORMAL := Rect2i(0, 0, 1440, 860)
const NEGATIVE := Rect2i(-1680, -960, 1600, 900)
var cases := []
var frame_checks := 0
var label := ""

func place_relative(id: String, pos: Vector2i) -> void:
	at(id, desk.area.position + pos)

func layout(key: String, from: Vector2i, cushion: Vector2i, dpi := 96, work := NORMAL, policy := "screen") -> void:
	label = key
	setup(120, policy, dpi)
	desk.area = work
	place_relative("cushion", cushion)
	var index := 0
	for id in ["plant", "bowl", "chair", "music_box"]:
		place_relative(id, Vector2i(4 + 220 * index, 0))
		index += 1
	app.companion_window.position = work.position + from - Vector2i(app.desktop_view.foot_position())
	app.pet_anchor = app.desktop_foot()
	check(app.desktop_foot() == Vector2(work.position + from), label + " start")
	check(work.encloses(Rect2i(app.companion_window.position, app.companion_window.size)), label + " start window")

func block(id: String, foot: Vector2) -> void:
	at(id, Vector2i((foot - Vector2(desk.windows[id].size) * Vector2(.5, .9)).round()))

func xy(p: Vector2) -> Array:
	return [snappedf(p.x, .01), snappedf(p.y, .01)]

func entries() -> Array[Vector2]:
	var b: Rect2 = desk.bounds("cushion")
	var y := b.position.y + b.size.y * .9
	return [Vector2(b.position.x - 29, y), Vector2(b.end.x + 29, y), Vector2(b.get_center().x, b.end.y + 29)]

func measure() -> Array:
	var results := []
	for option in entries():
		var origin: Vector2 = app.desktop_foot()
		var value := -1.0
		var path: Array[Vector2] = pet.desktop_path(origin, option, true)
		if not path.is_empty():
			value = 0
			for waypoint in path:
				value += origin.distance_to(waypoint)
				origin = waypoint
		results.append(snappedf(value, .01))
	return results

func record() -> void:
	var path := [xy(pet.desk_route)]
	for point in pet.desk_route_points:
		path.append(xy(point))
	cases.append({"case":label, "from":xy(app.desktop_foot()), "goal":xy(pet.desk_goal), "seat":xy(pet.desk_seat()),
		"walking_costs":measure(), "route":path, "work":[xy(desk.area.position),xy(desk.area.end)]})

func visit() -> void:
	tap()
	check(pet.state == "desk_travel" and pet.desk_manual and not app.toast.visible, label + " valid route")
	record()

func reach(target: String) -> void:
	var enclosed := true
	var clear := true
	var blocked_by := ""
	for step in 720:
		if pet.state == target or pet.state == "idle":
			break
		pet.advance(DT, false, false)
		desk.advance(DT)
		frame_checks += 1
		if not desk.area.encloses(Rect2i(app.companion_window.position, app.companion_window.size)):
			enclosed = false
		for id in desk.windows:
			if id == "cushion" and (pet.state != "desk_travel" or pet.leaving_cushion):
				continue
			# Independently sample the production art's foot band at each
			# actual integer window position, allowing one pixel for rounding.
			var b: Rect2 = desk.bounds(id)
			var ground := Rect2(b.position + Vector2(0, .76 * b.size.y), Vector2(b.size.x, .24 * b.size.y))
			if ground.grow_individual(26, 5.48, 26, 5.48).has_point(app.desktop_foot()):
				clear = false
				blocked_by = id
	check(pet.state == target, label + " reached " + target + " not " + pet.state)
	check(enclosed, label + " never leaves usable work area")
	check(clear, label + " avoids other footprints " + blocked_by)
	if target == "desk_sleep":
		check(app.desktop_foot().distance_to(pet.desk_seat()) < 2 and pet.desk_lip.visible, label + " actual seat and lip")

func reject(reason: String) -> void:
	var pos: Vector2 = app.desktop_foot()
	tap()
	clean(label)
	check(app.desktop_foot() == pos and not app.modal_open, label + " stays put")
	check(app.toast.visible and reason in app.toast.text, label + " short reason: " + app.toast.text)
	cases.append({"case":label, "refused":app.toast.text, "seat":xy(pet.desk_seat())})

func edges() -> void:
	for work in [NORMAL, NEGATIVE]:
		var tag := "negative" if work.position.x < 0 else "primary"
		for left in [true, false]:
			var side := tag + ("/left" if left else "/right")
			var from := Vector2i(418 if left else work.size.x - 435, 388)
			layout(side, from, Vector2i(0 if left else work.size.x - 304, 260), 192, work)
			visit()
			check(pet.desk_goal == entries()[1 if left else 0], side + " inside approach")
			reach("desk_sleep")
			layout(side + "/seat_outside", from, Vector2i(0 if left else work.size.x - 152, 300), 96, work)
			reject("挪")
		layout(tag + "/taskbar", Vector2i(340, work.size.y - 40), Vector2i(530, work.size.y - 105), 96, work)
		visit()
		check(pet.desk_goal == entries()[0] and not app.pet_can_land(entries()[2]), label + " taskbar below")
		reach("desk_sleep")
		layout(tag + "/bottom_blocked", Vector2i(340, work.size.y - 40), Vector2i(530, work.size.y - 71), 96, work)
		reject("挪")
		layout(tag + "/top", Vector2i(340, 200), Vector2i(530, 0), 96, work)
		reject("挪")
	layout("work_smaller_than_window", Vector2i(247, 334), Vector2i(397, 270))
	desk.area = Rect2i(0, 0, 220, 184)
	check(not pet.desk_reachable(Vector2(103, 169), true), label + " even clamped origin cannot fit window")
	reject("挪")

func choices() -> void:
	for dpi in [96, 192]:
		# P01 blocked_first: nearest entrance occupied; route around its footprint.
		layout("blocked_first/%d" % dpi, Vector2i(247, 334), Vector2i(397, 270 if dpi == 96 else 206), dpi, NORMAL, "nearby")
		app.pet_anchor += Vector2(16, 0)
		block("plant", entries()[0])
		visit()
		check(pet.desk_goal == entries()[2] and not pet.desk_route_points.is_empty(), label + " cheaper bottom route")
		reach("desk_sleep")
		pet.remaining = .01
		reach("desk_wake")
		reach("desk_travel")
		check(pet.leaving_cushion and pet.desk_goal == entries()[2] and pet.desk_route_points.is_empty(), label + " crosses own lip on exit without circling cushion")
		reach("idle")
		check(app.pet_can_reach(app.desktop_foot()), label + " returns to original circle")
	layout("far_side_only", Vector2i(250, 364), Vector2i(500, 300))
	block("plant", entries()[0])
	block("bowl", entries()[2])
	visit()
	check(pet.desk_goal == entries()[1], label + " uses opposite side")
	reach("desk_sleep")
	layout("shorter_detour", Vector2i(490, 442), Vector2i(500, 300))
	block("plant", Vector2(472, 406))
	var origin: Vector2 = app.desktop_foot()
	var costs := measure()
	check(origin.distance_to(entries()[0]) < origin.distance_to(entries()[2]), label + " closest is left")
	check(costs[2] > 0 and costs[0] > costs[2] and costs[1] > costs[2], label + " shortest valid walk is bottom")
	visit()
	check(pet.desk_goal == entries()[2], label + " actual cost beats geometric distance")
	reach("desk_sleep")
	for wide in [true, false]:
		layout("two_sides_" + ("open" if wide else "detour"), Vector2i(230, 350), Vector2i(650, 286))
		block("plant", Vector2(400, 332 if wide else 340))
		block("bowl", Vector2(420, 369 if wide else 361))
		visit()
		check(pet.desk_route_points.is_empty() == wide, label + " traversability")
		reach("desk_sleep")
	layout("seat_blocked", Vector2i(230, 350), Vector2i(650, 286))
	block("plant", pet.desk_seat())
	reject("挡住")
	layout("all_blocked", Vector2i(260, 364), Vector2i(500, 300))
	var doors := entries()
	block("plant", doors[0])
	block("bowl", doors[1])
	block("chair", doors[2])
	check(measure() == [-1.0, -1.0, -1.0], label + " all entrances physically unavailable")
	reject("挡住")
	place_relative("music_box", Vector2i(200, 475))
	tap("music_box")
	var goal: Vector2 = pet.desk_goal
	var progress: float = pet.remaining
	tap("cushion", true)
	check(pet.interaction_id == "music_box" and pet.desk_goal == goal and pet.remaining == progress, "blocked request preserves previous choice and pauses while held")
	pet.advance(DT, false, false)
	check(pet.interaction_id == "music_box" and pet.desk_goal == goal and is_equal_approx(pet.remaining, progress - DT), "previous walk resumes after release")
	check("挡住" in app.toast.text and not desk.cooldowns.has("music_box"), "failed request leaves progress and cooldown alone")
	pet.stop_furniture_music()

func moving() -> void:
	for changed in [false, true]:
		layout("target_revision_%s" % changed, Vector2i(245, 350), Vector2i(470, 286))
		visit()
		var old: Vector2 = pet.desk_goal
		for n in 25:
			pet.advance(DT, false, false)
		var prior: Vector2 = app.desktop_foot()
		place_relative("cushion", Vector2i(570, 405))
		if changed:
			desk.layout_revision += 1
		pet.advance(DT, false, false)
		check(app.desktop_foot() == prior and pet.desk_goal != old and pet.desk_goal in entries(), label + " replans before moving")
		record()
		reach("desk_sleep")
	layout("work_changed", Vector2i(639, 240), Vector2i(500, 300))
	visit()
	var old: Vector2 = pet.desk_goal
	check(old == entries()[1], label + " originally right")
	desk.area = Rect2i(0, 0, 786, 700)
	pet.advance(DT, false, false)
	check(not app.pet_can_land(old) and pet.desk_goal in entries() and pet.desk_goal != old, label + " stale excluded before reachability")
	record()
	reach("desk_sleep")
	layout("obstacle_revision", Vector2i(247, 350), Vector2i(545, 286))
	visit()
	block("plant", entries()[0])
	desk.layout_revision += 1
	pet.advance(DT, false, false)
	check(pet.desk_goal in [entries()[1], entries()[2]], label + " newly blocked")
	record()
	reach("desk_sleep")
	layout("moved_onto_edge", Vector2i(245, 350), Vector2i(470, 286))
	visit()
	var start: Vector2 = app.desktop_foot()
	place_relative("cushion", Vector2i(570, 0))
	pet.advance(DT, false, false)
	clean(label)
	check(app.desktop_foot() == start and "挪" in app.toast.text, label + " invalid change stops without walking to old goal")
	layout("moved_boarding", Vector2i(245, 350), Vector2i(470, 286))
	visit()
	reach("desk_board")
	var board_remaining: float = pet.remaining
	desk.layout_revision += 1
	pet.advance(DT, false, false)
	check(pet.state == "desk_board" and pet.remaining < board_remaining, "unrelated layout change keeps valid boarding in progress")
	place_relative("cushion", Vector2i(610, 365))
	pet.advance(DT, false, false)
	check(pet.desk_goal in entries() and not pet.desk_lip.visible, label + " boarding old lip cleared")
	reach("desk_sleep")
	layout("exit_blocked", Vector2i(245, 350), Vector2i(470, 286))
	visit()
	reach("desk_sleep")
	block("plant", pet.desk_goal)
	desk.layout_revision += 1
	pet.remaining = .01
	reach("desk_wake")
	reach("desk_travel")
	check(pet.leaving_cushion and pet.desk_goal != entries()[0], label + " safe exit recalculated")
	reach("idle")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size() < 2 or DisplayServer.get_name() != "headless":
		quit(2)
		return
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	camp = app.model.state.camp
	settings = app.model.state.settings
	settings.pet_scale = 1.0
	settings.pet_locked = false
	settings.reduced_motion = false
	if "claude" not in app.model.state.profile.unlocked:
		app.model.state.profile.unlocked.append("claude")
	app.model.camp_goals.select_actor("claude")
	camp.pet_life.furniture.assign(["cushion", "plant", "bowl", "chair", "music_box"])
	app.switch_mode("pet")
	await process_frame
	await process_frame
	app.set_process(false)
	app.desktop_view.set_process(false)
	desk = app.desk_furniture
	pet = app.desktop_view.pet_life
	for id in camp.pet_life.furniture:
		desk.place(id)
	edges()
	choices()
	moving()
	app.audio.stop_all()
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions, "failures":failures, "frame_checks":frame_checks, "cases":cases}, "\t"))
	f.close()
	print("P04 ", assertions, " checks; ", frame_checks, " frames; failures: ", failures.slice(0, 25))
	quit(0 if failures.is_empty() else 1)
