extends Control
## In-game editing of the same authored data used by the campaign and validator.
const Catalog=preload("res://scripts/garden_guard/s5_campaign_catalog.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const GroundArt=preload("res://scripts/garden_guard/s5_ground_art.gd")
const SceneTheme=preload("res://scripts/garden_guard/s5_scene_theme.gd")
const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
class MapBoard extends Control:
	var editor: Control
	var moving_point=-1
	func grid_cell(p: Vector2) -> Array:
		p=p*960.0/size.x
		return [clampi(roundi((p.x-60)/56),0,14),clampi(roundi((p.y-88)/56),0,7)]
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				if editor.tool=="move":
					var path=editor.draft.recipe.variants[0].paths[editor.lane];var cell=grid_cell(event.position);moving_point=path.find(cell)
					if moving_point<0:editor.feedback("请拖动当前路线上的圆形折点。")
				else:editor.edit_cell(grid_cell(event.position))
			elif moving_point>=0:editor.changed();moving_point=-1
			accept_event()
		elif event is InputEventMouseMotion and moving_point>=0:
			editor.move_point(moving_point,grid_cell(event.position));accept_event()
	func _draw() -> void:
		if editor.draft.is_empty():return
		var factor=size.x/960.0;draw_rect(Rect2(Vector2.ZERO,size),Color("e6edcf"))
		var r=editor.draft.recipe
		for x in range(15):
			for y in range(8):draw_circle(Vector2(60+56*x,88+56*y)*factor,2,Color("aab494"))
		for lane in range(r.variants[0].paths.size()):
			var path=r.variants[0].paths[lane];var points=PackedVector2Array()
			for p in path:points.append(Vector2(60+56*p[0],88+56*p[1])*factor)
			var color=Color("795247") if lane==editor.lane else Color("b59d7a")
			if points.size()>1:
				draw_polyline(points,color,10 if lane==editor.lane else 5,true)
				var direction := points[0].direction_to(points[1])
				GroundArt.route_entry(self, points[0]+direction*18.0, direction, .8 if lane==editor.lane else .4, .74)
				draw_mechanics(lane, points)
			for i in range(points.size()):draw_circle(points[i],5 if lane==editor.lane else 3,color)
		for i in range(r.pad_cells.size()):
			var p=r.pad_cells[i];var point=Vector2(60+56*p[0],88+56*p[1])*factor
			draw_circle(point,17,Color("bac996"));draw_arc(point,17,0,TAU,32,Color("795247"),2,true)
			draw_string(editor.app.ui_theme.default_font,point+Vector2(-6,5),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("493126"))
		for p in r.wetland_cells:draw_rect(Rect2(Vector2(44+56*p[0],72+56*p[1])*factor,Vector2(32,32)*factor),Color(.25,.55,.62,.5))
		var slots: Array=r.get("facility_cells",[])
		for i in range(slots.size()):
			if not Catalog.cell(slots[i]):continue
			var p: Array=slots[i]
			var point: Vector2 = Vector2(60+56*p[0],88+56*p[1])*factor
			var tint := Color("704c3a") if i==editor.lane else Color("9b8068")
			draw_circle(point,9,Color("ecdcbb"),true,-1,true)
			draw_arc(point,9,0,TAU,24,tint,1.5,true)
			draw_line(point-Vector2(4,0),point+Vector2(4,0),tint,1.5,true)
			draw_line(point-Vector2(0,4),point+Vector2(0,4),tint,1.5,true)
	func draw_mechanics(lane: int, points: PackedVector2Array) -> void:
		var config: Dictionary = editor.draft.get("mechanics", {})
		if not MechanismUI.active(config):
			return
		var font: Font = editor.app.ui_theme.default_font
		var escort: Variant = config.get("escort")
		if escort is Dictionary and escort.get("lane") == lane and escort.get("stops") is Array:
			for index in escort.stops.size():
				var stop: Variant = escort.stops[index]
				if stop is Dictionary and (stop.get("progress") is int or stop.get("progress") is float):
					var at := MechanismUI.route_fraction(points, float(stop.progress))
					MechanismUI.draw_station(self, at, font, str(index + 1), false, index == editor.wave)
		for spawn in editor.draft.waves[editor.wave].spawns:
			if spawn.lane != lane:
				continue
			if spawn.has("ambush_progress"):
				var at := MechanismUI.route_fraction(points, spawn.ambush_progress)
				MechanismUI.draw_station(self, at, font, "伏", false, true)
			if spawn.get("boss", false):
				MechanismUI.draw_station(self, points[0] + Vector2(10, -18), font, "首", false, true)
var app: Node
var draft: Dictionary={}
var original: Dictionary={}
var lane=0
var wave=0
var tool="path"
var dirty=false
var board: Control
var panel_body: VBoxContainer
var wave_body: VBoxContainer
var selector: OptionButton
var name_field: LineEdit
var export_mode="one"
var undo_stack=[]
var redo_stack=[]
var checkpoint: Dictionary={}
var undo_button: Button
var redo_button: Button
func setup(controller: Node,id: String) -> void:
	app=controller;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);z_index=40
	load_level(id);rebuild()
