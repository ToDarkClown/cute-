extends Control
## Generated M13 runtime projection; source of truth: tests/rework_evolution_vignette.gd
## A small illuminated field-guide vignette, decorative only. The battle's real
## SpriteFrames provide each portrait. One finite entrance, no continuously running FX.
const MOTION := .58
const THEMES := {
	"bigmouth":["ad694e","f4dbbf"], "healer":["47765a","dce9c9"],
	"longneck":["a37b43","f3e6bd"], "mushroom":["906584","f1d9dc"],
	"bell":["9f7950","f5e4bd"], "fog":["5e8091","ddebed"],
	"deepseek":["996347","f5dcc1"], "claude":["7377a0","e6e0ec"],
}
var accent:=Color("68845a")
var paper:=Color("e6ecd4")
var clip:SpriteFrames
var action:StringName=&"attack"
var fallback:Texture2D
var elapsed:=MOTION
var slot:=0
var m10_body:=false
var body_picture:Texture2D
var body_source:StringName
var body_rect:=Rect2()
static var m10_cache:Dictionary={}

# This is an in-memory projection: no original PNG, SpriteFrames, clip,
# or historical asset registration is changed.
static func clean_body(source:Texture2D,actor:String)->Texture2D:
	if source==null:return null
	if m10_cache.has(actor):return m10_cache[actor]
	var pixels:=source.get_image()
	if pixels==null or pixels.is_empty():return source
	var used:=pixels.get_used_rect()
	if not used.has_area():return null
	var cropped:=pixels.get_region(used.grow(2).intersection(Rect2i(Vector2i.ZERO,pixels.get_size())))
	var body:=ImageTexture.create_from_image(cropped)
	m10_cache[actor]=body
	return body


func configure(art,actor:String,index:int,animate:bool,m10:bool=false)->void:
	m10_body=m10
	clip_contents=m10
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size.y=104
	size_flags_horizontal=SIZE_EXPAND_FILL
	var tint:Array=THEMES.get(actor,["68845a","e6ecd4"])
	accent=Color(tint[0]);paper=Color(tint[1])
	slot=index
	clip=art.battle_frames(actor)
	fallback=art.card_portrait(actor)
	var preferred:StringName={"healer":&"heal","fog":&"aura","bell":&"celebrate","claude":&"skill","deepseek":&"skill"}.get(actor,&"attack")
	if m10:
		# Fog aura is the square skill effect, not the cloud. The cat idle
		# portrait holds an obsolete paper-box prop; reviewed move[0] shows
		# the same base body without that prop.
		body_source=&"move" if actor=="claude" else &"idle"
		if clip and clip.has_animation(body_source) and clip.get_frame_count(body_source)>0:
			body_picture=clean_body(clip.get_frame_texture(body_source,0),actor)
		elif actor=="claude":
			var life=art.life_frames(actor)
			if life!=null and life.has_animation(&"celebrate"):body_picture=clean_body(life.get_frame_texture(&"celebrate",0),actor)
		else:body_picture=clean_body(fallback,actor)
		action=body_source
		set_meta("m10_body_actor",actor)
		if body_picture!=null and body_picture.get_size().x>0 and body_picture.get_size().y>0:
			set_meta("m10_body_dimensions",body_picture.get_size())
	else:
		if clip and clip.has_animation(preferred):action=preferred
	elapsed=0.0 if animate else MOTION
	set_process(animate)
	resized.connect(queue_redraw)

func _process(delta:float)->void:
	elapsed=minf(MOTION,elapsed+delta)
	queue_redraw()
	if elapsed>=MOTION:set_process(false)

func leaf(at:Vector2,dir:Vector2,tint:Color)->void:
	var side:=dir.orthogonal().normalized()*dir.length()*.24
	var mid:=at+dir*.47
	draw_colored_polygon(PackedVector2Array([at,mid+side,at+dir,mid-side]),tint)

func diamond(at:Vector2,r:float,tint:Color)->void:
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,-r),at+Vector2(r*.51,0),at+Vector2(0,r),at+Vector2(-r*.51,0)]),tint)

