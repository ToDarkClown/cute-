extends VBoxContainer
## Garden Field Notes. The ten authoritative reward pages remain 9+6 per tier.
## A folio shows three full-sized plates (two in compact mode); viewing durable state never grants currency here.
signal cells_viewed(cells:Array)
signal spread_changed(index:int)
signal completed_pages_viewed(indices:Array[int])
const Collection = preload("res://scripts/garden_guard/s5_card_collection.gd")
const Face = preload("res://scripts/garden_guard/m19/card_face.gd")
const FontUI = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const INK := Color("4a3d31")
const MOSS := Color("325e51")
const PAPER := Color("fff4d9")
const TAB_COLORS := [Color("816145"),Color("54724c"),Color("477783"),Color("78536d"),Color("88632e")]
const NOTES := ["原木抽屉里的田间手记","夹在布页间的花与叶","露水映亮了温室玻璃","玫瑰幕布下的小小舞台","把庭院的晨光藏进金箔"]
const NUMERALS := ["一","二","三","四","五"]
var profile:Dictionary = {}
var portrait:Callable
var art_ref:RefCounted
var guardian_order:Array=[]
var navigation:HBoxContainer
var reduced_motion:=false
var large_text:=false
var inspection_enabled:=true
var skin:="main"
var spread:=0
var recent_ids:Array=[]
var recent_cells:Array=[]
var _filter:=0 # 0 all, 1 owned, 2 missing, 3 newly acquired / recently met.
var _folio:=0
var _pages:Array=[]
var _serials:Dictionary={}
var _card_cache:Dictionary={}
var _recent:Dictionary={}
var _reported_cells:Dictionary={}
var _groups:Array=[]
var _page_note:Label
var _title:Label
var _count:Label
var _star_tabs:BoxContainer
var _slot_row:HBoxContainer
var _paper:PanelContainer
var _tabs:Array[Button]=[]
var _prev:Button
var _next:Button
var _sort:OptionButton
var _counter:Label
var _stamp:Label
var _empty:Label
var _body:VBoxContainer
var _inspect:CanvasLayer
var _inspected:Dictionary={}
var _inspect_root:ColorRect
var _inspect_face:Face
var _inspect_caption:Label
var _inspect_previous:Button
var _inspect_next:Button
var _owned_cells:Array=[]
var _shown_indices:Dictionary={}
var _revision:=0
var _inspection_revision:=0
var _compact:=false
var _seen_here:Dictionary={}
const BOUND_PAPER=preload("res://assets/garden_guard/m19r_album/open_album.webp")
const BOOK_SEAL=preload("res://assets/garden_guard/m19r_album/botanical_seal.webp")
const Craft=preload("res://scripts/garden_guard/m19/folio_craft.gd")
var _spread_row:HBoxContainer
var _paper_margin:MarginContainer
var _head:HBoxContainer
var _progress_guard:Control
var _stamp_guard:Control
var _wordmark:Label
var _imprint_note:Label
var _gauge:Craft
var _page_fold:Craft
var _tab_threads:Array[Craft]=[]
var _empty_mount:VBoxContainer
var _book_tween:Tween
var _last_cut_frame:=-3

func _ready()->void:
	name="CardDexBook"
	tooltip_text=""
	_pages=Collection.dex_pages()
	var catalog:=Collection.catalog()
	for i in catalog.size(): _serials[str(catalog[i].id)]=i+1
	for item in recent_cells:
		if item is Dictionary and Collection.has_cell(profile.get("card_dex",{}),str(item.get("id","")),int(item.get("star",0))):
			_recent[_key(str(item.id),int(item.star))]=true
	var pending:Dictionary=profile.get("card_pack_pending",{})
	for item in pending.get("cards",[]):
		if item is Dictionary and item.get("first_copy",false):
			_recent[_key(str(item.id),int(item.star))]=true
	recent_ids=recent_ids.duplicate()
	if recent_ids.is_empty(): recent_ids=profile.get("card_dex_new",[]).duplicate()
	for id in recent_ids:
		var stars:Array=profile.get("card_dex",{}).get(id,{}).get("stars",[])
		if stars.size()==1: _recent[_key(str(id),int(stars[0]))]=true
	spread=clampi(spread,0,4)
	_compact=skin=="companion" or (size.x>0 and size.x<700)
	size_flags_horizontal=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",5)
	_build()
	resized.connect(_responsive)
	visibility_changed.connect(_visibility_changed)
	_render()
	_responsive.call_deferred()
	_bind_scroll.call_deferred()

func _bind_scroll()->void:
	var node:Node=get_parent()
	while node!=null:
		if node is ScrollContainer:
			var on_scroll:=func(_v:float)->void: _update_check()
			node.get_v_scroll_bar().value_changed.connect(on_scroll)
			node.get_h_scroll_bar().value_changed.connect(on_scroll)
		node=node.get_parent()
	_slot_row.resized.connect(_update_check)

