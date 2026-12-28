extends Node2D
## Generated M13 runtime projection; source of truth: tests/m3_scout_ink.gd
## A scout's read-only map. All coloured cells/radii come from the live session.
const PARCHMENT=Color("#fff2ce")
const INK=Color("#64513c")
const LANE=[Color("#9c543b"),Color("#367d72"),Color("#796093"),Color("#906a24")]
static var plates:Dictionary={}
var view
static func world(c)->Vector2:
	return Vector2(60+56*int(c[0]),88+56*int(c[1]))
static func center(id:int)->Vector2:
	return Vector2(60+56*(id%15),88+56*floori(id/15.0))
static func style(fill:Color,border:Color,radius:int=6)->StyleBoxFlat:
	var k:=Vector2i(fill.to_rgba32(),border.to_rgba32())
	if not plates.has(k):
		var s:=StyleBoxFlat.new();s.bg_color=fill;s.border_color=border;s.set_border_width_all(1);s.set_corner_radius_all(radius)
		plates[k]=s
	return plates[k]
static func arrow(canvas:CanvasItem,p:Vector2,d:Vector2,col:Color,w:float)->void:
	var side:=d.orthogonal();var v:=PackedVector2Array([p-d*w+side*w*.65,p,p-d*w-side*w*.65])
	canvas.draw_polyline(v,Color("#fff1d3"),3.6,true);canvas.draw_polyline(v,col,1.9,true)
static func paint_entrances(n:CanvasItem,v,lay:Dictionary,live:PackedInt32Array,pulse:float,static_pass:bool)->void:
	if v.has_method("m3c_enabled") and v.m3c_enabled():
		preload("res://scripts/garden_guard/m13/generated/core/m3c_gate_ink.gd").paint(n,v,lay,live,pulse,static_pass);return
	var font:Font=v.app.ui_theme.default_font
	var meta:Array=lay.lane_meta
	var next_ticks:Dictionary=v.m3_next_ticks
	# An alternate sluice exit is not another physical entrance; keep both full
	# paths in the scout preview, but show only one cue at each physical mouth.
	if lay.get("sample","")=="P06" and v.has_method("m32_port_display"):
		var merged:Dictionary=v.m32_port_display(lay,live,next_ticks)
		meta=merged.meta;live=merged.lit;next_ticks=merged.next
	for i in meta.size():
		var r:Dictionary=meta[i]
		var p:=world(r.start_cell);var d:=Vector2(r.first_dir).normalized()
		var lit:bool=i in live
		if not lit and not static_pass:continue
		if static_pass and r.entrance=="interior":
			# A lined cellar hatch. No extension backwards to an external mouth.
			n.draw_set_transform(p,0,Vector2(1,.58))
			n.draw_circle(Vector2(0,4),22,Color("#71563c"),true,-1,true)
			n.draw_circle(Vector2.ZERO,21,Color("#b9a273"),true,-1,true)
			n.draw_circle(Vector2.ZERO,16,Color("#5d5844"),true,-1,true)
			for j in 10:
				var a:=j*TAU/10.0
				n.draw_line(Vector2.from_angle(a)*16,Vector2.from_angle(a)*21,Color("#857555"),1.25,true)
			n.draw_set_transform(Vector2.ZERO)
			if lit:arrow(n,p+d*12.0,d,Color("#f0c77c"),8)
		if not static_pass and lit and r.entrance!="interior" and v.app.model.state.battle.phase=="battle":
			# A short wave of hoof marks comes in from the actual edge before the
			# model spawns the actor. Does not offset actors from hit/attack positions.
			var dt:int=int(next_ticks.get(i,100000))-int(v.app.model.state.battle.tick)
			if dt>=0 and dt<=12:
				var reach:float=p.x if d.x>0 else 960.0-p.x if d.x<0 else p.y if d.y>0 else 540.0-p.y
				var mark:=p-d*reach*float(dt)/12.0
				if v.app.model.state.settings.reduced_motion:mark=p-d*14.0
				arrow(n,mark,d,Color("#c39352"),6.5)
		var at:=p-d*28.0
		if r.entrance=="interior":at=p+Vector2(0,-21)
		var shade:Color=LANE[i%LANE.size()] if lit else Color("#8d8878")
		if static_pass:
			var plate:=Rect2(at-Vector2(10,9),Vector2(20,18))
			n.draw_style_box(style(Color("#fff0ca") if lit else Color("#dfdcc4"),shade,7),plate)
			n.draw_string(font,plate.position+Vector2(0,14),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,20,13,shade)
			if lit:continue # active pulse is handled by the per-frame pass
		var pip:=at+Vector2(10,-7)
		var alpha:=.6 if not lit else 1.0 if v.app.model.state.settings.reduced_motion else .82+.16*sin(TAU*pulse)
		var pigment:=Color(shade,alpha)
		# Four silhouettes remain legible when lane tints are hard to distinguish.
		match i%4:
			0:n.draw_colored_polygon(PackedVector2Array([pip+Vector2(-3,1),pip+Vector2(-2,-2),pip+Vector2(4,-3),pip+Vector2(2,2)]),pigment)
			1:
				n.draw_circle(pip-Vector2(2,-1),2.2,pigment,true,-1,true)
				n.draw_circle(pip+Vector2(2,-1),2.2,pigment,true,-1,true)
			2:n.draw_colored_polygon(PackedVector2Array([pip+Vector2(0,-4),pip+Vector2(4,2),pip+Vector2(-4,2)]),pigment)
			3:n.draw_rect(Rect2(pip-Vector2(3,3),Vector2(6,6)),pigment)
	# The target is the real building/basket; there is no separate loading ramp.

