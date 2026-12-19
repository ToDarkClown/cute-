extends "res://scripts/garden_guard/s4_menus.gd"
const PartnerStars := preload("res://scripts/garden_guard/s7_partner_stars.gd")
const TalentTree=preload("res://scripts/garden_guard/s5_talent_tree.gd")
const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const Registry=preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const CardCollection=preload("res://scripts/garden_guard/s5_card_collection.gd")
const DexBook=preload("res://scripts/garden_guard/s5_card_dex_book.gd")
const Garden=preload("res://scripts/garden_guard/s5_garden.gd")
const FruitResult=preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")
const RewardText=preload("res://scripts/garden_guard/s5_reward_text.gd")
const Kit=preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal=Kit.Journal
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
func page(title: String, _camp: bool = false, dismiss: bool = true, width: float = 680, journal: bool = true) -> VBoxContainer:
	if app.small_mode():return app.open_companion_menu(title,dismiss,600)
	return app.open_content_modal(title, dismiss, width, 0.0, journal)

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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	section.add_child(row)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 17 + (2 if app.model.state.settings.large_text else 0))
	heading.add_theme_color_override("font_color", Kit.INK)
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(heading)
	var rail := Panel.new()
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.custom_minimum_size = Vector2(1, 4)
	rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rail.add_theme_stylebox_override("panel", Journal.style("rule_dotted"))
	row.add_child(rail)
	return section

func foldable_section(body: VBoxContainer, title: String) -> FoldableContainer:
	var fold := FoldableContainer.new()
	fold.title = title
	fold.add_theme_font_size_override("font_size", 16 + (2 if app.model.state.settings.large_text else 0))
	var card_norm := Journal.style("panel_card")
	var card_hover := Journal.style("panel_card_hover")
	var body_well := Journal.style("panel_well")
	if card_norm != null and card_hover != null and body_well != null:
		var title_box := card_norm.duplicate() as StyleBoxTexture
		title_box.set_content_margin_all(10)
		var hover_box := card_hover.duplicate() as StyleBoxTexture
		hover_box.set_content_margin_all(10)
		var well_box := body_well.duplicate() as StyleBoxTexture
		well_box.set_content_margin_all(10)
		fold.add_theme_stylebox_override("panel", well_box)
		for style_name in ["title_panel", "title_collapsed_panel"]:
			fold.add_theme_stylebox_override(style_name, title_box)
		for style_name in ["title_hover_panel", "title_collapsed_hover_panel"]:
			fold.add_theme_stylebox_override(style_name, hover_box)
		fold.add_theme_stylebox_override("focus", Journal.focus_ring(10))
	else:
		var panel := Kit.paper(Color("fff9eb"), Color("d8b895"), 10, 1)
		panel.set_content_margin_all(10)
		var hover := panel.duplicate() as StyleBoxFlat
		hover.bg_color = Color("f7e8cb")
		for style_name in ["panel", "title_panel", "title_collapsed_panel"]:
			fold.add_theme_stylebox_override(style_name, panel)
		for style_name in ["title_hover_panel", "title_collapsed_hover_panel"]:
			fold.add_theme_stylebox_override(style_name, hover)
		fold.add_theme_stylebox_override("focus", app.ui_theme.get_stylebox("focus", "Button"))
	for color_name in ["font_color", "collapsed_font_color", "hover_font_color"]:
		fold.add_theme_color_override(color_name, Color("493126"))
	fold.add_theme_constant_override("h_separation", 6)
	fold.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	body.add_child(fold)
	if not app.small_mode():
		fold.folding_changed.connect(func(_folded: bool): app.fit_content_modal.call_deferred())
	return fold

func info_card(parent: Container, title: String, description: String, icon: Texture2D = null, tint: Color = Color("fff9eb"), vertical_padding: int = 12, detail_ink: Color = Color("665447"), journal_id: String = "") -> VBoxContainer:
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
	var skin_id := journal_id
	if skin_id.is_empty() and not app.small_mode():
		if tint == FEATURE_TINT or tint == Color("e7edce") or tint == Color("e9ecd5") or tint == Kit.LEAF_SOFT:
			skin_id = "panel_card_selected"
		elif tint == QUIET_TINT or tint == Color("f7e7cc"):
			skin_id = "panel_card_hover"
		else:
			skin_id = "panel_card"
	if not skin_id.is_empty():
		var skin := Kit.Journal.style(skin_id)
		if skin != null:
			var copy := skin.duplicate() as StyleBoxTexture
			copy.content_margin_top = vertical_padding
			copy.content_margin_bottom = vertical_padding
			surface.add_theme_stylebox_override("panel", copy)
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
		detail.add_theme_color_override("font_color", detail_ink)
		detail.size_flags_vertical=Control.SIZE_EXPAND_FILL
	return content

func wave_details() -> void:
	var m=app.model
	var queue: Array=m.wave_queue()
	if queue.is_empty():return
	var boss_config: Dictionary = m.state.battle.get("mechanics", {}).get("boss", {})
	var boss: Dictionary = MechanismUI.Mechanics.boss_spec(boss_config, m.Balance.regional_boss_block_mode(m.state.battle), m.state.battle.level)
	var battle:Dictionary=m.state.battle
	var auto_gate:bool=m.Sluice.automatic(battle)
	var lane_count: int=2 if auto_gate else m.map_data().paths.size()
	var lanes: Array[Dictionary]=[]
	for i in range(lane_count):lanes.append({})
	for spawn in queue:
		var elite: bool=spawn.get("elite",false)
		var bonus: int=spawn.get("armor_bonus",0)
		var key: String=spawn.enemy+("|elite" if elite else "")+"|armor%d" % bonus
		if spawn.get("boss", false):key+="|boss"
		if spawn.get("cart_hunter", false):key+="|hunter"
		var throw_armor: int=spawn.get("throw_armor",0)
		if spawn.has("throw_damage"):key+="|throw%d:%d" % [spawn.throw_damage,throw_armor]
		var groups: Dictionary=lanes[int(spawn.lane)%2 if auto_gate else int(spawn.lane)]
		if not groups.has(key):groups[key]={"enemy":spawn.enemy,"elite":elite,"count":0,"armor_bonus":bonus,"throw_damage":spawn.get("throw_damage",0),"throw_armor":throw_armor,"boss":spawn.get("boss", false),"cart_hunter":spawn.get("cart_hunter", false)}
		groups[key].count+=1
	var body=page("第 %d/%d 波 · %d 只" % [m.state.battle.wave+1,m.level().waves.size(),queue.size()],false,true,1080 if lane_count>3 else 940 if lane_count==3 else 750)
	if auto_gate:
		text(body,m.Sluice.route_description(battle),15).name="SluiceRouteForecast"
	if battle.has("counterraid_choice") and int(battle.wave)<=m.CounterRaid.wave_index(battle):
		text(body,m.CounterRaid.forecast(battle),15).name="CounterRaidForecast"
	var pressure := preload("res://scripts/garden_guard/s7_wave_pressure.gd").forecast(m.level(), int(battle.wave), queue, lane_count)
	if not pressure.is_empty():
		text(body, pressure, 15).name = "WavePressureForecast"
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
		if auto_gate:title=["北门入口","南门入口"][lane]
		var first=INF;var times=[];var children=0
		for spawn in queue:
			if (int(spawn.lane)%2 if auto_gate else int(spawn.lane))==lane:
				first=minf(first,spawn.at_tick*.05)
				var enemy_name: String = boss.name if spawn.get("boss", false) else m.definition(spawn.enemy,false).name
				var subtype: String = throw_label(spawn.get("throw_damage",0)) if spawn.has("throw_damage") else " · 精英" if spawn.get("elite",false) else ""
				if spawn.has("ambush_progress"):subtype+=" · 道路 %d%% 伏击" % roundi(spawn.ambush_progress*100)
				elif spawn.get("cart_hunter",false):subtype+=" · 追车"
				times.append("%.2fs %s%s" % [spawn.at_tick*.05, enemy_name, subtype])
				if spawn.enemy=="sprout_slime":children+=2
		var hint="首只来客 %.2f 秒后入场 · 含分裂最多额外 +%d 只\n%s" % [first,children,"\n".join(times)] if total>0 else "本波无来客"
		info_card(section,title+"　%d 只" % total,hint if m.is_balance_v2() else "",null,Color("e9ecd5"))
		for group in lanes[lane].values():
			var enemy: Dictionary=m.definition(group.enemy,false).duplicate(true)
			if group.boss:
				info_card(section, boss.name, "生命 %d\n%s" % [boss.get("hp", boss_config.hp), boss.description], app.art.portrait(enemy.actor), Color("f7e7cc"))
				continue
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
			if group.cart_hunter:
				text(card,"会攻击近处的运菜车，先用沿路守卫阻挡。",14)
			if group.enemy==m.Balance.SHELL_THROWER:
				app.s4_menu.text(card,"蓄力 1.2 秒 · 种子飞行 0.5 秒 · 投出后行进 2 秒再蓄力",14)
			elif group.enemy==m.Balance.CHESTNUT:
				app.s4_menu.text(card,"火栗蓄力 1 秒 · 只打守卫 · 看见火苗就知道谁在灼烧。",14)
			elif group.throw_damage>0:
				app.s4_menu.text(card,"进入战场前两格内锁定最近的后排，蓄力 1.2 秒（大嘴挡住它也能投，赶跑可打断）。",14)

func throw_label(damage: int) -> String:
	return " · 远投 %d 物理" % damage if damage>0 else ""

