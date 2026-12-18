extends RefCounted
## Control-sized tooling only; game-space content and click targets stay unchanged.
const Journal := preload("res://scripts/garden_guard/s8_journal_ui.gd")
const HD_KEYS := "res://assets/garden_guard/ui/cute_kit/scene/pinball/pin_footer_keys_hd.png"
const STATES := ["normal", "hover", "pressed", "disabled"]
static var boxes := {}

class Enamel extends StyleBox:
	var bevels: Array[StyleBoxFlat] = []
	var pushed := false

	func layer(color: Color, radius: int) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = color
		box.set_corner_radius_all(radius)
		box.corner_detail = 10
		box.anti_aliasing_size = 0.55
		bevels.append(box)

	func _draw(rid: RID, bounds: Rect2) -> void:
		var r := bounds
		if pushed:
			r = r.grow_individual(0,-1,0,0)
		bevels[0].draw(rid, r)
		r = r.grow_individual(-1,-1,-1,-1)
		bevels[1].draw(rid, r)
		r = r.grow_individual(0,0,0,-1 if pushed else -3)
		bevels[2].draw(rid, r)
		r = r.grow_individual(-1,-1,-1,-1)
		bevels[3].draw(rid, r)
		r = r.grow_individual(0,-1,0,0)
		bevels[4].draw(rid, r)
		# Native interpolated glaze, not a magnified PNG. Tint follows height,
		# so all triangles share the same light and the face reads as enamel.
		var face := r.grow(-0.6)
		var radius := minf(float(bevels[4].corner_radius_top_left),minf(face.size.x,face.size.y)*.5-.5)
		var base := bevels[4].bg_color
		var hi := base.lightened(.29 if not pushed else .10)
		var low := base.darkened(.045)
		var pts := PackedVector2Array()
		var colors := PackedColorArray()
		var centers := [face.position+Vector2(radius,radius),Vector2(face.end.x-radius,face.position.y+radius),face.end-Vector2(radius,radius),Vector2(face.position.x+radius,face.end.y-radius)]
		for k in 4:
			for i in 9:
				var angle := PI + (float(k)+float(i)/8.0)*PI*.5
				var pt: Vector2 = centers[k]+Vector2.from_angle(angle)*radius
				pts.append(pt)
				colors.append(hi.lerp(low,(pt.y-face.position.y)/face.size.y))
		RenderingServer.canvas_item_add_polygon(rid,pts,colors)

class BrassKey extends StyleBox:
	var tex: Texture2D
	var source: Rect2
	var slices: Array
	# Divide source and layout independently: two source texels per logical
	# pixel in the carved borders, but no enlarged borders / lost face area.
	func _draw(item: RID, bounds: Rect2) -> void:
		var dst := bounds.grow_individual(2,1,2,3)
		var l := float(slices[0])
		var t := float(slices[1])
		var r := float(slices[2])
		var b := float(slices[3])
		var fit_x := minf(1.0, dst.size.x / maxf(1.0,l+r))
		var fit_y := minf(1.0, dst.size.y / maxf(1.0,t+b))
		var xx := [dst.position.x, dst.position.x+l*fit_x, dst.end.x-r*fit_x, dst.end.x]
		var yy := [dst.position.y, dst.position.y+t*fit_y, dst.end.y-b*fit_y, dst.end.y]
		var sx := [source.position.x, source.position.x+l*2, source.end.x-r*2, source.end.x]
		var sy := [source.position.y, source.position.y+t*2, source.end.y-b*2, source.end.y]
		for y in 3:
			for x in 3:
				var dst_patch := Rect2(xx[x],yy[y],xx[x+1]-xx[x],yy[y+1]-yy[y])
				var src_patch := Rect2(sx[x],sy[y],sx[x+1]-sx[x],sy[y+1]-sy[y])
				if dst_patch.has_area() and src_patch.has_area():
					RenderingServer.canvas_item_add_texture_rect_region(item, dst_patch, tex.get_rid(), src_patch)

