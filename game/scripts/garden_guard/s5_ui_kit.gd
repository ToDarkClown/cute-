extends RefCounted
## S5 主线与游乐园共用的视觉令牌。
## 旧变体与手账变体共用字体和字号。界面通过显式变体采用新皮肤。

const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")

const INK := Color("4a3221")
const INK_SOFT := Color("6b5038")
const INK_MUTED := Color("8b7457")
const PAPER := Color("fff8e9")
const PAPER_WARM := Color("fbf1dd")
const PAPER_DEEP := Color("f3e6cd")
const CREAM := Color("fffaf0")
const BORDER := Color("e0cbaa")
const BORDER_STRONG := Color("c6a67c")
const LEAF := Color("6f8f4f")
const LEAF_DARK := Color("4f6b39")
const LEAF_SOFT := Color("edf3de")
const CLAY := Color("c2704a")
const CLAY_DARK := Color("9c5232")
const WHEAT := Color("e2bd76")
const GOLD := Color("c9a24a")
const COIN_INK := Color("896007")
const COIN_LIGHT := Color("ffd36d")
const SKY := Color("8fb6bf")
const ROSE := Color("c98a86")
const DANGER := Color("b4553c")
const DISABLED_BG := Color("efe9dc")
const SHADOW := Color(0.30, 0.20, 0.12, 0.16)

static var _fonts: Dictionary = {}
static var _icons: Dictionary = {}

# ---------------------------------------------------------------- styleboxes

