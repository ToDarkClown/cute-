extends RefCounted
## Real player inputs in a new isolated P-map. No injected resources/actors/combat result.
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Field=preload("res://tests/m3c_field.gd")
const Journey=preload("res://tests/rework_ui_journey.gd")
const Policy=preload("res://tests/m32_test_policy.gd")

static func run(t)->void:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle
	t.verify(Field.enabled(v),"M3-C field is on in elected B2")
	t.verify(not v.m1_grid_visible(),"default field clear; no always-on cell outlines")
	var layer=v.board.get_node_or_null(Field.NAME)
	t.verify(is_instance_valid(layer) and layer is Node2D,"zero-input passive field ink exists")
	if not is_instance_valid(layer):return
	await t.shot("field-00-clean")
	var initial_marks:Array=layer.marks.duplicate(true)
	Field.sync(v);Field.sync(v)
	t.verify(initial_marks==layer.marks,"unchanged objective does not duplicate markers")
	var btn=v.find_child("M3PreviewSwitch",true,false)
	if not is_instance_valid(btn):t.verify(false,"native preview switch");return
	for mode in ["paths","occupancy","range","scene"]:
		await t.click_control(btn)
		t.verify(v.preview_mode==mode,"native preview "+mode)
		if mode=="paths":await t.shot("field-01-directions")
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var actor:="bigmouth"
	if actor not in m.state.profile.unlocked:return
	if not await Grid.select_guard(t,actor):t.verify(false,"native roster selects bigmouth");return
	var free:=Shop.free_ids(m)
	if free.is_empty():t.verify(false,"sample has real free land");return
	var rows:Array=v.m1_recommendations()
	var cell:int=free[0] if rows.is_empty() else int(rows[0].cell_id)
	await Grid.over(t,cell)
	t.verify(v.m1_grid_visible() and m.m1_cell_state(cell)=="free" and v.m2_deploy_error(cell)=="","hover real valid land")
	await t.shot("field-02-valid-advice")
	for c in 120:
		if m.m1_cell_state(c)!="prop":continue
		await Grid.over(t,c)
		t.verify(not v.m2_deploy_error(c).is_empty(),"hover blocked by actual entity")
		await t.shot("field-03-invalid");break
	var funds:int=b.food
	await Grid.tap(t,cell)
	var g:Dictionary=v.guard_at(Grid.p(cell))
	t.verify(not g.is_empty() and int(b.food)==funds-int(m.definition(actor).cost),"real recruit and exact price")
	if g.is_empty():return
	var id_:int=g.id
	await Grid.tap(t,cell)
	t.verify(v.m3_inspect_id==id_ and is_equal_approx(v.m3_inspect_radius,m.guardian_stats(g).radius) and not is_instance_valid(v.guard_tip),"left click shows own true range, no stats")
	await t.shot("field-04-selected-range")
	await Grid.tap(t,cell,MOUSE_BUTTON_RIGHT)
	t.verify(is_instance_valid(v.guard_tip) and int(v.guard_tip.get_meta("m2_guard_id",-1))==id_,"right click opens actual guard card")
	await t.shot("field-05-card");v.close_guard_tip()
	var adjacent:=-1
	for other:int in free:
		var dx:=absi(other%15-cell%15);var dy:=absi(floori(other/15.)-floori(cell/15.))
		if dx+dy==1 and m.m1_cell_state(other)=="free":adjacent=other;break
	if adjacent>=0 and m.can_recruit(actor) and b.food>=int(m.definition(actor).cost):
		var second:=await Shop.buy(t,actor,adjacent)
		if second>=0:
			await Grid.tap(t,adjacent)
			t.verify(v.m3_inspect_id==second and m.unit(id_).pad==m.m1_layout().cell_to_pad[cell],"adjacent foot selects second ID; does not swap")
			await t.shot("field-06-adjacent-range")
			await Grid.tap(t,cell);t.verify(v.m3_inspect_id==id_,"switch back to exact first foot")
	t.observations.append({"field":"native mouse, actual layout/IDs and real grain; headless does not prove visual sharpness","sample":m.m3_sample,"active_marks":initial_marks,"first_cell":cell,"adjacent_free":adjacent,"route_model":m.m1_layout().paths})
	if "--m3c-field-evolution" in OS.get_cmdline_user_args():
		await evolution(t)
		return
	if m.m3_sample in ["P04","P06","P11","P12"]:
		if not m.restart_campaign():t.verify(false,"fresh normal start for late mechanics");return
		v.rebuild();await t.frames(4)
		await preload("res://tests/m32_wave_postcards.gd").run(t,true)
		return
	await t.click_control(v.start)
	if b.phase=="battle":
		await t.click_control(v.start);var tick:int=b.tick
		await t.frames(4);t.verify(t.app.paused and b.tick==tick,"pause preserves simulation state while field is visible")
		t.app.paused=false
	elif m.m3_sample!="P04":t.verify(false,"normal next wave enters combat")