func _key(id:String,star:int)->String:
	return id+":"+str(star)

func _style(fill:Color,edge:Color,radius:int=6,border:int=1)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.content_margin_left=7
	s.content_margin_right=7
	s.content_margin_top=3
	s.content_margin_bottom=3
	return s

func _button_font(b:BaseButton,px:int=16)->void:
	b.add_theme_font_override("font",FontUI)
	b.add_theme_font_size_override("font_size",px+(2 if large_text else 0))
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color",INK)
	b.add_theme_color_override("font_hover_color",MOSS)
	b.add_theme_color_override("font_pressed_color",MOSS)
	b.add_theme_color_override("font_focus_color",MOSS)
	b.add_theme_color_override("font_disabled_color",Color("958575"))
	b.add_theme_stylebox_override("normal",_style(Color("fff4d8"),Color("c2ab83"),6))
	b.add_theme_stylebox_override("hover",_style(Color("fff9e8"),Color("9f8865"),6,2))
	b.add_theme_stylebox_override("pressed",_style(Color("e8dcc0"),Color("987e5a"),6))
	b.add_theme_stylebox_override("disabled",_style(Color("e8decc"),Color("cabda9"),6))
	var focus:=_style(Color.TRANSPARENT,Color("5b7958"),6,2)
	b.add_theme_stylebox_override("focus",focus)

func _button(title_text:String,callback:Callable,id:String,px:int=16)->Button:
	var b:=Button.new()
	b.name=id
	b.text=title_text
	b.custom_minimum_size.y=31
	_button_font(b,px)
	b.pressed.connect(callback)
	return b

func _label(value:String,px:int,color:Color,center:=false)->Label:
	var l:=Label.new()
	l.text=value
	l.add_theme_font_override("font",FontUI)
	l.add_theme_font_size_override("font_size",px+(2 if large_text else 0))
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter=MOUSE_FILTER_IGNORE
	return l

func _full(control:Control,inset:=0.0)->void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.offset_left=inset
	control.offset_top=inset
	control.offset_right=-inset
	control.offset_bottom=-inset

func _grouprow(parent:Control,sep:int)->HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",sep)
	parent.add_child(row)
	return row

func _ink(kind:int,color:=MOSS)->Craft:
	var node:=Craft.new()
	node.kind=kind
	node.tint=color
	node.mouse_filter=MOUSE_FILTER_IGNORE
	return node

func _image(texture:Texture2D)->TextureRect:
	var visual:=TextureRect.new()
	visual.texture=texture
	visual.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	visual.mouse_filter=MOUSE_FILTER_IGNORE
	visual.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	return visual

func _folio_ribbon(fill:Color,edge:Color,active:bool,rail:bool)->StyleBoxFlat:
	var box:=_style(fill,edge,3,1)
	box.corner_radius_top_left=1 if rail else 5
	box.corner_radius_top_right=10 if rail else 5
	box.corner_radius_bottom_right=8 if rail else 1
	box.corner_radius_bottom_left=1
	box.border_width_left=3 if rail else 1
	box.border_width_top=3 if not rail and active else 1
	box.border_width_bottom=2
	box.shadow_size=2 if active else 1
	box.shadow_color=Color("3e30254a")
	box.shadow_offset=Vector2(0,1)
	box.content_margin_left=5
	box.content_margin_right=15 if rail else 5
	box.content_margin_top=2
	box.content_margin_bottom=4
	return box

func _leaf_arrow(back:bool)->Button:
	var b:=_button("‹" if back else "›",turn.bind(-1 if back else 1),"CardDexPrevious" if back else "CardDexNext",23)
	b.custom_minimum_size=Vector2(40,31)
	b.tooltip_text="上一张图版" if back else "下一张图版"
	for state in ["normal","hover","pressed","disabled"]:
		var fill:Color={"normal":Color("e7dac0"),"hover":Color("fff5db"),"pressed":Color("c5b396"),"disabled":Color("d7c9ad")}[state]
		var st:=_folio_ribbon(fill,Color("aa9470"),false,false)
		st.corner_radius_top_left=16 if back else 3
		st.corner_radius_bottom_left=16 if back else 3
		st.corner_radius_top_right=3 if back else 16
		st.corner_radius_bottom_right=3 if back else 16
		st.content_margin_bottom=0
		st.content_margin_top=0
		b.add_theme_stylebox_override(state,st)
	return b

