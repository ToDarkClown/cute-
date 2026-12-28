extends "res://scripts/garden_guard/m14/generated/core/candidate_base.gd"

## Isolated shell: normal game controls, tutorial, result settlement and growth UI.
## Only travel between G packets and explicitly isolated checkpoint writes differ.
var campaign_host
var prior_tutorial:=true
var m67_plan:Dictionary={}
var m12_copy_pending:=false

func m12_project_copy()->void:
	m12_copy_pending=false
	if model==null or not model.m12_active():return
	var theme=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd")
	if is_instance_valid(root):theme.project_visible_copy(root)
	if is_instance_valid(companion_window):theme.project_visible_copy(companion_window)

func m12_queue_copy()->void:
	if model==null or not model.m12_active() or m12_copy_pending:return
	m12_copy_pending=true
	call_deferred("m12_project_copy")

func open_modal(title:String,body:String="")->Panel:
	if model!=null and model.m12_active():
		var theme=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd")
		title=theme.player_copy(title);body=theme.player_copy(body)
	var panel_:Panel=super.open_modal(title,body)
	m12_queue_copy()
	return panel_

func open_content_modal(title:String,dismiss:bool,width:float,fixed_height:float=0.0,journal:bool=false)->VBoxContainer:
	if model!=null and model.m12_active():title=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(title)
	var box:VBoxContainer=super.open_content_modal(title,dismiss,width,fixed_height,journal)
	m12_queue_copy()
	return box

func notify(message:String)->void:
	if model!=null and model.m12_active():message=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(message)
	super.notify(message)

func build_battle_result_content(body:VBoxContainer,b:Dictionary,won:bool,retry_number:int)->void:
	if model!=null and model.m12_active():load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").result_caption(self,body,b,won)
	super.build_battle_result_content(body,b,won,retry_number)
	preload("res://scripts/garden_guard/m14/result_view.gd").install(self,body,b)
	m12_queue_copy()


func confirm_aim(p:Vector2,target:int)->void:
	var used:bool=aim_tool=="whistle_focus"
	var count:int=model.active_skill_cast_count() if model.uses_grain_skills() else model.state.battle.commands_left
	super.confirm_aim(p,target)
	var committed:bool=model.active_skill_cast_count()>count if model.uses_grain_skills() else model.state.battle.commands_left<count
	if used and committed and guide_enabled("main"):
		guide_checkpoint("skill.cast")
		if campaign_host!=null:campaign_host.save_checkpoint()

func combat_step()->bool:
	if is_instance_valid(field_guide) and is_same(field_guide.warehouse_hold,model.state.battle) and guide_enabled("main"):
		paused=true
		return false
	var b:Dictionary=model.state.battle
	var hp:int=b.hp
	var advanced:=super.combat_step()
	# The encounter observer can be inactive between two rendered frames.
	# Stop an accelerated tick loop on the committed loss itself.
	if b.level=="G001" and b.phase=="battle" and b.hp<hp and not paused and field_guide.check_encounter():return false
	return advanced

func play_battle_result()->void:
	var b:Dictionary=model.state.battle
	if b.level=="G001" and b.phase=="victory" and guide_enabled("main") and not model.read_lessons.has("warehouse") and can_present_battle_result() and not wave_outro_active():
		field_guide.warehouse_hold=b
		return
	super.play_battle_result()

func create_field_guide() -> FieldGuide:
	if model!=null and model.has_method("m9_active") and model.call("m9_active"):return load("res://scripts/garden_guard/m14/generated/core/m9_guide.gd").new()
	return preload("res://scripts/garden_guard/m14/generated/core/m67_guide.gd").new()

func guide_open_profile(_created:bool)->void:
	prior_tutorial=model.state.settings.tutorial
	guide_flags=FieldGuide.Rules.resume(model.state.settings.get("s5_tutorials",[]))
	if model.state.settings.tutorial:
		guide_flags["new"]=true
		if "guide1.new" not in model.state.settings.s5_tutorials:model.state.settings.s5_tutorials.append("guide1.new")

