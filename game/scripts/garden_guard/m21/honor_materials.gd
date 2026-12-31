extends RefCounted
## Original material composition for this drawer. Pure presentation; no profile reads.
const Pins=preload("res://scripts/garden_guard/m19/honor_illustration.gd")
const CASE_PATH="res://assets/garden_guard/m21_honor/cabinet.webp"
const LABELS=["印章托盘","伙伴肖像","远征档案","地图抽屉","游园票夹","毕业陈列"]
const ACCENTS=["cc9567","92ad7e","c78474","7caeac","b68aa1","d4b46e"]
const MOTIFS=[
	'<path d="m10 25-2 12 6-3 5 4 2-13 4 12 4-4 5 2-3-11" fill="#627d70"/><path d="m20 4 4 2 5 0 2 4 4 4-1 5 1 5-5 2-3 5-5-1-5 1-3-5-5-3 1-5-1-4 4-3 3-5 4 1z"/><path d="M14 23c2-9 9-8 13-14 2 11-5 16-13 14z" fill="#668370"/>',
	'<g fill="#e5bb85"><ellipse cx="9" cy="15" rx="3.3" ry="5" transform="rotate(-24 9 15)"/><ellipse cx="16" cy="10" rx="3.1" ry="4.5"/><ellipse cx="24" cy="10" rx="3.1" ry="4.5"/><ellipse cx="31" cy="15" rx="3.3" ry="5" transform="rotate(24 31 15)"/><path d="M10 29c-3-6 4-7 6-12 2-3 6-3 8 1 2 4 8 6 6 11-1 3-5 4-9 2-4-2-8 4-11-2z"/></g>',
	'<path d="M8 15 5 6l9 5 6-3 6 3 9-5-3 11-1 10-11 8-12-8z"/><path d="m11 17 7 3-4 3zm18 0-7 3 4 3zm-12 9 3 3 3-3" fill="#835c53"/>',
	'<path d="m4 11 10-5 12 5 10-5v23l-10 5-12-5-10 5z"/><path d="M14 7v21m12-16v21" fill="none"/><path d="M7 23q6-12 14-2t11-5" fill="none" stroke="#ad7160" stroke-dasharray="2 2"/><path d="m26 12 5 6m0-6-5 6" fill="none"/>',
	'<path d="m5 14 24-9 6 15-3 1q-2 3 2 5l-23 9-2-6q3-3-1-6z"/><path d="m23 11 5 13" fill="none" stroke-dasharray="2 2"/><path d="m15 15 2 2 4-1-1 3 2 3-4-1-3 2 1-4-2-2z" fill="#a37883"/>',
	'<path d="M11 8h18l-2 12q-2 4-5 5v4l6 3v2H12v-2l6-3v-4q-6-2-7-10z"/><path d="M11 11H5q-2 9 9 10m15-10h6q2 9-9 10" fill="none" stroke-width="2.4"/><path d="m16 12 3 1 2-3 1 3 3 1-3 2v3l-3-2-2 1v-3l-2-2z" fill="#9e7750"/>'
]
static var _glyphs:Dictionary={}
static var _users:=0
static func retain()->void:_users+=1
static func release()->void:
	_users=maxi(0,_users-1)
	if _users==0:_glyphs.clear()
static func glyph(i:int)->Texture2D:
	i=clampi(i,0,5)
	if not _glyphs.has(i):
		var src:='<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40" viewBox="0 0 40 40"><g fill="#f4ce88" stroke="#674b35" stroke-linejoin="round" stroke-linecap="round" stroke-width="1.5">'+str(MOTIFS[i])+'</g></svg>'
		var im:=Image.new()
		if im.load_svg_from_string(src,2.0)==OK:_glyphs[i]=ImageTexture.create_from_image(im)
	return _glyphs.get(i)
static func case_style()->StyleBox:
	var s:=StyleBoxTexture.new()
	s.texture=load(CASE_PATH) as Texture2D
	for e in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		s.set_texture_margin(e,27 if e in [SIDE_LEFT,SIDE_RIGHT] else 22)
		s.set_content_margin(e,18 if e in [SIDE_LEFT,SIDE_RIGHT] else 16)
	return s
static func panel(fill:Color,rim:Color,pad:int,rounding:int=6,depth:int=1)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=fill;s.border_color=rim;s.set_border_width_all(1)
	s.set_corner_radius_all(rounding);s.border_width_bottom=depth
	s.set_content_margin_all(pad);s.shadow_color=Color(0.10,0.08,0.06,.23);s.shadow_size=1;s.shadow_offset=Vector2(0,2)
	return s
