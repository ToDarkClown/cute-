extends SceneTree

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
const EconomyArcade = preload("res://scripts/garden_guard/economy/arcade_registry.gd")
const BreakoutCatalog = preload("res://scripts/garden_guard/breakout_catalog.gd")
var app: Node
var assertions := 0
var failures := []
var scores := {}
var pinball_frame_ms := {}

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func frames() -> void:
	await process_frame
	await process_frame
	await process_frame

func mouse_button(window: Window, point: Vector2, down: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	event.pressed = down
	window.push_input(event, true)

func click(window: Window, point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	mouse_button(window, point, true, button)
	mouse_button(window, point, false, button)
	await frames()

func press_key(window: Window, key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = down
	window.push_input(event, true)

func check_header_drag(description: String, point: Vector2) -> void:
	var window: Window = app.companion_window
	mouse_button(window, point, true)
	check(is_instance_valid(app.window_drag_handle), description + " starts window drag at " + str(point))
	mouse_button(window, point, false)
	check(app.window_drag_handle == null, description + " releases window drag")

func check_header_edges(description: String) -> void:
	var width: int = app.companion_window.content_scale_size.x
	check_header_drag(description, Vector2(2, 24))
	check_header_drag(description, Vector2(width - 2, 24))

func check_arcade_resize(kind: String) -> void:
	var window: Window = app.companion_window
	var logical := window.content_scale_size
	var original_size := window.size
	check(app.arcade_resize_grip.is_visible_in_tree() and window.borderless and window.unresizable
		and window.mouse_passthrough_polygon.is_empty(), kind + " exposes only the in-game resize grip")
	var smaller := Vector2i((Vector2(logical) * .8).round())
	window.size = smaller
	await frames()
	app.resize_companion()
	await frames()
	check(window.size == smaller, kind + " can shrink below the logical canvas and keeps the resized dimensions")
	await shot(kind + "_small")
	window.size = logical + Vector2i(88, 44)
	await frames()
	app.resize_companion()
	await frames()
	check(window.size.y == logical.y + 44 and is_equal_approx(float(window.size.x),
		roundf(float(logical.x) * window.size.y / logical.y)), kind + " restores legacy wide sizes using the cabinet aspect ratio")
	await shot(kind + "_large")
	window.size = original_size
	await frames()

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = app.current_window().get_texture().get_image()
	image.save_png(OS.get_cmdline_user_args()[0].get_base_dir() + "/s5_arcade_" + name + ".png")
	var far := image.get_size() - Vector2i(3, 3)
	for corner in [Vector2i(2, 2), Vector2i(far.x, 2), Vector2i(2, far.y), far]:
		check(image.get_pixelv(corner).a == 0.0, name + " leaves arcade corner clear at " + str(corner))

func events(a: Dictionary, kind: String) -> Array:
	return a.events.filter(func(event): return event.kind == kind)

func aiming(kind: String) -> Dictionary:
	var a := Rules.new_game(kind, 12345, false, 1, false)
	Rules.tick(a, 2)
	for attempt in range(16):
		if a.ended or a.score >= Arcade.GOALS[kind][1]:
			break
		if a.stage_wait > 0:
			Rules.tick(a, 2)
		var points := []
		if kind == "play_bubble":
			for b in a.grid:
				points.append(Rules.bubble_position(b))
		else:
			# 连珠小径 owns its own spline track; aim at the real bead centres.
			var data: Dictionary = Rules.Marble.track_data(a)
			for bead in a.marble.beads:
				points.append(Rules.Marble.Track.point_at(data, float(bead.s)))
		var best := {}
		for swap in [false, true]:
			for point in points:
				var trial := a.duplicate(true)
				if swap:
					Rules.input(trial, point, false, true)
				if not Rules.input(trial, point, true):
					continue
				Rules.tick(trial, 1.1)
				if best.is_empty() or (not trial.ended and trial.score > best.score):
					best = trial
		if best.is_empty():
			break
		a = best
	check(a.score >= Arcade.GOALS[kind][0], kind + " reaches goal from shots: " + str(a.score))
	check(Rules.valid(a), kind + " live trajectory remains valid")
	return a

func simulate(a: Dictionary) -> void:
	Rules.tick(a, 2)
	for i in range(7800):
		if a.ended:
			break
		var p := Vector2(240, 300)
		match a.kind:
			"play_pea":
				var target := Vector2(float(a.pet_x), 300)
				var lowest: Dictionary = {}
				var thorn_risk := false
				for seed in a.seeds:
					if int(seed.kind) == Rules.SeedCatalog.Kind.THORN:
						if absf(float(seed.x) - float(a.pet_x)) < 74.0 and float(seed.y) > 200.0 and float(seed.y) < 330.0:
							thorn_risk = true
					elif float(seed.y) < 322.0 and (lowest.is_empty() or float(seed.y) > float(lowest.y)):
						lowest = seed
				if thorn_risk:
					target.x = clampf(float(a.pet_x) + (86.0 if a.pet_x < 240.0 else -86.0), 54.0, 426.0)
				elif not lowest.is_empty():
					target.x = float(lowest.x)
					var need: int = Rules.SeedCatalog.required_color(int(lowest.kind))
					if need >= 0 and need != int(a.color) and not Rules.Seed.harvest_active(a):
						Rules.input(a, target, true)
				p = target
				Rules.input(a, p)
			"play_ball":
				Rules.input(a, Vector2(a.ball[0] + 10 * sin(i * .11), 300))
				if a.await_launch:
					Rules.launch(a)
			"play_pinball":
				if a.await_launch:
					Rules.launch(a)
				else:
					Rules.input(a,p,true)
		Rules.tick(a, 1.0 / 60)
		if i % 180 == 0 and not Rules.valid(a):
			check(false, a.kind + " invalid after play " + str(i))
			break
	check(a.score >= Arcade.GOALS[a.kind][0], a.kind + " reaches goal through physics: " + str(a.score))

func guards() -> void:
	var m = app.model
	m.start_mission(false, "G001")
	m.farm(0)
	var b: Dictionary = m.state.battle
	b.food = 20
	check(m.place("bigmouth", 0) and m.place("healer", 1), "two guards available")
	app.main_view.rebuild()
	await frames()
	var start_food: int = b.food
	var first: Dictionary = b.guardians[0].duplicate(true)
	var second: Dictionary = b.guardians[1].duplicate(true)
	var origin: Vector2 = app.main_view.board.position
	await click(root, origin + m.pad_position(0))
	await click(root, Vector2(850, 604))
	await click(root, origin + m.pad_position(1))
	check(app.main_view.selected_guard_id == second.id and not app.modal_open, "second guard is selected without modal")
	check(b.guardians == [first, second] and b.food == start_food, "selecting each guard from a cleared selection preserves the formation")
	await click(root, origin + m.pad_position(1), MOUSE_BUTTON_RIGHT)
	var remove_button := app.modal_actions.get_child(0) as Button
	await click(root, remove_button.get_global_rect().get_center())
	check(b.guardians.size() == 1 and b.food == start_food + m.definition("healer").cost, "explicit recall gives full refund")
	app.main_view.selected = "healer"
	await click(root, origin + m.pad_position(2))
	check(b.guardians.size() == 2 and b.guardians[1].pad == 2 and b.food == start_food, "explicit recruiting places new guard on chosen pad")

func inject_seed(a: Dictionary, color: int, x: float = 240, y: float = 297) -> void:
	a.seeds.append({"id":Rules.id(a),"kind":color,"x":x,"y":y,"fall":120.0,"vx":0.0,
		"wave":0.0,"phase":0.0,"spin":0.0,"t":1.0})
	Rules.tick(a, 1.0 / 120)

func check_seed_rules() -> void:
	var a := Rules.new_game("play_pea", 79, false)
	a.ready_for = 0.0
	a.spawn_in = 1.9
	a.color = 1
	inject_seed(a, 0)
	check(a.score == -1 and Rules.valid(a), "wrong color deducts one from zero and can be saved")
	Rules.input(a, Vector2(240, 300), true)
	inject_seed(a, 0)
	check(a.score == 0 and a.combo == 1, "swapping to the matching color scores one")
	# 落在篮口下方、还没越界的位置：一次 tick 后越过 MISS_Y 就算漏接。
	inject_seed(a, 0, 50, 345.6)
	check(a.score == 0 and a.combo == 0, "misses only break the combo")
	# 能量门槛按阶段递增，这里按当前门槛把能量填满，再注入一颗同色种子触发丰收。
	var guard := 0
	while int(a.harvest.phase) == 0 and guard < 40:
		guard += 1
		inject_seed(a, 0)
	check(int(a.harvest.phase) == 1 and int(a.harvests) == 1, "a full energy bar opens the harvest phase")
	check(guard >= 8 and guard <= 16, "first harvest needs 8~16 matching catches: " + str(guard))
	check(a.combo >= 8, "harvest keeps the combo alive")
	inject_seed(a, 1)
	check(a.score >= 8, "harvest accepts the opposite color at double score")
	Rules.tick(a, 0.6)
	check(a.seeds.all(func(seed): return int(seed.kind) != Rules.SeedCatalog.Kind.THORN) and Rules.valid(a),
		"harvest round stays valid")
	# 清场后单独推进，验证丰收一定会收尾且不会自我重入
	a.seeds.clear()
	a.queue.clear()
	a.spawn_in = 1.9
	var harvests_before := int(a.harvests)
	Rules.tick(a, 9.0)
	check(int(a.harvest.phase) == 0, "harvest closes after the exit window")
	check(int(a.harvests) == harvests_before, "no harvest re-enters itself")
	var late := Rules.new_game("play_pea", 79, false)
	late.ready_for=0.0
	late.spawn_in=1.9
	late.elapsed=Rules.SeedCatalog.DURATION - 0.1
	inject_seed(late, 1)
	check(Rules.valid(late) and late.elapsed <= late.duration, "last-second catch stays inside the clock")

func run() -> void:
	check_seed_rules()
	var m := Model.new()
	m.start_mission()
	m.state.mode = "pet"
	var store := Store.new()
	store.folder = "user://arcade_deluxe"
	m.camp_goals.start_activity("play_pea")
	var negative: Dictionary = m.state.camp.activity
	negative.ready_for=0.0
	negative.color=1
	inject_seed(negative, 0)
	check(store.save(m.state) and store.load_state().camp.activity.score == -1, "negative round scores survive saving")
	Rules.end(negative, true)
	negative.end_for=0.0
	m.camp_goals.activity_tick(.01)
	check(store.save(m.state) and store.load_state().camp.activity_result.score == -1, "negative result scores survive saving")
	for kind in Rules.KINDS:
		var a: Dictionary
		if kind in ["play_marble", "play_bubble"]:
			a = aiming(kind)
		else:
			a = Rules.new_game(kind, 982, true)
			simulate(a)
		scores[kind] = a.score
		m.camp_goals.stop_activity()
		check(m.camp_goals.start_activity(kind), "new game starts " + kind)
		var before: Dictionary = Model.normalize(m.state.camp.activity.duplicate(true))
		m.state.camp.activity.paused = true
		check(store.save(m.state), "save round from older version with paused flag " + kind + " " + store.error)
		var loaded: Variant = store.load_state()
		check(loaded != null and loaded.camp.activity == before, "restore old round ready to play " + kind)
		a.id = m.state.camp.activity.id
		a.actor = m.state.camp.activity.actor
		m.state.camp.activity = a
		m.state.profile.supply = 0
		Rules.end(a,true)
		a.end_for = 0
		m.camp_goals.activity_tick(.01)
		var supply: int = m.state.profile.supply
		m.camp_goals.finish_activity()
		check(supply > 0 and m.state.profile.supply == supply, "real score settles once " + kind)
	var bubble := Rules.new_game("play_bubble", 2, false, 1, false)
	bubble.grid = [{"id":1,"row":0,"col":2,"color":0},{"id":2,"row":1,"col":2,"color":1},{"id":3,"row":1,"col":3,"color":1},{"id":4,"row":2,"col":3,"color":2}]
	Rules.attach_bubble(bubble, Rules.bubble_position({"row":1,"col":1}), 1)
	check(bubble.score == 50 and bubble.grid.size() == 1, "bubble pop and detached ball scored correctly")
	check(events(bubble,"pop")[0].balls.size() == 3 and events(bubble,"fall")[0].balls.size() == 1, "separate pop and fall event payloads")
	var chain := Rules.new_game("play_marble", 2, false)
	chain.ready_for = 0.0
	var board: Dictionary = chain.marble
	board.beads = []
	board.pending = 0
	for i in range(6):
		board.beads.append({"id": Rules.Marble.next_id(chain), "color": [0, 0, 1, 1, 0, 0][i],
			"s": 620.0 - float(i) * 30.0, "special": 0, "touching": false})
	Rules.Marble.mirror(chain)
	Rules.insert_marble(chain, 2, 1)
	Rules.tick(chain, 1.0)
	check(chain.score == 70 and chain.stage_wait > 0.0 and events(chain, "chain").size() == 1,
		"chain reaction scores and advances")
	Rules.tick(chain, 2.0)
	check(chain.stage == 2 and not chain.chain.is_empty(), "clear opens playable next board")
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames()
	await guards()
	app.switch_mode("pet")
	app.model.state.settings.large_text = true
	var visible_kinds: Array = ["play_pinball"] if "--pinball-only" in OS.get_cmdline_user_args() else Rules.KINDS
	for kind in visible_kinds:
		app.model.camp_goals.stop_activity()
		app.model.camp_goals.start_activity(kind)
		if kind == "play_bubble":
			# The original cabinet/feedback assertions cover a resumed v4 game.
			# New rounds and the modern cabinet are exercised by s5_bubble_test.
			var current: Dictionary = app.model.state.camp.activity
			var restored := Rules.new_game(kind, current.rng, current.easy, 1, false)
			restored.id = current.id
			restored.actor = current.actor
			app.model.state.camp.activity = restored
		app.resize_companion()
		await frames()
		var active: Dictionary = app.model.state.camp.activity
		check(app.desktop_view.find_children("*", "Button", true, false).all(
			func(button): return not (button.text.begins_with("暂停") or button.text.begins_with("继续"))),
			"no pause or resume button " + kind)
		active.ready_for = 1.0
		app.companion_window.focus_exited.emit()
		var ready_for: float = active.ready_for
		app._process(.25)
		check(active.ready_for < ready_for and not active.paused, "game advances after focus loss " + kind)
		await check_arcade_resize(kind)
		active.ready_for = 0
		check(app.companion_window.content_scale_size == Vector2i(480,400), kind + " opens standard arcade window")
		check_header_edges(kind)
		var view: Node = app.desktop_view.get_child(0)
		var exit: Control = view.get_node("ArcadeToolbar/Exit")
		if kind == "play_pea":
			# V2.1 起接种子自己画完整 HUD，不再常驻一条操作提示压在场地上。
			check(view.get_node_or_null("ArcadeGuide") == null, "接种子不再常驻操作提示条")
			check(view.seed_view != null and view.seed_view.get("banner_kind") != null,
				"接种子表现层接管了提示与 HUD")
		if kind == "play_ball":
			# 弹球消砖同样自带 HUD：操作说明移到底部木质操作栏。
			check(view.get_node_or_null("ArcadeGuide") == null, "弹球消砖不再常驻顶部提示条")
			check(view.breakout_view != null and view.breakout_view.activity.has("breakout"),
				"弹球消砖由自己的台面接管 HUD")
			check(view.get_node_or_null("ArcadeToolbar/Pause") != null, "弹球消砖提供随时暂停")
		if kind == "play_marble":
			# 连珠小径 Scheme A 自带玄岩金丝 HUD：静态说明收进 ? 弹层，顶中为八角波次玉徽，底栏凹刻流金槽承接实时反馈。
			check(view.get_node_or_null("ArcadeGuide") == null, "连珠小径不再常驻顶部静态提示框")
			check(view.marble_view != null and view.get_node_or_null("MarbleHelp") != null,
				"连珠小径由玄岩金丝界面与 ? 弹层接管 HUD")
			Rules.feedback(active, "测试局内反馈")
			view.refresh_hud(active)
			check(view.marble_view.hud_whisper == active.feedback and view.marble_view.hud_whisper_loud,
				"连珠小径局内反馈写入底部铭文槽强调态")
			active.feedback_for = 0.0
			view.refresh_hud(active)
			check(not view.marble_view.hud_whisper_loud, "连珠小径局内反馈到期恢复平静态")
		if kind != "play_bubble" and kind != "play_pea" and kind != "play_ball" and kind != "play_marble":
			var guide := view.get_node("ArcadeGuide") as Label
			var idle_style := guide.get_theme_stylebox("normal")
			var guide_area := Rect2(388, 190, 81, 106) if kind == "play_pinball" else Rect2(80, 0, 320, 69)
			check(guide_area.encloses(guide.get_rect()) and guide.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"大字号操作提示完整显示在侧面或顶部 " + kind)
			Rules.feedback(active, "测试局内反馈")
			view.refresh_hud(active)
			check(guide.text == active.feedback and guide.get_theme_stylebox("normal") != idle_style,
				"局内反馈使用强调配色 " + kind)
			active.feedback_for = 0.0
			view.refresh_hud(active)
			check(guide.text == view.TIPS[kind], "局内反馈到期恢复操作说明 " + kind)
		if kind == "play_bubble":
			var guide := view.get_node("BubbleGuide") as Label
			var guide_bounds := guide.get_rect()
			check(guide_bounds.end.y <= 55 and guide.text.contains("双倍分"), "泡泡龙规则位于棋盘上方，大字号完整可见")
			check(view.get_node_or_null("ArcadeFooter") == null and view.find_children("*", "Label", true, false).all(
				func(label: Label): return not label.visible or label.get_global_rect().end.y < exit.get_global_rect().position.y),
				"底部操作区只有按钮")
			var window_size: Vector2i = app.companion_window.size
			active.grid = [{"id":101,"row":0,"col":2,"color":0},{"id":102,"row":1,"col":2,"color":1},{"id":103,"row":1,"col":3,"color":1},{"id":104,"row":2,"col":3,"color":2}]
			active.next_id = 105
			Rules.attach_bubble(active,Rules.bubble_position({"row":1,"col":1}),1)
			await frames()
			check(view.effects.any(func(effect): return effect.kind=="pop") and view.effects.any(func(effect): return effect.kind=="fall"), "visual layer receives both animations")
			var tip := view.get_node("BubbleFeedback") as Label
			check(tip.visible and tip.text == "消除3 · 掉落1 · 连击1" and not guide.visible
				and Rect2(145, 0, 190, 55).encloses(tip.get_rect()), "消除与掉落反馈使用顶部提示位")
			check(guide.get_rect() == guide_bounds and app.companion_window.size == window_size,
				"泡泡龙反馈不改变顶部说明或窗口尺寸")
			var motion := InputEventMouseMotion.new()
			motion.position = Vector2(240, 185)
			app.companion_window.push_input(motion, true)
			check(tip.mouse_filter == Control.MOUSE_FILTER_IGNORE and active.aim == [motion.position.x, motion.position.y],
				"顶部反馈期间棋盘仍可瞄准")
			var tip_origin := tip.position
			await shot("bubble_pop")
			var drop: Dictionary = view.effects.filter(func(effect): return effect.kind=="fall")[0]
			while drop.age < .35:
				active.paused = false
				await process_frame
			await shot("bubble_fall")
			check(active.score == 50, "animation cannot modify score")
			active.feedback_for = .1
			view.refresh_hud(active)
			check(tip.position.y < tip_origin.y and tip.modulate.a < 1.0, "泡泡龙浮层到期前上浮淡出")
			app.model.state.settings.reduced_motion = true
			view.refresh_hud(active)
			check(tip.position == tip_origin and tip.modulate.a == 1.0, "减少动态效果时静止显示提示")
			app.model.state.settings.reduced_motion = false
			active.feedback_for = 0.0
			view.refresh_hud(active)
			check(not tip.visible and guide.visible and guide.get_rect() == guide_bounds, "到期恢复顶部规则")
			if active.has("bubble"):
				active.bubble.credit = 20
			else:
				active.economy_credit = 20
			active.economy_ms = 10000.0
			var payout := EconomyArcade.quote(kind, 20, 10000)
			Rules.end(active, true)
			active.end_for = 0.0
			var balance_before: int = app.model.state.profile.coins
			app._process(.01)
			app.desktop_view.refresh()
			var wallet: Label = app.desktop_view.find_child("ArcadeCoinBalance", true, false)
			check(wallet.text == "余额 " + Model.Economy.format(balance_before), "结算余额从派彩前开始滚动")
			await create_timer(.16).timeout
			check(app.model.state.profile.coins == balance_before + payout and payout > 0 and payout < 50
				and wallet.text == "余额 " + Model.Economy.format(balance_before + payout),
				"小额分数挑战派彩快速显示实收余额")
			await frames()
			check(app.companion_window.content_scale_size == Vector2i(480,400), "modern result stays in same size window")
			check(app.model.state.camp.activity_result.score == 50, "result shows committed score")
			check_header_edges("arcade result")
			app.notify("成就达成 · 陪玩有方")
			var notice: Rect2 = app.toast_back.get_rect()
			var result_toolbar: Control = app.desktop_view.find_child("ArcadeToolbar", true, false)
			check(not notice.intersects(Rect2(24, 338, 130, 38)) and notice.end.y < result_toolbar.position.y,
				"泡泡龙结算成就显示在按钮上方")
			check(app.desktop_view.find_children("*", "Label", true, false).all(
				func(label: Label): return not label.visible or label.get_global_rect().end.y < result_toolbar.position.y),
				"泡泡龙结算底部也只有按钮")
			await shot("result")
			await click(app.companion_window, Vector2(76,358))
			check(not app.model.state.camp.activity.is_empty() and app.model.state.camp.activity.score == 0, "replay starts fresh game from result")
			active = app.model.state.camp.activity
			active.ready_for = 0
			active.paused = false
		elif kind == "play_pinball":
			for button_name in ["LeftFlipper", "RightFlipper", "Plunger"]:
				var control := view.get_node(button_name) as Button
				check(control.position.y >= 348, button_name + " stays below the pinball table")
			press_key(app.companion_window, KEY_ENTER, true)
			Rules.tick(active, .55)
			check(active.await_launch and active.pinball.charge > .55, "pinball Enter holds the plunger")
			press_key(app.companion_window, KEY_ENTER, false)
			check(active.shots == 1 and not active.await_launch, "pinball Enter release launches a single ball")
			active.pinball.balls.clear()
			active.await_launch = true
			await click(app.companion_window, Vector2(240,192))
			check(active.shots == 2 and not active.await_launch, "pinball preserves click-to-launch")
			active.pinball.balls.clear()
			active.await_launch = true
			view.refresh_hud(active)
			var plunger: Button = view.get_node("Plunger")
			var plunger_point := plunger.get_global_rect().get_center()
			mouse_button(app.companion_window, plunger_point, true)
			Rules.tick(active, .55)
			check(active.pinball.charge > .55, "the bottom plunger charges on mouse hold")
			mouse_button(app.companion_window, plunger_point, false)
			check(active.shots == 3, "the bottom plunger launches on mouse release")
			var left_flipper: Button = view.get_node("LeftFlipper")
			var left_point := left_flipper.get_global_rect().get_center()
			mouse_button(app.companion_window, left_point, true)
			check(view.left_held, "the bottom flipper responds to mouse hold")
			mouse_button(app.companion_window, left_point, false)
			check(not view.left_held, "the bottom flipper responds to mouse release")
			press_key(app.companion_window, KEY_A, true)
			Rules.tick(active, .025)
			var raised: float = active.pinball.angles[0]
			press_key(app.companion_window, KEY_A, false)
			Rules.tick(active, .025)
			check(raised < .1 and active.pinball.angles[0] > raised and active.left_for == 0,
				"pinball keyboard flipper starts returning immediately on release")
			Rules.Pinball.start_multiball(active)
			await frames()
			await shot("pinball_multiball")
			var frame_times: Array[float] = []
			var previous := Time.get_ticks_usec()
			for i in range(60):
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				frame_times.append((now - previous) / 1000.0)
				previous = now
			frame_times.sort()
			pinball_frame_ms = {"p50": frame_times[30], "p95": frame_times[56]}
		elif kind == "play_ball":
			await check_breakout_power_bar(view, active)
			await click(app.companion_window,Vector2(240,192))
			check(not active.await_launch, kind + " launches from normal pointer input")
			check_resize_clearance("弹球消砖局内")
		elif kind == "play_marble":
			check(view.status.get_rect().end.x < 160.0
				and view.detail.position.x > 294.0,
				"连珠小径顶栏左右文字与正中八角玉徽互不遮挡")
			await click(app.companion_window,Vector2(155,160))
			check(active.shots == 1, "marble pointer launches")
			check_resize_clearance("连珠小径局内")
		else:
			var original_color: int = active.color
			await click(app.companion_window, Vector2(100,295))
			check(active.pet_x == 100 and active.color != original_color, "left click moves the catcher and switches color")
			Rules.tick(active, .8)
		await shot(kind)
		if kind == "play_marble":
			var marble_view: Control = app.desktop_view.get_child(0).marble_view
			var balance_before: int = app.model.state.profile.coins
			active.level_done = true
			active.score = 120
			active.economy_credit = 120
			active.economy_ms = 60000.0
			var expected := EconomyArcade.quote(kind, 120, 60000, active.level)
			await create_timer(.6).timeout
			check(marble_view.next_button.visible and app.model.state.profile.coins == balance_before + expected
				and active.economy_checkpoint.paid == expected,
				"连珠小径关间页提交金币检查点，保留下一关入口")
			await shot("marble_level_result")
		if kind == "play_ball" or kind == "play_marble":
			active.score = 120
			Rules.end(active, true)
			active.end_for = 0.0
			app._process(.01)
			app.desktop_view.refresh()
			await create_timer(.5).timeout
			var coin := app.desktop_view.find_child("ArcadeCoinResult", true, false) as Label
			var result: Dictionary = app.model.state.camp.activity_result
			# 结算页的本局金币：正数带 +，零金币只写 0（不做成奖励的样子）。
			var expected := ("+" + Model.Economy.format(result.coins)) if result.coins > 0 else "0"
			check(coin != null and coin.text == expected, kind + " 结算突出实收金币")
			await shot(kind + "_result")
		if kind == "play_pinball":
			active.score = 151
			active.economy_credit = 151
			active.economy_ms = 60000.0
			var checkpoint: Dictionary = active.get("economy_checkpoint", {})
			var payout := EconomyArcade.quote(kind, 151 - int(checkpoint.get("credit", 0)),
				60000 - int(checkpoint.get("elapsed_ms", 0)))
			var already_paid := int(checkpoint.get("paid", 0))
			var balance_before: int = app.model.state.profile.coins
			active.pinball.completed = 4
			Rules.end(active, true)
			active.end_for = 0.0
			app._process(.01)
			app.desktop_view.refresh()
			await frames()
			var coin := app.desktop_view.find_child("ArcadeCoinResult", true, false) as Label
			await create_timer(.95).timeout
			check(coin.position.y < 120 and coin.text == "+" + Model.Economy.format(already_paid + payout)
				and app.model.state.profile.coins == balance_before + payout
				and app.model.state.camp.activity_result.missions == 4,
				"pinball settlement foregrounds coins and retains the mission count")
			await shot("pinball_result")
		var toolbar: HBoxContainer = app.desktop_view.find_child("ArcadeToolbar", true, false)
		check(["Minimize", "Volume", "Exit"].all(func(id): return toolbar.has_node(id)),
			kind + " exposes minimize, volume and exit")
		var exit_button: Button = toolbar.get_node("Exit")
		if kind in ["play_ball", "play_marble", "play_pinball"]:
			check_resize_clearance(kind + " 结算")
		await click(app.companion_window, exit_button.get_global_rect().get_center())
		check(app.model.state.camp.activity.is_empty(), kind + " exits through visible control")
	app.model.camp_goals.animate("idle")
	check(app.model.camp_goals.start_activity_legacy("play_bubble"), "恢复旧版泡泡龙")
	app.resize_companion()
	await frames()
	var legacy: Dictionary = app.model.state.camp.activity
	Arcade.feedback(legacy, "+50 · 消除3  掉落1")
	await frames()
	var legacy_tip := app.desktop_view.find_child("BubbleFeedback", true, false) as Label
	var legacy_guide := app.desktop_view.find_child("BubbleGuide", true, false) as Label
	check(legacy_tip != null and legacy_tip.visible and legacy_tip.text == legacy.feedback
		and legacy_guide != null and legacy_guide.get_rect().end.y <= 55
		and legacy_tip.get_rect().end.y <= 55, "旧版泡泡龙的规则和反馈使用顶部提示位")
	app.model.camp_goals.stop_activity()
	check(app.model.camp_goals.start_activity_legacy("play_pinball"), "恢复旧版弹珠台")
	app.resize_companion()
	await frames()
	check_resize_clearance("旧版弹珠台")
	app.model.camp_goals.stop_activity()
	for kind in [Arcade.Slots.REELS, Arcade.Slots.FRUIT]:
		check(app.model.camp_goals.start_activity(kind), kind + " opens permanent coin cabinet")
		app.resize_companion()
		await frames()
		await check_arcade_resize(kind)
		check_header_edges(kind)
		var toolbar: HBoxContainer = app.desktop_view.find_child("ArcadeToolbar", true, false)
		var exit_button: Button = toolbar.get_node("Exit")
		await click(app.companion_window, exit_button.get_global_rect().get_center())
		check(app.model.state.camp.activity.is_empty(), kind + " header exit stays clickable")
	app.audio.stop_all()
	var report := {"assertions":assertions,"failures":failures,"scores":scores,"pinball_frame_ms":pinball_frame_ms}
	var f := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"))
	f.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func check_resize_clearance(context: String) -> void:
	var exit_button := app.desktop_view.find_child("Exit", true, false) as Button
	var exit_r := exit_button.get_global_rect() if exit_button != null else Rect2()
	var grip_r: Rect2 = app.arcade_resize_grip.get_global_rect()
	var clear := exit_button != null and (exit_r.end.y < 100.0 or exit_r.end.x + 8 <= grip_r.position.x)
	check(clear, context + " 退出键与缩放手柄留出间隔")

func check_breakout_power_bar(view: Control, active: Dictionary) -> void:
	var cabinet: Control = view.breakout_view
	var rail: Rect2 = cabinet.POWER_BAR
	var pause_button: Button = view.get_node("ArcadeToolbar/Pause")
	check(not rail.intersects(pause_button.get_global_rect()), "弹球道具栏与暂停键热区互不遮挡")
	var fixture := {}
	for kind in BreakoutCatalog.POWER_ORDER:
		var seconds: float = BreakoutCatalog.POWERS[kind][1]
		if seconds > 0:
			fixture[kind] = seconds
	var previous: Dictionary = active.breakout.powers
	active.breakout.powers = fixture
	var cell: Vector2 = cabinet.POWER_CELL
	var index := 0
	for kind in fixture:
		var center := rail.position + Vector2(index % 4 + .5, floori(float(index) / 4) + .5) * cell
		check(cabinet.describe_tooltip(center).begins_with(BreakoutCatalog.POWERS[kind][0]),
			"弹球道具提示与格位对应：" + kind)
		index += 1
	await shot("play_ball_powers")
	active.breakout.powers = previous