func _build()->void:
	var binding:=PanelContainer.new()
	binding.name="M19BoundPages"
	binding.size_flags_vertical=SIZE_EXPAND_FILL
	binding.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	add_child(binding)
	var surface:=_ink(Craft.Surface.DESK)
	surface.name="M19DeskSurface"
	binding.add_child(surface)
	var case_margin:=MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		case_margin.add_theme_constant_override("margin_"+side,4)
	binding.add_child(case_margin)
	_spread_row=_grouprow(case_margin,0)
	_paper=PanelContainer.new()
	_paper.name="M19BoundVolume"
	_paper.size_flags_horizontal=SIZE_EXPAND_FILL
	_paper.size_flags_vertical=SIZE_EXPAND_FILL
	_paper.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_spread_row.add_child(_paper)
	var painted:=_image(BOUND_PAPER)
	painted.name="M19PaintedBinding"
	painted.stretch_mode=TextureRect.STRETCH_SCALE
	_paper.add_child(painted)
	_page_fold=_ink(Craft.Surface.TURN)
	_page_fold.z_index=1
	_paper.add_child(_page_fold)
	_paper_margin=MarginContainer.new()
	_paper_margin.name="M19PaperMargin"
	_paper_margin.mouse_filter=MOUSE_FILTER_PASS
	_paper.add_child(_paper_margin)
	_body=VBoxContainer.new()
	_body.add_theme_constant_override("separation",3)
	_paper_margin.add_child(_body)

	_head=_grouprow(_body,7)
	var emblem:=_image(BOOK_SEAL)
	emblem.name="CollectionImprint"
	emblem.custom_minimum_size=Vector2(42,42)
	emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_head.add_child(emblem)
	var imprint:=VBoxContainer.new()
	imprint.add_theme_constant_override("separation",0)
	imprint.size_flags_horizontal=SIZE_EXPAND_FILL
	_head.add_child(imprint)
	_wordmark=_label("花园藏札",25,Color("344e43"))
	_wordmark.name="M19BookTitle"
	imprint.add_child(_wordmark)
	_imprint_note=_label("花园博物志   /   私人珍藏册",11,Color("79634b"))
	imprint.add_child(_imprint_note)
	var progress:=VBoxContainer.new()
	progress.alignment=BoxContainer.ALIGNMENT_CENTER
	progress.add_theme_constant_override("separation",2)
	_head.add_child(progress)
	_count=_label("",16,MOSS,true)
	_count.name="CardDexInfo"
	_count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_count.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	_count.custom_minimum_size.x=104
	progress.add_child(_count)
	_gauge=_ink(Craft.Surface.GAUGE,Color("718365"))
	_gauge.custom_minimum_size.y=4
	progress.add_child(_gauge)
	_progress_guard=Control.new()
	_progress_guard.name="M19SealClearance"
	_progress_guard.mouse_filter=MOUSE_FILTER_IGNORE
	_head.add_child(_progress_guard)

	_star_tabs=BoxContainer.new()
	_star_tabs.name="M19EditionIndex"
	_star_tabs.add_theme_constant_override("separation",4)
	_star_tabs.alignment=BoxContainer.ALIGNMENT_CENTER
	_spread_row.add_child(_star_tabs)
	for i in 5:
		var b:=_button("",_select_star.bind(i),"M19Star%d"%(i+1),15)
		_star_tabs.add_child(b)
		_tabs.append(b)
		var thread:=_ink(Craft.Surface.TAB)
		b.add_child(thread)
		_full(thread)
		_tab_threads.append(thread)
	var ruled:=_ink(Craft.Surface.RULE,Color("a99370"))
	ruled.custom_minimum_size.y=4
	_body.add_child(ruled)
	var heading:=_grouprow(_body,6)
	_title=_label("",18,INK)
	_title.name="M19SectionHeading"
	_title.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_child(_title)
	_stamp=_label("",13,Color("835138"),true)
	_stamp.name="M19PageStamp"
	_stamp.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	_stamp.size_flags_horizontal=SIZE_SHRINK_END
	heading.add_child(_stamp)
	_stamp_guard=Control.new()
	_stamp_guard.name="M19HerbClearance"
	_stamp_guard.mouse_filter=MOUSE_FILTER_IGNORE
	heading.add_child(_stamp_guard)
	_slot_row=_grouprow(_body,6)
	_slot_row.size_flags_vertical=SIZE_EXPAND_FILL
	_slot_row.alignment=BoxContainer.ALIGNMENT_CENTER
	_slot_row.name="M19PlateRow"
	_slot_row.resized.connect(_resize_plates)
	_empty_mount=VBoxContainer.new()
	_empty_mount.name="M19EmptyLeaf"
	_empty_mount.alignment=BoxContainer.ALIGNMENT_CENTER
	_empty_mount.size_flags_vertical=SIZE_EXPAND_FILL
	_body.add_child(_empty_mount)
	var empty_seal:=_image(BOOK_SEAL)
	empty_seal.custom_minimum_size=Vector2(64,62)
	empty_seal.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	empty_seal.modulate=Color(1,1,1,.78)
	_empty_mount.add_child(empty_seal)
	_empty=_label("",18,Color("645d4d"),true)
	_empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_empty_mount.add_child(_empty)
	_page_note=_label("",13,Color("665b48"),true)
	_page_note.name="M19PageNote"
	_body.add_child(_page_note)
	var rule:=_ink(Craft.Surface.RULE,Color("967c55"))
	rule.custom_minimum_size.y=3
	_body.add_child(rule)
	var controls:=_grouprow(_body,5)
	controls.name="M19FolioColophon"
	_prev=_leaf_arrow(true)
	controls.add_child(_prev)
	_counter=_label("",14,INK,true)
	_counter.size_flags_horizontal=SIZE_EXPAND_FILL
	controls.add_child(_counter)
	_next=_leaf_arrow(false)
	controls.add_child(_next)
	_sort=OptionButton.new()
	_sort.name="M19CollectionFilter"
	_button_font(_sort,14)
	_sort.tooltip_text="按收藏状态筛选"
	for option in ["全部卡片","已收藏","未收藏","新入册"]: _sort.add_item(option)
	_sort.item_selected.connect(_set_filter)
	controls.add_child(_sort)
	if navigation!=null and skin=="companion":
		# A short device may scroll the binding. Keep the two real turn controls in its pinned footer.
		_prev.reparent(navigation)
		_next.reparent(navigation)
		navigation.move_child(_prev,0)
		navigation.move_child(_next,1)
	_layout_binding()