static func tab(b:Button,i:int,on:bool)->void:
	var ac:=Color(ACCENTS[i]);var metal:=Color("f2cf8c")
	b.icon=glyph(i);b.add_theme_constant_override("icon_max_width",25)
	b.add_theme_constant_override("h_separation",5);b.custom_minimum_size.y=43
	var n:=panel(ac.lerp(Color("ffeabe"),.50) if on else Color("294c46"),metal if on else Color("6e8068"),8,7,3 if on else 1)
	n.border_width_left=4 if on else 1;n.border_width_top=2
	b.add_theme_stylebox_override("normal",n)
	b.add_theme_stylebox_override("hover",panel(ac.lerp(metal,.42),metal,8,7,3))
	b.add_theme_stylebox_override("pressed",panel(Color("bea178"),Color("775b3f"),8,7,1))
	b.add_theme_color_override("font_color",Color("3e3126") if on else Color("fff1cd"))
	b.add_theme_color_override("font_focus_color",Color("3e3126") if on else Color("fff1cd"))
	b.add_theme_color_override("font_hover_color",Color("392e23"));b.add_theme_color_override("font_pressed_color",Color("392e23"))
static func framed_tint(key:String,earned:bool)->Color:
	var col:=Color(str(Pins.PALETTES.get(key,Pins.PALETTES.spring)[3]))
	return Color("24433f").lerp(col,.35 if earned else .13)
static func mat(c:Control,key:String,done:bool)->void:
	var rect:=Rect2(Vector2(2,2),c.size-Vector2(4,4))
	var center:=rect.get_center();var radius:=minf(rect.size.x,rect.size.y)*.47
	var tint:=framed_tint(key,done)
	c.draw_circle(center+Vector2(0,2),radius+1,Color("172d2a"),true,-1,true)
	c.draw_circle(center,radius,Color("e1bf77") if done else Color("8c846b"),true,-1,true)
	c.draw_circle(center,radius-2,tint,true,-1,true)
	c.draw_arc(center,radius-5,.0,TAU,64,Color("b1a27a"),.9,true)
	for i in range(24):
		var angle:float=TAU*i/24.;var v:=Vector2.from_angle(angle)
		c.draw_line(center+v*(radius-9),center+v*(radius-7),Color("9c946f"),1,true)

# Six index points in catalog order, not invented terrain, enemy paths or unlock facts.
static func draw_atlas(c:Control,regions:Array,selected:String)->void:
	var w:=c.size.x;var h:=c.size.y
	if w<10 or h<10 or regions.is_empty():return
	var area:=Rect2(Vector2.ZERO,c.size)
	c.draw_rect(area,Color("eddfba"))
	var pen:=Color("baac82");pen.a=.35
	var shape:=PackedVector2Array([Vector2(0,h*.72),Vector2(w*.14,h*.55),Vector2(w*.23,h*.61),Vector2(w*.37,h*.42),Vector2(w*.61,h*.54),Vector2(w*.74,h*.27),Vector2(w*.91,h*.42),Vector2(w,h*.31)])
	for i in 3:
		var shifted:=PackedVector2Array()
		for j in shape.size():shifted.append(shape[j]+Vector2(0,i*6-8))
		c.draw_polyline(shifted,pen,1,true)
	var pts:=PackedVector2Array()
	for i in regions.size():
		var step:=Vector2(23+(w-46)*float(i)/maxi(1,regions.size()-1),h*(.60 if i%2==0 else .40))
		pts.append(step)
		if i>0:c.draw_dashed_line(pts[i-1],step,Color("ac8661"),1.5,4,true)
	for i in regions.size():
		var key:=str(regions[i].get("id",""));var target:Vector2=pts[i]
		c.draw_circle(target+Vector2(0,1.5),10,Color("a49069"),true,-1,true)
		c.draw_circle(target,10,Color(str(Pins.PALETTES.get(key,Pins.PALETTES.spring)[3])),true,-1,true)
		c.draw_arc(target,10.5,0,TAU,28,Color("fae2ac"),1.7,true)
		if key==selected:c.draw_arc(target,13.0,0,TAU,32,Color("8b613e"),1.7,true)
		if regions[i].get("treasure_complete",false):
			c.draw_polyline(PackedVector2Array([target+Vector2(-5,0),target+Vector2(-1,4),target+Vector2(6,-4)]),Color("fff3cc"),2,true)
		else:c.draw_circle(target,1.8,Color("f9e8bf"),true,-1,true)