func guide_mark(key:String)->void:
	super.guide_mark(key)
	if guide_seen(key) and ("guide1."+key) not in model.state.settings.s5_tutorials:
		model.state.settings.s5_tutorials.append("guide1."+key)

func commit(message:String="",sound_name:String="click",refresh_ui:bool=true)->bool:
	if not prior_tutorial and model.state.settings.tutorial:
		guide_flags.erase("skip.main")
		model.state.settings.s5_tutorials.erase("guide1.skip.main")
		guide_open_profile(false)
	prior_tutorial=model.state.settings.tutorial
	guide_observe()
	var ok:=super.commit(message,sound_name,refresh_ui)
	if ok and campaign_host!=null and not campaign_host.save_checkpoint():return false
	if ok:m12_queue_copy()
	return ok

func _enter_mission(assist:bool,level_id:String,modifier:String,elite:bool)->void:
	if level_id==model.m3_level_id():super._enter_mission(assist,level_id,modifier,elite);return
	if campaign_host==null or not model.available_level(level_id):notify("先守住上一关");return
	campaign_host.travel(level_id)

# M11 handbook uses its own installed bridge; no collection/progress writes.
func m11_handbook_open()->bool:
	return model!=null and model.has_method("m11_active") and model.m11_active() and not garden_idle() and not small_mode()

func show_codex()->void:
	if m11_handbook_open():
		show_m11_book_with_back(Callable())
		return
	super.show_codex()

func make_m11_talent_tree():
	# M11 only; the original tree owns all purchases and economy checks.
	return load("res://scripts/garden_guard/m14/generated/core/m11_talent_tree.gd").new()

func show_m11_book_with_back(back:Callable)->void:
	if m11_handbook_open():load("res://scripts/garden_guard/m14/generated/core/m11_codex_bridge.gd").open(self,back)

func mission_prompt(level_id:String="")->void:
	if level_id.is_empty() or level_id==model.m3_level_id():super.mission_prompt(level_id);return
	if not model.available_level(level_id) or not m67_plan.has(level_id):
		notify("先守住上一关");return
	var row:Dictionary=m67_plan[level_id]
	var body:VBoxContainer=s4_menu.page("出征 · "+level_id,false,false,488,true)
	s4_menu.info_card(body,str(row.title),str(row.region_title)+" · "+(str(load("res://scripts/garden_guard/m14/generated/core/m11_copy.gd").mission(model,level_id,row)) if m11_handbook_open() else str(row.intent)))
	s4_menu.menu_button(modal_actions,"返回",show_levels)
	var yes:Button=s4_menu.menu_button(modal_actions,"出征",start_configured_mission.bind(false,level_id,"",false))
	yes.theme_type_variation="JournalPrimaryAction"
	yes.name="CampaignLevel_"+level_id

func show_levels()->void:
	model.campaign.browsing=true
	campaign_view.show_levels()