func _draw()->void:
	if size.x<5.0:return
	var box:=Rect2(Vector2.ZERO,size)
	draw_rect(box,paper)
	var c:=Vector2(size.x*.5,size.y*.53)
	var ivory:=Color("fff5d8")
	# Tonal hill silhouettes and fine double keylines suggest a printed seed packet.
	for i in 2:
		var base:=size.y*(.94 if i==0 else .99)
		var poly:=PackedVector2Array([Vector2(0,size.y)])
		for j in 17:
			var t:=j/16.0
			var ridge:=sin(t*PI*2.0+slot*.63+float(i)*2.1)*6+sin(t*PI*3)*3
			poly.append(Vector2(size.x*t,base+ridge-8))
		poly.append(Vector2(size.x,size.y))
		draw_colored_polygon(poly,accent.lerp(paper,.82 if i==0 else .70))
	var progress:=clampf(elapsed/MOTION,0,1)
	var eased:=1.0-pow(1.0-progress,3.0)
	var seal_radius:=minf(44.0,size.y*.42)
	draw_circle(c,seal_radius+4,Color(ivory,.62),true,-1,true)
	draw_arc(c,seal_radius+3,PI*.99,TAU*1.04,58,Color(accent,.30),1,true)
	draw_circle(c,seal_radius,Color(ivory,.74),true,-1,true)
	for side:int in [-1,1]:
		var stem:=c+Vector2(side*(seal_radius+7),21)
		var end:=stem+Vector2(side*23,-30)
		draw_line(stem,end,Color(accent,.48),1.2,true)
		for i in 3:
			var p:=stem.lerp(end,float(i)*.27+.15)
			leaf(p,Vector2(side*(10.0+i),-3.0),Color(accent,.42))
			leaf(p,Vector2(side*-3.0,-8.0),Color(accent,.40))
		var star:=c+Vector2(side*(seal_radius+31+5*eased),-12-8*eased)
		diamond(star,4.5+1.2*sin(progress*PI),accent.lightened(.12))
		diamond(star+Vector2(side*9,11),2,ivory)
	if m10_body:
		# Scale the full body into the printed seal. Only the finite entrance
		# moves: no pure skill/effect frame or stale attack prop may appear.
		if body_picture!=null:
			var dims:=body_picture.get_size()
			dims*=minf(minf(83.0,size.y-14.0)/maxf(dims.y,1.0),maxf(1.0,size.x-16.0)/maxf(dims.x,1.0))
			var lift:=sin(progress*PI)*2.5
			body_rect=Rect2(c-dims*.5+Vector2(0,-lift-2),dims)
			if get_meta("m10_body_actor","")=="fog":
				for i in 3:
					var at:=c+Vector2((i-1)*15,29+float(i%2)*5)
					draw_line(at,at+Vector2(-2,5),Color(accent,.54),1.3,true)
			draw_texture_rect(body_picture,body_rect,false)
		draw_line(Vector2(0,1),Vector2(size.x,1),Color(accent,.36),1)
		draw_line(Vector2(0,size.y-1),Vector2(size.x,size.y-1),Color(accent,.46),1)
		return
	var pic:=fallback
	if clip and clip.has_animation(action):
		var count:=clip.get_frame_count(action)
		if count>0:
			var hold:=clampi(roundi((count-1)*.55),0,count-1)
			var at:=clampi(floori(progress*count*1.3),0,count-1) if progress<.82 else hold
			pic=clip.get_frame_texture(action,at)
	if pic:
		var lift:=sin(progress*PI)*3.0
		var side_len:=minf(size.y*1.08,size.x*.70)
		var dims:=pic.get_size()
		dims*=side_len/maxf(dims.x,dims.y)
		draw_texture_rect(pic,Rect2(c-dims*.5+Vector2(0,-lift-1),dims),false)
	draw_line(Vector2(0,1),Vector2(size.x,1),Color(accent,.36),1)
	draw_line(Vector2(0,size.y-1),Vector2(size.x,size.y-1),Color(accent,.46),1)

