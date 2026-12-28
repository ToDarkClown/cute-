extends "res://scripts/garden_guard/s5_menus.gd"
## Generated M13 runtime projection; source of truth: tests/rework_ui_menu.gd
## Presentation adapter installed only by the isolated campaign launcher.

func guide()->void:
	super.guide()
	if not app.has_method("m11_handbook_open") or not app.m11_handbook_open() or app.small_mode() or app.garden_idle():return
	var entry:=menu_button(app.modal_actions,"伙伴与来客图鉴",app.show_m11_book_with_back.bind(_m11_back_to_guide))
	entry.name="M11HandbookReference"
	entry.tooltip_text="查看守卫、来客、首领和关卡机制"
	entry.accessibility_description=entry.tooltip_text

func _m11_back_to_guide()->void:
	guide()
	_report_focus.call_deferred(app.modal_actions.get_node_or_null("M11HandbookReference"))

func experimental() -> bool:
	return app.model.has_method("offer_info") and app.model.active()

func custom_detail(id: String) -> Dictionary:
	if not experimental(): return {}
	var item: Dictionary = app.model.offer_info(id)
	if item.is_empty():
		for old in app.model.selected_cards:
			if str(old.id) == id:
				item = old
				break
	return item

func info_card(parent:Container,title:String,description:String,icon:Texture2D=null,tint:Color=Color("fff9eb"),vertical_padding:int=12,detail_ink:Color=Color("665447"),journal_id:String="")->VBoxContainer:
	var m=app.model
	if parent.name=="GuideReview" and m.has_method("m11_active") and m.m11_active():
		var pair:Array=preload("res://scripts/garden_guard/m13/generated/core/m11_copy.gd").guide_card(title,description)
		title=pair[0];description=pair[1]
	if parent.name=="GuideReview" and m.has_method("m2_fixed_formation") and m.m2_fixed_formation():
		if title=="换位和撤回":
			title="上阵和撤回"
			description="备战时可在空草地招募，守卫可以相邻放。上阵后位置固定。想改变阵容，可右键查看撤回和返粮，再另行招募；进化花掉的粮不返还。"
		elif title=="第一场守护":
			description=description.replace("来路旁的草垫","空草地")
	return super.info_card(parent,title,description,icon,tint,vertical_padding,detail_ink,journal_id)

func _report_metrics(grid:GridContainer,title:String,report:Dictionary,metrics:Dictionary)->void:
	# Preserve historical reports opened from either launcher. A battle report
	# with landed fire damage owns its actual delta; never infer damage from casts.
	if metrics.has("seal_shield") and (report.has("m8_fire_impact_hp") or report.has("m8_fire_burn_hp") or (experimental() and app.model.m8_enabled and report==app.model.state.battle.get("report",{}))):
		var active_metrics:=metrics.duplicate()
		active_metrics.erase("seal_shield");active_metrics.erase("seal_absorbed")
		active_metrics["m8_fire_impact_hp"]="火萝卜直击实伤";active_metrics["m8_fire_burn_hp"]="地火和余烬实伤"
		super._report_metrics(grid,title,report,active_metrics)
	else:super._report_metrics(grid,title,report,metrics)

func talents(back:Callable=Callable(),back_label:String="返回挑战重打",initial:String="",read_only:bool=false)->void:
	if not experimental() or not app.model.m8_enabled:
		super.talents(back,back_label,initial,read_only);return
	if read_only and not app.small_mode():app.dismiss_resource_floats()
	var heading:String="天赋预览" if read_only else "萝卜天赋树"
	var dismiss:bool=not back.is_valid()
	var body:VBoxContainer=page(heading,false,dismiss) if app.small_mode() else app.open_content_modal(heading,dismiss,1192,660,true)
	var tree=(load("res://scripts/garden_guard/m13/generated/core/m11_talent_tree.gd").new() if app.model.has_method("m11_active") and app.model.m11_active() else preload("res://scripts/garden_guard/m13/generated/core/m8_talent_tree.gd").new())
	body.add_child(tree);tree.setup(app,initial,read_only)
	if back.is_valid():
		app.modal_back=back
		var btn:=menu_button(app.modal_actions,back_label,app.back_or_close_modal)
		btn.name="TalentReturn";_focus_talent_return.call_deferred(btn)

