extends TextureRect
## Generated M13 runtime projection; source of truth: tests/campaign_codex/vignette.gd
## Backdrop is drawn before the child portrait. No game objects or timers.
func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0,0,w,h), Color("d6e6d8"))
	draw_circle(Vector2(w*.76,h*.24), 17, Color("fff2ba"), true, -1, true)
	for p in [Vector2(33,34), Vector2(w-38,58)]:
		for dot in [Vector2(-11,3),Vector2(0,-2),Vector2(10,3)]:
			draw_circle(p+dot, 8, Color("fff9e3"), true, -1, true)
	for layer in 2:
		var ridge := PackedVector2Array()
		for i in 37:
			var t := float(i)/36
			ridge.append(Vector2(w*t,h*(.69+.12*layer+.07*sin(t*4.5+layer*3))))
		draw_polyline(ridge,Color("74925c"),3,true)
		ridge.append(Vector2(w,h))
		ridge.append(Vector2(0,h))
		draw_colored_polygon(ridge,Color("a4b979") if layer == 0 else Color("d6de99"))
	for x in [13, 26, w-23, w-11]:
		var foot := Vector2(x,h-12+4*sin(x))
		draw_line(foot,foot+Vector2(-3,-9),Color("789252"),2,true)
		draw_line(foot,foot+Vector2(4,-6),Color("789252"),2,true)
		draw_circle(foot+Vector2(-3,-10),3,Color("fff9dc"),true,-1,true)

