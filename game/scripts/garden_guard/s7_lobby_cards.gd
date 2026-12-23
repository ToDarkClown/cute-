extends RefCounted
## S7 游乐园卡片（V2 田园游园会）：主推荐（hero）、次推荐（side）与六个普通项目（tile）。
## 封面与悬停动效保持原样；外壳与文字底衬改用 V2 木相框、奶油便签、纸质门票与价签素材。

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")

# ---------------------------------------------------------------- 基础卡面

class Base extends Control:
	const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
	const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
	const Cards = preload("res://scripts/garden_guard/s7_lobby_cards.gd")

	var cover: Texture2D
	var accent := Color("6f8f4f")
	var accent_deep := Color("2f4a26")
	var motif := ""
	var focus := Vector2(.5, .5)
	var effect_anchor := Vector2(.65, .42)
	var scrim_strength := .86
	var radius := 12.0
	var backdrop := Color("f2f0dc")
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

	func _draw() -> void:
		if size.x < 8.0 or size.y < 8.0:
			return
		var bounds := _cover_bounds()
		_draw_cover(bounds)
		_paint_scrim()
		if cover != null and hover > .002 and not reduced:
			_draw_motif()
		_paint_extra()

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

	# ------------------------------------------------------------ 渐变与圆角
	func _hgrad(rect: Rect2, left: Color, right: Color) -> void:
		draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]),
			PackedColorArray([left, right, right, left]))

	func _round_top_corners(rect: Rect2, r: float, fill: Color) -> void:
		var rad := minf(r, minf(rect.size.x, rect.size.y) * .5)
		if rad <= .5:
			return
		_corner(Vector2(rect.position.x, rect.position.y), Vector2(1, 1), -PI * .5, rad, fill)
		_corner(Vector2(rect.end.x, rect.position.y), Vector2(-1, 1), 0.0, rad, fill)

	func _corner(corner: Vector2, inward: Vector2, start: float, r: float, fill: Color) -> void:
		var pivot := corner + inward * r
		var points := PackedVector2Array([corner])
		for step in range(7):
			var angle := start - PI * .5 * float(step) / 6.0
			points.append(pivot + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, fill)

	# ------------------------------------------------------------ 文本
	func label(parent: Node, size_px: int, ink: Color) -> Label:
		var node := Label.new()
		node.add_theme_font_size_override("font_size", size_px)
		node.add_theme_color_override("font_color", ink)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.clip_text = true
		node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		parent.add_child(node)
		return node


# ---------------------------------------------------------------- 普通项目（门票卡）

