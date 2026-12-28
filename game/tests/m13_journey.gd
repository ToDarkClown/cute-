extends "res://tests/m13_play.gd"
## GENERATED acceptance driver from m67_journey UI primitives, never a runtime dependency.
const M9GuideQA=preload("res://tests/m9_guide_probe.gd")
const Teaching=preload("res://scripts/garden_guard/s5_onboarding.gd")
var m9_course:=true
func write_report(complete:bool)->void:
	opening['checks']=observations.duplicate()
	super.write_report(complete)
func on_player_ready()->void:
	var m=app.model
	var id:String=m.m3_level_id()
	opening["wallet"]=m.state.profile.coins
	opening["cleared"]=m.state.profile.cleared.duplicate()
	verify(m.get_script().resource_path=="res://scripts/garden_guard/m13/generated/session.gd" and not m.m67_quick,"real live M13, not a predecessor grant")
	if option_("--journey=","")=="m13-resume":
		var snap:Dictionary=m.m67_slot.progress
		verify(id=="G004" and m.state.profile.cleared==snap.profile.cleared and m.state.profile.coins==snap.profile.coins,"real resume retains wallet/progress")
		verify(m.read_lessons.has("m11.talent.help.purchased") and m.read_lessons.has("m9.pay1") and m.read_lessons.has("m9.pay2"),"paid and learned through the preceding 3 actual wins")
		app.show_levels();await frames(5)
		var current:=app.modal.find_child("CampaignLevel_G004",true,false) as Button
		var locked:=app.modal.find_child("CampaignLevel_G005",true,false) as Button
		verify(is_instance_valid(current) and not current.disabled and is_instance_valid(locked) and locked.disabled,"G004 unlocked/G005 locked")
		await shot("m13-continued-selector");app.close_modal();await frames(4)
		var active_b:Dictionary=m.state.battle
		for idx in active_b.plots.size():
			if m.mature(idx):await click_control(app.main_view.plot_buttons[idx])
		for idx in 3:
			if active_b.food<2:break
			await recruit(app.main_view,m,"bigmouth")
		app.clear_notice()
		if not require_(not active_b.guardians.is_empty() and m.can_start(),"G004 real ordinary deployment"):return
		await click_control(app.main_view.start);await frames(5)
		if not require_(active_b.phase=="battle","G004 began normal combat before retry"):return
		await wait_for_ready(0)
		verify(active_b.phase in ["prep","defeat","victory"],"G004 real first wave resolved")
		opening["g004_combat"]={"phase":active_b.phase,"wave":active_b.wave,"hp":active_b.hp,"food":active_b.food}
		await shot("m13-g004-after-wave")
		var before:int=m.state.profile.coins
		await preload("res://tests/m10_guide_probe.gd").restart(self)
		verify(m.state.profile.coins==before and m.state.battle.level=="G004" and m.state.battle.wave==0,"native restart kept earlier settlement; zero old units")
		app.show_codex();await frames(5)
		verify(app.modal_open,"normal campaign handbook opened");await shot("m13-handbook");app.close_modal()
		await app.open_shop();await frames(6)
		verify(app.shop_open(),"real owned-cosmetics shop reachable");await shot("m13-shop")
		if app.shop_open():app.close_modal()
		for mode:String in ["garden","pet"]:
			app.switch_mode(mode);await frames(8)
			verify(m.state.mode==mode and is_instance_valid(app.companion_window),"actual companion mode "+mode)
			var image:Image=app.companion_window.get_texture().get_image()
			verify(image!=null and not image.is_empty() and image.save_png(report_path.get_base_dir().path_join("m13-"+mode+".png"))==OK,"companion viewport "+mode)
		app.switch_mode("main");await frames(6)
		app.open_arcade_hub();await frames(6)
		verify(is_instance_valid(app.arcade_hub) and app.arcade_hub.is_visible_in_tree(),"arcade hub reachable without purchase/wager")
		await shot("m13-arcade")
		var pea:Button=app.arcade_hub.find_child("Arcade_play_pea",true,false)
		verify(is_instance_valid(pea) and not pea.disabled,"seed catching card is available")
		if is_instance_valid(pea) and not pea.disabled:
			await click_control(pea);await frames(12)
			verify(app.desktop_view.activity_open(),"seed catching actually entered")
			if app.desktop_view.activity_open():app.desktop_view.exit_activity()
			await frames(8);verify(app.arcade_hub_open,"exit minigame returned to its real hub")
		app.close_arcade_hub();await frames(6)
		verify(m.state.mode=="main" and m.state.profile.coins==before,"returned from modes with unchanged wallet")
		opening["resumed"]=true
		save_checkpoint();write_report(failures.is_empty());quit(0 if failures.is_empty() else 1);return
	await course(m,app.main_view,m.state.battle)
