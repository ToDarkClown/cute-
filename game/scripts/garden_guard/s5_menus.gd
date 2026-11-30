extends "res://scripts/garden_guard/s4_menus.gd"
const TalentTree=preload("res://scripts/garden_guard/s5_talent_tree.gd")
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const Registry=preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const CardCollection=preload("res://scripts/garden_guard/s5_card_collection.gd")
const DexBook=preload("res://scripts/garden_guard/s5_card_dex_book.gd")
const Garden=preload("res://scripts/garden_guard/s5_garden.gd")
const FruitResult=preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")
const RewardText=preload("res://scripts/garden_guard/s5_reward_text.gd")
const DECOR_POSITIONS := {"A": "左边", "B": "中间", "C": "右边"}
const WISH_REWARDS := {"photo": "照片", "hanging": "挂饰", "theme": "小院配色"}
const FEATURE_TINT := Color("edf1dd")
const QUIET_TINT := Color("faf2e5")
class BurrowGlyph extends Control:
	func _draw() -> void:
		var ink := Color("8e6d4d")
		draw_line(Vector2(2,13),Vector2(14,13),ink,1.4,true)
		draw_arc(Vector2(8,14),4,PI,TAU,10,ink,1.3,true)
		draw_line(Vector2(8,3),Vector2(8,8),ink,1.4,true)
		draw_polyline(PackedVector2Array([Vector2(5,6),Vector2(8,9),Vector2(11,6)]),ink,1.4,true)

class MenuChoice extends Button:
	var controller: Node
	func _make_custom_tooltip(for_text: String) -> Object:
		return controller.tooltip_style.content_for(self, for_text)
const CompanionToy = preload("res://scripts/garden_guard/s5_companion_toy.gd")
var recipe_selected="leaf_roll"
var garden_section="种植"
var tool_slot_selected=0
func page(title: String, _camp: bool = false, dismiss: bool = true, width: float = 680) -> VBoxContainer:
	if app.small_mode():return app.open_companion_menu(title,dismiss,600)
	return app.open_content_modal(title,dismiss,width)

func card_grid(body: VBoxContainer, columns: int, keep_compact_columns: bool = false) -> GridContainer:
	var grid=GridContainer.new()
	grid.columns=1 if app.small_mode() and not keep_compact_columns else columns
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	return grid

func card_section(body: VBoxContainer, title: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 8)
	body.add_child(section)
	var heading := text(section, title, 19)
	heading.add_theme_color_override("font_color", Color("52603d"))
	section.add_child(HSeparator.new())
	return section

func info_card(parent: Container, title: String, description: String, icon: Texture2D = null, tint: Color = Color("fff9eb"), vertical_padding: int = 12) -> VBoxContainer:
	var surface=PanelContainer.new()
	surface.set_meta("menu_card",true)
	surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style=StyleBoxFlat.new()
	style.bg_color=tint
	style.border_color=Color("d8b895")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	for edge in [SIDE_LEFT, SIDE_RIGHT]:style.set_content_margin(edge,12)
	for edge in [SIDE_TOP, SIDE_BOTTOM]:style.set_content_margin(edge,vertical_padding)
	surface.add_theme_stylebox_override("panel",style)
	parent.add_child(surface)
	var content=VBoxContainer.new()
	content.add_theme_constant_override("separation",7)
	surface.add_child(content)
	var heading=HBoxContainer.new()
	heading.add_theme_constant_override("separation",8)
	content.add_child(heading)
	if icon!=null:
		var image=TextureRect.new()
		image.texture=icon
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size=Vector2(36,36)
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		heading.add_child(image)
	var label=app.label(heading,title,Vector2.ZERO,19)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if not description.is_empty():
		var detail := text(content,description,15)
		detail.add_theme_color_override("font_color", Color("665447"))
		detail.size_flags_vertical=Control.SIZE_EXPAND_FILL
	return content

func wave_details() -> void:
	var m=app.model
	var queue: Array=m.wave_queue()
	if queue.is_empty():return
	var lane_count: int=m.map_data().paths.size()
	var lanes: Array[Dictionary]=[]
	for i in range(lane_count):lanes.append({})
	for spawn in queue:
		var elite: bool=spawn.get("elite",false)
		var bonus: int=spawn.get("armor_bonus",0)
		var key: String=spawn.enemy+("|elite" if elite else "")+"|armor%d" % bonus
		var throw_armor: int=spawn.get("throw_armor",0)
		if spawn.has("throw_damage"):key+="|throw%d:%d" % [spawn.throw_damage,throw_armor]
		var groups: Dictionary=lanes[spawn.lane]
		if not groups.has(key):groups[key]={"enemy":spawn.enemy,"elite":elite,"count":0,"armor_bonus":bonus,"throw_damage":spawn.get("throw_damage",0),"throw_armor":throw_armor}
		groups[key].count+=1
	var body=page("第 %d/%d 波 · %d 只" % [m.state.battle.wave+1,m.level().waves.size(),queue.size()],false,true,1080 if lane_count>3 else 940 if lane_count==3 else 750)
	# The timeline and enemy labels impose a minimum column width at large sizes.
	var grid=card_grid(body,2)
	for lane in range(lane_count):
		var section:=VBoxContainer.new()
		section.name="Lane%d" % (lane+1)
		section.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		section.add_theme_constant_override("separation",8)
		grid.add_child(section)
		var total:=0
		for group in lanes[lane].values():total+=group.count
		var title: String=["上路入口","下路入口"][lane] if lane_count==2 else "入口 %d" % (lane+1)
		var first=INF;var times=[];var children=0
		for spawn in queue:
			if spawn.lane==lane:
				first=minf(first,spawn.at_tick*.05);times.append("%.2fs %s%s" % [spawn.at_tick*.05,m.definition(spawn.enemy,false).name,throw_label(spawn.get("throw_damage",0)) if spawn.has("throw_damage") else " · 精英" if spawn.get("elite",false) else ""])
				if spawn.enemy=="sprout_slime":children+=2
		var hint="首怪 %.2f秒 · 分裂后额外最多%d只\n%s" % [first,children,"\n".join(times)] if total>0 else "本波无来客"
		info_card(section,title+"　%d 只" % total,hint if m.is_balance_v2() else "",null,Color("e9ecd5"))
		for group in lanes[lane].values():
			var enemy: Dictionary=m.definition(group.enemy,false).duplicate(true)
			enemy.armor=int(enemy.get("armor",0))+group.armor_bonus
			if group.throw_armor>0:enemy.physical_resist_pct+=group.throw_armor
			var name: String=enemy.name+(" · 披甲" if group.armor_bonus>0 or group.throw_armor>0 else "")+(" · 精英" if group.elite else "")+throw_label(group.throw_damage)
			var card=info_card(section,name,"",app.art.portrait(enemy.actor),Color("f7e7cc") if group.elite else Color("fff9eb"))
			card.get_parent().add_to_group("wave_enemy_cards")
			var heading: HBoxContainer=card.get_child(0)
			if enemy.get("physical_resist_pct",0)>0 if m.is_balance_v2() else enemy.armor>0:
				app.picture(heading.get_child(0),"armor_icon",Rect2(22,22,14,14))
			var count: Label=app.label(heading,"× %d" % group.count,Vector2.ZERO,16)
			count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			wave_stats(card,enemy,group.elite)
			if group.enemy==m.Balance.SHELL_THROWER:
				app.s4_menu.text(card,"蓄力 1.2 秒 · 飞行 0.5 秒 · 投出后走动冷却 2 秒",14)
			elif group.throw_damage>0:
				app.s4_menu.text(card,"入口两格内锁定最近的后排，蓄力 1.2 秒。拦截或击倒可打断。",14)

func throw_label(damage: int) -> String:
	return " · 远投 %d 物理" % damage if damage>0 else ""

func wave_stats(card: VBoxContainer, enemy: Dictionary, elite: bool) -> void:
	if app.model.is_balance_v2():
		var m=app.model;var hp=ceili(enemy.hp*m.state.battle.hp_multiplier*(1.6 if elite else 1.0))
		var stats: Label
		if enemy.id==m.Balance.SHELL_THROWER:
			stats=text(card,"生命 %d · 物抗%d%% / 术抗%d%%\n移速 %d · 漏怪 %d" % [hp,enemy.physical_resist_pct,enemy.arcane_resist_pct,enemy.speed,enemy.leak],14)
		else:
			stats=text(card,"生命 %d · 物抗%d%% / 术抗%d%%\n攻击%d物理 / %.2f秒 · 移速%d · 漏怪%d" % [hp,enemy.physical_resist_pct,enemy.arcane_resist_pct,ceili(enemy.damage*(1.2 if elite else 1.0)),enemy.interval_ticks*.05,enemy.speed,enemy.leak+(1 if elite else 0)],14)
		stats.name = "WaveCombatStats"
		text(card,enemy.skill,14)
		text(card,"应对："+enemy.counter,14)
		return
	var m=app.model
	var row := HBoxContainer.new()
	row.name="WaveStats"
	row.add_theme_constant_override("separation",8)
	card.add_child(row)
	var hp := ceili(enemy.hp*m.state.battle.get("hp_multiplier",1.0)*(1.5 if elite else 1.0))
	wave_stat(row,"heart_icon",str(hp),"生命 %d" % hp)
	var armor: int=enemy.get("armor",0)
	wave_stat(row,"armor_icon",str(armor),"护甲 %d：每次受到伤害减少 %d 点，至少受到 1 点伤害。" % [armor,armor])
	if enemy.get("can_split",false):
		wave_stat(row,"sprout_icon","×2","被击退后分裂成 2 只小花苞团子")
	elif enemy.has("heal"):
		wave_stat(row,"heal_icon","+%d" % enemy.heal,"每次治疗最多 %d 名同伴，每名回复 %d 点生命" % [enemy.heal_targets,enemy.heal])
	elif enemy.has("burrow_speed"):
		wave_stat(row,"","1","钻地 1 次。钻地时无法被普通攻击选中")
	elif enemy.has("charge_speed"):
		wave_stat(row,"rapid_icon",str(enemy.charge_speed),"卷球冲刺速度 %d 像素/秒" % enemy.charge_speed)
	if elite:wave_stat(row,"s4_elite_badge","+1","精英抵达基地时额外造成 1 点伤害")

func wave_stat(row: HBoxContainer, alias: String, value: String, hint: String) -> void:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation",3)
	cell.mouse_filter=Control.MOUSE_FILTER_PASS
	cell.tooltip_text=hint
	cell.accessibility_name=hint
	row.add_child(cell)
	var glyph: Control
	if alias.is_empty():
		glyph=BurrowGlyph.new()
	else:
		var icon := TextureRect.new()
		icon.texture=app.art.texture(alias)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph=icon
	glyph.custom_minimum_size=Vector2(16,18)
	glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cell.add_child(glyph)
	app.label(cell,value,Vector2.ZERO,14)

func text(body: VBoxContainer, value: String, font_size: int = 16) -> Label:
	return super.text(body,value,maxi(17,font_size) if app.small_mode() else font_size)
func choice(body: VBoxContainer, title: String, action: Callable, alias: String = "", disabled: bool = false) -> Button:
	return menu_button(body,title,action,alias,disabled)
func menu_button(parent: Container, title: String, action: Callable, alias: String = "", disabled: bool = false) -> Button:
	var btn=MenuChoice.new();btn.controller=app;btn.text=title;btn.custom_minimum_size.y=38;btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL;btn.add_theme_font_size_override("font_size",16+(2 if app.model.state.settings.large_text else 0));btn.disabled=disabled;parent.add_child(btn);btn.pressed.connect(action)
	if not alias.is_empty():btn.icon=app.art.texture(alias);btn.expand_icon=true;btn.add_theme_constant_override("icon_max_width",30)
	btn.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	btn.tooltip_text=title
	if app.small_mode():
		btn.theme_type_variation="CompanionMenuButton"
		btn.remove_theme_font_size_override("font_size")
		btn.custom_minimum_size.y=50
		btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
		btn.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	return btn

