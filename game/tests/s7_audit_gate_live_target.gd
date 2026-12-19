extends "res://tests/s7_sluice_g124_native.gd"
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()=="headless":quit(2);return
	path=args[0].get_base_dir();app=AppScene.instantiate();root.add_child(app)
	var end:=Time.get_ticks_msec()+20000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<end:await process_frame
	if app.main_view==null:ck(false,"formal boot");finish();return
	app.close_modal();var m=app.model
	for j in range(1,153):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	if not await enter("G152"):ck(false,"native official G152 selector");finish();return
	# Narrow isolated test fixture: skip completed waves, not a full clear claim.
	var b:Dictionary=m.state.battle;b.wave=3;b.grown_waves=range(3);m._remember_wave_start()
	if not m.place("bigmouth",9):ck(false,"deploy a real guardian on previously missed pad 9: "+m.last_error);finish();return
	var guard:Dictionary=b.guardians[0];var v=app.main_view
	v.refresh();v.update_entry_light(0.0)
	v.throw_preview.button_pressed=true;v.entry_cues.queue_redraw()
	await frames(3);await RenderingServer.frame_post_draw
	ck(v.sluice_threat.get("now_pads",[]).has(9),"actual draw handler marks pad 9 before battle")
	var legend:Rect2=v.throw_preview.get_rect()
	var entrances:Array[Rect2]=[]
	for entrance in 2:
		var start:Array=b.route.lanes[entrance][0]
		var base:=Vector2(start[0]-19,start[1]-33)
		if start[1]<=90:base.x+=40.0
		var bounds:=Rect2(base-Vector2(6,17),Vector2(47,24))
		entrances.append(bounds)
		ck(not legend.grow(4.0).intersects(bounds),"forecast legend and inlet %d do not collide"%entrance)
	var actual_gate:Rect2=v.sluice_status.get_parent().get_rect()
	actual_gate.position-=v.board.position
	var actual_phase:Rect2=v.find_child("SceneStatusTag",true,false).get_rect()
	actual_phase.position-=v.board.position
	ck(not legend.grow(4.0).intersects(actual_gate) and not legend.grow(4.0).intersects(actual_phase),"forecast legend clear of gate and phase HUD")
	ck(Rect2(Vector2.ZERO,v.board.size).encloses(legend),"legend inside nominal board at any display scale")
	evidence["layout logical"]={"legend":legend,"inlet_labels":entrances,"gate_badge":actual_gate,"phase_badge":actual_phase}
	ck(root.get_texture().get_image().save_png(path.path_join("G152-W4-official-preview.png"))==OK,"native prep screenshot")
	ck(m.start_wave(),"ordinary wave start")
	var hit:=false;var locked:=false;var id_hit:=-1
	for i in 1100:
		if b.phase!="battle":break
		m.tick()
		for e in b.enemies:
			if e.actor=="shell_thrower" and e.throw_target==guard.id and e.throw_at>=0:
				if not locked:
					evidence["G152 W4 actual shell lock"]={"tick":b.tick,"origin":m.enemy_position(e),"pad":guard.pad,"range":m.enemy_position(e).distance_to(m.pad_position(guard.pad)),"lane":e.lane,"committed":e.sluice_committed}
				locked=true;id_hit=e.id
		for ev in m.events:
			if ev.get("kind","")=="enemy_skill_cue" and ev.get("phase","")=="hit" and ev.get("source_id",-1)==id_hit and guard.id in ev.get("target_ids",[]):hit=true
		if hit:break
	ck(locked,"normal queued shell locked actual guard on newly warned pad")
	evidence["observed shell impact cue"]=hit
	finish()