func wave_stats(card: VBoxContainer, enemy: Dictionary, elite: bool) -> void:
	if app.model.is_balance_v2():
		var m=app.model;var hp=ceili(enemy.hp*m.state.battle.hp_multiplier*(1.6 if elite else 1.0))
		var stats: Label
		if enemy.id in [m.Balance.SHELL_THROWER,m.Balance.CHESTNUT]:
			stats=text(card,"生命 %d · 物抗%d%% / 术抗%d%%\n移速 %d · 漏防 %d" % [hp,enemy.physical_resist_pct,enemy.arcane_resist_pct,enemy.speed,enemy.leak],14)
		else:
			stats=text(card,"生命 %d · 物抗%d%% / 术抗%d%%\n攻击%d物理 / %.2f秒 · 移速%d · 漏防%d" % [hp,enemy.physical_resist_pct,enemy.arcane_resist_pct,ceili(enemy.damage*(1.2 if elite else 1.0)),enemy.interval_ticks*.05,enemy.speed,enemy.leak+(1 if elite else 0)],14)
		stats.name = "WaveCombatStats"
		if enemy.id==m.S5Combat.Clover.ID and m.S5Combat.Clover.active(m.state.battle):
			text(card,m.S5Combat.Clover.text_for("wave"),14)
			text(card,m.S5Combat.Clover.text_for("counter"),14)
			return
		text(card,m.Balance.codex_enemy_skill(enemy.id, enemy.skill),14)
		text(card,"应对："+m.Balance.codex_enemy_counter(enemy.id, enemy.counter,m),14)
		return
	var m=app.model
	var row := HBoxContainer.new()
	row.name="WaveStats"
	row.add_theme_constant_override("separation",8)
	card.add_child(row)
	var hp := ceili(enemy.hp*m.state.battle.get("hp_multiplier",1.0)*(1.5 if elite else 1.0))
	wave_stat(row,"color/heart",str(hp),"生命 %d" % hp)
	var armor: int=enemy.get("armor",0)
	wave_stat(row,"armor_icon",str(armor),"护甲 %d：每次受到伤害减少 %d 点，至少受到 1 点伤害。" % [armor,armor])
	if enemy.get("can_split",false):
		wave_stat(row,"color/sprout","×2","被赶跑后分裂成 2 只小花苞团子")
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
		icon.texture = Journal.texture(alias) if alias.begins_with("color/") or alias.begins_with("mono/") else app.art.texture(alias)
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
	if not alias.is_empty():
		var is_journal := alias.begins_with("color/") or alias.begins_with("mono/") or alias.begins_with("badge_")
		btn.icon = Journal.texture(alias) if is_journal else app.art.texture(alias)
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 22 if is_journal else 30)
	btn.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	btn.tooltip_text=title
	if title.ends_with(" 金币"):
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			btn.add_theme_color_override(state, Kit.COIN_INK)
	if app.small_mode():
		btn.theme_type_variation="CompanionMenuButton"
		btn.remove_theme_font_size_override("font_size")
		btn.custom_minimum_size.y=50
		btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
		btn.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	else:
		btn.theme_type_variation="JournalSecondary"
	return btn

## S6 桌宠第一阶段：两个模式各用一份入口配置，共用同一套紧凑菜单组件。
## 旧的大型管理面板与收藏/商城/小游戏入口不再出现在桌宠侧。
var pet_ui: RefCounted

func pet_menu_ui() -> RefCounted:
	if pet_ui == null:
		pet_ui = load("res://scripts/garden_guard/s6_pet_menu.gd").new(app)
	return pet_ui

func typing_menu() -> void:
	pet_menu_ui().show_typing()

func pet_menu() -> void:
	pet_menu_ui().show_pet()

func mission(level_id: String, scroll_offset: int = 0) -> void:
	var m=app.model
	if pending_level!=level_id:pending_level=level_id;pending_modifier="";pending_elite=false
	if pending_modifier=="dual":pending_modifier=""
	var level: Dictionary=m.level(level_id)
	var campaign: bool=m.campaign.is_campaign(level_id)
	var body=page("挑战重打 · 自选条件重打「"+level.name+"」",false,false,1010)
	var row=app.modal_actions
	var scroll: ScrollContainer=app.content_scroll
	var recipes: Array=[level.recipe.name] if campaign else level.route_pool.map(func(id):return m.lookup(m.s5.routes,id).name)
	var lanes: int=level.recipe.variants[0].paths.size() if campaign else 2
	var goal: String={"survive":"守住仓库","harvest":"收获2株并守住末波","escort":"护送 6 耐久运菜车","dual":"守住两个 6 耐久粮筐"}[level.goal]
	if MechanismUI.active(level.get("mechanics", {})):
		goal="出征配置"
	var modifier: Dictionary=m.lookup(m.rules.modifiers,pending_modifier)
	var food: int=level.initial_food+modifier.get("initial_food_delta",0)+m.starting_food_bonus(m.state.profile.tree)
	var entrances := "%d 个入口 · 分批错峰进攻" % lanes
	info_card(body,goal,"%s · %d波 · 最多%d位守卫 · 开局%d粮 · 出征补给 %d/3（1份换1点基地护盾）\n路线：%s。确认出征后记录路线，同种子重试保留布局。" % [entrances,level.waves.size(),level.team_cap,food,m.state.profile.supply,"、".join(recipes)],Journal.texture("color/play"),FEATURE_TINT)
	if MechanismUI.active(level.get("mechanics", {})):
		MechanismUI.add_briefing(self, body, m, level)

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
	var elite_hint := "第 2 波追加 1 只精英犰狳，击败并守住该波可多领一次改良。"
	if elite_locked:
		elite_hint+="\n本关不可开启。" if level_id in ["L01","L02"] else "\n通关 L03 后可开启。"
	var elite=info_card(options,"精英来访",elite_hint,app.art.texture("s4_elite_badge"))
	choice(elite,"已开启 · 点击关闭" if pending_elite else "已关闭 · 点击开启" if not elite_locked else "未解锁",func():
		pending_elite=not pending_elite
		mission(level_id,scroll.scroll_vertical),"",elite_locked)
	var tree=info_card(options,"萝卜天赋树","战斗加成从下次出征生效。",Journal.texture("color/sprout"))
	text(tree, "持有 %s 金币" % m.Economy.format(m.state.profile.coins)).add_theme_color_override("font_color", Kit.COIN_INK)
	choice(tree,"查看天赋树",func():var position=scroll.scroll_vertical;talents(func():mission(level_id,position)))
	var go_plain := menu_button(row,"不带补给 · 出征",func():app.start_configured_mission(false, level_id, pending_modifier, pending_elite),"color/play")
	go_plain.theme_type_variation = "JournalPrimaryAction"
	var go_supply := menu_button(row,"带1份补给 · 出征",func():app.start_configured_mission(true, level_id, pending_modifier, pending_elite),"color/shield")
	go_supply.theme_type_variation = "JournalAccent"
	go_supply.disabled = m.state.profile.supply < 1
	menu_button(row,"取消",app.close_modal)
	if scroll_offset>0:scroll.set_deferred("scroll_vertical",scroll_offset)
func preview(id: String, kind: String) -> Dictionary:
	var m=app.model;var b=m.state.battle;var spec=m.lookup(m.rules.forms,id) if kind=="form" else m.lookup(m.data.upgrades,id)
	if kind == "form" and m.RouteUpgrades.CARDS.has(id):
		var route_card: Dictionary = m.RouteUpgrades.display(m,id)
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
	if id=="repair":changes=["立即修补 2 点耐久 · 最多 10" if not m.is_s5() or b.goal.kind!="dual" else "最低耐久粮筐 +2 · 最多 6"]
	if id=="food_bonus":changes=["筹备粮 %d → %d" % [b.food,b.food+2]]
	if id=="harvest_bonus":changes=["每次主田收获 +1粮；叶菜按半粮累计" if m.half_leafy_bonus("leafy") else "每次主田收获 +1粮"]
	if id=="paper_shield":changes=["结界授盾 %d → %d" % [4 if b.form=="claude_fold" else 3,5 if b.form=="claude_fold" else 4]]
	if id=="harvest_guard":changes=["收获时普通冷却 −10帧"]
	if id=="last_basket":changes=["每波首次仓库损血 → 全体3盾"]
	if id=="deepseek_fan":changes=["震退目标 3 → 5","后推 48 → 32"]
	if id=="deepseek_pool":changes=["后推 → 地面减速30%","范围96 · 持续60帧"]
	if id=="claude_fold":changes=["授盾 3 → 4 · 伙伴3 → 2","触发半径 64 → 48"]
	if id=="claude_trap":changes=["授盾 → 不授盾","来客 3 → 4 · 减速30% → 40%","半径64 → 80 · 持续40 → 60帧"]
	if id=="bigmouth_bastion":changes=["接战 1 → 2","伤害 %d → %d" % [before.damage,after.damage]]
	if id=="mushroom_chain":changes=["赶跑主目标 → 追加爆散","最多 3 名来客 · 各 2 伤害"]
	if id=="mushroom_mycelium":changes=["伤害 %d → %d" % [before.damage,after.damage],"命中留下20%减速菌毯"]
	if id=="bell_resonance":changes=["间隔倍率 0.8 → 0.7","目标3 → 2 · 持续60 → 40帧"]
	if id=="bell_calm":changes=["攻速加成 → 每60帧授盾3","目标上限3 · 盾总上限6"]
	var limit=spec.get("effect",reward_description(id,kind))
	var limits={"bigmouth_bastion":"攻击 -1，可同时阻挡 2 名来客","bigmouth_counter":"受普通攻击才反击，冷却 1 秒","mushroom_chain":"赶跑主目标后追加爆散，不会继续连锁","mushroom_mycelium":"半径 60、持续 2 秒；多减速取最强","bell_resonance":"节拍更强，覆盖人数和时长减少","bell_calm":"不再加速；优先给缺盾伙伴加盾","deepseek_fan":"后推变短，但能波及更多来客","deepseek_pool":"取消后推；每位只留最新一处","claude_fold":"护盾更厚，覆盖人数与范围变小","claude_trap":"不加盾；来客减速延长至 3 秒","harvest_guard":"只缩短普攻、治疗和节拍冷却","last_basket":"每波一次；护盾抵挡不触发","paper_shield":"总盾上限 6","tidal_push":"最高 80；缓冲球印形态不适用"}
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

