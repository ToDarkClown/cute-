extends "res://tests/m18r_campaign_stack.gd"
## Formal host, controlled poses and a separately measured dense wave.
const Skins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const Actor18 = preload("res://scripts/garden_guard/actor_view.gd")
const Anim18 = preload("res://scripts/garden_guard/s5_guard_animation.gd")

func observe_game() -> void:
	app.close_modal()
	app.set_process(false)
	await poses()
	await density()

func poses() -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i(1200, 680)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var bg := ColorRect.new()
	bg.size = stage.size
	bg.color = Color("a4c7a5")
	stage.add_child(bg)
	var n := 0
	for id in DirAccess.get_directories_at(Skins18.BASE + "skins"):
		var target: Array = Skins18.FunShop18.item_spec(id).get("targets", [])
		if target.size() != 1 or not Skins18.EVOLUTION_ROUTES.has(target[0]) or target[0] == "bigmouth":
			continue
		var who: String = target[0]
		var view := Actor18.new()
		stage.add_child(view)
		view.setup(app.art, who, 1.0, true)
		view.enable_guard_animation()
		view.set_process(false)
		var machine = view.guard_animation
		var base := view.sprite.sprite_frames
		for form in ["", "0", "1", "2", "3"]:
			var route: String = "" if form == "" else Skins18.EVOLUTION_ROUTES[who][int(form) >> 1]
			var tier := 0 if form == "" else 1 + int(form) % 2
			view.sprite.sprite_frames = Skins18.build_actor_frames(who,id,"battle",null,route,tier)
			verify(view.sprite.sprite_frames.get_meta("m18_form") == (route+"_"+str(tier) if tier else ""), id+" "+form)
			machine.enter(&"idle", &"idle", 1.)
			for k in 2:
				machine.hurt_left = Anim18.HURT_SECONDS * (1.0 if k == 0 else .2)
				view.render_guard()
				verify(view.sprite.animation == &"hurt" and view.sprite.frame == k, id+" hurt "+form+str(k))
			machine.enter(&"attack_release",&"attack",.2)
			view.render_guard()
			verify(view.sprite.animation == &"attack" and view.sprite.frame == 2, id+" release "+form)
			machine.hurt_left = 0.
			if who == "fog":
				machine.enter(&"skill",&"aura",1.)
				for k in 2:
					machine.age = k * .85
					view.render_guard()
					verify(view.sprite.animation == &"aura" and view.sprite.frame == k,id+" aura "+form+str(k))
			if id == "m18_skin_bell_muyu":
				machine.enter(&"skill",&"skill",1.)
				machine.age = .34
				view.render_guard()
				verify(view.merit_label.visible and view.merit_label.text == ("功德+2" if form=="1" else "功德+1"), "merit "+form)
				machine.enter(&"idle",&"idle",1.)
				view.render_guard()
				verify(not view.merit_label.visible,"clear "+form)
			n += 1
		view.sprite.sprite_frames = base
		if who == "fog":
			machine.enter(&"skill",&"aura",1.)
			view.render_guard()
			verify(view.sprite.animation == &"idle","legacy fog")
		view.free()
	verify(n == 80, "16 ordinary guardian skins x 5 forms "+str(n))
	for j in 18:
		var who := "bell" if j < 12 else ("healer" if j < 14 else ("fog" if j < 16 else "longneck"))
		var id: String = "m18_skin_" + (["bell_muyu","healer_neon","fog_word3d","longneck_laser"][0 if j < 12 else 1 + ((j-12)>>1)])
		var view := Actor18.new()
		stage.add_child(view)
		view.position = Vector2(100 + 200*(j%6), 191+221*(j/6))
		view.setup(app.art, who, 1.55, true)
		view.enable_guard_animation()
		view.set_process(false)
		var gear := {"skin":id}
		if j >= 14: gear.head="sprout_clip"
		app.cosmetic_visuals.apply(view.sprite,who,"battle",gear)
		if j >= 2: view.sync_m18_form(Skins18.EVOLUTION_ROUTES[who][1 if j in [6,7,8,9,15,17] else 0],1 if j in [2,3,6,7] else 2)
		view.guard_faces_right = j%2==0
		var machine = view.guard_animation
		if j in [4,5,8,9,12,13]:
			machine.enter(&"skill",&"skill",1.)
			machine.age = .34
		elif who=="fog":
			machine.enter(&"skill",&"aura",1.)
			machine.age = .8
		else: machine.enter(&"attack_release",&"attack",1.)
		view.render_guard()
		if j < 12: verify(view.sprite.flip_h == (j%2==1) and view.merit_label.visible,"facing "+str(j))
		if j >= 14: verify(view.sprite.get_meta("cosmetic_rig").head.visible,"hat "+str(j))
	await frames(4)
	await RenderingServer.frame_post_draw
	verify(stage.get_texture().get_image().save_png(report_path.get_base_dir().path_join("poses.png"))==OK,"pose proof")
	stage.free()

