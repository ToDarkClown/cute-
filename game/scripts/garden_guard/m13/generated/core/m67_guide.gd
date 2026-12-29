extends "res://scripts/garden_guard/s5_field_guide.gd"
## Generated M13 runtime projection; source of truth: tests/m67_guide.gd
## No relocation in the G campaign. Old production / Q lesson IDs stay intact.
var inspected:bool=false
var warehouse_hold:Dictionary={}
var last_action:Array=[]

func try_skill_practice(previous_spawn:int)->bool:
	if app.model.read_lessons.has("skill.cast"):return false
	return super.try_skill_practice(previous_spawn)

func check_encounter()->bool:
	var b:Dictionary=app.model.state.battle
	if not warehouse_hold.is_empty():
		if is_same(warehouse_hold,b) and b.phase=="victory":return false
		if is_same(warehouse_hold,b) and app.guide_enabled("main") and b.phase=="battle":return true
		warehouse_hold={}
	if b.get("level")=="G001" and b.phase=="battle" and b.report.leaks.any(func(hit):return hit.amount>0) and b.hp>0 and not app.paused and not app.modal_open and encounter_allowed(b) and b.level not in app.model.state.profile.cleared and not app.model.read_lessons.has("warehouse"):
		warehouse_hold=b
		app.paused=true
		app.accumulator=0.
		app.refresh_active_views()
		return true
	return super.check_encounter()

func store_hint(leaked:bool)->Dictionary:
	var h:=Rules.hint("warehouse","world_point","有怪物闯进仓库了！漏怪会扣耐久，归零就会守护失败。" if leaked else "守得好！漏怪会扣仓库耐久，归零就会守护失败。")
	h.position=app.main_view.m1_warehouse_plate_center()-app.main_view.MAP_ORIGIN+Vector2(0,30)
	return h

func target_rect(h:Dictionary)->Rect2:
	if h.id=="warehouse":return point_rect(h.position,Vector2(62,55))
	return super.target_rect(h)

func guide_words(value:String)->String:
	if app.model.has_method("m12_active") and app.model.m12_active():
		return preload("res://scripts/garden_guard/campaign_player_words.gd").guardian_copy(value)
	return super.guide_words(value)

func layout_hint(value:String,large:bool,rect:Rect2,target:String)->void:
	# Use the below-first placement during the centre-screen coin award.
	if current=="warehouse" and app.model.state.battle.phase=="victory":
		target="guard"
	super.layout_hint(value,large,rect,target)

func present_encounter()->void:
	super.present_encounter()
	encounter_ok.text="知道了"

func fold()->void:
	if current.is_empty():return
	var key:=current
	app.model.read_lessons[key]=true
	if key=="warehouse" and not warehouse_hold.is_empty():
		warehouse_hold={}
		app.paused=false
		app.accumulator=0.
	if key=="skill.cast" and owns_skill_pause():
		practice_battle={}
		app.paused=false
		app.accumulator=0.
		clear()
	else:super.fold()
	last_action=action_stamp(app.model.state.battle)
	if app.campaign_host!=null:app.campaign_host.save_checkpoint()
	if key=="warehouse" and app.model.state.battle.phase=="victory":app.play_battle_result()

func action_stamp(b:Dictionary)->Array:
	var v=app.main_view
	return [b.id,b.wave,b.phase,b.food,b.guardians.size(),v.selected,v.m3_inspect_id,app.modal_open,is_instance_valid(v.guard_tip),b.get("spawn_cursor",0),b.get("kills",0),b.get("leaks",0),str(b.plots),str(b.tools),b.guardians.any(func(g):return g.hp<=0)]

func present(h:Dictionary,dt:float)->void:
	if not h.is_empty() and app.model.read_lessons.has(h.id):
		if visible:clear()
		return
	# A passive timeout must not write the same acknowledgement as a click.
	if current in DISCOVERIES or current.begins_with("skill."):hint_time=minf(hint_time,4.8)
	super.present(h,dt)
	if visible:
		# The original fade clock freezes without focus, including at alpha zero.
		modulate.a=1.
		close_button.text="知道了"
		close_button.position.x=bubble.size.x-86
		close_button.size.x=74
		skip_button.hide()

func opening_pad()->int:
	var m=app.model
	var best:=-1
	var score:=INF
	var path:Array=m.map_data().paths[0]
	for i in m.map_data().pads.size():
		if not m.placement_error("bigmouth",i).is_empty():continue
		var first:=Rules.contact(path,m.pad_position(i),m.guardian_stats({"actor":"bigmouth","pad":i}).radius)
		if absf(first-176)<score:score=absf(first-176);best=i
	return best


