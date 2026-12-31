extends PanelContainer
## Reusable visual grammar for the M19 keepsake cabinet, not a second screen.
const Pins = preload("res://scripts/garden_guard/m19/honor_illustration.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const FACE = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const INK:=Color("48392d")
const SOFT:=Color("6e5c46")
const MOSS:=Color("345746")
const CREAM:=Color("fff3d6")
const PAPER:=Color("fcf3dd")
const THREAD:=Color("c6aa7d")
const GOLD:=Color("e2bf76")
const CLAY:=Color("a55e44")
var large_type:=false
var reduced_motion:=false
var grids:Array[GridContainer]=[]

func _surface(fill:Color,edge:Color,pad:int=9,rad:int=12,shadow:int=0)->StyleBoxFlat:
	var s:=Kit.paper(fill,edge,rad,1,shadow)
	s.set_content_margin_all(pad)
	return s
func _well(p:Control, fill:Color=PAPER, edge:Color=THREAD, pad:int=10)->PanelContainer:
	var panel:=PanelContainer.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal=SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",_surface(fill,edge,pad))
	p.add_child(panel)
	return panel
func _col(p:Control, gap:int=6)->VBoxContainer:
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",gap);v.size_flags_horizontal=SIZE_EXPAND_FILL
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE;p.add_child(v)
	return v
func _row(p:Control, gap:int=8)->HBoxContainer:
	var h:=HBoxContainer.new();h.add_theme_constant_override("separation",gap)
	h.size_flags_horizontal=SIZE_EXPAND_FILL;h.mouse_filter=Control.MOUSE_FILTER_IGNORE;p.add_child(h);return h
func _flow(p:Control)->HFlowContainer:
	var h:=HFlowContainer.new();h.add_theme_constant_override("h_separation",5);h.add_theme_constant_override("v_separation",4)
	h.size_flags_horizontal=SIZE_EXPAND_FILL;h.mouse_filter=Control.MOUSE_FILTER_IGNORE;p.add_child(h);return h
func _label(p:Control,value:String,px:int=16,tint:Color=INK,bold:bool=false)->Label:
	var l:=Label.new();l.text=value;l.size_flags_horizontal=SIZE_EXPAND_FILL
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",px+(2 if large_type else 0));l.add_theme_color_override("font_color",tint)
	if bold:l.add_theme_font_override("font",Kit.font(FACE,0.55))
	p.add_child(l);return l
func _button(p:Control,title:String,action:Callable,active:bool=false,node_name:String="")->Button:
	var b:=Button.new();b.text=title;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if not node_name.is_empty():b.name=node_name
	b.custom_minimum_size.y=37 if large_type else 32
	b.add_theme_font_size_override("font_size",16 if large_type else 14)
	var normal:=_surface(MOSS if active else Color("fbefd4"),Color("2c4739") if active else THREAD,6,8)
	normal.content_margin_left=10;normal.content_margin_right=10
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",_surface(Color("efdbb1"),Color("ae8455"),6,8))
	b.add_theme_stylebox_override("pressed",_surface(Color("cad5b6"),Color("597454"),6,8))
	var focus:=Kit.outline(Color("c0753b"),8,2);b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_color",CREAM if active else INK)
	b.add_theme_color_override("font_focus_color",CREAM if active else INK)
	b.add_theme_color_override("font_hover_color",INK);b.add_theme_color_override("font_pressed_color",INK)
	b.pressed.connect(action);p.add_child(b);return b
func _progress(p:Control,done:int,total:int,tint:Color=MOSS)->ProgressBar:
	var b:=ProgressBar.new();b.max_value=maxi(1,total);b.value=done;b.show_percentage=false;b.custom_minimum_size.y=7
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.size_flags_horizontal=SIZE_EXPAND_FILL
	# An inlaid enamel gauge: stamped quarter marks are purely decoration, not rewards.
	var track:=_surface(Color("c8b48a"),Color("a18b65"),0,5)
	track.border_width_top=2
	var enamel:=_surface(tint,tint.lightened(.18),0,5);enamel.border_width_bottom=2
	b.custom_minimum_size.y=9
	b.add_theme_stylebox_override("background",track);b.add_theme_stylebox_override("fill",enamel)
	p.add_child(b)
	b.draw.connect(func():
		for notch in [0.25,0.5,0.75]:
			var x:float=roundf(b.size.x*float(notch))
			b.draw_line(Vector2(x,2),Vector2(x,5),Color(1,.94,.77,.54),1.0,true)
	)
	return b
func _picture(p:Control,texture:Texture2D,side:float)->TextureRect:
	var box:=TextureRect.new();box.texture=texture;box.custom_minimum_size=Vector2(side,side)
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;box.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;box.size_flags_vertical=SIZE_SHRINK_CENTER
	p.add_child(box);return box
func _grid(p:Control,ideal:float,cap:int)->GridContainer:
	var g:=GridContainer.new();g.set_meta("ideal",ideal);g.set_meta("cap",cap);g.size_flags_horizontal=SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation",7);g.add_theme_constant_override("v_separation",7)
	p.add_child(g);grids.append(g);_resize_grids();return g
func _resize_grids()->void:
	for g in grids:
		if is_instance_valid(g):
			var width:=maxf(215.0,size.x-(41.0 if g.name=="M21DrawerTabs" else 71.0))
			g.columns=clampi(floori((width+7)/(float(g.get_meta("ideal"))+(15.0 if large_type else 0.0)+7.0)),1,int(g.get_meta("cap")))
func _drop_children(p:Control)->void:
	for n in p.get_children():p.remove_child(n);n.queue_free()
func _wrap_tip(p:Control,text_value:String)->void:
	var l:=_label(p,text_value,14,SOFT);l.add_theme_constant_override("line_spacing",3)
func _count(value:int,total:int)->String:return "%d / %d"%[value,total]
func _roman(i:int)->String:return ["I","II","III","IV","V","VI"][clampi(i,0,5)]
func _quiet_card(p:Control,title:String,sub:String,active:bool,action:Callable,node_name:String)->Button:
	var b:=_button(p,"",action,false,node_name)
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	var face:=_surface(Color("e4ecd5") if active else Color("faf0d9"),Color("76916a") if active else THREAD,9)
	b.add_theme_stylebox_override("normal",face)
	var holder:=_col(b,2);holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.offset_left=11;holder.offset_right=-11;holder.offset_top=6;holder.offset_bottom=-6
	var ln:=_label(holder,title,16,INK,true);ln.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(holder,sub,13,MOSS);b.custom_minimum_size.y=66 if large_type else 60
	return b
