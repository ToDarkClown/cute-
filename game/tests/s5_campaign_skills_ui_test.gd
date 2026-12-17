extends "res://tests/s7_guard_preview_test.gd"

var evidence: Array = []
var reduced := false

func world(p: Vector2) -> Vector2:
	return app.main_view.board.get_global_transform_with_canvas()*p

func ready_scene(id: String, tutorial: bool) -> RefCounted:
	var m: RefCounted = app.model
	app.close_modal()
	app.cancel_aim()
	app.paused=false
	if tutorial:
		m.state=m.fresh()
		for predecessor in m.campaign.predecessors(id):
			m.state.profile.cleared.append(predecessor)
			m.unlock_clear(predecessor)
	else:
		check(m.start_campaign_preview(id),"load authored progress "+id)
	m.state.settings.tutorial=tutorial
	m.state.settings.s5_tutorials=["guide1.new","guide1.skill.manual"]
	app.guide_open_profile(false)
	m.state.settings.large_text=reduced
	m.state.settings.reduced_motion=reduced
	app.new_mission(false,id)
	app.close_modal()
	app.dismiss_resource_floats()
	app.clear_notice()
	await frames(7)
	check(m.new_skill_kit() and m.state.battle.level==id,"new kit through AppScene "+id)
	return m

func key_aim(m: RefCounted,slot: Key, id: String, at: Vector2, other: Vector2) -> void:
	var b: Dictionary = m.state.battle
	var food: int=b.food
	var charges: int=b.commands_left
	await key(slot)
	check(app.aim_tool==id and b.food==food and b.commands_left==charges,"Q/W requests aim, no spend "+id)
	await click_at(world(other))
	check(app.aim_tool==id and b.food==food and b.commands_left==charges,"invalid field click never spends "+id)
	await click_at(world(at))
	check(app.aim_tool.is_empty() and b.food==food-2 and b.commands_left==charges-1,"real click commits exactly 2粮 / 1次 "+id)

func course() -> void:
	var m := await ready_scene("G003",true)
	var b: Dictionary = m.state.battle
	check(b.tools==["",""] and b.food==6,"newcomer default empty; no free grain")
	app.guide_mark("growth")
	app.s4_menu.tools()
	await frames()
	var equipment := app.modal.find_child("Equip_whistle_focus",true,false) as Button
	check(equipment!=null and not equipment.disabled,"course slot available via actual dialog")
	if equipment==null:return
	await shot("01-g003-equipped-entry")
	await click(equipment)
	check(b.tools[0]=="whistle_focus" and app.guide_seen("skill.equip"),"actual dialog selects bean cart")
	app.close_modal()
	await click(card("bigmouth"))
	await click_at(world(m.pad_position(0)))
	await click(card("healer"))
	await click_at(world(m.pad_position(1)))
	check(b.guardians.size()==2 and b.food==2,"dual deployment leaves precisely enough grain")
	await click(app.main_view.start)
	check(b.phase=="battle","click starts G003")
	for i in range(800):
		if b.phase!="battle" or app.paused:break
		var cursor: int=b.spawn_cursor
		m.tick()
		app.present_events()
		app.field_guide.try_skill_practice(cursor)
	check(b.wave==0 and b.spawn_cursor==2 and app.field_guide.owns_skill_pause(),"first wave pauses at actual second spawn")
	app.main_view.sync_actors()
	app.main_view.refresh()
	app.field_guide.update_guide(.2)
	await shot("02-g003-second-spawn")
	var destination: Dictionary=m.quick_tool_target("whistle_focus",Vector2.INF)
	check(not destination.is_empty(),"lesson provides a valid road target")
	if destination.is_empty():return
	await key(KEY_Q)
	var move := InputEventMouseMotion.new()
	move.position=world(destination.point)
	root.push_input(move,true)
	app.field_guide.update_guide(.2)
	await frames(3)
	var view=app.main_view
	check(not view.skill_aim_sample.is_empty() and view.skill_pointer.distance_to(destination.point)<1.0,
		"sprout reticle keeps real G003 aiming point")
	await shot("03-g003-bean-road-preview")
	move=InputEventMouseMotion.new()
	move.position=world(Vector2(825,35))
	root.push_input(move,true)
	await frames(3)
	check(view.skill_aim_sample.is_empty() and view.aim_point_on_field(view.skill_pointer) and app.aim_tool=="whistle_focus" and b.food==2,
		"unavailable reticle leaves Q armed and does not charge")
	await shot("03b-g003-seed-no-target")
	move=InputEventMouseMotion.new()
	move.position=world(Vector2(987,113))
	root.push_input(move,true)
	await frames(3)
	check(not view.aim_point_on_field(view.skill_pointer) and app.aim_tool=="whistle_focus",
		"cursor art never escapes battle board")
	await shot("03c-g003-reticle-off-field")
	await key(KEY_ESCAPE)
	check(app.aim_tool.is_empty() and app.field_guide.owns_skill_pause(),"Escape cancels aim but never silently exits lesson")
	await key_aim(m,KEY_Q,"whistle_focus",destination.point,Vector2(825,35))
	check(not app.paused and not app.field_guide.owns_skill_pause() and app.guide_seen("skill.cast"),"only successful click resumes course")
	var old: int=b.tick
	m.tick()
	app.present_events()
	check(b.tick==old+1 and b.food==0,"battle clock continues after skill exactly once")
	await shot("04-g003-cast-resumes")
	evidence.append({"level":"G003","spawn":b.spawn_cursor,"food":b.food,"charge":b.commands_left,"viewport":str(root.size)})

