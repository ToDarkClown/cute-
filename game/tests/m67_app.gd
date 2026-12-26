extends "res://scripts/garden_guard/app.gd"
## Isolated shell: normal game controls, tutorial, result settlement and growth UI.
## Only travel between G packets and explicitly isolated checkpoint writes differ.
var campaign_host
var m67_page:=0
var m67_region:=0
var m67_plan:Dictionary={}

func create_field_guide() -> FieldGuide:
	return preload("res://tests/m67_guide.gd").new()

func guide_open_profile(_created:bool)->void:
	guide_flags=FieldGuide.Rules.resume(model.state.settings.get("s5_tutorials",[]))
	if model.state.settings.tutorial:
		guide_flags["new"]=true
		if "guide1.new" not in model.state.settings.s5_tutorials:model.state.settings.s5_tutorials.append("guide1.new")

func guide_mark(key:String)->void:
	super.guide_mark(key)
	if guide_seen(key) and ("guide1."+key) not in model.state.settings.s5_tutorials:
		model.state.settings.s5_tutorials.append("guide1."+key)

func commit(message:String="",sound_name:String="click",refresh_ui:bool=true)->bool:
	guide_observe()
	var ok:=super.commit(message,sound_name,refresh_ui)
	if ok and campaign_host!=null:campaign_host.save_checkpoint()
	return ok

func _enter_mission(assist:bool,level_id:String,modifier:String,elite:bool)->void:
	if level_id==model.m3_level_id():super._enter_mission(assist,level_id,modifier,elite);return
	if campaign_host==null or not model.available_level(level_id):notify("先守住上一关");return
	campaign_host.travel(level_id)

func mission_prompt(level_id:String="")->void:
	if level_id.is_empty() or level_id==model.m3_level_id():super.mission_prompt(level_id);return
	if not model.available_level(level_id) or not m67_plan.has(level_id):
		notify("先守住上一关");return
	var row:Dictionary=m67_plan[level_id]
	var body:VBoxContainer=s4_menu.page("出征 · "+level_id,false,false,488,true)
	s4_menu.info_card(body,str(row.title),str(row.region_title)+" · "+str(row.intent))
	s4_menu.menu_button(modal_actions,"返回",show_levels)
	var yes:Button=s4_menu.menu_button(modal_actions,"出征",start_configured_mission.bind(false,level_id,"",false))
	yes.theme_type_variation="JournalPrimaryAction"
	yes.name="CampaignLevel_"+level_id

func show_levels()->void:
	if m67_plan.is_empty():
		var p:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_plan.json"))
		if p is Dictionary:m67_plan=p.maps
	if m67_plan.is_empty():return
	m67_page=clampi((int(model.m3_level_id().substr(1))-1)/10,0,29)
	m67_show_page(m67_page)

func m67_show_page(page:int)->void:
	m67_page=clampi(page,0,29)
	var body:VBoxContainer=s4_menu.page("新版主线 · M6/M7",false,false,626,true)
	s4_menu.text(body,"隔离进度 · 钱包、天赋及寻宝均独立",14)
	var details:Dictionary=model.held_candidate
	var packaged:Dictionary=model.effective_snap
	s4_menu.text(body,"当前：%s · %s · %s · 来源 %s"%[model.m3_level_id(),str(details.candidate_id),str(details.brief.get("region_title","")),str(details.brief.get("reference",""))],13)
	s4_menu.text(body,"规则 M6/M7 · 怪潮 "+str(details.versions.get("m67_waves",details.wave.get("revision","当前版本")))+" · "+str(packaged.effective_id).left(10),12)
	var region:=OptionButton.new()
	region.name="RegionFilter"
	var names:=["全部区域","春芽萝卜田","盛夏溪谷","金秋丰收镇","萤火幽林","冬雪山谷","远古萝卜之森"]
	for i in names.size():region.add_item(names[i],i)
	region.select(m67_region)
	region.item_selected.connect(func(index:int):m67_region=index; m67_show_page(0))
	body.add_child(region)
	var pages:Array=[]
	for i in 30:
		if m67_region==0 or int(m67_plan["G%03d"%(i*10+1)].region_no)==m67_region or int(m67_plan["G%03d"%(i*10+6)].region_no)==m67_region:pages.append(i)
	if m67_page not in pages:m67_page=pages.front()
	var chooser:=OptionButton.new()
	for i:int in pages:chooser.add_item("%03d–%03d"%[i*10+1,i*10+10],i)
	chooser.select(pages.find(m67_page))
	chooser.item_selected.connect(func(index:int):m67_show_page(pages[index]))
	body.add_child(chooser)
	var start:=m67_page*10+1
	var done:Array=model.state.profile.cleared
	for i in range(start,start+10):
		var gid:="G%03d"%i
		if not m67_plan.has(gid):continue
		var row:Dictionary=m67_plan[gid]
		if m67_region>0 and int(row.region_no)!=m67_region:continue
		if i==start or i==start+5:s4_menu.text(body,str(row.region_title),14)
		var btn:Button=s4_menu.menu_button(body,str(row.title)+"  "+("✓" if gid in done else ""),mission_prompt.bind(gid))
		btn.name="CampaignLevel_"+gid
		btn.disabled=not model.available_level(gid)
	s4_menu.menu_button(modal_actions,"回战场",close_modal)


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
	if not next.is_empty():
		if main_view.hint.text!=next:main_view.hint.text=next
	elif not m67_resource_hint.is_empty() and main_view.hint.text==m67_resource_hint:
		# Once the player recovers a defender or switches context, restore the
		# ordinary actual view hint; do not leave a permanent blocking label.
		main_view.refresh()
	m67_resource_hint=next