func typing_menu() -> void:
	var body: VBoxContainer = app.open_companion_menu("萝卜猫打字模式", true, 540, true, false)
	app.add_window_size_control(body)
	var feedback := info_card(body, "敲击反馈", "", null, FEATURE_TINT)
	var toggle := CheckButton.new()
	toggle.name = "TypingKeyFeedback"
	toggle.text = "键位反馈"
	toggle.button_pressed = app.model.state.settings.typing_key_feedback
	feedback.add_child(toggle)
	toggle.toggled.connect(app.set_typing_key_feedback)
	text(feedback, "关闭时只显示敲击节奏。开启后，旁人也能看到对应键位。", 16)
	var card := card_section(body, "切换模式")
	if not app.typing_input.supported() or app.typing_input.failed:
		text(card, "后台键盘输入不可用。可返回桌宠后重新进入。", 16)
	var destinations := card_grid(card, 3, true)
	for entry in [["返回主线塔防","main"],["返回小院","garden"],["返回桌宠","pet"]]:
		menu_button(destinations,entry[0],app.switch_mode.bind(entry[1])).alignment=HORIZONTAL_ALIGNMENT_CENTER
	var actions := card_grid(body, 2, true)
	menu_button(actions, "设置", app.open_settings, "settings_button")
	menu_button(actions, "隐藏到托盘", app.hide_desktop)

func pet_menu() -> void:
	var body: VBoxContainer=app.open_companion_menu("桌宠菜单",true,600,true,false)
	app.add_window_size_control(body)
	var view=app.desktop_view
	var camp: Dictionary = app.model.state.camp
	var actor: Dictionary=app.model.lookup(app.model.data.guardians,camp.selected_companion_id)
	var companion := info_card(body, "伙伴互动", "", app.art.portrait(actor.id), FEATURE_TINT, 10)
	var heading := companion.get_child(0) as HBoxContainer
	var status: Label = app.label(heading, actor.name + (" · 休息中" if camp.sleep else ""), Vector2.ZERO, 15)
	status.add_theme_color_override("font_color", Color("52603d"))
	var care := card_grid(companion, 3, true)
	menu_button(care,"摸摸",func():app.close_modal();view.interact("pet"),"hand_icon")
	menu_button(care,"喂食",food,"s5_camp_snack")
	menu_button(care,"唤醒" if camp.sleep else "休息",func():app.close_modal();view.interact("sleep"),"rest_mat")
	var more := card_grid(companion, 2, true)
	menu_button(more,"陪伴玩具",companion_toys_menu,"s5_camp_pea")
	menu_button(more,"更换伙伴",companions,"s5_mode_pet")
	menu_button(more,"桌面家具",pet_furniture,"rest_mat")
	menu_button(more,"快捷栏",func():app.close_modal();view.toggle_quick_bar(),"hand_icon")
	for row in [care, more]:
		for action in row.get_children():
			action.custom_minimum_size.y = 46
	affection_card(companion, actor.id, true, true)

	var destinations := card_grid(body, 2, true)
	var games := info_card(destinations, "小游戏", "分数挑战与金币机台", app.art.texture("s5_camp_ball"), Color("f9ead0"), 10)
	feature_action(choice(games, "打开小游戏", play_menu), Color("785137"))
	var shop := info_card(destinations, "装扮商城", "萝卜小铺 · 装扮与玩具", app.art.texture("supply_satchel"), Color("f2e7e0"), 10)
	var shop_entry := choice(shop, "逛萝卜小铺", app.open_shop)
	shop_entry.name = "PetShopButton"
	feature_action(shop_entry, Color("795143"))

	var collection := card_grid(card_section(body, "收藏"), 2, true)
	menu_button(collection,"生活图鉴",pet_journal.bind(camp.selected_companion_id),"s4_report")
	menu_button(collection,"卡牌图鉴",card_dex.bind(pet_menu),"coin")
	if not camp.companion_affection.photos.is_empty():
		menu_button(collection, "伙伴相册", collections, "s4_report")
	var system := card_grid(card_section(body, "模式与窗口"), 2, true)
	menu_button(system,"陪伴模式",pet_modes,"rest_mat")
	menu_button(system,"打字模式",func():app.switch_mode("typing"),"s5_mode_pet")
	menu_button(system,"设置",app.open_settings,"settings_button")
	menu_button(system,"隐藏到托盘",app.hide_desktop)
	add_return_to_main_button()
	var garden_button := menu_button(app.modal_actions, "回小院", func(): app.switch_mode("garden"))
	garden_button.custom_minimum_size = Vector2(140, 44)
	garden_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	app.modal_actions.move_child(garden_button, 1)

func add_return_to_main_button() -> void:
	var return_button := menu_button(app.modal_actions, "回主线", func(): app.switch_mode("main"))
	return_button.custom_minimum_size = Vector2(140, 44)
	return_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	app.modal_actions.move_child(return_button, 0)

func feature_action(button: Button, fill: Color) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var base_style := button.get_theme_stylebox("normal") as StyleBoxFlat
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style := base_style.duplicate() as StyleBoxFlat
		style.bg_color = fill if state == "normal" else fill.darkened(0.12)
		style.border_color = fill
		button.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color("fff9ed"))
func mission(level_id: String, scroll_offset: int = 0) -> void:
	var m=app.model
	if pending_level!=level_id:pending_level=level_id;pending_modifier="";pending_elite=false
	if pending_modifier=="dual":pending_modifier=""
	var level: Dictionary=m.level(level_id)
	var campaign: bool=m.campaign.is_campaign(level_id)
	var body=page("高级出征 · "+level.name,false,false,1010)
	var row=app.modal_actions
	var scroll: ScrollContainer=app.content_scroll
	var recipes: Array=[level.recipe.name] if campaign else level.route_pool.map(func(id):return m.lookup(m.s5.routes,id).name)
	var lanes: int=level.recipe.variants[0].paths.size() if campaign else 2
	var goal: String={"survive":"守住仓库","harvest":"收获2株并守住末波","escort":"护送6血运菜车","dual":"守住两个6血粮筐"}[level.goal]
	var modifier: Dictionary=m.lookup(m.rules.modifiers,pending_modifier)
	var food: int=level.initial_food+modifier.get("initial_food_delta",0)+m.starting_food_bonus(m.state.profile.tree)
	var entrances := "%d个入口 · 分段错峰" % lanes
	info_card(body,goal,"%s · %d波 · 最多%d位守卫 · 开局%d粮 · 出征补给 %d/3（1份换1点基地护盾）\n路线：%s。确认出征后记录路线，同种子重试保留布局。" % [entrances,level.waves.size(),level.team_cap,food,m.state.profile.supply,"、".join(recipes)],app.art.texture("play_button"),FEATURE_TINT)

	var cleared: bool=level_id in m.state.profile.cleared
	var modifiers=card_grid(card_section(body,"出征词条" if cleared else "出征词条 · 通关本关后可选"),3)
	for v in [{"id":"","name":"无词条","rule":"正常预算"}]+m.rules.modifiers.filter(func(v):return v.id!="dual"):
		var selected: bool=pending_modifier==v.id
		var locked: bool=not v.id.is_empty() and not cleared
		var rule: String=v.rule
		if v.id=="lean":rule="开局少 1 粮，保留初始成熟萝卜。"
		if v.id=="rich":rule="开局多 2 粮。每波额外来袭 2 只普通史莱姆。"
		var card=info_card(modifiers,v.name,rule,null,Color("e7edce") if selected else Color("fff9eb"))
		choice(card,"已选" if selected else "未解锁" if locked else "选择",func():
			pending_modifier=v.id
			mission(level_id,scroll.scroll_vertical),"",selected or locked)

	var options=card_grid(card_section(body,"额外挑战与战斗加成"),2)
	var elite_locked: bool=not "L03" in m.state.profile.cleared or level_id in ["L01","L02"]
	var elite_hint := "第 2 波追加 1 只明示精英犰狳，击败后可额外获得改良。"
	if elite_locked:
		elite_hint+="\n本关不可开启。" if level_id in ["L01","L02"] else "\n通关 L03 后可开启。"
	var elite=info_card(options,"精英来访",elite_hint,app.art.texture("s4_elite_badge"))
	choice(elite,"已开启 · 点击关闭" if pending_elite else "已关闭 · 点击开启" if not elite_locked else "未解锁",func():
		pending_elite=not pending_elite
		mission(level_id,scroll.scroll_vertical),"",elite_locked)
	var tree=info_card(options,"萝卜天赋树","持有 %s 金币。战斗加成从下次出征生效。" % m.Economy.format(m.state.profile.coins),app.art.texture("sprout_icon"))
	choice(tree,"查看天赋树",func():var position=scroll.scroll_vertical;talents(func():mission(level_id,position)))
	menu_button(row,"不带补给 · 出征",func():app.new_mission(false,level_id),"play_button")
	menu_button(row,"带1份补给 · 出征",func():app.new_mission(true,level_id),"shield_icon").disabled=m.state.profile.supply<1
	menu_button(row,"取消",app.close_modal)
	if scroll_offset>0:scroll.set_deferred("scroll_vertical",scroll_offset)