func preview(id: String, kind: String) -> Dictionary:
	if id=="thick_fog" and app.model.has_method("m11_active") and app.model.m11_active():
		var spec:=super.preview(id,kind)
		spec.change="薄雾减速提升至30%，不改变降雨减速。"
		spec.limit=""
		return spec
	if experimental() and app.model.m8_enabled and id in ["paper_shield","paper_range"]:
		var spec:=super.preview(id,kind)
		spec.title="火垄添薪" if id=="paper_shield" else "投火更远"
		spec.change="同路火区总长 +4 像素" if id=="paper_shield" else "火萝卜基础投掷距离 +30"
		spec.limit="所有火区长度加成合计最多 +16；不多算灼烧跳数。" if id=="paper_shield" else "实际射程含地形和进化，左键查看。"
		return spec
	var item := custom_detail(id)
	if item.is_empty():
		if experimental() and app.model.RouteUpgrades.CARDS.has(id):
			return super.preview(id, "form")
		return super.preview(id,kind)
	var actor := str(item.get("actor",""))
	var name_text := str(item.get("name",item.get("title",id)))
	var change := str(item.get("base",item.get("change","")))
	var up := str(item.get("up",""))
	var pantry := id=="rework_pantry"
	return {"title":name_text,"change":change,"limit":("进化后："+up) if not up.is_empty() else "",
		"tip":"立即获得 · 不占路线名额" if pantry else "本局同类都能用",
		"actor":actor,"icon":"supply_satchel" if actor.is_empty() else ""}

func chosen_reward_detail(id: String,kind:String)->Dictionary:
	if app.model.has_method("m11_active") and app.model.m11_active() and id in ["paper_shield","paper_range","thick_fog"]:
		var same:=preview(id,kind)
		return {"title":same.title,"effect":same.change,"tip":same.get("limit",""),"actor":same.actor,"icon":same.icon}
	var item := custom_detail(id)
	if item.is_empty():
		return super.chosen_reward_detail(id,"form" if experimental() and app.model.RouteUpgrades.CARDS.has(id) else kind)
	var detail := preview(id,kind)
	return {"title":detail.title,"effect":detail.change,"tip":detail.tip,"actor":detail.actor,"icon":detail.icon}

func route_choices(b: Dictionary)->Array:
	var result=super.route_choices(b)
	if not experimental(): return result
	for item in app.model.selected_cards:
		var source := str(item.get("source",""))
		if source.is_empty() or not result.any(func(a):return str(a.get("source",""))==source):
			result.append({"wave":int(item.get("wave",0)),"id":item.id,"source":source,
				"kind":"ordinary" if item.id=="rework_pantry" else "form"})
	result.sort_custom(func(a,c):return int(a.get("wave",0))<int(c.get("wave",0)))
	return result