func _layout_binding()->void:
	var narrow:=_compact
	var desired:Control=_body if narrow else _spread_row
	if _star_tabs.get_parent()!=desired:
		_star_tabs.reparent(desired,false)
	if narrow:_body.move_child(_star_tabs,1)
	_star_tabs.vertical=not narrow
	_star_tabs.size_flags_horizontal=SIZE_EXPAND_FILL if narrow else SIZE_SHRINK_BEGIN
	_star_tabs.add_theme_constant_override("separation",3 if narrow else 5)
	for b in _tabs:
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.custom_minimum_size=Vector2(0 if narrow else (94 if large_text else 86),28 if narrow else 47)
		b.add_theme_font_size_override("font_size",(13 if narrow else 15)+(2 if large_text else 0))
	_imprint_note.visible=not narrow
	_wordmark.add_theme_font_size_override("font_size",(20 if narrow else 25)+(2 if large_text else 0))
	var estimated_width:=maxf(220,size.x-(0 if narrow else 94))
	var xpad:=clampi(roundi(estimated_width*.048),12,50)
	var vpad:=clampi(roundi(maxf(size.y,300)*.052),9,28)
	_paper_margin.add_theme_constant_override("margin_left",xpad)
	_paper_margin.add_theme_constant_override("margin_right",xpad)
	_paper_margin.add_theme_constant_override("margin_top",vpad)
	_paper_margin.add_theme_constant_override("margin_bottom",vpad)
	# The painted herb on the upper right occupies the edge of the leaf. Reserve its
	# space only for the two heading groups, keeping the card slots at the same width.
	var herb_clearance:=clampi(roundi(estimated_width*.036),24,38)
	_progress_guard.custom_minimum_size.x=herb_clearance-7
	_stamp_guard.custom_minimum_size.x=herb_clearance-6
	_body.add_theme_constant_override("separation",2 if narrow else 3)

func _responsive()->void:
	if _paper==null: return
	_cancel_leaf()
	var small:=skin=="companion" or (size.x>0 and size.x<700)
	if small!=_compact:
		_compact=small
		_folio=0
		_layout_binding()
		_render()
	else:
		_layout_binding()
	custom_minimum_size.y=316 if _compact else (435 if large_text else 415)
	_slot_row.custom_minimum_size.y=112 if _compact else 176
	_update_check()

func _visibility_changed()->void:
	if not is_visible_in_tree():
		_cancel_leaf()
		dismiss_inspection()
	else: _update_check()

func _card(cell:Dictionary)->Resource:
	var key:=_key(str(cell.id),int(cell.star))
	if _card_cache.has(key): return _card_cache[key]
	var source:Texture2D
	if portrait.is_valid(): source=portrait.call(str(cell.entry.actor)) as Texture2D
	elif art_ref!=null and art_ref.has_method("card_portrait"): source=art_ref.call("card_portrait",str(cell.entry.actor)) as Texture2D
	var data:=Collection.make_card_with_portrait(cell.entry,int(cell.star),source)
	var provider:Object=art_ref
	if provider==null and portrait.is_valid(): provider=portrait.get_object()
	data.display_name=Collection.shown_name(cell.entry,provider)
	_card_cache[key]=data
	return data

func _owned(cell:Dictionary)->bool:
	return Collection.has_cell(profile.get("card_dex",{}),str(cell.id),int(cell.star))

func _get_serial(cell:Dictionary)->int:
	return (int(cell.star)-1)*_serials.size()+int(_serials.get(str(cell.id),0))