func preview(id: String, kind: String) -> Dictionary:
	var m=app.model;var b=m.state.battle;var spec=m.lookup(m.rules.forms,id) if kind=="form" else m.lookup(m.data.upgrades,id)
	if kind == "form" and m.RouteUpgrades.CARDS.has(id):
		var route_card: Dictionary = m.RouteUpgrades.CARDS[id]
		return {"title":route_card.title,"change":route_card.change,"limit":"","tip":"","actor":"","icon":route_card.icon}
	if id=="field_rations":return {"title":"田间口粮","change":"立即获得 2 粮（%d → %d）。" % [b.food,b.food+2],"limit":"","tip":"","actor":"","icon":"supply_satchel"}
	var actor=spec.get("actor",spec.get("target",""));var changes=[];var before=m.stats(actor) if actor in m.s5.companions else {};var old=m.state
	m.state=old.duplicate(true)
	if kind=="form":m.state.battle.form=id
	else:m.state.battle.upgrades.append(id)
	var after=m.stats(actor) if not before.is_empty() else {};m.state=old
	var names={"damage":"伤害","hp":"生命","heal":"回复","block":"阻挡","radius":"范围","interval_ticks":"攻击间隔(帧)","slow":"减速","splash_radius":"爆散范围","max_targets":"目标上限","interval_multiplier":"节拍间隔倍率","buff_ticks":"节拍持续帧","push":"后推距离"}
	for stat in names:
		if before.has(stat) and after.get(stat)!=before[stat]:changes.append("%s %s → %s" % [names[stat],str(before[stat]),str(after[stat])])
	if id=="repair":changes=["立即修补2点生命 · 最多10" if not m.is_s5() or b.goal.kind!="dual" else "最低血量粮筐 +2 · 最多6"]
	if id=="food_bonus":changes=["筹备粮 %d → %d" % [b.food,b.food+2]]
	if id=="harvest_bonus":changes=["每次主田收获 +1粮"]
	if id=="paper_shield":changes=["结界授盾 %d → %d" % [4 if b.form=="claude_fold" else 3,5 if b.form=="claude_fold" else 4]]
	if id=="harvest_guard":changes=["收获时普通冷却 −10帧"]
	if id=="last_basket":changes=["每波首次仓库损血 → 全体3盾"]
	if id=="deepseek_fan":changes=["震退目标 3 → 5","后推 48 → 32"]
	if id=="deepseek_pool":changes=["后推 → 地面减速30%","范围96 · 持续60帧"]
	if id=="claude_fold":changes=["授盾 3 → 4 · 伙伴3 → 2","触发半径 64 → 48"]
	if id=="claude_trap":changes=["授盾 → 不授盾","敌人3 → 4 · 减速30% → 40%","半径64 → 80 · 持续40 → 60帧"]
	if id=="bigmouth_bastion":changes=["接战 1 → 2","伤害 %d → %d" % [before.damage,after.damage]]
	if id=="mushroom_chain":changes=["击退主目标 → 追加爆散","最多3敌 · 各2伤害"]
	if id=="mushroom_mycelium":changes=["伤害 %d → %d" % [before.damage,after.damage],"命中留下20%减速菌毯"]
	if id=="bell_resonance":changes=["间隔倍率 0.8 → 0.7","目标3 → 2 · 持续60 → 40帧"]
	if id=="bell_calm":changes=["攻速加成 → 每60帧授盾3","目标上限3 · 盾总上限6"]
	var limit=spec.get("effect",reward_description(id,kind))
	var limits={"bigmouth_bastion":"少1伤害，可同时接战两位","bigmouth_counter":"受普通攻击才反击，冷却20帧","mushroom_chain":"最早下一帧追加；不递归连锁","mushroom_mycelium":"半径60、持续40帧；减速取最大","bell_resonance":"节拍更强，覆盖人数和时长减少","bell_calm":"不再加速；缺盾伙伴优先","deepseek_fan":"推得更近，覆盖更多来客","deepseek_pool":"取消后推；每位只留最新一处","claude_fold":"护盾更厚，覆盖人数与范围变小","claude_trap":"不授盾；敌人减速持续60帧","harvest_guard":"仅普通攻击、治疗、节拍冷却","last_basket":"每波一次；护盾吸收不触发","paper_shield":"最终盾总上限6","tidal_push":"最多80；缓冲球印形态无效"}
	limit=limits.get(id,limit)
	if m.is_balance_v2():
		var revised=m.Balance.effect(m,id)
		if not revised.is_empty():limit=revised
		if kind=="form" or id in ["paper_shield","tidal_push"]:changes=[limit]
		if id=="harvest_guard":changes=["收获后，下次普通行动冷却 −0.5秒"]
	if id=="paper_range":limit="萝卜猫的攻击和结界施放范围 +30"
	var icon=spec.get("icon_alias","")
	if icon.is_empty():icon=("s5_form_" if kind=="form" else "s5_upgrade_")+id
	var actor_tip := ""
	if kind == "form" and actor in m.s5.companions:
		actor_tip = m.definition(actor).name
		actor_tip += " · 在场" if b.guardians.any(func(g):return g.actor==actor and g.hp>0) else " · 当前无存活守卫"
	var change: String = "\n".join(changes) if not changes.is_empty() else limit
	return {"title":spec.name,"change":change,"limit":"" if change==limit else limit,"tip":actor_tip,"actor":actor if actor in m.s5.companions else "","icon":icon}

func add_route_rainbow_border(card: Button) -> void:
	var border := ColorRect.new()
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var effect := ShaderMaterial.new()
	effect.shader = preload("res://scripts/garden_guard/shaders/route_rainbow_border.gdshader")
	border.material = effect
	card.add_child(border)
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.resized.connect(func(): effect.set_shader_parameter("card_size", card.size))
	effect.set_shader_parameter("card_size", card.size)

func reward() -> void:
	var m=app.model;var b=m.state.battle
	if b.phase!="reward":return
	var source=b.reward_queue[0].source if not b.get("reward_queue",[]).is_empty() else b.id+"_legacy_"+str(b.wave)
	var is_route: bool = b.get("reward_kind","") == "form"
	var body=page("路线改造 · 本场选一项" if is_route else "守护奖励 · 选择一张",false,false,1020)
	app.audio.sound("s5_card_flip")
	app.reward_ready_at=Time.get_ticks_msec()+150;app.reward_buttons=[];app.reward_focus=0
	var row=HBoxContainer.new();row.add_theme_constant_override("separation",12);body.add_child(row)
	for i in range(mini(3,b.candidates.size())):
		var id=b.candidates[i]
		var info=preview(id,b.get("reward_kind","ordinary"))
		var rarity: String = m.RouteUpgrades.rarity(id) if is_route else m.s5.rarity_by_upgrade.get(id,"common")
		var palette: Array = {
			"white":["fffdf4","9b8877","普通 · 白"], "green":["e5efd4","64804c","精良 · 绿"],
			"blue":["deedf7","487797","稀有 · 蓝"], "purple":["eee2f8","8060a1","史诗 · 紫"],
			"rainbow":["f5d889","ae7638","传说 · 彩"],
			"common":["f4ebdb","795247","普通 ◇"], "uncommon":["cbdfea","795247","精良 ◆"],
			"rare":["ddd1ed","795247","稀有 ✦"], "epic":["ecd494","795247","史诗 ✧"],
		}[rarity]
		var card=Button.new();card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;card.custom_minimum_size=Vector2(0,292);card.clip_contents=true;card.focus_mode=Control.FOCUS_ALL;row.add_child(card);app.reward_buttons.append(card)
		var style=StyleBoxFlat.new();style.bg_color=Color(palette[0]);style.border_color=Color(palette[1]);style.set_border_width_all(3);style.set_corner_radius_all(16)
		card.add_theme_stylebox_override("normal",style)
		var hover: StyleBoxFlat = style.duplicate()
		hover.bg_color = style.bg_color.lightened(0.12)
		hover.set_border_width_all(4)
		card.add_theme_stylebox_override("hover",hover)
		card.add_theme_stylebox_override("pressed",hover)
		var margin=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);margin.add_theme_constant_override("margin_left",18);margin.add_theme_constant_override("margin_right",18);margin.add_theme_constant_override("margin_top",14);margin.add_theme_constant_override("margin_bottom",16);margin.mouse_filter=Control.MOUSE_FILTER_IGNORE;card.add_child(margin)
		var col=VBoxContainer.new();col.mouse_filter=Control.MOUSE_FILTER_IGNORE;col.add_theme_constant_override("separation",8);margin.add_child(col)
		text(col,str(i+1)+"　"+palette[2],19).mouse_filter=Control.MOUSE_FILTER_IGNORE
		var image=TextureRect.new();image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.texture=app.art.portrait(info.actor) if not info.actor.is_empty() else app.art.texture(info.icon);image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;image.custom_minimum_size=Vector2(72,72);image.mouse_filter=Control.MOUSE_FILTER_IGNORE;col.add_child(image)
		for line in [[info.title,23],[info.change,19],[info.limit,16],[info.tip,15]]:
			if line[0].is_empty():continue
			var label=text(col,line[0],line[1])
			label.mouse_filter=Control.MOUSE_FILTER_IGNORE
			if line[0]==info.tip:label.add_theme_color_override("font_color",Color("695a48"))
		margin.minimum_size_changed.connect(func():
			card.custom_minimum_size.y=maxf(292,margin.get_combined_minimum_size().y))
		card.custom_minimum_size.y=maxf(292,margin.get_combined_minimum_size().y)
		if rarity == "rainbow":add_route_rainbow_border(card)
		card.pressed.connect(func():select_reward(id,source))
	text(body,"1 / 2 / 3 选卡 · 方向键与 Enter 也可操作")
	menu_button(app.modal_actions,"稍后选择 · Esc",app.close_modal)
	app.request_save()
func select_reward(id: String, source: String) -> void:
	if Time.get_ticks_msec()<app.reward_ready_at:return
	var b=app.model.state.battle
	if b.phase!="reward" or (not b.get("reward_queue",[]).is_empty() and b.reward_queue[0].source!=source):return
	if not app.model.choose_upgrade(id,source):return
	app.main_view.emit_battle_feedback({"kind":"upgrade_selected", "upgrade":id, "source":source})
	for card in app.reward_buttons:card.disabled=true
	var terminal: bool = b.phase in ["victory", "defeat"]
	if not app.commit("" if terminal else "改良已收下", "" if terminal else "order"):return
	app.close_modal()
	if b.phase=="reward":reward()
	elif terminal:app.play_battle_result()
func reward_key(event: InputEventKey) -> void:
	if app.reward_buttons.is_empty():return
	if event.keycode in [KEY_1,KEY_2,KEY_3]:var i=event.keycode-KEY_1;if i<app.reward_buttons.size():app.reward_buttons[i].pressed.emit()
	elif event.keycode in [KEY_LEFT,KEY_RIGHT]:app.reward_focus=posmod(app.reward_focus+(-1 if event.keycode==KEY_LEFT else 1),app.reward_buttons.size());app.reward_buttons[app.reward_focus].grab_focus()
	elif event.keycode==KEY_ENTER:app.reward_buttons[app.reward_focus].pressed.emit()
func tools() -> void:
	var m=app.model
	var b=m.state.battle
	var body=page("主动技能",false,true,930)
	if not m.is_s5():
		text(body,"新出征后可装备主动技能。")
		return
	text(body,"Q/W 快速施放，优先选择鼠标附近的目标。命中有效目标才消耗 %d 粮和 1 次共享次数。\n剩余 %d/%d 次，每守住一波恢复 1 次。%s" % [m.ACTIVE_SKILL_FOOD_COST,b.commands_left,b.tool_capacity,"本场配置已锁定" if b.started else "先选槽位，再选技能"])
	var slots=card_grid(card_section(body,"施放槽位"),2,true)
	for i in range(2):
		var slot=i
		var spec=m.lookup(m.s5.tools,b.tools[slot])
		var active=tool_slot_selected==slot
		menu_button(slots,("Q" if i==0 else "W")+"   "+spec.name+("  ✓" if active and not b.started else ""),func():
			tool_slot_selected=slot
			tools(),spec.icon,b.started)
	var cards=card_grid(card_section(body,"可装备技能"),3)
	for t in m.s5.tools:
		var equipped=b.tools.find(t.id)
		var unlocked=t.id in m.state.profile.tools
		var card=info_card(cards,t.name,m.tool_effect(t.id),app.art.texture(t.icon),Color("e7edce") if equipped>=0 else Color("fff9eb"))
		var unlock_hint="在天赋树解锁" if t.id in ["bean_bomb","grass_hedge"] else "通关 %s 解锁" % t.unlock_after
		var action=unlock_hint if not unlocked else "已装备 · "+("Q" if equipped==0 else "W") if equipped>=0 else "装备"
		if unlocked and equipped>=0 and equipped!=tool_slot_selected and not b.started:action="与 %s 槽交换" % ("Q" if equipped==0 else "W")
		var equip_button=choice(card,action,func():
			var loadout=b.tools.duplicate()
			if equipped>=0:loadout[equipped]=loadout[tool_slot_selected]
			loadout[tool_slot_selected]=t.id
			if m.equip_tools(loadout):
				app.commit()
				tools(), "",not unlocked or equipped==tool_slot_selected or b.started)
		equip_button.name="Equip_"+t.id

func presets() -> void:
	var m = app.model
	var body := page("布阵草案")
	text(body, "准备阶段可应用草案。先返还现有守卫的实际费用，再按草案顺序招募；缺粮的守位可稍后补齐。田里的作物会保留。")
	var slots := card_grid(card_section(body, "存档槽位"), 3)
	for i in range(3):
		var preset: Dictionary = m.state.profile.presets[i]
		var state := "空槽位" if preset.is_empty() else "%s · %d 位守卫" % [preset.map_id, preset.units.size()]
		var card := info_card(slots, "草案 %d" % (i + 1), state, null, QUIET_TINT if preset.is_empty() else FEATURE_TINT)
		choice(card, "保存当前布阵", func():
			if m.save_preset(i): app.commit("草案已保存"); presets()
			else: app.notify("准备阶段才能保存"))
		choice(card, "应用此草案", func(): m.apply_preset(i); app.commit(m.last_error); presets(), "", preset.is_empty())
	menu_button(app.modal_actions, "补齐当前草案", func():
		if m.state.battle.preset_slot >= 0: m.apply_preset(m.state.battle.preset_slot, true)
		else: m.fill_ghosts()
		app.commit(m.last_error)
		presets())

