extends Node2D
## Generated M13 runtime projection; source of truth: tests/m1_g134_grid_ink.gd
## Board-space rendering only. Logical occupancy and advice come from one M1 session.
var view
const SIZE=56.0
const OFFSET=Vector2(32,60)
const LEAF=Color("#5c8765")
const PAPER=Color("#fff4d8")
const EARTH=Color("#665139")
const RIM=Color("#a49365")
const BLOCKED=Color("#90775c")
const Field=preload("res://scripts/garden_guard/m13/generated/core/m3c_field.gd")

func cell_rect(i:int)->Rect2:
	return Rect2(OFFSET+Vector2(i%15,floori(i/15.0))*SIZE,Vector2.ONE*SIZE)

func corner_marks(box:Rect2,ink:Color,n:float,w:float)->void:
	for xy in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var p:Vector2=box.position+xy*box.size
		var direction:Vector2=Vector2.ONE-xy*2.0
		draw_polyline(PackedVector2Array([p+Vector2(direction.x*n,0),p,p+Vector2(0,direction.y*n)]),ink,w,true)

func reason_label(center:Vector2,s:String)->void:
	var font:Font=view.app.ui_theme.default_font
	var fs:=16 if view.app.model.state.settings.large_text else 14
	var width:=ceilf(font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+19
	var at:=Vector2(clampf(center.x-width*.5,3,957-width),clampf(center.y,40,506))
	var box:=Rect2(at,Vector2(width,24))
	draw_style_box(view.Kit.paper(PAPER,Color("#a28b62"),8,1),box)
	draw_string(font,at+Vector2(0,17),s,HORIZONTAL_ALIGNMENT_CENTER,width,fs,EARTH)

func _draw()->void:
	if not is_instance_valid(view) or not view.m1_on():return
	var m=view.app.model
	for c in m.m1_layout().seals:
		if m.m1_cell_state(c)!="sealed":continue
		var p:=cell_rect(c).get_center()
		if view.has_method("m3c_enabled") and view.m3c_enabled():
			preload("res://scripts/garden_guard/m13/generated/core/m3c_seal_ink.gd").draw_closed(self,view,c,p);continue
		view.GroundArt.sealed_pad_floor(self,p,false)
		view.GroundArt.sealed_pad_sign(self,p+Vector2(-4,-1))
		var price:=p+Vector2(4,10)
		draw_style_box(view.Kit.paper(Color("#f4e1ae"),Color("#93794e"),5,1),Rect2(price,Vector2(29,16)))
		draw_string(view.app.ui_theme.default_font,price+Vector2(0,12),"2粮",HORIZONTAL_ALIGNMENT_CENTER,29,11,EARTH)
		if view.m1_hover==c and m.state.battle.phase=="prep":view.GroundArt.sealed_pad_hover(self,p,1.0)
	if not view.m1_grid_visible():return
	var states:PackedStringArray=view.m1_static_states
	if states.size()!=120:return
	# Stronger near pointer; no permanent circles, numbers or checkerboard.
	for i in 120:
		var r:=cell_rect(i);var kind:=states[i]
		match kind:
			"free":
				draw_rect(r.grow(-1),Color(0.92,0.98,0.71,.115))
				corner_marks(r.grow(-2),Color(.30,.40,.22,.40),5,1)
			"occupied":corner_marks(r.grow(-2),Color("#b47d4891"),7,1.35)
			"prop","sealed","treasure","goal":
				draw_rect(r.grow(-2),Color(.40,.32,.25,.065))
				corner_marks(r.grow(-3),Color(BLOCKED,.55),5,1.1)
			"road":pass # do not stripe the path itself
	var field:bool=Field.enabled(view)
	var rows:Array=view.m1_cache_rows
	for row:Dictionary in rows:
		var rect:=cell_rect(int(row.cell_id)).grow(-3)
		if field:
			var pad_id:int=m.m1_layout().cell_to_pad.get(int(row.cell_id),-1)
			var raised:bool=int(row.cell_id) in m.m1_layout().get("top",[]) or (pad_id>=0 and view.is_raised_pad(pad_id))
			if Field.mark(self,Field.D+("advantage_cell" if raised else "recommend_cell"),rect.get_center(),rect.size):continue
		corner_marks(rect,Color(LEAF,.95),12,2)
		var pin:=rect.position+Vector2(9,8)
		var leaf:=PackedVector2Array([pin+Vector2(-4,3),pin+Vector2(-2,-4),pin+Vector2(5,-5),pin+Vector2(3,2)])
		draw_colored_polygon(leaf,Color("#699658"))
		draw_line(pin+Vector2(-4,4),pin+Vector2(3,-3),PAPER,1.1,true)
	var hover:int=view.m1_hover
	if hover<0 or hover>=120:return
	var state:=states[hover];var bounds:=cell_rect(hover)
	var target_pad:int=m.m1_layout().cell_to_pad.get(hover,-1)
	var fallen:bool=target_pad>=0 and not m.fallen_guard_on_pad(target_pad).is_empty()
	var ok:bool=state=="free" or (state=="occupied" and ((view.selected_guard_id>=0 and not fallen) or (fallen and view.selected_guard_id<0 and m.placement_error(view.selected,target_pad).is_empty())))
	var m2_denied: String=view.m2_deploy_error(hover) if m.m2_enabled else ""
	if m.m2_enabled:ok=m2_denied.is_empty()
	var tint:=LEAF if ok else Color("#a96a4e")
	var painted:=false
	if field:
		var icon:="invalid_cell" if not ok else ("selected_cell" if state=="occupied" else "valid_cell")
		painted=Field.mark(self,Field.D+icon,bounds.get_center(),bounds.size-Vector2(3,3))
		if ok and fallen:Field.mark(self,Field.D+"fallen_replace_cue",bounds.get_center(),Vector2(24,21))
	if not painted:
		draw_rect(bounds.grow(-2),Color(tint,.14));corner_marks(bounds.grow(-2),tint,13,2.1)
	if state=="prop":
		for obj:Dictionary in m.m1_layout().props:
			var o:Vector2i=obj.origin;var sz:Vector2i=obj.size
			var area:=Rect2(OFFSET+Vector2(o)*SIZE,Vector2(sz)*SIZE)
			if area.has_point(bounds.get_center()):corner_marks(area.grow(-1.5),BLOCKED,13,2.3);break
	if ok:
		var pad:int=m.m1_layout().cell_to_pad.get(hover,-1)
		if pad>=0:
			var stats:Dictionary=m.guardian_stats({"actor":view.selected,"pad":pad})
			var radius:=float(stats.get("radius",0));var center:=bounds.get_center()
			if radius>0:
				draw_circle(center,radius,Color(.27,.45,.34,.07))
				draw_arc(center,radius,0,TAU,82,Color(.23,.39,.26,.64),1.4,true)
				if m.m2_enabled and (view.selected in ["healer","bell"] or (view.selected=="claude" and m.chosen_routes.get("claude","")=="claude_fold")):
					var group:Array=m.state.battle.guardians
					if view.selected=="bell":
						group=m.combat.bell_targets({"actor":"bell","pad":pad,"id":-3},group,m.chosen_routes.get("bell","")=="bell_watch")
					for friend:Dictionary in group:
						if friend.hp<=0 or friend.id==view.selected_guard_id:continue
						var foot:Vector2=m.pad_position(friend.pad)
						if center.distance_squared_to(foot)<=radius*radius:draw_arc(foot+Vector2(0,3),11.,.05*PI,.95*PI,12,Color(.25,.46,.35,.84),2.,true)
				else:
					for sample in view.road_samples:
						if sample.distance_squared_to(center)<=radius*radius:draw_circle(sample,2.1,Color(.32,.52,.31,.72),true,-1,true)
	var caption:=""
	if not ok:caption=m2_denied if m.m2_enabled else m.m1_reason(hover)
	elif state=="occupied":
		if fallen:caption="补上这块空缺"
		elif not m.m2_enabled:caption="点击与这位守卫换位"
	else:
		for row:Dictionary in rows:
			if row.cell_id==hover:caption=str(row.reason);break
	if not caption.is_empty():reason_label(bounds.get_center()+Vector2(0,28 if bounds.position.y<433 else -47),caption)

class Obstacle extends Node2D:
	var art_tex:Texture2D
	var obj:Dictionary
	var land:Rect2
	var src:Rect2
	var dest:Rect2
	var is_hay:=false
	var missing:=false
	func setup(data:Dictionary,r:Rect2,library,theme:Dictionary):
		obj=data;land=Rect2(Vector2.ZERO,r.size);position=r.position
		art_tex=library.texture(str(obj.alias));is_hay=str(obj.alias).ends_with("wheat_bale")
		set_meta("alias",str(obj.alias));set_meta("m1_footprint",r)
		if art_tex==null:
			missing=true;push_error("M1 obstacle missing registered image: "+str(obj.alias));return
		src=obj.get("source_rect",Rect2(Vector2.ZERO,art_tex.get_size()))
		if not src.has_area():src=Rect2(Vector2.ZERO,art_tex.get_size())
		var margin:=4.0
		var target:=r.size-Vector2.ONE*margin*2
		var factor:=minf(target.x/src.size.x,target.y/src.size.y)
		var extent:=src.size*factor
		var local:=Vector2((r.size.x-extent.x)*.5,r.size.y-margin-extent.y)
		dest=Rect2(local,extent)
		set_meta("board_rect",Rect2(r.position+local,extent))
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		if bool(theme.get("strip_buried_black",false)):
			var mat:=ShaderMaterial.new()
			mat.shader=preload("res://scripts/garden_guard/shaders/pad_local_fade.gdshader")
			mat.set_shader_parameter("pad_center",Vector2(-9999,-9999));mat.set_shader_parameter("strip_buried_black",true)
			material=mat
	func _draw()->void:
		if missing:
			draw_rect(land.grow(-4),Color("#b68b6c"));draw_rect(land.grow(-4),Color("#653f33"),false,2);return
		if not art_tex:return
		var foot:=Vector2(land.size.x*.5,land.size.y-5)
		# Irregular compacted turf under the actual prop rather than a square
		# placement tile. No shadow or border crosses into another cell.
		var pts:=PackedVector2Array()
		for i in 22:
			var a:=float(i)*TAU/22
			var radius:=.94+.045*sin(a*3.0)
			pts.append(foot-Vector2(0,land.size.y*.095)+Vector2(cos(a)*land.size.x*.44,sin(a)*land.size.y*.095)*radius)
		draw_colored_polygon(pts,Color("#95784f45"))
		if is_hay:
			# A pair of tied bales reads as one small stack, not a collectible hay chest.
			var half:=dest.size*.68
			draw_texture_rect_region(art_tex,Rect2(dest.position+Vector2(0,1),half),src)
			draw_texture_rect_region(art_tex,Rect2(dest.end-half,half),src)
		else:draw_texture_rect_region(art_tex,dest,src)
