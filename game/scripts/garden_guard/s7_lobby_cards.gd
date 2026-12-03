extends RefCounted
## S7 游乐园卡片：主推荐（hero）、次推荐（side）与六个普通项目（tile）共用一套
## 绘制语言。封面只负责“画”，进入、存档与悬停状态由 s5_arcade_hub.gd 管。
##
## 封面使用等比裁切，悬停锚点以母图坐标配置。

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")

# ---------------------------------------------------------------- 基础卡面

class Base extends Control:
	const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
	const Cards = preload("res://scripts/garden_guard/s7_lobby_cards.gd")

	var cover: Texture2D
	var accent := Color("6f8f4f")
	var accent_deep := Color("2f4a26")
	var motif := ""
	var focus := Vector2(.5, .5)
	var effect_anchor := Vector2(.65, .42)
	var scrim_strength := .86
	var radius := 14.0
	var backdrop := Color("e9efdb")
	var dim := Color.WHITE
	var kind := "tile"
	var hover := 0.0
	var phase := 0.0
	var hovered_now := false
	var hover_tween: Tween
	var loop_tween: Tween
	var action: Button
	var reduced := false
	var big := false
	var shadow_style: StyleBoxFlat
	var border_style: StyleBoxFlat

	func configure(look: Dictionary, page: Color, corners: float) -> void:
		radius = corners
		accent = Color(str(look.get("accent", "#6f8f4f")))
		accent_deep = Color(str(look.get("accent_deep", "#2f4a26")))
		motif = str(look.get("motif", ""))
		var focal: Array = look.get("focus", [.5, .5])
		focus = Vector2(float(focal[0]), float(focal[1]))
		var anchor: Array = look.get("effect_anchor", [.65, .42])
		effect_anchor = Vector2(float(anchor[0]), float(anchor[1]))
		scrim_strength = float(look.get("scrim", .86))
		backdrop = page
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		shadow_style = StyleBoxFlat.new()
		shadow_style.bg_color = Color(0, 0, 0, 0)
		shadow_style.set_corner_radius_all(int(corners))
		shadow_style.shadow_color = Color(.22, .27, .16, .17)
		shadow_style.shadow_size = 6
		shadow_style.shadow_offset = Vector2(0, 3)
		border_style = StyleBoxFlat.new()
		border_style.bg_color = Color(0, 0, 0, 0)
		border_style.border_color = Color(accent, .34)
		border_style.set_border_width_all(1)
		border_style.set_corner_radius_all(int(corners))
		border_style.anti_aliasing = true

	func _draw() -> void:
		if size.x < 8.0 or size.y < 8.0:
			return
		var full := Rect2(Vector2.ZERO, size)
		draw_style_box(shadow_style, full)
		_draw_cover(_cover_bounds())
		_paint_scrim()
		if cover != null and hover > .002 and not reduced:
			_draw_motif()
		_round_corners(full, radius, backdrop)
		_paint_extra()
		border_style.border_color = Color(accent, .45 + .55 * hover)
		border_style.set_border_width_all(1 if hover < .5 else 2)
		draw_style_box(border_style, full.grow(-1.0))

	func _cover_bounds() -> Rect2:
		return Rect2(Vector2.ZERO, size)

	func _cover_region(rect: Rect2) -> Rect2:
		var source_size := cover.get_size()
		var fill := maxf(rect.size.x / source_size.x, rect.size.y / source_size.y)
		var visible_size := rect.size / fill
		var origin := (focus * source_size - visible_size * .5).clamp(Vector2.ZERO, source_size - visible_size)
		return Rect2(origin, visible_size)

	func _draw_cover(rect: Rect2) -> void:
		if cover == null:
			draw_rect(rect, accent_deep)
			return
		draw_texture_rect_region(cover, rect, _cover_region(rect), dim)

	func _paint_scrim() -> void:
		pass

	func _paint_extra() -> void:
		pass

	func _draw_motif() -> void:
		var a := clampf(hover, 0.0, 1.0)
		match motif:
			"reels": _motif_reels(a)
			"fan": _motif_fan(a)
			"seeds": _motif_seeds(a)
			"marble": _motif_marble(a)
			"ball": _motif_ball(a)
			"pinball": _motif_pinball(a)
			"bubbles": _motif_bubbles(a)
			"bulbs": _motif_bulbs(a)
			"cloud": _motif_cloud(a)

	# ------------------------------------------------------------ 专属悬停
	func _art_point(uv: Vector2) -> Vector2:
		var bounds := _cover_bounds()
		var region := _cover_region(bounds)
		var point := (uv * cover.get_size() - region.position) / region.size
		return bounds.position + point.clamp(Vector2(.08, .08), Vector2(.93, .81)) * bounds.size

	func _glint(p: Vector2, span: float, ink: Color) -> void:
		draw_line(p - Vector2(span, 0), p + Vector2(span, 0), Color(ink, ink.a * .52), 1.0, true)
		draw_line(p - Vector2(0, span * .76), p + Vector2(0, span * .76), ink, 1.0, true)
		draw_circle(p, 1.3, ink, true)

	func _motif_reels(a: float) -> void:
		var p := _art_point(effect_anchor + Vector2(lerpf(-.13, .13, phase), 0))
		var strength := sin(phase * PI) * a
		draw_line(p + Vector2(13, -14), p + Vector2(-10, 16), Color(1, .90, .75, .28 * strength), 3.0, true)
		_glint(p + Vector2(12, -9), 4.0, Color(1, .94, .83, .65 * strength))

	func _motif_fan(a: float) -> void:
		for i in range(3):
			var t := fposmod(phase + i * .19, 1.0)
			var p := _art_point(effect_anchor + Vector2(i * .065, -.04 * i))
			_glint(p, 4.0 + 5.0 * t, Color(1, .85, 1, a * pow(sin(t * PI), 4)))

	func _motif_seeds(a: float) -> void:
		var p := _art_point(effect_anchor)
		for i in range(3):
			var t := fposmod(phase + i * .12, 1.0)
			var center := p + Vector2((i - 1) * sin(t * PI) * 14, -sin(t * PI) * (7.0 + i * 4))
			var opacity := sin(t * PI) * a
			draw_circle(center, 2.2, Color(.97, .65, .24, opacity), true)
			draw_circle(center - Vector2(.5, .8), .65, Color(1, .96, .83, opacity), true)

	func _motif_marble(a: float) -> void:
		for i in range(5):
			var t := fposmod(phase - i * .055, 1.0)
			var uv := effect_anchor + Vector2(lerpf(-.16, .16, t), -sin(t * PI) * .045)
			draw_circle(_art_point(uv), 1.9, Color(.83, 1, 1, sin(t * PI) * a * (.75 - .11 * i)), true)

	func _motif_ball(a: float) -> void:
		var p := _art_point(effect_anchor)
		var hit := clampf((phase - .35) * 2.6, 0, 1)
		for i in range(5):
			var ray := Vector2.from_angle(-PI * .9 + i * .56)
			var start := p + ray * (3.0 + hit * 15.0)
			draw_line(start, start + ray * (5.0 - 3.0 * hit),
				Color(1, .79, .46, a * sin(hit * PI) * .85), 1.1, true)

	func _motif_pinball(a: float) -> void:
		var p := _art_point(effect_anchor + Vector2(lerpf(-.12, .12, phase), sin(phase * PI) * .045))
		var light := Color(.82, 1, .95, sin(phase * PI) * a * .62)
		draw_line(p + Vector2(-10, 4), p, Color(light, light.a * .5), 1.6, true)
		_glint(p, 4.0, light)

	func _motif_bubbles(a: float) -> void:
		for i in range(4):
			var t := fposmod(phase + i * .21, 1.0)
			var p := _art_point(effect_anchor + Vector2(i * .058, (1.0 - t) * .22))
			var r := 3.0 + i * .7
			var light := Color(.79, .98, 1, sin(t * PI) * a * .66)
			draw_arc(p, r, -2.85, .35, 16, light, 1.0, true)
			draw_circle(p - Vector2(r * .38, r * .35), 1.1, light, true)

	func _motif_bulbs(a: float) -> void:
		for i in range(7):
			var t := fposmod(phase - i * .105, 1.0)
			var lit := pow(maxf(0, sin(t * TAU)), 5)
			var p := _art_point(effect_anchor + Vector2(i * .092, -i * .003))
			draw_circle(p, 5.0, Color(1, .69, .25, lit * a * .28), true)
			draw_circle(p, 2.0, Color(1, .91, .61, lit * a * .84), true)

	func _motif_cloud(a: float) -> void:
		for i in range(3):
			var t := fposmod(phase + i * .22, 1.0)
			var p := _art_point(effect_anchor + Vector2(-t * .11, i * .023))
			draw_line(p - Vector2(16, -4), p, Color(.85, .97, 1, sin(t * PI) * a * .4), 1.25, true)

	# ------------------------------------------------------------ 动效驱动
	func set_hover(on: bool, immediate: bool = false) -> void:
		if hovered_now == on and not immediate:
			return
		hovered_now = on
		if hover_tween != null:
			hover_tween.kill()
			hover_tween = null
		if loop_tween != null:
			loop_tween.kill()
			loop_tween = null
		var target := 1.0 if on else 0.0
		if immediate or reduced:
			hover = target
			phase = 0.0
			queue_redraw()
			return
		hover_tween = create_tween()
		hover_tween.tween_method(_apply_hover, hover, target, .16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if on:
			loop_tween = create_tween().set_loops()
			loop_tween.tween_method(_apply_phase, 0.0, 1.0, 2.8)

	func _apply_hover(v: float) -> void:
		hover = v
		queue_redraw()

	func _apply_phase(v: float) -> void:
		phase = v
		queue_redraw()

	func reset_hover() -> void:
		set_hover(false, true)

	# ------------------------------------------------------------ 渐变
	## 顶点色四边形：比运行时生成 GradientTexture2D 稳，也不会在首帧画成白块。
	func _vgrad(rect: Rect2, top: Color, bottom: Color) -> void:
		draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]),
			PackedColorArray([top, top, bottom, bottom]))

	func _hgrad(rect: Rect2, left: Color, right: Color) -> void:
		draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]),
			PackedColorArray([left, right, right, left]))

	# ------------------------------------------------------------ 圆角
	func _round_corners(rect: Rect2, r: float, fill: Color) -> void:
		var rad := minf(r, minf(rect.size.x, rect.size.y) * .5)
		if rad <= .5:
			return
		_corner(Vector2(rect.position.x, rect.position.y), Vector2(1, 1), -PI * .5, rad, fill)
		_corner(Vector2(rect.end.x, rect.position.y), Vector2(-1, 1), 0.0, rad, fill)
		_corner(Vector2(rect.end.x, rect.end.y), Vector2(-1, -1), PI * .5, rad, fill)
		_corner(Vector2(rect.position.x, rect.end.y), Vector2(1, -1), PI, rad, fill)

	func _corner(corner: Vector2, inward: Vector2, start: float, r: float, fill: Color) -> void:
		var pivot := corner + inward * r
		var points := PackedVector2Array([corner])
		for step in range(7):
			var angle := start - PI * .5 * float(step) / 6.0
			points.append(pivot + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, fill)

	# ------------------------------------------------------------ 文本
	func label(parent: Node, size_px: int, ink: Color, outline: Color, outline_w: int) -> Label:
		var node := Label.new()
		node.add_theme_font_size_override("font_size", size_px)
		node.add_theme_color_override("font_color", ink)
		node.add_theme_color_override("font_outline_color", outline)
		node.add_theme_constant_override("outline_size", outline_w)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.clip_text = true
		node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		parent.add_child(node)
		return node