func facilities(selected_slot: int=-1) -> void:
	var m=app.model
	var b=m.state.battle
	var body=page("路线设施",false,true,690)
	var editable=b.phase=="prep"
	for slot in range(m.map_data().paths.size()):
		if selected_slot>=0 and selected_slot!=slot:continue
		var current=b.get("facilities",[]).filter(func(f):return f.slot_id==slot)
		var current_id="" if current.is_empty() else current[0].facility_id
		var current_name="空置" if current_id.is_empty() else m.lookup(m.data.facilities,current_id).name
		var card=card_section(body,"路线 %d · %s" % [slot+1,current_name])
		var options=card_grid(card,2)
		for f in m.data.facilities:
			var cost: int = m.facility_cost(f.id)
			var detail="%d粮 · 最多4敌减速35%%，持续3秒" % cost if f.id=="root_trap" else "%d粮 · 对范围内最多8敌造成%d物理伤害" % [cost,18 if m.is_balance_v2() else 8]
			var facility=info_card(options,f.name,detail,app.art.texture("s3_root_ready" if f.id=="root_trap" else "s3_pod_ready"))
			choice(facility,"已布设" if current_id==f.id else "布设",func():
				if m.equip_facility(slot,f.id):
					app.commit("已布设"+f.name)
					app.close_modal()
				else:app.notify(m.last_error if not m.last_error.is_empty() else "检查筹备粮与现有设施"),"",not editable or current_id==f.id)
		if not current_id.is_empty():choice(card,"撤下设施",func():
			if m.equip_facility(slot,""):
				app.commit()
				facilities(selected_slot),"",not editable)

func guardian(g: Dictionary) -> void:
	var m = app.model
	var b: Dictionary = m.state.battle
	var d: Dictionary = m.guardian_stats(g) if m.is_s5() else m.stats(g.actor)
	var editable: bool = b.phase == "prep"
	var phase := "准备期" if editable else "战斗中 · 仅可查看" if b.phase == "battle" else "本波已结束"
	var body := page("守卫属性", false, true, 620)
	var card := info_card(body, m.definition(g.actor).name, "守位 %d · %s" % [g.pad + 1, phase], app.art.portrait(g.actor), FEATURE_TINT)
	var metrics := card_grid(card, 4, true)
	var calm_bell: bool = g.actor == "bell" and b.get("form", "") == "bell_calm"
	var interval: int = m.effective_interval(g)
	if g.actor == "bell":
		interval = (80 if m.is_balance_v2() else 60) if calm_bell else d.pulse_ticks
	var action_label := "伤害"
	var action_value := "%d / 次" % d.get("damage", 0)
	match g.actor:
		"healer":
			action_label = "治疗量"
			action_value = "%d / 次" % d.heal
		"bell":
			action_label = "支援效果"
			action_value = "补护盾" if calm_bell else "加快行动"
		_:
			if m.is_balance_v2():
				action_label = "物理伤害" if d.damage_type == "physical" else "术式伤害"
	guardian_metric(metrics, "生命", "%d / %d" % [g.hp, d.hp])
	guardian_metric(metrics, action_label, action_value)
	guardian_metric(metrics, "范围", "%d" % d.radius)
	guardian_metric(metrics, "行动间隔", "%.2f 秒" % (interval * m.STEP))
	var status: Array[String] = []
	if g.get("shield", 0) > 0:
		status.append("护盾 %d" % g.shield)
	if d.get("block", 0) > 0:
		status.append("可同时接战 %d 名敌人" % d.block)
	if not status.is_empty():
		text(card, "  ·  ".join(status), 15)

	var fold := FoldableContainer.new()
	fold.title = "技能与战斗细节"
	fold.add_theme_font_size_override("font_size", 16 + (2 if m.state.settings.large_text else 0))
	var detail_style := StyleBoxFlat.new()
	detail_style.bg_color = Color("fff9eb")
	detail_style.border_color = Color("d8b895")
	detail_style.set_border_width_all(1)
	detail_style.set_corner_radius_all(10)
	detail_style.set_content_margin_all(10)
	var hover_style := detail_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = Color("f7e8cb")
	for style_name in ["panel", "title_panel", "title_collapsed_panel"]:
		fold.add_theme_stylebox_override(style_name, detail_style)
	for style_name in ["title_hover_panel", "title_collapsed_hover_panel"]:
		fold.add_theme_stylebox_override(style_name, hover_style)
	fold.add_theme_stylebox_override("focus", app.ui_theme.get_stylebox("focus", "Button"))
	for color_name in ["font_color", "collapsed_font_color", "hover_font_color"]:
		fold.add_theme_color_override(color_name, Color("493126"))
	fold.add_theme_constant_override("h_separation", 6)
	fold.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	body.add_child(fold)
	var detail := VBoxContainer.new()
	fold.add_child(detail)
	text(detail, app.main_view.guard_combat_description(g.actor, d).get_slice("\n", 1), 15)
	if g.actor == "bell" and not calm_bell and not m.is_balance_v2():
		text(detail, "攻击间隔缩短 %d%% · 持续 %.2f 秒" % [roundi((1.0 - d.interval_multiplier) * 100), d.buff_ticks * m.STEP], 15)
	if g.actor == "claude" and m.is_s5():
		text(detail, "结界施放范围 %d，不获得高台额外范围。" % m.stats("claude").radius, 15)
	if m.is_balance_v2():
		text(detail, "物抗 %d%% · 术抗 %d%%\n波间保留伤势。首波开始后，准备期移除时扣 1 粮整备费。" % [d.physical_resist_pct, d.arcane_resist_pct], 15)
	fold.folded = true
	if not app.small_mode():
		fold.folding_changed.connect(func(_folded: bool): app.fit_content_modal.call_deferred())

	var remove_button := menu_button(app.modal_actions,"移除守卫 · 返%d粮" % m.recall_refund(g),func():
		if m.recall(g.id):app.main_view.cancel_drag();app.close_modal();app.commit("守卫已移除 · 返粮已入库")
		else:app.notify("准备期才能移除场上守卫"),"retreat_icon",not editable)
	app.modal_actions.move_child(remove_button, 0)

func guardian_metric(parent: GridContainer, caption: String, value: String) -> void:
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 1)
	parent.add_child(cell)
	text(cell, caption, 14).add_theme_color_override("font_color", Color("765b47"))
	text(cell, value, 22)

func talents(back: Callable = Callable()) -> void:
	var body: VBoxContainer = page("萝卜天赋树") if app.small_mode() else app.open_content_modal("萝卜天赋树", true, 1080, 620)
	var tree=TalentTree.new()
	body.add_child(tree)
	tree.setup(app,"roots")
	if back.is_valid():menu_button(app.modal_actions,"返回高级出征",back)
	
func achievements(back: Callable = Callable()) -> void:
	var m=app.model
	var p: Dictionary=m.state.profile
	var entries: Array=m.Progress.ACHIEVEMENTS
	var progress: Dictionary=m.achievement_progress()
	var body=page("成就 · %d/%d" % [p.achievements.size(),entries.size()],false,true,760)
	if back.is_valid():menu_button(body,"返回帮助",back)
	menu_button(app.modal_actions,"卡牌图鉴 · %d/15%s" % [p.card_dex.size()," · NEW" if not p.card_dex_new.is_empty() else ""],card_dex.bind(achievements.bind(back))).name="CardDex"
	var active := card_grid(card_section(body,"进行中"),2) if p.achievements.size() < entries.size() else null
	var finished := card_grid(card_section(body,"已完成"),2) if not p.achievements.is_empty() else null
	for item in entries:
		var done: bool=item[0] in p.achievements
		var title: String=item[1]+("  ·  已完成" if done else "  ·  %d/%d" % [mini(progress[item[3]],item[4]),item[4]])
		info_card(finished if done else active,title,item[2],app.art.texture("s3_badge_c01") if done else null,FEATURE_TINT if done else Color("fff9eb"))

var dex_spread := 0

func card_dex(back: Callable = Callable()) -> void:
	var compact: bool = app.small_mode()
	var body := page("卡牌图鉴", false, true, 1000)
	if back.is_valid():
		var return_button: Button = app.modal_actions.get_child(0)
		return_button.text = "返回"
		return_button.pressed.disconnect(app.close_modal)
		return_button.pressed.connect(back)
	if not compact:
		menu_button(app.modal_actions, "战斗资料", app.show_codex)
	var book := DexBook.new()
	book.skin = "companion" if compact else "main"
	book.profile = app.model.state.profile
	book.guardian_order = app.model.guardian_ids_by_food()
	book.portrait = app.art.card_portrait
	book.reduced_motion = app.model.state.settings.reduced_motion
	book.large_text = app.model.state.settings.large_text
	book.spread = dex_spread
	book.navigation = app.modal_actions
	book.completed_pages_viewed.connect(app.mark_card_dex_pages_viewed)
	book.spread_changed.connect(func(index: int) -> void:
		dex_spread = index
		(body.get_parent() as ScrollContainer).scroll_vertical = 0)
	body.add_child(book)
	app.mark_card_dex_seen()

func encounter() -> void:
	var m=app.model;var body=page("下一波 · 实际来客队列",false,true,800)
	var modifier=m.lookup(m.rules.modifiers,m.state.battle.get("modifier",""))
	info_card(body,"本波规则","词条："+modifier.get("name","无")+" · 精英："+("开启" if m.state.battle.get("elite",false) else "关闭"))
	var queue: Array=m.wave_queue()
	if queue.is_empty():info_card(body,"没有待来访的队列","本场所有波次已结束。")
	var grid=card_grid(body,2)
	for spawn in queue:
		var spec: Dictionary=m.definition(spawn.enemy,false)
		info_card(grid,spec.name+(" · 精英" if spawn.get("elite",false) else "")+throw_label(spawn.get("throw_damage",0)),"第 %d 路 · 开波后 %.2f 秒入场" % [spawn.lane+1,spawn.at_tick*.05],app.art.portrait(spec.actor))

func command_targets(id: String) -> void:
	var m=app.model;var b=m.state.battle
	if not m.is_s4() or b.phase!="battle":app.notify("新规则战斗中才能使用指令");return
	app.paused=true;app.accumulator=0
	var body=page("选目标 · 剩余共享 %d次 · Esc取消" % b.commands_left)
	info_card(body,"当前保持暂停","成功施放后仍暂停，点继续守护恢复。哨声仅优先攻击自身射程内的目标。")
	var entities: Array = b.enemies if id=="whistle_focus" else b.guardians.duplicate()
	if id != "whistle_focus":
		var order: Array = m.guardian_ids_by_food()
		entities.sort_custom(func(a, b):
			return a.id < b.id if a.actor == b.actor else order.find(a.actor) < order.find(b.actor))
	if entities.is_empty():info_card(body,"暂无目标","等待来客进入，或在伙伴受伤后再使用指令。")
	var grid=card_grid(body,2)
	for e in entities:
		var valid=m.targetable(e) if id=="whistle_focus" else e.hp>0 and e.hp<m.stats(e.actor).hp
		var spec=m.definition(e.actor,id!="whistle_focus")
		var card=info_card(grid,spec.name+" #%d" % e.id,"生命 %d · %s" % [e.hp,"可选目标" if valid else "当前不可选"],app.art.portrait(e.actor))
		choice(card,"选择目标",func():
			if m.command(id,e.id):app.commit("指令已生效","focus_whistle" if id=="whistle_focus" else "aid_pop");app.present_events();app.close_modal()
			else:app.notify("目标无效或次数已用完"),"",not valid or b.commands_left<=0)