const EvolutionFence := preload("res://scripts/garden_guard/m13/generated/core/rework_ui_tier_fence.gd")
var last_reveal_source := ""
const Vignette := preload("res://scripts/garden_guard/m13/generated/core/rework_evolution_vignette.gd")
# Only the free effect belongs on the front of the card. Paid effects remain in
# the guard's detail view, not advertised as if they had already happened.
const FRONT := {
	"bigmouth_bump":"医师治疗大嘴后，\n下一口撞向后排。",
	"bigmouth_cover":"每波拦怪时，替身旁的\n后排挡一次投壳。",
	"healer_relay":"治疗一名队友后，\n叶子再飞向附近的伤员。",
	"healer_leaf":"空闲时存一片急救叶，\n队友跌到三成半血时救急。",
	"longneck_pierce":"第四发穿过前排，\n再打中后面一只。",
	"longneck_snipe":"第四发瞄准施法的后援；\n仍可手动指定目标。",
	"fog_corridor":"三只怪扎堆时，\n在队伍前方留下两秒雾带。",
	"fog_runner":"不再喷群雾，改为拖住\n没被拦下的加速小怪。",
	"mushroom_burst":"优先炸大嘴拦住的怪；\n仍可手动指定目标。",
	"mushroom_mat":"普攻稍弱，但每次落地\n都会留下两秒减速菌毯。",
	"deepseek_rebound":"一球最多推开五只，\n每只推得稍近。",
	"deepseek_pool":"不再推怪，改在脚下\n留下三秒减速球印。",
	"claude_fold":"收拢纸阵，集中给\n一名队友套上更厚的盾。",
	"claude_trap":"不再套盾，纸带铺得更宽，\n能把小怪拖得更久。",
	"bell_duet":"只为两名队友打拍子，\n让他们更快出手。",
	"bell_watch":"铃声不再加速，\n改给缺盾的队友发盾。",
}

func reward()->void:
	var m=app.model
	var b:Dictionary=m.state.battle
	if not experimental() or b.get("phase","")!="reward" or b.get("reward_queue",[]).is_empty():
		super.reward()
		return
	if app.wave_outro_active():return
	var opts:Array=m.current_route_options()
	var source:=str(b.reward_queue[0].source)
	if opts.is_empty() or opts!=b.candidates or not opts.all(func(id):return not m.route_info(id).get("actor","").is_empty()):
		if m._live_projection():supply_menu(b,source)
		else:super.reward()
		return
	if app.modal_open and is_instance_valid(app.content_body) and app.content_body.name=="EvolutionDraft" and app.content_body.get_meta("source","")==source:return
	var width:=minf(930.0,maxf(550.0,opts.size()*284.0+48))
	var body:VBoxContainer=app.open_content_modal("选择进化方向" if m.has_method("m11_active") and m.m11_active() else "伙伴进化",false,width)
	body.name="EvolutionDraft"
	body.set_meta("source",source)
	# Keep the actual journal modal lifecycle and keyboard layer; dress only its content.
	var old_heading:Control=app.content_layout.get_child(0)
	old_heading.hide()
	app.content_layout.add_theme_constant_override("separation",10)
	app.active_box.add_theme_stylebox_override("panel",Kit.paper(Color("f8ecd6"),Color("ad855d"),16,2,6))
	app.content_scroll.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var dim=app.modal.get_child(0)
	if dim is ColorRect:dim.color=Color("243b35a4")
	var first_open:=source!=last_reveal_source
	var animate:=first_open and not bool(m.state.settings.get("reduced_motion",false))
	if first_open:app.audio.sound("s5_card_flip")
	last_reveal_source=source
	app.reward_ready_at=Time.get_ticks_msec()
	app.reward_focus=0
	app.reward_buttons=[]
	hero(body,int(b.wave))
	var row:=HBoxContainer.new()
	row.name="RewardCardRow"
	row.add_theme_constant_override("separation",12)
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	for i in opts.size():
		var id:=str(opts[i])
		var card:=evolution_card(row,id,i,animate,opts.size()==1)
		app.reward_buttons.append(card)
		card.focus_entered.connect(func():app.reward_focus=i)
		card.pressed.connect(select_evolution.bind(id,source))
	var hint:=draft_label(app.modal_actions,"点选卡片  /  数字键"+(" 1" if opts.size()==1 else " 1–%d"%opts.size())+"  ·  Esc 暂缓",14,Color("69553e"))
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var later=menu_button(app.modal_actions,"稍后再选",app.close_modal)
	later.name="EvolutionLater";later.size_flags_horizontal=Control.SIZE_SHRINK_END
	later.custom_minimum_size.x=132
	later.autowrap_mode=TextServer.AUTOWRAP_OFF
	var skip=menu_button(app.modal_actions,"放弃本次",select_evolution.bind("",source))
	skip.name="SkipEvolution";skip.size_flags_horizontal=Control.SIZE_SHRINK_END;skip.custom_minimum_size.x=132
	skip.autowrap_mode=TextServer.AUTOWRAP_OFF
	skip.tooltip_text="跳过这次选择，继续用原阵容守护。"
	app.request_save()
	app.queue_modal_fit()