# ---------------------------------------------------------------- 普通项目

class Tile extends Base:
	## 底部信息带高度：标题 + 一行真实数据/项目说明。
	const PLATE := 58.0
	var title_label: Label
	var meta_label: Label
	var state_label: Label
	var title_text := ""
	var meta_text := ""
	var state_text := ""
	var resume_button: Button
	var checkpoint := 0
	var base_sizes: Array = [18, 12, 10]

	func _ready() -> void:
		title_label = label(self, 16, Color("fffaf0"), Color(accent_deep, .55), 4)
		title_label.name = "CardTitle"
		meta_label = label(self, 11, Color(1, 1, 1, .90), Color(accent_deep, .45), 3)
		meta_label.name = "CardMeta"
		state_label = label(self, 9, Color("ffeec4"), Color(accent_deep, .5), 3)
		state_label.name = "CardState"
		state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_layout()

	func _layout() -> void:
		if title_label == null:
			return
		title_label.position = Vector2(14, size.y - PLATE + 12)
		title_label.size = Vector2(size.x - 64, 24)
		meta_label.position = Vector2(14, size.y - 24)
		meta_label.size = Vector2(size.x - 62, 16)
		state_label.position = Vector2(size.x - 96, 12)
		state_label.size = Vector2(82, 18)

	func update_text(title: String, state: String, locked: bool, large_size: bool) -> void:
		var shade := Color(.62, .60, .56) if locked else Color.WHITE
		if title_text == title and state_text == state and dim == shade and big == large_size:
			return
		title_text = title
		state_text = state
		dim = shade
		big = large_size
		refresh_text()

	func refresh_text() -> void:
		if title_label == null:
			return
		var step := 2 if big else 0
		title_label.add_theme_font_size_override("font_size", base_sizes[0] + step)
		meta_label.add_theme_font_size_override("font_size", base_sizes[1] + step)
		state_label.add_theme_font_size_override("font_size", base_sizes[2] + step)
		title_label.text = title_text
		meta_label.text = meta_text
		state_label.text = state_text
		state_label.visible = not state_text.is_empty()
		_layout()
		queue_redraw()

	func _paint_scrim() -> void:
		var h := PLATE + 12.0
		var edge := size.x * .39
		_vgrad(Rect2(0, size.y - h, edge, h - 29), Color(accent_deep, 0), Color(accent_deep, scrim_strength))
		_vgrad(Rect2(0, size.y - 29, edge, 29), Color(accent_deep, scrim_strength), Color(accent_deep, .96))
		var mid := size.y - 29
		draw_polygon(PackedVector2Array([Vector2(edge, size.y - h), Vector2(size.x, size.y - h),
			Vector2(size.x, mid), Vector2(edge, mid)]),
			PackedColorArray([Color(accent_deep, 0), Color(accent_deep, 0),
			Color(accent_deep, .10), Color(accent_deep, scrim_strength)]))
		draw_polygon(PackedVector2Array([Vector2(edge, mid), Vector2(size.x, mid), size, Vector2(edge, size.y)]),
			PackedColorArray([Color(accent_deep, scrim_strength), Color(accent_deep, .10),
			Color(accent_deep, .24), Color(accent_deep, .96)]))

	func _paint_extra() -> void:
		if not state_text.is_empty():
			draw_style_box(Kit.paper(Color(accent_deep, .80), Color(accent, .55), 8, 1),
				Rect2(size.x - 104, 10, 90, 22))
			draw_circle(Vector2(size.x - 96, 21), 3.0, Color(accent))
		if hover > .01:
			var p := Vector2(size.x - 28, size.y - 28)
			draw_circle(p, 11.0, Color(accent_deep, .62 * hover))
			draw_polyline(PackedVector2Array([p + Vector2(-3, -4), p + Vector2(2, 0), p + Vector2(-3, 4)]),
				Color(1, 1, 1, .9 * hover), 1.7, true)

	func apply_large(flag: bool) -> void:
		big = flag
		refresh_text()


