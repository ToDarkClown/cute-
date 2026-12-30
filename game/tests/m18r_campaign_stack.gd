extends "res://tests/m15_player_journey.gd"
## Exercise the formal campaign host and real placements with an isolated loadout.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[1]!="--test-user" or DisplayServer.get_name()=="headless":
		quit(2)
		return
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		if not OS.get_environment(key).replace("\\","/").get_base_dir().get_file().begins_with("s5_m18r_campaign_stack_"):
			quit(2)
			return
	report_path=args[0]
	var file:=FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges().sha256_text())
	file.close()
	call_deferred("run")

func observe_game() -> void:
	var m=app.model
	app.close_modal()
	m.state.settings.tutorial=false
	app.guide_flags.clear()
	m.economy_persist=func(): return true
	m.state.profile.coins=100000
	m.state.battle.food=150
	m.chosen_routes["bigmouth"]="bigmouth_bump"
	var outfit:={"skin":"m18_skin_corgi_stickdog","head":"sprout_clip","wing_fx":"m18_wing_gold","companion_fx":"m18_comp_heli","backdrop_fx":"m18_back_disco","overhead_fx":"m18_over_vip"}
	if not require_(m.buy_and_equip_set(outfit.values(),"bigmouth",outfit).is_empty(),"real shop equip"):return
	# Choose a legal pad close to the first wave, not an arbitrary free square.
	m.map_data()
	var lane:PackedVector2Array=m.logical_lanes[0]
	var best:=-1
	var score:=INF
	for i in m.m1_layout().pad_to_cell.size():
		if m.placement_error("bigmouth",i)!="": continue
		var origin:Vector2=m.pad_position(i)
		for j in range(1,lane.size()):
			var point:=Geometry2D.get_closest_point_to_segment(origin,lane[j-1],lane[j])
			var cost:=origin.distance_to(point)+.18*point.distance_to(lane[0])
			if cost<score:
				score=cost
				best=i
	if best>=0: m.place("bigmouth",best)
	if not require_(m.state.battle.guardians.size()==1,"campaign placement"):return
	var g:Dictionary=m.state.battle.guardians[0]
	for tier in 3:
		if tier>0 and not require_(m.train(m.quote(g.id)),"train "+str(tier)):return
		app.main_view.refresh()
		await frames(96 if tier==0 else 18)
		var view=app.main_view.nodes[g.id]
		verify(view.sprite.sprite_frames.get_meta("m18_form","?")==("bigmouth_bump_"+str(tier) if tier else ""),"actual body tier "+str(tier))
		verify(view.sprite.get_meta("cosmetic_rig").head.visible,"head "+str(tier))
		await capture_stack("tier"+str(tier))
	if not require_(m.start_wave(),"start wave"):return
	# The third contact may finish the tutorial wave before a draw.
	# Keep targets on the road without forging any hit or attack receipt.
	for i in 4:
		m.combat.spawn({"enemy":"slime","lane":0,"at_tick":m.state.battle.tick,"distance":float(i)*25.})
	app.paused=false
	app.close_modal()
	await frames(18)
	await capture_stack("wave")
	var unit=app.main_view.nodes[g.id]
	var motion=unit.get_node("M12F1Motion")
	var until:=Time.get_ticks_msec()+32000
	var seen := {}
	var captured := false
	while Time.get_ticks_msec()<until and is_instance_valid(unit):
		await RenderingServer.frame_post_draw
		if not is_instance_valid(unit): break
		if motion.stats.get("m16_charge_wave",0)>0:
			seen[str(unit.sprite.animation)+":"+str(unit.sprite.frame)+"/"+str(motion.animation)+"/"+str(motion.contact_frame)] = true
		if unit.sprite.animation==&"m16_strike" and unit.sprite.frame>=2 and motion.stats.get("m16_charge_wave",0)>0:
			verify(unit.sprite.get_meta("cosmetic_rig").head.visible,"head survives settled third strike")
			captured = root.get_texture().get_image().save_png(report_path.get_base_dir().path_join("third-strike.png")) == OK
			break
		if m.state.battle.phase!="battle":
			seen["ended"] = str(m.state.battle.phase)
			break
	verify(motion.stats.get("m16_charge_wave",0)>0,"actual settled charge "+str(motion.stats))
	verify(captured,"observed contact frame "+str(seen))
func capture_stack(label:String)->void:
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	verify(img.save_png(report_path.get_base_dir().path_join(label+".png"))==OK,"shot "+label)