func _fresh(cell:Dictionary)->bool:
	return _recent.has(_key(str(cell.id),int(cell.star))) and not _seen_here.has(_key(str(cell.id),int(cell.star)))

func _matches(cell:Dictionary)->bool:
	if _filter==1: return _owned(cell)
	if _filter==2: return not _owned(cell)
	if _filter==3: return _fresh(cell) and _owned(cell)
	return true

func _make_groups()->void:
	_groups.clear()
	var per:=2 if _compact else 3
	for side in 2:
		var page_index:=spread*2+side
		var shown:Array=[]
		for c in Collection.sort_page(_pages[page_index],profile.get("card_dex",{}),guardian_order):
			if _matches(c): shown.append(c)
		for offset in range(0,shown.size(),per):
			_groups.append({"page":page_index,"cells":shown.slice(offset,offset+per)})
	_folio=clampi(_folio,0,maxi(_groups.size()-1,0))

func _select_star(value:int)->void:
	if value==spread and _folio==0: return
	var changed:=value!=spread
	_begin_leaf(1 if value>spread else -1)
	spread=value
	_folio=0
	_render()
	if changed: spread_changed.emit(spread)

func _set_filter(id:int)->void:
	_cancel_leaf()
	_filter=id
	_folio=0
	if _filter==3:
		# Find actual fresh ID+star; never mark an older star of an already-owned actor as new.
		for pg in _pages:
			var found:=false
			for cell in pg:
				if _fresh(cell) and _owned(cell):
					var target:=int(cell.star)-1
					if target!=spread: spread_changed.emit(target)
					spread=target
					found=true
					break
			if found: break
	_render()

func focus_recent_cell(id:String,star:int)->bool:
	if not is_node_ready() or star<1 or star>5 or not Collection.has_cell(profile.get("card_dex",{}),id,star): return false
	_cancel_leaf()
	var old:=spread
	spread=star-1
	_filter=0
	_folio=0
	_make_groups()
	for i in _groups.size():
		for cell in _groups[i].cells:
			if str(cell.id)==id and int(cell.star)==star:
				_folio=i
				_render()
				if old!=spread: spread_changed.emit(spread)
				return true
	return false

func get_bookmark()->Dictionary:
	return {"spread":spread,"folio":_folio,"filter":_filter}

func restore_bookmark(mark:Dictionary)->void:
	if not is_node_ready() or mark.is_empty(): return
	_cancel_leaf()
	spread=clampi(int(mark.get("spread",0)),0,4)
	_filter=clampi(int(mark.get("filter",0)),0,3)
	_folio=maxi(int(mark.get("folio",0)),0)
	_render()
	spread_changed.emit(spread)

func turn(direction:int)->void:
	if direction==0: return
	direction=signi(direction)
	if _folio+direction>=0 and _folio+direction<_groups.size():
		_begin_leaf(direction)
		_folio+=direction
		_render()
	elif spread+direction>=0 and spread+direction<5:
		_begin_leaf(direction)
		spread+=direction
		_folio=0
		_make_groups()
		if direction<0: _folio=maxi(_groups.size()-1,0)
		_render()
		spread_changed.emit(spread)
	else: return

func _cancel_leaf()->void:
	if _book_tween!=null:
		_book_tween.kill()
		_book_tween=null
	if is_instance_valid(_page_fold) and _page_fold.turn_amount>0.0:
		_last_cut_frame=Engine.get_frames_drawn()
		_page_fold.clear_leaf()

func _begin_leaf(direction:int)->void:
	# Navigation itself remains synchronous. A second tap cuts to its actual
	# destination instead of queuing animations or capturing a half-turned sheet.
	_cancel_leaf()
	if reduced_motion or not is_visible_in_tree() or DisplayServer.get_name()=="headless":return
	if Engine.get_frames_drawn()<=_last_cut_frame+1:return
	if not _page_fold.capture_leaf(_paper,direction):return
	_book_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_book_tween.tween_property(_page_fold,"turn_amount",0.0,.42)
	_book_tween.tween_callback(_finish_leaf)

func _finish_leaf()->void:
	_page_fold.clear_leaf()
	_book_tween=null
	_update_check()