func selected_reward_summary(id: String, kind: String) -> String:
	var m = app.model
	if kind == "form" and m.RouteUpgrades.CARDS.has(id):
		var card: Dictionary = m.RouteUpgrades.display(m,id)
		return "%s · %s" % [card.title, card.change]
	if id == "field_rations":
		return "田间口粮 · 已获得 2 粮。"
	var spec: Dictionary = m.lookup(m.rules.forms if kind == "form" else m.active_data().upgrades, id)
	var effect: String = m.Balance.effect(m, id) if m.is_balance_v2() else ""
	if effect.is_empty():
		effect = spec.get("effect", reward_description(id, kind))
		match id:
			"repair":
				if m.state.battle.get("goal", {}).get("kind", "") == "dual":
					effect = "修补耐久最低的粮筐 2 点耐久，最多恢复至 6 点。"
			"harvest_bonus":
				if m.half_leafy_bonus("leafy"):
					effect = "每次主田收获 +1 粮，叶菜按半粮累计。"
	var actor: String = spec.get("actor", spec.get("target", ""))
	var title: String = spec.get("name", id)
	if actor in m.s5.companions:
		title += "（%s）" % m.definition(actor).name
	return "%s · %s" % [title, effect]

func chosen_reward_detail(id: String, kind: String) -> Dictionary:
	var m = app.model
	var b: Dictionary = m.state.battle
	if kind == "form" and m.RouteUpgrades.CARDS.has(id):
		var route_card: Dictionary = m.RouteUpgrades.display(m,id)
		return {"title": route_card.title, "effect": route_card.change, "tip": "", "actor": "", "icon": route_card.icon}
	if id == "field_rations":
		return {"title": "田间口粮", "effect": "已获得 2 筹备粮。", "tip": "", "actor": "", "icon": "supply_satchel"}
	var spec: Dictionary = m.lookup(m.rules.forms if kind == "form" else m.active_data().upgrades, id)
	var effect: String = m.Balance.effect(m, id) if m.is_balance_v2() else ""
	if effect.is_empty():
		effect = spec.get("effect", reward_description(id, kind))
		match id:
			"repair":
				if b.get("goal", {}).get("kind", "") == "dual":
					effect = "修补耐久最低的粮筐 2 点耐久，最多恢复至 6 点。"
			"harvest_bonus":
				if m.half_leafy_bonus("leafy"):
					effect = "每次主田收获 +1 粮，叶菜按半粮累计。"
	var actor: String = spec.get("actor", spec.get("target", ""))
	var valid_actor: String = actor if actor in m.s5.companions else ""
	var tip := ""
	if not valid_actor.is_empty():
		tip = m.definition(valid_actor).name
		tip += " · 在场" if b.guardians.any(func(g): return g.actor == valid_actor and g.hp > 0) else " · 当前未上场"
	var icon: String = spec.get("icon_alias", "")
	if icon.is_empty():
		icon = ("s5_form_" if kind == "form" else "s5_upgrade_") + id
	return {"title": spec.get("name", id), "effect": effect, "tip": tip, "actor": valid_actor, "icon": icon}

func route_upgrade_records(battle: Dictionary) -> Dictionary:
	var entries: Array = []
	for item in battle.get("reward_history", []):
		if item is Dictionary:
			entries.append({
				"wave": int(item.get("wave", 0)),
				"kind": str(item.get("kind", "ordinary")),
				"source": str(item.get("source", "")),
				"id": str(item.get("id", "")),
			})
	var form_id: String = str(battle.get("form", ""))
	if not form_id.is_empty() and not entries.any(func(e): return e.kind == "form" and e.id == form_id):
		entries.push_front({"wave": 1, "kind": "form", "source": str(battle.get("id", "")) + "_form", "id": form_id})
	var fallback_waves := [3, 5]
	var fallback_idx := 0
	for uid in battle.get("upgrades", []):
		var sid := str(uid)
		if not entries.any(func(e): return e.kind == "ordinary" and e.id == sid):
			var inferred: int = fallback_waves[fallback_idx] if fallback_idx < fallback_waves.size() else 0
			fallback_idx += 1
			entries.append({"wave": inferred, "kind": "ordinary", "source": "", "id": sid})
	var form_entry: Dictionary = {}
	var ordinary_entries: Array = []
	var by_wave: Dictionary = {}
	var active_count := 0
	for entry in entries:
		var display_wave: int = maxi(1, int(entry.wave)) if int(entry.wave) > 0 or entry.kind == "form" else 0
		if entry.kind == "form" and form_entry.is_empty():
			form_entry = entry
		elif entry.kind == "ordinary" and not entry.id.is_empty():
			ordinary_entries.append(entry)
		if not entry.id.is_empty():
			active_count += 1
		if display_wave > 0:
			if not by_wave.has(display_wave):
				by_wave[display_wave] = []
			by_wave[display_wave].append(entry)
	return {
		"entries": entries,
		"form_entry": form_entry,
		"ordinary_entries": ordinary_entries,
		"by_wave": by_wave,
		"active_count": active_count,
	}

func route_rarity_meta(id: String, kind: String) -> Dictionary:
	var m = app.model
	var rarity: String = m.RouteUpgrades.rarity(id) if kind == "form" else str(m.s5.rarity_by_upgrade.get(id, "common"))
	return {
		"white": {"label": "普通 · 白", "bg": Color("f4ebdb"), "ink": Color("765b47"), "tile": "tile_wheat"},
		"green": {"label": "精良 · 绿", "bg": Color("e5efd4"), "ink": Color("4f6b39"), "tile": "tile_leaf"},
		"blue": {"label": "稀有 · 蓝", "bg": Color("deedf7"), "ink": Color("3b6582"), "tile": "tile_sky"},
		"purple": {"label": "史诗 · 紫", "bg": Color("eee2f8"), "ink": Color("6c4d8c"), "tile": "tile_rose"},
		"rainbow": {"label": "传说 · 彩", "bg": Color("f5e0a3"), "ink": Color("8f5c1e"), "tile": "tile_wheat"},
		"common": {"label": "普通 ◇", "bg": Color("f4ebdb"), "ink": Color("765b47"), "tile": "tile_wheat"},
		"uncommon": {"label": "精良 ◆", "bg": Color("deedf7"), "ink": Color("3b6582"), "tile": "tile_sky"},
		"rare": {"label": "稀有 ✦", "bg": Color("eee2f8"), "ink": Color("6c4d8c"), "tile": "tile_rose"},
		"epic": {"label": "史诗 ✧", "bg": Color("f5e0a3"), "ink": Color("8f5c1e"), "tile": "tile_wheat"},
	}.get(rarity, {"label": "改良", "bg": Kit.PAPER_DEEP, "ink": Kit.INK_SOFT, "tile": "tile_wheat"})

func _route_pill(parent: Container, caption: String, fill: Color, ink: Color, border: Color = Color.TRANSPARENT) -> Label:
	var large: bool = app.model.state.settings.large_text
	var pill := Label.new()
	pill.text = caption
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("normal", Kit.pill(fill, border, 8))
	pill.add_theme_font_size_override("font_size", 13 if large else 11)
	pill.add_theme_color_override("font_color", ink)
	parent.add_child(pill)
	return pill

func _route_icon_plate(parent: Container, tile_id: String, icon_tex: Texture2D, number_text: String = "", extent: Vector2 = Vector2(38, 38)) -> Panel:
	var plate := Journal.fixed_art(tile_id, extent)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(plate)
	if not number_text.is_empty():
		var large: bool = app.model.state.settings.large_text
		var num := Label.new()
		num.text = number_text
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		num.add_theme_font_override("font", Kit.font(app.ui_theme.default_font, .55))
		num.add_theme_font_size_override("font_size", 17 if large else 15)
		num.add_theme_color_override("font_color", Kit.INK)
		plate.add_child(num)
		num.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif icon_tex != null:
		var glyph := TextureRect.new()
		glyph.texture = icon_tex
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(glyph)
		glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glyph.offset_left = 5
		glyph.offset_right = -5
		glyph.offset_top = 5
		glyph.offset_bottom = -5
	return plate

func _route_wave_role(wave_num: int, total_waves: int, battle: Dictionary) -> String:
	if wave_num == 1:
		return "流派改造"
	if wave_num == 2 and battle.get("elite", false):
		return "精英奖励"
	if wave_num in [3, 5] and wave_num < total_waves:
		return "守护奖励"
	if wave_num == 3 and battle.get("objective", {}).get("active", false):
		return "幼苗奖励"
	if wave_num == total_waves:
		return "最终波"
	return "常规波次"

