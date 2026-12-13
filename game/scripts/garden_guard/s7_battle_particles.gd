extends RefCounted
## Small combat accents, drawn in the existing effect layer. All clocks belong
## to the caller so paused, reduced-motion and accelerated play share one path.

static func glint(c: CanvasItem, at: Vector2, r: float, ink: Color, alpha: float) -> void:
	if r < .4 or alpha <= .01: return
	var rays := PackedVector2Array()
	for i in 8:
		var reach := r * (.34 if i % 2 else 1.0)
		rays.append(at + Vector2.from_angle(i * PI / 4) * reach * Vector2(.78,1.12))
	c.draw_circle(at, r * 1.28, Color(ink, alpha * .17), true,-1,true)
	c.draw_colored_polygon(rays, Color(ink,alpha))
	c.draw_circle(at, r * .3, Color("fffde6",alpha),true,-1,true)

static func note(c: CanvasItem, at: Vector2, tint: Color, alpha: float, fallen: bool) -> void:
	c.draw_set_transform(at, -.38 if fallen else .18, Vector2.ONE)
	var ink := Color("613e60" if fallen else "8e5423", alpha)
	var flag := PackedVector2Array([Vector2(2,1),Vector2(2,-9),Vector2(6,-7),Vector2(7,-4)])
	c.draw_polyline(flag, ink, 3.6, true)
	c.draw_polyline(flag, Color(tint,alpha), 1.8, true)
	c.draw_circle(Vector2.ZERO, 3.9, ink, true,-1,true)
	c.draw_circle(Vector2.ZERO, 2.6, Color(tint,alpha),true,-1,true)
	c.draw_circle(Vector2(-1,-1), 1, Color("fffbd9",alpha),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)

static func bubble(c: CanvasItem, at: Vector2, radius: float, alpha: float) -> void:
	c.draw_circle(at,radius,Color("ffdf80",.10 * alpha),true,-1,true)
	c.draw_circle(at,radius,Color("b57a32",.73 * alpha),false,3.3,true)
	c.draw_circle(at,radius,Color("fff3ba",alpha),false,1.7,true)
	c.draw_arc(at,radius - 2.5,.32,1.83,19,Color("ffc353",.55 * alpha),3.2,true)
	c.draw_arc(at,radius - 4,-2.69,-2.03,14,Color("fffef1",alpha),3.2,true)
	c.draw_circle(at + Vector2.from_angle(-1.82) * (radius - 4),1.7,Color("ffffff",alpha),true,-1,true)

static func crystal(c: CanvasItem, base: Vector2, axis: Vector2, alpha: float) -> void:
	var width := axis.orthogonal() * .26
	var tip := base + axis
	var a := base + width + axis * .65
	var b := base - width + axis * .65
	var outline := PackedVector2Array([base - width * .7,base + width * .7,a,tip,b,base - width * .7])
	c.draw_colored_polygon(outline,Color("a4ebff",alpha * .87))
	c.draw_colored_polygon(PackedVector2Array([base,tip,b,outline[0]]),Color("579cd3",alpha * .76))
	c.draw_colored_polygon(PackedVector2Array([a,tip,b,base + axis * .52]),Color("edfcff",alpha))
	c.draw_polyline(outline,Color("377f9e",alpha),2.2,true)
	c.draw_polyline(outline,Color("d8faff",alpha),1.05,true)
	c.draw_line(base,base + axis * .52,Color("ffffff",alpha),1.1,true)

