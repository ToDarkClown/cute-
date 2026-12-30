extends SceneTree
## Interactive project-owner gallery. These three positions are labelled in-memory
## examples, not account events. The actual formal host is used for its artwork;
## its writable account is confined to four brand-new sandbox directories.
const Book = preload("res://scripts/garden_guard/m19/collection_book.gd")
const Cards = preload("res://scripts/garden_guard/s5_card_collection.gd")
const Face = preload("res://scripts/garden_guard/m19/card_face.gd")
const Cabinet = preload("res://scripts/garden_guard/m19/honor_book.gd")
const Catalog = preload("res://scripts/garden_guard/m14/generated/core/campaign_codex/catalog.gd")
const Honors = preload("res://scripts/garden_guard/m19/honors.gd")
const Paths = preload("res://scripts/garden_guard/m14/save_path.gd")
const F = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
var host:Node
var app
var section:="collection"
var stage:="partial"
var body:VBoxContainer
var hint:Label
var base:Dictionary
var desk:ColorRect
var large:=false
var reduce:=false
var catalog
var last_book:Control
var qa_json:=""
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or not "--test-user" in args or args.size() not in [2,3] or args[0] not in ["--m19-preview=collection","--m19-preview=honors"]:
		quit(2);return
	if args.size()==3:
		if not args[2].begins_with("--m19-verify="):quit(2);return
		qa_json=args[2].trim_prefix("--m19-verify=")
		if not qa_json.is_absolute_path() or qa_json.get_file()!="preview.json":quit(2);return
	var paths:=Paths.roots(true)
	if paths.has("error") or not FileAccess.file_exists("user://audio_terms.sha256") or DirAccess.dir_exists_absolute(str(paths.get("path","")).path_join("players/slot-main")):
		quit(3);return
	section=str(args[0]).get_slice("=",1);start.call_deferred()
func start()->void:
	var path:String=ProjectSettings.get_setting("application/run/main_scene","")
	if path!="res://scenes/garden_guard/campaign.tscn":quit(4);return
	host=(load(path) as PackedScene).instantiate()
	root.add_child(host)
	var until:=Time.get_ticks_msec()+24000
	while Time.get_ticks_msec()<until:
		await process_frame
		if host.get("blocked")==true:break
		if host.get("opened")==true and host.get("loading")==false and is_instance_valid(host.get("app")):break
	app=host.get("app")
	if not is_instance_valid(app) or not app.model.has_method("m19_honor_snapshot"):
		push_error("M19 preview needs the current working player's model");quit(5);return
	base=app.model.m19_honor_snapshot()
	catalog=Catalog.new();catalog.bind_m11(app.model)
	host.process_mode=Node.PROCESS_MODE_DISABLED
	var overlay:=CanvasLayer.new();overlay.layer=240;root.add_child(overlay)
	desk=ColorRect.new();desk.color=Color("e8dbc9");desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);desk.mouse_filter=Control.MOUSE_FILTER_STOP;overlay.add_child(desk)
	desk.theme=Theme.new();desk.theme.default_font=F
	var margin:=MarginContainer.new();desk.add_child(margin);margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,12)
	var stack:=VBoxContainer.new();margin.add_child(stack)
	var tools:=HFlowContainer.new();stack.add_child(tools)
	for pair in [["卡册","collection"],["五种印面","materials"],["荣誉","honors"]]:button(tools,pair[0],set_section.bind(pair[1]))
	var states:=OptionButton.new();states.add_item("空收藏示例");states.add_item("部分收藏示例");states.add_item("完整收藏示例");states.select(1);tools.add_child(states)
	states.item_selected.connect(func(v:int):stage=["empty","partial","full"][v];refresh())
	button(tools,"切换大字",func():large=not large;refresh())
	button(tools,"切换减动",func():reduce=not reduce;refresh())
	button(tools,"退出预览",func():quit(0))
	hint=Label.new();hint.add_theme_color_override("font_color",Color("534733"));hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;stack.add_child(hint)
	var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;stack.add_child(scroll)
	body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(body)
	refresh()
	if not qa_json.is_empty():verify_preview.call_deferred()