func decor(slot: String) -> void:
	var m=app.model;var body=page(DECOR_POSITIONS[slot] + "挂饰")
	var current: String=m.state.camp.decor_slots[slot]
	if not current.is_empty():
		var clear := info_card(body, "当前挂饰", decor_name(current), app.art.texture(current))
		choice(clear, "取下挂饰", func(): set_garden_decor(slot, ""))
	if m.state.profile.decor.is_empty():
		info_card(body, "还没有挂饰", "完成有挂饰奖励的心愿，或在塔防主线获得摆件。")
	var grid=card_grid(body,2)
	for id in m.state.profile.decor:
		var placed=""
		for key in m.state.camp.decor_slots:
			if m.state.camp.decor_slots[key]==id:placed=key
		var selected: bool=id==current
		var card=info_card(grid,decor_name(id),"挂在"+DECOR_POSITIONS[placed] if not placed.is_empty() else "",app.art.texture(id),Color("e7edce") if selected else Color("fff9eb"))
		choice(card,"已挂在这里" if selected else "挂在"+DECOR_POSITIONS[slot],set_garden_decor.bind(slot,id),"",selected).tooltip_text=""
	menu_button(app.modal_actions, "返回挂饰", collections.bind("hanging")).tooltip_text=""

func decor_name(id: String) -> String:
	for wish in app.model.rules.wishes:
		if wish.reward_alias == id:
			return wish.title
	return "小院摆件 " + id.trim_prefix("camp_decor_")

func set_garden_decor(slot: String, id: String) -> void:
	if app.model.set_decor(slot, id) and app.commit("已取下挂饰" if id.is_empty() else "已挂在"+DECOR_POSITIONS[slot]):
		collections("hanging")
func camp_menu() -> void:
	garden_menu("收藏")

func garden_plot_menu() -> void:
	var m = app.model
	var c: Dictionary = m.state.camp
	var body := page("田地")
	var plot := info_card(body, "当前作物", "", app.art.texture("sprout_icon"), FEATURE_TINT, 10)
	var status := text(plot, "")
	var sow := choice(plot, "选种播种", app.choose_seed.bind(0, true))
	var water := choice(plot, "浇水", app.desktop_view.water_plot, "water_icon")
	var harvest := choice(plot, "收获", func():
		if c.crop and c.remaining <= 0:
			app.close_modal()
			app.desktop_view.farm(), "harvest_icon")
	# Growth and automatic care continue while the field menu is open.
	var update_status := func() -> void:
		sow.visible = not c.crop
		water.visible = c.crop and c.remaining > 0
		harvest.visible = c.crop and c.remaining <= 0
		water.disabled = c.watered
		water.text = "本株已浇水" if c.watered else "浇水"
		water.tooltip_text = water.text if c.watered else "缩短 15 秒生长时间，每株一次"
		if sow.visible:
			status.text = "空田 · 默认种子为" + m.crop_name(c.crop_id)
		elif harvest.visible:
			status.text = m.crop_name(c.crop_id) + " · 可收获"
		else:
			status.text = "%s · 还有 %d 秒成熟" % [m.crop_name(c.crop_id), ceili(c.remaining)]
	update_status.call()
	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.autostart = true
	timer.timeout.connect(update_status)
	plot.add_child(timer)
	garden_production_plots(body)
	garden_auto_planting(body, garden_plot_menu)

func garden_production_plots(body: VBoxContainer) -> void:
	var model = app.model
	var goals = model.camp_goals
	for index in goals.production_plots().size():
		var plot: Dictionary = goals.production_plots()[index]
		var card := info_card(body, "第 %d 块地" % (index + 2), "", app.art.texture("sprout_icon"))
		var status := text(card, "")
		var picker := OptionButton.new()
		for seed in model.state.profile.crops:
			picker.add_item(model.crop_name(seed))
			picker.set_item_metadata(picker.item_count - 1, seed)
		card.add_child(picker)
		var tend := choice(card, "", func():
			var message: String = goals.tend_plot(index, str(picker.get_selected_metadata()))
			app.commit(message)
		)
		choice(card, "关闭本地块托管" if plot.auto else "开启本地块托管", func():
			plot.auto = not plot.auto
			app.commit()
			garden_plot_menu()
		)
		var refresh_plot := func() -> void:
			var current: Dictionary = goals.production_plots()[index]
			picker.visible = current.crop_id.is_empty()
			status.text = "空地" if picker.visible else "%s · %s" % [model.crop_name(current.crop_id),
				"%d 秒" % ceili(current.remaining) if current.remaining > 0 else "可收获"]
			tend.text = "播种" if picker.visible else "收获" if current.remaining <= 0 else "浇水"
			tend.disabled = not picker.visible and current.remaining > 0 and current.watered
		refresh_plot.call()
		var update := Timer.new()
		update.wait_time = .25
		update.autostart = true
		update.timeout.connect(refresh_plot)
		card.add_child(update)
	var price: int = goals.plot_price()
	if price > 0:
		var card := info_card(body, "小院扩建", "新地块可独立播种、浇水、收获和托管。")
		choice(card, "扩建 · %s 金币" % model.Economy.format(price), func():
			if goals.buy_plot():
				app.commit("小院已扩建")
				garden_plot_menu()
			else:
				app.notify("扩建未完成")
		, "", model.state.profile.coins < price or app.store.blocked or app.save_failure)

func garden_auto_planting(body: VBoxContainer, reopen: Callable) -> void:
	var m = app.model
	var c: Dictionary = m.state.camp
	var care := info_card(body, "自动种植 · " + ("已开启" if c.auto_care else "已关闭"), "自动播种、浇水和收获。", null, Color("fff9eb"), 10)
	choice(care, "关闭自动种植" if c.auto_care else "开启自动种植", func():
		c.auto_care = not c.auto_care
		c.auto_status = m.camp_goals.auto_plant() if c.auto_care else "自动种植已关闭"
		if app.commit():
			reopen.call())
	if c.auto_care:
		var status := text(care, c.auto_status)
		var timer := Timer.new()
		timer.wait_time = 0.25
		timer.autostart = true
		timer.timeout.connect(func(): status.text = c.auto_status)
		care.add_child(timer)
	text(care, "种植方案 · 心愿无需种植时继续种当前作物")
	var plans := card_grid(care, 2, true)
	for id in [""] + m.state.profile.crops:
		var follows_wish: bool = id.is_empty()
		var selected: bool = c.auto_mode == "wish" if follows_wish else c.auto_mode == "fixed" and c.auto_seed == id
		var title: String = "跟随心愿" if follows_wish else m.crop_name(id)
		var alias: String = "s5_camp_goal_slot" if follows_wish else "crop_" + id
		var select_plan := menu_button(plans, title + (" · 当前" if selected else ""), func():
			c.auto_mode = "wish" if follows_wish else "fixed"
			if not follows_wish:
				c.auto_seed = id
			if app.commit():
				reopen.call(), alias, selected)
		select_plan.tooltip_text = "优先使用库存交付，再种植心愿所需的蔬菜" if follows_wish else ""
		if selected:
			var style := select_plan.get_theme_stylebox("disabled").duplicate() as StyleBoxFlat
			style.bg_color = Color("e7edce")
			style.border_color = Color("a3b493")
			select_plan.add_theme_stylebox_override("disabled", style)
			select_plan.add_theme_color_override("font_disabled_color", Color("485a39"))
			select_plan.add_theme_color_override("icon_disabled_color", Color.WHITE)

func garden_warehouse(body: VBoxContainer) -> void:
	var m = app.model
	var grid := card_grid(body, 2, true)
	var quantities := {}
	for spec in m.data.crops:
		var card := info_card(grid, m.crop_name(spec.id), "", app.art.texture("crop_"+spec.id))
		quantities[Garden.material(spec.id)] = text(card, "")
	var update_stock := func() -> void:
		for material in quantities:
			quantities[material].text = "%d 份" % m.state.camp.materials.get(material, 0)
	update_stock.call()
	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.autostart = true
	timer.timeout.connect(update_stock)
	grid.add_child(timer)

func garden_menu(section: String="") -> void:
	if not section.is_empty():garden_section=section
	if garden_section == "图鉴":
		card_dex(garden_menu.bind("收藏"))
		return
	var m=app.model;var c=m.state.camp
	var body: VBoxContainer = app.open_companion_menu("小院菜单", true, 600, true, false) if app.small_mode() else page("小院菜单")
	var tabs=HBoxContainer.new()
	tabs.add_theme_constant_override("separation",8)
	if app.small_mode():
		add_return_to_main_button()
		var scroll := body.get_parent()
		var layout := scroll.get_parent()
		layout.add_child(tabs)
		layout.move_child(tabs,scroll.get_index())
	else:
		body.add_child(tabs)
	if m.state.mode=="garden":
		app.add_window_size_control(body)
	for name in ["种植","仓库","伙伴","收藏","图鉴","系统"]:
		var tab=Button.new();tab.text=name;tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tab.custom_minimum_size.y=46;tab.theme_type_variation="CompanionMenuButton";tab.toggle_mode=true;tab.button_pressed=name==garden_section;tabs.add_child(tab);tab.pressed.connect(func():garden_menu(name))
	match garden_section:
		"种植":
			var plot:=info_card(body,"田地","已有作物，收获后可更换种子。" if c.crop else "空田 · 可选择作物播种",app.art.texture("sprout_icon"),FEATURE_TINT)
			choice(plot,"播种 / 选择作物",func():app.choose_seed(0,true),"",c.crop)
			garden_auto_planting(body, garden_menu.bind("种植"))
			var kitchen:=info_card(body,"料理台","出征补给 %d / 3" % m.state.profile.supply,app.art.texture("s5_cook_pot"),QUIET_TINT)
			choice(kitchen,"查看料理",cooking)
		"仓库":
			garden_warehouse(body)
		"伙伴":
			var actor: Dictionary=m.lookup(m.data.guardians,c.selected_companion_id)
			var companion:=info_card(body,actor.name,"正在休息" if c.sleep else "正在院里陪你",app.art.portrait(c.selected_companion_id),FEATURE_TINT)
			var actions:=card_grid(companion,2,true)
			menu_button(actions,"摸摸",func():app.close_modal();app.desktop_view.interact("pet"),"hand_icon")
			menu_button(actions,"喂食",food,"s5_camp_snack")
			menu_button(actions,"更换 / 口味记录",companions)
			menu_button(actions,"唤醒" if c.sleep else "休息",func():app.close_modal();app.desktop_view.interact("sleep"))
			affection_card(companion, actor.id, true)
			if not c.visitor.is_empty():
				var visitor: Dictionary=m.lookup(m.rules.visitors,c.visitor)
				var visit:=info_card(body,visitor.name,"来访中",app.art.texture("speech_bubble"))
				choice(visit,"接待这位访客",app.desktop_view.visitor_menu)
			else:info_card(body,"访客","暂时没有访客",app.art.texture("speech_bubble"))
		"收藏":
			var status:=info_card(body,"当前心愿",m.camp_goals.status(),app.art.texture("s5_camp_goal_slot"),FEATURE_TINT)
			var active_wish: Dictionary = m.camp_goals.wish()
			if not active_wish.is_empty():
				text(status, "奖励 · " + WISH_REWARDS[active_wish.reward_kind])
				if m.camp_goals.ready():choice(status,"领取心愿奖励",app.desktop_view.claim_or_manage,"s5_camp_wish_done")
				elif active_wish.materials.keys().any(func(id): return m.camp_goals.need(id) > 0):
					choice(status,"从仓库交付所需蔬菜",func():
						if m.camp_goals.deliver():app.commit("蔬菜已交付");garden_menu()
						else:app.notify("仓库里没有心愿所需的蔬菜"))
				if c.auto_care and c.auto_mode == "wish":
					text(status, "自动种植会先交付库存，再种植所需蔬菜。")
			var collection:=info_card(body,"已收藏的奖励","",app.art.texture("s5_camp_wish_done"))
			var albums := card_grid(collection, 3, true)
			for entry in [["相册","photo"],["挂饰","hanging"],["小院配色","theme"]]:
				menu_button(albums,entry[0],collections.bind(entry[1])).tooltip_text=""
			var available: Array = m.rules.wishes.filter(func(w): return w.id not in c.claimed and w.id != c.active_wish and m.camp_goals.available(w))
			if not available.is_empty():
				var wishes := card_section(body, "可接心愿")
				for w in available:
					var wish:=info_card(wishes,w.title,w.request+"\n奖励 · "+WISH_REWARDS[w.reward_kind])
					choice(wish,"接受心愿" if active_wish.is_empty() else "切换到这个心愿",func():
						if m.camp_goals.select_wish(w.id) and app.commit("已接受心愿"):garden_menu("收藏"))
		"系统":
			var progress:=info_card(body,"成就","查看已达成项目与目标。",app.art.texture("s3_badge_c01"))
			choice(progress,"查看成就",achievements)
			var window:=info_card(body,"窗口与桌宠","可切换桌宠模式，也可隐藏到系统托盘。",app.art.texture("s5_mode_pet"))
			var actions:=card_grid(window,2)
			menu_button(actions,"桌宠模式",func():app.switch_mode("pet"))
			menu_button(actions,"隐藏到托盘",app.hide_desktop)
			var settings:=info_card(body,"设置","调整声音及辅助选项。",app.art.texture("settings_button"))
			choice(settings,"打开设置",app.open_settings)
			if not app.small_mode():menu_button(app.modal_actions,"退出并保存",app.quit_game)
