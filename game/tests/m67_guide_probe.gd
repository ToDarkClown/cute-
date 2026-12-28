extends RefCounted
## Uses actual clickable controls on G geometric layouts. Only QA starts these windows.
const Rules=preload("res://scripts/garden_guard/s5_onboarding.gd")
static func lesson(t, id:String, capture:bool=true)->void:
	var g=t.app.field_guide
	await t.frames(8)
	g.update_guide(.1)
	t.verify(g.current==id and g.visible,"guide "+id+" got "+str(g.current))
	t.opening.tutorial_steps.append({"want":id,"got":g.current,"text":g.raw_copy,"anchor":str(g.anchor)})
	if capture:await t.shot("guide_"+id.replace(".","_"))

static func click_named(t,root:Node,key:String)->bool:
	var n:=root.find_child(key,true,false) as Control
	t.verify(is_instance_valid(n) and n.is_visible_in_tree(),"clickable "+key)
	if not is_instance_valid(n) or not n.is_visible_in_tree():return false
	await t.click_control(n)
	return true

static func key(t,k:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k;e.physical_keycode=k;e.pressed=down
		t.root.push_input(e,true)
		await t.process_frame
	await t.frames(3)

static func run(t)->void:
	var app=t.app
	var m=app.model
	var b:Dictionary=m.state.battle
	var v:Control=app.main_view
	var g=app.field_guide
	var gid:String=b.level
	t.opening.tutorial_steps=[]
	t.verify(gid in ["G001","G002","G003"] and m.state.settings.tutorial,"actual early G tutorial")
	if gid not in ["G001","G002","G003"]:return
	var gid_before:=str(m.m3_level_id())
	var account:Dictionary=m.state.profile.duplicate(true)
	app.show_levels()
	t.verify(app.modal.find_child("CampaignGrid",true,false)!=null and app.modal.find_child("CampaignLevel_"+gid,true,false)!=null,"real chapter/region browser")
	app.close_modal();app.clear_notice();await t.frames(7)
	if gid=="G001":
		await lesson(t,"harvest")
		var food:int=b.food
		await t.click_control(v.plot_buttons[0]);app.clear_notice()
		t.verify(b.food>food and b.harvest_count>0,"real first harvest paid")
		await lesson(t,"M01")
	elif gid=="G002":
		await click_named(t,v,"BattleLevels");app.close_modal();app.clear_notice()
		if b.plots[0]>=0:await t.click_control(v.plot_buttons[0]);app.clear_notice()
	else:
		await lesson(t,"talent.entry")
		await t.click_control(v.get_node("TalentButton"));t.verify(app.modal_open,"talent tree opened");app.close_modal();app.clear_notice()
		await lesson(t,"skill.menu")
		if not await click_named(t,v,"ActiveSkillsButton"):return
		await lesson(t,"skill.equip")
		if not await click_named(t,app.modal,"Equip_whistle_focus"):return
		t.verify("whistle_focus" in b.tools and app.guide_seen("skill.equip"),"actual equip")
		app.close_modal();app.clear_notice()
		if b.plots[0]>=0:await t.click_control(v.plot_buttons[0]);app.clear_notice()
	var actor:Control
	for card in v.guard_buttons:
		if card.actor_id=="bigmouth":actor=card
	if actor==null:t.verify(false,"bigmouth card absent");return
	await t.click_control(actor)
	if gid=="G001":await lesson(t,"M02")
	var rec:Dictionary=Rules.recommend(m,"bigmouth",Rules.lanes(m))
	if gid=="G001":rec.pad=g.opening_pad()
	if gid=="G003" and g.has_method("m10_first_bigmouth") and g.m10_first_bigmouth(b):
		rec.pad=g.m10_opening_pad()
		await lesson(t,"m10.opening")
		t.verify(m.m1_cell_at(m.pad_position(rec.pad))==53 and g.preparation(b,"bigmouth").get("index",-1)==rec.pad,"actual M10 first foot at merge uses same recommendation")
		t.opening.merge_foot={"cell":m.m1_cell_at(m.pad_position(rec.pad)),"pad":rec.pad,"anchor":str(g.anchor)}
	if rec.pad<0:t.verify(false,"no legal actual route recommendation");return
	var point:Vector2=v.board.get_global_transform_with_canvas()*m.pad_position(rec.pad)
	await t.click_point(point);app.clear_notice()
	t.verify(not b.guardians.is_empty() and b.guardians.front().pad==rec.pad,"placement anchored to actual map")
	if gid=="G002":
		await lesson(t,"range.foot")
		await t.click_point(point)
		t.verify(v.m3_inspect_id==b.guardians.front().id and v.m3_inspect_radius>0,"left actual range, fixed cell")
		await t.click_point(point,MOUSE_BUTTON_RIGHT)
		t.verify(is_instance_valid(v.guard_tip) and v.guard_tip.visible,"right actual guardian attributes")
		await t.click_point(point+Vector2(33,20))
	elif gid=="G001":await lesson(t,"M03")
	await t.click_control(v.start)
	t.verify(b.phase=="battle","real start")
	var timeout:=Time.get_ticks_msec()+12000
	var encounters:Array=[]
	while Time.get_ticks_msec()<timeout and b.phase=="battle":
		if g.owns_encounter_pause():
			var tick:int=b.tick
			await t.frames(3)
			t.verify(b.tick==tick,"stable first-encounter pause")
			encounters.append(g.encounter_title.text)
			await t.click_control(g.encounter_ok)
		if gid=="G003" and g.owns_skill_pause():
			await t.shot("guide_aim_pause")
			var target:Dictionary=m.quick_tool_target("whistle_focus",Vector2.INF)
			if target.is_empty():t.verify(false,"no actual skill target");break
			await key(t,KEY_Q)
			t.verify(not app.aim_tool.is_empty() and g.owns_skill_pause(),"key aims, no early fire")
			await t.click_point(v.board.get_global_transform_with_canvas()*Vector2(target.point))
			t.verify(app.guide_seen("skill.cast") and not g.owns_skill_pause(),"mouse confirmation casts and resumes")
			break
		if gid!="G003" and b.spawn_cursor>=1 and not g.owns_encounter_pause():break
		await t.frames(3)
	if gid=="G003":t.verify(app.guide_seen("skill.cast"),"G003 actual skill lesson completes")
	t.opening.first_encounters=encounters
	t.verify(gid_before==b.level and account.cleared==m.state.profile.cleared,"did not synthesize clears for input walkthrough")
	await t.shot("guide_final")