func draft_label(par:Control,value:String,px:int,ink:Color,strong:bool=false)->Label:
	var label:=Label.new()
	label.text=value
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",px+(2 if app.model.state.settings.large_text else 0))
	label.add_theme_color_override("font_color",ink)
	if strong:
		var face:=Kit.font(app.ui_theme.default_font,.42)
		if face:label.add_theme_font_override("font",face)
	par.add_child(label)
	return label

func hero(body:VBoxContainer,wave:int)->void:
	var band:=PanelContainer.new()
	band.name="EvolutionBanner"
	var skin:=Kit.paper(Color("2b5348"),Color("c99f64"),10,2)
	skin.content_margin_left=17;skin.content_margin_right=17
	skin.content_margin_top=6;skin.content_margin_bottom=6
	band.add_theme_stylebox_override("panel",skin)
	body.add_child(band)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",15)
	band.add_child(row)
	var seal:=PanelContainer.new()
	seal.mouse_filter=Control.MOUSE_FILTER_IGNORE
	seal.custom_minimum_size=Vector2(38,38)
	seal.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	seal.add_theme_stylebox_override("panel",Kit.paper(Color("f8e0a1"),Color("bd9658"),20,2))
	row.add_child(seal)
	var emblem:=TextureRect.new()
	emblem.texture=Journal.texture("color/sprout")
	emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size=Vector2(23,23)
	emblem.mouse_filter=Control.MOUSE_FILTER_IGNORE
	seal.add_child(emblem)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",-3)
	row.add_child(col)
	draft_label(col,"守住了第 %d 波"%wave,13,Color("e1d2a6"))
	draft_label(col,"选择进化方向" if app.model.has_method("m11_active") and app.model.m11_active() else "伙伴进化",29,Color("fff3cf"),true)
	var rule:=draft_label(row,"免费选一个方向，本局同类守卫共享。\n备战时可逐只花粮进化。" if app.model.has_method("m11_active") and app.model.m11_active() else "选一个方向，全场同类立即学会。\n备战时可为单只守卫花粮进化。",16,Color("f6ebd3"))
	rule.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	rule.size_flags_vertical=Control.SIZE_SHRINK_CENTER

