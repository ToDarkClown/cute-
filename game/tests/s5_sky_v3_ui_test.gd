extends "res://tests/s7_sky_report_test.gd"

# 只通过应用视口推动键鼠，不使用真实键盘、全局输入或玩家存档。
func key(code: Key, down := true, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	event.echo = echo
	win.push_input(event, true)

func tap(code: Key) -> void:
	key(code)
	key(code, false)

func point_event(p: Vector2, down: bool, which := MOUSE_BUTTON_LEFT, twice := false) -> void:
	var pos: Vector2 = view.get_global_transform_with_canvas() * p
	var event := InputEventMouseButton.new()
	event.position = pos
	event.global_position = pos
	event.button_index = which
	event.pressed = down
	event.double_click = twice
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and which == MOUSE_BUTTON_LEFT else 0
	win.push_input(event, true)

func render(label: String) -> void:
	view.queue_redraw()
	await frames(2)
	await snap(label)

func open_pick(b: Battle, second := false) -> bool:
	b.next_flight = 9 if second else 3
	b.cards.saw_target = true
	b.hostile.clear()
	b.lasers.clear()
	b.enemies.clear()
	b.pending.clear()
	b.pulse_age = -1
	view._process(.025)
	check(b.cards.offer.size() == 3 and b.phase == "waves", "pick follows actual flight counter")
	return b.cards.offer.size() == 3

func readable(tag: String, b: Battle) -> void:
	var caps := []
	for i in b.cards.offer.size():
		var spec: Array = b.cards.CATALOG[b.cards.offer[i]]
		var rect: Rect2 = view.card_rect(i)
		var px := 18 if app.model.state.settings.large_text else 16
		var width: float = app.ui_theme.default_font.get_string_size(spec[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		check(width < (rect.size.x - 89) * 1.8, tag + " effect fits two lines")
		caps.append([spec[0], spec[1], width, px])
	evidence[tag] = caps

func visuals(n: int, route: String) -> void:
	var proxy = app.model
	proxy.state.camp.sky_progress = {"cleared": 4, "best_score": 0}
	for seed_value in range(93410,93432):
		if route in Battle.Cards.candidates([], Battle.Cards.CATALOG, seed_value, n, false):
			proxy.state.camp.arcade_seed = seed_value
			break
	app.start_arcade_game("play_sky")
	await frames(6)
	win = app.companion_window
	if win.is_embedded(): win.position = Vector2i(16,16)
	view = app.desktop_view.find_child("RadishSky", true, false)
	if view == null:
		check(false, "second lobby entry")
		return
	view.set_process(false)
	view.choose(n)
	if not click(view.find_child("SkyLaunch", true, false)): return
	var b: Battle = proxy.camp_goals.sky_run
	if view.activity().paused: tap(KEY_P)
	check(b.config.number == n and b.cards != null, "selected route")
	check(b.clock == 0 and b.cards.briefing and b.cards.frozen(), "only preflight first draft")
	await render("briefing_%d" % n)
	var pos := Battle.HOME
	var tagged := false
	var projectile := false
	var seen := {}
	var guard := 0
	Driver.salt = float(n)
	while b.clock < 150 and b.phase not in ["crash","death","won","lost"] and guard < 9600:
		guard += 1
		if guard % 360 == 0: await frames(1)
		if guard % 6 == 1: pos = Driver.careful(b, pos)
		if b.phase == "boss": b.use_super()
		b.advance(1.0 / 60.0, Vector2.ZERO, pos)
		b.sounds.clear()
		if b.cards.offer.size() > 0:
			view._process(.017)
			readable("captions_%d_%d" % [n, b.cards.picks.size()], b)
			var id := route if b.cards.picks.is_empty() else route + "_pair"
			var i := b.cards.offer.find(id)
			if i < 0:
				check(false, "expected route")
				break
			var p: Vector2 = view.card_rect(i).get_center()
			point_event(p, true)
			point_event(p, false)
			if not b.cards.offer.is_empty():
				check(false, "pointer selection")
				break
			b.cards.preview(1)
		if not tagged and b.cards.event_state == "active" and b.cards.deadline > 0:
			tagged = true
			await render("event_" + str(n))
		if b.phase == "boss" and b.pending_skill >= 0 and not seen.has(b.pending_skill):
			seen[b.pending_skill] = true
			await render("stage_%d_skill_%d" % [n,b.pending_skill])
		if not projectile and ((n == 3 and b.hostile.live.any(func(bolt): return bolt.type == 2 and bolt.split > 0)) or \
				(n == 4 and b.hostile.live.any(func(bolt): return bolt.type == 3 and Vector2(bolt.lock).is_finite()))):
			projectile = true
			await render("projectile_%d" % n)
		if b.cards.picks.size() == 2 and not seen.has(route):
			if (route == "fan" and b.friendly.live.any(func(bolt): return bolt.get("source") == "fan" and bolt.age > .18)) or \
					(route == "rocket" and b.friendly.live.any(func(bolt): return bolt.get("source") == "rocket" and bolt.age > .22)) or \
					(route == "arc" and b.effects.live.any(func(fx): return fx.kind == "chain" and fx.tint == Color("c3f69a"))) or route == "guard":
				seen[route] = true
				await render("evolved_" + route)
	check(b.cards.picks == [route, route + "_pair"] and seen.has(route), "evolved route actually drawn")
	if n in [3, 4]: check(projectile, "boss-specific projectile %d" % n)
	check(b.phase in ["death", "crash"], "visible sample completion")
	evidence["stage_" + str(n)] = {"seen": str(seen), "hull": b.hull, "picks": b.cards.picks, "phase": b.phase, "event": b.cards.event_state, "event_rendered": tagged}
	var completed := int(proxy.state.profile.arcade_completed)
	if not click(view.get_node_or_null("ArcadeToolbar/Exit")): return
	await frames(6)
	check(proxy.state.profile.arcade_completed == completed + 1, "exit during terminal animation")

func interactions(b: Battle) -> void:
	var active: Dictionary = view.activity()
	check(view.lesson_id == "S01","first movement tip")
	key(KEY_RIGHT)
	view._process(.06)
	key(KEY_RIGHT,false)
	check(view.lesson_id != "S01" and app.guide_seen("S01"), "move proven")
	b.drop_from("power", b.player - Vector2(0, 120))
	view._process(.03)
	check(view.lesson_id == "S02","actual pickup visible")
	await render("pickup_tip")
	b.drops.back().p = b.player
	view._process(.03)
	check(app.guide_seen("S02") and b.power == 2, "pickup confirmed once")
	b.energy = 100
	view._process(.03)
	check(view.lesson_id == "S03", "ready tip")
	await render("pulse_tip")
	key(KEY_SPACE)
	key(KEY_2)
	check(b.pulse_serial == 1 and app.guide_seen("S03"), "first pulse from space")
	if not open_pick(b): return
	b.energy = 100
	var offer := b.cards.offer.duplicate()
	var before := b.economy_seconds
	var at := b.player
	check(view.lesson_id == "S04", "inline first choice")
	await render("pick1")
	readable("fixed_1",b)
	check(view.super_button.disabled and not active.paused and active.phase == "flight", "modal not activity pause")
	key(KEY_2)
	key(KEY_2, true, true)
	key(KEY_2, false)
	key(KEY_SPACE, true, true)
	key(KEY_SPACE, false)
	var first: Vector2 = view.card_rect(0).get_center()
	var second: Vector2 = view.card_rect(1).get_center()
	check(not view.card_rect(0).intersects(view.card_rect(1)) and not view.card_rect(2).intersects(view.super_button.get_rect()), "choice geometry")
	point_event(first, true, MOUSE_BUTTON_RIGHT)
	point_event(first, false, MOUSE_BUTTON_RIGHT)
	point_event(first, true)
	point_event(second, false)
	view.fire_super()
	check(b.energy == 100 and b.pulse_serial == 1 and b.cards.picks.is_empty(), "no echo, no press-drag, no pulse")
	if not click(view.get_node("ArcadeToolbar/Volume")): return
	await frames(2)
	check(view.get_node("ArcadeVolumeSettings").visible, "volume open")
	point_event(first, true)
	point_event(first, false)
	check(not view.get_node("ArcadeVolumeSettings").visible and b.cards.picks.is_empty(), "volume close consumes choice")
	tap(KEY_ESCAPE)
	check(active.paused, "escape pauses")
	tap(KEY_ENTER)
	view._process(.1)
	tap(KEY_P)
	check(not active.paused and b.cards.offer == offer, "same options after pause")
	win.focus_exited.emit()
	tap(KEY_3)
	check(active.paused and b.cards.offer == offer, "lost focus cannot pick")
	tap(KEY_P)
	app.save_failure = true
	tap(KEY_2)
	app.save_failure = false
	check(b.cards.picks.is_empty(), "save failure blocks input")
	point_event(second, true)
	point_event(second, false)
	point_event(second, true, MOUSE_BUTTON_LEFT, true)
	point_event(second, false, MOUSE_BUTTON_LEFT, true)
	check(app.guide_seen("S04") and b.cards.picks == ["beam"] and b.cards.resume_left > .5 and b.energy == 100, "same-card release and double-click")
	for i in 5: view._process(.1)
	check(before == b.economy_seconds and at == b.player, "resume buffer")
	await render("ready")
	win.focus_exited.emit()
	view._process(.1)
	check(b.cards.resume_left > 0 and active.paused, "focus during preview")
	tap(KEY_P)
	tap(KEY_ENTER)
	check(not b.cards.frozen(), "explicit fresh resume")
	view._process(.03)
	check(at == b.player and not view.pointer.is_finite(), "no stale pointer")
	for i in 30: view._process(.1)
	if not open_pick(b, true): return
	await render("pick2")
	readable("fixed_2",b)
	tap(KEY_DOWN)
	tap(KEY_UP)
	tap(KEY_ENTER)
	check(b.cards.picks == ["beam", "beam_pair"], "keyboard pair selection")
	for i in 7: view._process(.1)
	check(not b.cards.frozen(), "resume automatically after preview")
	b.cards.beam_left = 0
	view._process(.016)
	await render("paired_beam")
	b.hull = 1
	view._process(.05)
	await render("low_hull")
	b.change_phase("boss")
	b.boss_vulnerable = true
	b.boss_hp = b.boss_max
	b.boss_delay = .1
	b.boss_position = Vector2(200,180)
	view._process(.1)
	view._process(.1)
	check(view.lesson_id == "S05", "real boss tell wins")
	await render("fan_warning")
	for i in 9: view._process(.09)
	check(app.guide_seen("S05"), "warning resolved")
	finish_loss(b)
	await inspect_report("v3_loss")
	var current: Dictionary = app.model.state.profile
	var balance := int(current.coins)
	var previous := int(current.arcade_completed)
	check(not app.guide_enabled("sky"), "complete flight retires teaching")
	var stale := b
	if not click(view.find_child("SkyContinue", true, false)): return
	var fresh: Battle = app.model.camp_goals.sky_run
	check(fresh.cards != null and fresh.cards.picks.is_empty() and fresh.cards.shield == 0
		and fresh.power == 1 and fresh.hull == 3 and fresh.weapons.is_empty(), "retry clean and starting loadout")
	if not open_pick(fresh): return
	var stale_attempt := int(active.economy_attempt) - 1
	view.submit_choice(stale, 0, [active.id, stale_attempt, 1, "fan"])
	check(fresh.cards.picks.is_empty() and fresh.cards.offer == ["fan","beam","guard"], "reject stale viewport after retry")
	check(not fresh.choose_card(active.id, stale_attempt, 1, "guard"), "reject stale selection")
	tap(KEY_3)
	tap(KEY_1)
	check(fresh.cards.picks == ["guard"] and fresh.cards.shield == 1, "number key single")
	for i in 7: view._process(.1)
	await render("shield")
	fresh.spawn_enemy(1,.5,0,448)
	var contact: Dictionary = fresh.enemies.live.back()
	contact.armed = true
	contact.p = fresh.player
	contact.prev = contact.p
	fresh.step_contact(fresh.player, fresh.boss_position, false)
	check(fresh.cards.blocks == 1 and fresh.hull == 3, "small hull overlap consumes shield")
	await render("contact_blocked")
	fresh.enemies.clear()
	fresh.change_phase("boss")
	fresh.boss_vulnerable = true
	fresh.boss_hp = fresh.boss_max
	fresh.hit_boss(fresh.boss_hp, "test")
	view._process(.02)
	check(active.phase == "clear" and current.arcade_completed == previous + 1, "commit before animation")
	for i in 50: view._process(.09)
	await inspect_report("v3_clear")
	var carried: Dictionary = active.next_loadout.duplicate(true)
	check(current.coins == balance + active.coins and carried.keys().size() == 3, "paid exactly once")
	if not click(view.find_child("SkyContinue", true, false)): return
	fresh = app.model.camp_goals.sky_run
	check(fresh.loadout() == carried and fresh.cards.picks.is_empty() and active.stage == 2, "carry only original gear")
	check(fresh.clock == 0.0 and fresh.cards.briefing and fresh.cards.offer.size() == 3, "next sortie brief before flight")
	previous = current.arcade_completed
	var close_button: Button = view.get_node_or_null("ArcadeToolbar/Exit")
	point_event(view.card_rect(1).get_center(), true)
	if not click(close_button): return
	point_event(view.card_rect(1).get_center(), false)
	await frames()
	check(fresh.cards.picks.is_empty(), "switch before release cannot select")
	check(app.model.camp_goals.sky_run == null and current.arcade_completed == previous + 1, "exit from choice once")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	report = args[0]
	native = DisplayServer.get_name() != "headless"
	if "--test-user" not in args or not "/s5_s5_sky_v3_ui_test_" in OS.get_user_data_dir().replace("\\", "/").to_lower():
		quit(2)
		return
	if await enter():
		if view.activity().paused:
			tap(KEY_P)
		check(app.guide_enabled("sky"), "freshly created test profile enables first flight")
		var b: Battle = app.model.camp_goals.sky_run
		app.model.state.settings.large_text = "compact" in args
		if native and "compact" in args:
			app.adjust_arcade_scale(-.4)
			await frames()
			check(win.size == Vector2i(240,366), "minimum portrait")
		evidence.window = str(win.size)
		evidence.large = app.model.state.settings.large_text
		view._process(.03)
		await render("teaching")
		await interactions(b)
		if native and failures.is_empty():
			await visuals(2, "fan")
			await visuals(3, "arc")
			await visuals(4, "rocket")
			await visuals(5, "guard")
	app.audio.stop_all()
	check(app.flush_save() and not app.save_failure, "isolated save")
	app.queue_free()
	await frames(3)
	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures, "evidence": evidence}, "\t"))
	file.close()
	print("Sky V3 UI: ", checks, " failures: ", failures)
	quit(0 if failures.is_empty() else 1)
