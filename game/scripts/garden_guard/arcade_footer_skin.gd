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

class ObsidianPill extends StyleBox:
	var fill_top: Color
	var fill_bot: Color
	var rim_col: Color
	var hi_col: Color
	var radius: float = 15.0
	var pushed := false
	var border_w: float = 1.05
	var draw_fill := true

	var stroke_box: StyleBoxFlat

	func build_stroke() -> void:
		if rim_col.a > 0.005 and border_w > 0.0:
			stroke_box = StyleBoxFlat.new()
			stroke_box.bg_color = Color(0, 0, 0, 0)
			stroke_box.border_color = rim_col
			stroke_box.set_border_width_all(int(roundf(border_w)))
			stroke_box.set_corner_radius_all(int(roundf(radius)))
			stroke_box.corner_detail = 10
			stroke_box.anti_aliasing_size = 0.65

	func _draw(rid: RID, bounds: Rect2) -> void:
		var r := bounds
		if pushed:
			r = r.grow_individual(0.0, -1.0, 0.0, 0.0)
		var rad := clampf(radius, 0.0, minf(r.size.x, r.size.y) * 0.5 - 0.05)
		if draw_fill and fill_top.a > 0.005 and rad > 0.1:
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			var centers := [
				r.position + Vector2(rad, rad),
				Vector2(r.end.x - rad, r.position.y + rad),
				r.end - Vector2(rad, rad),
				Vector2(r.position.x + rad, r.end.y - rad),
			]
			var h := maxf(1.0, r.size.y)
			for k in 4:
				for i in 9:
					var angle := PI + (float(k) + float(i) / 8.0) * PI * 0.5
					var pt: Vector2 = centers[k] + Vector2.from_angle(angle) * rad
					if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(pt) > 0.0025:
						pts.append(pt)
						cols.append(fill_top.lerp(fill_bot, clampf((pt.y - r.position.y) / h, 0.0, 1.0)))
			if pts.size() > 2 and pts[pts.size() - 1].distance_squared_to(pts[0]) <= 0.0025:
				pts.remove_at(pts.size() - 1)
				cols.remove_at(cols.size() - 1)
			if pts.size() >= 3:
				RenderingServer.canvas_item_add_polygon(rid, pts, cols)
		if hi_col.a > 0.005 and r.size.x > rad * 2.0 + 4.0:
			RenderingServer.canvas_item_add_line(
				rid,
				Vector2(r.position.x + rad * 0.72, r.position.y + 1.1),
				Vector2(r.end.x - rad * 0.72, r.position.y + 1.1),
				hi_col,
				1.0,
				true,
			)
		if stroke_box != null:
			stroke_box.draw(rid, r)

