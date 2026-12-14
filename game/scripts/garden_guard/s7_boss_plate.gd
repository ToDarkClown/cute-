extends RefCounted
## Non-interactive boss plate. Raw state and telegraph are independent:
## the next attack is never inferred from the number of previous collisions.
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")

static var board := Kit.paper(Color("fff5d9"),Color("745133"),11,1,2)
static var inlay := Kit.paper(Color("fff9e8"),Color("ddc395"),9,1)
static var trough := Kit.paper(Color("613c36"),Color("ad8056"),6,1)
static var health := Kit.borderless(Color("bd4140"),4)
static var health_bright := Kit.borderless(Color("f16a50"),3)
static var late_health := Kit.borderless(Color("b43246"),4)
static var late_bright := Kit.borderless(Color("e8545b"),3)
static var stage_one := Kit.borderless(Color("38654f"),7)
static var stage_two := Kit.borderless(Color("98472f"),7)
static var calm := Kit.paper(Color("204e4a"),Color("e4d5a5"),10,1,1)
static var rush := Kit.paper(Color("843e2c"),Color("ffda98"),10,1,1)
static var stun := Kit.paper(Color("48436c"),Color("dfdcff"),10,1,1)
static var warning_chip := Kit.paper(Color("ffdf99"),Color("86422a"),10,1,1)

static func size_for(large: bool) -> Vector2:
	return Vector2(186,70) if large else Vector2(164,61)

static func telegraph(battle: Dictionary, enemy: Dictionary) -> String:
	if enemy.is_empty(): return ""
	var boss: Dictionary = enemy.boss
	var remaining: int = boss.warning_until - battle.tick
	if remaining < 0: return ""
	var name: String = {"shell":"即将张壳","charge":"冲锋蓄力","summon":"召集援兵"}.get(boss.skill,"")
	if boss.skill == "summon" and boss.has("break_ready"):
		var pressure := Mechanics.pressure_skill(boss, Mechanics.boss_spec(battle.mechanics.boss))
		if not pressure.is_empty(): name = pressure
	if boss.get("skill_phase",boss.phase) == 2:
		var spec := Mechanics.boss_spec(battle.mechanics.boss)
		if spec.has("shell_burst"): name = "术式反击"
		if spec.has("frost_ticks"): name = "霜冻蓄力"
	return "%s %.1f 秒" % [name,remaining * .05] if not name.is_empty() else ""

static func latest(battle: Dictionary, id: String) -> String:
	var rows: Array = battle.get("report",{}).get("mechanics",[])
	for i in range(rows.size()-1,-1,-1):
		var row: Dictionary = rows[i]
		if row.wave != battle.wave + 1 or battle.tick - row.tick >= 24: break
		if row.get("boss","") != id or row.tick > battle.tick: continue
		# A fresh cast or warning supersedes older feedback, even on the
		# same tick. An actual hit is recorded after its cast.
		if row.kind in ["boss_warning","boss_cast"]: break
		if row.kind == "boss_frost_hit":
			# The freeze is applied after movement. It can accompany either
			# outcome, even if the last charging step has already expired.
			for j in range(i-1,-1,-1):
				var previous: Dictionary = rows[j]
				if previous.tick != row.tick or previous.wave != row.wave: break
				if previous.kind == "boss_breakthrough" and previous.guard == row.guard: return previous.kind
		if row.kind in ["boss_intercepted","boss_breakthrough","boss_interrupt","boss_frost_hit","boss_shell_burst","boss_summon"]:
			return row.kind
	return ""