const Field=preload("res://scripts/garden_guard/m13/generated/core/m3c_field.gd")

func _draw()->void:
	if not is_instance_valid(view):return
	if view.preview_mode=="scene":
		if view.m3_inspect_id>=0 and view.m3_inspect_radius>0.0:
			# Board-local, behind the actors and clipped to the battlefield.
			var p:Vector2=view.m3_inspect_center
			var r:float=view.m3_inspect_radius
			draw_circle(p,r,Color("#5a8d6a",.105),true,-1,true)
			draw_arc(p,r,0,TAU,112,Color("#fff3cb",.85),3.2,true)
			draw_arc(p,r,0,TAU,112,Color("#527c59",.96),1.6,true)
			if Field.enabled(view):Field.mark(self,Field.D+"selected_cell",p,Vector2(49,45),Color(1,1,1,.70))
			if not (Field.enabled(view) and Field.mark(self,Field.D+"guard_foot_select",p,Vector2(46,20))):
				draw_arc(p,13,0,TAU,32,Color("#527c59",.82),2.0,true)
		return
	var lay:Dictionary=view.app.model.m1_layout()
	match view.preview_mode:
		"paths":_paths(lay)
		"occupancy":_cells(lay)
		"range":_range(lay)

func _caption(s:String)->void:
	var f:Font=view.app.ui_theme.default_font
	var w:=minf(610.0,f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+20)
	var r:=Rect2(Vector2(146,510),Vector2(w,25))
	draw_style_box(style(PARCHMENT,Color("#b5a585")),r)
	draw_string(f,r.position+Vector2(9,17),s,HORIZONTAL_ALIGNMENT_LEFT,w-16,13,INK)

