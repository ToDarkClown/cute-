extends Control
const Actor = preload("res://scripts/garden_guard/actor_view.gd")
var app: Node
var stage: Control
var hud: Label
var hint: Label
var start: Button
var speed_button: Button
var objective_art: TextureRect
var objective_label: Label
var repair_button: Button
var nodes: Dictionary = {}
var cards: Array = []
var plot_buttons: Array = []
var plot_art: Array = []
var selected_facility = ""
var facility_nodes: Array=[]
var selected = ""
var moving_id = -1
var dragging = false
var drag_origin = Vector2.ZERO
var selected_pad = -1
var range_preview: Control
var ghost: TextureRect
var prelude: VBoxContainer
var range_layer: Node2D
const MAP_ART={"M01":["scene_garden_01","road_overlay_01"],"M02":["scene_garden_02","road_overlay_02"],"M03":["scene_garden_03","road_overlay_03"]}
const ROLE_ART={"bigmouth":"attack_icon","healer":"heal_icon","longneck":"range_icon","fog":"slow_icon","mushroom":"s3_splash_icon","bell":"s3_haste_icon"}
const CROP_ART={"daikon":"crop_daikon","leafy":"crop_leafy","edamame":"crop_edamame"}

func setup(controller: Node) -> void:
	app = controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg = ColorRect.new(); bg.color = Color("f7edda"); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = MOUSE_FILTER_IGNORE; add_child(bg)
	var top = app.panel(self,Rect2(16,12,1248,64),Color("fff7e5"))
	app.label(top,"守住萝卜田",Vector2(20,10),26)
	app.label(top,app.model.level().name,Vector2(236,19),17)
	speed_button=app.button(top,"1×",Rect2(718,10,86,44),app.cycle_speed,"s4_speed")
	app.button(top,"选关",Rect2(812,10,80,44),app.show_levels,"")
	hud = app.label(top,"",Vector2(465,16),20)
	app.button(top,"桌边",Rect2(900,10,120,44),func(): app.switch_mode("desktop"),"pause_button")
	app.button(top,"设置",Rect2(1030,10,100,44),app.open_settings,"settings_button")
	app.button(top,"退出",Rect2(1140,10,90,44),app.quit_game,"cancel_button")
	stage = Control.new(); stage.position = Vector2(18,88); stage.size = Vector2(960,540); stage.clip_contents = true; add_child(stage)
	app.picture(stage,MAP_ART[app.model.state.battle.map][0],Rect2(0,0,960,540))
	app.picture(stage,MAP_ART[app.model.state.battle.map][1],Rect2(0,0,960,540))
	for entry in [["天赋",app.s4_menu.talents],["预设",app.s4_menu.presets],["战报",app.s4_menu.reports],["队列",app.s4_menu.encounter]]:
		var index=["天赋","预设","战报","队列"].find(entry[0]);app.button(stage,entry[0],Rect2(8+index*82,5,78,32),entry[1],["s4_wish_card","s4_preset","s4_report","s4_visitor_note"][index])
	app.button(stage,"哨声集火",Rect2(344,5,132,32),func():app.s4_menu.command_targets("whistle_focus"),"s4_command_focus")
	app.button(stage,"萝卜急救",Rect2(482,5,132,32),func():app.s4_menu.command_targets("radish_aid"),"s4_command_aid")
	if app.model.is_s4() and app.model.state.battle.objective.active:
		var point=app.model.enemy_position({"lane":0,"distance":app.model.path_length(0)*.55})
		objective_art=app.picture(stage,"s4_seedling_healthy",Rect2(point-Vector2(28,65),Vector2(56,56)))
		objective_label=app.label(stage,"任务苗 3/3",point+Vector2(-36,-78),14)
	range_layer=Node2D.new();stage.add_child(range_layer);range_layer.draw.connect(draw_ranges)
	app.picture(stage,"tree_decoration",Rect2(760,5,100,121))
	app.picture(stage,"tree_decoration",Rect2(90,355,90,109))
	for p in [Vector2(240,85),Vector2(570,450),Vector2(860,360)]: app.picture(stage,"flower_decoration",Rect2(p,Vector2(32,36)))
	app.picture(stage,"granary",Rect2(824,184,128,128))
	app.label(stage,"萝卜仓",Vector2(847,315),17)
	for i in range(app.model.map_data().pads.size()):
		var p = app.model.pad_position(i)
		app.picture(stage,"guard_pad",Rect2(p-Vector2(48,22),Vector2(96,64)))
		app.label(stage,str(i+1),p+Vector2(-5,28),14)
	if app.model.is_s3():
		for lane in range(2):
			var p=app.model.facility_position(lane)
			var socket=app.picture(stage,"s3_facility_socket",Rect2(p-Vector2(48,22),Vector2(96,64)))
			facility_nodes.append(socket)
		app.button(stage,"藤根 2粮",Rect2(420,488,126,40),func():select_trap("root_trap"),"s3_root_ready")
		app.button(stage,"豆荚 3粮",Rect2(554,488,126,40),func():select_trap("pod_trap"),"s3_pod_ready")
		app.button(stage,"移除设施",Rect2(688,488,120,40),func():select_trap("remove"),"retreat_icon")
	var side = app.panel(self,Rect2(994,88,270,540),Color("fff7e5"))
	app.label(side,"布阵守护",Vector2(18,15),23)
	app.button(side,"图鉴",Rect2(177,12,80,34),app.show_codex,"")
	app.label(side,"选伙伴，点守位 1—%d" % app.model.map_data().pads.size(),Vector2(18,51),16)
	var actor_ids=["bigmouth","healer","longneck","fog","mushroom","bell"] if app.model.is_s3() else ["bigmouth","healer","longneck","fog"]
	for i in range(actor_ids.size()):
		var actor=actor_ids[i];var spec=app.model.lookup(app.model.data.guardians,actor)
		var role={"bigmouth":"近战 · 拦截","healer":"治疗 · 回复","longneck":"远程 · 点射","fog":"减速 · 范围","mushroom":"范围 · 爆散","bell":"辅助 · 节拍"}[actor]
		var card=app.button(side,"",Rect2(12+(i%2)*127,74+int(i/2)*87,119,84),func():select_actor(actor),"")
		var face=app.picture(card,"s3_"+actor+"_portrait" if actor in ["mushroom","bell"] else "heart_icon",Rect2(4,2,42,42))
		face.texture=app.art.portrait(actor)
		var title=app.label(card,spec.name,Vector2(4,42),14);title.size=Vector2(110,20);title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		app.label(card,"%d粮" % spec.cost,Vector2(64,13),15)
		app.label(card,role,Vector2(7,62),13)
		card.disabled=not actor in app.model.state.profile.unlocked
		card.tooltip_text="%s · 生命%d · 范围%d\n%s" % [spec.name,spec.hp,spec.radius,role]
		if card.disabled: card.tooltip_text="通关%s后解锁" % app.model.unlock_requirement(actor)
		card.gui_input.connect(func(event):
			if not card.disabled and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:select_actor(actor);dragging=true;drag_origin=get_global_mouse_position())
		cards.append(card)
	app.label(side,"下一波来客",Vector2(18,342),18)
	prelude = VBoxContainer.new(); prelude.position = Vector2(14,365); prelude.size = Vector2(240,64); side.add_child(prelude)
	app.button(side,"收回所选伙伴",Rect2(12,432,246,42),recall_selected,"retreat_icon")
	repair_button = app.button(side,"修仓  +1 / 2粮",Rect2(12,482,246,42),func():
		if app.model.repair(): app.commit("修好了萝卜仓", "care")
		else: app.notify("满血、粮不足或本阶段已修仓"),"shield_icon")
	var bottom = app.panel(self,Rect2(16,638,1248,70),Color("fff7e5"))
	for i in range(app.model.state.battle.plots.size()):
		var index = i
		var positions={"M01":[Vector2(205,276),Vector2(340,276),Vector2(235,350)],"M02":[Vector2(125,195),Vector2(130,320),Vector2(370,350)],"M03":[Vector2(230,235),Vector2(360,235),Vector2(490,235)]}
		var location = positions[app.model.state.battle.map][i]
		app.picture(stage,"planter",Rect2(location-Vector2(55,5),Vector2(110,31)))
		var plant = app.picture(stage,"crop_daikon",Rect2(location-Vector2(22,59),Vector2(44,58))); plot_art.append(plant)
		var touch = app.button(stage,"",Rect2(location-Vector2(55,64),Vector2(110,94)),func(): plot_action(index),""); touch.modulate.a = 0.0
		app.label(stage,"小田 %d" % (i+1),location+Vector2(-24,32),14)
		var button = app.button(bottom,"",Rect2(12+i*136,5,128,60),func(): plot_action(index),"")
		button.tooltip_text = "空田点击播种，成熟点击收获。幼苗右键确认清除。"
		button.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
				if app.model.state.battle.plots[index]>=0 and not app.model.mature(index): app.confirm("清除这株幼苗？没有产出。",func(): app.model.farm(index,true); app.commit("已清除幼苗")))
		plot_buttons.append(button)
	hint = app.label(bottom,"",Vector2(430,20),17)
	start = app.button(bottom,"开始守护",Rect2(1000,10,232,50),func(): app.start_or_resume(),"play_button")
	ghost = TextureRect.new(); ghost.size = Vector2(90,90); ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ghost.mouse_filter = MOUSE_FILTER_IGNORE; ghost.modulate.a = .7; ghost.visible = false; add_child(ghost)
	refresh()

