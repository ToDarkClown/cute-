extends Control
## A read-only commemorative postcard. It owns neither the wallet nor the
## victory event. The real panel/back stack handles focus, scrolling and ESC.
const Pins=preload("res://scripts/garden_guard/m19/honor_illustration.gd")
const Face=preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const INK:=Color("344c43")
const GOLD:=Color("ecd792")
const PAPER:=Color("fff3d6")
var emblems:Array[Texture2D]=[]
var companions:Array[Texture2D]=[]
var trophy:Texture2D
var reveal:=0.0
var animation:Tween
var feedback_host:WeakRef
var toast_shifted:=false

# A manual replay can coincide with an already-live notice or currency effect.
# Preserve its typography, animation, sound and actual lifetime. Only move a live
# overlay that would intersect the photograph (never touch a modal or input).
func _avoid_photo(item:Control,ink:Rect2,photo:Rect2,canvas:Rect2)->bool:
	if not ink.intersects(photo):return false
	var gap:=8.
	var shifts:Array[Vector2]=[Vector2(0,photo.position.y-gap-ink.end.y),Vector2(0,photo.end.y+gap-ink.position.y),Vector2(photo.position.x-gap-ink.end.x,0),Vector2(photo.end.x+gap-ink.position.x,0)]
	var best:=Vector2.INF
	for shift:Vector2 in shifts:
		var moved:=Rect2(ink.position+shift,ink.size)
		if canvas.encloses(moved) and shift.length_squared()<best.length_squared():best=shift
	if not best.is_finite():return false
	# Transform a screen-space translation through the current parent; no second
	# monitor-DPI multiplier or assumption about the modal/root canvas scale.
	var basis:=item.get_global_transform_with_canvas()*item.get_transform().affine_inverse()
	var inv:=basis.affine_inverse()
	item.position+=inv*best-inv*Vector2.ZERO
	return true

func _place_late_notifications()->void:
	if feedback_host==null or not is_visible_in_tree():return
	var app=feedback_host.get_ref()
	if not is_instance_valid(app) or not is_instance_valid(app.active_box) or not app.active_box.is_ancestor_of(self):return
	var photo:=get_global_transform_with_canvas()*Rect2(Vector2.ZERO,size)
	var canvas:Rect2=app.root.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,app.root.size)
	var toast:Control=app.toast_back
	if is_instance_valid(toast) and toast.is_visible_in_tree() and toast.get_viewport()==get_viewport():
		var box:=toast.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,toast.size)
		if _avoid_photo(toast,box.grow(3.),photo,canvas):toast_shifted=true
	var layer:Control=app.resource_badges
	if not is_instance_valid(layer) or not layer.is_visible_in_tree() or layer.get_viewport()!=get_viewport():return
	for child in layer.get_children():
		var value:=child.get_node_or_null("Value") as Label
		if not is_instance_valid(value) or not value.is_visible_in_tree():continue
		var box:=value.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,value.size)
		_avoid_photo(child,box.grow(12.),photo,canvas)

func _exit_tree()->void:
	if RenderingServer.frame_pre_draw.is_connected(_place_late_notifications):RenderingServer.frame_pre_draw.disconnect(_place_late_notifications)
	if toast_shifted and feedback_host!=null:
		var app=feedback_host.get_ref()
		if is_instance_valid(app) and app.is_inside_tree():app.call_deferred("layout_notice")