func _paths(lay:Dictionary)->void:
	var desc:=PackedStringArray()
	var visited:Dictionary={}
	for i in lay.paths.size():
		if view.preview_lane>=0 and i!=view.preview_lane:continue
		var path:Array=lay.paths[i];var col:Color=LANE[i%LANE.size()]
		var length:=0
		for j in range(1,path.size()):
			var a:=world(path[j-1]);var b:=world(path[j])
			var d:=a.direction_to(b)
			var ct:=roundi(a.distance_to(b)/56.0);length+=ct
			for k in ct:
				var h:=a+d*56*k;var t:=h+d*56;var key:=Vector4i(roundi(h.x),roundi(h.y),roundi(t.x),roundi(t.y))
				if visited.has(key):continue
				visited[key]=true
				draw_line(h,t,Color(PARCHMENT,.88),4.4,true)
				draw_line(h,t,Color(col,.85),2.2,true)
				if not (Field.enabled(view) and Field.oriented(self,Field.R+"arrow_single_tint",h.lerp(t,.55),d,Vector2(16,15),col)):
					arrow(self,h.lerp(t,.55),d,col,6.0)
		desc.append("%s·%d格"%[str(lay.lane_meta[i].label),length])
	if Field.enabled(view):
		var forks:Dictionary={};var incoming:Dictionary={};var visible_nodes:Dictionary={}
		for lane in lay.paths.size():
			var branch:Array=lay.paths[lane]
			for j in range(1,branch.size()):
				var a:=world(branch[j-1]);var b:=world(branch[j]);var d:=a.direction_to(b)
				for step in roundi(a.distance_to(b)/56.):
					var at:Vector2=(a+d*56.*step).round();var end:Vector2=(at+d*56.).round()
					if view.preview_lane<0 or view.preview_lane==lane:visible_nodes[at]=true;visible_nodes[end]=true
					if not incoming.has(end):incoming[end]=d
					if not forks.has(at):forks[at]=[]
					if not forks[at].has(d):forks[at].append(d)
		for at:Vector2 in forks:
			if not visible_nodes.has(at) or forks[at].size()<2:continue
			var face:=Vector2.ZERO
			for d:Vector2 in forks[at]:face+=d
			if face.length_squared()<.01:face=incoming.get(at,forks[at][0])
			Field.oriented(self,Field.R+"branch_switch_cue",at+Vector2(0,-14),face.normalized(),Vector2(23,22),Color.WHITE)
	_caption("　".join(desc))

func _cells(_lay:Dictionary)->void:
	var model=view.app.model
	var inks:={"road":Color("#a58561"),"goal":Color("#855342"),"prop":Color("#937352"),"sealed":Color("#9c749a"),"treasure":Color("#ce9643"),"occupied":Color("#577b8a"),"free":Color("#668153")}
	for id in 120:
		var state:String=model.m1_cell_state(id);var p:=center(id)
		var tint:Color=inks.get(state,Color("#b8b2a0"))
		draw_rect(Rect2(p-Vector2(27,27),Vector2(54,54)),Color(tint,.13 if state=="free" else .28))
		draw_rect(Rect2(p-Vector2(26,26),Vector2(52,52)),Color(tint,.42),false,1)
		if id==view.preview_cell:draw_rect(Rect2(p-Vector2(26,26),Vector2(52,52)),PARCHMENT,false,2.5)
	var c:int=view.preview_cell
	_caption("绿色空地可布阵；指向任意格查看原因" if c<0 else "%d列 %d行 · %s"%[c%15+1,floori(c/15.0)+1,"可自由布阵" if model.m1_cell_state(c)=="free" else model.m1_reason(c)])

func _range(lay:Dictionary)->void:
	var m=view.app.model;var c:int=view.preview_cell
	if c<0 or not lay.cell_to_pad.has(c):
		_caption("指向空地或守卫看射程；点击已有守卫可换角色预览");return
	var id:int=lay.cell_to_pad[c];var g:Dictionary={"actor":view.m3_range_actor,"id":-1,"hp":1,"pad":id}
	for guard:Dictionary in m.state.battle.guardians:
		if guard.pad==id:g=guard;break
	if m.m1_cell_state(c) not in ["free","occupied"]:
		_caption(m.m1_reason(c));return
	var p:=center(c);var radius:=float(m.guardian_stats(g).radius)
	var col:=Color("#507d68")
	draw_circle(p,radius,Color(col,.075),true,-1,true)
	draw_arc(p,radius,0,TAU,100,Color(col,.92),1.8,true)
	if Field.enabled(view):Field.mark(self,Field.D+"range_center_emblem",p,Vector2(20,20))
	var hits:=0
	for key in lay.boxes:
		if int(m.left.get(key,0))>0 and m.covers(g,key):
			var pos:Vector2=m.points[key]
			draw_arc(pos,22,0,TAU,28,Color("#b88a39"),2,true);hits+=1
	_caption("%s · 范围 %d · 够得到 %d 个宝物（不代表会优先攻击）"%[str(m.definition(g.actor).name),roundi(radius),hits])
