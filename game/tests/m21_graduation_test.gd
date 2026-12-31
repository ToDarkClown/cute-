extends "res://tests/m20_graduation_test.gd"
## Final source only. Historic M20 299-clear fixture and actual defeat/settlement are inherited.
## Cold arm starts a different process in fresh dirs with only the preceding isolated QA bank.
func observe_game()->void:
	if OS.get_environment("GG_M21_GRAD_COLD")=="1":
		var gate:=Source20.inspect(host,app);detail["cold_source"]=gate
		if not require_(gate.ok and host.had_save and app.model.m19_honor_snapshot().graduation.earned,"cold process restores earned G300 from previous synthetic QA bank"):return
		var money:int=app.model.state.profile.coins
		await frames(20)
		verify(not is_instance_valid(view_node("M20GraduationPostcard")) and money==app.model.state.profile.coins and str(host._graduation_run).is_empty(),"no cold-start re-award or automatic photo")
		detail["cold_wallet"]=money
		var keep=app.modal_actions.get_node_or_null("ContinueCampaign") if app.modal_actions!=null else null
		if is_instance_valid(keep):await click_control(keep)
		var m=app.model;var b:Dictionary=m.state.battle
		if host.current!="G300":
			if not require_(host.travel("G300"),"return to already graduated G300"):return
			await host.campaign_ready;app=host.app;m=app.model;b=m.state.battle
		app.close_modal()
		m.graduation_committed.connect(func(_id):emits+=1)
		b.wave=m.level().waves.size()-1;b.phase="battle";m.finish_wave()
		if not require_(b.phase=="victory" and str(b.id) in m.state.profile.settled,"repeat final-wave settlement accepted as a new run"):return
		var receipt:Dictionary=b.m14_reward_receipt
		verify(emits==0 and m.state.profile.coins-money==int(receipt.applied),"replay earns precisely repeat receipt, no graduation entitlement or duplicate")
		app.show_result();await frames(15)
		verify(not is_instance_valid(view_node("M20GraduationPostcard")),"no automatic ceremony after completing final level again")
		detail["repeat_source"]=Source20.inspect(host,app);detail["repeat_receipt"]=receipt
		return
	await super.observe_game()
	if not failures.is_empty():return
	var m=app.model
	var coins:int=m.state.profile.coins
	m.state.settings.reduced_motion=false
	Nav20.open_honors(app,app.show_result,{"tab_id":"graduation"})
	await frames(3)
	if not await press_item("M20GraduationReplay"):return
	var replay=view_node("M20GraduationPostcard")
	if not require_(is_instance_valid(replay) and replay.animation!=null,"full-motion manual replay uses authored companion/ribbon reveal"):return
	if DisplayServer.get_name()!="headless":
		# A deliberately overlapping ordinary read-only notice (no fake reward,
		# no economy mutation) must remain visible, but outside the real art.
		app.notify("纪念匣测试 · 同帧提示")
		await frames(2)
		var notice:Control=app.toast_back
		var art:Rect2=replay.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,replay.size)
		var canvas_to_notice:Transform2D=notice.get_global_transform_with_canvas()*notice.get_transform().affine_inverse()
		notice.position=canvas_to_notice.affine_inverse()*art.get_center()-notice.size*.5
		await RenderingServer.frame_post_draw
		var displayed:Rect2=notice.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,notice.size)
		verify(notice.visible and not art.intersects(displayed) and app.model.state.profile.coins==coins,"synthetic same-frame replay notice moved outside real art; notice not deleted and no coins added")
		await source_capture("graduation-replay-notice-clear")
		var was:=root.mode
		root.mode=Window.MODE_MINIMIZED
		await frames(4)
		var kept:bool=is_instance_valid(replay) and m.state.profile.coins==coins
		root.mode=was
		await frames(4)
		verify(kept and is_instance_valid(view_node("M20GraduationPostcard")),"minimize and restore isolated native window without replaying settlement")
		await source_capture("graduation-restored-window")
	await escape_real()
	verify(view_node("M20GraduationPostcard")==null and m.state.profile.coins==coins and emits==1,"ESC skips live animation, preserves wallet and earned flag")
	verify(host.save_checkpoint(),"persist expected wallet for second isolated process")
	detail["final_wallet"]=coins
	detail["final_source"]=Source20.inspect(host,app)