func companions() -> void:
	var m=app.model;var body=page("伙伴与32条口味记录")
	var current_id: String = m.state.camp.selected_companion_id
	var roster := card_section(body, "伙伴")
	for actor in m.guardian_ids_by_food():
		if actor not in m.s5.companions:
			continue
		var d=m.lookup(m.data.guardians,actor)
		var locked: bool=actor not in m.state.profile.unlocked
		var current: bool=actor==current_id
		var tasted=[]
		for r in m.s5.recipes:
			if actor+"|"+r.id in m.state.camp.tastes:tasted.append(r.name)
		var status: String=m.guard_unlock_hint(actor)+"\n" if locked else ""
		status+=("尝过："+"、".join(tasted)) if not tasted.is_empty() else "还没尝过料理"
		if m.camp_goals.knows_favorite(actor):
			var favorite: Dictionary = m.lookup(m.s5.recipes, m.s5.favorite_meals[actor])
			status += "\n最喜欢 " + favorite.name
		var card:=info_card(roster,d.name+(" · 当前伙伴" if current else ""),status,app.art.portrait(actor),FEATURE_TINT if current else QUIET_TINT if locked else Color("fff9eb"))
		if not locked:
			affection_card(card, actor)
		choice(card,"未解锁" if locked else "选择伙伴",func():
			if m.camp_goals.select_actor(actor):app.commit();app.close_modal(),"",locked)

func affection_card(card: VBoxContainer, actor: String, current: bool = false, compact: bool = false) -> void:
	var goals = app.model.camp_goals
	var value: int = goals.affection(actor)
	var milestone := "初见" if value < goals.AFFECTION_GREETING else "熟悉" if value < goals.AFFECTION_MAX else "亲近"
	text(card, "好感度 %d / %d · %s" % [value, goals.AFFECTION_MAX, milestone], 16)
	var meter := ProgressBar.new()
	meter.name = "AffectionProgress"
	meter.max_value = goals.AFFECTION_MAX
	meter.value = value
	meter.show_percentage = false
	meter.accessibility_name = "好感度"
	meter.custom_minimum_size.y = 10
	var track := StyleBoxFlat.new()
	track.bg_color = Color("e6d5b8")
	track.set_corner_radius_all(5)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color("ba665f")
	meter.add_theme_stylebox_override("background", track)
	meter.add_theme_stylebox_override("fill", fill)
	card.add_child(meter)
	if value < goals.AFFECTION_GREETING:
		text(card, "%d 点解锁主动招呼。%s" % [goals.AFFECTION_GREETING, "" if compact else "试试摸头、喂食或陪玩。"], 14)
	elif value < goals.AFFECTION_MAX:
		text(card, "%d 点解锁亲昵动作和合照。%s" % [goals.AFFECTION_MAX, "" if compact else "尝试新的互动可以增加好感度。"], 14)
	elif current:
		var actions := card_grid(card, 2, true)
		menu_button(actions, "亲昵互动", func():
			app.close_modal()
			if goals.show_affection("close"):
				app.desktop_view.refresh()
				if actor == "bell":app.audio.sound("bell_chime", false)
		, "heart_icon")
		var saved: bool = actor in app.model.state.camp.companion_affection.photos
		menu_button(actions, "查看合照" if saved else "拍合照", func():
			if saved:
				companion_photo(actor)
			elif not app.save_failure and not app.store.blocked and goals.take_photo(actor) and app.commit("合照已收入相册", ""):
				companion_photo(actor)
		, "s4_report")

func companion_photo(actor: String) -> void:
	var reaction: Dictionary = app.model.camp_goals.REACTIONS[actor]
	var spec: Dictionary = reaction.photo
	var body: VBoxContainer = app.open_companion_menu(spec.title, true, 460) if app.small_mode() else page(spec.title)
	var card := info_card(body, app.model.lookup(app.model.data.guardians, actor).name + "与团子兔", spec.text)
	var print_area := Control.new()
	print_area.custom_minimum_size = Vector2(288, 172)
	print_area.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	print_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(print_area)
	app.panel(print_area, Rect2(0, 0, 288, 172), Color("ffefd6")).mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.picture(print_area, "desktop_island", Rect2(6, 7, 276, 150))
	var bunny: SpriteFrames = app.art.actor_frames("bunny")
	app.picture(print_area, "bunny_portrait", Rect2(72, 73, 93, 66)).texture = bunny.get_frame_texture("idle", 1)
	var frames: SpriteFrames = app.art.life_frames(actor)
	var pose: TextureRect = app.picture(print_area, "heart_icon", Rect2(spec.x, 30, 110, 110))
	pose.texture = frames.get_frame_texture(spec.clip, mini(spec.frame, frames.get_frame_count(spec.clip) - 1))
	pose.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	app.picture(print_area, reaction.get("trim", "heart_icon"), Rect2(136, 34, 24, 24))
	menu_button(app.modal_actions, "返回相册", collections).tooltip_text=""
func cooking() -> void:
	var m=app.model;var c=m.state.camp;var body=page("料理台 · 库存%d/6" % m.camp_goals.meal_total())
	var recipes := card_grid(body, 2)
	for r in m.s5.recipes:
		var needs=[]
		for key in r.materials:needs.append({"leaf":"叶菜","root":"萝卜","bean":"毛豆"}[key]+str(r.materials[key]))
		var card:=info_card(recipes,r.name,"材料 %s · 已有 %d 份" % [" + ".join(needs),c.meals[r.id]],app.art.texture("s5_meal_"+r.id))
		choice(card,"制作 1 份",func():
			if m.camp_goals.cook_once(r.id):app.commit(r.name+"制作完成 · 成品+1","s5_cook_done");cooking()
			else:app.notify("材料不足或成品已满6份，未扣材料"))
	choice(body,"喂食选择",food)
	choice(body,"返回种植菜单",func():garden_menu("种植"))
func food() -> void:
	var m=app.model;var body=page("喂食 · 当前伙伴会吃什么")
	var actor: String = m.state.camp.selected_companion_id
	var known_favorite: String = m.s5.favorite_meals[actor] if m.camp_goals.knows_favorite(actor) else ""
	var snack:=info_card(body,"免费小点心","不限次数",app.art.texture("s5_camp_snack"))
	choice(snack,"喂食",func():app.close_modal();app.desktop_view.feed_selected("snack"))
	for r in m.s5.recipes:
		var stock: int=m.state.camp.meals[r.id]
		var card:=info_card(body,r.name + (" · 最喜欢" if r.id == known_favorite else ""),"消耗成品 1 份 · 库存 %d 份" % stock,app.art.texture("s5_meal_"+r.id))
		choice(card,"喂食",func():app.close_modal();app.desktop_view.feed_selected(r.id),"",stock<=0)
	if app.model.state.mode == "pet":
		for id in m.state.profile.crops:
			var stock: int = app.desktop_view.crop_stock(id)
			var crop := info_card(body, m.crop_name(id), "小院库存 %d 份" % stock, app.art.texture("crop_" + id))
			choice(crop, "喂食", func():app.close_modal();app.desktop_view.feed_selected(id), "", stock <= 0)

func pet_furniture() -> void:
	var pet = app.desktop_view.pet_life
	if not is_instance_valid(pet):
		return
	var body := page("桌面家具")
	var collection: Array = pet.life.furniture
	for id in pet.Profiles.FURNITURE_ART:
		var spec: Dictionary = pet.Profiles.FURNITURE[id]
		var card := info_card(body, spec.name, spec.hint, app.art.texture(spec.icon))
		if id == pet.life.placed:
			choice(card, "已摆放 · 收起", func():
				pet.remove_prop(true)
				pet_furniture())
		elif id in collection:
			choice(card, "摆到桌面", func():
				app.close_modal()
				pet.show_furniture(id))
		else:
			choice(card, "购买 · %s 金币" % app.model.Economy.format(app.model.Economy.shop_price(spec.price)), func():
				if app.save_failure or app.store.blocked:
					return
				var result: String = app.model.camp_goals.buy_furniture(id)
				if result.is_empty():
					app.commit("已永久收入家具", "")
					pet_furniture()
				else:
					app.notify(result)
			, "", app.model.state.profile.coins < app.model.Economy.shop_price(spec.price) or app.save_failure or app.store.blocked)
	menu_button(app.modal_actions, "返回桌宠菜单", pet_menu)

func pet_modes() -> void:
	var pet = app.desktop_view.pet_life
	if not is_instance_valid(pet):
		return
	var body := page("陪伴模式")
	var activity_card := info_card(body, "桌宠活跃度", "影响自主走动与探索。")
	var level := OptionButton.new()
	var levels: Array = pet.Profiles.ACTIVITY.keys()
	for id in levels:
		level.add_item(pet.Profiles.ACTIVITY[id])
	level.select(levels.find(pet.life.activity))
	level.item_selected.connect(func(index: int): pet.set_activity(levels[index]))
	activity_card.add_child(level)
	var descriptions := {
		"free": "散步、探索，主动使用玩具和家具。",
		"quiet": "减少走动，以观察、呼吸和小憩为主。",
		"focus": "安静陪伴，可启动专注计时。",
		"rest": "优先打盹，恢复精力。"
	}
	for id in pet.Profiles.MODES:
		var card := info_card(body, pet.Profiles.MODES[id], descriptions[id], app.art.texture("rest_mat"))
		choice(card, "当前模式" if pet.life.mode == id else "切换", func():
			app.close_modal()
			pet.set_mode(id)
		, "", pet.life.mode == id)
		if id == "focus":
			var text := "开始 25 分钟"
			if pet.focus_left > 0:
				text = "重新开始 · 还剩 %d 分钟" % ceili(pet.focus_left / 60.0)
			choice(card, text, func():app.close_modal();pet.start_focus(25))
			if pet.focus_left > 0:
				choice(card, "结束计时", func():app.close_modal();pet.set_mode("focus"))
	menu_button(app.modal_actions, "返回桌宠菜单", pet_menu)