static func evolution(t, opening_roster:Array=["mushroom","longneck"])->void:
	var app=t.app;var v=app.main_view;var m=app.model
	# Deliberately separate the adjacent-foot fixture (two melee) from this normal-economy fight.
	# Restart via the same confirmed battle API; grain, fields, draft and enemies are not granted/edited.
	if not m.restart_campaign():t.verify(false,"fresh natural retry for progression");return
	v.rebuild();await t.frames(5)
	var b:Dictionary=m.state.battle
	var old_red:bool=m.state.settings.reduced_motion
	var notes:Array=[];var paid_id:=-1;var paid_n:=0
	for wi in mini(4,m.level().waves.size()):
		if b.phase!="prep":break
		if wi>0:
			# Fast-forward bypassed wall-clock actor interpolation for this controlled QA only.
			# Refresh from, never mutate, the real roster before taking a prep screenshot.
			v.rebuild();v.sync_actors();await t.frames(4)
			var active_foes:int=b.enemies.filter(func(e):return int(e.hp)>0).size()
			notes.append({"wave_prep_render":wi+1,"live_enemies_in_model":active_foes,"recreated_from_model":true})
		for i in b.plots.size():
			if m.mature(i):await t.click_control(v.plot_buttons[i])
			if b.plots[i]<0:await t.click_control(v.plot_buttons[i])
		if wi==0:
			for actor in opening_roster:
				if not m.can_recruit(actor) or actor not in m.state.profile.unlocked or b.food<int(m.definition(actor).cost):continue
				var pad:=Policy.score_pad(m,actor,"spread",wi)
				if pad>=0:await Shop.buy(t,actor,m.m1_cell_at(m.pad_position(pad)))
		notes.append({"prep_wave":wi+1,"grain":b.food,"formation":b.guardians.map(func(q):return [q.id,q.actor,q.hp,q.pad,m.tier(q.id),m.route_for(q.id),m.eligible(q)])})
		if wi>0:
			# If the initial route owner's guard fell, its chosen first stage is shared by a normal recruit.
			var alive:bool=b.guardians.any(func(g):return m.eligible(g))
			if not alive and paid_n==0 and not m.chosen_routes.is_empty():
				for who in m.chosen_routes:
					if not m.can_recruit(who) or b.food<int(m.definition(who).cost)+int(m.PRICE):continue
					var pad:=Policy.score_pad(m,who,"spread",wi)
					if pad>=0:await Shop.buy(t,who,m.m1_cell_at(m.pad_position(pad)));break
			for g:Dictionary in b.guardians:
				if paid_id>=0 and paid_id!=g.id:continue
				while m.eligible(g) and b.food>=m.PRICE and paid_n<2:
					var cell:int=m.m1_cell_at(m.pad_position(g.pad))
					var before:int=b.food;var old:int=m.tier(g.id)
					var receipt_n:int=m.training_receipts.size();var hp:int=g.hp;var cd:int=g.cooldown
					if not is_instance_valid(v.guard_tip):await Grid.tap(t,cell,MOUSE_BUTTON_RIGHT)
					var action=v.guard_tip.find_child("Train",true,false) if is_instance_valid(v.guard_tip) else null
					if not is_instance_valid(action) or action.disabled:break
					await t.shot("field-evo-%d-ready"%(old+1));await t.click_control(action)
					t.verify(b.food==before-m.PRICE and m.tier(g.id)==old+1 and m.training_receipts.size()==receipt_n+1 and g.hp==hp and g.cooldown==cd,"one real button: 4 grain only from this guardian; stage "+str(old+1))
					if m.tier(g.id)!=old+1:break
					paid_id=g.id;paid_n+=1
					notes.append({"wave":wi+1,"id":paid_id,"from":old,"to":m.tier(g.id),"grain_before":before,"grain_after":b.food})
					v.close_guard_tip();await t.frames(3);await t.shot("field-evo-%d-feedback"%paid_n)
					if paid_n==2:break
				if paid_n==2:break
		if paid_n==2:break
		app.paused=false;await t.click_control(v.start)
		if b.phase!="battle":break
		app.paused=true
		var count:int=m.wave_queue().size()
		for _step in 5000:
			if b.phase!="battle":break
			if b.spawn_cursor>=count-1:app.combat_step()
			else:m.tick();m.events.clear()
		for n in 240:
			if not app.wave_outro_active():break
			await t.frames(1)
		for reward in 4:
			if b.phase!="reward":break
			if not app.modal_open:await t.click_control(v.start)
			await t.frames(5)
			if app.reward_buttons.is_empty():break
			var best:=0
			if Journey.is_draft(t):
				var best_score:=-1.0
				for i in b.candidates.size():
					var def:Dictionary=m.route_info(b.candidates[i])
					for g:Dictionary in b.guardians:
						if g.actor!=def.get("actor","") or int(g.hp)<=0:continue
						var score:=float(g.hp)+1000. if g.actor=="mushroom" else float(g.hp)
						if score>best_score:best_score=score;best=i
				await t.create_timer(.66).timeout
				await t.shot("field-evo-00-draft")
			elif "field_rations" in b.candidates:best=b.candidates.find("field_rations")
			notes.append({"offered":b.candidates.duplicate(),"selected":b.candidates[best],"grain_at_choice":b.food})
			await t.click_control(app.reward_buttons[best]);await t.frames(5)
		b=m.state.battle
	m.state.settings.reduced_motion=old_red
	t.verify(paid_n==2,"native first and second 4-grain payments evidenced, no grants")
	t.observations.append({"evolution_sequence":notes,"terminal_phase":b.phase,"observed_paid_stages":paid_n})
