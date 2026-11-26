extends "res://tests/s5_balance_skills_test.gd"

const BattleFX=preload("res://scripts/garden_guard/s5_battle_fx.gd")

func campaign_roster() -> void:
	var m=fresh()
	var special: Array=Balance.SUPPORT_ENEMIES+[Balance.SHELL_THROWER]
	var first: Dictionary={}
	for id in m.campaign.ids():
		var level: Dictionary=m.level(id)
		check(m.Campaign.validate(level).is_empty(),id+" validates with the revised roster")
		var number: int=Balance.campaign_number(id)
		var waves: int=m.campaign.base_level(id).waves.size()
		check(level.waves.size()==waves+int(Balance.tuning().split_peaks.has(id)),id+" intended number of waves")
		for wave in level.waves:
			var specials: Array=wave.spawns.filter(func(s):return s.enemy in special)
			var occupied: Dictionary={}
			for spawn in specials:
				check(not occupied.has(spawn.lane),id+" keeps special threats on separate lanes")
				occupied[spawn.lane]=true
				if not first.has(spawn.enemy):
					first[spawn.enemy]=number
					check(specials.size()==1 and wave.wave==Balance.tuning().teaching_wave[id]+1,id+" introduces one new effect in its teaching wave")
			if wave.profile=="recovery":check(specials.is_empty(),id+" recovery wave leaves time to adapt")
	check(first==Balance.tuning().first_appearance,"all five roles are introduced at their planned levels")

func tuning_snapshots() -> void:
	var m=fresh("G053",true)
	guard(m,"bigmouth")
	sandbox(m)
	var old=unit(m,"brass_beetle",100)
	check(old.max_hp==ceili(33*m.state.battle.hp_multiplier) and Balance.attack_slow_multiplier(m)==1.4,"existing snapshots resolve original monster attributes")
	validate(m,"legacy support save")
	var restored=Model.new()
	restored.state=restored.migrate(Model.normalize(JSON.parse_string(JSON.stringify(m.state))))
	check(restored.definition("brass_beetle",false).cast.duration==52
		and restored.stats("bigmouth").hp==72,"legacy guardian and status values survive a roundtrip")
	m=fresh("G100")
	var planned: Dictionary=m.state.battle.balance_level.duplicate(true)
	var seed: int=m.state.battle.seed
	check(m.start_mission(false,"G100","",false,true) and m.state.battle.balance_level==planned
		and m.state.battle.seed==seed,"tuned retry retains the actual queue and seed")
	check(m.state.battle.food==planned.initial_food and m.definition("shell_thrower",false).hp==44,"tuned retry retains budget and monster stats")
	validate(m,"tuned retry save")

func cast_effects() -> void:
	var m=fresh()
	var target=guard(m,"healer")
	guard(m,"longneck",m.map_data().pads.size()-1)
	sandbox(m)
	var b: Dictionary=m.state.battle
	var distance:=nearest(m,target)
	var medic=unit(m,"clover_medic",distance)
	var ally=unit(m,"slime",distance+12)
	var cross_lane=unit(m,"slime",distance+13,1)
	ally.hp-=9
	cross_lane.hp-=11
	b.tick=medic.cast_ready
	var heals=[]
	m.combat.support_casts(heals)
	check(medic.cast_targets==[ally.id] and medic.pose=="support_windup" and heals.is_empty(),"triage locks only a wounded nearby ally")
	validate(m,"medic save during windup")
	b.tick=medic.cast_at
	var before: int=ally.hp
	m.combat.support_casts(heals)
	check(ally.hp==before and medic.pose=="support_cast","medic delegates healing to settlement")
	m.combat.settle_heals(heals)
	check(ally.hp==before+4 and cross_lane.hp==cross_lane.max_hp-11,"medic restores exactly four HP on the same path")

	var hare=unit(m,"wind_hare",distance)
	b.tick=hare.cast_ready
	m.combat.support_casts([])
	b.tick=hare.cast_at
	var unbuffed: float=m.combat.speed(ally)
	m.combat.support_casts([])
	check(ally.move_up_until==b.tick+40 and is_equal_approx(m.combat.speed(ally),unbuffed*1.22),"hare changes actual enemy movement speed")
	check(not cross_lane.has("move_up_until") and "move_up" in BattleFX.statuses(ally,b.tick),"haste has a matching badge and stays on the caster's lane")
	b.tick=ally.move_up_until
	check(is_equal_approx(m.combat.speed(ally),unbuffed) and not "move_up" in BattleFX.statuses(ally,b.tick),"speed and badge expire on the same tick")

	var beetle=unit(m,"brass_beetle",distance)
	b.tick=beetle.cast_ready
	m.combat.support_casts([])
	b.tick=beetle.cast_at
	var interval: int=m.effective_interval(target)
	target.cooldown=20
	m.combat.support_casts([])
	check(target.cooldown==26 and m.effective_interval(target)==roundi(interval*1.3),"beetle slows the running and future attack clocks")
	check("attack_down" in BattleFX.statuses(target,b.tick),"beetle has a distinct attack-down badge")
	b.tick=target.attack_slow_until
	m.tick()
	check(not target.has("attack_slow_until") and m.effective_interval(target)==interval,"attack interval returns to normal when the effect expires")

	var moth=unit(m,"frost_moth",nearest(m,target))
	b.tick=moth.cast_ready
	m.combat.support_casts([])
	validate(m,"frost cast saves with its locked target")
	var resumed=Model.new()
	resumed.state=resumed.migrate(Model.normalize(JSON.parse_string(JSON.stringify(m.state))))
	for i in range(21):
		m.tick()
		resumed.tick()
		check(m.events==resumed.events,"frost cast resumes on the same tick "+str(i))
	check("frozen" in BattleFX.statuses(target,b.tick),"moth applied a freeze and the badge derives from saved state")
	var cooldown: int=target.cooldown
	var skill_clock: int=target.skill_in
	var triage_clock: int=target.triage_in
	while b.tick<target.freeze_until:
		m.tick()
		check(target.cooldown==cooldown and target.skill_in==skill_clock and target.triage_in==triage_clock,"freeze pauses attacks, healing and skill clocks")
	m.tick()
	check(target.cooldown==maxi(0,cooldown-1) and not "frozen" in BattleFX.statuses(target,b.tick),"guardian thaws and resumes the previous cooldown")
	check(target.freeze_ready>b.tick,"brief thaw immunity prevents chained freezes")
	validate(m,"active status clocks serialize and validate")

	var second_moth=unit(m,"frost_moth",distance)
	b.tick=target.freeze_ready
	m.combat.support_casts([])
	check(second_moth.cast_at>b.tick,"second moth begins a visible cast")
	m.combat.interrupt_support(second_moth)
	check(second_moth.cast_at==-1 and second_moth.cast_targets.is_empty()
		and second_moth.pose=="support_interrupt","interrupt removes the locked cast without applying it")
	ally.target=-1
	ally.freeze_until=b.tick+12
	var frozen_distance: float=ally.distance
	m.combat.move_enemies()
	check(ally.distance==frozen_distance and "frozen" in BattleFX.statuses(ally,b.tick),"a frozen enemy also stops moving")