func require_(ok:bool,why:String)->bool:
	verify(ok,why)
	if not ok:write_report(false);quit(1)
	return ok
func recruit(view,model,actor:String)->void:
	var pick:Dictionary=Teaching.recommend(model,actor,Teaching.lanes(model))
	if actor=="healer":pick=Teaching.recommend_healer(model)
	if model.m3_level_id()=="G001" and model.state.battle.guardians.is_empty():pick.pad=app.field_guide.opening_pad()
	var m10_open:bool=actor=="bigmouth" and app.field_guide.has_method("m10_first_bigmouth") and app.field_guide.m10_first_bigmouth(model.state.battle)
	if m10_open:pick.pad=app.field_guide.m10_opening_pad()
	if int(pick.pad)<0:return
	var card:Button
	for candidate in view.guard_buttons:
		if candidate.actor_id==actor:card=candidate
	if card==null:return
	await click_control(card)
	if m10_open:
		await frames(6)
		var g=app.field_guide
		var hint:Dictionary=g.preparation(model.state.battle,actor)
		var cell:int=model.m1_cell_at(model.pad_position(pick.pad))
		verify(cell==53,"M10 preferred valid first bigmouth cell")
		verify(hint.get("index",-1)==pick.pad and hint.get("id","")=="m10.opening","actual recommendation resolves required foot")
		var until:=Time.get_ticks_msec()+8000
		while Time.get_ticks_msec()<until and (g.current!="m10.opening" or not g.visible or not g.anchor.has_area()):
			await frames(4)
		verify(g.current=="m10.opening" and g.visible and g.anchor.has_area() and g.anchor==g.target_rect(hint),"visible actual coach and highlight share the recommended foot")
		opening["first_bigmouth"]={"cell":cell,"pad":pick.pad,"coach":g.current,"anchor":str(g.anchor),"visible":g.visible}
		await shot("m10-first-merge")
	if opening.has("read"):await acknowledge()
	if m10_open:verify(model.read_lessons.has("m10.opening"),"actual coach dismissal persisted before placement")
	await click_point(view.board.get_global_transform_with_canvas()*model.pad_position(pick.pad))
	if m10_open:
		verify(model.state.battle.guardians.any(func(u):return u.actor=="bigmouth" and u.pad==pick.pad),"native first bigmouth deployed at actual merge foot")
func wait_for_ready(start:int)->void:
	var v=app.main_view
	var m=app.model
	var until:=Time.get_ticks_msec()+40000
	while Time.get_ticks_msec()<until:
		var b:Dictionary=m.state.battle
		if b.phase=="victory" and app.modal_open and app.modal.find_child("ResultContinue",true,false)!=null:return
		if b.wave>start and b.phase=="prep" and not app.wave_outro_active() and not app.modal_open:return
		if app.field_guide.owns_encounter_pause():
			await click_control(app.field_guide.encounter_ok)
		elif app.field_guide.owns_skill_pause():
			await shot("aim")
			var target:Dictionary=m.quick_tool_target("whistle_focus",Vector2.INF)
			await preload("res://tests/m67_guide_probe.gd").key(self,KEY_Q)
			if not target.is_empty():await click_point(v.board.get_global_transform_with_canvas()*Vector2(target.point))
			verify(app.guide_seen("skill.cast"),"actual shot")
		elif app.field_guide.current=="warehouse":
			var hp:int=b.hp
			await acknowledge()
			verify(b.hp==hp and not app.paused,"no replay of warehouse hit")
		elif b.phase=="battle" and not app.paused and not app.modal_open:
			for j in 14:
				if not app.combat_step() or b.phase!="battle" or app.paused:break
		elif b.phase=="reward" and app.modal_open:
			var row:=app.modal.find_child("RewardCardRow",true,false) as Control
			if row:
				if opening.has("read"):await acknowledge()
				if m9_course and b.level=="G003":
					await M9GuideQA.pick(self,row)
					continue
				for button in row.find_children("*","Button",true,false):
					if button.is_visible_in_tree() and not button.disabled:
						await click_control(button);break
			elif not app.reward_buttons.is_empty():
				var choice=app.reward_buttons[0]
				for card in app.reward_buttons:
					if "粮" in card.accessibility_name and "立即" in card.accessibility_name:choice=card
				await click_control(choice)
		await frames(2)