func full_roster_and_soup() -> void:
	var m := await ready_scene("G026",false)
	var b: Dictionary=m.state.battle
	app.s4_menu.tools()
	await frames()
	check(app.modal.find_child("Equip_quiet_whistle",true,false)!=null and app.modal.find_child("Equip_store_bolt",true,false)!=null,"two extra choices in real roster")
	for id in m.CampaignSkills.ORDER:
		check(app.modal.find_child("Equip_"+id,true,false)!=null,"layout has card "+id)
	await shot("05-g026-seven-options")
	var w:=app.modal.find_child("EquipSlot_W",true,false) as Button
	await click(w)
	var skill:=app.modal.find_child("Equip_radish_aid",true,false) as Button
	await click(skill)
	app.close_modal()
	check(b.tools[1]=="radish_aid","actual click chose one-guard soup in W")
	await click(card("bigmouth"))
	await click_at(world(m.pad_position(0)))
	await click(card("healer"))
	await click_at(world(m.pad_position(1)))
	await click(app.main_view.start)
	if b.guardians.size()!=2:
		check(false,"both guardians present for single-target presentation")
		return
	var g: Dictionary=b.guardians[0]
	var second: Dictionary=b.guardians[1]
	g.hp=16
	second.hp=12
	await key(KEY_SPACE)
	check(app.paused,"manual pause")
	app.main_view.sync_actors()
	app.main_view.refresh()
	await key_aim(m,KEY_W,"radish_aid",m.pad_position(g.pad),Vector2(825,35))
	check(app.paused and g.hp>16 and second.hp==12 and not second.has("soup_at"),"one selected guardian healed; manual pause kept")
	check(app.main_view.active_skill_fx.casts.size()==1,"new soup appearance starts only on real cast")
	await shot("06-g026-soup-one-target")
	evidence.append({"level":"G026","recipient":g.id,"hp":g.hp,"other_hp":second.hp,"viewport":str(root.size)})

func objective_repair(id: String, which: int) -> void:
	var m := await ready_scene(id,false)
	var b: Dictionary=m.state.battle
	app.s4_menu.tools()
	await frames()
	var slot:=app.modal.find_child("EquipSlot_Q",true,false) as Button
	await click(slot)
	var skill:=app.modal.find_child("Equip_store_bolt",true,false) as Button
	check(skill!=null and not skill.disabled,"actual repair card accessible "+id)
	if skill==null:return
	app.content_scroll.ensure_control_visible(skill)
	await frames()
	await click(skill)
	app.close_modal()
	check(b.tools[0]=="store_bolt","repair equipped via Q slot "+id)
	await click(card("bigmouth"))
	await click_at(world(m.pad_position(0)))
	await click(app.main_view.start)
	check(b.phase=="battle","actual start "+id)
	var at: Vector2=m.CampaignSkills.objective_feedback(m,which)
	if which==-1:
		await frames(4)
		at=app.main_view.escort_cart.position-Vector2(0,20)
	elif b.goal.kind=="dual":
		at+=Vector2(48,-14)
	else:
		at=app.main_view.active_granary_layout().visible_rect.get_center()
	var food: int=b.food
	var left: int=b.commands_left
	await key(KEY_Q)
	await click_at(world(at))
	check(app.aim_tool=="store_bolt" and app.aim_error=="耐久已满，不消耗技能" and b.food==food and b.commands_left==left,"full health click has on-screen explanation and preserves balance "+id)
	if which==-1:b.goal.cart.hp=b.goal.cart.max_hp-1
	elif b.goal.kind=="dual":b.goal.hp=[4,5]
	else:b.hp=9
	app.main_view.refresh()
	await frames(2)
	await click_at(world(at))
	check(app.aim_tool.is_empty() and b.food==food-2 and b.commands_left==left-1,"validated objective click commits once "+id)
	var casts: Array=app.main_view.active_skill_fx.casts.filter(func(e):return e.get("amount",0)==1)
	check(casts.size()==1,"green +1 feedback queued once "+id)
	check(b.goal.cart.hp==b.goal.cart.max_hp if which==-1 else b.goal.hp==[4,6] if b.goal.kind=="dual" else b.hp==10,"only selected meter restored "+id)
	await shot("07-repair-"+id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	output=args[0]
	reduced="--reduced" in args
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	app.store.folder="user://campaign_skill_kit_isolated"
	root.add_child(app)
	await frames(10)
	app.set_process(false)
	app.main_size=Vector2i(960,540) if reduced else Vector2i(1600,900)
	root.size=app.main_size
	app.refresh_text_size()
	await course()
	await full_roster_and_soup()
	await objective_repair("G026",0)
	await objective_repair("G030",1)
	await objective_repair("G067",-1)
	var f:=FileAccess.open(output,FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks.size(),"checks":checks,"failures":failures,"evidence":evidence,"reduced":reduced},"\t"))
	f.close()
	print("Campaign skill kit window: %d assertions; %d failures." % [checks.size(),failures.size()])
	app.audio.stop_all()
	app.queue_free()
	await frames(3)
	quit(0 if failures.is_empty() else 1)
