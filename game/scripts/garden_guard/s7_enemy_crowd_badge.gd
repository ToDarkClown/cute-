extends Node2D
## A secondary readout, not a substitute for drawing or hit-testing enemies.
var font: Font
var boxes: Array = []
var style := StyleBoxFlat.new()

func _init() -> void:
	style.bg_color=Color("fff3d9f2")
	style.border_color=Color("987b59")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.shadow_size=1
	style.shadow_color=Color("49332555")

func update(groups: Array, actors: Array, nodes: Dictionary) -> void:
	if groups.is_empty():
		if not boxes.is_empty():boxes=[];queue_redraw()
		return
	var blocked: Array[Rect2]=[]
	for a in actors:
		var v=nodes.get(a.id)
		if not is_instance_valid(v) or not v.visible or a.get("burrow_state","")=="underground":continue
		var p: Vector2=v.position
		blocked.append(Rect2(p+Vector2(-79,-139),Vector2(158,156)) if a.has("boss") else Rect2(p+Vector2(-26,-84),Vector2(52,99)))
	var bounds := Rect2(7,12,800,515) # leave the goal/health HUD at right clear
	var fresh: Array=[]
	for g in groups:
		var centre: Vector2=g.p
		for shift: Vector2 in [Vector2(-60,1),Vector2(60,1),Vector2(-55,-26),Vector2(55,-26),Vector2(0,30),Vector2(-53,28),Vector2(53,28),Vector2(0,47),Vector2(-13,54),Vector2(13,54),Vector2(-93,-29),Vector2(93,-29)]:
			var rect:=Rect2((centre+shift-Vector2(19,9)).round(),Vector2(38,18))
			if not bounds.encloses(rect):continue
			var clear:=true
			for obstacle in blocked:
				if rect.grow(2).intersects(obstacle):
					clear=false;break
			if not clear:continue
			fresh.append({"rect":rect,"text":str(g.n)+"只","dir":(-shift).normalized()})
			blocked.append(rect)
			break
	if boxes!=fresh:
		boxes=fresh;queue_redraw()

func _draw() -> void:
	if font==null:return
	for box: Dictionary in boxes:
		var rect: Rect2=box.rect
		var dir: Vector2=box.dir
		var horizontal:=absf(dir.x)>absf(dir.y)
		var edge:=rect.get_center()+(Vector2(signf(dir.x)*18.,0.) if horizontal else Vector2(0.,signf(dir.y)*8.))
		var side:=Vector2(0.,3.) if horizontal else Vector2(3.,0.)
		draw_colored_polygon(PackedVector2Array([edge+side,edge+dir*6.,edge-side]),Color("987b59"))
		draw_style_box(style,rect)
		var size := 12
		var width:=font.get_string_size(box.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var baseline:=rect.get_center().y+(font.get_ascent(size)-font.get_descent(size))*.5
		draw_string(font,Vector2(roundf(rect.get_center().x-width*.5),roundf(baseline)),box.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color("604529"))