static func state(battle: Dictionary, enemy: Dictionary) -> String:
	if enemy.is_empty(): return ""
	var boss: Dictionary = enemy.boss
	var active: bool = boss.active_until > battle.tick
	var event := latest(battle,boss.id)
	if event == "boss_interrupt": return "被打断"
	if active and boss.get("piercing",false): return "破阵"
	if event == "boss_frost_hit": return "被拦截 · 霜冻"
	if event == "boss_shell_burst": return "术式反击"
	if enemy.get("target",-1) >= 0:
		for g in battle.get("guardians",[]):
			if g.id == enemy.target and g.actor == "bigmouth" and g.hp > 0:
				return "被拦截"
	if event == "boss_intercepted": return "被拦截"
	if event == "boss_breakthrough": return "破阵"
	if boss.warning_until >= battle.tick: return ""
	match boss.skill:
		"charge":
			return "冲锋中" if active else ""
		"shell":
			return "张壳 %.1f 秒" % ((boss.active_until - battle.tick) * .05) if active else "收壳防御"
		"summon":
			if event == "boss_summon": return "援兵抵达"
			if boss.summoned > 0 and boss.summoned >= Mechanics.boss_spec(battle.mechanics.boss).budget:
				return "援军耗尽"
	return ""

static func text_center(canvas: CanvasItem, font: Font, rect: Rect2, text: String, size: int, ink: Color) -> void:
	# draw_string wants a baseline, not a vertical centre. Account for both
	# ascent and descent of the actual theme typeface, including large text.
	var dy := (font.get_ascent(size) - font.get_descent(size)) * .5
	var start := Vector2(rect.position.x,rect.get_center().y+dy).round()
	canvas.draw_string(font,start,text,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,size,ink)

static func seed_seal(canvas: CanvasItem, center: Vector2, scale: float) -> void:
	canvas.draw_circle(center,9.1*scale,Color("94643b"),true,-1,true)
	canvas.draw_circle(center,8.1*scale,Color("f8d798"),true,-1,true)
	canvas.draw_circle(center,6.8*scale,Color("386453"),true,-1,true)
	for side in [-1.0,1.0]:
		var start := center + Vector2(0,1.0)*scale
		var tip := center+Vector2(side*4.3,-3.0-side)*scale
		var middle := start.lerp(tip,.5)
		var n := start.direction_to(tip).orthogonal()*scale
		canvas.draw_colored_polygon(PackedVector2Array([start,middle+n*2.3,tip,middle-n*1.9]),Color("e6f5a9") if side>0 else Color("b3d790"))
	canvas.draw_line(center,center+Vector2(0,3.9*scale),Color("e8f2c3"),1.4*scale,true)

static func symbol(canvas: CanvasItem, at: Vector2, label: String, ink: Color) -> void:
	if label.begins_with("被拦截") or label == "收壳防御":
		canvas.draw_polyline(PackedVector2Array([at+Vector2(0,-5),at+Vector2(4,-3),at+Vector2(3,2),at+Vector2(0,5),at+Vector2(-3,2),at+Vector2(-4,-3),at+Vector2(0,-5)]),ink,1.6,true)
	elif label == "被打断":
		canvas.draw_polyline(PackedVector2Array([at+Vector2(2,-5),at+Vector2(-3,0),at+Vector2(2,0),at+Vector2(-2,5)]),ink,1.9,true)
	elif label in ["破阵","冲锋中"]:
		for x in [-4.0,0.4]:
			canvas.draw_polyline(PackedVector2Array([at+Vector2(x,-4),at+Vector2(x+3.6,0),at+Vector2(x,4)]),ink,1.7,true)
	else:
		canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-4),at+Vector2(3,0),at+Vector2(0,4),at+Vector2(-3,0)]),ink)

static func draw_track(canvas: CanvasItem, slot: Rect2, ratio: float, threshold: int, second: bool) -> void:
	canvas.draw_style_box(trough,slot)
	var track := slot.grow(-2)
	var fill := track
	fill.size.x = track.size.x*clampf(ratio,0.0,1.0)
	if fill.size.x > 0.0:
		canvas.draw_style_box(late_health if second else health,fill)
		var light := fill
		light.size.y = floorf(fill.size.y*.55)
		canvas.draw_style_box(late_bright if second else health_bright,light)
		if fill.size.x > 7:
			canvas.draw_line(fill.position+Vector2(3,1),fill.position+Vector2(fill.size.x-3,1),Color("ffd198"),.9,true)
	var x := roundf(track.position.x + track.size.x * float(threshold) * .01)
	canvas.draw_line(Vector2(x,track.position.y),Vector2(x,track.end.y),Color("532f29"),3)
	canvas.draw_line(Vector2(x,track.position.y),Vector2(x,track.end.y),Color("fff2cd"),1)
	var gem := Vector2(x,track.position.y-.5)
	canvas.draw_colored_polygon(PackedVector2Array([gem-Vector2(3,1),gem+Vector2(3,-1),gem+Vector2(0,2.8)]),Color("ffdc8c"))