func encounter_allowed(b:Dictionary)->bool:
	return app.model.m67_active() and not garden and app.model.state.settings.tutorial and not app.guide_seen("skip.main") and app.model.is_balance_v2() and app.model.campaign.positions.has(b.get("level","")) and app.economy_dev==null and not app.save_failure and not app.store.blocked and app.editor_test_backup.is_empty() and not app.model.terminal_payment_pending

func finished(key:String)->bool:
	if key=="shift" or app.model.read_lessons.has(key):return true
	return super.finished(key)

func select_hint(b:Dictionary)->Dictionary:
	if not warehouse_hold.is_empty() and is_same(b,warehouse_hold) and not app.modal_open:
		if app.guide_enabled("main"):return store_hint(b.report.leaks.any(func(hit):return hit.amount>0))
		warehouse_hold={}
		if b.phase=="victory":app.play_battle_result()
	if not last_action.is_empty() and not owns_skill_pause():
		if last_action==action_stamp(b):return {}
		last_action=[]
	if app.guide_enabled("main") and not app.modal_open and not app.small_mode() and app.main_view.is_visible_in_tree() and b.phase=="prep" and b.level not in app.model.state.profile.cleared:
		if b.level=="G001" and b.report.leaks.any(func(hit):return hit.amount>0) and not finished("warehouse"):return store_hint(true)
		if not finished("fallen"):
			for g in b.guardians:
				if g.hp<=0:return Rules.hint("fallen","guard","守卫倒下了。招募新伙伴，点倒地位置替补。",g.pad)
		if is_instance_valid(app.main_view.guard_tip):
			# The card itself shows the price, branch and numeric hover preview.
			# Never place an outside acknowledgement over its action buttons.
			return {}
	# Foot-only inspection changes the view, not the board state in the
	# original tutorial's cached preparation stamp.
	if not inspected and b.level=="G002" and app.main_view.m3_inspect_id>=0:
		inspected=true
		last_prep_frame=-1
	return super.select_hint(b)

func preparation(b:Dictionary,selected:String)->Dictionary:
	var h:=super.preparation(b,selected)
	if h.get("id")=="M02" and b.level=="G001" and selected=="bigmouth":
		var i:=opening_pad()
		if i>=0:h.index=i;h.copy="把大嘴放在这里，等怪物走近再拦住它。"
	if h.get("id")=="recall":h.copy="右键守卫可撤回，按钮上会显示返粮数。"
	if h.get("id")=="plant":h.copy="右键空田选种播种。每波长一轮，成熟后左键收粮。"
	if h.get("id")=="talent.entry":h.copy="打开天赋树，双击可学天赋，花金币升级。"
	if b.phase=="prep" and selected.is_empty() and b.level not in app.model.state.profile.cleared:
		for actor in app.model.chosen_routes:
			if not finished("route.recruit") and not b.guardians.any(func(g):return g.hp>0 and g.actor==actor) and Rules.deployable(app.model,actor):
				return Rules.hint("route.recruit",actor,"这位伙伴已学会路线。招募后右键它，就能进化。")
		for g in b.guardians:
			if g.hp<=0 or app.model.route_for(g.id).is_empty():continue
			var tier:int=app.model.tier(g.id)
			if tier<2 and b.food>=app.model.PRICE and not finished("evolve"+str(tier)):
				return Rules.hint("evolve"+str(tier),"guard","右键守卫，再花4粮二次进化，强化同一路线。" if tier else "右键守卫，花4粮进化。悬停按钮查看效果。",g.pad)
	if b.level=="G001" and b.harvest_count>0 and b.wave==0 and b.plots[0]<0 and selected.is_empty() and not finished("plant"):
		return Rules.hint("plant","plot","右键空田选种播种。每波长一轮，成熟后左键收粮。",0)
	if b.level=="G002" and b.level not in app.model.state.profile.cleared and not b.guardians.is_empty() and selected.is_empty():
		if app.main_view.m3_inspect_id>=0:inspected=true
		if not inspected and not finished("range.foot") and h.get("id","") in ["recall","shift","M03","lanes",""]:
			for guard:Dictionary in b.guardians:
				if guard.hp>0:return Rules.hint("range.foot","guard","左键点守卫脚下，看它能打到哪。",guard.pad,"落地后位置固定；右键看属性，也可以撤回。")
	return h

func in_modal(b:Dictionary)->Dictionary:
	var h:=super.in_modal(b)
	if h.is_empty() and b.phase=="reward" and not finished("route.pick"):
		var row:=app.modal.find_child("RewardCardRow",true,false) as Control
		if row!=null:
			h=Rules.hint("route.pick","element","选择进化方向。每只伙伴分别花4粮升级。")
			h.element=row
	if h.get("id","")=="route.pick":
		h.copy="选一张卡，解锁这个伙伴的进化方向。"
		h.extra="整局共享方向，每只分别花 4 粮进化。"
	if h.get("id","")=="M07":h.copy="可以从这里再试一次。下一次把守卫部署在路旁。"
	return h