func select_actor(actor: String) -> void:
	if app.model.state.battle.phase != "prep": app.notify("守护进行时不能换阵"); return
	selected_facility=""; selected = actor; moving_id = -1; selected_pad = -1
	app.notify("蘑菇在目标处爆散，搭配拦截聚拢来客" if actor=="mushroom" else "铃铛为附近攻击伙伴提速，不叠乘" if actor=="bell" else "拖到草垫，或点守位 · Esc取消")
	queue_redraw()

func plot_action(index: int) -> void:
	if not selected.is_empty() or not selected_facility.is_empty() or dragging: return
	var b=app.model.state.battle;var before=b.plots[index]
	if b.phase!="prep":app.notify("先完成这一波守护");return
	if before==-1:app.choose_seed(index,false);return
	if not app.model.mature(index):app.notify("还需%d次成功守护" % (app.model.crop(b.plot_crops[index]).main_waves-before));return
	app.commit(app.model.farm(index),"harvest")

func recall_selected() -> void:
	if moving_id >= 0 and app.model.recall(moving_id):
		cancel_drag(); app.commit("伙伴已回候补 · 筹备粮已返还")
	else: app.notify("先点击场上的伙伴")

func cancel_drag() -> void:
	selected_facility=""; selected = ""; moving_id = -1; selected_pad = -1; dragging = false
	if ghost: ghost.visible = false
	queue_redraw()