func evolution_card(row:HBoxContainer,id:String,i:int,animate:bool,single:bool)->Button:
	var m=app.model
	var data:Dictionary=m.route_info(id)
	var actor:=str(data.actor)
	var on_field:bool=m.state.battle.guardians.any(func(g):return g.actor==actor and g.hp>0)
	var actor_name:=str(m.definition(actor).name)
	var status:="已上阵" if on_field else "可招募 · %d粮"%int(m.definition(actor).cost)
	var line:=("选中即得："+str(data.base)+"\n4粮进化："+str(data.up)) if m.get("m8_enabled")==true else str(FRONT.get(id,data.base))
	var card:=Button.new()
	card.name="EvolutionCard_"+id
	card.clip_contents=true
	card.focus_mode=Control.FOCUS_ALL
	card.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	card.custom_minimum_size=Vector2(300 if single else 0,218)
	if not single:card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.accessibility_name="%d，%s，%s，%s。%s"%[i+1,actor_name,data.name,status,line]
	for state in ["normal","disabled","hover","pressed"]:
		var active:bool=state in ["hover","pressed"]
		var skin:=Kit.paper(Color("fff3d7") if active else Color("fffbf0"),Color("779462") if active else Color("c1a57c"),10,2 if active else 1,2)
		card.add_theme_stylebox_override(state,skin)
	card.add_theme_stylebox_override("focus",Journal.focus_ring(10))
	row.add_child(card)
	var margin:=MarginContainer.new()
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,10)
	var col:=VBoxContainer.new()
	col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation",3)
	margin.add_child(col)
	var top:=HBoxContainer.new()
	top.mouse_filter=Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation",5)
	col.add_child(top)
	draft_label(top,str(i+1),14,Color("806d55"))
	var who:=draft_label(top,actor_name,16,Color("50402f"),true)
	who.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	draft_label(top,status,13,Color("446244") if on_field else Color("7a5839"))
	var art:=Vignette.new()
	art.configure(app.art,actor,i,animate,m.has_method("m10_active") and m.m10_active())
	var shape_key:=id+":1"
	if m.has_method("m12_active") and m.m12_active() and load("res://tests/m12_form_view.gd").is_v2_key(shape_key):
		art.body_picture=load("res://tests/m12_form_view.gd").approved_portrait(shape_key)
		art.set_meta("m12_preview_form",shape_key)
	art.name="EvolutionVignette"
	col.add_child(art)
	var title:=draft_label(col,str(data.name),23,Color("3c3827"),true)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var desc:=draft_label(col,line,16,Color("544c3e"))
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	margin.minimum_size_changed.connect(func():
		card.custom_minimum_size.y=maxf(218,margin.get_combined_minimum_size().y+1))
	card.custom_minimum_size.y=maxf(218,margin.get_combined_minimum_size().y+1)
	return card

func supply_menu(b:Dictionary,source:String)->void:
	# Deliberately a small list, not another celebratory three-card ceremony.
	if app.modal_open and is_instance_valid(app.content_body) and app.content_body.name=="SupplyDraft" and app.content_body.get_meta("source","")==source:return
	var body:=page("田边补给 · 选一项",false,false,620)
	body.name="SupplyDraft"
	body.set_meta("source",source)
	app.reward_buttons=[]
	app.reward_focus=0
	app.reward_ready_at=Time.get_ticks_msec()
	for i in b.candidates.size():
		var id:=str(b.candidates[i])
		var info:=preview(id,str(b.get("reward_kind","ordinary")))
		var line:=str(info.get("change","")).replace("\n","；")
		var card:=menu_button(body,"",select_reward.bind(id,source))
		card.name="SupplyCard_"+id
		card.custom_minimum_size.y=54
		card.accessibility_name="%d，%s。%s"%[i+1,info.title,line]
		card.tooltip_text=str(info.get("limit",line))
		card.focus_entered.connect(func():app.reward_focus=i)
		app.reward_buttons.append(card)
		var inner:=MarginContainer.new()
		inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_child(inner)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["left","right"]:inner.add_theme_constant_override("margin_"+edge,14)
		for edge in ["top","bottom"]:inner.add_theme_constant_override("margin_"+edge,6)
		var row:=HBoxContainer.new()
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation",7)
		inner.add_child(row)
		draft_label(row,str(i+1),14,Color("796a54"))
		var pic:=TextureRect.new()
		pic.texture=result_texture(info)
		if not pic.texture:pic.texture=Journal.texture("color/house" if id=="repair" else "color/leaf")
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
		pic.custom_minimum_size.x=31
		row.add_child(pic)
		var title:=draft_label(row,str(info.title),17,Color("46472d"),true)
		title.custom_minimum_size.x=100
		var desc:=draft_label(row,line,15,Color("69533e"))
		desc.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		inner.minimum_size_changed.connect(func():card.custom_minimum_size.y=maxf(54,inner.get_combined_minimum_size().y+1))
	menu_button(app.modal_actions,"稍后选 · Esc",app.close_modal)
	menu_button(app.modal_actions,"放弃本次",select_reward.bind("",source))
	app.request_save()

