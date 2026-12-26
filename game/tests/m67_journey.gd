extends "res://tests/m67_play.gd"
## Dedicated native-window acceptance. Production controls, model and actual
## settlement/transition; only elapsed combat ticks are accelerated.
const Teaching=preload("res://scripts/garden_guard/s5_onboarding.gd")
func require_(ok:bool,why:String)->bool:
	verify(ok,why)
	if not ok:write_report(false);quit(1)
	return ok
func recruit(view,model,actor:String)->void:
	var pick:Dictionary=Teaching.recommend(model,actor,Teaching.lanes(model))
	if int(pick.pad)<0:return
	var card:Button
	for candidate in view.guard_buttons:
		if candidate.actor_id==actor:card=candidate
	if card==null:return
	await click_control(card)
	await click_point(view.board.get_global_transform_with_canvas()*model.pad_position(pick.pad))
func wait_for_ready(start:int)->void:
	var v=app.main_view
	var m=app.model
	var until:=Time.get_ticks_msec()+12000
	while Time.get_ticks_msec()<until:
		var b:Dictionary=m.state.battle
		if b.phase=="victory" and app.modal_open and app.modal.find_child("ResultContinue",true,false)!=null:return
		if b.wave>start and b.phase=="prep" and not app.wave_outro_active() and not app.modal_open:return
		if app.field_guide.owns_encounter_pause():
			await click_control(app.field_guide.encounter_ok)
		elif b.phase=="battle" and not app.paused and not app.modal_open:
			for j in 14:
				if not app.combat_step() or b.phase!="battle" or app.paused:break
		elif b.phase=="reward" and app.modal_open:
			var row:=app.modal.find_child("RewardCardRow",true,false) as Control
			if row:
				for button in row.find_children("*","Button",true,false):
					if button.is_visible_in_tree() and not button.disabled:
						await click_control(button);break
		await frames(2)
func run()->void:
	var c:=MInput.read(self,"m67_journey")
	if c.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	var m=MInput.model(c)
	if m==null or m.m67_quick:quit(2);return
	checkpoint_file=report_path.get_base_dir()+"/progress.json"
	opening={"id":c.id,"wallet":m.state.profile.coins,"counter":m.state.mission_counter,"cleared":m.state.profile.cleared.duplicate(),"candidate_id":c.candidate_id,"effective_id":MInput.effective.effective_id}
	app=preload("res://tests/m67_app.gd").new()
	app.model=m;app.campaign_host=self;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	app.m67_plan=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_plan.json")).maps
	root.add_child(app);TrialUI.install(app);app.focused=true;Engine.max_fps=60
	root.size=Vector2i(1280,720);await frames(14)
	var watcher:=MainlineWatcher.new();watcher.host=self;root.add_child(watcher)
	var v=app.main_view
	var b:Dictionary=m.state.battle
	var which:=option_("--journey=","")
	if which=="first":
		if not require_(c.id=="G001" and m.state.profile.cleared.is_empty(),"new G001 no synthetic clears"):return
		for wave in [0,1]:
			if not require_(b.phase=="prep" and b.wave==wave,"genuine wave preparation"):return
			if b.plots[0]>=0:await click_control(v.plot_buttons[0])
			for i in 3:
				if m.placement_error("bigmouth",0).contains("粮") or b.food<2:break
				await recruit(v,m,"bigmouth")
			if not require_(m.can_start(),"legal normal-grain placement and wave"):return
			await click_control(v.start)
			await wait_for_ready(wave)
		if not require_(b.phase=="victory" and c.id in m.state.profile.cleared and b.id in m.state.profile.settled,"native victory + actual wallet settlement"):return
		var amount:int=m.state.profile.coins
		verify(not m.settle() and m.state.profile.coins==amount,"duplicate claim refused")
		opening.settled_coins=amount
		var next:=app.modal.find_child("ResultContinue",true,false) as Button
		if not require_(next!=null and next.is_visible_in_tree() and not next.disabled,"visible next level"):return
		await shot("01_real_result")
		await click_control(next)
		var go:=app.modal.find_child("CampaignLevel_G002",true,false) as Button
		if not require_(go!=null and go.is_visible_in_tree() and not go.disabled,"G002 real confirmation after result"):return
		await shot("02_next_stage_confirmation")
		await click_control(go)
		if not require_(opening.get("next_sample","")=="G002","real button dispatched next G"):return
		return
	if not require_(which in ["arrived","resumed"] and c.id=="G002" and "G001" in m.state.profile.cleared and not m.state.profile.cleared.has("G002") and m.state.profile.coins==int(MInput.effective.m67.progress.profile.coins),"signed prior winner restored without a repeated payout"):return
	app.show_levels();await frames(3)
	var current:=app.modal.find_child("CampaignLevel_G002",true,false) as Button
	var locked:=app.modal.find_child("CampaignLevel_G003",true,false) as Button
	if not require_(current!=null and not current.disabled and locked!=null and locked.disabled,"real levels pane keeps next locked"):return
	await shot("03_after_continue_"+which)
	app.close_modal();save_checkpoint()
	var event:=InputEventKey.new();event.keycode=KEY_F9;event.physical_keycode=KEY_F9;event.pressed=true
	root.push_input(event,true)