## In M67 boss maps the battle's warning plaque has priority for its own
## top-center strip; achievements still use the existing toast and lifetime.
## Reserve its footprint before the first alert is triggered, so setup
## achievements and late/recalled notices cannot cover the alert text.
func layout_notice() -> void:
	super.layout_notice()
	if notice_priority!=1 or not is_instance_valid(toast_back) or not toast_back.visible:return
	if model==null or not model.m67_active() or small_mode() or modal_open or card_stage:return
	if not model.state.battle.get("mechanics",{}).has("boss"):return
	if not is_instance_valid(main_view) or not is_instance_valid(main_view.board) or not main_view.is_visible_in_tree():return
	var to_root:Transform2D=root.get_global_transform_with_canvas().affine_inverse()
	var field:Rect2=(to_root*main_view.board.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,main_view.board.size)).intersection(Rect2(Vector2.ZERO,root.size))
	if not field.has_area():return
	# Fallback matches the existing plaque before its node is installed.
	var wide:bool=model.state.settings.large_text
	var width:float=612.0 if wide else 586.0
	var reserved:=Rect2(492.0-width*0.5,64.0,width,84.0 if wide else 78.0)
	var plaque:Control=main_view.get("boss_alert")
	if is_instance_valid(plaque) and plaque.has_method("_banner_rect"):
		var local:Rect2=plaque.call("_banner_rect")
		reserved=to_root*plaque.get_global_transform_with_canvas()*local
	reserved=reserved.grow(8.0)
	var original:=Rect2(toast_back.position,toast_back.size)
	if not original.intersects(reserved):return
	var extent:Vector2=original.size
	var safe:Rect2=field.grow(-12.0)
	var left:=Vector2(safe.position.x,safe.position.y)
	var right:=Vector2(safe.end.x-extent.x,safe.position.y)
	var below:=Vector2(safe.get_center().x-extent.x*0.5,reserved.end.y+4.0)
	# Try a top corner first; if the achievement is wider, keep it centered
	# immediately beneath the reserved warning strip, not in the command dock.
	for pos:Vector2 in [left,right,below]:
		var candidate:=Rect2(pos.round(),extent)
		if safe.encloses(candidate) and not reserved.intersects(candidate):
			toast_back.position=candidate.position
			return
	# Very small/wide combinations can leave no upper fit. Move to a legal
	# bottom strip within the actual board without changing the toast content.
	var fallback:=Vector2(clampf(safe.get_center().x-extent.x*0.5,safe.position.x,maxf(safe.position.x,safe.end.x-extent.x)),maxf(reserved.end.y+4.0,safe.end.y-extent.y))
	toast_back.position=fallback.round()


## A prep can end with no living attacker and no grain (e.g. after shipping
## every mature crop). This is a genuine resource decision, not a defeat.
## Do not alter battle eligibility, grant food or auto-force a defeat.
var m67_resource_hint:=""
func _process(dt:float)->void:
	super._process(dt)
	refresh_m67_resource_hint()

func refresh_m67_resource_hint()->void:
	if model==null or not model.m67_active() or not is_instance_valid(main_view) or not is_instance_valid(main_view.hint):return
	var b:Dictionary=model.state.battle
	var next:=""
	if b.phase=="prep" and int(b.wave)>0 and not small_mode() and not card_stage and main_view.is_visible_in_tree() and not modal_open:
		if b.food<int(model.definition("bigmouth").cost) and not model.can_start():
			var ripe:=false;var growing:=false
			for i:int in b.plots.size():
				if model.mature(i):ripe=true
				elif b.plots[i]>=0:growing=true
			if ripe:
				next="缺乏可出战守卫\n先收成熟菜，再招募"
			elif model.HarvestWater.stock(model.state.profile)>0:
				next="缺守卫与粮，无法开战\n浇水后收菜，或重开本关" if growing else "缺守卫与粮，无法开战\n种菜并浇水，或重开本关"
			elif int(model.state.profile.coins)>=model.HarvestWater.PRICE:
				next="缺守卫与粮，无法开战\n重开本关，或商城水壶收菜"
			else:
				next="缺守卫与粮，无法开战\n点击「重新开始本关」"
	if m11_handbook_open() and not next.is_empty():
		next=load("res://scripts/garden_guard/m14/generated/core/m11_copy.gd").resource_hint(model,next)
	if not next.is_empty():
		if main_view.hint.text!=next:main_view.hint.text=next
	elif not m67_resource_hint.is_empty() and main_view.hint.text==m67_resource_hint:
		# Once the player recovers a defender or switches context, restore the
		# ordinary actual view hint; do not leave a permanent blocking label.
		main_view.refresh()
	m67_resource_hint=next

func result_coins(battle:Dictionary)->int:
	if battle.has("m14_reward_receipt"):return int(battle.m14_reward_receipt.get("applied",0))
	return super.result_coins(battle)