func select_evolution(id:String,source:String)->void:
	var m=app.model
	var b:Dictionary=m.state.battle
	if not experimental() or b.get("phase","")!="reward" or b.get("reward_queue",[]).is_empty() or str(b.reward_queue[0].source)!=source:return
	var mark_guide:bool=app.guide_enabled("main") and not id.is_empty() and not app.guide_seen("route.pick")
	if id.is_empty():
		if not m.decline_balance_reward(source):return
	else:
		if not m.choose_upgrade(id,source):return
		app.main_view.emit_battle_feedback({"kind":"upgrade_selected","upgrade":id,"source":source})
	if mark_guide:app.guide_mark("route.pick")
	for card in app.reward_buttons:card.disabled=true
	var note:="" if not id.is_empty() else ("已放弃本次选方向" if m.has_method("m11_active") and m.m11_active() else "已跳过本次进化")
	if not app.commit(note,"order"):return
	app.close_modal()
	if not id.is_empty() and m.has_method("m11_active") and m.m11_active() and app.main_view.has_method("m11_show_direction"):
		app.main_view.m11_show_direction(id,source)
	if b.phase=="reward":reward()
	elif b.phase in ["victory","defeat"]:app.play_battle_result()

func guard_tip_extra(g:Dictionary,box:VBoxContainer,actions:HBoxContainer)->void:
	if not experimental(): return
	var m=app.model
	var rid: String=m.route_for(g.id)
	if m.has_method("m67_active") and m.m67_active():
		compact_card(g,rid,box,actions)
		return
	if rid.is_empty():return
	var route:Dictionary=m.route_info(rid)
	if route.is_empty():return
	if m.t10_growth:
		guard_tier_card(g,route,box,actions)
		return
	var trained:bool=m.is_trained(g.id)
	var title=text(box,str(route.get("name",""))+"  ·  "+("已进化" if trained else "方向已选"),16)
	title.add_theme_color_override("font_color",Kit.LEAF_DARK)
	text(box,str(route.get("base","")),14)
	var upgrade := str(route.get("up",""))
	if not upgrade.is_empty():
		text(box,("已生效：" if trained else "进化后：")+upgrade,14)
	var ticket:Array=m.quote(g.id)
	if trained or m.state.battle.phase!="prep" or ticket.is_empty():return
	var cost := int(m.PRICE)
	var left:=int(m.state.battle.food)-cost
	var buy=menu_button(actions,"%d粮进化" % cost,train_one.bind(ticket), "", left<0)
	buy.name="Train"
	buy.theme_type_variation="JournalPrimaryAction"
	buy.tooltip_text=("还差 %d 粮。"% -left) if left<0 else "只进化这一只；花后余 %d 粮。不回血，撤回不退粮。"%left

func compact_card(g:Dictionary,rid:String,box:VBoxContainer,actions:HBoxContainer)->void:
	var m=app.model
	var tier:int=m.tier(g.id)
	var title:Label=box.get_child(0)
	box.add_theme_constant_override("separation",3)
	title.text+="  ·  "+["基础","一进","二进"][tier]
	var tip:Control=box.get_parent()
	tip.custom_minimum_size.x=384 if m.state.settings.large_text else 342
	var r:Dictionary=m.route_info(rid) if not rid.is_empty() else {}
	var effect:String=str(app.main_view.guard_combat_description(g.actor,m.guardian_stats(g))).get_slice("\n",1)
	if not r.is_empty():
		title.text+="  "+str(r.name)
		effect=str([r.base,r.up,r.up2][tier])
	var line:=text(box,effect.get_slice("。",0),14)
	line.name="CurrentEffect"
	line.tooltip_text=effect
	line.clip_text=true
	line.autowrap_mode=TextServer.AUTOWRAP_OFF
	line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if r.is_empty() or tier>=2 or m.state.battle.phase!="prep":return
	var ticket:Array=m.quote(g.id)
	if ticket.is_empty():return
	var missing:int=m.PRICE-m.state.battle.food
	if m.get("m8_enabled")==true:
		var next_line:=text(box,("4粮进化：" if tier==0 else "4粮二进：")+str(r.up if tier==0 else r.up2).get_slice("。",0),14)
		next_line.name="M8EvolutionPreview"
		next_line.modulate=Color("476345") if missing<=0 else Color("8d593c")
		next_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var buy:Button=menu_button(actions,("4粮进化" if tier==0 else "4粮二次进化") if missing<=0 else "差%d粮"%missing,train_tier.bind(ticket,actions),"",missing>0)
	buy.name="Train"
	buy.tooltip_text=m.v5_evolution_quote_line(g,tier)+"\n"+str(r.up if tier==0 else r.up2)+"\n"+str(r.base)
	buy.accessibility_description=buy.tooltip_text