func acknowledge()->void:
	await frames(6)
	var g=app.field_guide
	if not g.visible or g.current.is_empty() or not g.close_button.is_visible_in_tree():return
	var k:String=g.current
	if opening.has("read"):opening.read.append(k)
	verify(g.close_button.text=="知道了" and not g.skip_button.visible,"single button "+k)
	verify(g.modulate.a>.95,"readable prompt "+k)
	await shot("read-"+k)
	await click_control(g.close_button)
	verify(g.current!=k,"dismiss "+k)

func course(m,v,b:Dictionary)->void:
	opening.read=[]
	var id:String=b.level
	if not require_(m.state.settings.tutorial and app.guide_enabled("main") and id not in m.state.profile.cleared,"unskipped first play"):return
	app.clear_notice()
	await acknowledge()
	if id=="G004":
		app.show_levels();await frames(5)
		await shot("levels")
		for index in [3,5,14,29]:
			app.campaign_view.show_chapter(index)
			await frames(5)
			await shot("chapter-"+str(index))
			var key:="G%03d"%(index*10+1)
			var button:=app.modal.find_child("CampaignLevel_"+key,true,false) as Button
			verify(button!=null and button.disabled,"locked "+key)
		app.close_modal()
		if option_("--journey=","")!="extended":
			save_checkpoint();write_report(true);quit(0 if failures.is_empty() else 1);return
	if id=="G003":
		if m.has_method("m11_active") and m.m11_active():
			await preload("res://tests/m11_talent_native_probe.gd").run(self)
			if not require_(opening.get("m11_talent_provenance",{}).get("continued",false) and m.read_lessons.has("m11.talent.help.purchased"),"real G001/G002 continuation purchased first root talent"):return
		else:
			await click_control(v.get_node("TalentButton"))
			await frames(6)
			var tree=app.modal.find_child("TalentTree",true,false)
			await shot("talent")
			if tree!=null and not tree.first_inspection.is_empty():
				var cost:int=m.state.profile.coins
				var btn=tree.buttons[tree.first_inspection]
				await click_control(btn)
				var point:Vector2=btn.get_global_transform_with_canvas()*(btn.size*.5)
				for down in [true,false]:
					var ev:=InputEventMouseButton.new()
					ev.position=point;ev.global_position=point;ev.pressed=down;ev.double_click=down;ev.button_index=MOUSE_BUTTON_LEFT
					root.push_input(ev,true);await frames(2)
				opening.upgrade=cost-m.state.profile.coins
		app.close_modal();app.clear_notice()
		await acknowledge()
		await click_control(v.find_child("ActiveSkillsButton",true,false))
		await acknowledge()
		await click_control(app.modal.find_child("Equip_whistle_focus",true,false))
		await acknowledge()
		app.close_modal();app.clear_notice()
		if not require_("whistle_focus" in b.tools,"equipped"):return
	for wi in m.level().waves.size():
		if not require_(b.phase=="prep" and b.wave==wi,"real prep "+str(wi)):return
		app.clear_notice()
		await acknowledge()
		for i in b.plots.size():
			if m.mature(i):await click_control(v.plot_buttons[i]);app.clear_notice()
		await acknowledge()
		if wi==0 and b.plots[0]<0:
			var plot=v.plot_buttons[0]
			await click_point(plot.get_global_transform_with_canvas()*(plot.size*.5),MOUSE_BUTTON_RIGHT)
			await shot("seed")
			if app.modal_open:
				for btn in app.modal.find_children("*","Button",true,false):
					if btn.is_visible_in_tree() and not btn.disabled and "胡萝卜" in btn.text:
						await click_control(btn);break
				if app.modal_open:app.close_modal()
			if b.plots[0]<0:await click_control(plot)
			app.clear_notice()
			if id in ["G003","G004"] and b.plots[1]<0:
				var other=v.plot_buttons[1]
				await click_point(other.get_global_transform_with_canvas()*(other.size*.5),MOUSE_BUTTON_RIGHT)
				for btn in app.modal.find_children("*","Button",true,false):
					if btn.is_visible_in_tree() and not btn.disabled and "胡萝卜" in btn.text:
						await click_control(btn);break
				if app.modal_open:app.close_modal()
		if m9_course and id=="G003" and wi>0:
			# Crops really disappear on harvest. Sow every available bed again,
			# instead of relying on the opening seed stock or bonus resources.
			var planted:=0
			for i in b.plots.size():
				if b.plots[i]>=0:continue
				var before:int=b.plots[i]
				await click_control(v.plot_buttons[i])
				app.clear_notice()
				if b.plots[i]!=before:planted+=1
			M9GuideQA.book(self).get_or_add("crop_cycles",[]).append({"before_wave":wi+1,"replanted":planted,"food":b.food,"plots":b.plots.duplicate()})
		if id in ["G003","G004"] and wi>0:
			for actor in m.chosen_routes:
				if not b.guardians.any(func(g):return g.actor==actor):
					await recruit(v,m,actor)
					app.clear_notice()
					await acknowledge()
		for g in b.guardians:
			if g.hp<=0 or m.route_for(g.id).is_empty():continue
			await click_point(v.board.get_global_transform_with_canvas()*m.pad_position(g.pad),MOUSE_BUTTON_RIGHT)
			for j in 2:
				await acknowledge()
				if not is_instance_valid(v.guard_tip):break
				var buy=v.guard_tip.find_child("Train",true,false)
				if buy==null or buy.disabled:break
				await frames(20)
				var was:int=m.tier(g.id)
				var food:int=b.food
				var before_route:String=m.route_for(g.id)
				if m9_course and wi==1 and was>0:break # Separate paid stages by a real combat wave.
				await click_control(buy)
				if m9_course and id=="G003":await M9GuideQA.paid(self,g.id,food,was,before_route)
				await shot("paid-"+str(j))
				opening["tier"]=m.tier(g.id)
			v.close_guard_tip()
			break
		if id=="G004" and (opening.get("tier",0)>=2 or wi==2):
			await shot("extended-end")
			opening.remaining=b.food
			write_report(true);quit(0 if failures.is_empty() else 1);return
		if id=="G003" and wi>0:verify(opening.get("tier",0)>=1,"paid from actual card")
		var count:=4
		if id in ["G001","G003"] and wi==0:count=1
		if m9_course and id=="G003" and wi>0:
			# Purchase only tactically useful support, keep the next four-grain
			# goal in view; no artificial resources or mandatory army recipe.
			if wi==1:
				if b.food>=2:await recruit(v,m,"bigmouth")
				if b.food>=2 and not b.guardians.any(func(g):return g.hp>0 and g.actor=="healer"):await recruit(v,m,"healer")
				app.clear_notice()
				await acknowledge()
			# Reserve the actual harvest for E2 rather than spend it all every
			# wave. Once E2 is paid, use the remaining grain as needed.
			count=4 if opening.get("tier",0)>=2 else 0
		if id=="G004":count=2 if wi==0 else 0
		for i in count:
			if b.food<2+(2 if id=="G003" and wi==0 else 0):break
			await recruit(v,m,"bigmouth")
			app.clear_notice()
			await acknowledge()
			if id=="G002" and wi==0 and i==0 and not b.guardians.is_empty():
				var p:Vector2=v.board.get_global_transform_with_canvas()*m.pad_position(b.guardians[0].pad)
				await click_point(p);await acknowledge()
				await click_point(p,MOUSE_BUTTON_RIGHT);await shot("recall")
				if is_instance_valid(v.guard_tip):
					for btn in v.guard_tip.find_children("*","Button",true,false):
						if "撤回" in btn.text:
							var who:int=b.guardians[0].id
							await click_control(btn)
							if m9_course and is_instance_valid(btn) and btn.is_visible_in_tree() and btn.text=="确认撤回？":
								await click_control(btn)
								verify(m.unit(who).is_empty(),"deliberate confirmed M9 withdrawal")
							break
		if m9_course and id=="G003":
			M9GuideQA.book(self).get_or_add("lines",[]).append({"wave":wi+1,"food":b.food,"plots":b.plots.duplicate(),"units":b.guardians.map(func(g):return {"id":g.id,"actor":g.actor,"hp":g.hp,"tier":m.tier(g.id),"pad":g.pad})})
		await shot("prep-"+str(wi))
		await click_control(v.start)
		await wait_for_ready(wi)
		if m9_course and id=="G003":M9GuideQA.wave(self,wi)
		await shot("after-"+str(wi))
	if not require_(b.phase=="victory" and id in m.state.profile.cleared and b.id in m.state.profile.settled,"normal settlement"):return
	opening.settled_coins=m.state.profile.coins
	opening.flags=m.state.settings.s5_tutorials.duplicate()
	if m9_course and id=="G003":M9GuideQA.complete(self)
	await acknowledge()
	await click_control(app.modal.find_child("ResultContinue",true,false))
	var go:=app.modal.find_child("CampaignLevel_"+m.campaign.next_id(id),true,false) as Button
	if not require_(go!=null and not go.disabled,"next confirmation"):return
	await click_control(go)