func route_upgrades() -> void:
	var m = app.model
	var b: Dictionary = m.state.battle
	if b.is_empty():
		return
	var large: bool = m.state.settings.large_text
	var body := page("本局流派改造", false, true, 880, true)
	body.name = "RouteUpgradeModal"
	var records := route_upgrade_records(b)
	var form_entry: Dictionary = records.form_entry
	var ordinary_entries: Array = records.ordinary_entries
	var by_wave: Dictionary = records.by_wave
	var total_waves: int = maxi(1, m.level().waves.size())
	var current_wave: int = int(b.get("wave", 0))
	var pending_kind: String = str(b.get("reward_kind", "")) if b.get("phase", "") == "reward" else ""

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(columns)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 10)
	columns.add_child(left_col)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	columns.add_child(right_col)

	# Left Primary Block: Core Route Upgrade (Wave 1)
	var core_section := card_section(left_col, "核心流派改造")
	var core_card := Journal.card_panel(core_section, 14, 12)
	core_card.name = "CoreRouteCard"
	var form_id: String = str(form_entry.get("id", "")) if not form_entry.is_empty() else ""
	if not form_id.is_empty():
		var info := chosen_reward_detail(form_id, "form")
		var rmeta := route_rarity_meta(form_id, "form")
		var icon_tex: Texture2D = app.art.portrait(info.actor) if not info.actor.is_empty() else app.art.texture(info.icon)
		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 12)
		core_card.add_child(top_row)
		_route_icon_plate(top_row, rmeta.tile, icon_tex, "", Vector2(46, 46))
		var title_col := VBoxContainer.new()
		title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_col.add_theme_constant_override("separation", 3)
		top_row.add_child(title_col)
		var heading_row := HBoxContainer.new()
		heading_row.add_theme_constant_override("separation", 6)
		title_col.add_child(heading_row)
		var name_lbl := Label.new()
		name_lbl.text = info.title
		name_lbl.theme_type_variation = "SectionTitle"
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heading_row.add_child(name_lbl)
		_route_pill(heading_row, rmeta.label, rmeta.bg, rmeta.ink)
		_route_pill(heading_row, "已领取" if form_id == "field_rations" else "生效中", Kit.LEAF_SOFT, Kit.LEAF_DARK)
		var sub_lbl := Label.new()
		sub_lbl.text = "第 %d 波选定 · 本局核心强化" % maxi(1, int(form_entry.get("wave", 1)))
		sub_lbl.theme_type_variation = "Meta"
		title_col.add_child(sub_lbl)
		var core_rail := Journal.fixed_art("rule_dashed", Vector2(1, Journal.visible_size("rule_dashed").y))
		core_rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		core_card.add_child(core_rail)
		var effect_lbl := Label.new()
		effect_lbl.text = info.effect
		effect_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect_lbl.add_theme_font_size_override("font_size", 17 if large else 15)
		effect_lbl.add_theme_color_override("font_color", Kit.INK)
		core_card.add_child(effect_lbl)
		if not str(info.tip).is_empty():
			var extra_lbl := Label.new()
			extra_lbl.text = str(info.tip)
			extra_lbl.theme_type_variation = "Meta"
			extra_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			core_card.add_child(extra_lbl)
	else:
		var empty_top := HBoxContainer.new()
		empty_top.add_theme_constant_override("separation", 12)
		core_card.add_child(empty_top)
		var skipped_form: bool = not form_entry.is_empty() and form_id.is_empty()
		_route_icon_plate(empty_top, "tile_rose" if skipped_form else "tile_wheat", Journal.texture("color/sprout"), "", Vector2(46, 46))
		var empty_col := VBoxContainer.new()
		empty_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		empty_col.add_theme_constant_override("separation", 3)
		empty_top.add_child(empty_col)
		var empty_head := HBoxContainer.new()
		empty_head.add_theme_constant_override("separation", 6)
		empty_col.add_child(empty_head)
		var empty_title := Label.new()
		empty_title.theme_type_variation = "SectionTitle"
		empty_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_title.text = "已跳过核心改造" if skipped_form else "核心改造待选卡" if pending_kind == "form" else "尚未选择核心改造"
		empty_head.add_child(empty_title)
		_route_pill(empty_head,
			"已跳过" if skipped_form else "待选卡" if pending_kind == "form" else "第 1 波后",
			Kit.PAPER_DEEP if skipped_form else Color("f8ebd1") if pending_kind == "form" else Kit.PAPER_DEEP,
			Kit.INK_MUTED if skipped_form else Kit.CLAY_DARK if pending_kind == "form" else Kit.INK_SOFT)
		var empty_desc := Label.new()
		empty_desc.theme_type_variation = "Meta"
		empty_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_desc.text = "第 1 波结束后选择了跳过本次改良。" if skipped_form else "第 1 波已守住，点击下方「前往选卡」从 3 张改造卡中选 1 张。" if pending_kind == "form" else "守住第 1 波后，可从 3 张流派改造卡中选 1 项作为本局核心强化。"
		empty_col.add_child(empty_desc)

	# Left Secondary Block: Wave Ordinary Rewards
	var ord_section := card_section(left_col, "波次守护奖励")
	var ord_card := Journal.card_panel(ord_section, 14, 10)
	ord_card.name = "OrdinaryRewardsCard"
	if ordinary_entries.is_empty():
		var none_row := HBoxContainer.new()
		none_row.add_theme_constant_override("separation", 12)
		ord_card.add_child(none_row)
		_route_icon_plate(none_row, "tile_sky", Journal.texture("color/sprout"), "", Vector2(38, 38))
		var none_col := VBoxContainer.new()
		none_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		none_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		none_col.add_theme_constant_override("separation", 2)
		none_row.add_child(none_col)
		var none_title := Label.new()
		none_title.text = "暂未获得波次守护奖励"
		none_title.theme_type_variation = "SectionTitle"
		none_col.add_child(none_title)
		var none_desc := Label.new()
		none_desc.theme_type_variation = "Meta"
		none_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_desc.text = "守住第 3、5 波或击败精英后，选中的守护奖励会汇总在这里。" if total_waves > 3 or b.get("elite", false) else "本关共 %d 波，核心强化以第 1 波流派改造为主。" % total_waves
		none_col.add_child(none_desc)
	else:
		for idx in ordinary_entries.size():
			var item: Dictionary = ordinary_entries[idx]
			var info := chosen_reward_detail(str(item.id), "ordinary")
			var rmeta := route_rarity_meta(str(item.id), "ordinary")
			var icon_tex: Texture2D = app.art.portrait(info.actor) if not info.actor.is_empty() else app.art.texture(info.icon)
			var block := VBoxContainer.new()
			block.add_theme_constant_override("separation", 6)
			ord_card.add_child(block)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			block.add_child(row)
			_route_icon_plate(row, rmeta.tile, icon_tex, "", Vector2(38, 38))
			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			col.add_theme_constant_override("separation", 2)
			row.add_child(col)
			var head := HBoxContainer.new()
			head.add_theme_constant_override("separation", 6)
			col.add_child(head)
			var t_lbl := Label.new()
			t_lbl.text = info.title
			t_lbl.theme_type_variation = "SectionTitle"
			t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			head.add_child(t_lbl)
			if int(item.wave) > 0:
				_route_pill(head, "第 %d 波" % int(item.wave), Kit.PAPER_DEEP, Kit.INK_SOFT)
			_route_pill(head, rmeta.label, rmeta.bg, rmeta.ink)
			var desc := Label.new()
			desc.text = (info.tip + " · " if not str(info.tip).is_empty() else "") + info.effect
			desc.theme_type_variation = "Meta"
			desc.add_theme_color_override("font_color", Kit.INK_SOFT)
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(desc)
			if idx < ordinary_entries.size() - 1:
				var rail := Journal.fixed_art("rule_dashed", Vector2(1, Journal.visible_size("rule_dashed").y))
				rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				block.add_child(rail)

	# Left Bottom Companion Tip Card (matching mainline Settings)
	var tip_card := Journal.card_panel(left_col, 12, 10)
	var tip_row := HBoxContainer.new()
	tip_row.add_theme_constant_override("separation", 10)
	tip_card.add_child(tip_row)
	var mascot := TextureRect.new()
	mascot.texture = app.art.portrait(m.state.camp.selected_companion_id)
	mascot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mascot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mascot.custom_minimum_size = Vector2(44, 44)
	mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_row.add_child(mascot)
	var tip_copy := VBoxContainer.new()
	tip_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip_copy.add_theme_constant_override("separation", 2)
	tip_row.add_child(tip_copy)
	var tip_title := Label.new()
	tip_title.text = "小提示"
	tip_title.theme_type_variation = "SectionTitle"
	tip_copy.add_child(tip_title)
	var tip_body := Label.new()
	tip_body.text = "改造与守护奖励只在本关生效。鼠标移到左上角嫩芽上可预览，点击可随时查看详情。"
	tip_body.theme_type_variation = "Meta"
	tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_copy.add_child(tip_body)

	# Right Column: Per-Wave Breakdown Timeline
	var wave_section := card_section(right_col, "各波次改造记录")
	var wave_card := Journal.card_panel(wave_section, 14, 10)
	wave_card.name = "WaveTimelineCard"
	var pending_wave: int = maxi(1, current_wave) if b.get("phase", "") == "reward" else -1
	var active_wave: int = current_wave + 1 if b.get("phase", "") in ["prep", "battle"] and current_wave < total_waves else -1
	for wave_num in range(1, total_waves + 1):
		var wave_items: Array = by_wave.get(wave_num, [])
		var role := _route_wave_role(wave_num, total_waves, b)
		var is_pending: bool = wave_num == pending_wave
		var is_active: bool = wave_num == active_wave
		var is_done: bool = wave_num <= current_wave and not is_pending
		var has_choice: bool = wave_items.any(func(e): return not str(e.id).is_empty())
		var only_skipped: bool = not wave_items.is_empty() and not has_choice
		var tile_id := "tile_leaf" if has_choice else "tile_wheat" if is_pending or is_active else "tile_rose" if only_skipped else "tile_sky" if role in ["流派改造", "守护奖励", "精英奖励", "幼苗奖励"] else "tile_wheat"
		var status_text := "已选" if has_choice else "待选卡" if is_pending else "已跳过" if only_skipped else ("交战中" if b.get("phase", "") == "battle" else "备战中") if is_active else "已完成" if is_done else "未开始"
		var status_bg := Kit.LEAF_SOFT if has_choice else Color("f8ebd1") if is_pending or is_active else Kit.PAPER_DEEP
		var status_ink := Kit.LEAF_DARK if has_choice else Kit.CLAY_DARK if is_pending else Kit.INK_SOFT if is_active else Kit.INK_MUTED

		var block := VBoxContainer.new()
		block.name = "WaveBlock_%d" % wave_num
		block.add_theme_constant_override("separation", 6)
		wave_card.add_child(block)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		block.add_child(row)
		_route_icon_plate(row, tile_id, null, str(wave_num), Vector2(36, 36))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.add_theme_constant_override("separation", 3)
		row.add_child(col)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 6)
		col.add_child(head)
		var w_title := Label.new()
		w_title.text = "第 %d 波 · %s" % [wave_num, role]
		w_title.theme_type_variation = "SectionTitle"
		w_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.add_child(w_title)
		_route_pill(head, status_text, status_bg, status_ink)

		if not wave_items.is_empty():
			for entry in wave_items:
				var eid := str(entry.id)
				var line := Label.new()
				line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				if eid.is_empty():
					line.text = "已跳过本次改良"
					line.theme_type_variation = "Meta"
				else:
					var kind := str(entry.kind)
					var info := chosen_reward_detail(eid, kind)
					var rmeta := route_rarity_meta(eid, kind)
					var effect_text: String = info.effect.replace("\n", " ")
					line.text = "%s（%s）· %s" % [info.title, rmeta.label, effect_text]
					line.add_theme_font_size_override("font_size", 14 if large else 12)
					line.add_theme_color_override("font_color", Kit.INK if kind == "form" else Kit.INK_SOFT)
				col.add_child(line)
		else:
			var note := Label.new()
			note.theme_type_variation = "Meta"
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if is_pending:
				note.text = "当前待选卡（3 选 1），可点下方「前往选卡」。"
			elif role == "流派改造":
				note.text = "守住第 1 波后，从 3 张流派改造卡中选 1 张。"
			elif role == "守护奖励":
				note.text = "守住第 %d 波后，从 3 张守护奖励中选 1 张。" % wave_num
			elif role == "精英奖励":
				note.text = "击败精英后可额外获得 1 次改良。"
			elif role == "幼苗奖励":
				note.text = "护住幼苗可额外获得 1 次改良。"
			elif role == "最终波":
				note.text = "最终波次，守住即可通关。"
			else:
				note.text = "本波无改造节点。"
			col.add_child(note)
		if wave_num < total_waves:
			var rail := Journal.fixed_art("rule_dashed", Vector2(1, Journal.visible_size("rule_dashed").y))
			rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			block.add_child(rail)

	# Footer matching mainline Settings
	var actions: HBoxContainer = app.modal_actions
	actions.alignment = BoxContainer.ALIGNMENT_BEGIN
	var existing_close: Control = actions.get_child(0) if actions.get_child_count() > 0 else null
	var footer_info := Label.new()
	footer_info.text = "%s · 第 %d/%d 波 · 已生效 %d 项" % [m.level().name, mini(current_wave + 1, total_waves), total_waves, int(records.active_count)]
	footer_info.theme_type_variation = "Meta"
	footer_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	actions.add_child(footer_info)
	if b.get("phase", "") == "reward":
		var pick_btn := menu_button(actions, "前往选卡", func(): app.show_reward())
		pick_btn.name = "RouteUpgradePickNow"
		pick_btn.theme_type_variation = "JournalPrimaryAction"
		pick_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		pick_btn.custom_minimum_size = Vector2(124, 42)
	if existing_close != null:
		actions.move_child(existing_close, actions.get_child_count() - 1)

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
	var body=page("流派改造 · 本场选一项" if is_route else "守护奖励 · 选择一张",false,false,1020)
	app.audio.sound("s5_card_flip")
	app.reward_ready_at=Time.get_ticks_msec()+150;app.reward_buttons=[];app.reward_focus=0
	var row=HBoxContainer.new();row.name="RewardCardRow";row.add_theme_constant_override("separation",12);body.add_child(row)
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
		var style := Journal.style("panel_card").duplicate() as StyleBoxTexture
		style.modulate_color = Color(palette[0])
		card.add_theme_stylebox_override("normal",style)
		card.add_theme_stylebox_override("disabled",style)
		var hover := Journal.style("panel_card_hover").duplicate() as StyleBoxTexture
		hover.modulate_color = Color(palette[0]).lightened(0.06)
		card.add_theme_stylebox_override("hover",hover)
		card.add_theme_stylebox_override("pressed",hover)
		card.add_theme_stylebox_override("focus", Journal.focus_ring(16))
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
	if m.is_balance_v2():
		menu_button(app.modal_actions, "跳过本次改良", select_reward.bind("", source))
	app.request_save()