func train_one(ticket:Array)->void:
	if not experimental() or not app.model.train(ticket):return
	app.main_view.close_guard_tip()
	app.commit("","order")

# An offer belongs to one visible card. Refreshing it never spends food.
func guard_tier_card(g:Dictionary,r:Dictionary,box:VBoxContainer,actions:HBoxContainer)->void:
	var m=app.model
	var b:Dictionary=m.state.battle
	var tier:int=m.tier(g.id)
	var r2:bool=m.get("t10_r2_ui")==true
	var mark:=str(r.get("mark","芽"))
	var stage:=["方向已选","进化 I","进化 II · 已满级"]
	if r2:stage=["已学方向 · 尚未进化","一阶 · 已完成首次进化","二阶 · 已完成二次进化"]
	var head:=text(box,"%s  ·  %s"%[r.name,stage[clampi(tier,0,2)]],16)
	head.name="EvolutionStage"
	head.add_theme_color_override("font_color",Color("795018") if r2 and tier==2 else Kit.LEAF_DARK)
	var now:=text(box,str(r.base) if tier==0 else str(r.up2 if tier>=2 else r.up),14)
	now.name="CurrentEffect"
	var learn:=str(r.up2 if tier==1 else r.up)
	now.tooltip_text=str(r.base)+("\n"+str(r.up) if tier>=1 else "")+("\n"+str(r.up2) if tier>=2 else "")
	if tier>=2:
		if r2 and b.phase=="prep":
			# A true terminal state, not a callable purchase. Recall remains available.
			var done:=Button.new()
			done.name="EvolutionComplete";done.text="进化已满";done.disabled=true
			done.focus_mode=Control.FOCUS_NONE;done.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			done.add_theme_font_size_override("font_size",18 if m.state.settings.large_text else 16)
			done.add_theme_stylebox_override("disabled",Kit.paper(Color("efdbad"),Color("a07c4d"),9,1))
			done.add_theme_color_override("font_disabled_color",Color("725332"))
			done.tooltip_text="本只守卫已完成二次进化，不再消耗备粮。"
			actions.add_child(done)
		return
	var cost:int=m.PRICE
	var left:int=int(b.food)-cost
	var title:="%s → %s I" % [mark,mark] if tier==0 else "%s I → %s II" % [mark,mark]
	var price:=title+"  ·  %d粮"%cost
	if left>=0:price+="  ·  花后余%d粮"%left
	else:price+="  ·  还差%d粮"%-left
	if m.has_method("v5_evolution_quote_line"):
		var delta:String=m.v5_evolution_quote_line(g,tier)
		if not delta.is_empty(): price+="\n"+delta
	var label:=text(box,price,15)
	label.name="EvolutionQuote"
	label.add_theme_color_override("font_color",Color("446746") if left>=0 else Color("9c4e39"))
	var change:=text(box,("一进：" if tier==0 else "二进：")+learn,14)
	change.name="NextEffect"
	if b.phase!="prep":return
	if left<0:
		var harvest:=text(box,next_harvest_hint(m),14)
		harvest.name="NextHarvest"
	var ticket:Array=m.quote(g.id)
	if ticket.is_empty():return
	var title_button:="4粮二次进化" if r2 and tier==1 else "4粮进化"
	var buy:Button=menu_button(actions,title_button,train_tier.bind(ticket,actions),"",left<0)
	buy.name="Train"
	buy.theme_type_variation="JournalPrimaryAction"
	if r2 and tier==1:
		# The second purchase gets a warm lacquer seal, distinct from the first leaf-green step.
		for state in ["normal","hover","pressed","disabled"]:
			var paper:=Color("e6d7bb") if state=="disabled" else (Color("edc277") if state=="hover" else Color("e5b461"))
			buy.add_theme_stylebox_override(state,Kit.paper(paper,Color("986c39"),8,2))
		for ink in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]:
			buy.add_theme_color_override(ink,Color("5e4129"))
	buy.tooltip_text=price+"。"+learn

