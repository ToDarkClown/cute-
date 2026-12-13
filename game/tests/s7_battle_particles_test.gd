extends SceneTree

const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Growth := preload("res://scripts/garden_guard/s7_growth_profiles.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var headless := DisplayServer.get_name() == "headless"
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	Engine.max_fps = 60
	var app = AppScene.instantiate()
	root.add_child(app)
	for j in 12:
		await process_frame
	app.preview = true
	Growth.install(app.model, "C", 299)
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	app.paused = true
	app.close_modal()
	app.new_mission(false, "G008")
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	var model = app.model
	var b: Dictionary = model.state.battle
	b.food = 100
	for actor in ["bigmouth", "longneck", "bell", "mushroom"]:
		if not model.place(actor, b.guardians.size()):
			quit(3)
			return
	if not model.start_wave():
		quit(4)
		return
	app.paused = true
	app.focused = true
	b.spawn_cursor = model.wave_queue().size()
	var view = app.main_view
	var fx = view.battle_fx
	var guards: Array = b.guardians
	var failures := []
	for distance in [108, 204, 310, 420]:
		model.combat.spawn({"enemy":"slime", "lane":1, "distance":float(distance)})
	var tank: Dictionary = guards[0]
	var frozen: Dictionary = guards[1]
	model.combat.grant_shield(tank, 8, "seal")
	frozen.freeze_until = b.tick + 40
	guards[2].buff_until = b.tick + 30
	guards[3].attack_slow_until = b.tick + 30
	view.sync_actors()
	view.refresh()
	app.dismiss_resource_floats()
	model.events.clear()
	for i in 4:
		await process_frame
	var poses := []
	for i in 4:
		var actor = view.nodes[guards[i].id]
		poses.append(actor.position)
		if not ["shield","frozen","attack_up","attack_down"][i] in actor.statuses:
			failures.append("status %d" % i)
	var hp: int = tank.hp
	var shield: int = tank.shield
	for phase in ["status", "transfer", "impact", "release", "reduced"]:
		fx.bursts.clear()
		fx.shots.clear()
		if phase in ["transfer","reduced"]:
			model.state.settings.reduced_motion = phase == "reduced"
			fx.reduced_motion = model.state.settings.reduced_motion
			for i in 4:
				var source: Vector2 = poses[i] + Vector2(-80, -50)
				var dest: Vector2 = poses[i]
				var style: String = ["shield","frozen","attack_up","attack_down"][i]
				fx.cast(style, source, 39, [[dest.x, dest.y]])
		if phase == "impact":
			var e = b.enemies[0]
			model.combat.apply_attack(model.combat.action(e.id,tank.id,3,e.actor,"enemy"),{})
			if tank.hp != hp or tank.shield >= shield: failures.append("absorption")
			app.present_events()
			if view.nodes[tank.id].guard_animation.hurt_left > 0: failures.append("false injury")
			if not fx.bursts.any(func(item): return item.style == "shield_hit"): failures.append("missing ripple")
			for i in 4:
				view.present({"kind":"hit","from":guards[i].id,"to":b.enemies[i].id,"amount":1,"tick":b.tick})
			if not fx.bursts.any(func(item): return item.style == "leaf_hit"): failures.append("missing leaf impact")
		if phase == "release":
			frozen.freeze_until = b.tick
			view.sync_actors()
			if not fx.bursts.any(func(item): return item.style == "thaw"): failures.append("missing ice chips")
			if "frozen" in view.nodes[frozen.id].statuses: failures.append("thaw")
			for i in 4:
				fx.cast(["dust","splash","seal_hit","mend"][i],view.nodes[b.enemies[i].id].position - Vector2(0,18),21,[],.42)
		fx.advance(.12)
		app.dismiss_resource_floats()
		if not headless:
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(args[0].get_base_dir().path_join(phase + ".png")) != OK:
				failures.append("capture " + phase)
	fx.advance(2)
	if not fx.bursts.is_empty() or not fx.shots.is_empty(): failures.append("expiry")
	if tank.hp != hp: failures.append("presentation changed HP")
	var remaining: int = tank.shield
	var enemy: Dictionary = b.enemies[0]
	model.combat.apply_attack(model.combat.action(enemy.id,tank.id,12,enemy.actor,"enemy"),{})
	app.present_events()
	if tank.shield != 0 or tank.hp >= hp or view.nodes[tank.id].guard_animation.hurt_left <= 0:
		failures.append("partial absorption must still show injury")
	fx.bursts.clear()
	model.combat.grant_shield(tank, 3, "seal")
	view.sync_actors()
	for pool in tank.shield_pools.values(): pool.until = b.tick
	model.combat.expire_shield(tank)
	view.sync_actors()
	if fx.bursts.any(func(item): return item.style == "shield_hit"): failures.append("expiry caused a ripple")
	for i in 60:
		fx.cast("shield_hit",Vector2.ZERO,37)
	if fx.bursts.size() > 4: failures.append("ripple budget")
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"failures":failures, "shield_before":shield, "shield_after":remaining, "hp":hp, "hp_after_break":tank.hp}))
	report.close()
	app.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