func load_level(id: String) -> void:
	draft=app.model.campaign.level(id).duplicate(true);original=draft.duplicate(true);checkpoint=draft.duplicate(true);undo_stack=[];redo_stack=[];lane=0;wave=0;dirty=false
func rebuild() -> void:
	for child in get_children():remove_child(child);child.queue_free()
	lane=clampi(lane,0,draft.recipe.variants[0].paths.size()-1)
	app.panel(self,Rect2(0,0,1280,720),Color("f6ecd5"))
	app.button(self,"返回关卡",Rect2(20,16,130,44),request_close)
	selector=OptionButton.new();selector.position=Vector2(165,16);selector.size=Vector2(185,44);add_child(selector)
	selector.get_popup().max_size=Vector2i(420,480)
	var ids: Array=app.model.campaign.ids().duplicate()
	if app.preview:
		ids.append_array(app.model.campaign.sample_entries.keys().filter(func(id): return Catalog.valid_sample_id(id)))
	for id in ids:
		var suffix: String = "隔离样板" if Catalog.valid_sample_id(id) else "第%d章" % app.model.campaign.chapter_number(id)
		selector.add_item(id+" · "+suffix)
	selector.select(ids.find(draft.id))
	selector.item_selected.connect(func(index):
		var id: String=ids[index]
		if dirty:app.confirm("确认放弃未保存修改并切换到"+id+"？",func():load_level(id);rebuild());selector.select(ids.find(draft.id))
		else:load_level(id);rebuild())
	name_field=LineEdit.new();name_field.position=Vector2(365,16);name_field.size=Vector2(335,44);name_field.text=draft.name;name_field.max_length=48;add_child(name_field)
	name_field.text_changed.connect(func(value):draft.name=value;changed())
	var save: Button = app.button(self,"保存关卡",Rect2(720,16,160,44),save_map)
	if Catalog.valid_sample_id(draft.id):
		save.disabled = true
		save.tooltip_text = "隔离样板使用「导入 / 导出」导出草稿"
	app.button(self,"验证游玩",Rect2(892,16,160,44),func():
		var issue=Catalog.validate(draft)
		if not issue.is_empty():feedback("无法开始："+issue);return
		if MechanismUI.active(draft.get("mechanics", {})):
			app.campaign_view.show_mechanics(draft, app.start_editor_test.bind(draft), "验证布阵")
		else:
			app.start_editor_test(draft))
	app.button(self,"导入 / 导出",Rect2(1064,16,196,44),file_menu)
	board=MapBoard.new();board.editor=self;board.position=Vector2(20,90);board.size=Vector2(800,450);board.mouse_default_cursor_shape=Control.CURSOR_CROSS;add_child(board)
	var tabs=TabContainer.new();tabs.position=Vector2(840,80);tabs.size=Vector2(420,550);add_child(tabs)
	panel_body=scroll_tab(tabs,"地图与参数");build_properties()
	wave_body=scroll_tab(tabs,"波次");build_waves()
	build_mechanics_editor(scroll_tab(tabs, "新版机制"))
	var help=scroll_tab(tabs,"使用说明")
	app.s4_menu.text(help,"地图：支持1至4条路线。拖动折点会带动相邻线段。添加斜向折点会自动补一个直角。入口在左边界，基地在右边界。\n\n守位和湿地：切换工具后点击网格增删。设施槽：选中路线，再点该路线内的道路，为每条路线指定一个相隔足够远的设施槽。\n\n波次：按入口指定敌人和出场帧，20帧=1秒。每波至少一名来敌在0帧出场，其余入口可错开或留空。减少路线后，移除入口的来敌移至最后一个保留入口。\n\n保存只写入本机自定义关卡，正在进行的战斗保留快照。验证游玩不写入玩家进度。",16)
	var overview := "编辑 %s · 内容版本 %s · %d 路 / %d 波。保存前可随时撤销本次改动。" % [draft.id,draft.get("content_revision",1),draft.recipe.variants[0].paths.size(),draft.waves.size()]
	var summary: Label = app.label(self,overview,Vector2(24,555),17)
	summary.size.x=790
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	app.button(self,"撤销本次修改",Rect2(840,646,200,44),func():draft=original.duplicate(true);checkpoint=draft.duplicate(true);undo_stack=[];redo_stack=[];dirty=false;rebuild())
	undo_button=app.button(self,"撤销一步",Rect2(20,646,140,44),undo);undo_button.disabled=undo_stack.is_empty()
	redo_button=app.button(self,"重做一步",Rect2(172,646,140,44),redo);redo_button.disabled=redo_stack.is_empty()
	app.button(self,"检查当前关卡",Rect2(1050,646,210,44),func():var issue=Catalog.validate(draft);feedback("检查通过，可以保存或验证游玩。" if issue.is_empty() else "请修正："+issue))
