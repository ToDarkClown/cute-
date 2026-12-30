extends PanelContainer

## Embeddable, read-only. Host owns dismissal and pause/focus restoration.
signal close_requested
signal m19_honors_requested
signal m19_album_requested
var m19_album_profile:Dictionary={}
const Catalog = preload("res://scripts/garden_guard/m14/generated/core/campaign_codex/catalog.gd")
const Discovery = preload("res://scripts/garden_guard/s7_campaign_discovery.gd")
const BossArt = preload("res://scripts/garden_guard/s7_5b_regional_boss.gd")
const Landscape = preload("res://scripts/garden_guard/m14/generated/core/campaign_codex/vignette.gd")
const FACE = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const TABS = ["守卫", "怪物", "首领", "机制"]
const INK = Color("50352a")
const LEAF = Color("34664e")
const RED = Color("a13e25")
const PAPER = Color("fff6dc")
const POSES = {"idle":"待机","move":"移动","attack":"出手","heal":"治疗","aura":"光环","support_cast":"施法"}
var catalog := Catalog.new()
var large_type:=false
var tab := 0
var selected := [0,0,0,0]
var route := 0
var tier := 0
var reduced_motion := false
var ribbon: HBoxContainer
var list: VBoxContainer
var finder: LineEdit
var empty: Label
var paper: VBoxContainer
var scroll: ScrollContainer
var original_plate: Texture2D
var portrait: TextureRect
var frames: SpriteFrames
var pose := "idle"
var elapsed := 0.0
var frame := 0
var entries: Array[Button] = []