static func present(app,back:Callable,replay:bool)->bool:
	if not is_instance_valid(app) or not back.is_valid() or not app.model.has_method("m19_honor_snapshot"):return false
	var view:Dictionary=app.model.m19_honor_snapshot()
	if not bool(view.get("graduation",{}).get("earned",false)):return false
	var title:="毕业合影 · 回看" if replay else "三百关毕业 · 纪念合影"
	var body:VBoxContainer=app.s4_menu.page(title,false,false,870,true)
	var artboard=new()
	artboard.name="M20GraduationPostcard"
	artboard.size_flags_horizontal=SIZE_EXPAND_FILL
	artboard.custom_minimum_size=Vector2(200,235)
	artboard.mouse_filter=MOUSE_FILTER_IGNORE
	artboard.clip_contents=true
	artboard.trophy=Pins.texture("graduation")
	for reg:Dictionary in view.regions:
		if reg.complete:artboard.emblems.append(Pins.texture(str(reg.id)))
	for companion:Dictionary in view.partners:
		# Base art for the group photograph, not a claim about paid forms.
		artboard.companions.append(app.art.portrait(str(companion.id)))
	body.add_child(artboard)
	artboard.feedback_host=weakref(app)
	RenderingServer.frame_pre_draw.connect(artboard._place_late_notifications)
	var title_line:=Label.new()
	title_line.name="M20GraduationCaption";title_line.text="最初那畦萝卜，又开花了。"
	title_line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title_line.add_theme_color_override("font_color",INK)
	title_line.add_theme_font_size_override("font_size",25 if app.model.state.settings.large_text else 21);body.add_child(title_line)
	var facts:=Label.new()
	facts.name="M20GraduationFacts"
	facts.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;facts.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	facts.add_theme_color_override("font_color",Color("655332"))
	facts.add_theme_font_size_override("font_size",17 if app.model.state.settings.large_text else 15)
	facts.text="守住 %d 关    ·    寻获 %d 件宝物    ·    亲手进化 %d 种形态"%[int(view.graduation.cleared),int(view.treasure.owned),int(view.forms.owned)]
	body.add_child(facts)
	var leave:=func():
		if is_instance_valid(artboard) and artboard.is_inside_tree() and not artboard.has_meta("dismissed"):
			artboard.set_meta("dismissed",true)
			back.call()
	app.modal_back=leave
	var row:=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER;body.add_child(row)
	var button:Button=app.s4_menu.menu_button(row,"返回纪念匣" if replay else "返回结算",leave)
	button.name="M20GraduationReturn";button.tooltip_text="可随时离开，之后可从纪念匣回看。"
	button.theme_type_variation="JournalPrimaryAction";button.grab_focus()
	if bool(app.model.state.settings.reduced_motion):artboard.reveal=1.0;artboard.queue_redraw()
	else:artboard.play_reveal()
	return true

func play_reveal()->void:
	animation=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	animation.tween_method(_frame,0.0,1.0,2.1)
func _frame(v:float)->void:
	reveal=v;queue_redraw()
func _stamp(tex:Texture2D,center:Vector2,extent:float,tint:Color=Color.WHITE)->void:
	if tex==null:return
	var ts:=tex.get_size()
	if ts.x<=0.0 or ts.y<=0.0:return
	var wh:=ts*(extent/maxf(ts.x,ts.y))
	draw_texture_rect(tex,Rect2(center-wh*.5,wh),false,tint)

# A tiny generated gradient texture, shared with every replay. The card
# itself owns no external art and performs no per-frame work after the reveal.
static var _glow:GradientTexture2D
static func softness()->GradientTexture2D:
	if _glow==null:
		var g:=Gradient.new()
		g.offsets=PackedFloat32Array([0,.27,.63,1])
		g.colors=PackedColorArray([Color(1,1,1,1),Color(1,1,1,.63),Color(1,1,1,.15),Color(1,1,1,0)])
		_glow=GradientTexture2D.new()
		_glow.width=128;_glow.height=128;_glow.gradient=g
		_glow.fill=GradientTexture2D.FILL_RADIAL;_glow.fill_from=Vector2(.5,.5);_glow.fill_to=Vector2(1,.5)
	return _glow

func _wash(center:Vector2,radii:Vector2,color:Color)->void:
	draw_texture_rect(softness(),Rect2(center-radii,radii*2),false,color)
func _star(p:Vector2,r:float,tint:Color)->void:
	var a:=PackedVector2Array()
	for i in 8:
		var ray:=Vector2.UP.rotated(float(i)*TAU/8)
		a.append(p+ray*r*(1.0 if i%2==0 else .26))
	draw_colored_polygon(a,tint)
func _leaf(p:Vector2,v:Vector2,wide:float,tint:Color)->void:
	var crosswise:=v.normalized().orthogonal()*wide
	draw_colored_polygon(PackedVector2Array([p,p+v*.31+crosswise,p+v*.69+crosswise*.72,p+v,p+v*.61-crosswise*.85,p+v*.25-crosswise*.60]),tint)
# Delicate pressed sprigs in the corners; these do not cross the group photo.
func _sprig(p:Vector2,side:float,rise:float,span:float)->void:
	var old:=p
	for j in range(1,8):
		var t:=j/7.0
		var joint:=p+Vector2(side*span*t,-rise*sin(t*PI*.49))
		draw_line(old,joint,Color(.87,.77,.52,.71),1.1,true)
		if j<7:
			var v:=Vector2(side*(4.0+j*.47),(-5.6 if j%2 else 4.5))
			_leaf(joint,v,1.65,Color(.88,.80,.60,.69))
		old=joint