func verify_preview()->void:
	var checks:Array=[]
	for key:String in [section,"materials","honors","collection"]:
		set_section(key)
		for i in 3:await process_frame
		var expected:=0
		if key=="materials":expected=5
		elif key=="honors":expected=1
		elif key=="collection":expected=1
		var actual:=body.get_child_count()
		if key=="materials" and actual==1:actual=body.get_child(0).get_child_count()
		checks.append({"source":key,"expected":expected,"actual":actual,"ok":expected==actual})
	var ok:=checks.all(func(r):return r.ok)
	var f:=FileAccess.open(qa_json,FileAccess.WRITE)
	if not f:quit(2);return
	f.store_string(JSON.stringify({"ok":ok,"checks":checks,"scope":"same manual preview and stand, no account mutation from fixtures"}));f.close();quit(0 if ok else 1)
func button(n:Control,caption:String,f:Callable)->void:
	var b:=Button.new();b.text=caption;b.custom_minimum_size=Vector2(88,36);b.pressed.connect(f);n.add_child(b)
func set_section(value:String)->void:section=value;refresh()
func fake_profile()->Dictionary:
	var p:Dictionary=app.model.state.profile.duplicate(true)
	p.card_dex={};p.card_dex_new=[];p.card_dex_completed_seen=[]
	var ids:Array=Cards.catalog()
	for i in ids.size():
		var ent:Dictionary=ids[i];var stars:Array=[]
		for s in range(1,6):
			if stage=="full" or (stage=="partial" and ((i+s)%3!=0 or (i<3 and s==5))):stars.append(s)
		if not stars.is_empty():
			p.card_dex[ent.id]={"count":stars.size(),"best_star":stars.max(),"stars":stars}
			if i<2:p.card_dex_new.append(ent.id)
	if stage=="full":p.card_dex_completed_seen=range(Cards.dex_pages().size())
	return p
func refresh()->void:
	for c in body.get_children():body.remove_child(c);c.queue_free()
	last_book=null
	hint.text="隔离预览 · 示例进度只用于看效果，不会存为玩家收藏，也不发金币。"
	if section=="honors":
		var fixture=load("res://tests/m19_honor_view_fixture.gd")
		if fixture==null:hint.text="尚未安装荣誉预览数据";return
		var chart:Dictionary=fixture.decorate(base,stage)
		var h=Cabinet.new();h.configure(chart,catalog,large,reduce);body.add_child(h)
		h.close_requested.connect(func():quit(0));h.album_requested.connect(set_section.bind("collection"))
		h.codex_requested.connect(func(_tab:int,_id:String):hint.text="正式版会返回旧图鉴对应条目。当前是独立展示预览。")
		h.level_requested.connect(func(id:String):hint.text="正式版会转到 %s。这里不会跳关或写入进度。"%id)
		return
	if section=="materials":
		var pieces:=HFlowContainer.new();pieces.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_child(pieces)
		var cat:Array=Cards.catalog();var ent:Dictionary=cat[0]
		for s in range(1,6):
			var leaf:=Face.new();leaf.custom_minimum_size=Vector2(177,246)
			leaf.setup(Cards.make_card_with_portrait(ent,s,app.art.card_portrait(ent.actor)),true,(s-1)*cat.size()+1,false,reduce);pieces.add_child(leaf)
			if s>=4:leaf.set_admiration(true)
		return
	var b:=Book.new();b.profile=fake_profile();b.portrait=app.art.card_portrait;b.art_ref=app.art;b.large_text=large;b.reduced_motion=reduce;b.spread=4
	if stage!="empty":b.recent_cells=[{"id":"bigmouth","star":5}]
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_child(b);last_book=b
	# Deliberately leave completed_pages_viewed unconnected: preview never settles.