func drop_pad(pad: int) -> void:
	if selected.is_empty():
		for g in app.model.state.battle.guardians:
			if g.pad == pad:
				selected = g.actor; moving_id = g.id; selected_pad = pad; app.notify("选中了伙伴 · 点另一守位搬移，或收回"); queue_redraw(); return
		return
	if app.model.place(selected,pad,moving_id):
		cancel_drag(); app.commit("伙伴就位", "guard")
	else: app.notify(app.model.placement_error(selected,pad,moving_id)); dragging = false; ghost.visible = false

func _input(event: InputEvent) -> void:
	if not visible or app.modal_open: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE: cancel_drag(); return
		if event.keycode>=KEY_1 and event.keycode<=KEY_9 and event.keycode-KEY_1<app.model.map_data().pads.size(): drop_pad(event.keycode-KEY_1)
		if event.keycode==KEY_0 and app.model.map_data().pads.size()==10: drop_pad(9)
		if event.keycode == KEY_B: select_actor("bigmouth")
		if event.keycode == KEY_H: select_actor("healer")
		if event.keycode==KEY_L and "longneck" in app.model.state.profile.unlocked:select_actor("longneck")
		if event.keycode==KEY_F and "fog" in app.model.state.profile.unlocked:select_actor("fog")
		if event.keycode == KEY_SPACE: app.start_or_resume()
	if event is InputEventMouseMotion and dragging and not selected.is_empty():
		ghost.visible = true; ghost.texture = app.art.portrait(selected); ghost.position = get_global_mouse_position()-Vector2(45,65); queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var local = stage.get_local_mouse_position()
		if event.pressed and not selected_facility.is_empty() and Rect2(Vector2.ZERO,stage.size).has_point(local): return
		if not event.pressed and not selected_facility.is_empty():
			for slot in range(2):
				if local.distance_to(app.model.facility_position(slot))<43:
					if app.model.equip_facility(slot,"" if selected_facility=="remove" else selected_facility): cancel_drag();app.commit("本波设施已更新")
					else: app.notify("无法换装 · 检查准备阶段、筹备粮与现有设施")
					return
			return
		if event.pressed and Rect2(Vector2.ZERO,stage.size).has_point(local):
			if not selected.is_empty() and moving_id<0: return
			for g in app.model.state.battle.guardians:
				if local.distance_to(app.model.pad_position(g.pad)) < 42 and app.model.state.battle.phase == "prep":
					selected = g.actor; moving_id = g.id; selected_pad = g.pad; dragging = true; drag_origin = get_global_mouse_position(); return
		if not event.pressed:
			var moved = dragging and drag_origin.distance_to(get_global_mouse_position()) > 8
			if moved or Rect2(Vector2.ZERO,stage.size).has_point(local):
				for i in range(app.model.map_data().pads.size()):
					if local.distance_to(app.model.pad_position(i)) < 46: drop_pad(i); dragging = false; ghost.visible = false; return
				if dragging: app.notify("无效落点 · 没有扣粮")
			dragging = false; ghost.visible = false