func scroll_tab(tabs: TabContainer,title: String) -> VBoxContainer:
	var scroll=ScrollContainer.new();scroll.name=title;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;tabs.add_child(scroll)
	var body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",8);scroll.add_child(body);return body
func option(body: VBoxContainer,title: String,names: Array,current: int,action: Callable) -> OptionButton:
	app.s4_menu.text(body,title,16);var choice=OptionButton.new();choice.custom_minimum_size.y=38;body.add_child(choice)
	for item in names:choice.add_item(str(item))
	choice.select(current);choice.item_selected.connect(action);return choice
func number(body: VBoxContainer,title: String,value: float,low: float,high: float,step: float,action: Callable) -> SpinBox:
	var row=HBoxContainer.new();body.add_child(row);var label=Label.new();label.text=title;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(label)
	var spin=SpinBox.new();spin.min_value=low;spin.max_value=high;spin.step=step;spin.value=value;spin.custom_minimum_size=Vector2(140,36);row.add_child(spin);spin.value_changed.connect(action);return spin

func build_mechanics_editor(body: VBoxContainer) -> void:
	app.s4_menu.text(body, "关卡机制配置", 18)
	app.s4_menu.text(body, "编辑 mechanics 对象后应用到当前草稿。站点与伏击将标在地图上。到「波次」可编辑追车、伏击和首领来敌。", 15)
	var rules: PackedStringArray = []
	for id in MechanismUI.Mechanics.RULES:
		rules.append("%s  %s" % [id, MechanismUI.Mechanics.rule_name(id)])
	app.s4_menu.text(body, "可用规则\n" + "\n".join(rules), 14)
	var source := TextEdit.new()
	source.name = "MechanicsConfig"
	source.custom_minimum_size.y = 182
	source.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	source.text = JSON.stringify(draft.get("mechanics", {}), "  ")
	source.placeholder_text = "{\"version\": 1, \"briefing\": \"出征说明\", \"rules\": []}"
	body.add_child(source)
	var apply: Button = app.s4_menu.choice(body, "应用配置", apply_mechanics_json.bind(source))
	apply.name = "ApplyMechanicsConfig"
	app.s4_menu.text(body, "空对象移除机制。应用后使用「检查当前关卡」校验组合，或「验证游玩」查看出征简报并进入实战。", 14)