class Tile extends Base:
	const PLATE := 46.0
	var title_label: Label
	var meta_label: Label
	var state_label: Label
	var title_text := ""
	var meta_text := ""
	var state_text := ""
	var is_locked := false
	var resume_button: Button
	var checkpoint := 0
	var base_sizes: Array = [18, 12, 10]
	var accent_bar_style: StyleBoxFlat
	static var _fence_box: StyleBoxTexture

	func _ready() -> void:
		accent_bar_style = Kit.borderless(accent, 2)
		title_label = label(self, 18, Journal.INK)
		title_label.name = "CardTitle"
		title_label.theme_type_variation = "CardTitle"
		meta_label = label(self, 12, Kit.INK_MUTED)
		meta_label.name = "CardMeta"
		state_label = label(self, 10, Kit.INK_MUTED)
		state_label.name = "CardState"
		state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		state_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_layout()

	func _cover_bounds() -> Rect2:
		return Rect2(4, 4, size.x - 8, size.y - 50)

	func _layout() -> void:
		if title_label == null:
			return
		title_label.position = Vector2(24, size.y - PLATE + (0.0 if big else 1.0))
		title_label.size = Vector2(size.x - 90, 28 if big else 26)
		meta_label.position = Vector2(25, size.y - (21 if big else 20))
		meta_label.size = Vector2(size.x - 90, 20 if big else 17)
		if is_locked:
			state_label.position = Vector2(size.x - 66, 10)
			state_label.size = Vector2(50, 22)
		else:
			state_label.position = Vector2(size.x - 78, 10)
			state_label.size = Vector2(64, 22)

	func update_text(title: String, state: String, locked: bool, large_size: bool) -> void:
		var shade := Color(.66, .64, .60) if locked else Color.WHITE
		if title_text == title and state_text == state and is_locked == locked and dim == shade and big == large_size:
			return
		title_text = title
		state_text = state
		is_locked = locked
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
		title_label.add_theme_color_override("font_color", Kit.INK_MUTED if is_locked else Journal.INK)
		state_label.add_theme_color_override("font_color", _state_ink())
		title_label.text = title_text
		meta_label.text = meta_text
		state_label.text = state_text
		state_label.visible = not state_text.is_empty()
		if accent_bar_style != null:
			accent_bar_style.bg_color = Color("c9bba3") if is_locked else accent
		_layout()
		queue_redraw()

	func _state_tag_id() -> String:
		if is_locked or state_text == "未解锁":
			return "scene/lobby/lobby_tag_muted"
		if state_text == "进行中":
			return "scene/lobby/lobby_tag_leaf"
		if state_text == "待开卡包":
			return "scene/lobby/lobby_tag_lilac"
		return "scene/lobby/lobby_tag_wheat"

	func _state_ink() -> Color:
		if is_locked or state_text == "未解锁":
			return Kit.INK_MUTED
		if state_text == "进行中":
			return Color("4f6b39")
		if state_text == "待开卡包":
			return Color("7e62a6")
		return Color("8a6414")

	func _paint_scrim() -> void:
		var bounds := _cover_bounds()
		_round_top_corners(bounds, 12.0, backdrop)
		if is_locked:
			draw_rect(bounds, Color("f2f0dc", 0.30))
			if _fence_box == null:
				var base := Journal.style("scene/lobby/lobby_lock_fence")
				if base != null:
					_fence_box = base.duplicate() as StyleBoxTexture
					# 原图宽 113px（左缘 1px 透明），裁出 112px 周期无缝平铺。
					_fence_box.region_rect = Rect2(1, 0, 112, 32)
			if _fence_box != null:
				draw_style_box(_fence_box, Rect2(4, 64, size.x - 8, 32))
			var lock_badge := Journal.texture("scene/lobby/lobby_lock_badge")
			if lock_badge != null:
				draw_texture_rect(lock_badge, Rect2((size.x - 40.0) * .5, 26.0, 40.0, 46.0), false)

	func _paint_extra() -> void:
		var shell_id := "scene/lobby/lobby_ticket_locked" if is_locked else (
			"scene/lobby/lobby_ticket_hover" if hover > .5 else "scene/lobby/lobby_ticket")
		var shell := Journal.style(shell_id)
		if shell != null:
			draw_style_box(shell, Rect2(Vector2.ZERO, size))
		if accent_bar_style != null:
			draw_style_box(accent_bar_style, Rect2(12, size.y - PLATE + 9, 4, 28))
		if not state_text.is_empty():
			var tag_box := Journal.style(_state_tag_id())
			if tag_box != null:
				draw_style_box(tag_box, Rect2(size.x - 100.0, 10.0, 88.0, 22.0))
			if is_locked:
				var lock_icon := Journal.texture("mono/lock")
				if lock_icon != null:
					draw_texture_rect(lock_icon, Rect2(size.x - 74.0, 15.0, 11.0, 11.0), false, Kit.INK_MUTED)
		if not is_locked and hover > .01:
			var go := Journal.texture("scene/lobby/lobby_go_hover")
			if go != null:
				draw_texture_rect(go, Rect2(size.x - 48.0, size.y - 39.0, 34.0, 35.0), false, Color(1, 1, 1, hover))

	func apply_large(flag: bool) -> void:
		big = flag
		refresh_text()


# ---------------------------------------------------------------- 精选推荐（木相框 + 奶油便签）