func next_harvest_hint(m)->String:
	var b:Dictionary=m.state.battle
	var best:=-1
	var shortest:=100000
	for i in b.plots.size():
		if int(b.plots[i])<0:continue
		var need:=maxi(0,int(m.crop(b.plot_crops[i]).main_waves)-int(b.plots[i]))
		if need<shortest:shortest=need;best=i
	if best<0:return "田里还没种菜。"
	var crop:=str(m.crop_name(b.plot_crops[best]))
	var available_waves:int=m.level().waves.size()-int(b.wave)-1
	if shortest>available_waves:return "这块"+crop+"赶不上决战前收成。"
	if shortest==0:return "%s已熟，现可收%d粮。"%[crop,int(m.plot_harvest_food(best))]
	return "最近收成：%s还要%d波。"%[crop,shortest]

func train_tier(ticket:Array,actions:HBoxContainer)->void:
	if not is_instance_valid(actions):return
	var button:=actions.get_node_or_null("Train") as Button
	if not experimental() or not app.model.t10_growth or not is_instance_valid(button) or button.disabled:return
	var m=app.model
	var tip=app.main_view.guard_tip
	if not is_instance_valid(tip) or not tip.is_ancestor_of(button) or not button.is_visible_in_tree():return
	var g:Dictionary=m.unit(int(ticket[2]))
	if g.is_empty():return
	var hit:=Rect2(button.get_global_transform_with_canvas()*Vector2.ZERO,Vector2.ZERO)
	hit=hit.expand(button.get_global_transform_with_canvas()*button.size).grow(8.0)
	button.disabled=true
	button.release_focus()
	if not m.train(ticket):
		if m.state.battle.phase=="prep":guardian(g)
		return
	var m8_card_rect:Rect2=tip.get_rect()
	var fence:=EvolutionFence.new()
	fence.prior_button=hit
	app.add_child(fence)
	app.main_view.close_guard_tip()
	if not app.commit("","order"):return
	if m.get("m8_fx")==true and app.main_view.has_method("show_m8_receipt"):
		app.main_view.show_m8_receipt(m8_card_rect,m.route_for(g.id),m.tier(g.id))
	if m.state.battle.phase=="prep" and not app.modal_open and not m.unit(g.id).is_empty():guardian(g)

func guardian(g:Dictionary)->void:
	if app.model.has_method("m9_active") and app.model.m9_active():
		var card:=preload("res://scripts/garden_guard/m13/generated/core/m9_guard_card.gd").new()
		card.build(self,g)
		return
	super.guardian(g)
	var view=app.main_view
	if not view.has_method("m2_enabled") or not view.m2_enabled() or not is_instance_valid(view.guard_tip):return
	var tip:Control=view.guard_tip
	tip.set_meta("m2_guard_id",int(g.id))
	var original:Callable=view.guard_tip_update
	var update:=func():
		original.call()
		if is_instance_valid(tip) and is_instance_valid(view.guard_tip) and view.guard_tip==tip:
			if app.model.has_method("m67_active") and app.model.m67_active():
				var stats:Label=tip.get_child(0).get_child(1)
				stats.text=stats.text.replace("\n","   ").replace("    ","  ").replace("每 ","").replace(" 秒","秒")
			view.m2_get_hud().fit_card(view,g,tip)
	view.guard_tip_update=update
	update.call()