func select_reward(id: String, source: String) -> void:
	if Time.get_ticks_msec()<app.reward_ready_at:return
	var b=app.model.state.battle
	if b.phase!="reward" or (not b.get("reward_queue",[]).is_empty() and b.reward_queue[0].source!=source):return
	var route_choice: bool = b.get("reward_kind", "") == "form" and app.guide_enabled("main")
	if id.is_empty():
		if not app.model.decline_balance_reward(source):return
	else:
		if not app.model.choose_upgrade(id,source):return
		app.main_view.emit_battle_feedback({"kind":"upgrade_selected", "upgrade":id, "source":source})
	if route_choice and not id.is_empty(): app.guide_mark("route.pick")
	for card in app.reward_buttons:card.disabled=true
	var terminal: bool = b.phase in ["victory", "defeat"]
	var feedback := "已跳过改良" if id.is_empty() else "改良已收下"
	var review: bool = route_choice and not id.is_empty() and not app.guide_seen("route.info") and b.phase == "prep"
	if not app.commit("" if terminal or review else feedback, "" if terminal else "order"):return
	app.close_modal()
	if b.phase=="reward":reward()
	elif terminal:app.play_battle_result()
func reward_key(event: InputEventKey) -> void:
	if app.reward_buttons.is_empty():return
	if event.keycode in [KEY_1,KEY_2,KEY_3]:var i=event.keycode-KEY_1;if i<app.reward_buttons.size():app.reward_buttons[i].pressed.emit()
	elif event.keycode in [KEY_LEFT,KEY_RIGHT]:app.reward_focus=posmod(app.reward_focus+(-1 if event.keycode==KEY_LEFT else 1),app.reward_buttons.size());app.reward_buttons[app.reward_focus].grab_focus()
	elif event.keycode == KEY_ENTER:
		var focused := app.current_window().gui_get_focus_owner() as Button
		if focused != null and not focused.disabled and focused.get_parent() == app.modal_actions:
			focused.pressed.emit()
		else:
			app.reward_buttons[app.reward_focus].pressed.emit()
func tools() -> void:
	var m=app.model
	var b=m.state.battle
	var body=page("主动技能",false,true,930)
	body.name="BattleSkillConfig"
	if app.guide_enabled("main") and m.is_s5():
		for discovered in app.FieldGuide.Rules.SKILL_LESSONS:
			if m.tool_open(discovered) and discovered in m.state.profile.tools:
				app.guide_mark("skill."+discovered)
		app.request_save()
	if not m.is_s5():
		text(body,"新出征后可装备主动技能。")
		return
	var fill_intro: bool = m.can_fill_intro_skill()
	var editable: bool = b.phase=="prep" and (not b.started or fill_intro)
	var slot_note := "先选槽位，再选技能" if editable else "交战中的配装不可更改，下次出征可调整"
	if fill_intro: slot_note = "刚才没装备？这次备战可补装顺垄豆车，不消耗粮或次数。"
	text(body,"Q/W 或点击技能槽进入瞄准。左键选择战场位置或有效目标，右键或 Esc 取消。成功释放才消耗 %d 粮和 1 次共享次数。\n剩余 %d/%d 次，每守住一波恢复 1 次。%s" % [m.ACTIVE_SKILL_FOOD_COST,b.commands_left,b.tool_capacity,slot_note])
	var teaching: bool = app.guide_enabled("main") and app.FieldGuide.Rules.skill_course(m)
	var slots=card_grid(card_section(body,"施放槽位"),2,true)
	for i in range(2):
		var slot=i
		var spec=m.tool_spec(b.tools[slot])
		var active=tool_slot_selected==slot
		var slot_button := menu_button(slots,("Q" if i==0 else "W")+"   "+str(spec.get("name","未装备"))+("  ✓" if active and editable else ""),func():
			tool_slot_selected=slot
			tools(),spec.get("icon",""),not editable)
		slot_button.name="EquipSlot_"+("Q" if i==0 else "W")
	var cols: int=4 if m.new_skill_kit() and not m.state.settings.large_text else 3
	var cards=card_grid(card_section(body,"可装备技能"),cols)
	var later: GridContainer
	for t in m.skill_specs():
		var equipped=b.tools.find(t.id)
		var unlocked=t.id in m.state.profile.tools and m.tool_open(t.id)
		if not unlocked and m.new_skill_kit() and not is_instance_valid(later):
			later=card_grid(card_section(body,"继续守护，解锁更多"),cols)
		var card=info_card(cards if unlocked or not m.new_skill_kit() else later,t.name,m.tool_effect(t.id),app.art.texture(t.icon),Color("e7edce") if equipped>=0 else Color("fff9eb"))
		if m.new_skill_kit() and not m.state.settings.large_text:
			card.add_theme_constant_override("separation",4)
			var first_row: HBoxContainer=card.get_child(0)
			var icon_node: TextureRect=first_row.get_child(0)
			icon_node.custom_minimum_size=Vector2(30,30)
			var surface: PanelContainer=card.get_parent()
			var padding: StyleBox=surface.get_theme_stylebox("panel").duplicate()
			padding.set_content_margin(SIDE_TOP,7)
			padding.set_content_margin(SIDE_BOTTOM,7)
			surface.add_theme_stylebox_override("panel",padding)
		var unlock_hint: String
		if m.new_skill_kit():
			unlock_hint="通关 %s 解锁%s" % [t.gate,"（天赋可提前解锁）" if t.has("node") else ""]
		else:
			unlock_hint="在天赋树解锁" if t.id in ["bean_bomb","grass_hedge"] else "通关 %s 解锁" % m.campaign.progression.tools_after.get(t.id,t.unlock_after)
		var action=unlock_hint if not unlocked else "已装备 · "+("Q" if equipped==0 else "W") if equipped>=0 else "装备"
		if unlocked and equipped>=0 and equipped!=tool_slot_selected and not b.started:action="与 %s 槽交换" % ("Q" if equipped==0 else "W")
		var permitted: bool = editable and (not fill_intro or t.id == "whistle_focus")
		var confirm_current: bool = teaching and t.id=="whistle_focus" and equipped==tool_slot_selected and not app.guide_seen("skill.equip")
		if confirm_current: action="使用本配置"
		var equip_button=choice(card,action,func():
			var loadout=b.tools.duplicate()
			if equipped>=0:loadout[equipped]=loadout[tool_slot_selected]
			loadout[tool_slot_selected]=t.id
			if m.equip_tools(loadout):
				if teaching and t.id=="whistle_focus": app.guide_mark("skill.equip")
				app.commit()
				tools(), "",not unlocked or not permitted or (equipped==tool_slot_selected and not confirm_current))
		equip_button.name="Equip_"+t.id
	if editable and not fill_intro and b.tools[tool_slot_selected]!="":
		menu_button(app.modal_actions,"清空当前槽",func():
			var loadout: Array = b.tools.duplicate()
			loadout[tool_slot_selected]=""
			if m.equip_tools(loadout):
				app.commit()
				tools())


