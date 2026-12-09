extends RefCounted
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = Kit.Journal
const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")

class Thumbnail extends Control:
	var level: Dictionary
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("e6edcf"))
		for path in level.recipe.variants[0].paths:
			var points=PackedVector2Array()
			for p in path:points.append(Vector2(8+p[0]*(size.x-16)/14,8+p[1]*(size.y-16)/7))
			if points.size()>1:draw_polyline(points,Color("997357"),3,true)
		for p in level.recipe.pad_cells:draw_circle(Vector2(8+p[0]*(size.x-16)/14,8+p[1]*(size.y-16)/7),2,Color("507559"))
var app: Node
var chapter=0
func _init(controller: Node) -> void:app=controller
func show_levels() -> void:
	chapter = app.model.campaign.chapter_index(app.model.state.battle.get("level", ""))
	show_chapter(chapter)
func show_chapter(index: int) -> void:
	var m = app.model
	var chapters: Array = m.campaign.chapter_rows
	if chapters.is_empty(): return
	chapter = clampi(index, 0, chapters.size() - 1)
	var body = app.s4_menu.page("百夜守田 · %d关" % m.campaign.ids().size(), false, false, 1120, true)
	var header := HBoxContainer.new()
	body.add_child(header)
	var selector=OptionButton.new();selector.custom_minimum_size=Vector2(420,42);selector.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	header.add_child(selector)
	var profile: Dictionary = m.state.profile
	for item in m.Growth.milestones(m):
		if item.get("planned", false) or m.Growth.milestone_open(item, profile):
			continue
		var objective := "%s · %s" % [item.name, m.Growth.progress_label(item, profile)]
		var button: Button = app.s4_menu.menu_button(header, objective, app.s4_menu.growth_journey.bind(show_chapter.bind(chapter)))
		button.name = "GrowthMilestone"
		break
	app.s4_menu.menu_button(header, "成长旅程", app.s4_menu.growth_journey.bind(show_chapter.bind(chapter)))
	for section in chapters:
		selector.add_item("%s · 第%d章 · %s" % [section.region_name, section.number, section.name])
	selector.select(chapter);selector.item_selected.connect(show_chapter)
	var grid=app.s4_menu.card_grid(body,5)
	var maps := {}
	var chapter_levels: Array = chapters[chapter].levels
	for entry in chapter_levels:
		var id=entry.id;var l=m.campaign.level(id);var available=m.available_level(id);var won=id in m.state.profile.cleared
		if available:
			maps[l.map] = true
		var card=Button.new();card.custom_minimum_size=Vector2(204,204);card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;card.disabled=not available
		for state in ["normal", "disabled"]:
			card.add_theme_stylebox_override(state, Journal.style("panel_card" if available else "panel_card_locked"))
		card.add_theme_stylebox_override("hover", Journal.style("panel_card_hover"))
		card.add_theme_stylebox_override("pressed", Journal.style("panel_card_selected"))
		card.add_theme_stylebox_override("focus", Journal.focus_ring(14))
		card.add_theme_color_override("font_color", Kit.INK)
		grid.add_child(card)
		card.tooltip_text="%s\n%d个入口 · %d波 · 初粮%d · 最多%d人\n%s\n%s" % [l.name,l.recipe.variants[0].paths.size(),l.waves.size(),l.initial_food,l.team_cap,l.get("note",l.recipe.name),"已通关，可重玩" if won else "点选进入布阵" if available else "先通关 "+str(l.unlock_after)]
		var title=app.label(card,l.name,Vector2(9,8),14);title.size=Vector2(185,25);title.clip_text=true
		var thumb=Thumbnail.new();thumb.level=l;thumb.position=Vector2(9,38);thumb.size=Vector2(185,112);thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE;card.add_child(thumb)
		var goal={"survive":"守仓","harvest":"收获","escort":"护送","dual":"双筐"}[l.goal]
		var info=app.label(card,("已通关 · " if won else "布阵 · " if available else "锁定 · ")+"%d路 / %d波 · %s" % [l.recipe.variants[0].paths.size(),l.waves.size(),goal],Vector2(9,163),13);info.size=Vector2(185,34);info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_color_override("font_color", Kit.INK_SOFT)
		var mark := TextureRect.new()
		mark.texture = Journal.texture("color/check" if won else "color/lock" if not available else "color/flag")
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.position = Vector2(172, 9)
		mark.size = Vector2(20, 20)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(mark)
		if not available:thumb.modulate.a=.55
		card.pressed.connect(func():enter(id))
	for map_id in maps:
		app.main_view.warm_scene_art(map_id, true)
	for lv in chapter_levels:
		var lid := str(lv.get("id", ""))
		if not lid.is_empty():
			app.main_view.warm_scene_art(lv.get("map", "M01"), true, lid)
	app.s4_menu.menu_button(app.modal_actions,"上一章",func():show_chapter(chapter-1)).disabled=chapter==0
	app.s4_menu.menu_button(app.modal_actions,"下一章",func():show_chapter(chapter+1)).disabled=chapter==chapters.size()-1
	app.s4_menu.menu_button(app.modal_actions,"地图编辑器",func():app.open_editor(chapter_levels[0].id)).disabled=chapter_levels.is_empty()
	app.s4_menu.menu_button(app.modal_actions,"重玩本关",app.retry_current_mission)
	app.s4_menu.menu_button(app.modal_actions,"高级出征",func():app.s4_menu.mission(m.state.battle.level))
	app.s4_menu.menu_button(app.modal_actions,"返回战场",app.close_modal)
