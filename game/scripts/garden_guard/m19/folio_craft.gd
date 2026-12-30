extends Control
## Surface-only layers for the field album. Native buttons, card faces, focus and reads
## are separate. No CanvasLayer, per-frame drawing, saving or collection authority here.
enum Surface { DESK, POCKET, CREASE, RULE, GAUGE, TAB, MAT, FLOURISH, TURN }
var kind:=Surface.RULE
var tint:=Color("917552")
var ratio:=0.0
var selected:=false
var tab_rail:=false
var turn_amount:=0.0:
	set(v):
		turn_amount=v
		queue_redraw()

func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	resized.connect(queue_redraw)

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
			# Only a brief curl at the free paper corner; no duplicate content, wallet or button hitbox.
			if turn_amount<=.005:return
			var edge:=clampf(minf(w,h)*.14,18,68)*turn_amount
			var p:=Vector2(w*.956,h*.939)
			var a:=p-Vector2(edge,0)
			var b:=p-Vector2(0,edge*.70)
			_poly([a+Vector2(1,2),b+Vector2(1,2),p+Vector2(1,2)],Color(.27,.23,.15,turn_amount*.24))
			_poly([a,b,p],Color(.93,.86,.69,turn_amount*.90))
			_line(a,b,Color(.48,.40,.28,turn_amount*.68),1.1)