func apply_mechanics_json(source: TextEdit) -> void:
	var parser := JSON.new()
	if parser.parse(source.text) != OK:
		feedback("机制 JSON 第 %d 行：%s" % [parser.get_error_line(), parser.get_error_message()], true)
		return
	if not parser.data is Dictionary:
		feedback("机制配置须为 JSON 对象。", true)
		return
	if parser.data.is_empty():
		draft.erase("mechanics")
	else:
		draft.mechanics = Catalog.norm(parser.data)
	changed()
	build_waves()
func build_properties() -> void:
	var is_v2=draft.get("balance_revision","")=="S5-2"
	var authored: bool=draft.get("campaign_rules",1)==2
	var rule_label := "S5新战斗属性 · 显式错峰队列" if is_v2 else "旧S5自定义图 · 保留原战斗规则"
	if authored:rule_label="S7 主线规则 · 固定波次"
	app.s4_menu.text(panel_body,rule_label,15)
	var difficulty: Variant=draft.get("difficulty")
	if difficulty is Dictionary:
		app.s4_menu.text(panel_body,"难度 %s · 威胁预算 %s" % [difficulty.get("profile",""),difficulty.get("budget","")],15)
	if not is_v2:
		app.s4_menu.choice(panel_body,"转为S5新规则副本",func():draft=Catalog.convert_balance_v2(draft);changed();rebuild())
	var count=draft.recipe.variants[0].paths.size();var names=[]
	for i in range(count):names.append("路线%d" % (i+1))
	option(panel_body,"当前路线",names,lane,func(i):lane=i;board.queue_redraw())
	var tools := ["path","move","pads","wetland","highground","facility"]
	option(panel_body,"编辑工具",["添加道路折点","拖动道路折点","守位增删","湿地增删","指定高台","指定设施槽"],tools.find(tool),func(i):tool=tools[i])
	var row=HBoxContainer.new();panel_body.add_child(row)
	for entry in [["重画选中路线","clear"],["删除末点","pop"]]:
		var action=entry[1];var button=Button.new();button.text=entry[0];button.custom_minimum_size.y=38;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(button)
		button.pressed.connect(func():
			var path=draft.recipe.variants[0].paths[lane]
			if action=="clear":path.clear();tool="path";changed()
			elif not path.is_empty():path.pop_back();changed())
	var minimum_lanes := 2 if draft.goal=="dual" else 1
	var lane_labels: Array=[]
	for route_count in range(minimum_lanes,5):lane_labels.append("%d路" % route_count)
	option(panel_body,"入口数量",lane_labels,count-minimum_lanes,func(index):set_lanes(index+minimum_lanes))
	option(panel_body,"保卫目标",["守住仓库","收获2株并守住","护送运菜车","双粮筐"],["survive","harvest","escort","dual"].find(draft.goal),func(index):
		draft.goal=["survive","harvest","escort","dual"][index]
		if draft.goal=="dual" and count==1:align_exits();set_lanes(2)
		else:align_exits();changed();rebuild())
	var theme_ids := SceneTheme.ids()
	var theme_labels := theme_ids.map(func(id):return SceneTheme.theme(id).get("name",id))
	option(panel_body,"场景",theme_labels,theme_ids.find(draft.map),func(index):draft.map=theme_ids[index];changed())
	number(panel_body,"初始粮",draft.initial_food,4,40,1,func(value):draft.initial_food=int(value);changed())
	number(panel_body,"上场人数",draft.team_cap,4,mini(12,draft.recipe.pad_cells.size()),1,func(value):draft.team_cap=int(value);changed())
	number(panel_body,"生命倍率",draft.hp_multiplier,.6,3,.05,func(value):draft.hp_multiplier=value;changed())
	for terrain in ["highground","wetland","fertile"]:
		var id=terrain;var box=CheckBox.new();box.text={"highground":"启用高台","wetland":"启用湿地","fertile":"启用沃土"}[id];box.button_pressed=id in draft.enabled_terrain;panel_body.add_child(box)
		box.toggled.connect(func(on):
			if on and not id in draft.enabled_terrain:draft.enabled_terrain.append(id)
			elif not on:draft.enabled_terrain.erase(id)
			changed())
