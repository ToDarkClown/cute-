extends Control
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

func configure(art,actor:String,index:int,animate:bool)->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size.y=104
	size_flags_horizontal=SIZE_EXPAND_FILL
	var tint:Array=THEMES.get(actor,["68845a","e6ecd4"])
	accent=Color(tint[0]);paper=Color(tint[1])
	slot=index
	clip=art.battle_frames(actor)
	fallback=art.card_portrait(actor)
	var preferred:StringName={"healer":&"heal","fog":&"aura","bell":&"celebrate","claude":&"skill","deepseek":&"skill"}.get(actor,&"attack")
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