# ---------------------------------------------------------------- 精选推荐

class Feature extends Base:
	var slot := "hero"
	var panel_light := false
	var kicker := ""
	var blurb := ""
	var kicker_label: Label
	var title_label: Label
	var blurb_label: Label
	var stat_label: Label
	var action_label: Label
	var cta: Button
	var base_sizes: Array = [9, 32, 11, 11, 10]

	func _ready() -> void:
		kind = "feature"
		kicker_label = label(self, 9, Color("ffe9b8"), Color(accent_deep, .6), 3)
		kicker_label.name = "FeatureKicker"
		title_label = label(self, 32 if slot == "hero" else 21, Color("fffaf0"),
			Color(accent_deep, .55), 5 if slot == "hero" else 3)
		title_label.name = "FeatureTitle"
		title_label.theme_type_variation = "HeroTitle" if slot == "hero" else "CardTitle"
		blurb_label = label(self, 11, Color(1, 1, 1, .84), Color(accent_deep, .45), 3)
		stat_label = label(self, 11, Color("dff3ee"), Color(accent_deep, .45), 3)
		stat_label.name = "FeatureStat"
		action_label = label(self, 10, Color("e8c07a"), Color(accent_deep, .45), 3)
		action_label.name = "FeatureAction"
		_layout()

	func _layout() -> void:
		if title_label == null:
			return
		if slot == "hero":
			kicker_label.position = Vector2(26, 24)
			kicker_label.size = Vector2(300, 16)
			title_label.position = Vector2(24, 40)
			title_label.size = Vector2(size.x * .48, 46)
			blurb_label.position = Vector2(26, 94)
			blurb_label.size = Vector2(size.x * .44, 18)
			stat_label.position = Vector2(26, 118)
			stat_label.size = Vector2(size.x * .44, 18)
			if cta != null:
				cta.position = Vector2(24, size.y - 66)
				cta.size = Vector2(168, 42)
		else:
			var step := -9.0 if big else 0.0
			kicker_label.position = Vector2(18, 15)
			kicker_label.size = Vector2(size.x * .36, 14)
			title_label.position = Vector2(16, 28 + step)
			title_label.size = Vector2(size.x * .40, 35)
			blurb_label.position = Vector2(18, 64 + step)
			blurb_label.size = Vector2(size.x * .38, 16)
			stat_label.position = Vector2(18, 86 + step)
			stat_label.size = Vector2(size.x * .38, 16)
			action_label.position = Vector2(18, size.y - 26)
			action_label.size = Vector2(size.x * .36, 18)

	func set_panel_light(light: bool) -> void:
		panel_light = light and slot == "side"
		light = panel_light
		var ink := Color("1f4a63") if light else Color("fffaf0")
		title_label.add_theme_color_override("font_color", ink)
		title_label.add_theme_color_override("font_outline_color",
			Color(1, 1, 1, .55) if light else Color(accent_deep, .55))
		kicker_label.add_theme_color_override("font_color",
			Color(accent_deep, .82) if light else Color("ffe9b8"))
		kicker_label.add_theme_color_override("font_outline_color",
			Color(1, 1, 1, .5) if light else Color(accent_deep, .6))
		blurb_label.add_theme_color_override("font_color",
			Color("4c7086") if light else Color(1, 1, 1, .84))
		stat_label.add_theme_color_override("font_color",
			Color("2f6f8f") if light else Color("dff3ee"))
		action_label.add_theme_color_override("font_color",
			Color("2c6382") if light else Color("e8c07a"))
		var outline := Color(1, 1, 1, .38) if light else Color(accent_deep, .7)
		blurb_label.add_theme_color_override("font_outline_color", outline)
		stat_label.add_theme_color_override("font_outline_color", outline)

	func _cover_bounds() -> Rect2:
		if slot == "side":
			var start := size.x * .34
			return Rect2(start, 0, size.x - start, size.y)
		return super._cover_bounds()

	func _paint_scrim() -> void:
		if slot == "hero":
			# 左侧压深：标题、数据、按钮都在这一侧，右侧留给封面和小伙伴。
			# 左侧两段压深：文字区足够暗，右侧仍看得见封面。
			_hgrad(Rect2(0, 0, size.x * .34, size.y), Color(accent_deep, .86), Color(accent_deep, .60))
			_hgrad(Rect2(size.x * .34, 0, size.x * .30, size.y), Color(accent_deep, .60), Color(accent_deep, 0))
		else:
			var edge := _cover_bounds().position.x
			var tint := Color("eaf4fa") if panel_light else accent_deep
			draw_rect(Rect2(0, 0, edge + 1, size.y), tint)
			_hgrad(Rect2(edge, 0, size.x * .19, size.y), tint, Color(tint, 0))

	func _paint_extra() -> void:
		if slot == "side":
			# 次推荐右上角的箭头，告诉玩家整张卡都能点。
			var p := Vector2(size.x - 26, 26)
			draw_circle(p, 13.0, Color(1, 1, 1, .10 + .14 * hover))
			draw_polyline(PackedVector2Array([p + Vector2(-3, -5), p + Vector2(2, 0), p + Vector2(-3, 5)]),
				Color(1, 1, 1, .55 + .3 * hover), 1.8, true)

	func set_texts(kick: String, title: String, blurb_line: String, stat_line: String) -> void:
		kicker = kick
		if kicker_label == null:
			return
		kicker_label.text = kick
		kicker_label.visible = not kick.is_empty() and (slot == "hero" or not big)
		title_label.text = title
		blurb_label.text = blurb_line
		stat_label.text = stat_line

	func apply_large(flag: bool) -> void:
		big = flag
		if title_label == null:
			return
		_layout()
		kicker_label.visible = not kicker.is_empty() and (slot == "hero" or not flag)
		var step := 2 if flag else 0
		kicker_label.add_theme_font_size_override("font_size", base_sizes[0] + step)
		title_label.add_theme_font_size_override("font_size", (base_sizes[1] if slot == "hero" else 21) + step)
		blurb_label.add_theme_font_size_override("font_size", base_sizes[2] + step)
		stat_label.add_theme_font_size_override("font_size", base_sizes[3] + step)
		action_label.add_theme_font_size_override("font_size", base_sizes[4] + step)