func pet_journal(actor: String) -> void:
	var profiles = app.model.camp_goals.PetProfiles
	var life: Dictionary = app.model.state.camp.pet_life
	var record: Dictionary = life.actors.get(actor, {"bond": 0, "mood": 72, "fullness": 76, "energy": 82, "seen": []})
	var body := page("生活图鉴")
	var picker := OptionButton.new()
	var available: Array = app.model.state.profile.unlocked.filter(func(id): return profiles.ACTORS.has(id))
	for id in available:
		picker.add_item(app.model.lookup(app.model.data.guardians, id).name)
	picker.select(available.find(actor))
	picker.item_selected.connect(func(index: int):pet_journal.call_deferred(available[index]))
	body.add_child(picker)
	var status := "亲密度 %d　心情 %d　饱腹 %d　精力 %d" % [record.bond, record.mood, record.fullness, record.energy]
	var notes := info_card(body, "陪伴记录", status, app.art.portrait(actor))
	var pet = app.desktop_view.pet_life
	if is_instance_valid(pet) and pet.actor == actor:
		var has_special: bool = record.bond >= profiles.BOND_SPECIAL
		choice(notes, "专属互动" if has_special else "亲密度 %d 解锁专属互动" % profiles.BOND_SPECIAL, func():
			app.close_modal()
			pet.special()
		, "", not has_special)
		if record.bond >= profiles.BOND_MEMENTO:
			choice(notes, "展示伙伴纪念徽记", func():
				app.close_modal()
				pet.show_memento())
	for id in profiles.EVENTS:
		if id.begins_with("toy:") and id != "toy:" + profiles.ACTORS[actor].toy:
			continue
		var seen: bool = id in record.seen
		if id.begins_with("furniture:") and id != "furniture:" + profiles.ACTORS[actor].furniture and not seen:
			continue
		if id in ["hungry", "bed"] and not seen:
			continue
		info_card(body, profiles.EVENTS[id], "已记录" if seen else "待发现", app.art.texture("heart_icon" if seen else "rest_mat"))
	menu_button(app.modal_actions, "返回桌宠菜单", pet_menu)

func play_menu() -> void:
	var body := page("小游戏", false, true, 960)
	var compact: bool = app.small_mode()
	var scroll := body.get_parent() as ScrollContainer
	var tabs := HBoxContainer.new()
	tabs.name = "ArcadeTabs"
	tabs.add_theme_constant_override("separation", 8)
	var layout := scroll.get_parent()
	if compact:
		layout.add_child(tabs)
		layout.move_child(tabs, scroll.get_index())
	else:
		# The main popup measures its first child as a single fixed header.
		var title := layout.get_child(0)
		var header := VBoxContainer.new()
		header.add_theme_constant_override("separation", 10)
		layout.add_child(header)
		layout.move_child(header, 0)
		title.reparent(header, false)
		header.add_child(tabs)

	var sections := Registry.categories()
	if app.model.state.mode in ["pet", "garden"] and not app.desktop_view.activity_open():
		sections.append("陪伴互动")
	var group := ButtonGroup.new()
	var active := Registry.game(Registry.session_kind(app.model.state.camp))
	var selected_section: String = active.get("category", Registry.CABINET)
	for section in sections:
		var tab := menu_button(tabs, section, _show_play_section.bind(body, scroll, section))
		tab.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.custom_minimum_size.y = 42
		tab.toggle_mode = true
		tab.button_group = group
		tab.set_pressed_no_signal(section == selected_section)
		var selected := StyleBoxFlat.new()
		selected.bg_color = Color("6a4936")
		selected.border_color = Color("9c704d")
		selected.set_border_width_all(1)
		selected.set_corner_radius_all(10)
		for state in ["pressed", "hover_pressed"]:
			tab.add_theme_stylebox_override(state, selected)
		tab.add_theme_color_override("font_pressed_color", Color("fff1d9"))
		tab.add_theme_color_override("font_hover_pressed_color", Color("fff1d9"))
	_show_play_section(body, scroll, selected_section)

func _show_play_section(body: VBoxContainer, scroll: ScrollContainer, section: String) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	match section:
		Registry.CABINET:
			var wallet := info_card(body, "金币余额  %s" % app.model.Economy.format(app.model.state.profile.coins), "", null, Color("f4e4bf"), 8)
			wallet.get_parent().name = "ArcadeWallet"
			build_arcade_cards(body, section)
		Registry.CHALLENGE:
			build_arcade_cards(body, section)
			var rules := info_card(card_section(body, "挑战说明"), "奖励与操作", "金币按各游戏的规则结算，达标补给见游戏内说明。\nEsc 退出，Ctrl＋滚轮调整小游戏窗口。", null, QUIET_TINT)
			var easy := choice(rules, "", func(): _toggle_arcade_easy(rules))
			_update_arcade_easy_label(easy)
		"陪伴互动":
			_play_toys(body)
		_:
			build_arcade_cards(body, section)
	if app.small_mode():
		app.fit_companion_menu.call_deferred(body)
	else:
		app.fit_content_modal.call_deferred()

func build_arcade_cards(body: VBoxContainer, category: String) -> void:
	var grid := card_grid(body, 3)
	for entry in Registry.entries(category):
		game_card(grid, entry)

func companion_toys_menu() -> void:
	var body := page("陪伴玩具")
	_play_toys(body)
	menu_button(app.modal_actions, "返回桌宠菜单", pet_menu)

func _play_toys(body: VBoxContainer) -> void:
	var tint := Color("fff0e6")
	var leaf := info_card(body, "逗叶片", "拖动叶片让伙伴追着看，松手看看它的反应。右键叶片可随时收起。", app.art.texture("crop_leafy"), tint)
	_fit_arcade_action(menu_button(leaf, "拿出叶片", start_companion_toy.bind("leaf")))
	for id in app.model.state.camp.companion_affection.toys:
		if app.model.state.mode != "pet" and id not in ["bell_ball", "pinwheel"]:
			continue
		var toy: Dictionary = app.model.camp_goals.TOYS[id]
		var card := info_card(body, toy.name, toy.description, null, tint)
		var icon := CompanionToy.new()
		icon.kind = id
		icon.custom_minimum_size = Vector2(36, 36)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var heading := card.get_child(0)
		heading.add_child(icon)
		heading.move_child(icon, 0)
		var action := menu_button(card, "拿出" + toy.name, start_companion_toy.bind(id))
		_fit_arcade_action(action)

func _toggle_arcade_easy(rules: VBoxContainer) -> void:
	app.model.state.settings.easy_play = not app.model.state.settings.easy_play
	_update_arcade_easy_label(rules.get_child(rules.get_child_count() - 1))
	app.commit("辅助选项已保存")

func _update_arcade_easy_label(button: Button) -> void:
	button.text = "轻松模式 · " + ("已开启" if app.model.state.settings.easy_play else "已关闭")
	button.tooltip_text = button.text

func _fit_arcade_action(button: Button) -> void:
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.custom_minimum_size = Vector2(70, 38)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.autowrap_mode = TextServer.AUTOWRAP_OFF

func start_companion_toy(id: String) -> void:
	app.close_modal()
	app.desktop_view.start_leaf_play(id)

func fruit_prizes(round: Dictionary) -> void:
	var rules = Arcade.Slots
	var fruit_table: bool = round.kind == rules.FRUIT
	var body = page(("水果机 · 规则与结果") if fruit_table else ("老虎机 · 派彩概率"))
	if round.spun:
		var cost: int = rules.bet_total(round.staked) if fruit_table else int(round.round_stake)
		info_card(body, RewardText.net_title(round.paid - cost, "金币"),
			RewardText.net_detail(round.paid, cost, app.model.state.profile.coins, "金币"))
	if not fruit_table:
		var counts: Array = rules.reel_distribution()
		var denominator: int = rules.bet_total(counts)
		var schedule: Dictionary = rules.schedule.reels
		var mean := 0.0
		var table_text := PackedStringArray()
		for i in range(counts.size()):
			var factor := float(schedule.payout_numerators[i]) / float(schedule.payout_denominator)
			mean += counts[i] * factor
			table_text.append("%d 线   %.4f%%   ×%s" % [i, 100.0 * counts[i] / denominator, str(factor)])
		info_card(body, "九格各自等概率抽取三种符号", "横、竖、斜共八条线。每条几何线只计一次。长期理论毛返还率 %.4f%%。" % (100.0 * mean / denominator))
		info_card(body, "连线数 · 盘面概率 · 派彩倍率", "\n".join(table_text))
		return
	if round.spun:
		var special: String = round.special
		if not special.is_empty():
			text(body, "超级大奖 · 大篮球鸡" if special == rules.CHICKEN_SUPER else rules.SPECIAL_NAMES[special], 18)
		var lamps: Array = round.gifts if not round.gifts.is_empty() else [round.stop]
		var awards := FruitResult.awards(round)
		var base: int = rules.chicken_base(round)
		if base > 0:
			info_card(body, "小篮球鸡 · 主停奖励", "获得 %s 金币" % FruitResult.coin_text(mini(int(round.paid), base)),
				app.art.portrait(rules.FRUIT_ACTORS[0]))
		for i in range(lamps.size()):
			var tile: Array = rules.TRACK[int(lamps[i])]
			var actor: int = int(tile[0])
			if actor == rules.REPLAY:
				info_card(body, "抽奖格", "列车经过，继续向前。", app.art.portrait(rules.REPLAY_ACTOR))
				continue
			var factor: int = int(tile[1]) * (int(rules.schedule.fruit.super_factor) if special == "super" else 1)
			var credited := int(round.paid) if awards.is_empty() else awards[i]
			info_card(body, rules.FRUIT_LABELS[actor], "该项投入 %d 金币 · ×%d · 获得 %s 金币" % [
				round.staked[actor], factor, FruitResult.coin_text(credited)], app.art.portrait(rules.FRUIT_ACTORS[actor]))
	var draw_weight := 0
	for lamp in rules.draw_cells():
		draw_weight += int(rules.TRACK[lamp][2])
	text(body, "抽奖格合计 %.4f%% · 下列为停在抽奖格后的概率" % (100.0 * draw_weight / rules.stop_weight), 18)
	var branches: Dictionary = rules.schedule.fruit.branches
	var branch_total: int = rules.bet_total(branches.values())
	info_card(body, "随机大图 · %.2f%%" % (100.0 * branches.large_lamp / branch_total),
		"在 %d 个大图格中等概率抽一个，按该格倍率派彩。" % rules.large_lamps().size())
	for special in rules.SPECIAL_NAMES:
		var description: String = rules.SPECIAL_RULES[special]
		if special in ["large_triple", "small_triple"]:
			var prizes := PackedStringArray()
			for lamp in rules.SPECIAL_LAMPS[special]:
				var tile: Array = rules.TRACK[int(lamp)]
				prizes.append("%s ×%d" % [rules.FRUIT_LABELS[int(tile[0])], tile[1]])
			description = "、".join(prizes)
		info_card(body, "%s · %.2f%%" % [rules.SPECIAL_NAMES[special], 100.0 * branches[special] / branch_total], description)
	info_card(body, "小篮球鸡", "主灯停在两侧篮球鸡时，先保留本格奖励，再按上方四种大奖的原概率额外抽一次。")
	info_card(body, "大篮球鸡", "主灯停在中间篮球鸡时，从下一格起顺时针逐格派彩，共 24 格。")
	text(body, "从机台左上角顺时针 · 主停概率与格子倍率", 18)
	var grid = card_grid(body, 2)
	for i in range(rules.TRACK.size()):
		var tile: Array = rules.TRACK[i]
		var actor: int = int(tile[0])
		var title: String = rules.REPLAY_LABEL if actor == rules.REPLAY else rules.FRUIT_LABELS[actor]
		var detail := "%.4f%%" % (100.0 * tile[2] / rules.stop_weight)
		detail += " · 抽奖格" if actor == rules.REPLAY else " · ×%d" % tile[1]
		info_card(grid, "%d · %s" % [i + 1, title], detail)