static func skin(family: String, state: String) -> StyleBox:
	var key := family+"_"+state
	if boxes.has(key): return boxes[key]
	var pressed := state == "pressed"
	var style: StyleBox
	if family.begins_with("obsidian_"):
		var pill := ObsidianPill.new()
		pill.pushed = pressed
		if family == "obsidian_swap":
			pill.radius = 15.0
			pill.fill_top = Color("24362b", 0.94)
			pill.fill_bot = Color("121d17", 0.97)
			pill.rim_col = Color("dcc07e", 0.62)
			pill.hi_col = Color("f6e8be", 0.22)
		elif family == "obsidian_fire":
			pill.radius = 15.0
			pill.fill_top = Color("2d5841", 0.98)
			pill.fill_bot = Color("142c20", 0.99)
			pill.rim_col = Color("dabe7c", 0.78)
			pill.hi_col = Color("beebca", 0.30)
		elif family == "obsidian_help":
			pill.radius = 9.0
			pill.fill_top = Color("223329", 0.86)
			pill.fill_bot = Color("101914", 0.92)
			pill.rim_col = Color("d8bc7c", 0.56)
			pill.hi_col = Color("fae8b8", 0.18)
		else: # obsidian_crown (flush top-right watch-crown strip key)
			pill.radius = 11.0
			pill.draw_fill = state in ["hover", "pressed"]
			pill.fill_top = Color("d8bc7c", 0.20 if state == "hover" else 0.12)
			pill.fill_bot = Color("9c7c3c", 0.14 if state == "hover" else 0.08)
			pill.rim_col = Color("e8cf8e", 0.55) if state == "hover" else Color(0, 0, 0, 0)
			pill.hi_col = Color(0, 0, 0, 0)
			pill.border_w = 1.0 if state == "hover" else 0.0
		if state == "hover" and family != "obsidian_crown":
			pill.fill_top = pill.fill_top.lightened(0.12)
			pill.fill_bot = pill.fill_bot.lightened(0.08)
			pill.rim_col = Color("f0d896", minf(1.0, pill.rim_col.a + 0.22))
		elif pressed and family != "obsidian_crown":
			pill.fill_top = pill.fill_top.darkened(0.12)
			pill.fill_bot = pill.fill_bot.darkened(0.08)
		elif state == "disabled":
			pill.fill_top = Color("1c2620", 0.82)
			pill.fill_bot = Color("131a16", 0.88)
			pill.rim_col = Color("7b7660", 0.42)
			pill.hi_col = Color(0, 0, 0, 0)
		pill.build_stroke()
		style = pill
		if family == "obsidian_swap":
			style.set_content_margin(SIDE_LEFT, 27)
			style.set_content_margin(SIDE_RIGHT, 8)
		elif family == "obsidian_fire":
			style.set_content_margin(SIDE_LEFT, 10)
			style.set_content_margin(SIDE_RIGHT, 10)
		else:
			style.set_content_margin(SIDE_LEFT, 0)
			style.set_content_margin(SIDE_RIGHT, 0)
		style.set_content_margin(SIDE_TOP, 1 if pressed else 0)
		style.set_content_margin(SIDE_BOTTOM, 0 if pressed else 1)
		boxes[key] = style
		return style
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
		var is_stone := family.begins_with("stone_")
		var primary := family == "primary" or family == "stone_primary"
		var face := Color("94b86d") if primary else Color("fff0d1")
		var bottom := Color("5b794c") if primary else Color("bb8f61")
		var ink := Color("465f3d") if primary else Color("876342")
		if is_stone:
			if family == "stone_primary":
				# Glazed emerald-jade 3D keycap framed in deep forest bronze
				face = Color("66ab56")
				bottom = Color("2c5925")
				ink = Color("1f3b1b")
			elif family == "stone_tool":
				# 3851a46b-grade brushed antique-brass mechanical system chip
				face = Color("dfb05b")
				bottom = Color("8b5a1b")
				ink = Color("54330c")
			else:
				# Warm carved-ivory enamel secondary keycap with bronze bezel
				face = Color("f7e8ca")
				bottom = Color("a67a44")
				ink = Color("6d491e")
		if state == "hover":
			face = face.lightened(.12)
			bottom = bottom.lightened(.06)
		elif pressed:
			face = face.darkened(.08)
		elif state == "disabled":
			if is_stone:
				face = Color("435247") if family == "stone_primary" else Color("6c6858")
				bottom = Color("29342c")
				ink = Color("3c473e")
			else:
				face = Color("dfd3b7")
				bottom = Color("af9f86")
				ink = Color("95836f")
		var enamel := Enamel.new()
		enamel.pushed = pressed
		var radius := 9 if family == "stone_tool" else (11 if family == "tool" else 9)
		enamel.layer(ink,radius)
		enamel.layer(bottom,radius-1)
		enamel.layer(face.darkened(.14),radius-1)
		enamel.layer(face.lightened(.55 if family != "stone_primary" else .38),radius-2)
		enamel.layer(face,radius-2)
		style = enamel
	var sides := 5 if family != "tool" and family != "pin_tool" and family != "stone_tool" else 0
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
	b.add_theme_stylebox_override("focus",Journal.focus_ring(6 if family.begins_with("pin") else (12 if family.begins_with("obsidian_") else 10)))
	var ink := Color("f3e6c2") if family == "obsidian_fire" else (Color("efe2be") if family.begins_with("obsidian_") else (Color("fffdf4") if family == "stone_primary" else (Color("3a220c") if family.begins_with("stone_") else (Color("283a24") if family == "primary" else Color("493421")))))
	for slot in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(slot,ink)
	b.add_theme_color_override("font_disabled_color",Color("7b8a7c") if family.begins_with("obsidian_") else (Color("a8b4a4") if family == "stone_primary" else Color("685a49")))

static func icon(b: Button, shape: String) -> void:
	var compact := b.size.y <= 25.0
	var s := 0.76 if compact else 1.0
	var c := (b.size*.5).floor() + Vector2(0,0 if (b.is_pressed() or compact) else -1)
	var ink: Color = b.get_meta("icon_ink", Color("48311f"))
	var w := 1.65 if compact else 2.2
	match shape:
		"Minimize":
			b.draw_line(c+Vector2(-6.5,2.8)*s,c+Vector2(6.5,2.8)*s,ink,w,true)
		"Pause":
			for x in [-2.8,2.8]:
				b.draw_rect(Rect2(c+Vector2((x-1.35)*s,-4.8*s),Vector2(2.7*s,9.6*s)),ink)
		"Exit":
			b.draw_polyline(PackedVector2Array([c+Vector2(-1,-5.8)*s,c+Vector2(-6.6,-5.8)*s,c+Vector2(-6.6,5.8)*s,c+Vector2(-1,5.8)*s]),ink,w,true)
			b.draw_line(c+Vector2(-2.6,0)*s,c+Vector2(6.6,0)*s,ink,w,true)
			b.draw_polyline(PackedVector2Array([c+Vector2(2.8,-3.8)*s,c+Vector2(6.6,0)*s,c+Vector2(2.8,3.8)*s]),ink,w,true)
		"Volume":
			var pts := PackedVector2Array([c+Vector2(-6.8,-2.4)*s,c+Vector2(-3.8,-2.4)*s,c+Vector2(0,-5.8)*s,c+Vector2(0,5.8)*s,c+Vector2(-3.8,2.4)*s,c+Vector2(-6.8,2.4)*s])
			b.draw_colored_polygon(pts,ink)
			pts.append(pts[0])
			b.draw_polyline(pts,ink,1.0,true)
			for radius in [4.3*s,7.4*s]:
				b.draw_arc(c,radius,-.90,.90,16,ink,1.35 if compact else 1.7,true)
