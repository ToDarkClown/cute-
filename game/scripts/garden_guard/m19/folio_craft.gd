extends Control
## Surface-only layers for the field album. Native buttons, card faces, focus and reads
## are separate. The optional turn is a short-lived compositor with no game state.
enum Surface { DESK, POCKET, CREASE, RULE, GAUGE, TAB, MAT, FLOURISH, TURN }
var kind:=Surface.RULE
var tint:=Color("917552")
var ratio:=0.0
var selected:=false
var tab_rail:=false
# One real outgoing print + the already laid-out incoming spread. The back of
# the turning leaf samples the incoming print, so lettering is never mirrored.
# Project a flexible strip around its spine; solve the projected parabola per
# pixel rather than producing dozens of strips, cracks, or per-frame readbacks.
const TURN_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D leaf_old : source_color, filter_linear, repeat_disable;
uniform sampler2D leaf_new : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount;
uniform float way;
vec4 sheet(vec2 uv, vec2 scr, vec2 tex_per_page) {
	float p = 1.0-amount;
	float width = 0.468;
	float x = (uv.x-0.5)*way/width;
	float v = (uv.y-0.030)/0.937;
	if (abs(x)>1.0 || v<0.0 || v>1.0) {return vec4(0.0);}
	float bend_time = clamp(p + 0.105*(v-0.43)*sin(3.14159265*p),0.0,1.0);
	float angle = 3.14159265*bend_time;
	float lift = sin(angle);
	float tip = cos(angle);
	float bow = 0.69*lift;
	// Stationary leaf on the far side is still old until the new reverse
	// covers it. The uncovered side is the live destination beneath the curl.
	vec4 base = x<0.0 ? texture(leaf_old,uv) : textureLod(leaf_new,scr,0.0);
	float shadow = exp(-abs(x-tip-0.056*lift)/(0.018+0.135*lift));
	base.rgb *= 1.0-0.28*lift*shadow;
	float s = -1.0;
	if (bow<0.0005) {
		s = x / (tip>=0.0 ? max(tip,0.0001) : min(tip,-0.0001));
	} else {
		float a = tip+bow;
		float d = a*a-4.0*bow*x;
		if (d>=0.0) {
			float t2=(a+sqrt(d))/(2.0*bow);
			float t1=(a-sqrt(d))/(2.0*bow);
			s=(t2>=0.0 && t2<=1.0) ? t2 : t1;
		}
	}
	if (s<0.0 || s>1.0) {return base;}
	float slope = tip+bow*(1.0-2.0*s);
	float height = lift*s;
	float source_v = (v+0.035*height-0.014*height*height)/(1.0-0.040*height);
	if (source_v<0.0 || source_v>1.0) {return base;}
	bool recto = slope>=0.0;
	vec2 src=vec2(0.5+(recto ? way : -way)*width*s,0.030+0.937*source_v);
	vec4 print_color = recto ? texture(leaf_old,src) : textureLod(leaf_new,scr+(src-uv)*tex_per_page,0.0);
	float lighting = 1.0 - 0.14*lift*(0.38+0.62*s) - 0.10*lift*(1.0-smoothstep(0.0,0.45,abs(slope)));
	float shine_dist = (s-0.66)*3.8;
	float sheen = 0.09*lift*exp(-shine_dist*shine_dist);
	print_color.rgb = print_color.rgb*lighting+vec3(1.0,0.89,0.67)*sheen;
	print_color.rgb=mix(print_color.rgb,vec3(0.96,0.87,0.68),0.58*lift*smoothstep(0.994,1.0,s));
	return print_color;
}
void fragment(){
	// Screen-space displacement is derived from this very quad. In particular,
	// canvas stretch, viewport Y-flip and embedded windows need no guessed scale.
	vec2 uv_span = vec2(dFdx(UV.x),dFdy(UV.y));
	vec2 scr_span = vec2(dFdx(SCREEN_UV.x),dFdy(SCREEN_UV.y));
	vec2 mapping = scr_span / (sign(uv_span)*max(abs(uv_span),vec2(0.0000001)));
	COLOR=sheet(UV,SCREEN_UV,mapping);
}
"""
static var _leaf_shader:Shader
var _leaf_material:ShaderMaterial
var _copy:BackBufferCopy
var _freeze:Texture2D
var turn_direction:=1
var turn_amount:=0.0:
	set(v):
		turn_amount=clampf(v,0,1)
		if _leaf_material!=null:_leaf_material.set_shader_parameter("amount",turn_amount)

func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	resized.connect(queue_redraw)
	if kind==Surface.TURN:
		hide()
		_copy=BackBufferCopy.new()
		_copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
		_copy.show_behind_parent=true
		add_child(_copy)

func capture_leaf(volume:Control,direction:int)->bool:
	# Copy the previous rendered book once per deliberate turn, never per frame.
	# The texture is transient and never reaches a file, wallet or save.
	if not is_instance_valid(_copy) or volume.size.x<32 or volume.size.y<32:return false
	var vp:=get_viewport()
	var picture:=vp.get_texture().get_image()
	if picture==null or picture.is_empty():return false
	var xf:=vp.get_final_transform()*volume.get_global_transform_with_canvas()
	var bounds:=xf*Rect2(Vector2.ZERO,volume.size)
	var box:=Rect2i(Vector2i(bounds.position.round()),Vector2i(bounds.size.round()))
	if box.size.x<16 or box.size.y<16 or not box.intersects(Rect2i(Vector2i.ZERO,picture.get_size())):return false
	var frozen:=picture.get_region(box)
	if frozen==null or frozen.is_empty():return false
	if _leaf_material==null:
		if _leaf_shader==null:
			_leaf_shader=Shader.new()
			_leaf_shader.code=TURN_SHADER
		_leaf_material=ShaderMaterial.new()
		_leaf_material.shader=_leaf_shader
		material=_leaf_material
	_freeze=ImageTexture.create_from_image(frozen)
	_leaf_material.set_shader_parameter("leaf_old",_freeze)
	set_meta("leaf_geometry",{"logical":str(volume.size),"from_pixels":str(box),"frame_pixels":str(picture.get_size()),"transform":str(xf)})
	turn_direction=1 if direction>=0 else -1
	_leaf_material.set_shader_parameter("way",float(turn_direction))
	turn_amount=1.0
	# Hidden Control children are not laid out by PanelContainer. Do not let
	# the first flip run with its pre-layout footprint on a stretched desktop.
	position=Vector2.ZERO
	size=volume.size
	show()
	queue_redraw()
	return true

func clear_leaf()->void:
	hide()
	turn_amount=0.0
	if _leaf_material!=null:_leaf_material.set_shader_parameter("leaf_old",null)
	_freeze=null
	queue_redraw()

func _line(x:Vector2,y:Vector2,c:Color,w:=1.0)->void:
	draw_line(x,y,c,w,true)

func _poly(points:Array,c:Color)->void:
	draw_colored_polygon(PackedVector2Array(points),c)

func _sprig(origin:Vector2,unit:float,mirrored:=false)->void:
	# Pressed herbarium ink; the simple two-tone leaf has its own midrib.
	var sx:=-unit if mirrored else unit
	var col:=Color(tint,.49)
	var hi:=Color(tint,.22)
	var old:=origin
	for n in 5:
		var stem:=origin+Vector2(sx*(3+n*5),-unit*(n+1)*2.7)
		_line(old,stem,col,maxf(.8,unit))
		var leaf:=stem+Vector2(sx*(4 if n%2==0 else 1),-unit*(4 if n%2==0 else 7))
		_poly([stem,(leaf+stem)*.5+Vector2(2.3*sx,0),leaf,(leaf+stem)*.5-Vector2(sx,unit*.8)],hi)
		_line(stem,leaf,col,maxf(.65,unit*.65))
		old=stem

func _draw()->void:
	if size.x<2 or size.y<2:return
	var w:=size.x
	var h:=size.y
	var r:=Rect2(Vector2.ZERO,size)
	match kind:
		Surface.DESK:
			# Let the real host surface show between protruding bookmarks. A compact
			# contact shadow follows the actual book, never a rectangular slab behind the tabs.
			var binding:=get_parent().find_child("M19BoundVolume",true,false) as Control
			if not is_instance_valid(binding):return
			var origin:=binding.global_position-global_position
			var silhouette:=Rect2(origin,binding.size)
			for treatment in [[2.8,3.0,.06],[1.8,2.0,.10],[.5,1.0,.16]]:
				var shade:=silhouette.grow(float(treatment[0]))
				shade.position.y+=float(treatment[1])
				shade=shade.intersection(r)
				if shade.has_area():draw_rect(shade,Color(.20,.15,.10,float(treatment[2])))
		Surface.RULE:
			var y:=h*.5
			_line(Vector2(1,y),Vector2(w-1,y),Color(tint,.47))
			_poly([Vector2(2,y),Vector2(5,y-2),Vector2(8,y),Vector2(5,y+2)],tint)
			_poly([Vector2(w-2,y),Vector2(w-5,y-2),Vector2(w-8,y),Vector2(w-5,y+2)],tint)
		Surface.GAUGE:
			var gap:=3.0
			var stride:=(w+gap)/15.0
			for i in 15:
				var x:=i*stride
				var cell:=Rect2(x,0,maxf(1,stride-gap),h)
				draw_rect(cell,Color("d5c7aa"))
				if clampf(ratio*15-i,0,1)>0:
					draw_rect(Rect2(cell.position,Vector2(cell.size.x*clampf(ratio*15-i,0,1),h)),tint)
		Surface.POCKET:
			# Match the untouched Face's 360:500 painted bounds, not the whole expanded hit rect.
			var k:=minf(maxf(w-16,0.0)/360.0,maxf(h-16,0.0)/500.0)
			if k<=0:return
			var cr:=Rect2((size-Vector2(360,500)*k)*.5,Vector2(360,500)*k)
			# Backing and contact shadow sit beneath the original card.
			draw_rect(Rect2(cr.position+Vector2(1.5,3),cr.size).grow(2),Color("6f513c45"))
			draw_rect(Rect2(cr.position+Vector2(.6,1.3),cr.size).grow(1.4),Color("5e48385e"))
			draw_rect(cr.grow(2.4),Color("f4ebd4"))
		Surface.CREASE:
			var k:=minf(maxf(w-16,0.0)/360.0,maxf(h-16,0.0)/500.0)
			if k<=0:return
			var cr:=Rect2((size-Vector2(360,500)*k)*.5,Vector2(360,500)*k)
			var depth:=clampf(cr.size.x*.065,6.0,16.0)
			for n in 2:
				# Original folded paper angles only on opposing corners, never over title or portrait.
				var p:=cr.position if n==0 else cr.end
				var signum:=1.0 if n==0 else -1.0
				var a:=p+Vector2(-2,-2)*signum
				var b:=p+Vector2(depth,-2)*signum
				var c:=p+Vector2(-2,depth)*signum
				_poly([a,b,c],Color("b99f6e"))
				_poly([a,a.lerp(b,.74),a.lerp(c,.74)],Color("eee1bb"))
				_line(b,c,Color("806741"),1.0)
				_line(a.lerp(b,.70),a.lerp(c,.70),Color("cbb181"))
		Surface.TAB:
			# A small punched eyelet and real stitch holes, not additional hit areas.
			var ink:=Color("f3e6b4") if selected else Color("9e795c")
			if tab_rail:
				draw_circle(Vector2(w-9,h*.5),2.6,Color("6a5037"),true,-1,true)
				draw_arc(Vector2(w-9,h*.5),2.8,0,TAU,12,ink,1.2,true)
				for x in range(7,maxi(7,int(w)-10),6):
					_line(Vector2(x,h-4),Vector2(x+2,h-4),Color(ink,.62))
			else:
				for x in range(6,maxi(6,int(w)-5),7):
					_line(Vector2(x,h-3.5),Vector2(x+2,h-3.5),Color(ink,.70))
		Surface.MAT:
			draw_rect(r,Color("294237"))
			draw_rect(r.grow(-3),Color("967f57"),false,1)
			draw_rect(r.grow(-7),Color("b3a081"),false,1)
			for j in [0,1]:
				var p:=Vector2(13,h-12) if j==0 else Vector2(w-13,28)
				_sprig(p,1.0,j==1)
		Surface.FLOURISH:
			_sprig(Vector2(7,h-3),clampf(minf(w/34.0,h/20.0),.65,2.2))
			var y:=h*.58
			_line(Vector2(w*.55,y),Vector2(w-1,y),Color(tint,.42))
		Surface.TURN:
			# The uniform drives a single quad. When idle, the copy and quad are hidden.
			if _freeze!=null:draw_texture_rect(_freeze,r,false)