class Feature extends Base:
	var slot := "hero"
	var side_index := 0
	var panel_light := false
	var kicker := ""
	var blurb := ""
	var kicker_label: Label
	var title_label: Label
	var blurb_label: Label
	var stat_label: Label
	var action_label: Label
	var cta: Button
	var resume_button: Button
	var checkpoint := 1
	var base_sizes: Array = [11, 34, 12, 11, 12]
	static var _frame_normal: StyleBoxTexture
	static var _frame_hover: StyleBoxTexture

	func _ready() -> void:
		kind = "feature"
		kicker_label = label(self, 11 if slot == "hero" else 10, Color("fffaf2") if slot == "hero" else Color("c2704a"))
		kicker_label.name = "FeatureKicker"
		if slot == "hero":
			kicker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			kicker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title_label = label(self, 34 if slot == "hero" else 21, Journal.INK)
		title_label.name = "FeatureTitle"
		title_label.theme_type_variation = "HeroTitle" if slot == "hero" else "CardTitle"
		blurb_label = label(self, 12 if slot == "hero" else 11, Kit.INK_SOFT)
		stat_label = label(self, 11, Color("7a5a14"))
		stat_label.name = "FeatureStat"
		action_label = label(self, 12, Color("4f6b39"))
		action_label.name = "FeatureAction"
		action_label.theme_type_variation = "CardTitle"
		action_label.visible = slot != "hero"
		_layout()

	func _text_width(node: Label, text_value: String) -> float:
		if node == null or text_value.is_empty():
			return 0.0
		var f := node.get_theme_font("font")
		if f == null:
			f = ThemeDB.fallback_font
		var fsize := node.get_theme_font_size("font_size")
		return f.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x

	func _hero_note_metrics() -> Dictionary:
		var blurb_w := _text_width(blurb_label, blurb_label.text)
		var stat_w := _text_width(stat_label, stat_label.text)
		# 单行优先在可容宽度内自适应放宽便签；若仍超出单行容量，则切两行胶囊避免省略截断。
		var note_w := clampf(maxf(244.0, maxf(blurb_w + 38.0, stat_w + 56.0)), 244.0, 276.0)
		var max_stat_w := note_w - 56.0
		var wrap_stat := stat_w > max_stat_w
		var pill_w := clampf(stat_w + 36.0, 96.0, note_w - 22.0) if not wrap_stat else (note_w - 22.0)
		var pill_h := 42.0 if wrap_stat else (26.0 if big else 24.0)
		return {
			"note_w": note_w,
			"max_stat_w": max_stat_w,
			"wrap_stat": wrap_stat,
			"pill_w": pill_w,
			"pill_h": pill_h,
		}

	func _side_note_metrics() -> Dictionary:
		var title_w := _text_width(title_label, title_label.text)
		var blurb_w := _text_width(blurb_label, blurb_label.text)
		var action_w := _text_width(action_label, action_label.text)
		var max_w := maxf(title_w, maxf(blurb_w, action_w))
		var note_w := clampf(maxf(190.0, max_w + 30.0), 190.0, 228.0)
		var text_w := note_w - 26.0
		var wrap_blurb := blurb_w > text_w
		return {
			"note_w": note_w,
			"text_w": text_w,
			"wrap_blurb": wrap_blurb,
		}

	func _layout() -> void:
		if title_label == null:
			return
		if slot == "hero":
			var m := _hero_note_metrics()
			var note_w: float = m.note_w
			var wrap_stat: bool = m.wrap_stat
			var pill_h: float = m.pill_h
			kicker_label.position = Vector2(40, 43)
			kicker_label.size = Vector2(104, 20)
			title_label.position = Vector2(32, 74)
			title_label.size = Vector2(note_w - 28.0, 48)
			blurb_label.position = Vector2(34, 126)
			blurb_label.size = Vector2(note_w - 32.0, 22 if big else 20)
			stat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap_stat else TextServer.AUTOWRAP_OFF
			stat_label.clip_text = not wrap_stat
			stat_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if wrap_stat else TextServer.OVERRUN_TRIM_ELLIPSIS
			stat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			stat_label.position = Vector2(52, 151)
			stat_label.size = Vector2(m.max_stat_w + 4.0, pill_h)
			if cta != null:
				cta.position = Vector2(32, size.y - 82)
				cta.size = Vector2(176, 44)
		else:
			var m := _side_note_metrics()
			var text_w: float = m.text_w
			var wrap_blurb: bool = m.wrap_blurb
			kicker_label.position = Vector2(26, 20)
			kicker_label.size = Vector2(text_w, 16)
			if big:
				title_label.position = Vector2(25, 22 if wrap_blurb else 28)
				title_label.size = Vector2(text_w + 2.0, 34)
				blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap_blurb else TextServer.AUTOWRAP_OFF
				blurb_label.clip_text = not wrap_blurb
				blurb_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if wrap_blurb else TextServer.OVERRUN_TRIM_ELLIPSIS
				blurb_label.position = Vector2(26, 58 if wrap_blurb else 67)
				blurb_label.size = Vector2(text_w, 38 if wrap_blurb else 22)
			else:
				title_label.position = Vector2(25, 36)
				title_label.size = Vector2(text_w + 2.0, 34)
				blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap_blurb else TextServer.AUTOWRAP_OFF
				blurb_label.clip_text = not wrap_blurb
				blurb_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if wrap_blurb else TextServer.OVERRUN_TRIM_ELLIPSIS
				blurb_label.position = Vector2(26, 70 if wrap_blurb else 73)
				blurb_label.size = Vector2(text_w, 30 if wrap_blurb else 18)
			stat_label.position = Vector2(26, 90)
			stat_label.size = Vector2(text_w, 16)
			action_label.position = Vector2(26, 99 if big else 98)
			action_label.size = Vector2(text_w, 24 if big else 22)

	func set_panel_light(light: bool) -> void:
		panel_light = light and slot == "side"
		if slot == "side":
			kicker_label.add_theme_color_override("font_color", Color("5d8792") if panel_light else Color("c2704a"))
			title_label.add_theme_color_override("font_color", Journal.INK)
			blurb_label.add_theme_color_override("font_color", Kit.INK_SOFT)
			stat_label.add_theme_color_override("font_color", Color("7a5a14"))
			action_label.add_theme_color_override("font_color", Color("4f6b39"))

	func _cover_bounds() -> Rect2:
		if slot == "side":
			return Rect2(200, 6, size.x - 206, size.y - 12)
		return Rect2(6, 6, size.x - 12, size.y - 12)

	func _paint_scrim() -> void:
		if slot == "side":
			var tint := Color("d6e9f2") if panel_light else accent_deep
			var solid_end := maxf(204.0, 12.0 + float(_side_note_metrics().note_w) + 2.0)
			draw_rect(Rect2(6, 6, solid_end - 6.0, size.y - 12), tint)
			_hgrad(Rect2(solid_end, 6, 108, size.y - 12), tint, Color(tint, 0))

	func _wood_frame(hovered: bool) -> StyleBoxTexture:
		if _frame_normal == null:
			var bn := Journal.style("scene/lobby/lobby_frame_wood")
			if bn != null:
				_frame_normal = bn.duplicate() as StyleBoxTexture
				_frame_normal.draw_center = false
		if _frame_hover == null:
			var bh := Journal.style("scene/lobby/lobby_frame_wood_hover")
			if bh != null:
				_frame_hover = bh.duplicate() as StyleBoxTexture
				_frame_hover.draw_center = false
		return _frame_hover if hovered else _frame_normal

	func _paint_extra() -> void:
		var frame := _wood_frame(hover > .5)
		if slot == "hero":
			var m := _hero_note_metrics()
			if frame != null:
				draw_style_box(frame, Rect2(Vector2.ZERO, size))
			var note := Journal.style("scene/lobby/lobby_note")
			if note != null:
				draw_style_box(note, Rect2(16, 26, m.note_w, 248))
			if not kicker.is_empty():
				var ribbon := Journal.style("scene/lobby/lobby_ribbon_s")
				if ribbon != null:
					draw_style_box(ribbon, Rect2(28, 40, 128, 28))
			if stat_label != null and not stat_label.text.is_empty():
				var pill := Journal.style("pill_wheat")
				var pill_h: float = m.pill_h
				if pill != null:
					draw_style_box(pill, Rect2(30, 151, m.pill_w, pill_h))
				var trophy := Journal.texture("color/trophy")
				if trophy != null:
					draw_texture_rect(trophy, Rect2(36, 151.0 + (pill_h - 13.0) * .5, 13, 13), false)
		else:
			var m := _side_note_metrics()
			if frame != null:
				draw_style_box(frame, Rect2(Vector2.ZERO, size))
			var note_id := "scene/lobby/lobby_note_rose" if (panel_light or side_index == 1) else "scene/lobby/lobby_note_wheat"
			var note := Journal.style(note_id)
			if note != null:
				draw_style_box(note, Rect2(12, 12, m.note_w, 117))

	func set_texts(kick: String, title: String, blurb_line: String, stat_line: String) -> void:
		kicker = kick
		if kicker_label == null:
			return
		kicker_label.text = kick
		kicker_label.visible = not kick.is_empty() and (slot == "hero" or not big)
		title_label.text = title
		blurb_label.text = blurb_line
		stat_label.text = stat_line
		stat_label.visible = not stat_line.is_empty() and slot == "hero"
		_layout()
		queue_redraw()

	func apply_large(flag: bool) -> void:
		big = flag
		if title_label == null:
			return
		kicker_label.visible = not kicker.is_empty() and (slot == "hero" or not flag)
		var step := 2 if flag else 0
		kicker_label.add_theme_font_size_override("font_size", (base_sizes[0] if slot == "hero" else 10) + step)
		title_label.add_theme_font_size_override("font_size", (base_sizes[1] if slot == "hero" else 21) + step)
		blurb_label.add_theme_font_size_override("font_size", (base_sizes[2] if slot == "hero" else 11) + step)
		stat_label.add_theme_font_size_override("font_size", base_sizes[3] + step)
		action_label.add_theme_font_size_override("font_size", base_sizes[4] + step)
		_layout()
		queue_redraw()