func _hills(w:float,h:float)->void:
	# Vertex-colour interpolation is continuous, unlike stacked horizontal strips.
	var rect:=PackedVector2Array([Vector2.ZERO,Vector2(w,0),Vector2(w,h),Vector2(0,h)])
	draw_polygon(rect,PackedColorArray([Color("213d43"),Color("304e4f"),Color("d4ba8f"),Color("a9b99a")]))
	_wash(Vector2(w*.64,h*.48),Vector2(w*.51,h*.55),Color(.99,.81,.50,.56))
	# Atmospheric layers with fine field boundaries. No stencil / screen-copy pass.
	for j in 3:
		var ridge:=PackedVector2Array()
		var silhouette:=PackedVector2Array([Vector2(0,h)])
		var colors:=[Color("94a58a"),Color("77947b"),Color("50755e")]
		var near_h:float=[.51,.59,.68][j]
		for i in 57:
			var x:=i/56.0
			var y:=h*(near_h+.046*sin(x*TAU*(1.16+j*.41)+.9*j)+.019*cos(x*TAU*2.6))
			ridge.append(Vector2(x*w,y));silhouette.append(Vector2(x*w,y))
		silhouette.append(Vector2(w,h))
		draw_colored_polygon(silhouette,colors[j])
		draw_polyline(ridge,Color(.85,.82,.62,.31),.85,true)
	# A little orchard and a windmill on the far ridge recall the first field.
	var far:=Color(.31,.43,.36,.60)
	for j in 8:
		var x:=w*(.035+.023*j)
		var y:=h*(.548+.02*sin(j*.85))
		draw_line(Vector2(x,y),Vector2(x,y-6-j%2),far,1.6,true)
		draw_circle(Vector2(x,y-7-j%2),3.3+float(j%3),far,true,-1,true)
	var mill:=Vector2(w*.83,h*.50)
	draw_colored_polygon(PackedVector2Array([mill+Vector2(-4,9),mill+Vector2(4,9),mill+Vector2(1,-4),mill+Vector2(-1,-4)]),far)
	for arm in 4:
		var blade:=Vector2.UP.rotated(.34+float(arm)*PI*.5)
		var tip:=mill+blade*10
		draw_line(mill,tip,far,1.25,true)
		draw_colored_polygon(PackedVector2Array([mill+blade*3,tip,tip+blade.orthogonal()*2.8,mill+blade*4+blade.orthogonal()*1.2]),far)
	for j in 18:
		var x:float=w*fposmod(j*.379+.027,1)
		var y:=h*(.75+fposmod(j*.371,.12))
		draw_line(Vector2(x,y),Vector2(x+2.8,y-3),Color(.76,.78,.56,.41),.85,true)
