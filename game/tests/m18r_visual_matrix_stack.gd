extends "res://tests/m18r_visual_matrix.gd"
## Real renderer, deterministic snapshots. Each row is one skin, A1 A2 B1 B2.
const Actor = preload("res://scripts/garden_guard/actor_view.gd")
const Skins = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const Shop = preload("res://scripts/garden_guard/m18_fun_shop.gd")

func run() -> void:
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.preview = true
	root.add_child(app)
	for i in 16: await process_frame
	app.set_process(false)
	var rows := []
	for row in Shop.items():
		if row.get("asset_kind") == "actor_skin" and Skins.EVOLUTION_ROUTES.has(row.targets[0]):
			rows.append(row)
	check(rows.size() == 18, "guardian coverage")
	for start in range(0,rows.size(),6):
		await page(rows.slice(start,start+6),start)
	var file := FileAccess.open(output,FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":checks,"failures":faults,"rows":receipts}, "  "))
	file.close()
	Engine.remove_meta("garden_guard_player")
	quit(0 if faults.is_empty() else 1)

func page(rows:Array, start:int) -> void:
	var v := SubViewport.new()
	v.size = Vector2i(960,1320)
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var bg := ColorRect.new()
	bg.color = Color("#839c77")
	bg.size = Vector2(v.size)
	v.add_child(bg)
	var rigs := []
	for i in rows.size():
		var id := str(rows[i].id)
		var actor := str(rows[i].targets[0])
		receipts[start+i] = id
		for h in 4:
			var holder := Actor.new()
			holder.actor = actor
			v.add_child(holder)
			holder.position = Vector2(120+240*h,119+220*i)
			var body := AnimatedSprite2D.new()
			holder.add_child(body)
			holder.sprite = body
			holder.set_process(false)
			var outfit := {"skin":id,"wing_fx":"m18_wing_gold","companion_fx":"m18_comp_heli","backdrop_fx":"m18_back_disco","overhead_fx":"m18_over_vip","weather_fx":"m18_weather_storm"}
			if actor in ["bigmouth","claude"]: outfit.head = "sprout_clip"
			app.cosmetic_visuals.apply(body,actor,"battle",outfit)
			var route:String = Skins.EVOLUTION_ROUTES[actor][h>>1]
			body.sprite_frames = Skins.build_actor_frames(actor,id,"battle",null,route,1+h%2)
			check(body.sprite_frames.get_meta("m18_form") == route+"_"+str(1+h%2), id+" "+route)
			var rig = body.get_meta("cosmetic_rig")
			rig.presentation_paused = true
			rig.set_process(false)
			rig.m18_fx._phase_seed = 0
			rig.m18_fx.set_combat_context(1.,true,false,false)
			rigs.append([body,rig,actor,id,h])
	for stage in 3:
		for r in rigs:
			var body:AnimatedSprite2D = r[0]
			var rig = r[1]
			var holder = body.get_parent()
			holder.guard_faces_right = stage != 1
			holder.apply_guard_facing()
			check(body.flip_h == (stage == 1 and r[3] != "m18_skin_fog_word3d"),"readable orientation "+str(r[3]))
			body.animation = ["idle","attack","m16_strike" if r[2]=="bigmouth" else "skill"][stage]
			body.frame = [0,2,1][stage]
			body.pause()
			rig.sync_pose()
			if r[2] in ["bigmouth","claude"]:
				check(rig.head.visible and rig.head.texture != null,str(r[3])+" "+str(r[4])+" "+str(body.animation))
			for k in 12: rig.m18_fx.sync(.033,false,false,1.,Vector2.ZERO,Vector2(-1 if body.flip_h else 1,1))
		await process_frame
		await RenderingServer.frame_post_draw
		var img := v.get_texture().get_image()
		check(img.save_png(directory.path_join("stack-%d-%d.png"%[start,stage]))==OK,"save stack")
	# Resolve every authored tile through the live accessory rig, including
	# special aliases. Clip changes can expose missing head tracks.
	for r in rigs:
		var body:AnimatedSprite2D = r[0]
		var rig = r[1]
		for clip in ["idle","move","attack","hurt","skill","m16_strike"]:
			if clip == "m16_strike" and r[2] != "bigmouth": continue
			body.animation = clip
			for index in body.sprite_frames.get_frame_count(clip):
				body.frame = index
				rig.sync_pose()
				check(rig.m18_fx.has_any() and (r[2] not in ["bigmouth","claude"] or rig.head.visible),str(r[3])+" "+clip+" "+str(index))
	v.queue_free()
	await process_frame

