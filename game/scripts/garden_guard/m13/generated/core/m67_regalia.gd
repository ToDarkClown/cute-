extends Node2D
## Generated M13 runtime projection; source of truth: tests/m67_regalia.gd
# One attachment per paid guardian, independent of animation frame and facing.
const WARM=preload("res://scripts/garden_guard/m13/generated/core/rework_ui_marks.gd").WARM
var stage:=0
var branch:=""
var gold:=false
var accent:Color
var edge:=Color("533747")
var age:=1.0

static func equip(actor,route:String,tier:int,flash:bool)->void:
	var badge=actor.get_node_or_null("EvolutionMantle")
	if badge==null:
		if tier<1:return
		badge=new()
		badge.name="EvolutionMantle"
		actor.add_child(badge)
	if badge.stage==tier and badge.branch==route:return
	badge.stage=tier
	badge.branch=route
	badge.gold=route in WARM
	badge.accent=Color("ff983e") if badge.gold else Color("25c8cc")
	badge.age=0.0 if flash else 1.0
	badge.set_process(flash)
	badge.visible=tier>0
	badge.queue_redraw()
	actor.sprite.self_modulate=Color.WHITE.lerp(Color("ffb66a") if badge.gold else Color("74e6ff"),tier*.22)

func _process(dt:float)->void:
	age+=dt
	queue_redraw()
	if age>.64:set_process(false)

func jewel(points:PackedVector2Array,fill:Color)->void:
	draw_colored_polygon(points,fill)
	points.append(points[0])
	draw_polyline(points,edge,1.6,true)

func _draw()->void:
	var height:float={"deepseek":59,"bigmouth":47,"healer":53,"longneck":57,"mushroom":48,"fog":44,"bell":56,"claude":47}.get(get_parent().actor,48)
	var y:=-height-(4. if stage==2 else 0.)
	var core:=Color("fff1a4") if gold else Color("dbfffc")
	for sign_x in [-1,1]:
		draw_set_transform(Vector2(0,y),0,Vector2(sign_x,1))
		if gold:
			jewel([Vector2(0,5),Vector2(0,-9),Vector2(6,-2),Vector2(13,-7),Vector2(10,5)],accent)
		else:
			jewel([Vector2(0,4),Vector2(6,-6),Vector2(16,-8),Vector2(12,0),Vector2(6,5)],accent)
			draw_line(Vector2(5,1),Vector2(12,-4),core,2,true)
		if stage==2:
			draw_set_transform(Vector2(0,-38),0,Vector2(sign_x,1))
			jewel([Vector2(12,19),Vector2(24,12),Vector2(22,21),Vector2(18,24),Vector2(22,25),Vector2(15,30)],accent)
			draw_line(Vector2(16,22),Vector2(21,17),core,2,true)
	draw_set_transform(Vector2(0,y),0,Vector2.ONE)
	jewel([Vector2(0,-6),Vector2(5,0),Vector2(0,6),Vector2(-5,0)],core)
	draw_circle(Vector2.ZERO,2.3,Color("e05032") if gold else Color("315ca2"))
	if age<.64:
		var t:=age/.64
		draw_arc(Vector2(0,18),12+24*t,0,TAU,32,Color(accent,1-t),3,true)
		for i in 8:
			draw_circle(Vector2(0,18)+Vector2.RIGHT.rotated(i*PI/4)*(17+t*28),3*(1-t),core)