static func skin(family: String, state: String) -> StyleBox:
	var key := family+"_"+state
	if boxes.has(key): return boxes[key]
	var pressed := state == "pressed"
	var style: StyleBox
	if family.begins_with("pin_"):
		var part := family.trim_prefix("pin_")
		var row := ["ivory","gold","tool"].find(part)
		var ref := "scene/pinball/pin_key_"+part+"_"+state
		var keycap := BrassKey.new()
		keycap.tex = load(HD_KEYS)
		if keycap.tex == null: return Journal.style(ref)
		keycap.slices = Journal.entry(ref)["slice"]
		keycap.source = Rect2(88*STATES.find(state),60*row,80 if row == 2 else 88,60)
		style = keycap
	else:
		var primary := family == "primary"
		var face := Color("94b86d") if primary else Color("fff0d1")
		var bottom := Color("5b794c") if primary else Color("bb8f61")
		var ink := Color("465f3d") if primary else Color("876342")
		if state == "hover":
			face = face.lightened(.14)
			bottom = bottom.lightened(.07)
		elif pressed:
			face = face.darkened(.07)
		elif state == "disabled":
			face = Color("dfd3b7")
			bottom = Color("af9f86")
			ink = Color("95836f")
		var enamel := Enamel.new()
		enamel.pushed = pressed
		var radius := 11 if family == "tool" else 9
		enamel.layer(ink,radius)
		enamel.layer(bottom,radius-1)
		enamel.layer(face.darkened(.12),radius-1)
		enamel.layer(face.lightened(.57),radius-2)
		enamel.layer(face,radius-2)
		style = enamel
	var sides := 5 if family != "tool" and family != "pin_tool" else 0
	style.set_content_margin(SIDE_LEFT,sides)
	style.set_content_margin(SIDE_RIGHT,sides)
	style.set_content_margin(SIDE_TOP,2 if pressed else 0)
	style.set_content_margin(SIDE_BOTTOM,0 if pressed else 3)
	boxes[key] = style
	return style

static func dress(b: Button, family: String) -> void:
	for s in STATES:
		b.add_theme_stylebox_override(s,skin(family,s))
	b.add_theme_stylebox_override("hover_pressed",skin(family,"pressed"))
	b.add_theme_stylebox_override("focus",Journal.focus_ring(6 if family.begins_with("pin") else 10))
	var ink := Color("283a24") if family == "primary" else Color("493421")
	for slot in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(slot,ink)
	b.add_theme_color_override("font_disabled_color",Color("685a49"))

static func icon(b: Button, shape: String) -> void:
	var c := (b.size*.5).floor() + Vector2(0,0 if b.is_pressed() else -1)
	var ink := Color("48311f")
	match shape:
		"Minimize":
			b.draw_line(c+Vector2(-7,3),c+Vector2(7,3),ink,2.5,true)
		"Pause":
			for x in [-3.0,3.0]:
				b.draw_rect(Rect2(c+Vector2(x-1.5,-5),Vector2(3,11)),ink)
		"Exit":
			b.draw_polyline(PackedVector2Array([c+Vector2(-1,-6),c+Vector2(-7,-6),c+Vector2(-7,6),c+Vector2(-1,6)]),ink,2.2,true)
			b.draw_line(c+Vector2(-3,0),c+Vector2(7,0),ink,2.2,true)
			b.draw_polyline(PackedVector2Array([c+Vector2(3,-4),c+Vector2(7,0),c+Vector2(3,4)]),ink,2.3,true)
		"Volume":
			var pts := PackedVector2Array([c+Vector2(-7,-2.5),c+Vector2(-4,-2.5),c+Vector2(0,-6),c+Vector2(0,6),c+Vector2(-4,2.5),c+Vector2(-7,2.5)])
			b.draw_colored_polygon(pts,ink)
			pts.append(pts[0])
			b.draw_polyline(pts,ink,1.1,true)
			for radius in [4.6,8.0]:
				b.draw_arc(c,radius,-.92,.92,16,ink,1.7,true)