static func status(c: CanvasItem, active: Array[String], t: float, ground: float) -> void:
	var foot := Vector2(0,ground)
	if "shield" in active:
		var center := foot - Vector2(0,29)
		bubble(c,center,37,.95)
		glint(c,center + Vector2(29,-22),4 + sin(t * 4),Color("ffcf4d"),1)
	if "frozen" in active:
		c.draw_set_transform(foot,0,Vector2(1,.24))
		c.draw_circle(Vector2.ZERO,30,Color("b1efff",.53),true,-1,true)
		c.draw_arc(Vector2.ZERO,30,0,PI,22,Color("589ec0",.84),3,true)
		c.draw_set_transform(Vector2.ZERO)
		for side in [-1,1]:
			var edge := foot + Vector2(side * 18, 2)
			crystal(c,edge,Vector2(side * 4,-21 - side * 4),1)
			crystal(c,edge + Vector2(side * 5,1),Vector2(side * 9,-12),.95)
			crystal(c,edge - Vector2(side * 4,-2),Vector2(-side * 3,-10),.92)
		glint(c,foot + Vector2(25,-21),4,Color("fffdf1"),1)
	for kind in ["attack_up","attack_down"]:
		if kind not in active: continue
		var boost: bool = kind == "attack_up"
		for i in 2:
			var u := fposmod(t * .8 + i * .5 + .24,1.0)
			var side := 1 if i == 0 else -1
			var at := foot + Vector2(side * (29 + sin(u * PI) * 3), -12 - (u if boost else 1-u) * 29)
			var opacity := sin(u * PI)
			if boost:
				glint(c,at,5.5,Color("ffb22c"),opacity)
			else:
				c.draw_arc(at,3,.1,PI-.1,9,Color("783d66",opacity),2.8,true)
				c.draw_arc(at,3,.1,PI-.1,9,Color("f2adcb",opacity),1.2,true)

static func release(c: CanvasItem, style: String, at: Vector2, t: float, alpha: float) -> void:
	if style == "thaw":
		for i in 6:
			var side := -1 if i % 2 else 1
			var origin := at + Vector2(side * (18 + t * (12 + 5 * i)), -6 - sin(t * PI) * (8 + i * 2))
			crystal(c,origin,Vector2.from_angle(i * 2.1 + t * 4) * (8 - t * 4),alpha)
	else:
		var radius := 35 + 19 * t
		c.draw_circle(at,radius,Color("ffe491",alpha * .14),true,-1,true)
		for side in [-1,1]:
			var angle := 0.0 if side == 1 else PI
			c.draw_arc(at,radius,angle-.82,angle+.82,22,Color("ffbe4a",alpha),4,true)
			c.draw_arc(at,radius,angle-.82,angle+.82,22,Color("fffce2",alpha),2,true)
			glint(c,at + Vector2(side * radius,-6),7 - t * 3,Color("ffcb49"),alpha)

static func transfer(c: CanvasItem, burst: Dictionary, t: float, alpha: float) -> void:
	var style: String = burst.style
	var start: Vector2 = burst.point - Vector2(0,29)
	var u := minf(t * 1.85,1)
	if style == "shield" and burst.targets.is_empty():
		c.draw_arc(start,23 + 16 * u,-2.8,-.34,26,Color("fff7c9",alpha),2,true)
	for target in burst.targets:
		var end := Vector2(target[0],target[1]-29)
		var side := 1 if end.x < start.x else -1
		end.x += side * 28
		var head := start.lerp(end,u) - Vector2(0, sin(PI * u) * 22)
		# Keep the link local to the travelling note instead of drawing a web
		# across the board when the bell reaches several guards at once.
		if u < 1.0:
			var trail := Color("ffc452" if style in ["attack_up","shield"] else "a0e7ff" if style == "frozen" else "ce88ba")
			for i in range(1,4):
				var lag := maxf(0,u - i * .06)
				var mote := start.lerp(end,lag) - Vector2(0,sin(PI * lag) * 22)
				c.draw_circle(mote,3.2 - i * .56,Color(trail,alpha * (.9 - i * .18)),true,-1,true)
		if style == "frozen":
			crystal(c,head,Vector2(-side * 7,-10),alpha)
			glint(c,head + Vector2(side * 8,-4),4,Color("a2faff"),alpha)
		elif style == "shield":
			bubble(c,head,9,alpha)
		else:
			var down := style == "attack_down"
			note(c,head + Vector2(0,(1 if down else -1) * maxf(0,t-.54) * 27),
				Color("efa6d0" if down else "ffda66"),alpha,down)