func presets() -> void:
	var m = app.model
	var body := page("布阵预设")
	text(body, "准备阶段可套用布阵预设：先退回场上守卫的实际费用，再按预设依次招募；缺粮的位置会保留虚影，攒够粮可一键补齐，田里的作物不受影响。")
	var slots := card_grid(card_section(body, "存档槽位"), 3)
	for i in range(3):
		var preset: Dictionary = m.state.profile.presets[i]
		var state := "空槽位" if preset.is_empty() else "%s · %d 位守卫" % [preset.map_id, preset.units.size()]
		var card := info_card(slots, "预设 %d" % (i + 1), state, null, QUIET_TINT if preset.is_empty() else FEATURE_TINT)
		choice(card, "保存当前布阵", func():
			if m.save_preset(i): app.commit("预设已保存"); presets()
			else: app.notify("准备阶段才能保存"))
		choice(card, "应用此预设", func(): m.apply_preset(i); app.commit(m.last_error); presets(), "", preset.is_empty())
	menu_button(app.modal_actions, "补齐当前预设", func():
		if m.state.battle.preset_slot >= 0: m.apply_preset(m.state.battle.preset_slot, true)
		else: m.fill_ghosts()
		app.commit(m.last_error)
		presets())

func facilities(selected_slot: int=-1) -> void:
	var m=app.model
	var b=m.state.battle
	var body=page("路线设施",false,true,690)
	body.name = "BattleFacilityConfig"
	var editable: bool = b.phase=="prep" and m.facilities_open()
	for slot in range(m.map_data().paths.size()):
		if selected_slot>=0 and selected_slot!=slot:continue
		var current=b.get("facilities",[]).filter(func(f):return f.slot_id==slot)
		var current_id="" if current.is_empty() else current[0].facility_id
		var current_name="空置" if current_id.is_empty() else m.lookup(m.data.facilities,current_id).name
		var recurring: bool = m.persistent_facilities()
		if recurring and not current.is_empty():
			current_name += " · 1/1 可触发" if current[0].state == "armed" else " · 0/1 本波已耗尽"
		var card=card_section(body,"路线 %d · %s" % [slot+1,current_name])
		var options=card_grid(card,2)
		for f in m.data.facilities:
			var cost: int = int(current[0].paid) if current_id == f.id else m.facility_quote(slot, f.id)
			var targets: int = m.facility_targets(f.id)
			var seconds: float = (60.0 + m.growth_bonus("trap_ticks")) / 20.0
			var damage: int = 18 + m.growth_bonus("pod_damage") if m.is_balance_v2() else 8
			var detail := "%d粮 · 最多 %d 名来客减速 35%%，持续 %.1f 秒" % [cost, targets, seconds] if f.id=="root_trap" else "%d粮 · 对范围内最多 %d 名来客造成 %d 点物理伤害" % [cost, targets, damage]
			if recurring:
				detail += ("\n半径 %d 内的来客都可触发，不分来路" % int(f.radius) if m.Sluice.automatic(b) else "\n仅作用本路线")+" · 每波1次 · 下波免费恢复"
			var facility=info_card(options,f.name,detail,app.art.texture("s3_root_ready" if f.id=="root_trap" else "s3_pod_ready"))
			var place_button = choice(facility,"再次布设" if current_id==f.id else "布设",func():
				if m.equip_facility(slot,f.id):
					if app.guide_enabled("main"): app.guide_mark("facility")
					app.commit("已布设"+f.name)
					app.close_modal()
				else:app.notify_battle_failure(m.last_error if not m.last_error.is_empty() else "检查筹备粮与现有设施"),"",not editable)
			place_button.name = "PlaceFacility_%d_%s" % [slot, f.id]
		if not current_id.is_empty():
			var removal := "撤下设施"
			if recurring:
				removal = "撤下并退回%d粮" % int(current[0].paid) if current[0].installed_wave == b.wave else "撤下设施（已部署，不退款）"
			choice(card,removal,func():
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
	PartnerStars.new().add_detail(card, m, g.actor, true, 16 if m.state.settings.large_text else 14)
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
		status.append("可同时接战 %d 名来客" % d.block)
	if not status.is_empty():
		text(card, "  ·  ".join(status), 15)

	var fold := foldable_section(body, "技能与战斗细节")
	var detail := VBoxContainer.new()
	fold.add_child(detail)
	text(detail, app.main_view.guard_combat_description(g.actor, d).get_slice("\n", 1), 15)
	if g.actor == "bell" and not calm_bell and not m.is_balance_v2():
		text(detail, "攻击间隔缩短 %d%% · 持续 %.2f 秒" % [roundi((1.0 - d.interval_multiplier) * 100), d.buff_ticks * m.STEP], 15)
	if g.actor == "claude" and m.is_s5():
		text(detail, "结界施放范围 %d（不受高台范围加成）。" % m.stats("claude").radius, 15)
	if m.is_balance_v2():
		text(detail, "物抗 %d%% · 术抗 %d%%\n守卫伤势会保留到下一波；开战后在准备期撤回，会扣 1 粮整备费。" % [d.physical_resist_pct, d.arcane_resist_pct], 15)
	fold.folded = true

	var remove_button := menu_button(app.modal_actions,"移除守卫 · 返%d粮" % m.recall_refund(g),func():
		if m.recall(g.id):
			if app.guide_enabled("main"): app.guide_mark("recall")
			app.main_view.cancel_drag();app.close_modal();app.commit("守卫已移除 · 返粮已入库")
		else:app.notify("准备期才能移除场上守卫"),"retreat_icon",not editable)
	remove_button.name = "RecallGuardian"
	app.modal_actions.move_child(remove_button, 0)

func guardian_metric(parent: GridContainer, caption: String, value: String) -> void:
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 1)
	parent.add_child(cell)
	text(cell, caption, 14).add_theme_color_override("font_color", Color("765b47"))
	text(cell, value, 22)

func talents(back: Callable = Callable(), back_label: String = "返回挑战重打", initial: String = "", read_only: bool = false) -> void:
	if read_only and not app.small_mode():
		app.dismiss_resource_floats()
	var title := "天赋预览" if read_only else "萝卜天赋树"
	var dismiss := not back.is_valid()
	var body: VBoxContainer = page(title, false, dismiss) if app.small_mode() else app.open_content_modal(title, dismiss, 1192, 660, true)
	var tree := TalentTree.new()
	body.add_child(tree)
	tree.setup(app, initial, read_only)
	if back.is_valid():
		app.modal_back = back
		var button := menu_button(app.modal_actions, back_label, app.back_or_close_modal)
		button.name = "TalentReturn"
		_focus_talent_return.call_deferred(button)


