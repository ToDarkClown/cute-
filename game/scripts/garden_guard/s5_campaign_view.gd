extends RefCounted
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
	if app.model.state.battle.get("level","").begins_with("G"):chapter=int((app.model.state.battle.level.substr(1).to_int()-1)/10)
	show_chapter(chapter)
func show_chapter(index: int) -> void:
	chapter=clampi(index,0,9);var body=app.s4_menu.page("百夜守田 · 100关",false,false,1120);var m=app.model
	var selector=OptionButton.new();selector.custom_minimum_size=Vector2(420,42);selector.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;body.add_child(selector)
	for i in range(10):selector.add_item("第%d章 · %s · %03d–%03d" % [i+1,m.campaign.level("G%03d" % (i*10+1)).chapter_name,i*10+1,i*10+10])
	selector.select(chapter);selector.item_selected.connect(show_chapter)
	var grid=app.s4_menu.card_grid(body,5)
	var maps := {}
	for number in range(chapter*10+1,chapter*10+11):
		var id="G%03d" % number;var l=m.campaign.level(id);var available=m.available_level(id);var won=id in m.state.profile.cleared
		if available:
			maps[l.map] = true
		var card=Button.new();card.custom_minimum_size=Vector2(204,204);card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;card.disabled=not available;grid.add_child(card)
		card.tooltip_text="%s\n%d个入口 · %d波 · 初粮%d · 最多%d人\n%s\n%s" % [l.name,l.recipe.variants[0].paths.size(),l.waves.size(),l.initial_food,l.team_cap,l.get("note",l.recipe.name),"已通关，可重玩" if won else "点选进入布阵" if available else "先通关 "+str(l.unlock_after)]
		var title=app.label(card,l.name,Vector2(9,8),14);title.size=Vector2(185,25);title.clip_text=true
		var thumb=Thumbnail.new();thumb.level=l;thumb.position=Vector2(9,38);thumb.size=Vector2(185,112);thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE;card.add_child(thumb)
		var goal={"survive":"守仓","harvest":"收获","escort":"护送","dual":"双筐"}[l.goal]
		var info=app.label(card,("已通关 · " if won else "布阵 · " if available else "锁定 · ")+"%d路 / %d波 · %s" % [l.recipe.variants[0].paths.size(),l.waves.size(),goal],Vector2(9,163),13);info.size=Vector2(185,34);info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if not available:thumb.modulate.a=.55
		card.pressed.connect(func():enter(id))
	for map_id in maps:
		app.main_view.warm_scene_art(map_id, true)
	app.s4_menu.menu_button(app.modal_actions,"上一章",func():show_chapter(chapter-1)).disabled=chapter==0
	app.s4_menu.menu_button(app.modal_actions,"下一章",func():show_chapter(chapter+1)).disabled=chapter==9
	app.s4_menu.menu_button(app.modal_actions,"地图编辑器",func():app.open_editor("G%03d" % (chapter*10+1)))
	app.s4_menu.menu_button(app.modal_actions,"重玩本关",app.retry_current_mission)
	app.s4_menu.menu_button(app.modal_actions,"高级出征",func():app.s4_menu.mission(m.state.battle.level))
	app.s4_menu.menu_button(app.modal_actions,"返回战场",app.close_modal)
func enter(id: String) -> void:
	var b=app.model.state.battle
	app.main_view.warm_scene_art(app.model.level(id).get("map", "M01"), true)
	if b.get("level")==id and b.phase not in ["victory","defeat"]:
		var current: Dictionary=app.model.level()
		if current.get("recipe",{})!=app.model.campaign.level(id).recipe:
			app.confirm("当前守护使用旧地图。结束这场守护，用新版地图重新布阵？",func():app.new_mission(false,id))
		else:app.close_modal()
		return
	if b.phase in ["battle","reward","goal"] or (b.phase=="prep" and (b.get("started",false) or not b.guardians.is_empty())):
		app.confirm("当前未完成的守护会结束。进入新关卡布阵？",func():app.new_mission(false,id))
	else:app.new_mission(false,id)
func legacy_levels() -> void:
	var m=app.model;var body=app.s4_menu.page("经典12关 · 保留原有目标与进度",false,true,900)
	var grid=app.s4_menu.card_grid(body,3)
	for l in m.s5.levels:
		var id=l.id;var available=m.available_level(id);var won=id in m.state.profile.cleared
		var status="已通关 · 可重玩" if won else "可以出征" if available else "未解锁 · 先通关 "+str(m.level(id).unlock_after)
		var goal: String={"survive":"守住仓库","harvest":"收获2株","escort":"护送运菜车","dual":"守住双筐"}[l.goal]
		var card=app.s4_menu.info_card(grid,id+" · "+l.name,status+"\n%d 波 · 最多 %d 位守卫 · %s" % [l.waves.size(),l.team_cap,goal],null,Color("e7edce") if won else Color("fff9eb"))
		app.s4_menu.choice(card,"重玩" if won else "进入布阵" if available else "未解锁",func():enter(id),"",not available)
