extends Node2D
## Generated M13 runtime projection; source of truth: tests/m67_threat.gd
var view
func _process(_delta:float)->void:
	queue_redraw()

func _draw()->void:
	if not is_instance_valid(view) or view.app.modal_open:return
	var m=view.app.model
	var b:Dictionary=m.state.battle
	if b.phase!="battle":return
	for e in b.enemies:
		if not e.has("boss"):continue
		var w:Dictionary=e.boss.get("warning",{})
		var p:Vector2=m.enemy_position(e)
		if e.boss.get("ward",0)>b.tick:draw_arc(p,36,0,TAU,36,Color("75eee9"),4,true)
		if w.is_empty():return
		var at:Vector2=w.at
		var color:=Color("ed6634")
		var kind:String=m.m67_slot.boss_pattern[0]
		if kind=="cross":
			for dir in [Vector2.RIGHT,Vector2.DOWN]:
				draw_line(at-dir*1000,at+dir*1000,Color(color,.19),52)
				draw_line(at-dir*1000,at+dir*1000,color,2)
		elif w.radius>0:
			if kind=="ring":draw_arc(at,84,0,TAU,64,color,2,true)
			else:draw_circle(at,w.radius,Color(color,.10))
			draw_arc(at,w.radius,0,TAU,64,color,3,true)
		var base:=Vector2(clampf(p.x-100,4,view.board.size.x-204),clampf(p.y-96,6,view.board.size.y-36))
		draw_rect(Rect2(base,Vector2(200,29)),Color("562838"))
		draw_rect(Rect2(base+Vector2(0,26),Vector2(5*clampi(w.until-b.tick,0,40),3)),Color("ffd378"))
		draw_string(view.app.ui_theme.default_font,base+Vector2(0,19),w.text,HORIZONTAL_ALIGNMENT_CENTER,200,15,Color.WHITE)