func _focus_talent_return(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()


func can_open_growth_garden() -> bool:
	var battle: Dictionary = app.model.state.battle
	if battle.phase not in ["prep", "victory", "defeat"] or (battle.phase == "prep" and battle.wave > 0):
		return false
	return app.model.state.mode == "main" and not app.model.terminal_payment_pending \
		and app.editor_test_backup.is_empty() and not app.minimized_to_tray \
		and not app.arcade_hub_open and app.arcade_source.is_empty() and not app.card_cabinet_loading \
		and not app.desktop_view.activity_open()


func open_growth_garden() -> void:
	if not can_open_growth_garden():
		return
	app.switch_mode("garden")
	if app.garden_idle():
		app.open_manage_center("planting")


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
		info_card(finished if done else active,title,item[2],Journal.texture("badge_check") if done else null,FEATURE_TINT if done else Color("fff9eb"))

var dex_spread := 0

func card_dex(back: Callable = Callable()) -> void:
	var compact: bool = app.small_mode()
	var body := page("卡牌图鉴", false, true, 1000)
	if back.is_valid() and compact:
		var return_button: Button = app.modal_actions.get_child(0)
		return_button.name = "CardDexBack"
		return_button.text = "返回"
		return_button.pressed.disconnect(app.close_modal)
		return_button.pressed.connect(back)
	elif back.is_valid():
		_report_back("返回成就", back)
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
	if queue.is_empty():info_card(body,"本场没有更多来客","本场所有波次已结束。")
	var grid=card_grid(body,2)
	for spawn in queue:
		var spec: Dictionary=m.definition(spawn.enemy,false)
		info_card(grid,spec.name+(" · 精英" if spawn.get("elite",false) else "")+throw_label(spawn.get("throw_damage",0)),"第 %d 路 · 开波后 %.2f 秒入场" % [spawn.lane+1,spawn.at_tick*.05],app.art.portrait(spec.actor))

func command_targets(id: String) -> void:
	var m=app.model;var b=m.state.battle
	if not m.is_s4() or b.phase!="battle":app.notify("新规则战斗中才能使用指令");return
	app.paused=true;app.accumulator=0
	var body=page("选目标 · 剩余共享 %d次 · Esc取消" % b.commands_left)
	info_card(body,"当前保持暂停","施放后仍保持暂停，点「继续守护」即可恢复。哨声只对守卫射程内的目标生效。")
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
		info_card(body, "还没有挂饰", "完成有挂饰奖励的心愿，或在主战场获得摆件。")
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
	var plot := info_card(body, "当前作物", "", Journal.texture("color/sprout"), FEATURE_TINT, 10)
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

func plot_seed_menu(bed_index: int) -> void:
	var m = app.model
	var plot_index: int = bed_index - 1
	if plot_index < 0 or plot_index >= m.camp_goals.production_plots().size():
		return
	var body := page("第 %d 块田 · 选种" % (bed_index + 1), false, true, 720)
	info_card(body, "选择作物", "播下后按真实时间生长，成熟后收获金币与库存。", Journal.texture("color/sprout"), FEATURE_TINT)
	var seeds := card_grid(body, 3)
	for id in m.state.profile.crops:
		var crop_id := String(id)
		var spec: Dictionary = m.crop(crop_id)
		var card := info_card(seeds, m.crop_name(crop_id), "%d 秒成熟" % int(spec.desktop_seconds), app.art.texture("crop_" + crop_id))
		var sow := func() -> void:
			var message: String = m.camp_goals.tend_plot(plot_index, crop_id)
			app.close_modal()
			if app.commit(message, "sow"):
				app.desktop_view.refresh()
		choice(card, "播种" + m.crop_name(crop_id), sow)

func garden_production_plots(body: VBoxContainer) -> void:
	var model = app.model
	var goals = model.camp_goals
	for index in goals.production_plots().size():
		var plot: Dictionary = goals.production_plots()[index]
		var card := info_card(body, "第 %d 块地" % (index + 2), "", Journal.texture("color/sprout"))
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
				app.desktop_view.play_plot_expand()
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
	# The old six-tab sheet became the independent management centre in
	# S6 third-stage A. Keep this entry point so existing callers still land on
	# the matching page.
	if not section.is_empty():garden_section=section
	var page: String = {"种植": "planting", "仓库": "storage", "伙伴": "companions",
		"收藏": "wishes", "图鉴": "codex", "系统": "settings"}.get(garden_section, "overview")
	app.open_manage_center(page)
func companions() -> void:
	# 桌宠侧的伙伴选择已收成紧凑头像网格；完整口味与好感记录在小院管理中心。
	pet_menu_ui().companions()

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
	# 家具面板已收成轻量摆放工具，逻辑与坐标管理不变。
	pet_menu_ui().furniture()

func pet_modes() -> void:
	# 陪伴方式与活跃程度并入桌宠设置，不再单独开一页。
	pet_menu_ui().settings()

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
			var wallet := info_card(body, "金币余额", app.model.Economy.format(app.model.state.profile.coins),
				null, Color("f4e4bf"), 8, Kit.COIN_INK)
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
		var result := info_card(body, "本轮结算",
			RewardText.net_detail(round.paid, cost, app.model.state.profile.coins, "金币"), null, Kit.PAPER, 12, Kit.COIN_INK)
		text(result, RewardText.net_title(round.paid - cost, "金币")).add_theme_color_override("font_color", Kit.COIN_INK)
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
		info_card(body, "九格各自等概率抽取三种符号", "横、竖、斜共 8 条连线，每条线只计一次。长期理论返还率约 %.4f%%。" % (100.0 * mean / denominator))
		info_card(body, "连线数 · 出现概率 · 派彩倍率", "\n".join(table_text))
		return
	var fruit_rules = rules.Fruit
	var book: Dictionary = app.model.state.camp.get("fruit_v4", fruit_rules.history_default())
	info_card(body, "幸运彩金 · %s 金币" % FruitResult.coin_text(int(book.pool)),
		"每玩一轮彩金都会累积；触发幸运彩金时，可一次性领走当前全部彩金。")
	if round.spun and round.has("fruit_result"):
		var snapshot: Dictionary = round.fruit_result
		var primary: Dictionary = snapshot.base
		if not primary.is_empty() and not snapshot.events.is_empty():
			info_card(body, "鸡太美 · 本轮主奖", "%s 金币" % FruitResult.coin_text(int(primary.paid)))
		for entry in snapshot.events:
			var parts := PackedStringArray()
			for cell in entry.cells:
				if int(cell.actor) == rules.REPLAY:
					continue
				var name: String = rules.FRUIT_LABELS[int(cell.actor)]
				var factor := " · 奖项翻倍" if int(cell.factor) > 1 else ""
				parts.append("%s ×%d%s · %s 金币" % [name, cell.multiplier, factor, FruitResult.coin_text(int(cell.paid))])
			if int(entry.direct_paid) > 0:
				parts.append("彩金到账 %s 金币" % FruitResult.coin_text(int(entry.direct_paid)))
			info_card(body, "%s · %s 金币" % [entry.name, FruitResult.coin_text(int(entry.paid))],
				"\n".join(parts) if not parts.is_empty() else "各段派奖明细见下方。")
	info_card(body, "24 格跑灯", "每个角色 100 金币起投，最高 9,900 金币。中奖格派彩 = 对应角色投入 × 该格倍率；停在两侧鸡太美时有机会触发花式奖。")
	for award in fruit_rules.catalog(book):
		var description: String = award.rule
		var fixed := PackedStringArray()
		for index in award.fixed_cells:
			var tile: Array = rules.TRACK[index]
			fixed.append("%s ×%d" % [rules.FRUIT_LABELS[tile[0]], tile[1]])
		if not fixed.is_empty():
			description += "\n" + "、".join(fixed)
		info_card(body, "%s · S%d" % [award.name, award.level], description)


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
				info_card(body, "还没有挂饰", "完成有挂饰奖励的心愿，或在主战场获得摆件。")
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
	var body:=page("新手引导")
	body.name = "GuideReview"
	menu_button(card_section(body,"进度"),"成就",achievements.bind(guide),"color/trophy")
	info_card(body,"第一场守护","选大嘴，再点来路旁的草垫。放好后点「开始守护」。它会自己攻击，觉得慢可点「倍速」，漏过去的来客会扣仓库耐久。",app.art.actor_frames("bunny").get_frame_texture("idle",1), FEATURE_TINT)
	info_card(body,"看看下一波","点右上角的波次旗子，能看到每条路会来哪些来客。地上箭头也会标出来路。")
	info_card(body,"第 3 关 · 天赋和主动技能","天赋树可以先只看不买。准备时先选 Q 或 W 槽装备顺垄豆车；第二只来客登场暂停时，按对应键瞄准，再左键点来客脚下的路。也能直接点「继续」。第一波没装，可以在第二波备战时补装。")
	info_card(body,"种菜和收粮","点成熟的菜收粮，点空田播种。每守住一波，菜就长一轮。想换种子，右键点空田。通关第 2 关后，可以试试长得快的叶菜。")
	info_card(body,"换位和撤回","准备时点守卫，再点空草垫移位，点另一位守卫就能互换。右键查看「移除守卫」能返多少粮，不必真的移除。")
	info_card(body,"第 3 关 · 路线改造","第一波守住后，三张卡里选一张，只影响本关。点击左上角的嫩芽，可回看这次改造。")
	info_card(body,"第 3 关 · 路线设施","准备时点「路线设施」，花筹备粮在选定道路上放设施。每波可触发一次，下一波会恢复。")
	info_card(body,"照应后排",app.model.Balance.codex_enemy_counter("shell_thrower","",app.model))
	info_card(body,"守住以后","结算时可以去下一关，也可以先看战报。首通解锁新守卫或专精资格，开了专精还要在天赋树里升级。")
	info_card(body,"选关和重打","点「战役关卡」看各关地图、解锁条件和战报。「挑战重打」可自选条件重打当前关，不是下一关。")
	info_card(body,"小院","点空田播种，右键田地选种。点幼苗能浇水，成熟再收获。摸摸伙伴，或从小屋按钮去管理中心看看。",app.art.texture("s5_mode_garden"))
	info_card(body,"桌宠和打字","桌宠未锁定时可拖动。打字伙伴会跟着敲键或点鼠标，不需要输入指定文字。右键打开菜单，有多位可选时点「更换伙伴」，点「返回游戏」就能回到主战场。",app.art.texture("s5_mode_pet"))
	info_card(body,"游乐园","选喜欢的游戏进入。萝卜空战会自动开火；移动鼠标或按方向键躲开预警、接住强化。能量满后按空格或右键蓄力释放脉冲。",app.art.texture("s5_camp_ball"))
const ReportSnapshot = preload("res://scripts/garden_guard/s7_report_snapshot.gd")

func reports(back: Callable = Callable()) -> void:
	# Keep the three archived slots separate from the unarchived run, including when returning from a detail.
	var history: Array = app.model.state.profile.get("reports", []).slice(0, 3).duplicate(true)
	_report_list(history, back, 0)

func _report_back(label: String, back: Callable) -> void:
	if not back.is_valid():
		return
	app.modal_back = back
	var button: Button = app.modal_actions.get_child(0)
	button.text = label
	button.tooltip_text = label
	button.accessibility_name = label
	button.custom_minimum_size.x = 156

func _report_list(history: Array, back: Callable, focus_index: int) -> void:
	var body := page("最近战报", false, true, 740)
	_report_back("返回选关", back)
	if history.is_empty():
		info_card(body, "暂无战报", "完成一局守护后，就能在这里回看最近三场。", Journal.texture("color/report"))
		return
	for index in history.size():
		var report: Dictionary = history[index]
		var card := report_header(body, report)
		var action := menu_button(card.get_child(0), "查看详情", report_detail.bind(report, _report_list.bind(history, back, index)))
		action.name = "ReportOpen%d" % index
		action.custom_minimum_size.x = 112
		action.size_flags_horizontal = Control.SIZE_FILL
		action.accessibility_name = "第 %d 条战报，查看详情" % (index + 1)
		if index == focus_index:
			_report_focus.call_deferred(action)
		var summary := PackedStringArray([ReportSnapshot.goal_title(report.get("goal", {}), report.get("outcome", ""))])
		if report.has("damage"):
			summary.append("有效伤害 %d" % report.damage)
		if report.get("leaks") is Array:
			summary.append("漏防 %d 次" % report.leaks.size())
		text(card, "　｜　".join(summary), 15)

func report_header(body: VBoxContainer, report: Dictionary, battle: Dictionary = {}) -> VBoxContainer:
	var model = app.model
	var level_id: String = report.get("level", "")
	var level: Dictionary = {}
	if not battle.is_empty():
		level = model.level()
		level_id = battle.get("level", level_id)
	elif not level_id.is_empty():
		# Resolve display names by the recorded keys only. Empty keys would return the active battle.
		level = model.level(level_id)
	var title: String = level.get("name", "守护记录")
	if model.campaign.positions.has(level_id):
		var number: int = model.campaign.positions[level_id] + 1
		title = "第 %d 关　%s" % [number, title.trim_prefix("%03d · " % number)]
	var phase: String = battle.get("phase", report.get("outcome", ""))
	var status: String = {"prep":"布阵中", "battle":"守护中", "reward":"待选奖励", "goal":"待完成目标", "victory":"守住了", "defeat":"未守住"}.get(phase, "已记录")
	var tint: Color = {"victory": Color("edf3dc"), "defeat": Color("f9e8de")}.get(phase, Color("fff9eb"))
	var card := info_card(body, title, "", Journal.texture("color/report"), tint, 8)
	var badge = app.label(card.get_child(0), status, Vector2.ZERO, 15)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color", Color("963e2b") if phase == "defeat" else Color("3e6633") if phase == "victory" else Color("735735"))
	var tags := PackedStringArray()
	var route_id: String = report.get("route", "")
	if not route_id.is_empty():
		var recipe: Dictionary = level.get("recipe", {})
		if recipe.get("id", "") != route_id:
			recipe = model.lookup(model.s5.routes, route_id)
		if recipe.has("name") and not title.ends_with(recipe.name):
			tags.append("路线：" + recipe.name)
	if report.get("retry", false):
		tags.append("重试")
	if report.get("elite", false):
		tags.append("精英")
	if not tags.is_empty():
		text(card, " · ".join(tags), 14)
	return card

func report_detail(report: Dictionary, back: Callable) -> void:
	var body := page("战报详情", false, true, 740)
	_report_back("返回战报列表", back)
	report_header(body, report)
	report_body(body, report)

func battle_info(back: Callable = Callable()) -> void:
	var battle: Dictionary = app.model.state.battle
	var report: Dictionary = battle.get("report", {})
	var goal: Dictionary = battle.get("goal", {})
	var special := MechanismUI.active(battle.get("mechanics", {}))
	var body := page("本关机制" if special else "本局信息", false, true, 760)
	app.modal_back = back if back.is_valid() else _return_to_battle
	var reference := menu_button(app.modal_actions, "战斗资料", _battle_reference.bind(back))
	reference.name = "BattleReference"
	reference.tooltip_text = "查看守卫能力、来客属性和应对方法"
	report_header(body, report, battle)
	if battle.has("outpost"):
		var detail: String = "每波守完，前哨若还站着，就自己回 %d 点血。医师和萝卜汤都治不了它。" % app.model.S5Combat.Outpost.REST_HP
		if battle.outpost.hp<=0:detail+="\n前哨已经倒下，守住仓库仍能通关。"
		elif battle.phase=="prep":detail+="\n想保住前哨？在它前面的草垫放大嘴，后侧留给长颈。"
		info_card(body,"前哨休整",detail,null,Color("edf3dc"))
	if special:
		var rules := foldable_section(body, "目标与来客")
		rules.name = "ReportMechanics"
		rules.focus_mode = Control.FOCUS_ALL
		var briefing := VBoxContainer.new()
		briefing.add_theme_constant_override("separation", 8)
		rules.add_child(briefing)
		MechanismUI.add_briefing(self, briefing, app.model, app.model.level(), goal.get("shipped", {}))
		rules.folded = false
	var data := foldable_section(body, "本局数据")
	data.name = "ReportLiveData"
	data.focus_mode = Control.FOCUS_ALL
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 8)
	data.add_child(details)
	report_body(details, report, goal, battle)
	data.folded = special