func _draw()->void:
	var w:=size.x;var h:=size.y
	if w<1.0 or h<1.0:return
	_hills(w,h)
	var cx:=w*.5
	var bloom:=clampf((reveal-.27)*2.3,0,1)
	_wash(Vector2(cx,h*.32),Vector2(minf(.33*w,h*1.12),h*.55),Color(1,.85,.55,.37+.18*bloom))
	for i in 17:
		var p:=Vector2(w*fposmod(.073+float(i)*.38197,1.0),10+fposmod(float(i*i*17+3),h*.47))
		var c:=Color("fff0c6");c.a=.40+clampf(reveal*2.6-float(i%5)*.12,0,1)*.31
		if i%4==0:_star(p,2.1,c)
		else:draw_circle(p,1.0,c,true,-1,true)
	# A loose silk cord forms a single arch spanning the six region stamps.
	var cord:=PackedVector2Array()
	for j in 41:
		var x:=j/40.0;cord.append(Vector2(x*w,h*(.047+.082*sin(x*PI))))
	draw_polyline(cord,Color(.20,.25,.19,.42),2.15,true)
	draw_polyline(cord,Color("d9bf85"),1,true)
	var medal_d:=minf(w*.093,h*.25)
	var trophy_d:=minf(w*.22,h*.445)
	for i in emblems.size():
		var unit:=float(i-3) if i<3 else float(i-2)
		var x:=cx+unit*w*.126
		var amt:=clampf(reveal*3.2-float(i)*.14,0,1)
		var yy:=h*(.27+absf(unit)*.034)+(1-amt)*4
		var knot:=Vector2(x,h*(.047+.082*sin(x/w*PI)))
		draw_line(knot,Vector2(x,yy-medal_d*.25),Color("c9a971"),1.15,true)
		draw_circle(knot,1.65,Color("f2dc9c"),true,-1,true)
		_stamp(emblems[i],Vector2(x+1.4,yy+2.1),medal_d,Color(.15,.17,.11,.24))
		_stamp(emblems[i],Vector2(x,yy),medal_d,Color(1,1,1,.36+.64*amt))
	var tc:=Vector2(cx,h*.31+(1-bloom)*5)
	_wash(tc,Vector2.ONE*trophy_d*.76,Color(1,.84,.50,.44+.23*bloom))
	for i in 12:
		var v:=Vector2.UP.rotated(i*TAU/12.0)
		draw_line(tc+v*trophy_d*.50,tc+v*trophy_d*(.56 if i%2 else .62),Color(.99,.91,.62,.42*bloom),1.0,true)
	_stamp(trophy,tc+Vector2(2.1,3),trophy_d*(.9+.1*bloom),Color(.22,.22,.15,.38))
	_stamp(trophy,tc,trophy_d*(.9+.1*bloom))
	var resting:=h*.843;var n:=companions.size();var step:=(w-34)/maxi(1,n)
	for i in n:
		var amt:=clampf(reveal*3.8-.95-i*.10,0,1)
		var x:=17.0+(i+.5)*step
		var extent:=minf(step*.91,h*.326)
		var foot:=resting-h*(.032*cos((i+.5)/maxi(1,n)*TAU)+.019*(i%2))
		var yc:=foot-extent*.40+(1-amt)*4
		_wash(Vector2(x,foot+1),Vector2(extent*.53,extent*.094),Color(.13,.24,.18,.64))
		_stamp(companions[i],Vector2(x,yc),extent,Color(1,1,1,.37+.63*amt))
	# A few windborne gold leaves and glints, at the edge and between the pins;
	# these settle completely in the final still, never obscure a character.
	for j in 7:
		var t:=clampf(reveal*1.48-j*.079,0,1)
		if t<=0.0 or t>=1.0:continue
		var x:=w*(.083+j*.137)+sin(t*PI*1.4+j)*8
		var y:=h*(.08+.42*t)+sin(t*PI*2+j)*3
		var c:=Color("f7d490");c.a=sin(PI*t)*.83
		if j%2==0:_leaf(Vector2(x,y),Vector2(5,1).rotated(.4+4*t+j),1.65,c)
		else:_star(Vector2(x,y),1.5+sin(PI*t)*2,c)
	# Separate warm paper caption mount: never draw lettering on paws/portraits.
	var base:=h*.892
	draw_rect(Rect2(0,base,w,h-base),Color("efe4c7"))
	draw_line(Vector2(0,base-1),Vector2(w,base-1),Color("a18c60"),1.3,true)
	for i in 91:
		var p:=Vector2(fposmod((i+1)*43.7162,w),base+fposmod(i*6.127,h-base))
		draw_line(p,p+Vector2(1.4,.3),Color(.46,.39,.27,.15),.65,true)
	var frame:=Rect2(Vector2(3,3),size-Vector2(6,6))
	draw_rect(frame,Color("d4be89"),false,2)
	draw_rect(frame.grow(-3),Color(.79,.72,.57,.55),false,.8)
	_sprig(Vector2(9,base-5),1,h*.13,minf(46,w*.061))
	_sprig(Vector2(w-9,base-5),-1,h*.13,minf(46,w*.061))
	var pheight:=h-base
	draw_string(Face,Vector2(8,base+pheight*.69),"萝 卜 田   ·   毕 业 留 影",HORIZONTAL_ALIGNMENT_CENTER,w-16,13,Color("665436"))
	var gap:=minf(w*.19,110)
	draw_line(Vector2(w*.10,base+pheight*.49),Vector2(cx-gap,base+pheight*.49),Color("c7b386"),.8,true)
	draw_line(Vector2(cx+gap,base+pheight*.49),Vector2(w*.90,base+pheight*.49),Color("c7b386"),.8,true)
