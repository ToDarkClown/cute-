extends RefCounted
## Called only by --probe on the actual G134 player launcher (no standalone game).
## UI actions are real viewport events; battle ticks may fast-forward between them.
static func tap_pad(t,at:Vector2,button=MOUSE_BUTTON_LEFT):
	await t.click_point(t.app.main_view.board.get_global_transform_with_canvas()*at,button)

static func place(t,actor:String,pad:int)->bool:
	var app=t.app
	var m=app.model
	if not m.placement_error(actor,pad).is_empty():
		t.verify(false,"G134 legal opening pad "+str([actor,pad]));return false
	for button in app.main_view.guard_buttons:
		if button.actor_id!=actor:continue
		await t.click_control(button)
		await tap_pad(t,m.pad_position(pad))
		var ok:bool=m.state.battle.guardians.any(func(g):return g.pad==pad and g.actor==actor)
		t.verify(ok,"roster+pad "+str([actor,pad]))
		return ok
	return false

static func active_ids(m,actor:String)->Array:
	return m.state.battle.guardians.filter(func(g):return g.hp>0 and g.actor==actor).map(func(g):return g.id)

static func can_see(t,c:Control)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and t.root.get_visible_rect().has_point(c.get_global_transform_with_canvas()*(c.size*.5))

# The second OS press of a double click is marked independently of frame timing.
static func double_tail(t,at:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		e.double_click=down
		t.root.push_input(e,true)
		await t.frames(1)

static func inspected(t,g:Dictionary):
	await tap_pad(t,t.app.model.pad_position(g.pad),MOUSE_BUTTON_RIGHT)
	await t.frames(3)
	return t.app.main_view.guard_tip

static func guard_arrows(t,marks,label):
	if DisplayServer.get_name()=="headless":return
	var m=t.app.model
	var expected:Array=[]
	for g in m.state.battle.guardians:
		if m.eligible(g) and m.state.battle.food>=m.PRICE and not t.app.modal_open:expected.append(g.id)
	var seen:Array=marks.available_geometry.keys()
	expected.sort();seen.sort()
	t.verify(expected==seen,label+" expected="+str(expected)+" seen="+str(seen))

static func is_draft(t)->bool:
	return t.app.modal_open and is_instance_valid(t.app.content_body) and t.app.content_body.name=="EvolutionDraft"

static func exercise(t,id):
	if id!="G134":return
	var app=t.app
	var m=app.model
	# Only the automatic probe fixes the draft seed; manual launches never enter this function.
	m._draft_seed=13402
	var b=m.state.battle
	var native:=DisplayServer.get_name()!="headless"
	if native:t.root.size=Vector2i(960,540)
	await t.frames(6)
	var large_before:bool=m.state.settings.large_text
	var reduced_before:bool=m.state.settings.reduced_motion
	t.observations.append({"render":DisplayServer.get_name(),"initial_size":t.root.size,"probe_only_draft_seed":m._draft_seed})
	await t.click_control(app.main_view.plot_buttons[0])
	await t.click_control(app.main_view.plot_buttons[b.route.fertile_plot])
	for step in [["bigmouth",4],["bigmouth",5],["mushroom",7],["healer",3]]:
		if not await place(t,step[0],step[1]):return
	# Do not grant a skill or resources from the probe. Equip a legitimately unlocked slot.
	var config=app.main_view.find_child("ActiveSkillsButton",true,false)
	await t.click_control(config)
	var skill=app.content_body.find_child("Equip_whistle_focus",true,false) if app.modal_open else null
	t.verify(is_instance_valid(skill),"config shows real unlocked skill")
	if is_instance_valid(skill) and not skill.disabled:await t.click_control(skill)
	t.verify("whistle_focus" in b.tools,"skill selected in actual loadout")
	app.close_modal();await t.frames(3)
	var marks=app.get_node("ReworkPresentation").marks
	var paid:=false
	var paid2:=false
	var t10:bool=m.t10_growth
	var r2:bool=t10 and m.get("t10_r2_ui")==true
	var fired:=false
	var cast:=false
	var hunt:=false
	var postponed:=false
	var second_draft:=false
	var ordinary:=false
	var feedback_target:=-1
	var picked_actor:=""
	var first_id:=""
	var first_spend:int=b.food
	for n in m.level().waves.size():
		if b.phase!="prep":break
		app.paused=false
		if n>0:
			for i in b.plots.size():
				if m.mature(i):await t.click_control(app.main_view.plot_buttons[i])
				# A real player pursuing a second evolution replants empty fields, too.
				if t10 and b.plots[i]<0:await t.click_control(app.main_view.plot_buttons[i])
			await t.frames(3)
			guard_arrows(t,marks,"live prep arrow set, wave "+str(n+1))
		if n>0 and not paid and picked_actor!="" and active_ids(m,picked_actor).is_empty() and b.food>=m.PRICE+int(m.definition(picked_actor).cost):
			for pad in m.map_data().pads.size():
				if m.placement_error(picked_actor,pad).is_empty():
					await place(t,picked_actor,pad)
					break
		if n>0 and not paid and b.food>=m.PRICE and not active_ids(m,picked_actor).is_empty():
			var id_:int=active_ids(m,picked_actor)[0]
			var g=m.unit(id_)
			m.state.settings.large_text=true
			m.state.settings.reduced_motion=true
			await t.frames(4)
			guard_arrows(t,marks,"affordable guard, before right click")
			if r2 and native:t.verify(marks.available_stages.get(id_)==1,"R2 affordable first purchase draws single sprout")
			await t.shot("07-arrow")
			await tap_pad(t,m.pad_position(g.pad),MOUSE_BUTTON_RIGHT)
			var tip=app.main_view.guard_tip
			t.verify(is_instance_valid(tip) and not app.modal_open,"nonmodal real guard card")
			if not is_instance_valid(tip):return
			await t.frames(3)
			t.verify(Rect2(Vector2.ZERO,app.main_view.board.size).encloses(tip.get_rect()),"large-text card within board")
			await t.shot("08-card-960-large")
			await tap_pad(t,Vector2(120,350))
			t.verify(not is_instance_valid(app.main_view.guard_tip),"outside dismiss without charge")
			await tap_pad(t,m.pad_position(g.pad),MOUSE_BUTTON_RIGHT)
			tip=app.main_view.guard_tip
			var train=tip.find_child("Train",true,false) if is_instance_valid(tip) else null
			t.verify(can_see(t,train) and not train.disabled and train.text=="4粮进化","actual clickable button reads exactly 4粮进化")
			if not is_instance_valid(train) or train.disabled:return
			var before:int=b.food
			var other:Dictionary=m.trained.duplicate(true)
			var old_receipts:int=m.training_receipts.size()
			var hp_before:int=g.hp
			var cd_before:int=g.cooldown
			var pay_at:Vector2=train.get_global_transform_with_canvas()*(train.size*.5)
			await t.click_control(train)
			paid=m.is_trained(id_) and b.food==before-m.PRICE and m.training_receipts.size()==old_receipts+1
			t.verify(paid and g.hp==hp_before and g.cooldown==cd_before,"actual one-target payment, no heal/cooldown reset")
			var ids:Dictionary=m.trained.duplicate(true);ids.erase(id_)
			t.verify(ids==other,"no other instance purchased")
			await t.frames(2)
			var labels:Array=marks.growth_feedback.filter(func(x):return x.kind=="train")
			t.verify(labels.size()==1 and labels[0].id==id_ and not str(labels[0].label).is_empty() and labels[0].label not in ["进化","技能进化","进化成功"],"one effect-specific floating line on exactly paid guard")
			if not labels.is_empty():t.observations.append({"actual_paid_label":labels[0].label,"target":id_,"route":m.route_for(id_)})
			await t.shot("08b-actual-evolution")
			guard_arrows(t,marks,"after purchase, affordability recalculated for every guard")
			if t10:
				# A successful use refreshes the original card; no artificial second right-click.
				tip=app.main_view.guard_tip
				var q=tip.find_child("EvolutionQuote",true,false) if is_instance_valid(tip) else null
				t.verify(m.tier(id_)==1 and is_instance_valid(q) and "II" in q.text,"refreshed real  I-to-II quote")
				if r2:
					var next_button=tip.find_child("Train",true,false)
					var next_effect=tip.find_child("NextEffect",true,false)
					var first_stage=tip.find_child("EvolutionStage",true,false)
					t.verify(can_see(t,next_button) and next_button.text=="4粮二次进化" and next_button.disabled==(b.food<m.PRICE),"R2 refreshed second-stage button is visible even when unaffordable")
					t.verify(is_instance_valid(next_effect) and m.route_info(m.route_for(id_)).up2 in next_effect.text and "一阶" in first_stage.text,"R2 current stage and the exact next improvement appear after first purchase")
				await double_tail(t,pay_at)
				t.verify(m.tier(id_)==1 and b.food==before-m.PRICE and m.training_receipts.size()==old_receipts+1,"native double-click tail spends nothing again")
				await t.shot("08c-real-I-to-II-quote-960")
				if b.food<m.PRICE:
					var shortage=tip.find_child("NextHarvest",true,false)
					t.verify(is_instance_valid(shortage) and "还差" in q.text,"insufficient food has a deficit and an actual harvest hint")
				if native:t.verify(int(marks.badge_tiers.get(id_,-1))==1,"I tab on actual paid unit")
			else:
				await tap_pad(t,m.pad_position(g.pad),MOUSE_BUTTON_RIGHT)
				tip=app.main_view.guard_tip
				var again=tip.find_child("Train",true,false) if is_instance_valid(tip) else null
				t.verify(not is_instance_valid(again) or again.disabled,"reopening cannot buy same guard twice")
			await tap_pad(t,Vector2(120,350))
			await t.create_timer(1.65).timeout
			t.verify(marks.growth_feedback.filter(func(x):return x.kind=="train").is_empty(),"receipt caption expires without a replay")
			feedback_target=id_
			m.state.settings.large_text=large_before
			m.state.settings.reduced_motion=reduced_before
		if t10 and paid and not paid2 and b.food>=m.PRICE and not m.unit(feedback_target).is_empty():
			var chosen:Dictionary=m.unit(feedback_target)
			var old_large:bool=m.state.settings.large_text
			var old_reduce:bool=m.state.settings.reduced_motion
			m.state.settings.large_text=true;m.state.settings.reduced_motion=true
			var tp=await inspected(t,chosen)
			var button2=tp.find_child("Train",true,false) if is_instance_valid(tp) else null
			t.verify(is_instance_valid(button2) and not button2.disabled,"intentional second click on affordable refreshed quote")
			if not is_instance_valid(button2) or button2.disabled:return
			if r2:
				t.verify(button2.text=="4粮二次进化","R2 second transaction is explicitly named")
				if native:t.verify(marks.available_stages.get(feedback_target)==2,"R2 affordable second purchase draws paired chevrons")
				await t.shot("08c2-second-affordable")
			var bal:int=b.food
			var receipts:int=m.training_receipts.size()
			var hp:int=chosen.hp
			var cd:int=chosen.cooldown
			await t.click_control(button2)
			paid2=m.tier(feedback_target)==2 and int(b.food)==bal-int(m.PRICE) and m.training_receipts.size()==receipts+1
			t.verify(paid2 and int(chosen.hp)==hp and int(chosen.cooldown)==cd,"II is per-instance, costs four, no heal/cooldown reset")
			var max_card=app.main_view.guard_tip
			var title2=max_card.find_child("EvolutionStage",true,false) if is_instance_valid(max_card) else null
			var expected_stage:="已完成二次进化" if r2 else "已满级"
			t.verify(is_instance_valid(title2) and expected_stage in title2.text and max_card.find_child("Train",true,false)==null,"no third charge at max tier")
			if r2:
				var done=max_card.find_child("EvolutionComplete",true,false)
				t.verify(can_see(t,done) and done.disabled and done.text=="进化已满","R2 completed action stays visibly disabled")
				if native:t.verify(not marks.available_stages.has(feedback_target),"R2 no available arrow remains after max")
				await t.click_control(done)
				t.verify(m.tier(feedback_target)==2 and int(b.food)==bal-int(m.PRICE) and m.training_receipts.size()==receipts+1,"R2 clicking the disabled max-tier state spends nothing")
			if native:t.verify(Rect2(Vector2.ZERO,app.main_view.board.size).encloses(max_card.get_rect()) and marks.badge_tiers.get(feedback_target)==2,"max card and II badge fit small viewport")
			var tags:Array=marks.growth_feedback.filter(func(x):return x.id==feedback_target and x.kind=="train" and x.tier==2)
			t.verify(tags.size()==1 and tags[0].label==marks.MASTER_LABELS[m.route_for(feedback_target)],"real second payment alone creates matching II caption")
			t.observations.append({"second_paid_in_prep_for_wave":n+1,"waves_left_including_this":m.level().waves.size()-n,"unit":feedback_target,"balance_before":bal,"balance_after":b.food})
			await t.shot("08d-actual-II-960-reduced")
			await tap_pad(t,Vector2(120,350))
			m.state.settings.large_text=old_large;m.state.settings.reduced_motion=old_reduce
		if n>=2 and not active_ids(m,"mushroom").is_empty() and active_ids(m,"healer").is_empty():
			var near:Array=[]
			var anchor:Dictionary=m.unit(active_ids(m,"mushroom")[0])
			for pad in m.map_data().pads.size():
				if m.placement_error("healer",pad).is_empty():near.append(pad)
			near.sort_custom(func(a,c):return m.pad_position(a).distance_to(m.pad_position(anchor.pad))<m.pad_position(c).distance_to(m.pad_position(anchor.pad)))
			if not near.is_empty():await place(t,"healer",near[0])
		if n==1:
			var speed_before=app.speed
			await t.click_control(app.main_view.speed_button)
			t.verify(app.speed!=speed_before,"actual speed control works")
		await t.click_control(app.main_view.start)
		t.verify(b.phase=="battle","start G134 wave "+str(n+1))
		if b.phase!="battle":return
		if n==0 and m.hunt_active():
			for key in m.points:
				if b.guardians.any(func(g):return m.covers(g,key)):
					await tap_pad(t,m.points[key]);hunt=m.order==key
					t.verify(hunt,"click in-range treasure sets actual order")
					if hunt:await t.shot("05-treasure")
					break
		app.paused=true
		await t.frames(3)
		guard_arrows(t,marks,"no battle purchase arrow")
		var queue_size:int=m.wave_queue().size()
		for step in 5000:
			if b.phase!="battle":break
			if n>0 and not cast and step>=320 and b.food>=m.active_skill_food_cost() and not b.enemies.is_empty():
				var at:Vector2=m.enemy_position(b.enemies[0])
				if Rect2(25,20,905,500).has_point(at):
					var slot:int=b.tools.find("whistle_focus")
					if slot>=0:
						var before:int=m.active_skill_cast_count() if m.uses_grain_skills() else b.commands_left
						await t.click_control(app.main_view.tool_buttons[slot])
						if app.aim_tool=="whistle_focus":
							await tap_pad(t,at)
							cast=(m.active_skill_cast_count()==before+1 if m.uses_grain_skills() else b.commands_left==before-1) and app.aim_tool==""
							if not cast:app.cancel_aim()
			if b.spawn_cursor>=queue_size-1:
				# Let the real App clock submit the last events and battle outro, not show_reward().
				var prior_wave:int=b.wave
				var pstate: Array=[app.can_present_battle_result(),app.small_mode(),app.minimized_to_tray,app.modal_open, app.content_body.name if is_instance_valid(app.content_body) else "",app.get_window().mode,app.main_view.is_visible_in_tree(),app.arcade_hub_open]
				var submitted:bool=app.combat_step()
				if b.phase!="battle":
					t.observations.append({"app_step":submitted,"before":pstate,"mode":m.state.mode,"after_title":app.content_body.name if is_instance_valid(app.content_body) else "","wave_before":prior_wave,"wave_after":b.wave,"phase":b.phase,"outro":app.wave_outro_active(),"present":app.can_present_battle_result(),"modal":app.modal_open,"store_blocked":app.store.blocked,"paused":app.paused})
			else:
				m.tick()
				m.events.clear()
			if n>0 and not fired and b.phase=="battle" and not m.route_events.is_empty():
				var last:Dictionary=m.route_events[-1]
				if last.kind in marks.CUES and last.wave==b.wave+1 and int(last.tick)>=b.tick-1:
					app.main_view.refresh()
					await t.frames(3)
					if not marks.spots.is_empty():
						fired=true
						await t.shot("09-trigger")
						m.state.settings.reduced_motion=true
						await t.frames(2);await t.shot("09b-trigger-reduced")
						m.state.settings.reduced_motion=reduced_before
		if not native and b.phase in ["reward","prep"] and not app.wave_outro_active():
			# The dummy headless Window may not be presentable. Do not classify a model
			# transition as visual success; the native branch below is the evidence.
			t.observations.append({"wave_outro_visual":"not observable in dummy window","wave":b.wave})
		elif b.phase in ["reward","prep"]:
			t.verify(app.wave_outro_active() and not app.modal_open,"wave outro precedes any choice")
			if not app.wave_outro_active():return
			var cue_seen=false
			for frame in 270:
				if not app.wave_outro_active():break
				if is_instance_valid(app.wave_outro_chip):cue_seen=true
				await t.frames(1)
			t.verify(cue_seen,"real held-wave banner displayed before choices")
		while b.phase=="reward":
			if not app.modal_open:await t.click_control(app.main_view.start)
			await t.frames(3)
			var source=str(b.reward_queue[0].source)
			var options:Array=b.candidates.duplicate()
			var draft:=is_draft(t)
			var button_index=0
			if draft:
				var by_actor:Dictionary={}
				var own_count:=0
				var best:=-1
				for i in options.size():
					var info:Dictionary=m.route_info(options[i])
					t.verify(not info.is_empty() and not by_actor.has(info.get("actor","")),"distinct actual partner "+str(options[i]))
					if info.is_empty():return
					by_actor[info.actor]=true
					var own:bool=not active_ids(m,info.actor).is_empty()
					if own:own_count+=1
					var rank:=0 if not own else (5 if info.actor=="bigmouth" else (4 if options[i]=="mushroom_burst" else 2))
					if rank>best:best=rank;button_index=i
				var viable_live:bool=m.available_routes().any(func(opt):return not active_ids(m,str(m.route_info(opt).actor)).is_empty())
				t.verify(options.size() in [1,2,3] and (own_count>=1 or not viable_live) and options.size()-own_count<=1,"genuine usable cards; at most one recruit-only")
				t.verify(options==m.current_route_options() and app.reward_buttons.size()==options.size(),"buttons equal authoritative cached directions")
				for i in options.size():
					var btn=app.reward_buttons[i]
					t.verify(str(btn.name)=="EvolutionCard_"+str(options[i]) and can_see(t,btn),"visible route button "+str(options[i]))
				t.verify(app.modal_actions.find_child("ReworkCycle",true,false)==null,"no reroll control")
				if n==0:
					await t.create_timer(.75).timeout;await t.shot("06-choice")
					var later=app.modal_actions.find_child("EvolutionLater",true,false)
					t.verify(can_see(t,later),"defer/reopen via real controls")
					var count:int=m.selected_cards.size()
					await t.click_control(later)
					postponed=not app.modal_open and b.phase=="reward" and m.selected_cards.size()==count
					t.verify(postponed,"deferral keeps reward pending and makes no selection")
					m.state.settings.large_text=true
					m.state.settings.reduced_motion=true
					await t.click_control(app.main_view.start)
					await t.frames(4)
					t.verify(is_draft(t) and b.candidates==options and source==str(b.reward_queue[0].source),"reopened offer same source and order")
					await t.shot("06b-choice-960-reduced-large")
					first_id=str(options[button_index])
					picked_actor=str(m.route_info(first_id).actor)
				else:second_draft=true
			else:
				ordinary=true
				await t.shot("06c-supplies")
				t.verify(n!=0 and options.all(func(opt):return m.route_info(opt).is_empty()),"ordinary/economy not mixed with partner evolution")
				if not paid and active_ids(m,picked_actor).is_empty() and m.PANTRY in options:button_index=options.find(m.PANTRY)
				elif "repair" in options:button_index=options.find("repair")
			t.observations.append({"offer":options,"wave":b.wave,"source":source,"chosen":options[button_index],"draft":draft,"live":b.guardians.filter(func(g):return g.hp>0).map(func(g):return [g.actor,g.id,g.pad])})
			await t.create_timer(maxf(0.02, (app.reward_ready_at-Time.get_ticks_msec())/1000.0 + .04)).timeout
			await t.click_control(app.reward_buttons[button_index])
			if b.phase=="reward" and str(b.reward_queue[0].source)==source:
				t.verify(false,"real card click must advance pending source");return
			if n==0:
				m.state.settings.large_text=large_before
				m.state.settings.reduced_motion=reduced_before
			if b.phase=="prep":
				t.verify(m.selected_cards.filter(func(s):return s.source==source).size()==1 if draft else true,"one entry for this selected direction")
				var icons=app.main_view.route_icons.filter(func(x):return x.visible)
				t.verify(icons.size()==app.s4_menu.route_choices(b).size(),"one icon per actual choice")
				if not icons.is_empty():
					await t.click_control(icons[-1])
					t.verify(app.modal_open and is_instance_valid(app.content_body) and app.content_body.name=="RouteUpgradeModal","icon opens actual selected cards only")
					if m.chosen_routes.size()==2:await t.shot("07-two-choices")
					app.close_modal();await t.frames(3)
		if b.phase in ["victory","defeat"]:break
	if b.phase in ["defeat","victory"]:
		app.clear_wave_outro()
		app.show_result();await t.frames(5)
		var summary=app.content_body.find_child("ReworkSummary",true,false)
		t.verify(is_instance_valid(summary) and "寻宝" in summary.text,"settlement reports actual simulated rewards")
		await t.shot("10-outcome")
	t.verify(hunt,"treasure UI exercised");t.verify(fired,"actual combat effect shown")
	t.verify(cast,"equipped skill used via slot, aimed click and one shared use")
	t.verify(paid and feedback_target>=0,"4粮进化 exercised")
	if t10:t.verify(paid2,"second paid evolution through real button exercised")
	t.verify(postponed and ordinary and second_draft and m.chosen_routes.size()==2,"one W1 draft, ordinary intermission and later second route")
	t.observations.append({"G134_end":b.phase,"routes":m.chosen_routes.duplicate(),"first":first_id,"opening_food_after_deploy":first_spend,"trained":m.training_receipts.size(),"paid":m.paid})

