extends RefCounted
## Board-space, model-clocked telegraph, projectile and status. Rebuilt from a
## restored battle; no effect state, textures or tweens enter the save.
const Ember=preload("res://scripts/garden_guard/s7_chestnut_slinger.gd")
const INK := Color("7e382a")
const CRUST := Color("bc542e")
const GLOW := Color("ffb454")
const CREAM := Color("fff2dc")

static func heat(layer: Node2D,p: Vector2,scale_factor: float=1.0) -> void:
	var tea := PackedVector2Array()
	for point in [Vector2(-6,3),Vector2(-5,-1),Vector2(-2,-5),Vector2(2,-8),Vector2(2,-3),Vector2(5,-5),Vector2(7,1),Vector2(5,5),Vector2(0,7),Vector2(-5,5)]:
		tea.append(p+point*scale_factor)
	layer.draw_colored_polygon(tea,INK)
	layer.draw_circle(p+Vector2(0,2)*scale_factor,4.5*scale_factor,CRUST,true,-1.0,true)
	layer.draw_circle(p+Vector2(-.5,1)*scale_factor,2.8*scale_factor,GLOW,true,-1.0,true)
	layer.draw_circle(p+Vector2(-1.2,.3)*scale_factor,1.2*scale_factor,CREAM,true,-1.0,true)

static func caption(layer: Node2D,font: Font,p: Vector2,label: String) -> void:
	layer.draw_string_outline(font,p,label,HORIZONTAL_ALIGNMENT_LEFT,-1,15,4,CREAM)
	layer.draw_string(font,p,label,HORIZONTAL_ALIGNMENT_LEFT,-1,15,INK)

static func paint(layer: Node2D,m: RefCounted,wave_entries: Array,font: Font,reduced: bool,compact_cues: Dictionary={}) -> void:
	var b: Dictionary=m.state.battle
	if b.phase not in ["prep","battle"]:
		return
	var hinted := {}
	for entry in wave_entries:
		var time_left: int=entry.at_tick-b.tick
		if b.phase=="battle" and (time_left<0 or time_left>110):
			continue
		if hinted.has(entry.lane):
			continue
		hinted[entry.lane]=true
		var a: Vector2=m.enemy_position({"lane":entry.lane,"distance":0.0})
		var p:=Vector2(clampf(a.x+16.0,28.0,845.0),clampf(a.y-35.0,45.0,507.0))
		heat(layer,p)
		caption(layer,font,p+Vector2(14,4),"烤栗鼠来袭" if b.phase=="prep" else "烤栗鼠 %.1f 秒" % (time_left*.05))
	if b.phase!="battle":
		return
	for e in b.enemies:
		if e.actor!=Ember.ID or e.hp<=0 or e.get("ember_at",-1)<b.tick or compact_cues.has(e.id):
			continue
		var g:=Ember.guard(b,e.ember_mark)
		if g.is_empty():
			continue
		var source: Vector2=m.enemy_position(e)+Vector2(0,-30)
		var dest: Vector2=m.pad_position(g.pad)+Vector2(0,-20)
		var progress:=clampf(1.0-float(e.ember_at-b.tick)/Ember.WINDUP,0,1)
		layer.draw_dashed_line(source,dest,Color(CRUST,.57),2,7)
		var warning_mid:=dest+Vector2(22,-18)
		heat(layer,warning_mid,0.8)
		layer.draw_line(warning_mid+Vector2(-10,10),warning_mid+Vector2(10,10),CREAM,3.4,true)
		layer.draw_line(warning_mid+Vector2(-10,10),warning_mid+Vector2(-10+20*progress,10),CRUST,1.9,true)
	for shot in b.get("ember_shots",[]):
		var g:=Ember.guard(b,shot.to)
		if g.is_empty():
			continue
		var source:=Vector2(shot.xy[0],shot.xy[1])-Vector2(0,32)
		var dest: Vector2=m.pad_position(g.pad)-Vector2(0,16)
		var progress:=clampf(1.0-float(shot.land-b.tick)/Ember.FLIGHT,0,1)
		var lift:=70.0 if not reduced else 32.0
		var point:=source.lerp(dest,progress)-Vector2(0,lift*progress*(1.0-progress))
		if not reduced and progress>0.1:
			var tail:=maxf(0.0,progress-.28)
			var back:=source.lerp(dest,tail)-Vector2(0,lift*tail*(1.0-tail))
			layer.draw_line(back,point,Color(CRUST,.48),3.2,true)
			layer.draw_line(back.lerp(point,.55),point,GLOW,1.6,true)
		heat(layer,point,1.02)
	for g in b.guardians:
		var left: int=g.get("ember_until",-1)-b.tick
		if left<0 or g.hp<=0:
			continue
		var p: Vector2=m.pad_position(g.pad)+Vector2(25,-23)
		var pip_total:=clampi(ceili(float(left+1)/Ember.PERIOD),1,3)
		heat(layer,p,.71)
		for i in 3:
			var pip:=p+Vector2(9+i*5,1)
			layer.draw_circle(pip,2.4,INK,true,-1.0,true)
			if i<pip_total:
				layer.draw_circle(pip,1.5,GLOW,true,-1.0,true)