func _render()->void:
	if _slot_row==null: return
	_revision+=1
	var total:=0
	_owned_cells.clear()
	for pg in _pages:
		for cell in pg:
			if _owned(cell):
				total+=1
				_owned_cells.append(cell)
	_gauge.ratio=float(total)/75.0
	_gauge.queue_redraw()
	_count.text="藏品  %d / 75"%total if total<75 else "全册典藏  75 / 75"
	for i in 5:
		var n:=0
		for page_index in [i*2,i*2+1]:
			for c in _pages[page_index]:
				if _owned(c): n+=1
		var b:=_tabs[i]
		b.text=("%s星"%NUMERALS[i]) if _compact else Face.EDITIONS[i]
		b.tooltip_text="%s • %d/15"%[Face.EDITIONS[i],n]
		var active:=i==spread
		var base:Color=TAB_COLORS[i]
		for state in ["normal","hover","pressed"]:
			var fill:=base if active else Color("eddfbd").lerp(base,.17)
			if state=="hover":fill=fill.lightened(.10)
			if state=="pressed":fill=fill.darkened(.08)
			b.add_theme_stylebox_override(state,_folio_ribbon(fill,base.darkened(.19),active,not _compact))
		for font_state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
			b.add_theme_color_override(font_state,Color("fff7dc") if active else Color("413b31"))
		_tab_threads[i].selected=active
		_tab_threads[i].tab_rail=not _compact
		_tab_threads[i].queue_redraw()
		var accessible_state:="已集齐" if n==15 else "未集齐"
		b.tooltip_text+=" • "+accessible_state
	_make_groups()
	_prev.disabled=_folio<=0 and spread==0
	_next.disabled=_folio>=_groups.size()-1 and spread==4
	_sort.select(_filter)
	for item in _slot_row.get_children():
		_slot_row.remove_child(item)
		item.queue_free()
	_empty_mount.visible=_groups.is_empty()
	_empty.visible=_groups.is_empty()
	_slot_row.visible=not _groups.is_empty()
	if _groups.is_empty():
		_title.text="%s · %s星分册"%[Face.EDITIONS[spread],NUMERALS[spread]]
		_stamp.text=""
		_counter.text="此筛选下无卡"
		_empty.text=["本册暂为空","还没有收集到这一星级","这一星级已经收齐","这一星级没有待翻阅的新卡"][_filter]
		_page_note.text="切换星级或选择「全部卡片」"
		return
	var group:Dictionary=_groups[_folio]
	var page_index:=int(group.page)
	var pg:Array=_pages[page_index]
	var n_owned:=0
	var n_tier:=0
	for c in pg:
		if _owned(c): n_owned+=1
	for other in [_pages[spread*2],_pages[spread*2+1]]:
		for c in other:
			if _owned(c): n_tier+=1
	_title.text="%s  /  %s卷"%[Face.EDITIONS[spread],"上" if page_index%2==0 else "下"]
	_stamp.text="✿ 已集齐" if n_owned==pg.size() else ("本页 %d/%d"%[n_owned,pg.size()])
	if n_tier==15: _stamp.text+=" · 星册全藏"
	_stamp.add_theme_color_override("font_color",Color("904e39") if n_owned==pg.size() else MOSS)
	_stamp.add_theme_stylebox_override("normal",_style(Color("efe4c7a6"),Color("ae7962") if n_owned==pg.size() else Color("9fa183"),2))
	_counter.text=("%02d  /  %02d"%[_folio+1,_groups.size()]) if _compact else ("图版  %02d / %02d   ·   %s星已藏 %d/15"%[_folio+1,_groups.size(),NUMERALS[spread],n_tier])
	_counter.tooltip_text="本分册合计 %d/15 张"%n_tier
	_page_note.text=NOTES[spread] if n_owned!=pg.size()-1 else "只差一张，就能集齐这一页"
	if n_owned==pg.size(): _page_note.text="本页集齐   ·   首次翻阅页奖 %d 金币"%(Collection.page_reward()*(spread+1))
	if page_index in profile.get("card_dex_completed_seen",[]) and n_owned==pg.size():
		_page_note.text="这页已盖章  ·  %d 件藏品均已入册"%n_owned
	if total==75: _page_note.text="花园全藏  ·  七十五件藏品，都有了自己的位置"
	for c in group.cells:_add_plate(c)
	_resize_plates()
	_update_check()

func _resize_plates()->void:
	# The gutter is a real visual boundary: one feature print on the left leaf and two on the right.
	# On two-card leaves there is one on each side. One remaining card stays on the left, not across the fold.
	var count:=_slot_row.get_child_count()
	_slot_row.alignment=BoxContainer.ALIGNMENT_BEGIN if count==1 else BoxContainer.ALIGNMENT_CENTER
	for i in count:
		var tile:=_slot_row.get_child(i) as Button
		if tile==null: continue
		tile.size_flags_stretch_ratio=2.0 if count==3 and i==0 else 1.0
		tile.size_flags_horizontal=SIZE_SHRINK_BEGIN if count==1 else SIZE_EXPAND_FILL
		tile.custom_minimum_size.x=maxf(1,(_slot_row.size.x-6)*.5) if count==1 else 0.0