func game_card(grid: GridContainer, entry: Dictionary) -> void:
	var kind: String = entry.id
	var tint := Color("fff4db") if entry.category == Registry.CABINET else Color("f4f6e7")
	var card := info_card(grid, tr(entry.title), tr(entry.description), Registry.cover(entry, app.art), tint, 8)
	var summary := Registry.statistics(entry, app.model)
	if Arcade.GOALS.has(kind) and not entry.levels:
		var goals: Array = Arcade.GOALS[kind]
		summary = "达标 %d / %d 分 · %s" % [goals[0], goals[1], summary]
	if not summary.is_empty():
		var score := text(card, summary, 14)
		card.move_child(score, 1)
		score.add_theme_color_override("font_color", Color("57653c"))
	if app.model.Cosmetics.ARCADE_TOKENS.has(kind):
		var shop = app.model.cosmetic_shop
		var reward: Dictionary = shop.ARCADE_TOKENS[kind]
		text(card, "单局 %d 分获得 1 枚%s，可兑换%s。" % [reward.score, reward.name, shop.by_id[reward.item].name], 14)
	var active := Registry.session_kind(app.model.state.camp)
	var resume: bool = active == kind and not entry.resume.is_empty()
	var caption := Registry.action_label(entry, app.model, resume)
	var enabled := Registry.enabled(entry, app.model) and (active.is_empty() or resume)
	if entry.handler == "open_card_cabinet" and app.desktop_view.activity_open():
		enabled = false
	var action := menu_button(card, caption, app.start_arcade_game.bind(kind), "", not enabled)
	action.name = "Arcade_" + kind
	action.tooltip_text = tr(entry.title)
	_fit_arcade_action(action)
	if enabled and entry.resume == "checkpoint" and active.is_empty():
		var checkpoint: int = app.model.camp_goals.breakout_checkpoint()
		if checkpoint > 1:
			_fit_arcade_action(menu_button(card, "续玩第 %d 关" % checkpoint, app.start_arcade_game.bind(kind, checkpoint)))

func collections(section: String = "photo") -> void:
	var m = app.model
	var c: Dictionary = m.state.camp
	var body := page("相册" if section == "photo" else WISH_REWARDS[section])
	var rewards: Array = m.rules.wishes.filter(func(w): return w.id in c.claimed and w.reward_kind == section)
	match section:
		"photo":
			if rewards.is_empty() and c.companion_affection.photos.is_empty():
				info_card(body, "相册还是空的", "完成有照片奖励的心愿，或和亲近的伙伴拍合照。")
			for w in rewards:
				var card := info_card(body, w.title, "心愿照片", app.art.texture(w.reward_alias))
				choice(card, "查看照片", story.bind(w, true)).tooltip_text=""
			for actor in m.guardian_ids_by_food():
				if actor not in c.companion_affection.photos:
					continue
				var card := info_card(body, m.lookup(m.data.guardians, actor).name + "与团子兔", "伙伴合照", app.art.portrait(actor))
				choice(card, "查看合照", companion_photo.bind(actor)).tooltip_text=""
		"hanging":
			if m.state.profile.decor.is_empty():
				info_card(body, "还没有挂饰", "完成有挂饰奖励的心愿，或在塔防主线获得摆件。")
			else:
				for slot in DECOR_POSITIONS:
					var current: String = c.decor_slots[slot]
					var icon: Texture2D = app.art.texture(current) if not current.is_empty() else null
					var card := info_card(body, DECOR_POSITIONS[slot], "空位" if current.is_empty() else decor_name(current), icon)
					choice(card, "布置挂饰" if current.is_empty() else "更换或取下", decor.bind(slot)).tooltip_text=""
		"theme":
			if rewards.is_empty():
				info_card(body, "还没有收藏的配色", "完成奖励为小院配色的伙伴心愿，即可更换小院背景。")
			var original := info_card(body, "默认小院", "", app.art.texture("desktop_island"))
			choice(original, "当前配色" if c.theme.is_empty() else "使用默认配色", set_garden_theme.bind(""), "", c.theme.is_empty())
			for w in rewards:
				var card := info_card(body, w.title, "", app.art.texture(w.reward_alias))
				var active: bool = c.theme == w.reward_alias
				choice(card, "当前配色" if active else "使用这个配色", set_garden_theme.bind(w.reward_alias), "", active)
	if m.state.mode == "garden":
		menu_button(app.modal_actions, "返回收藏", garden_menu.bind("收藏")).tooltip_text=""

func set_garden_theme(alias: String) -> void:
	app.model.state.camp.theme = alias
	if app.commit("已更换小院配色"):
		collections("theme")

func story(w: Dictionary, from_album: bool = false) -> void:
	var body: VBoxContainer = app.open_companion_menu(w.title, true, 460) if app.small_mode() else page(w.title)
	var caption: String = WISH_REWARDS[w.reward_kind]
	var note: String = {"photo":"可在相册查看。","hanging":"可在收藏的「挂饰」中布置。","theme":"可在收藏的「小院配色」中使用。"}[w.reward_kind]
	var card=info_card(body,"心愿"+caption, w.story if from_album else note+"\n"+w.story)
	var image=TextureRect.new()
	image.texture=app.art.texture(w.reward_alias)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size.y=118 if app.small_mode() else 280
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(image)
	if from_album:
		menu_button(app.modal_actions, "返回相册", collections).tooltip_text=""
func guide() -> void:
	var body:=page("帮助")
	menu_button(card_section(body,"进度"),"成就",achievements.bind(guide),"s3_badge_c01")
	info_card(body,"小院","左键点击田地可播种、浇水或收获，右键可选种和开启自动种植。菜单的「仓库」显示蔬菜库存，「收藏」可以接受心愿、查看相册或布置挂饰。",app.art.texture("s5_mode_garden"))
	info_card(body,"桌宠","左键摸摸，右键打开菜单，拖动调整位置。选中食物后会立即喂食。Ctrl＋滚轮调整窗口大小。",app.art.texture("s5_mode_pet"))
	info_card(body,"小游戏","主战场和小院点「小游戏」，桌宠右键打开菜单。从主战场开始的小游戏，退出后会返回战场。",app.art.texture("s5_camp_ball"))
	app.model.state.camp.intro_seen=true
func reports() -> void:
	var body=page("最近三场战报",false,true,720)
	var battle: Dictionary=app.model.state.battle
	var history: Array=app.model.state.profile.reports.duplicate()
	var has_live: bool=battle.has("report") and not battle.get("report_saved",false)
	if has_live:history.push_front(battle.report)
	if history.is_empty():
		info_card(body,"暂无战报","开始一场守护后，就能在这里查看战斗记录。",app.art.texture("s4_report"))
		return
	for index in range(mini(3,history.size())):
		var report: Dictionary=history[index]
		var live: bool=has_live and index==0
		var card=report_header(body,report,live)
		var stats=card_grid(card,3)
		for entry in [["有效伤害",report.get("damage",0)],["实际治疗",report.get("heal",0)],["漏防次数",report.get("leaks",[]).size()]]:
			var metric=VBoxContainer.new()
			metric.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			stats.add_child(metric)
			text(metric,str(entry[1]),21).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			text(metric,entry[0],14).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		choice(card,"查看详情",report_detail.bind(report,live))

func report_header(body: VBoxContainer, report: Dictionary, live: bool) -> VBoxContainer:
	var model=app.model
	var battle: Dictionary=model.state.battle
	var level_id: String=report.get("level","")
	var level: Dictionary=model.level() if live else model.level(level_id) if not level_id.is_empty() else {}
	var phase: String=battle.phase if live else report.get("outcome","")
	var status: String={"prep":"布阵中","battle":"守护中","reward":"待选奖励","goal":"待完成目标","victory":"守住了","defeat":"未守住"}.get(phase,"已记录")
	var tint: Color={"victory":Color("edf3dc"),"defeat":Color("f9e8de")}.get(phase,Color("fff9eb"))
	var card=info_card(body,level.get("name",level_id if not level_id.is_empty() else "守护记录"),"",app.art.texture("s4_report"),tint)
	var badge=app.label(card.get_child(0),status,Vector2.ZERO,15)
	badge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color",Color("963e2b") if phase=="defeat" else Color("3e6633") if phase=="victory" else Color("735735"))
	var route_id: String=report.get("route","")
	var recipe: Dictionary=level.get("recipe",{})
	if recipe.get("id","")!=route_id:recipe=model.lookup(model.s5.routes,route_id)
	var route_name: String=recipe.get("name",route_id) if not route_id.is_empty() else "旧版关卡"
	var tags: PackedStringArray=["本场" if live else "历史记录",level_id,"路线："+route_name]
	if report.get("retry",false):tags.append("重试")
	if report.get("elite",false):tags.append("精英")
	if level_id.is_empty():tags.remove_at(1)
	text(card," · ".join(tags),14)
	var goal: Dictionary=battle.get("goal",{}) if live else report.get("goal",{})
	if not goal.is_empty():
		var goal_name: String={"survive":"守住仓库","harvest":"收获作物","escort":"护送运菜车","dual":"守住双筐"}.get(goal.get("kind",""),"守护目标")
		var progress: String={"success":"已完成","needs_harvest":"等待收获","failed_harvest":"收获不足","basket_lost":"粮筐失守","cart_lost":"运菜车受损"}.get(goal.get("result",""),"未完成" if phase=="defeat" else "尚未完成")
		text(card,"主目标：%s · %s" % [goal_name,progress],15)
	return card

func report_detail(report: Dictionary, live: bool) -> void:
	var body=page("战报详情",false,true,720)
	var header=report_header(body,report,live)
	var goal: Dictionary=app.model.state.battle.get("goal",{}) if live else report.get("goal",{})
	if goal.get("kind")=="harvest":
		text(header,"已收获 %d / 2 株" % report.get("harvest",0),16)
	elif goal.get("kind")=="escort" and goal.has("cart"):
		text(header,"运菜车耐久 %d / 6" % goal.cart.hp,16)
	elif goal.get("kind")=="dual" and goal.get("hp",[]).size()==2:
		text(header,"上路粮筐 %d / 6　·　下路粮筐 %d / 6" % [goal.hp[0],goal.hp[1]],16)
	var grid=card_grid(body,1 if app.small_mode() else 2)
	var guard_stats=info_card(grid,"守卫表现","",null,Color("f4f1da"))
	text(guard_stats,"有效伤害　%d\n实际治疗　%d\n护盾吸收伤害　%d" % [report.get("damage",0),report.get("heal",0),report.get("shield_absorbed",0)])
	var support=info_card(grid,"战场支援","",null,Color("f4f1da"))
	if report.has("tool_hits"):
		text(support,"工具有效命中　%d\n后推距离　%d\n结界吸收伤害　%d\n收获作物　%d 株" % [report.tool_hits,int(report.get("push_distance",0)),report.get("seal_absorbed",0),report.get("harvest",0)])
	else:
		text(support,"使用指令　%d 次" % report.get("commands",[]).size())
	report_leaks(body,report)
	var back=menu_button(app.modal_actions,"返回战报列表",reports)
	back.size_flags_horizontal=Control.SIZE_FILL
	back.custom_minimum_size.x=140
	app.modal_actions.move_child(back,0)

func report_leaks(body: VBoxContainer, report: Dictionary) -> void:
	var leaks: Array=report.get("leaks",[])
	var losses={}
	var damage=0
	for leak in leaks:
		var wave: int=leak.get("wave",0)+1
		var lane: int=leak.get("lane",0)+1
		var key=Vector2i(wave,lane)
		if not losses.has(key):losses[key]=Vector2i.ZERO
		var amount: int=leak.get("amount",0)
		losses[key]+=Vector2i(1,amount)
		damage+=amount
	var card=info_card(body,"漏防与损失","",null,Color("fff0e2") if not leaks.is_empty() else Color("fff9eb"))
	text(card,"漏防 %d 次 · 实际损失 %d 点" % [leaks.size(),damage] if not leaks.is_empty() else "没有漏防记录。",16)
	if report.has("contacts"):
		text(card,"运菜车被接触 %d 次 · 粮筐受损 %d 次" % [report.contacts.size(),report.get("basket_damage",[]).size()],14)
	var keys: Array=losses.keys()
	keys.sort()
	for key in keys:
		var total: Vector2i=losses[key]
		text(card,"第 %d 波 · 第 %d 路　｜　漏防 %d 次 · 损失 %d 点" % [key.x,key.y,total.x,total.y],15)
