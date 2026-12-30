extends RefCounted
## UI driver and passive accounting. No set_food, model.train or fabricated battle events.
## Quick teaching probe exercises the original control lessons. Full payment/effect/end
## receipts come from the new-profile G001->G004 course, never from a synthetic save.
const Old=preload("res://tests/m67_guide_probe.gd")

static func book(t)->Dictionary:
	if not t.opening.has("m9_teaching"):
		t.opening.m9_teaching={"drafts":[],"payments":[],"waves":[],"scope":"native controls, normal grain; scripted inputs, not human QA"}
	return t.opening.m9_teaching

static func pick(t,row:Control)->void:
	var m=t.app.model
	var b:Dictionary=m.state.battle
	var opts:Array=m.current_route_options().duplicate()
	var buttons:Array=row.find_children("EvolutionCard_*","Button",true,false).filter(func(x):return x.is_visible_in_tree() and not x.disabled)
	t.verify(not buttons.is_empty() and opts.size()==buttons.size(),"only actual legal draft cards")
	if buttons.is_empty():return
	var chosen:Button=buttons[0]
	# Prefer a present, living guard. Never inject a route or ask for a reroll.
	for btn:Button in buttons:
		var option_id:=str(btn.name).trim_prefix("EvolutionCard_")
		if option_id=="bigmouth_bump":chosen=btn;break
		if b.guardians.any(func(g):return g.hp>0 and g.actor==m.route_info(option_id).actor):chosen=btn
	var id:=str(chosen.name).trim_prefix("EvolutionCard_")
	var old:int=b.food
	await t.shot("m9-free-draft")
	await t.click_control(chosen)
	var free_ok:bool=m.chosen_routes.get(m.route_info(id).actor,"")==id and b.food==old
	t.verify(free_ok,"free route real selected; food unchanged")
	book(t).drafts.append({"wave_completed":b.wave,"candidates":opts,"selected":id,"food_before":old,"food_after":b.food,"free":free_ok})

static func paid(t,uid:int,before:int,old:int,route:String)->void:
	var m=t.app.model
	var b:Dictionary=m.state.battle
	await t.frames(8)
	var now:int=m.tier(uid)
	var body=t.app.main_view.nodes.get(uid)
	var art=body.get_node_or_null("M8EvolutionBody") if is_instance_valid(body) else null
	var expected:=route+":"+str(now)
	var fitted:bool=is_instance_valid(art) and str(art.form_key)==expected and body.get_meta("m8_art_ready",false) and body.sprite.sprite_frames==preload("res://tests/m8_form_view.gd").actual_clips(m,expected)
	var g:Dictionary=m.unit(uid)
	var q:Dictionary={"before_wave":b.wave+1,"uid":uid,"actor":g.actor,"route":route,"tier_before":old,"tier_after":now,"food_before":before,"food_after":b.food,"visible_form":expected,"verified_sprite":fitted}
	t.verify(old+1==now and before-b.food==4 and m.route_for(uid)==route,"same individual paid exactly four; direction unchanged")
	t.verify(fitted,"rendered matching independently produced form "+expected)
	book(t).payments.append(q)

static func wave(t,wi:int)->void:
	var m=t.app.model
	var result:Dictionary=m.combat.m67_contribution_report()
	# Only the current wave's end state is kept. HP-by-stage is cumulative and is
	# explicitly separate from conditional paid branch effects or a causal E0 difference.
	book(t).waves.append({"wave":wi+1,"food":m.state.battle.food,"hp":m.state.battle.hp,
		"live_stage_ticks":result.get("living_by_wave",{}).get(str(wi+1),[0,0,0]),
		"effects":result.get("by_wave",{}).get(str(wi+1),{}),"native_hp_cumulative":result.get("native_hp_by_stage",{})})

static func complete(t)->void:
	var q:=book(t)
	t.verify(q.waves.size() in [4,5] and q.drafts.size()==1,"authored course, no repeated direction")
	var first:int=-1
	var second:int=-1
	for r:Dictionary in q.payments:
		if r.tier_after==1 and first<0:first=int(r.before_wave)
		if r.tier_after==2 and second<0:second=int(r.before_wave)
	if t.opening.has("m16r_corgi_course"):
		t.verify(q.waves.size()==4 and first>0 and first<second and second==4,"E1 real combat and E2 before the seven-enemy finale")
	else:
		t.verify(first>0 and second>first and second<q.waves.size(),"E1 real combat before E2, autonomy before finish")
	var witnessed:=false
	for r:Dictionary in q.waves:
		if r.wave!=first:continue
		for unit:Dictionary in r.native_hp_cumulative.values():
			if unit.tier==1 and unit.quantity>0:witnessed=true
	q["actual_post_E1_hp"]=witnessed
	t.verify(witnessed,"E1 guard actually damaged or healed in first combat after purchase (not proof of paid conditional branch)")

static func run(t)->void:
	var m=t.app.model
	var b:Dictionary=m.state.battle
	t.verify(m.has_method("m9_active") and m.m9_active() and b.level=="G003" and m.level().waves.size() in [4,5],"M9 actual tutorial projection")
	if b.level!="G003":return
	await Old.run(t)
	# Independent negative route: do not roll a new offer or spend any grain.
	var timeout:=Time.get_ticks_msec()+40000
	while Time.get_ticks_msec()<timeout:
		if t.app.field_guide.owns_encounter_pause():
			await t.click_control(t.app.field_guide.encounter_ok)
		elif b.phase=="battle" and not t.app.paused and not t.app.modal_open:
			for j in 14:
				if not t.app.combat_step() or b.phase!="battle" or t.app.paused:break
		if b.phase=="reward" and t.app.modal_open:
			var skip:Button=t.app.modal.find_child("SkipEvolution",true,false)
			if is_instance_valid(skip) and skip.is_visible_in_tree():
				var food:int=b.food
				var opts:Array=m.current_route_options().duplicate()
				await t.shot("m9-skip-free-draft")
				await t.click_control(skip)
				await t.frames(8)
				t.verify(m.chosen_routes.is_empty() and b.food==food and b.phase=="prep","voluntary skip preserved grain, returned to preparation")
				t.verify(m.can_start(),"next wave not locked by skipped evolution")
				t.opening.m9_skip={"candidate_ids":opts,"food":food,"actual_phase":b.phase,"can_start":m.can_start()}
				return
		if b.phase in ["victory","defeat"]:break
		await t.frames(2)
	t.verify(false,"could not observe a real G003 free direction offer for skip; record battle outcome")