func align_exits() -> void:
	for i in range(draft.recipe.variants[0].paths.size()):
		var path=draft.recipe.variants[0].paths[i]
		while path.size()>1 and path[-1][0]>=13:path.pop_back()
		if path.is_empty():continue
		var y=2 if i%2==0 else 5
		if draft.goal!="dual":y=3
		for p in [[13,path[-1][1]],[13,y],[14,y]]:
			if path[-1]!=p:path.append(p)
func set_lanes(count: int) -> void:
	var paths=draft.recipe.variants[0].paths
	var original_count: int=paths.size()
	while paths.size()>count:paths.pop_back()
	while paths.size()<count:
		var entries: Array=paths.filter(func(path):return not path.is_empty()).map(func(path):return path[0][1])
		var y: int=[0,7,2,5,1,6,3,4].filter(func(row):return not row in entries)[0]
		var exit_y: int=3
		if draft.goal=="dual":exit_y=2 if paths.size()%2==0 else 5
		elif not paths[0].is_empty():exit_y=paths[0][-1][1]
		var new_path: Array=[[0,y]]
		if y!=exit_y:new_path.append_array([[7,y],[7,exit_y]])
		new_path.append([14,exit_y])
		paths.append(new_path)
	if draft.recipe.has("facility_cells"):draft.recipe.facility_cells.resize(count)
	if count<original_count:
		for edited_wave in draft.waves:
			for spawn in edited_wave.spawns:spawn.lane=mini(spawn.lane,count-1)
	lane=mini(lane,count-1)
	changed()
	rebuild()
func edit_cell(cell: Array) -> void:
	var r=draft.recipe
	if tool=="path":
		var path=r.variants[0].paths[lane]
		if not path.is_empty() and path[-1]==cell:return
		if not path.is_empty() and path[-1][0]!=cell[0] and path[-1][1]!=cell[1]:path.append([cell[0],path[-1][1]])
		path.append(cell)
	elif tool in ["pads","wetland"]:
		var points=r.pad_cells if tool=="pads" else r.wetland_cells
		if cell in points:points.erase(cell)
		else:points.append(cell)
		r.highground_pad=mini(r.highground_pad,maxi(0,r.pad_cells.size()-1))
	elif tool=="facility":
		if not r.has("facility_cells"):
			r.facility_cells=[]
			r.facility_cells.resize(r.variants[0].paths.size())
		r.facility_cells[lane]=cell
	else:
		if not cell in r.pad_cells:feedback("高台需要点在一个已有守位上。",true);return
		r.highground_pad=r.pad_cells.find(cell)
	changed()
func move_point(index: int,cell: Array) -> void:
	var path=draft.recipe.variants[0].paths[lane]
	if index<0 or index>=path.size():return
	var old=path[index].duplicate()
	if index==0:cell[0]=0
	if index==path.size()-1:cell[0]=14
	if index>0:
		if path[index-1][0]==old[0]:path[index-1][0]=cell[0]
		else:path[index-1][1]=cell[1]
	if index+1<path.size():
		if path[index+1][0]==old[0]:path[index+1][0]=cell[0]
		else:path[index+1][1]=cell[1]
	path[index]=cell;board.queue_redraw()
