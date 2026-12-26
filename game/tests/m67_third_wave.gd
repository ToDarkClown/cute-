extends "res://tests/m67_journey.gd"
## Dedicated real G003 input acceptance after the proven G001→002 career.
## Uses the native encounter/skill pauses, reward buttons and paid facility.
func run()->void:
	var c:=MInput.read(self,"m67_third_wave")
	if c.get("id","")!="G003" or DisplayServer.get_name()=="headless":quit(2);return
	var m=MInput.model(c)
	if m==null or m.m67_quick:quit(2);return
	checkpoint_file=report_path.get_base_dir()+"/progress.json"
	opening={"id":c.id,"candidate_id":c.candidate_id,"effective_id":MInput.effective.effective_id,"previous_clears":m.state.profile.cleared.duplicate()}
	app=preload("res://tests/m67_app.gd").new();app.model=m;app.campaign_host=self;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	app.m67_plan=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_plan.json")).maps
	root.add_child(app);TrialUI.install(app);app.focused=true;Engine.max_fps=60
	root.size=Vector2i(1280,720);await frames(14)
	await preload("res://tests/m67_guide_probe.gd").run(self)
	var b:Dictionary=m.state.battle
	var deadline:=Time.get_ticks_msec()+18000
	var chosen:=""
	while Time.get_ticks_msec()<deadline:
		if b.phase=="prep" and b.wave==1 and chosen!="" and not app.modal_open:break
		if app.field_guide.owns_encounter_pause():
			await click_control(app.field_guide.encounter_ok)
		elif b.phase=="battle" and not app.paused and not app.modal_open:
			for j in 12:
				if not app.combat_step() or b.phase!="battle" or app.paused:break
		elif b.phase=="reward" and app.modal_open and chosen=="":
			var cards:Array=app.modal.find_children("EvolutionCard_*","Button",true,false)
			for item:Button in cards:
				if not item.is_visible_in_tree() or item.disabled:continue
				chosen=str(item.name).trim_prefix("EvolutionCard_")
				await shot("06_real_evolution_offer")
				await click_control(item);break
		await frames(2)
	var valid:bool=not chosen.is_empty() and b.phase=="prep" and b.wave==1 and m.selected_cards.size()>0
	if not require_(valid,"first wave actual evolution offer chosen / next prep, got "+str([chosen,b.phase,b.wave,m.selected_cards])):return
	opening.selected_route=chosen;opening.wave_two_food_before=b.food
	for i in b.plots.size():
		if b.plots[i]>=0:await click_control(app.main_view.plot_buttons[i]);app.clear_notice()
	var menu:=app.main_view.find_child("BattleFacilities",true,false) as Button
	if not require_(menu!=null and menu.is_visible_in_tree() and not menu.disabled,"wave two real facility menu"):return
	await click_control(menu)
	var activated:=false
	for node in app.modal.find_children("PlaceFacility_*_pod_trap","Button",true,false):
		var btn:Button=node
		if not btn.is_visible_in_tree() or btn.disabled:continue
		var lane:=int(str(btn.name).split("_")[1])
		var quote:int=m.facility_quote(lane,"pod_trap");var before:int=b.food
		await shot("07_real_facility")
		await click_control(btn)
		activated=app.guide_seen("facility") and b.facilities.any(func(f):return f.facility_id=="pod_trap" and int(f.slot_id)==lane) and b.food==before-quote
		opening.facility={"lane":lane,"cost":quote,"food_before":before,"food_after":b.food}
		break
	verify(activated,"real facility charge, placement and guide completion")
	await shot("08_second_wave_ready")
	write_report(true);quit(0 if failures.is_empty() else 1)