func _style(fill: Color, edge: Color, pad: int, radius: int = 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(pad)
	return box

func _panel(parent: Control, fill: Color, edge: Color, pad: int) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel", _style(fill, edge, pad))
	node.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(node)
	return node

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	parent.add_child(row)
	return row

func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	parent.add_child(column)
	return column

func _label(parent: Control, value: String, px: int = 17, tint: Color = INK) -> Label:
	var line := Label.new()
	line.text = value
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_theme_font_size_override("font_size", px+(2 if large_type else 0))
	line.add_theme_color_override("font_color", tint)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(line)
	return line

func _button(parent: Control, title: String, action: Callable, active: bool = false) -> Button:
	var b := Button.new()
	b.text = title
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 38
	b.add_theme_font_size_override("font_size", 16+(2 if large_type else 0))
	b.add_theme_stylebox_override("normal", _style(LEAF if active else Color("f9e5b8"), Color("315743") if active else Color("d3aa71"), 5))
	b.add_theme_stylebox_override("hover", _style(Color("ffda90"), RED, 5))
	b.add_theme_stylebox_override("pressed", _style(Color("dda664"), INK, 5))
	b.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Color("f78d33"), 0))
	b.add_theme_color_override("font_color", PAPER if active else INK)
	b.add_theme_color_override("font_focus_color", PAPER if active else INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _clear(parent: Control) -> void:
	for node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()

func _ready() -> void:
	theme = Theme.new()
	theme.default_font = FACE
	add_theme_stylebox_override("panel", _style(Color("74422b"), Color("492717"), 14, 20))
	var book := _column(self)
	ribbon = _row(book)
	var spread := _row(book)
	spread.size_flags_vertical = SIZE_EXPAND_FILL
	var side := _panel(spread, Color("f5deb1"), Color("bc8754"), 10)
	side.size_flags_horizontal = SIZE_FILL
	side.custom_minimum_size.x = 228
	var index_page := _column(side)
	finder = LineEdit.new()
	finder.placeholder_text = "名字、路线或关卡"
	finder.clear_button_enabled = true
	finder.add_theme_font_size_override("font_size", 15+(2 if large_type else 0))
	finder.add_theme_stylebox_override("normal", _style(PAPER, Color("c79e67"), 7))
	finder.add_theme_color_override("font_color", INK)
	finder.add_theme_color_override("font_placeholder_color", Color("846144"))
	finder.add_theme_color_override("caret_color", INK)
	finder.text_changed.connect(_filter)
	index_page.add_child(finder)
	empty = _label(index_page, "本册没有匹配条目", 16, RED)
	empty.hide()
	var directory := ScrollContainer.new()
	directory.size_flags_vertical = SIZE_EXPAND_FILL
	directory.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	directory.follow_focus = true
	index_page.add_child(directory)
	list = _column(directory)
	if Engine.has_meta("garden_guard_player"):
		var shelf = load("res://scripts/card_pack/m19_album_entry.gd").new()
		shelf.name = "M19HandbookAlbum"
		shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		index_page.add_child(shelf)
		shelf.setup(m19_album_profile, large_type)
		shelf.pressed.connect(func(): m19_album_requested.emit())
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_panel(spread, PAPER, Color("d4ab74"), 16).add_child(scroll)
	paper = _column(scroll)
	_open(tab)

func _open(which: int) -> void:
	tab = which
	finder.text = ""
	empty.hide()
	_clear(ribbon)
	var title := _label(ribbon, "萝卜田 · 冒险手册", 21, PAPER)
	title.custom_minimum_size.x = 202
	for i in TABS.size():
		_button(ribbon, "%s  %02d" % [TABS[i], catalog.tabs[i].size()], _open.bind(i), i == tab)
	if Engine.has_meta("garden_guard_player"):
		_button(ribbon, "收藏荣誉", func(): m19_honors_requested.emit())
	_button(ribbon, "合上", func(): close_requested.emit())
	_clear(list)
	entries.clear()
	for i in catalog.tabs[tab].size():
		var row: Dictionary = catalog.tabs[tab][i]
		var prefix := str(row.id) if tab == 2 else "%02d" % (i+1)
		var b := _button(list, prefix+"   "+row.name, _select.bind(i), false)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 46
		if tab < 2:
			var actor: String = row.get("actor", row.id)
			var clips := catalog.clips(actor)
			if clips != null:
				b.icon = clips.get_frame_texture("move" if actor == "claude" else "idle", 0)
				b.add_theme_constant_override("icon_max_width", 38)
		entries.append(b)
	_select(selected[tab])

func _filter(query: String) -> void:
	var term := query.strip_edges()
	var any_match := false
	for i in entries.size():
		var item: Dictionary = catalog.tabs[tab][i]
		var words: String = item.id + " " + item.name + " " + item.get("warn","")
		for rid in item.get("routes",[]):
			words += " " + str(catalog.paths[rid].name)
		if item.has("levels"):
			words += " " + " ".join(PackedStringArray(item.levels))
			if catalog.is_m12:
				for gid:String in item.levels:words+=" "+catalog.level_caption(gid)
		if catalog.is_m12 and tab==2:words+=" "+catalog.level_caption(str(item.id))
		entries[i].visible = term.is_empty() or words.findn(term) >= 0
		any_match = any_match or entries[i].visible
	empty.visible = not any_match
	if catalog.is_m11 and tab==1:_render()

func _select(i: int) -> void:
	selected[tab] = i
	route = 0
	tier = 0
	for j in entries.size():
		entries[j].add_theme_stylebox_override("normal", _style(Color("ffcb7b") if i == j else Color("fff1d0"), RED if i == j else Color("d9b57c"), 7))
	entries[i].grab_focus()
	_render()

func _choose(branch: int, stage: int) -> void:
	route = branch
	tier = stage
	_render()

func _render() -> void:
	frames = null
	original_plate = null
	_clear(paper)
	scroll.scroll_vertical = 0
	var item: Dictionary = catalog.tabs[tab][selected[tab]]
	var top := _row(paper)
	_label(top, item.name, 30, RED)
	var page := _label(top, "%s   /   %02d  ·  %02d" % [TABS[tab], selected[tab]+1, entries.size()], 16, LEAF)
	page.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	match tab:
		0: _guard(item)
		1: _enemy(item)
		2: _boss(item)
		3:
			_note("田间规则", item.detail)
			_note("布阵笔记", item.tip, true)
			if catalog.is_m11 and item.id=="evolution":
				_note("粮食还有什么用？",("仅备战时可装卸Q/W。战斗中可反复使用，左键成功释放才花粮，取消不扣粮。" if catalog.is_m12 else "备战时可换装Q/W。战斗中按对应键瞄准，左键成功释放才花粮，取消不扣粮。")+catalog.skill_quote+"。默契口令让每关第一次成功释放少花1粮。",true)
			_levels(item.levels, "适用关卡")

func _picture(parent: Control) -> TextureRect:
	var mount := _panel(parent, Color("f5e3b8"), Color("dfbc80"), 6)
	mount.size_flags_horizontal = SIZE_FILL
	mount.size_flags_vertical = SIZE_SHRINK_CENTER
	var landscape := Landscape.new()
	landscape.custom_minimum_size = Vector2(178,162)
	mount.add_child(landscape)
	var image := TextureRect.new()
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.custom_minimum_size = Vector2(178,162)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	landscape.add_child(image)
	return image

func _motion(actor: String, rid: String = "", stage: int = 0) -> VBoxContainer:
	var spread := _row(paper)
	portrait = _picture(spread)
	var info := _column(spread)
	frames = catalog.clips(actor, rid, stage)
	if frames == null:
		_label(info, "未找到该形态的动画", 16, RED)
		return info
	var key_id:="%s:%d"%[rid,stage]
	if catalog.is_m12 and load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").is_v2_key(key_id):
		original_plate=load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").approved_portrait(key_id)
	var actions := _row(info)
	if original_plate!=null:
		_button(actions,"原画",_play.bind("art"))
		var motion:=OptionButton.new()
		motion.name="M12FormActions";motion.tooltip_text="播放当前进化形态的实际动作"
		actions.add_child(motion)
		motion.add_item("查看动作");motion.set_item_disabled(0,true)
		var labels:Dictionary={"idle":"待机","attack":"施法" if actor=="fog" else "攻击","hurt":"受击","death":"倒地","m12_bite":"咬击","m12_paw":"挥爪","m12_bump":"反撞","recover":"起身"}
		if actor=="bigmouth" and stage>0 and frames.has_animation("m16_strike"):
			labels["m16_strike"]=(["肩撞","蓄力冲撞"] if rid=="bigmouth_bump" else ["盾击","重盾猛击"])[mini(stage,2)-1]
		for key:String in labels:
			if frames.has_animation(key):
				motion.add_item(labels[key]);motion.set_item_metadata(motion.item_count-1,key)
		motion.item_selected.connect(func(i:int):_play(str(motion.get_item_metadata(i)));motion.select(0))
	else:
		for key in POSES:
			if frames.has_animation(key):
				_button(actions, POSES[key], _play.bind(key))
	if original_plate!=null:
		_play("art")
	elif stage == 0 and actor == "claude" and not reduced_motion:
		_play("move")
	else:
		_play("attack" if stage > 0 and not reduced_motion else "idle")
	return info

func _play(key: String) -> void:
	pose = key
	elapsed = 0
	frame = 0
	portrait.texture = original_plate if pose=="art" else frames.get_frame_texture(pose, 0)

func _process(delta: float) -> void:
	if pose=="art" or frames == null or not is_visible_in_tree() or (reduced_motion and pose == "idle"):
		return
	elapsed += delta
	var duration := frames.get_frame_duration(pose, frame)/maxf(0.1, frames.get_animation_speed(pose))
	if elapsed < duration:
		return
	elapsed = 0
	frame += 1
	if frame >= frames.get_frame_count(pose):
		if reduced_motion or not frames.get_animation_loop(pose):
			_play("idle")
			return
		frame = 0
	portrait.texture = frames.get_frame_texture(pose, frame)

func _note(heading: String, body: String, accent: bool = false) -> void:
	var box := _column(_panel(paper, Color("e7eed0") if accent else Color("ffedc8"), Color("b8c696") if accent else Color("e9cc96"), 10))
	_label(box, heading, 17, LEAF if accent else RED)
	_label(box, body)

func _guard(item: Dictionary) -> void:
	var rid: String = item.routes[route]
	var path: Dictionary = catalog.paths[rid]
	var d := catalog.guard(item.id, rid, tier)
	var branches := _row(paper)
	for i in item.routes.size():
		var choice:=_button(branches, catalog.paths[item.routes[i]].name, _choose.bind(i,tier), route == i)
		if catalog.is_m11:
			choice.icon=catalog.badge(item.routes[i])
			choice.add_theme_constant_override("icon_max_width",26)
	var stages := _row(paper)
	for i in Catalog.STAGES.size():
		if catalog.is_m11:
			_button(stages,["初始形态","进化 · 4粮","超级进化 · 4粮"][i],_choose.bind(route,i),tier==i)
			continue
		_button(stages, Catalog.STAGES[i]+("  +%d粮" % catalog.price if i else "  E0"), _choose.bind(route,i), tier == i)
	var info := _motion(item.id, rid, tier)
	_label(info, "%s   ·   招募 %d 粮   ·   生命 %d" % [Catalog.Card.ROLE[item.id],d.cost,d.hp], 19, LEAF)
	_label(info, "%s %s    范围 %d    间隔 %.2f 秒" % [d.output,d.power,d.radius,d.interval_ticks/catalog.hz])
	_label(info, "基础动作 · " + str(d.base), 16)
	if catalog.is_m11:
		var live:Dictionary=catalog.live_quotes.get(item.id,{})
		if not live.is_empty():_label(paper,"本局招募 %d粮 · 当前基础生命 %d、范围 %d。上阵后的进化、地形和临时加成请右键看属性。"%[live.cost,live.hp,live.radius],15,LEAF)
	var powers := PackedStringArray()
	var radii := PackedStringArray()
	for stage in 3:
		var step := catalog.guard(item.id, rid, stage)
		powers.append(step.power)
		radii.append(str(step.radius))
	_label(paper, ("基础参照 · 普通地，无天赋或局内加成    %s %s    范围 %s" if catalog.is_m11 else "普通地 · 无局内加成    %s %s    范围 %s") % [d.output," → ".join(powers)," → ".join(radii)], 15, LEAF)
	for i in 3:
		var line := _row(paper)
		var tag := _label(line, ["选定方向", ("进化" if catalog.is_m11 else "一进"), "超级进化"][i], 16, RED if tier == i else LEAF)
		tag.size_flags_horizontal = SIZE_FILL
		tag.custom_minimum_size.x = 90
		_label(line, [path.base,path.up,path.up2][i], 17, RED if tier == i else INK)
	_note("搭档与站位", catalog.notes.pairs[rid], true)

func _enemy(e: Dictionary) -> void:
	var info := _motion(e.actor)
	_label(info, "基础生命 %d   ·   移速 %d   ·   漏防 %d" % [e.hp,e.speed,e.leak], 18, LEAF)
	_label(info, "物抗 %d%%    术抗 %d%%" % [e.physical_resist_pct,e.arcane_resist_pct])
	_label(info, "接敌 %d 伤害 / %.2f 秒" % [e.damage,e.interval_ticks/catalog.hz] if e.damage else "远程投掷 · 伤害依关卡与攻击机制结算")
	_note("沿路行进  /  危险动作", e.skill)
	_note("应对", e.tip, true)
	if catalog.is_m11:
		if catalog.campaign_index.is_empty():
			_label(paper,"本版本波表未通过核对，暂不展示出场记录。",16,RED)
			return
		if catalog.control_waves:_label(paper,"本次使用旧波表对照，以下列出旧版出场关卡。",16,LEAF)
		var gid:="" if catalog.control_waves else (catalog.level_query(finder.text) if catalog.is_m12 else finder.text.strip_edges().to_upper())
		if catalog.campaign_index.levels.has(gid):
			var seq:Array=catalog.campaign_index.levels[gid].by_actor.get(e.id,[])
			var names:=PackedStringArray()
			for n in seq:names.append(str(int(n)))
			_label(paper,"%s：%s"%( [gid,"第%s波直接出场（拆窝前）"%("、".join(names)) if not seq.is_empty() else "未直接排入"] ),17,LEAF)
	_levels(e.levels, "波表直接出场（拆窝前）" if catalog.is_m11 else "波表直接出场", "花苞史莱姆分裂产生" if e.id == "slimelet" else "当前波表无直接出场记录")

func _boss(item: Dictionary) -> void:
	if not item.has("actor"):
		_label(paper, "未通过关卡签名检查，请核对新版波表。")
		return
	var row := _row(paper)
	var image := _picture(row)
	var source := ""
	for key in BossArt.PROFILES:
		if BossArt.PROFILES[key][0] == item.actor:
			source = key
	Discovery.portrait(image, catalog.art, {"boss":true,"id":source,"actor":item.actor})
	if item.actor == "frost_ram":
		var still := image.get_child(0) as Node2D
		still.scale = Vector2.ONE * 1.2
		still.position = Vector2(89,133)
	var info := _column(row)
	_label(info, "%s   ·   配置生命 %d" % [catalog.level_caption(str(item.id)) if catalog.is_m12 else item.id,item.hp], 22, LEAF)
	_label(info, "第 %d 波   /   %d 号口    ·    第 %d 波清尾" % [item.wave,item.lane,item.end])
	_label(info, item.base)
	_note(item.warn, item.effect)
	_note("预警出现时", "优先集火首领，预警期间让它损失足够生命可以打断本关专招。留意其他入口。", true)

func _levels(ids: Array, heading: String, empty: String = "") -> void:
	if ids.is_empty():
		_label(paper, empty)
		return
	_label(paper, "%s  ·  %d 关" % [heading,ids.size()], 17, RED)
	if catalog.is_m12:
		var lines:=PackedStringArray()
		var group:=PackedStringArray()
		for gid:String in ids:
			group.append(catalog.level_caption(gid))
			if group.size()==3:
				lines.append("   ".join(group));group.clear()
		if not group.is_empty():lines.append("   ".join(group))
		_label(paper,"\n".join(lines),15).name="M12LevelIndex"
	else:_label(paper, "   ".join(PackedStringArray(ids)), 15)

# Process Escape before LineEdit can swallow it or the underlying game toggles pause.
func _input(event:InputEvent)->void:
	if catalog.is_m11 and is_visible_in_tree() and event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		close_requested.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_requested.emit()