func build_waves() -> void:
	for child in wave_body.get_children():wave_body.remove_child(child);child.queue_free()
	var names=[]
	for i in range(draft.waves.size()):names.append("第%d波" % (i+1))
	wave=mini(wave,draft.waves.size()-1)
	option(wave_body,"编辑波次",names,wave,func(i):wave=i;board.queue_redraw();build_waves())
	app.s4_menu.choice(wave_body,"复制当前波到末尾",func():
		if draft.waves.size()>=8:feedback("每关最多8波。",true);return
		var copy=draft.waves[wave].duplicate(true);copy.wave=draft.waves.size()+1;draft.waves.append(copy);changed();build_waves())
	app.s4_menu.choice(wave_body,"删除当前波",func():
		if draft.waves.size()<=3:feedback("每关至少3波。",true);return
		draft.waves.remove_at(wave)
		for i in range(draft.waves.size()):draft.waves[i].wave=i+1
		changed();build_waves())
	var spawns=draft.waves[wave].spawns
	if draft.get("formation_revision") == 1:
		var formation_labels: Dictionary = Catalog.Mechanics.FORMATIONS
		var formations: Array = formation_labels.keys()
		var selected: int = formations.find(draft.waves[wave].get("formation"))
		option(wave_body, "编队类型 · 出场间距按下方队列编辑", formation_labels.values(), selected, func(index):
			draft.waves[wave].formation = formations[index]
			changed())
	var v2: bool=draft.get("balance_revision","")==Catalog.Balance.REVISION
	var enemy_ids: Array=Catalog.ENEMIES+Catalog.Balance.SUPPORT_ENEMIES if v2 else Catalog.ENEMIES
	var ranked: int=Catalog.Balance.campaign_number(draft.id)
	var is_tuned: bool=draft.get("tuning_revision")==Catalog.Balance.TUNING_REVISION
	var authored: bool=draft.get("campaign_rules",1)==2
	if v2 and (authored or (ranked>=5 and (is_tuned or spawns.any(func(s):return s.enemy==Catalog.Balance.SHELL_THROWER)))):
		enemy_ids.append(Catalog.Balance.SHELL_THROWER)
	var support: Dictionary=Catalog.Balance.support().enemies
	var enemy_labels: Array=enemy_ids.map(func(id):
		if id==Catalog.Balance.SHELL_THROWER:return Catalog.Balance.shell_thrower().enemy.name
		return support[id].name if support.has(id) else app.model.definition(id,false).get("name",id))
	for i in range(spawns.size()):
		var index=i;var spawn=spawns[index];app.s4_menu.text(wave_body,"来敌%d" % (i+1),16)
		option(wave_body,"类型",enemy_labels,enemy_ids.find(spawn.enemy),func(value):
			if spawn.enemy==enemy_ids[value]:return
			spawn.enemy=enemy_ids[value]
			spawn.erase("throw_damage")
			spawn.erase("throw_armor")
			if spawn.enemy in ["herb_snail","burrow_mole",Catalog.Balance.SHELL_THROWER]+Catalog.Balance.SUPPORT_ENEMIES:spawn.erase("elite")
			if spawn.enemy==Catalog.Balance.SHELL_THROWER:
				if authored:spawn.throw_damage=12
				elif is_tuned:spawn.merge(Catalog.Balance.WaveTuning.throw_stats(ranked))
				else:
					spawn.throw_damage=Catalog.Balance.thrower_damage(ranked)
					var armor: int=Catalog.Balance.thrower_armor(ranked)
					if armor>0:spawn.throw_armor=armor
			changed();build_waves())
		if authored and spawn.enemy==Catalog.Balance.SHELL_THROWER:
			number(wave_body,"远投伤害",spawn.get("throw_damage",12),1,40,1,func(value):spawn.throw_damage=int(value);changed())
			number(wave_body,"远投护甲",spawn.get("throw_armor",0),0,50,1,func(value):spawn.throw_armor=int(value);changed())
		number(wave_body,"入口",spawn.lane+1,1,draft.recipe.variants[0].paths.size(),1,func(value):spawn.lane=int(value)-1;changed())
		number(wave_body,"出场秒数 · 精确到0.05秒",spawn.at_tick*.05,0,180,.05,func(value):spawn.at_tick=roundi(value*20);changed())
		add_mechanism_spawn_controls(spawn)
		if draft.get("balance_revision","")=="S5-2":
			var elite=CheckBox.new();elite.text="精英 · 生命×1.6／漏怪+1";elite.button_pressed=spawn.get("elite",false);wave_body.add_child(elite)
			elite.disabled=spawn.enemy in ["herb_snail","burrow_mole",Catalog.Balance.SHELL_THROWER]+Catalog.Balance.SUPPORT_ENEMIES
			elite.toggled.connect(func(value):spawn.elite=value;changed())
		app.s4_menu.choice(wave_body,"删除这名来敌",func():spawns.remove_at(index);changed();build_waves())
	app.s4_menu.choice(wave_body,"添加来敌",func():
		if spawns.size()>=80:feedback("每波最多80名来敌。",true);return
		spawns.append({"enemy":"slime","lane":0,"at_tick":0 if spawns.is_empty() else spawns[-1].at_tick+60});changed();build_waves())