static func labels(font: Font, width: float, status: String, warning: String, large: bool) -> Dictionary:
	var size := 15 if large else 13
	var group := not status.is_empty() and not warning.is_empty()
	var actual_width := ceilf(font.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)+32.0 if not status.is_empty() else 0.0
	var alert := warning
	if group:
		alert = alert.replace("冲锋蓄力","冲锋").replace("霜冻蓄力","霜冻").replace("即将张壳","张壳").replace("术式反击","反击").replace("召集援兵","召集")
	var alert_width := ceilf(font.get_string_size(alert,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)+18.0 if not alert.is_empty() else 0.0
	var gap := 3.0 if group else 0.0
	if actual_width + alert_width + gap > width and group:
		# Prefer losing decorative whitespace to clipping a countdown.
		alert = alert.replace(" 秒","秒")
		alert_width = ceilf(font.get_string_size(alert,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)+12.0
	var all := actual_width + alert_width + gap
	return {"status":status,"alert":alert,"state_width":actual_width,"alert_width":alert_width,"size":size,
		"left":floorf((width-all)*.5),"gap":gap}

static func draw(canvas: CanvasItem, font: Font, plate: Rect2, spec: Dictionary, enemy: Dictionary, status: String, warning: String, large: bool) -> void:
	var second: bool = enemy.boss.phase == 2
	var face := Kit.font(font,.42)
	var top := Rect2(plate.position,Vector2(plate.size.x,43 if large else 37))
	canvas.draw_style_box(board,top)
	canvas.draw_style_box(inlay,top.grow(-2))
	var center := top.position + Vector2(15 if large else 14,14 if large else 12)
	seed_seal(canvas,center,1.12 if large else 1.0)
	var stage := Rect2(Vector2(top.end.x-(56 if large else 50),top.position.y+4),Vector2(49 if large else 43,20 if large else 17))
	canvas.draw_style_box(stage_two if second else stage_one,stage)
	text_center(canvas,face,stage,"阶段 %d" % enemy.boss.phase,13 if large else 11,Color("fff6dc"))
	var name_left := center.x + (12 if large else 11)
	var title := Rect2(Vector2(name_left,stage.position.y),Vector2(stage.position.x-name_left-2,stage.size.y))
	text_center(canvas,face,title,spec.name,17 if large else 15,Color("493624"))
	var slot := Rect2(Vector2(top.position.x+7,top.end.y-(17 if large else 15)),Vector2(top.size.x-14,13 if large else 11))
	draw_track(canvas,slot,float(enemy.hp)/maxf(1.0,enemy.max_hp),spec.threshold,second)
	if status.is_empty() and warning.is_empty(): return
	var layout := labels(face,plate.size.x,status,warning,large)
	var y := top.end.y+2
	var height := plate.end.y-y
	var x: float = plate.position.x+layout.left
	if not status.is_empty():
		var style := rush if status in ["破阵","冲锋中","术式反击"] else (stun if status == "被打断" else calm)
		var badge := Rect2(x,y,layout.state_width,height)
		canvas.draw_style_box(style,badge)
		symbol(canvas,Vector2(x+12,badge.get_center().y),status,Color("ffdf99"))
		text_center(canvas,face,Rect2(x+19,y,badge.size.x-27,height),status,layout.size,Color("fffbe9"))
		x += badge.size.x+layout.gap
	if not warning.is_empty():
		var timer := Rect2(x,y,layout.alert_width,height)
		canvas.draw_style_box(warning_chip,timer)
		text_center(canvas,face,timer,layout.alert,layout.size,Color("6b321e"))