func refresh() -> void:
	var b = app.model.state.battle
	if b.is_empty(): return
	speed_button.text=str(app.speed)+"×"
	speed_button.tooltip_text="下一档 %s× · 1→1.5→2→3→1；仅加速主战斗" % str([1,1.5,2,3][(app.model.state.settings.main_speed_index+1)%4])
	if objective_art:
		objective_art.texture=app.art.texture("s4_seedling_healthy" if b.objective.hp>0 else "s4_seedling_wilted")
		objective_label.text="任务苗 %d/3%s" % [b.objective.hp," · 已结束" if b.objective.done else ""]
	hud.text = "仓 %d · 粮 %d · 已上场 %d/%d" % [b.hp,b.food,b.guardians.size(),app.model.team_cap()]
	hud.add_theme_font_size_override("font_size",17)
	var texts = {"prep":"准备 %d/%d" % [mini(app.model.level().waves.size(),b.wave+1),app.model.level().waves.size()],"battle":"第 %d/%d 波" % [b.wave+1,app.model.level().waves.size()],"reward":"守住了！选一项改良","victory":"今夜的小院很安心","defeat":"萝卜仓空了 · 换阵再试"}
	if app.paused and b.phase == "battle": hint.text = "已暂停 · 现场已保存，确认后继续"
	elif b.phase=="prep" and b.plots[0] == 2 and b.wave == 0: hint.text = "← 收下萝卜  +5粮，再拖伙伴到草垫"
	elif b.phase=="prep" and not app.model.can_start(): hint.text = "至少放一位能攻击的伙伴才能开始"
	else: hint.text = texts[b.phase]
	start.text = "领取改良" if b.phase=="reward" else "继续守护" if app.paused and b.phase == "battle" else "暂停" if b.phase == "battle" else ("下一关" if not app.next_level_id().is_empty() else "查看通关") if b.phase=="victory" else "重新布阵" if b.phase=="defeat" else "开始守护"
	start.disabled = b.phase == "prep" and not app.model.can_start()
	repair_button.disabled = b.phase != "prep" or not selected.is_empty() or not selected_facility.is_empty() or b.hp >= 10 or b.food < 2 or b.repair_used
	for i in range(b.plots.size()):
		var p=b.plots[i];var button=plot_buttons[i];var spec=app.model.crop(b.plot_crops[i]);var ripe=app.model.mature(i)
		button.text="播种" if p==-1 else "收获 +%d" % (spec.main_food+(1 if "harvest_bonus" in b.upgrades else 0)) if ripe else "%d/%d" % [p,spec.main_waves]
		button.icon = app.art.texture(CROP_ART[b.plot_crops[i]] if ripe else "sprout_icon"); button.expand_icon = true; button.add_theme_constant_override("icon_max_width",32)
		button.disabled = b.phase != "prep" or not selected.is_empty() or not selected_facility.is_empty()
		plot_art[i].visible = p != -1
		plot_art[i].texture = app.art.texture(CROP_ART[b.plot_crops[i]] if ripe else "sprout_icon")
	for slot in range(facility_nodes.size()):
		var alias="s3_facility_socket"
		for f in b.get("facilities",[]):
			if f.slot_id==slot: alias=("s3_root_" if f.facility_id=="root_trap" else "s3_pod_")+("ready" if f.state=="armed" else "used")
		facility_nodes[slot].texture=app.art.texture(alias)
	for child in prelude.get_children(): prelude.remove_child(child);child.queue_free()
	if b.wave < app.model.level().waves.size():
		for lane in range(2):
			var row=HBoxContainer.new();prelude.add_child(row)
			var count = 0
			var enemies = []
			for spawn in app.model.wave_queue():
				if spawn.lane == lane: count += 1; enemies.append(spawn.enemy)
			var label = Label.new(); label.text = "%s路 %d" % ["上" if lane==0 else "下",count]; label.add_theme_font_size_override("font_size",15);label.custom_minimum_size.x=60;row.add_child(label)
			for actor in ["slime","armadillo","shell_slime","roller","sprout_slime","herb_snail","burrow_mole"]:
				if actor in enemies:
					var img = TextureRect.new();img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;img.texture = app.art.portrait(app.model.definition(actor,false).actor); img.custom_minimum_size = Vector2(30,28); img.mouse_filter = MOUSE_FILTER_IGNORE; row.add_child(img)
					if actor in ["shell_slime","roller"]:app.picture(img,"armor_icon" if actor=="shell_slime" else "rapid_icon",Rect2(18,0,12,12))
	queue_redraw()