func _add_plate(cell:Dictionary)->void:
	var is_owned:=_owned(cell)
	var tile:=Button.new()
	tile.name="M19Plate_%03d"%_get_serial(cell)
	tile.flat=true
	tile.clip_contents=true
	tile.size_flags_vertical=SIZE_EXPAND_FILL
	tile.size_flags_horizontal=SIZE_EXPAND_FILL
	tile.mouse_default_cursor_shape=CURSOR_POINTING_HAND if is_owned else CURSOR_ARROW
	tile.mouse_filter=MOUSE_FILTER_STOP
	tile.focus_mode=FOCUS_ALL if is_owned else FOCUS_NONE
	var empty:=StyleBoxEmpty.new()
	for state_name in ["normal","pressed","hover","disabled"]: tile.add_theme_stylebox_override(state_name,empty)
	tile.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,MOSS,9,2))
	_slot_row.add_child(tile)
	var pocket:=_ink(Craft.Surface.POCKET)
	tile.add_child(pocket)
	_full(pocket)
	var face:=Face.new()
	# Do not load or expose actor art for an unowned slot.
	face.setup(_card(cell) if is_owned else null,is_owned,_get_serial(cell),_fresh(cell),reduced_motion)
	tile.add_child(face)
	_full(face,8)
	var corners:=_ink(Craft.Surface.CREASE)
	tile.add_child(corners)
	_full(corners)
	tile.tooltip_text=("%s · 点击欣赏"%str(_card(cell).display_name)) if is_owned else "还未遇见这张藏品"
	if is_owned:
		tile.pressed.connect(_inspect_card.bind(cell))
		tile.mouse_entered.connect(func()->void: face.self_modulate=Color(1.04,1.03,1.0))
		tile.mouse_exited.connect(func()->void: face.self_modulate=Color.WHITE)

func _update_check()->void:
	if is_inside_tree() and not _groups.is_empty() and _slot_row!=null:
		_check_viewed.call_deferred(_revision)

func _check_viewed(revision:int)->void:
	if _page_fold.turn_amount>0.0: return # A covered leaf is not a read or reward event.
	if revision!=_revision or not is_inside_tree() or not is_visible_in_tree() or not get_window().visible: return
	if _groups.is_empty() or _slot_row.get_child_count()==0 or _slot_row.size.y<30: return
	var visible_bounds:=_slot_row.get_global_rect()
	var ancestor:Node=_slot_row.get_parent()
	while ancestor!=null:
		if ancestor is Control and ancestor.clip_contents:
			visible_bounds=visible_bounds.intersection(ancestor.get_global_rect())
		ancestor=ancestor.get_parent()
	if visible_bounds.size.x<32 or visible_bounds.size.y<32: return
	var viewed:Array=[]
	var cells:Array=_groups[_folio].cells
	for j in mini(cells.size(),_slot_row.get_child_count()):
		var c:Dictionary=cells[j]
		var k:=_key(str(c.id),int(c.star))
		var rect:=(_slot_row.get_child(j) as Control).get_global_rect().intersection(visible_bounds)
		if rect.size.x>=32 and rect.size.y>=32 and _owned(c) and (_recent.has(k) or str(c.id) in recent_ids) and not _reported_cells.has(k):
			_reported_cells[k]=true
			viewed.append({"id":str(c.id),"star":int(c.star)})
	if not viewed.is_empty(): cells_viewed.emit(viewed)
	if _filter!=0: return
	var i:=int(_groups[_folio].page)
	if _shown_indices.has(i) or i in profile.get("card_dex_completed_seen",[]): return
	if not Collection.page_complete(_pages[i],profile.get("card_dex",{})): return
	_shown_indices[i]=true
	var indices:Array[int]=[i]
	completed_pages_viewed.emit(indices)
	# Callback owns the save transaction. Never flash a paid-reward success on failed storage.
	if i in profile.get("card_dex_completed_seen",[]):
		_stamp.text="✿ 完成印记"
		if not reduced_motion:
			_stamp.modulate=Color("d5a949")
			var tw:=create_tween()
			tw.tween_property(_stamp,"modulate",Color.WHITE,.60)