static func paper(fill: Color = PAPER, border: Color = BORDER, radius: int = 11, width: int = 1, shadow: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	if shadow > 0:
		style.shadow_color = SHADOW
		style.shadow_size = shadow
		style.shadow_offset = Vector2(0, 2)
	return style

static func borderless(fill: Color = Color.TRANSPARENT, radius: int = 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(0)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	return style

static func outline(border: Color, radius: int = 11, width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	return style

static func pill(fill: Color, border: Color = Color.TRANSPARENT, radius: int = 8) -> StyleBoxFlat:
	var style := paper(fill, border, radius, 0 if border.a <= 0.0 else 1)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	return style

static func dashed_border(fill: Color, border: Color, radius: int = 11) -> StyleBoxFlat:
	var style := paper(fill, border, radius, 1)
	style.anti_aliasing = true
	return style

# ---------------------------------------------------------------- typography

static func font(base: Font, weight: float) -> Font:
	if base == null:
		return null
	var key := "%d:%.2f" % [base.get_instance_id(), weight]
	if _fonts.has(key):
		return _fonts[key]
	var bold := FontVariation.new()
	bold.base_font = base
	bold.variation_embolden = weight
	_fonts[key] = bold
	return bold

# ---------------------------------------------------------------- variations

static func install(theme: Theme, large: bool = false) -> void:
	if theme == null:
		return
	var step := 2 if large else 0
	var regular: Font = theme.default_font
	var font_id := regular.get_instance_id() if regular != null else 0
	var install_key := [step, font_id]
	if theme.get_meta(&"s5_kit_install", []) == install_key:
		return
	var blocked := theme.is_blocking_signals()
	theme.set_block_signals(true)
	var bold := font(regular, .55)
	_label(theme, "Overline", regular, 10 + step, INK_MUTED)
	_label(theme, "Meta", regular, 11 + step, INK_MUTED)
	_label(theme, "SectionTitle", bold, 15 + step, INK)
	_label(theme, "CardTitle", bold, 15 + step, INK)
	_label(theme, "HeroTitle", bold, 25 + step, INK)
	_label(theme, "BigNumber", bold, 17 + step, INK)
	_button(theme, "NavChip", regular, 14 + step, INK, {
		"normal": paper(PAPER, BORDER, 11, 1),
		"hover": paper(Color("fffdf6"), BORDER_STRONG, 11, 1),
		"pressed": paper(Color("f3e4c9"), BORDER_STRONG, 11, 1),
		"disabled": paper(DISABLED_BG, BORDER, 11, 1),
		"focus": outline(LEAF, 11, 2),
	})
	_button(theme, "ManageButton", regular, 14 + step, INK, {
		"normal": _manage_button_style(PAPER, BORDER),
		"hover": _manage_button_style(Color("fffdf6"), BORDER_STRONG),
		"pressed": _manage_button_style(Color("f3e4c9"), BORDER_STRONG),
		"hover_pressed": _manage_button_style(Color("f3e4c9"), BORDER_STRONG),
		"disabled": _manage_button_style(DISABLED_BG, BORDER),
		"focus": outline(LEAF, 11, 2),
	})
	if not theme.has_meta(&"s5_kit_install"):
		theme.set_constant("h_separation", "ManageButton", 6)
	_button(theme, "GroupPanel", regular, 13 + step, INK, {
		"normal": paper(PAPER_DEEP, BORDER, 12, 1, 2),
		"hover": paper(PAPER_DEEP, BORDER, 12, 1, 2),
		"pressed": paper(PAPER_DEEP, BORDER, 12, 1, 2),
		"disabled": paper(PAPER_DEEP, BORDER, 12, 1, 2),
		"focus": outline(LEAF, 12, 1),
	})
	_button(theme, "GroupSegment", regular, 13 + step, INK, {
		"normal": borderless(Color.TRANSPARENT, 9),
		"hover": borderless(Color("f6e8cd"), 9),
		"pressed": borderless(Color("ecd8b6"), 9),
		"disabled": borderless(Color.TRANSPARENT, 9),
		"focus": outline(LEAF, 9, 1),
	})
	_button(theme, "QuietIcon", regular, 15 + step, INK_SOFT, {
		"normal": borderless(Color.TRANSPARENT, 8),
		"hover": borderless(Color("f0e3ca"), 8),
		"pressed": borderless(Color("e6d4b4"), 8),
		"disabled": borderless(Color.TRANSPARENT, 8),
		"focus": outline(LEAF, 8, 1),
	})
	_button(theme, "ArcadeCTA", bold, 20 + step, Color("fff6e4"), {
		"normal": _cta_style(Color("c2704a"), Color("a45736"), 6),
		"hover": _cta_style(Color("cd7d55"), Color("ab5c39"), 8),
		"pressed": _cta_style(Color("a85a38"), Color("8d4628"), 2),
		"disabled": _cta_style(Color("d8c6ac"), Color("c3ad8f"), 0),
		"focus": outline(Color("f7dfa9"), 14, 2),
	})
	_button(theme, "PrimaryAction", bold, 20 + step, Color("fff7e6"), {
		"normal": _cta_style(Color("6f8f4f"), Color("55703a"), 5),
		"hover": _cta_style(Color("7c9d59"), Color("5c7a3f"), 7),
		"pressed": _cta_style(Color("5f7d45"), Color("4a6334"), 2),
		"disabled": _cta_style(Color("cfc9b8"), Color("bab29c"), 0),
		"focus": outline(Color("f4e2ac"), 12, 2),
	})
	_button(theme, "SkillButton", regular, 13 + step, INK, {
		"normal": paper(PAPER, BORDER, 10, 1),
		"hover": paper(Color("fffdf6"), BORDER_STRONG, 10, 1, 2),
		"pressed": paper(Color("f2e3c6"), BORDER_STRONG, 10, 1),
		"disabled": paper(Color("eee8db"), Color("d8cdb8"), 10, 1),
		"focus": outline(LEAF, 10, 2),
	})
	_button(theme, "SidebarStrip", regular, 13 + step, INK, {
		"normal": paper(PAPER, BORDER, 10, 1, 1),
		"hover": paper(Color("fffdf6"), BORDER_STRONG, 10, 1, 2),
		"pressed": paper(Color("f2e3c6"), BORDER_STRONG, 10, 1),
		"disabled": paper(Color("f0eadd"), BORDER, 10, 1),
		"focus": outline(LEAF, 10, 2),
	})
	_button(theme, "GhostButton", regular, 11 + step, INK_SOFT, {
		"normal": borderless(Color.TRANSPARENT, 7),
		"hover": borderless(Color("f3e7d1"), 7),
		"pressed": borderless(Color("ead9ba"), 7),
		"disabled": borderless(Color.TRANSPARENT, 7),
		"focus": outline(LEAF, 7, 1),
	})
	_button(theme, "HubTab", regular, 14 + step, INK_SOFT, {
		"normal": borderless(Color.TRANSPARENT, 9),
		"hover": borderless(Color("f1e5ce"), 9),
		"pressed": borderless(Color("f7ecd8"), 9),
		"disabled": borderless(Color.TRANSPARENT, 9),
		"focus": outline(LEAF, 9, 2),
	})
	_button(theme, "HubBack", regular, 13 + step, INK, {
		"normal": paper(PAPER, BORDER, 10, 1, 2),
		"hover": paper(Color("fffdf6"), BORDER_STRONG, 10, 1, 3),
		"pressed": paper(Color("f1e2c6"), BORDER_STRONG, 10, 1),
		"disabled": paper(DISABLED_BG, BORDER, 10, 1),
		"focus": outline(LEAF, 10, 2),
	})
	Journal.install(theme)
	theme.set_meta(&"s5_kit_install", install_key)
	theme.set_block_signals(blocked)
	if not blocked:
		theme.emit_changed()

static func _label(theme: Theme, name: String, font_value: Font, size: int, color: Color) -> void:
	theme.set_type_variation(name, "Label")
	theme.set_font("font", name, font_value)
	theme.set_font_size("font_size", name, size)
	theme.set_color("font_color", name, color)

static func _button(theme: Theme, name: String, font_value: Font, size: int, color: Color, styles: Dictionary) -> void:
	var installed := theme.has_meta(&"s5_kit_install")
	theme.set_type_variation(name, "Button")
	theme.set_font("font", name, font_value)
	theme.set_font_size("font_size", name, size)
	if installed:
		return
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, name, color)
	theme.set_color("font_disabled_color", name, Color("9a8b75"))
	theme.set_color("icon_normal_color", name, Color.WHITE)
	theme.set_color("icon_hover_color", name, Color.WHITE)
	theme.set_color("icon_pressed_color", name, Color.WHITE)
	theme.set_color("icon_disabled_color", name, Color(.72, .68, .62, .8))
	for state in styles:
		theme.set_stylebox(state, name, styles[state])

static func _cta_style(fill: Color, edge: Color, shadow: int) -> StyleBoxFlat:
	var style := paper(fill, edge, 14, 1, shadow)
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style

static func _manage_button_style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := paper(fill, edge, 11, 1)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style

# ---------------------------------------------------------------- icons

static func gamepad_icon(px: int = 64) -> Texture2D:
	var key := "pad:%d" % px
	if _icons.has(key):
		return _icons[key]
	var image := _paint(px, func(p: Vector2, scale: float) -> Color: return _gamepad_pixel(p, scale))
	var texture := ImageTexture.create_from_image(image)
	_icons[key] = texture
	return texture

static func coin_icon(px: int = 40) -> Texture2D:
	var key := "coin:%d" % px
	if _icons.has(key):
		return _icons[key]
	var image := _paint(px, func(p: Vector2, scale: float) -> Color: return _coin_pixel(p, scale))
	var texture := ImageTexture.create_from_image(image)
	_icons[key] = texture
	return texture

static func _paint(px: int, painter: Callable) -> Image:
	var image := Image.create(maxi(px, 8), maxi(px, 8), false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var scale := float(maxi(px, 8))
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color: Color = painter.call(Vector2((x + .5) / scale, (y + .5) / scale), scale)
			if color.a > .003:
				image.set_pixel(x, y, color)
	return image

static func _gamepad_pixel(p: Vector2, scale: float) -> Color:
	var body := minf(
		_sd_box(p, Vector2(.5, .50), Vector2(.39, .175), .155),
		minf(p.distance_to(Vector2(.265, .66)) - .175, p.distance_to(Vector2(.735, .66)) - .175))
	var outer := _cover(body + .052, scale)
	var inner := _cover(body, scale)
	var color := Color(0, 0, 0, 0)
	color = _over(color, Color("6b4a32"), outer)
	color = _over(color, Color("d18457"), inner)
	# Sunlit top half.
	var band := inner * _cover(.50 - p.y, scale, 0.0) * .35
	color = _over(color, Color("e8a274"), band)
	# D-pad.
	var dpad := minf(
		_sd_box(p, Vector2(.285, .505), Vector2(.043, .105), .018),
		_sd_box(p, Vector2(.285, .505), Vector2(.105, .043), .018))
	color = _over(color, Color("fff4dc"), _cover(dpad, scale))
	# Two face buttons.
	color = _over(color, Color("f6d792"), _cover(p.distance_to(Vector2(.655, .462)) - .048, scale))
	color = _over(color, Color("a9cdd6"), _cover(p.distance_to(Vector2(.745, .556)) - .048, scale))
	# Sprout on top, matching the garden motif.
	var stem := _sd_box(p, Vector2(.5, .283), Vector2(.013, .05), .012)
	color = _over(color, Color("7fa05c"), _cover(stem, scale))
	color = _over(color, Color("88a862"), _cover(_sd_ellipse(p, Vector2(.462, .245), Vector2(.05, .028), -.55), scale))
	color = _over(color, Color("9ab873"), _cover(_sd_ellipse(p, Vector2(.545, .248), Vector2(.05, .026), .5), scale))
	return color

static func _coin_pixel(p: Vector2, scale: float) -> Color:
	# Mirrors cute_kit/icons/color/coin.svg at high resolution for large hero displays.
	var rel := p - Vector2(.5, .5)
	var dist := rel.length()
	var color := Color(0, 0, 0, 0)
	var stroke := Color("5b3d27")
	color = _over(color, stroke, _cover(dist - .425, scale))
	color = _over(color, Color("ffd36d"), _cover(dist - .342, scale))
	var ring := absf(dist - .204) - .031
	color = _over(color, stroke, _cover(ring, scale) * .45)
	var bar := _sd_box(p, Vector2(.5, .5), Vector2(.042, .133), .041)
	color = _over(color, stroke, _cover(bar, scale))
	var angle := atan2(rel.y, rel.x)
	var a0 := -2.80
	var a1 := -2.01
	var arc_d := absf(dist - .283) if angle >= a0 and angle <= a1 else minf(
		rel.distance_to(Vector2(cos(a0), sin(a0)) * .283),
		rel.distance_to(Vector2(cos(a1), sin(a1)) * .283))
	color = _over(color, Color.WHITE, _cover(arc_d - .035, scale) * .78)
	var dot := p.distance_to(Vector2(.480, .218)) - .031
	color = _over(color, Color.WHITE, _cover(dot, scale) * .85)
	return color

static func _sd_box(p: Vector2, center: Vector2, half: Vector2, radius: float) -> float:
	var q := (p - center).abs() - half + Vector2(radius, radius)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius

static func _sd_ellipse(p: Vector2, center: Vector2, radius: Vector2, angle: float) -> float:
	var local := (p - center).rotated(-angle)
	return (Vector2(local.x / radius.x, local.y / radius.y)).length() - 1.0

static func _cover(distance: float, scale: float, offset: float = .5) -> float:
	return clampf(offset - distance * scale, 0.0, 1.0)

static func _over(base: Color, tint: Color, amount: float) -> Color:
	var a := clampf(amount, 0.0, 1.0)
	if a <= 0.0:
		return base
	var out_a := a + base.a * (1.0 - a)
	if out_a <= 0.0001:
		return Color(0, 0, 0, 0)
	var rgb := (Vector3(tint.r, tint.g, tint.b) * a + Vector3(base.r, base.g, base.b) * base.a * (1.0 - a)) / out_a
	return Color(rgb.x, rgb.y, rgb.z, out_a)