func sync_actors() -> void:
	var b = app.model.state.battle
	var live = []
	for g in b.guardians+b.enemies:
		if g.hp <= 0: continue
		live.append(g.id)
		if not nodes.has(g.id):
			var view = Actor.new(); view.setup(app.art,g.actor if g.has("pad") else app.model.definition(g.actor,false).actor,(.99 if g.actor=="shell_slime" else .9)*app.model.definition(g.actor,false).get("render_scale",1.0)); stage.add_child(view); nodes[g.id] = view
		var node = nodes[g.id]
		node.position = app.model.pad_position(g.pad) if g.has("pad") else app.model.enemy_position(g)
		node.hp = float(g.hp)/(app.model.stats(g.actor).hp if g.has("pad") else g.get("max_hp",app.model.definition(g.actor,false).hp))
		node.combat_speed=app.speed if not app.paused and b.phase=="battle" else 0.0
		node.shield=g.get("shield",0)
		node.focused=g.id==b.get("focus_id",-1)
		node.underground=g.get("burrow_state","")=="underground"
		if node.focused:node.focus_texture=app.art.texture("s4_focus_ring")
		if g.get("elite",false):node.badge_texture=app.art.texture("s4_elite_badge")
		node.slowed=g.get("slow",0)>0
		node.hasted=g.get("buff_until",0)>b.tick
		if node.hasted:node.haste_texture=app.art.texture("s3_haste_mark")
		if not g.has("pad") and g.actor in ["shell_slime","roller"]:node.badge_texture=app.art.texture("armor_icon" if g.actor=="shell_slime" else "rapid_icon")
		node.reduced_motion = app.model.state.settings.reduced_motion
		node.set_pose(g.pose)
	for id in nodes.keys():
		if not id in live: nodes[id].queue_free(); nodes.erase(id)

func _draw() -> void:
	if is_instance_valid(range_layer):range_layer.queue_redraw()

func draw_ranges() -> void:
	if app == null: return
	var b = app.model.state.battle
	for z in b.get("zones",[]):
		range_layer.draw_texture_rect(app.art.texture("s4_mycelium_zone"),Rect2(z.x-z.radius,z.y-z.radius,z.radius*2,z.radius*2),false)
	for ghost_unit in b.get("ghosts",[]):
		var point=app.model.pad_position(ghost_unit.pad);range_layer.draw_circle(point,34,Color(.7,.8,.5,.35));range_layer.draw_arc(point,35,0,TAU,40,Color("b2987b"),2)
	for enemy in b.enemies:
		if enemy.get("burrow_state","")=="warning":
			var point=app.model.enemy_position({"lane":enemy.lane,"distance":app.model.path_length(enemy.lane)*.65});range_layer.draw_arc(point,30,0,TAU,40,Color("ad805e"),4)
	if b.wave == 0 and b.phase == "prep" and b.guardians.is_empty() and b.food >= 7:
		range_layer.draw_arc(app.model.pad_position(0),47,0,TAU,48,Color("8da669"),4,true)
	if not selected_facility.is_empty():
		for slot in range(2):
			var p=app.model.facility_position(slot)
			range_layer.draw_arc(p,70,0,TAU,64,Color("8da669"),3,true)
		return
	if selected.is_empty(): return
	var pointer = stage.get_local_mouse_position()
	for i in range(app.model.map_data().pads.size()):
		var pos = app.model.pad_position(i)
		var occupied = false
		for g in app.model.state.battle.guardians:
			if g.pad == i and g.id != moving_id: occupied = true
		range_layer.draw_arc(pos,43,0,TAU,48,Color("d2917a") if occupied else Color("759968"),3,true)
		if pointer.distance_to(app.model.pad_position(i)) < 50 or selected_pad == i:
			var radius = app.model.stats(selected).radius
			range_layer.draw_circle(pos,radius,Color(.5,.65,.37,.12))
			range_layer.draw_arc(pos,radius,0,TAU,96,Color(.5,.65,.37,.65),2,true)

func select_trap(id: String) -> void:
	if app.model.state.battle.phase!="prep": app.notify("开始守护后不能换装或退款");return
	cancel_drag();selected_facility=id
	app.notify("点道路上的设施落点 · 本波一次性，未触发也消耗 · Esc取消")
	queue_redraw()