func _inspect_card(cell:Dictionary)->void:
	if not _owned(cell) or is_instance_valid(_inspect) or _page_fold.turn_amount>0: return
	_inspect=CanvasLayer.new()
	_inspect.name="DexInspection"
	var overlay_layer:=55
	var parent_layer:Node=self
	while parent_layer!=null:
		if parent_layer is CanvasLayer: overlay_layer=maxi(overlay_layer,parent_layer.layer+1)
		parent_layer=parent_layer.get_parent()
	_inspect.layer=overlay_layer
	add_child(_inspect)
	_inspect_root=ColorRect.new()
	_inspect_root.color=Color(.08,.115,.095,.92)
	_inspect_root.mouse_filter=MOUSE_FILTER_STOP
	_inspect.add_child(_inspect_root)
	_full(_inspect_root)
	_inspect_root.gui_input.connect(func(e:InputEvent)->void:
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			_inspect_root.accept_event()
			dismiss_inspection())
	var panel:=PanelContainer.new()
	panel.name="AppraisalPanel"
	panel.mouse_filter=MOUSE_FILTER_STOP
	var mat:=_style(Color("294237"),Color("a48b63"),9,2)
	mat.shadow_size=12
	mat.shadow_color=Color("131e1cd9")
	mat.content_margin_left=10
	mat.content_margin_right=10
	mat.content_margin_top=8
	mat.content_margin_bottom=8
	panel.add_theme_stylebox_override("panel",mat)
	_inspect_root.add_child(panel)
	var velvet:=_ink(Craft.Surface.MAT,Color("d5bf8b"))
	panel.add_child(velvet)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	panel.add_child(stack)
	_inspect_caption=_label("",17,Color("f5e8c5"),true)
	stack.add_child(_inspect_caption)
	_inspect_face=Face.new()
	_inspect_face.name="M19AdmirationFace"
	_inspect_face.size_flags_vertical=SIZE_EXPAND_FILL
	stack.add_child(_inspect_face)
	_inspect_face.set_admiration(true)
	var tray:=_grouprow(stack,5)
	tray.alignment=BoxContainer.ALIGNMENT_CENTER
	_inspect_previous=_button("‹",_inspect_step.bind(-1),"M19InspectPrevious",21)
	tray.add_child(_inspect_previous)
	var close:=_button("放回册中",dismiss_inspection,"M19InspectClose")
	tray.add_child(close)
	_inspect_next=_button("›",_inspect_step.bind(1),"M19InspectNext",21)
	tray.add_child(_inspect_next)
	_inspect_root.resized.connect(_place_inspection.bind(panel))
	_place_inspection(panel)
	_show_inspected(cell)
	close.grab_focus()
	if not reduced_motion:
		panel.modulate=Color(1,1,1,.48)
		panel.pivot_offset=panel.size*.5
		panel.scale=Vector2(.92,.92)
		var tw:=create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel,"scale",Vector2.ONE,.18)
		tw.tween_property(panel,"modulate",Color.WHITE,.18)

func _place_inspection(panel:Control)->void:
	if not is_instance_valid(_inspect_root) or not is_instance_valid(panel): return
	var extent:=_inspect_root.size
	var h:=minf(590.0,maxf(100.0,extent.y-20))
	var w:=minf(maxf(160.0,extent.x-18),maxf(190.0,(h-80)*.72+24))
	panel.position=(extent-Vector2(w,h))*.5
	panel.size=Vector2(w,h)

func _show_inspected(cell:Dictionary)->void:
	_inspected=cell
	var k:=_key(str(cell.id),int(cell.star))
	var was_new:=_fresh(cell)
	_inspection_revision+=1
	_record_inspection_view.call_deferred(_inspection_revision,k,str(cell.id),int(cell.star))
	_inspect_face.setup(_card(cell),true,_get_serial(cell),was_new,reduced_motion)
	_inspect_caption.text="第 %03d 号  ·  %s"%[_get_serial(cell),Face.EDITIONS[int(cell.star)-1]]
	_inspect_previous.disabled=_owned_cells.size()<2
	_inspect_next.disabled=_owned_cells.size()<2

func _record_inspection_view(rev:int,k:String,id:String,star:int)->void:
	# The target must survive a presentation frame. Paging through in one tick or
	# opening/closing before the layer appears is not evidence that a card was seen.
	if not is_inside_tree(): return
	await get_tree().process_frame
	if rev!=_inspection_revision or not is_inside_tree() or not is_visible_in_tree() or not get_window().visible: return
	if not is_instance_valid(_inspect) or not is_instance_valid(_inspect_face) or not _inspect.visible or not _inspect_face.is_visible_in_tree(): return
	var r:=_inspect_face.get_global_rect().intersection(_inspect_face.get_viewport_rect())
	if r.size.x<32 or r.size.y<32 or not Collection.has_cell(profile.get("card_dex",{}),id,star): return
	_seen_here[k]=true
	if not _reported_cells.has(k) and (_recent.has(k) or id in recent_ids):
		_reported_cells[k]=true
		cells_viewed.emit([{"id":id,"star":star}])

func _inspect_step(step:int)->void:
	if not is_instance_valid(_inspect) or _owned_cells.size()<2: return
	var idx:=_owned_cells.find(_inspected)
	if idx<0:return
	_show_inspected(_owned_cells[posmod(idx+step,_owned_cells.size())])

func _input(event:InputEvent)->void:
	if not is_instance_valid(_inspect) or not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			dismiss_inspection()
		elif event.keycode in [KEY_LEFT,KEY_RIGHT]:
			get_viewport().set_input_as_handled()
			_inspect_step(-1 if event.keycode==KEY_LEFT else 1)

func dismiss_inspection()->bool:
	if not is_instance_valid(_inspect): return false
	_inspection_revision+=1
	_inspect.hide()
	remove_child(_inspect)
	_inspect.queue_free()
	_inspect=null
	_inspect_root=null
	_inspect_face=null
	_inspected={}
	if is_inside_tree() and is_visible_in_tree(): _render()
	return true