func add_mechanism_spawn_controls(spawn: Dictionary) -> void:
	var config: Dictionary = draft.get("mechanics", {})
	if config.has("boss") or spawn.has("boss"):
		var boss := CheckBox.new()
		boss.text = "首领出场"
		boss.button_pressed = spawn.get("boss", false)
		wave_body.add_child(boss)
		boss.toggled.connect(func(on):
			if on:
				spawn.boss = true
				spawn.erase("elite")
			else:
				spawn.erase("boss")
			changed()
			build_waves())
	if not config.has("escort") and not spawn.has("cart_hunter"):
		return
	var hunter := CheckBox.new()
	hunter.text = "追击运菜车"
	hunter.button_pressed = spawn.get("cart_hunter", false)
	wave_body.add_child(hunter)
	hunter.toggled.connect(func(on):
		if on:
			spawn.cart_hunter = true
		else:
			spawn.erase("cart_hunter")
			spawn.erase("ambush_progress")
		changed()
		build_waves())
	if not hunter.button_pressed:
		return
	var ambush := CheckBox.new()
	ambush.text = "沿途伏击 · 提前 3 秒预警"
	ambush.button_pressed = spawn.has("ambush_progress")
	wave_body.add_child(ambush)
	ambush.toggled.connect(func(on):
		if on:
			spawn.ambush_progress = .5
		else:
			spawn.erase("ambush_progress")
		changed()
		build_waves())
	if ambush.button_pressed:
		number(wave_body, "伏击道路位置 (%)", float(spawn.ambush_progress) * 100, 10, 92, 1, func(value):
			spawn.ambush_progress = value / 100.0
			changed())
func changed() -> void:
	# Derived design annotations cannot outlive edits to their actual flat queue.
	for index in range(draft.waves.size()):
		var edited_wave: Dictionary=draft.waves[index]
		if index<checkpoint.waves.size() and edited_wave.spawns==checkpoint.waves[index].spawns:continue
		for key in ["groups","count","total_entities_upper_bound","resolved_threat","counter_groups","first_spawn_tick_by_lane","last_spawn_tick","raw_hp_including_children","free_arrival_sync"]:edited_wave.erase(key)
	if draft!=checkpoint:undo_stack.append(checkpoint);undo_stack=undo_stack.slice(-64);redo_stack=[];checkpoint=draft.duplicate(true)
	dirty=draft!=original;board.queue_redraw()
	if undo_button!=null:undo_button.disabled=undo_stack.is_empty();redo_button.disabled=redo_stack.is_empty()
	var issue=Catalog.validate(draft)
	feedback("已修改，尚未保存。"+("检查通过。" if issue.is_empty() else "请修正："+issue))
func undo() -> void:
	if undo_stack.is_empty():return
	redo_stack.append(draft.duplicate(true));draft=undo_stack.pop_back();checkpoint=draft.duplicate(true);dirty=draft!=original;rebuild();feedback("已撤销一步。")