func _battle_reference(back: Callable) -> void:
	var label := "返回本关机制" if MechanismUI.active(app.model.state.battle.get("mechanics", {})) else "返回本局信息"
	var body := page("伙伴与来客图鉴", false, true, 800)
	_report_back(label, _restore_battle_info.bind(back))
	app.build_codex_content(body)

func _restore_battle_info(back: Callable) -> void:
	battle_info(back)
	_report_focus.call_deferred(app.modal_actions.get_node("BattleReference"))

func _return_to_battle() -> void:
	app.close_modal()
	var target: Control = app.main_view.find_child("BattleInfo", true, false)
	_report_focus.call_deferred(target)

func _report_focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus()

func report_loss(report: Dictionary) -> Dictionary:
	return ReportSnapshot.leaks(report).best

func report_body(body: VBoxContainer, report: Dictionary, goal: Dictionary = {}, battle: Dictionary = {}) -> void:
	if goal.is_empty():
		goal = report.get("goal", {})
	var phase: String = battle.get("phase", report.get("outcome", ""))
	var lines := ReportSnapshot.goal_lines(app.model, goal, battle)
	info_card(body, "目标表现　·　" + ReportSnapshot.goal_title(goal, phase), "\n".join(lines), null, Color("edf3dc"))
	report_leaks(body, report, goal.get("kind", ""))
	var grid := card_grid(body, 2)
	_report_metrics(grid, "守卫表现", report, {"damage":"有效伤害", "heal":"实际治疗", "shield_absorbed":"护盾吸收伤害"})
	var support := {"tool_hits":"技能有效命中", "push_distance":"后推距离", "seal_shield":"结界提供护盾", "seal_absorbed":"结界吸收伤害", "harvest":"收获作物"}
	_report_metrics(grid, "战场支援", report, support)
	var events := ReportSnapshot.boss_events(report)
	if not events.is_empty():
		info_card(body, "首领事件", "\n".join(events), null, Color("f8e6ce"))

func _report_metrics(grid: GridContainer, title: String, report: Dictionary, metrics: Dictionary) -> void:
	var lines := PackedStringArray()
	if metrics.has("tool_hits") and not report.has("tool_hits") and report.get("commands") is Array:
		lines.append("使用指令　%d 次" % report.commands.size())
	for key in metrics:
		if report.has(key):
			var value := str(int(report[key])) if report[key] == int(report[key]) else String.num(report[key], 2)
			lines.append("%s　%s%s" % [metrics[key], value, " 株" if key == "harvest" else ""])
	info_card(grid, title, "\n".join(lines) if not lines.is_empty() else "未记录", null, Color("f4f1da"))

func report_leaks(body: VBoxContainer, report: Dictionary, goal_kind: String = "") -> void:
	var loss := ReportSnapshot.leaks(report)
	var count: int = report.leaks.size() if report.get("leaks") is Array else -1
	var card := info_card(body, "漏防与损失", "", null, Color("fff0e2") if count > 0 else Color("fff9eb"))
	if count < 0:
		text(card, "本局暂无漏防与损失记录。")
	else:
		text(card, "漏防 %d 次 · 实际损失 %s" % [count, "%d 点" % loss.total if loss.known else "未记录"], 16)
	var other := PackedStringArray()
	if report.get("contacts") is Array and (not report.contacts.is_empty() or goal_kind == "escort"):
		other.append("运菜车遇袭 %d 次" % report.contacts.size())
	if report.get("basket_damage") is Array and (not report.basket_damage.is_empty() or goal_kind == "dual"):
		other.append("粮筐受损 %d 次" % report.basket_damage.size())
	if not other.is_empty():
		text(card, " · ".join(other), 14)
	var keys: Array = loss.rows.keys()
	keys.sort()
	for key in keys:
		var total: Vector2i = loss.rows[key]
		text(card, "第 %d 波 · 第 %d 路　｜　漏防 %d 次 · 损失 %d 点" % [key.x + 1, key.y + 1, total.x, total.y], 15)