func enter(id: String) -> void:
	var b=app.model.state.battle
	var level: Dictionary = app.model.level(id)
	app.main_view.warm_scene_art(level.get("map", "M01"), true, id)
	if b.get("level")==id and b.phase not in ["victory","defeat"]:
		var current: Dictionary=app.model.level()
		if current.get("recipe",{})!=app.model.campaign.level(id).recipe or current.get("content_revision", 1) != app.model.campaign.level(id).get("content_revision", 1):
			app.confirm("当前守护使用旧关卡版本。结束这场守护，按新版关卡重新布阵？",func():app.new_mission(false,id))
		else:app.close_modal()
		return
	var begin := func():
		if b.phase in ["battle","reward","goal"] or (b.phase=="prep" and (b.get("started",false) or not b.guardians.is_empty())):
			app.confirm("当前未完成的守护会结束。进入新关卡布阵？",func():app.new_mission(false,id))
		else:
			app.new_mission(false,id)
	if level.goal != "survive" or MechanismUI.active(level.get("mechanics", {})):
		show_mechanics(level, begin)
	else:
		begin.call()

func show_mechanics(level: Dictionary, begin: Callable = Callable(), action_text: String = "进入布阵", can_return: bool = true) -> void:
	var body: VBoxContainer = app.s4_menu.page("出征简报", false, not begin.is_valid(), 820, true)
	MechanismUI.add_deployment_briefing(app.s4_menu, body, app.model, level)
	if begin.is_valid():
		app.modal_actions.alignment = BoxContainer.ALIGNMENT_END
		if can_return:
			var back: Button = app.s4_menu.menu_button(app.modal_actions, "返回", app.close_modal)
			back.size_flags_horizontal = Control.SIZE_SHRINK_END
			back.custom_minimum_size = Vector2(108, 46)
		var button: Button = app.s4_menu.menu_button(app.modal_actions, action_text, begin)
		button.name = "S72BeginDeployment"
		button.theme_type_variation = "PrimaryAction"
		button.remove_theme_font_size_override("font_size")
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		button.custom_minimum_size = Vector2(184, 46)
func legacy_levels() -> void:
	var m=app.model;var body=app.s4_menu.page("经典12关 · 保留原有目标与进度",false,true,900,true)
	var grid=app.s4_menu.card_grid(body,3)
	for l in m.s5.levels:
		var id=l.id;var available=m.available_level(id);var won=id in m.state.profile.cleared
		var status="已通关 · 可重玩" if won else "可以出征" if available else "未解锁 · 先通关 "+str(m.level(id).unlock_after)
		var goal: String={"survive":"守住仓库","harvest":"收获2株","escort":"护送运菜车","dual":"守住双筐"}[l.goal]
		var card=app.s4_menu.info_card(grid,id+" · "+l.name,status+"\n%d 波 · 最多 %d 位守卫 · %s" % [l.waves.size(),l.team_cap,goal],null,Color("e7edce") if won else Color("fff9eb"))
		app.s4_menu.choice(card,"重玩" if won else "进入布阵" if available else "未解锁",func():enter(id),"",not available)