func redo() -> void:
	if redo_stack.is_empty():return
	undo_stack.append(draft.duplicate(true));draft=redo_stack.pop_back();checkpoint=draft.duplicate(true);dirty=draft!=original;rebuild();feedback("已重做一步。")
func feedback(message: String,_failure: bool=false) -> void:
	app.notify(message)
func save_map() -> bool:
	if Catalog.valid_sample_id(draft.id):
		feedback("隔离样板可通过导出保存草稿。",true)
		return false
	for w in draft.waves:Catalog.sort_spawns(w.spawns)
	if not app.model.campaign.save_override(draft):feedback("未保存："+app.model.campaign.error,true);return false
	app.model.campaign.install(app.model);original=draft.duplicate(true);dirty=false
	feedback("已保存 "+draft.id+"。当前进行中的战斗保留原地图，新出征使用修改后的版本。");app.audio.sound("order");return true
func request_close() -> void:
	if dirty:app.confirm("当前关卡有未保存修改。确认放弃这些修改并返回？",func():app.close_editor())
	else:app.close_editor()
func file_menu() -> void:
	var body=app.s4_menu.page("关卡文件")
	for entry in [["导入一个JSON关卡","import","检查文件后载入编辑器；点保存后才应用。"],["导出当前关卡JSON","one","将当前编辑的关卡另存为 JSON 文件。"],["导出所有主线关卡","all","选择目标文件夹，分别保存全部关卡。"]]:
		var mode=entry[1]
		var card=app.s4_menu.info_card(body,entry[0],entry[2])
		app.s4_menu.choice(card,"选择文件夹" if mode=="all" else "选择文件",func():app.close_modal();choose_file(mode))
func choose_file(mode: String) -> void:
	export_mode=mode;var dialog=FileDialog.new();dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.use_native_dialog=true
	dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE if mode=="import" else FileDialog.FILE_MODE_OPEN_DIR if mode=="all" else FileDialog.FILE_MODE_SAVE_FILE
	if mode!="all":dialog.add_filter("*.json","关卡JSON")
	dialog.current_file=draft.id.to_lower()+".json";add_child(dialog)
	dialog.file_selected.connect(func(path):
		if mode=="import":import_file(path)
		else:export_one(path)
		dialog.queue_free())
	dialog.dir_selected.connect(func(path):export_all(path);dialog.queue_free());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.7)
func import_file(path: String) -> bool:
	var value=Catalog.norm(JSON.parse_string(FileAccess.get_file_as_string(path)));var issue=Catalog.validate(value)
	if not issue.is_empty():feedback("导入失败："+issue,true);return false
	var sample: bool = Catalog.valid_sample_id(value.id)
	if sample and not app.model.campaign.sample_entries.has(value.id):
		feedback("请在隔离样板试玩中导入样板草稿。", true)
		return false
	draft=value;original=app.model.campaign.level(draft.id).duplicate(true);checkpoint=draft.duplicate(true);undo_stack=[];redo_stack=[];lane=0;wave=0;dirty=true;rebuild()
	feedback("已导入 "+draft.id+"，检查通过。"+("可验证游玩或导出草稿。" if sample else "点保存后才应用。"))
	return true
func export_one(path: String) -> bool:
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:feedback("导出失败：目录不可写。",true);return false
	file.store_string(JSON.stringify(draft,"\t"));file.close();feedback("已导出当前关卡到 "+path);return true
func export_all(folder: String) -> bool:
	for id in app.model.campaign.ids():
		var file=FileAccess.open(folder.path_join(id.to_lower()+".json"),FileAccess.WRITE)
		if file==null:feedback("无法写入 "+id+"，已停止导出。",true);return false
		file.store_string(JSON.stringify(draft if draft.id==id else app.model.campaign.level(id),"\t"));file.close()
	feedback("已导出%d个独立JSON关卡到 %s" % [app.model.campaign.ids().size(),folder]);return true