func visuals_and_shop() -> void:
	var app: Node=load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var m: RefCounted=app.model
	var p: Dictionary=m.state.profile
	p.coins=500
	var shop: RefCounted=m.cosmetic_shop
	check(Balance.support().items.size()==8,"eight new products")
	for item in Balance.support().items:
		var actor: String=item.targets[0]
		check(shop.purchase(p,item.id).is_empty(),"buy "+item.id)
		var outfit={item.slot:item.id}
		check(shop.apply_outfit(p,actor,outfit).is_empty(),"equip "+item.id)
		check(app.cosmetic_visuals.item_texture(item.id)!=null,"real product artwork "+item.id)
		var sprite:=AnimatedSprite2D.new()
		root.add_child(sprite)
		if item.slot=="skin":
			app.cosmetic_visuals.apply(sprite,actor,"battle",outfit)
			var frames:=sprite.sprite_frames
			for clip in ["move","support_windup","support_cast","support_interrupt"]:
				check(frames.get_frame_count(clip)>=30 and is_equal_approx(frames.get_animation_speed(clip),60),"dense 60 FPS "+actor+" "+clip)
		else:
			for skin in ["default","shell_thrower_harvest"]:
				outfit.skin=skin
				app.cosmetic_visuals.apply(sprite,actor,"battle",outfit)
				var rig: Node2D=sprite.get_meta("cosmetic_rig")
				for clip in sprite.sprite_frames.get_animation_names():
					sprite.play(clip)
					for frame in sprite.sprite_frames.get_frame_count(clip):
						sprite.set_frame_and_progress(frame,0)
						sprite.flip_h=false
						rig.sync_pose()
						var at: Vector2=rig.head.position
						sprite.flip_h=true
						rig.sync_pose()
						check(rig.head.visible and rig.missing.is_empty() and is_equal_approx(rig.head.position.x,-at.x),
							item.id+" fitted "+skin+" "+clip+str(frame))
		sprite.queue_free()
	var view: Control=app.main_view
	app.paused=true
	app.show_resource_changes()
	var battle: Dictionary=m.state.battle
	battle.tick=22
	battle.food=30
	m.place("bigmouth",2)
	var defender: Dictionary=battle.guardians.back()
	defender.freeze_until=46
	defender.attack_slow_until=54
	m.place("healer",5)
	battle.guardians.back().buff_until=66
	var support_index:=0
	for id in Balance.SUPPORT_ENEMIES:
		m.combat.spawn({"enemy":id,"lane":support_index%2,"distance":180+support_index*90})
		var enemy: Dictionary=battle.enemies.back()
		enemy.move_up_until=36
		enemy.slow=.15 if support_index==1 else .0
		support_index+=1
	view.sync_actors()
	check(view.nodes[defender.id].statuses==["frozen","attack_down"] and view.nodes[defender.id].combat_speed==0,
		"live frozen guardian shows both statuses and has paused animation")
	check("冻结" in view.status_tooltip(view.nodes[defender.id].position+Vector2(0,view.nodes[defender.id].badge_height())),
		"hovering the badge opens its localized status")
	app.show_resource_changes()
	for badge in app.resource_badges.get_children():
		app.resource_badges.remove_child(badge)
		badge.queue_free()
	for event in [
		{"kind":"s5_seal","position":[332,228],"radius":64},
		{"kind":"s5_support_warning","from":204,"position":[438,190],"duration":20,"effect":"frozen"},
		{"kind":"s5_support_cast","from":204,"position":[438,190],"targets":[[512,235]],"effect":"frozen"},
		{"kind":"bell_pulse","position":[256,288],"effect":"attack_up","targets":[]},
	]:
		view.present(event)
	check(view.battle_fx.bursts.map(func(effect): return effect.style)==["seal","frozen","attack_up"],"live view shows each spell and clears the resolved warning")
	view.battle_fx.advance(.22)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir().path_join("s5_battle_support_fx.png"))
	app.queue_free()
	await process_frame

func run() -> void:
	campaign_roster()
	tuning_snapshots()
	cast_effects()
	await visuals_and_shop()
	var report={"complete":true,"assertions":assertions,"failures":failures}
	var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