const Slots:=["skin","companion_fx","wing_fx","overhead_fx","backdrop_fx","weather_fx"]
const Guards:=["bigmouth","claude","healer","fog","mushroom","bell","longneck","deepseek"]
const Enemies:=["slime","armadillo","shell_slime","roller","herb_snail"]
const Props:=[
	["corgi_stickdog","guard","gold","champion","stool","stars"],
	["cat_liquid","copy","bags","typing","carpet","hearts"],
	["healer_neon","brain","tube","certified","chair","storm"],
	["fog_neon","scallion","tube","certified","cloud","matrix"],
	["mushroom_neon","egg","roast","champion","sushi","stars"],
	["bell_muyu","toilet","gold","power","disco","money"],
	["longneck_laser","sausage","tube","power","carpet","hearts"],
	["chicken_stick","camera","gold","champion","carpet","storm"]]
const Prefix:=["m18_skin_","m18_comp_","m18_wing_","m18_over_","m18_back_","m18_weather_"]

func density() -> void:
	root.size = Vector2i(2680,1508)
	await frames(3)
	app.model.state.profile.cleared.assign(app.model.campaign.predecessors("G050"))
	if not require_(app.model.available_level("G050"), "stress prerequisites"):return
	await host._mount("G050",host.store.snapshot(app.model,"G001"),false)
	app = host.app
	var live: Dictionary = preload("res://tests/m20_formal_source.gd").inspect(host,app)
	guide_samples["wave_source"] = live
	if not require_(live.ok and host.current == "G050","G050 source"):return
	app.close_modal()
	app.set_process(false)
	var m = app.model
	m.state.settings.tutorial = false
	app.guide_flags.clear()
	m.economy_persist = func(): return true
	m.state.profile.coins = 9999999
	# Controlled stress roster. This mission normally limits recruitment.
	m.state.profile.unlocked.assign(Guards)
	m.state.battle.campaign_recruits = Guards.duplicate()
	for i in 50:
		var gid := "G%03d" % (i+1)
		if gid not in m.state.profile.cleared: m.state.profile.cleared.append(gid)
	m.map_data()
	if not require_(m.active(),"G050 configured"): return
	var outfits := {}
	for i in Guards.size():
		var desc := {}
		for j in Slots.size(): desc[Slots[j]] = Prefix[j] + Props[i][j]
		outfits[Guards[i]] = desc
	for i in Enemies.size():
		var desc: Dictionary = outfits[Guards[i]].duplicate()
		desc.erase("skin")
		outfits[Enemies[i]] = desc
	for who in outfits:
		for sku in outfits[who].values():
			if sku not in m.state.profile.cosmetics.owned: m.buy_cosmetic(sku)
		if not require_(m.cosmetic_shop.apply_outfit(m.state.profile,who,outfits[who]).is_empty(),"outfit "+who): return
	m.state.battle.food = 5000
	for i in Guards.size():
		var who: String = Guards[i]
		m.chosen_routes[who] = Skins18.EVOLUTION_ROUTES[who][0]
		var pad := -1
		for slot in m.m1_layout().pad_to_cell.size():
			if m.placement_error(who,slot).is_empty():
				pad = slot
				break
		if not require_(pad >= 0 and m.place(who,pad),"pad "+who+" "+m.placement_error(who,i)): return
		for t in 2:
			if not require_(m.train(m.quote(m.state.battle.guardians[i].id)),who+" train "+str(t)): return
	if not require_(m.start_wave(),"start wave"):return
	app.close_modal()
	app.paused = false
	app.clear_notice()
	for i in 20: m.combat.spawn({"enemy":Enemies[i%Enemies.size()],"lane":0,"distance":m.path_length(0)*(.08+.72*i/20.0)})
	app.main_view.refresh()
	app.main_view.sync_actors()
	await frames(16)
	for g in m.state.battle.guardians:
		var unit = app.main_view.nodes[g.id]
		verify(unit.sprite.sprite_frames.get_meta("m18_form","") == m.chosen_routes[g.actor]+"_2", "deployed "+g.actor)
	var enemy = app.main_view.nodes[m.state.battle.enemies[0].id]
	var rig = enemy.sprite.get_meta("cosmetic_rig")
	var fx = rig.m18_fx
	verify(fx.enemy_wearer and fx.dense_wave and fx.has_any(),"dense enemy gear")
	fx.sync(.001,false,false,1.,Vector2.ZERO,Vector2.ONE)
	fx.sync(.002,false,false,1.,Vector2.ZERO,Vector2.ONE)
	verify(fx._dense_accum > 0., "15Hz held redraw")
	fx.sync(.001,false,false,1.,Vector2.ZERO,Vector2.LEFT+Vector2.DOWN)
	verify(fx._dense_accum == 0. and fx.flip_x == -1., "flip bypasses 15Hz")
	await capture_stack("full")
	var timing := {"size":str(root.size),"level":m.state.battle.level,"initial":m.state.battle.enemies.size()}
	for compact in [false,true]:
		m.state.settings.battle_cosmetic_fx_compact = compact
		app.main_view.refresh()
		await frames(10)
		var samples := []
		var start_tick: int = m.state.battle.tick
		for i in 120:
			var start := Time.get_ticks_usec()
			app._process(1./60.)
			await process_frame
			samples.append((Time.get_ticks_usec()-start)/1000.)
		samples.sort()
		timing[str(compact)] = {"p50":samples[59],"p95":samples[113],"ticks":m.state.battle.tick-start_tick,"remaining":m.state.battle.enemies.size()}
		verify(m.state.battle.tick > start_tick,"advancing "+str(compact))
		await capture_stack("compact" if compact else "normal")
	guide_samples["density"] = timing
