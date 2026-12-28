extends Control
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")
## 单张卡牌。外层 SubViewportContainer 负责透视（翻面 + 倾斜），
## 卡面材质、纹章、插画和文字依次绘制，鼠标视差只移动插画和纹章。
## SubViewport 不在主场景的主题继承链上，所以卡面文字必须显式给字体。
signal clicked(view)
signal flip_completed(data)
signal charge_started(data)
signal card_hovered(view)

const PerspectiveShader = preload("res://scripts/card_pack/shaders/perspective.gdshader")
const GardenPrint = preload("res://scripts/card_pack/shaders/garden_print.gdshader")
const FoilShader = preload("res://scripts/card_pack/shaders/holographic_foil.gdshader")
const CardArt = preload("res://scripts/card_pack/card_art.gd")
const Crest = preload("res://scripts/card_pack/card_crest.gd")
const CoinIcon = preload("res://scripts/card_pack/coin_icon.gd")
const CARD_SIZE := Vector2(280, 392)
const FOCUS_SCALE := 1.15
const SUPERSAMPLE := 2.0
const MAX_TILT_DEG := 10.0
static var shared_back: ImageTexture
static var _back_pattern_cache: ImageTexture
static var _back_overlay_cache: ImageTexture
static var _back_art: Texture2D
static var _back_art_loaded := false
var motion_enabled := true
const FONT_PATH := "res://assets/fonts/noto_sans_cjk_sc_regular.otf"
const ART_AREA := CardArt.FACE_AREA
const PAPERS := [
	Color("fff7e8"), Color("edf7e5"), Color("e5f1fc"), Color("f4ecf9"), Color("fff2ce"),
]
const RIMS := [
	Color("aa957c"), Color("66ad7b"), Color("548fc5"), Color("986ac2"), Color("ce953a"),
]
const STAR_INKS := [
	Color("756656"), Color("357452"), Color("2d6399"), Color("7442a3"), Color("9b6117"),
]

const HALO_STRENGTHS := [0.0, 0.08, 0.13, 0.17, 0.24]

var data: Resource
var is_flipping := false
var is_revealed := false
var is_inspecting := false
var is_dimmed := false
var live := true

var _built := false
var _surface: Control
var _persp: SubViewportContainer
var _sv: SubViewport
var _canvas: Control
var _back: Control
var _front: Control
var _medallion: Control
var _art_home := Vector2.ZERO
var _portrait_plate: Panel
var _art: TextureRect
var _foil: ColorRect
var _glow: Panel
var _new_badge: PanelContainer
var _new_badge_tween: Tween
var is_new_copy := false
var _price: Label
var _aura: Array = []
var _art_shadow: TextureRect
var _price_row: HBoxContainer
var _price_coin: TextureRect
var defer_price_reveal := false
var _title: Label
var _stars: Label
var _role: Label
var _kind: Label
var _rarity: Label
var _persp_mat: ShaderMaterial
var _foil_mat: ShaderMaterial
var _flip_deg := 180.0
var _flip_tween: Tween
var _tilt := Vector2.ZERO
var _tilt_target := Vector2.ZERO
var _ui_font: Font
var _last_tilt := Vector2(99, 99)
var _last_attention := -1.0
var _fan_hover_enabled := false
var _hovered := false
var _hover_pointer := Vector2.ZERO
var _hover_tween: Tween
var _fan_z := 0
var _hover_progress := 0.0
var _light_time := 0.0
var _glow_override := -1.0
var _glow_color := Color.WHITE
## 放大检视时按住拖动会一直在看倾斜，不能一按就收回；只有"快速按下又松开且没移动"才算单击
var _pressing := false
var _drag_hold := false
var _press_pos := Vector2.ZERO
var _press_ms := 0
const CLICK_MAX_MOVE := 12.0
const CLICK_MAX_MS := 320

func _ready() -> void:
	size = CARD_SIZE
	pivot_offset = CARD_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ui_font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else null
	_build()
	set_notify_transform(true)
	_built = true
	_apply_data()
	show_back_immediately()
	mouse_entered.connect(_start_hover)
	mouse_exited.connect(_end_hover)
	visibility_changed.connect(_refresh_render_mode)
	set_process(false)

func _build() -> void:
	var w := CARD_SIZE.x * SUPERSAMPLE
	var h := CARD_SIZE.y * SUPERSAMPLE

	_surface = Control.new()
	_surface.size = CARD_SIZE
	_surface.pivot_offset = CARD_SIZE * 0.5
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_surface)

	_glow = Panel.new()
	_glow.size = CARD_SIZE
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow_style := StyleBoxFlat.new()
	glow_style.bg_color = Color(0, 0, 0, 0)
	glow_style.set_corner_radius_all(14)
	glow_style.shadow_color = Color(1.0, 0.85, 0.45, 0.0)
	glow_style.shadow_size = 18
	_glow.add_theme_stylebox_override("panel", glow_style)
	_surface.add_child(_glow)

	_persp = SubViewportContainer.new()
	# stretch 会把 SubViewport 的 size 强制同步成容器尺寸，所以容器本身按超采样尺寸建，
	# 再用 scale 缩回 CARD_SIZE：既拿到高清卡面，又保持 280x392 的布局尺寸。
	_persp.size = CARD_SIZE * SUPERSAMPLE
	_persp.scale = Vector2.ONE / SUPERSAMPLE
	_persp.stretch = true
	_persp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_child(_persp)

	_persp_mat = ShaderMaterial.new()
	_persp_mat.shader = PerspectiveShader
	_persp_mat.set_shader_parameter("rect_size", CARD_SIZE * SUPERSAMPLE)
	_persp_mat.set_shader_parameter("flip_deg", 180.0)
	_persp_mat.set_shader_parameter("tilt_deg", Vector2.ZERO)
	_persp.material = _persp_mat

	_sv = SubViewport.new()
	_sv.size = Vector2i(int(w), int(h))
	_sv.transparent_bg = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	_sv.disable_3d = true
	_persp.add_child(_sv)

	_canvas = Control.new()
	_canvas.size = Vector2(w, h)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sv.add_child(_canvas)

	_build_back(w, h)
	_build_front(w, h)

## 卡背美术图：缺图时回落到程序化纹理
func _load_back_art() -> Texture2D:
	if _back_art_loaded:
		return _back_art
	_back_art_loaded = true
	var path := "res://assets/garden_guard_s5/card_pack/card_back.png"
	if ResourceLoader.exists(path):
		var tex := load(path)
		if tex is Texture2D:
			_back_art = tex
	return _back_art

func _build_back(w: float, h: float) -> void:
	_back = Control.new()
	_back.size = Vector2(w, h)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_back)

	var art := _load_back_art()
	var bg := TextureRect.new()
	bg.texture = art if art != null else _make_back_texture(int(w), int(h))
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = Vector2(w, h)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(bg)
	# 真图自带边框、金线与徽章，程序化装饰整套让位，否则两层花纹会打架
	if art != null:
		return

	var gold := Color(0.83, 0.68, 0.25, 1.0)

	# 菱形织网：64px 平铺纹理，零额外节点，铺满整张卡背
	var pattern := TextureRect.new()
	pattern.texture = _make_back_pattern()
	pattern.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	pattern.stretch_mode = TextureRect.STRETCH_TILE
	pattern.size = Vector2(w, h)
	pattern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(pattern)

	# 中心柔光：让徽标那一块"亮起来"，卡背才不平
	var halo_grad := Gradient.new()
	halo_grad.set_color(0, Color(1.0, 0.86, 0.5, 0.20))
	halo_grad.set_color(1, Color(1.0, 0.86, 0.5, 0.0))
	halo_grad.add_point(0.58, Color(1.0, 0.86, 0.5, 0.05))
	var halo_tex := GradientTexture2D.new()
	halo_tex.gradient = halo_grad
	halo_tex.fill = GradientTexture2D.FILL_RADIAL
	halo_tex.fill_from = Vector2(0.5, 0.5)
	halo_tex.fill_to = Vector2(1.0, 0.5)
	halo_tex.width = 256
	halo_tex.height = 256
	var halo := TextureRect.new()
	halo.texture = halo_tex
	halo.size = Vector2(w * 0.96, w * 0.96)
	halo.position = (Vector2(w, h) - halo.size) * 0.5
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(halo)

	# 虚线圆环 + 四角折角，烘进一张 overlay，不加节点
	var overlay := TextureRect.new()
	overlay.texture = _make_back_overlay(int(w), int(h))
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.stretch_mode = TextureRect.STRETCH_SCALE
	overlay.size = Vector2(w, h)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(overlay)

	_back.add_child(_frame_ring(Vector2(w, h), 12.0, 2.0, Color(gold.r, gold.g, gold.b, 0.5), 12))
	_back.add_child(_frame_ring(Vector2(w, h), 26.0, 3.0, gold, 20))
	_back.add_child(_hline(Vector2(64, 82), Vector2(w - 64, 82), Color(gold.r, gold.g, gold.b, 0.65)))
	_back.add_child(_hline(Vector2(64, h - 82), Vector2(w - 64, h - 82), Color(gold.r, gold.g, gold.b, 0.65)))

	var crest := Crest.new()
	crest.ink = Color("f3d88b")
	crest.size = Vector2(262,262)
	crest.position = (Vector2(w,h)-crest.size)*0.5
	_back.add_child(crest)

	for corner in [Vector2(48, 48), Vector2(w - 48, 48), Vector2(48, h - 48), Vector2(w - 48, h - 48)]:
		var dot := Panel.new()
		dot.size = Vector2(9, 9)
		dot.position = corner - Vector2(4.5, 4.5)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(gold.r, gold.g, gold.b, 0.85)
		st.set_corner_radius_all(5)
		dot.add_theme_stylebox_override("panel", st)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_back.add_child(dot)

	var foot := _make_label("守住萝卜田",26,Color("d4c59f"))
	foot.position = Vector2(0, h - 70)
	foot.size = Vector2(w, 30)
	_back.add_child(foot)

## 64px 可平铺菱形织网。整张卡背铺一层，比只有斜条要"满"得多。
func _make_back_pattern() -> ImageTexture:
	if _back_pattern_cache != null:
		return _back_pattern_cache
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var main := Color(0.90, 0.77, 0.42, 0.16)
	var faint := Color(0.90, 0.77, 0.42, 0.07)
	for y in s:
		for x in s:
			var d1 := (x + y) % 32
			var d2 := (x - y + s * 2) % 32
			var col := Color(0, 0, 0, 0)
			if d1 == 0 or d2 == 0:
				col = main
			elif d1 == 16 or d2 == 16:
				col = faint
			img.set_pixel(x, y, col)
	_back_pattern_cache = ImageTexture.create_from_image(img)
	return _back_pattern_cache

## 卡背装饰层：双层虚线点阵圆 + 四角折角，一次烘成一张图，不占节点
func _make_back_overlay(w: int, h: int) -> ImageTexture:
	if _back_overlay_cache != null:
		return _back_overlay_cache
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(w, h) * 0.5
	var ring := Color(0.90, 0.77, 0.42, 0.36)
	var radius := w * 0.315
	for i in 32:
		var a := TAU * float(i) / 32.0
		var p := c + Vector2(cos(a), sin(a)) * radius
		img.fill_rect(Rect2i(int(p.x) - 3, int(p.y) - 3, 6, 6), ring)
	var radius2 := w * 0.225
	for i in 24:
		var a := TAU * (float(i) + 0.5) / 24.0
		var p := c + Vector2(cos(a), sin(a)) * radius2
		img.fill_rect(Rect2i(int(p.x) - 2, int(p.y) - 2, 4, 4), Color(0.90, 0.77, 0.42, 0.22))
	var corner := Color(0.90, 0.77, 0.42, 0.5)
	var inset := 44
	var leg := 34
	var thick := 3
	var corners := [
		[inset, inset, 1, 1], [w - inset - leg, inset, -1, 1],
		[inset, h - inset - leg, 1, -1], [w - inset - leg, h - inset - leg, -1, -1],
	]
	for item in corners:
		var x: int = item[0]
		var y: int = item[1]
		var hy: int = y if item[3] > 0 else y + leg - thick
		var vx: int = x if item[2] > 0 else x + leg - thick
		img.fill_rect(Rect2i(x, hy, leg, thick), corner)
		img.fill_rect(Rect2i(vx, y, thick, leg), corner)
	_back_overlay_cache = ImageTexture.create_from_image(img)
	return _back_overlay_cache

## 卡背底纹：竖向渐变 + 斜线织纹 + 细网格，全部程序化，不引外部素材
func _make_back_texture(w: int, h: int) -> ImageTexture:
	if shared_back != null:return shared_back
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var top := Color("183b37")
	var bot := Color("101f27")
	for y in h:
		var t := float(y) / float(maxi(1, h - 1))
		img.fill_rect(Rect2i(0, y, w, 1), top.lerp(bot, t))
	for i in range(0, w + h, 34):
		for y in h:
			var x := i - y
			if x >= 0 and x < w:
				var t := float(y) / float(maxi(1, h - 1))
				img.set_pixel(x, y, top.lerp(bot, t).lightened(0.055))
	shared_back = ImageTexture.create_from_image(img)
	return shared_back

func _frame_ring(size: Vector2, inset: float, width: float, color: Color, radius: int) -> Panel:
	var p := Panel.new()
	p.position = Vector2(inset, inset)
	p.size = size - Vector2(inset, inset) * 2.0
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.set_corner_radius_all(radius)
	st.set_border_width_all(int(maxf(1.0, width)))
	st.border_color = color
	p.add_theme_stylebox_override("panel", st)
	return p

func _hline(a: Vector2, b: Vector2, color: Color) -> Line2D:
	var l := Line2D.new()
	l.points = PackedVector2Array([a, b])
	l.width = 2.0
	l.default_color = color
	return l

func _build_front(w: float, h: float) -> void:
	_front = Control.new()
	_front.size = Vector2(w, h)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.visible = false
	_canvas.add_child(_front)

	_foil = ColorRect.new()
	_foil.size = Vector2(w, h)
	_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foil_mat = ShaderMaterial.new()
	_foil_mat.shader = FoilShader
	_foil_mat.set_shader_parameter("time_scale", 1.0 if motion_enabled else 0.0)
	_foil.material = _foil_mat
	_front.add_child(_foil)

	_medallion = Crest.new()
	_medallion.size = Vector2(438, 438)
	_medallion.position = ART_AREA.get_center() * SUPERSAMPLE - _medallion.size * 0.5
	_front.add_child(_medallion)
	# Subtle unified collector frame vignette for portraits without circular album_print
	_portrait_plate = Panel.new()
	_portrait_plate.size = Vector2(356, 356)
	_portrait_plate.position = ART_AREA.get_center() * SUPERSAMPLE - _portrait_plate.size * 0.5
	_portrait_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = Color(0.99, 0.96, 0.89, 0.42)
	plate_style.border_color = Color(0.65, 0.52, 0.36, 0.34)
	plate_style.set_border_width_all(3)
	plate_style.set_corner_radius_all(178)
	_portrait_plate.add_theme_stylebox_override("panel", plate_style)
	_front.add_child(_portrait_plate)
	_art_shadow = TextureRect.new()
	_art_shadow.modulate = Color(0.16, 0.10, 0.055, 0.17)
	_art = TextureRect.new()
	for layer: TextureRect in [_art_shadow, _art]:
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_SCALE
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_front.add_child(layer)

	_front.add_child(_hline(Vector2(43, 103), Vector2(w - 43, 103), Color("4d352c33")))
	_front.add_child(_hline(Vector2(43, 570), Vector2(w - 43, 570), Color("4d352c44")))

	_kind = _make_label("", 26, Color("624f43"))
	_kind.position = Vector2(42, 35)
	_kind.size = Vector2(140, 54)
	_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_front.add_child(_kind)

	_rarity = _make_label("", 26, Color("624f43"))
	_rarity.position = Vector2(w - 182, 35)
	_rarity.size = Vector2(140, 54)
	_rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_front.add_child(_rarity)

	_title = _make_label("", 44, Color("34251d"))
	_title.position = Vector2(37, 579)
	_title.size = Vector2(w - 74, 65)
	_front.add_child(_title)

	_stars = _make_label("", 50, STAR_INKS[0])
	_stars.position = Vector2(37, 640)
	_stars.size = Vector2(w - 74, 58)
	_front.add_child(_stars)

	_role = _make_label("", 29, Color("514034"))
	_role.position = Vector2(37, 702)
	_role.size = Vector2(w - 74, 49)
	_role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_front.add_child(_role)

	# 品质光雾：三层大尺寸柔光，翻牌时从卡四周渗出来
	for i in 3:
		var halo := Panel.new()
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		halo.size = CARD_SIZE * (1.16 + float(i) * 0.2)
		halo.position = (CARD_SIZE - halo.size) * 0.5
		var halo_style := StyleBoxFlat.new()
		halo_style.bg_color = Color(0, 0, 0, 0)
		halo_style.shadow_color = Color(1, 1, 1, 0)
		halo_style.shadow_size = int(10 + i * 7)
		halo_style.set_corner_radius_all(int(minf(halo.size.x, halo.size.y) * 0.5))
		halo.add_theme_stylebox_override("panel", halo_style)
		add_child(halo)
		# 必须压在卡面之下：Panel 的 shadow 会填满整块矩形，放到上层等于给卡糊一层色膜
		move_child(halo, 0)
		_aura.append(halo)

	# 价格挂在卡下方（卡外），跟着卡的 scale 一起放大。
	# 金额后面跟一枚金币徽标，读起来才是"这张卡值多少钱"。
	_price_row = HBoxContainer.new()
	_price_row.name = "CardCoinValue"
	_price_row.size = Vector2(CARD_SIZE.x, 58)
	_price_row.pivot_offset = _price_row.size * 0.5
	_price_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_price_row.add_theme_constant_override("separation", 6)
	_price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price_row.visible = false
	add_child(_price_row)

	_price = Label.new()
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price.add_theme_font_size_override("font_size", 40)
	_price.add_theme_color_override("font_color", Kit.COIN_LIGHT)
	_price.add_theme_constant_override("outline_size", 6)
	_price.add_theme_color_override("font_outline_color", Color(0.22, 0.12, 0.03, 0.95))
	_price.add_theme_color_override("font_shadow_color", Color("1c130ab3"))
	_price.add_theme_constant_override("shadow_offset_y", 2)
	if _ui_font != null:
		var bold := FontVariation.new()
		bold.base_font = _ui_font
		bold.variation_embolden = 0.65
		_price.add_theme_font_override("font", bold)
	_price_row.add_child(_price)

	_price_coin = CoinIcon.make(29)
	_price_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_price_row.add_child(_price_coin)
	_place_price()

	# First-copy collector wax seal badge ("NEW · ×1.5") mounted on _surface
	_new_badge = PanelContainer.new()
	_new_badge.name = "CardNewWaxSeal"
	_new_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_new_badge.position = Vector2(CARD_SIZE.x - 104.0, -8.0)
	_new_badge.size = Vector2(108.0, 28.0)
	_new_badge.pivot_offset = Vector2(54.0, 14.0)
	_new_badge.rotation = deg_to_rad(5.5)
	_new_badge.z_index = 6
	var wax := StyleBoxFlat.new()
	wax.bg_color = Color("b7372d")
	wax.border_color = Color("f8dfa0")
	wax.set_border_width_all(2)
	wax.set_corner_radius_all(12)
	wax.shadow_color = Color(0.18, 0.05, 0.03, 0.55)
	wax.shadow_size = 6
	wax.shadow_offset = Vector2(0, 2)
	wax.content_margin_left = 8
	wax.content_margin_right = 8
	wax.content_margin_top = 2
	wax.content_margin_bottom = 2
	_new_badge.add_theme_stylebox_override("panel", wax)
	var wax_label := _make_label("NEW · ×1.5", 13, Color("fff7e0"))
	wax_label.add_theme_constant_override("outline_size", 2)
	wax_label.add_theme_color_override("font_outline_color", Color("571610"))
	_new_badge.add_child(wax_label)
	_new_badge.visible = false
	_surface.add_child(_new_badge)

func _make_label(text: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = text
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	if _ui_font != null:
		node.add_theme_font_override("font", _ui_font)
	return node

## 保留揭晓状态，五星卡在静止和翻开时共用金属浮雕卡框。
var _gold_frame := false

func set_gold_frame(enabled: bool) -> void:
	_gold_frame = enabled
	if _foil_mat != null:
		_foil_mat.set_shader_parameter("gold_revealed", enabled)
		_refresh_render_mode()

func is_gold_frame() -> bool:
	return _gold_frame

func configure(card: Resource) -> void:
	data = card
	if _built:
		_apply_data()

func _apply_data() -> void:
	if data == null:
		return
	var index: int = data.star_index()
	_foil_mat.set_shader_parameter("star", index + 1)
	_foil_mat.set_shader_parameter("paper", PAPERS[index])
	var rim: Color = RIMS[index]
	if data.accent_color != Color.WHITE and data.accent_color != data.star_color():
		rim = rim.lerp(data.accent_color, 0.15)
	_foil_mat.set_shader_parameter("rim", rim)
	_foil_mat.set_shader_parameter("foil_mask", data.foil_mask)
	_medallion.front_star = index + 1
	_medallion.ink = STAR_INKS[index]
	_medallion.queue_redraw()

	_art.texture = data.album_print if data.album_print != null else data.front_texture
	_art_shadow.texture = _art.texture
	_art.material = null
	if _portrait_plate != null:
		_portrait_plate.visible = data.album_print == null
		if _portrait_plate.visible:
			var ps := _portrait_plate.get_theme_stylebox("panel") as StyleBoxFlat
			if ps != null:
				ps.border_color = Color(RIMS[index], 0.36)
	if data.album_print != null:
		var print_material := ShaderMaterial.new()
		print_material.shader = GardenPrint
		print_material.set_shader_parameter("focus",data.album_center)
		_art.material = print_material
		_art.size = Vector2.ONE * (171.0 + index * 3.0) * SUPERSAMPLE
		_art.pivot_offset = _art.size * .5
		_art.position = ART_AREA.get_center() * SUPERSAMPLE - _art.pivot_offset
		_art.rotation = 0.0
	else:
		CardArt.place(_art, Rect2(ART_AREA.position * SUPERSAMPLE, ART_AREA.size * SUPERSAMPLE),
			index + 1, data.card_art_scale, data.card_art_offset * SUPERSAMPLE, deg_to_rad(data.card_art_rotation))
	_art_shadow.material = _art.material
	_art_home = _art.position
	_art_shadow.size = _art.size
	_art_shadow.pivot_offset = _art.pivot_offset
	_art_shadow.rotation = _art.rotation
	_pose_art(Vector2.ZERO)

	_title.text = data.display_name
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_size_override("font_size", 36 if data.display_name.length() > 9 else 44)
	_stars.text = " ".join(data.star_marks().split("", false))
	_stars.add_theme_color_override("font_color", STAR_INKS[index])
	_role.text = data.role_text
	_kind.text = "守卫" if data.kind == "guard" else "来客"
	_rarity.text = data.star_title()
	_rarity.add_theme_color_override("font_color", STAR_INKS[index])

	set_price_amount(data.coin_value)
	set_price_visible(is_revealed)
	_update_card_shadow()
	_refresh_render_mode()

func show_back_immediately() -> void:
	_kill_flip()
	is_flipping = false
	is_revealed = false
	_set_flip(180.0)
	set_price_visible(false)
	if _new_badge != null:
		_new_badge.visible = false

func set_new_copy(enabled: bool) -> void:
	is_new_copy = enabled
	if _new_badge != null:
		_new_badge.visible = enabled and is_revealed
		if _new_badge.visible:
			_new_badge.scale = Vector2.ONE

func stamp_new_badge() -> void:
	if not is_new_copy or _new_badge == null:
		return
	_new_badge.visible = true
	if not motion_enabled:
		_new_badge.scale = Vector2.ONE
		return
	if _new_badge_tween != null and _new_badge_tween.is_valid():
		_new_badge_tween.kill()
	_new_badge.scale = Vector2(1.75, 1.75)
	_new_badge.modulate = Color(1, 1, 1, 0.0)
	_new_badge_tween = create_tween()
	_new_badge_tween.tween_property(_new_badge, "modulate:a", 1.0, 0.08)
	_new_badge_tween.parallel().tween_property(_new_badge, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func reveal(animated: bool = true, speed: float = 1.0) -> void:
	if is_revealed or is_flipping:
		return
	if not animated:
		_kill_flip()
		_set_flip(0.0)
		_on_flip_done()
		return
	is_flipping = true
	_kill_flip()
	var tier: int = data.tier() if data != null else 0
	var tw := create_tween()
	tw.set_speed_scale(speed)
	if tier >= 3:
		tw.tween_method(_set_flip, 180.0, 92.0, 0.19).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: charge_started.emit(data))
		tw.tween_interval(0.14)
		tw.tween_method(_set_flip, 92.0, 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_method(_set_flip, 180.0, 0.0, 0.29 if tier<2 else 0.37).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_on_flip_done)
	_flip_tween = tw

func _set_flip(deg: float) -> void:
	var was_rear := _flip_deg > 90.0
	_flip_deg = deg
	if _persp_mat != null:
		_persp_mat.set_shader_parameter("flip_deg", deg)
	var rear := deg > 90.0 and deg < 270.0
	if _back != null:
		_back.visible = rear
		_front.visible = not rear
	# 翻到侧边时卡面宽度归零，外发光仍是整块矩形，会变成一块金色方块，所以只在正对时显示
	if _glow != null:
		_glow.visible = deg < 8.0 or deg > 172.0
	if was_rear != rear or not is_flipping:
		_update_card_shadow()
		_refresh_render_mode()

func _on_flip_done() -> void:
	is_flipping = false
	is_revealed = true
	set_price_visible(not defer_price_reveal)
	if is_new_copy:
		stamp_new_badge()
	_refresh_render_mode()
	flip_completed.emit(data)

func begin_inspection() -> void:
	is_inspecting = true
	_refresh_processing()

func animate_inspection(animation: Tween, target: Vector2, zoom: float, reduced_motion: bool) -> void:
	begin_inspection()
	var duration := 0.08 if reduced_motion else 0.19
	animation.tween_property(self, "position", target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.parallel().tween_property(self, "scale", Vector2.ONE * zoom, duration)
	animation.parallel().tween_property(self, "rotation", 0.0, duration)

func end_inspection() -> void:
	is_inspecting = false
	_tilt_target = Vector2.ZERO
	_refresh_processing()

func set_tilt_normalized(input_xy: Vector2) -> void:
	_tilt_target = input_xy.clamp(-Vector2.ONE, Vector2.ONE)
	_refresh_processing()

func reset_view() -> void:
	_tilt = Vector2.ZERO
	_tilt_target = Vector2.ZERO
	_last_tilt = Vector2(99, 99)
	_update_tilt(0.0)
	_refresh_processing()

func set_price_visible(shown: bool) -> void:
	if _price_row != null:
		_price_row.visible = shown and not _price.text.is_empty()

func set_price_amount(amount: int) -> void:
	_price.text = CoinFormat.format(amount) if data.coin_value > 0 or defer_price_reveal else ""

func style_price(font_size: int, highlighted: bool = false) -> void:
	_price.add_theme_font_size_override("font_size", font_size)
	_price.add_theme_color_override("font_color", Kit.COIN_LIGHT.lightened(.28) if highlighted else Kit.COIN_LIGHT)

func set_price_emphasis(value: float) -> void:
	_price_row.scale = Vector2.ONE * value

func price_center() -> Vector2:
	return _price_row.get_global_transform() * (_price_row.size * 0.5)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_instance_valid(_price_row):
		_place_price()

func _place_price() -> void:
	var angle := get_global_transform().get_rotation()
	var half_height := (absf(sin(angle)) * CARD_SIZE.x + absf(cos(angle)) * CARD_SIZE.y) * 0.5
	var center := CARD_SIZE * 0.5 + Vector2(0, half_height + 27.0).rotated(-angle)
	_price_row.rotation = -angle
	_price_row.position = center - _price_row.pivot_offset

## 卡周光雾。翻牌时拉满，翻开后只留一点点，让焦点回到卡面。
func set_aura(color: Color, amount: float) -> void:
	for i in _aura.size():
		var halo: Panel = _aura[i]
		var style: StyleBoxFlat = halo.get_theme_stylebox("panel")
		if style == null:
			continue
		style.shadow_color = Color(color.r, color.g, color.b, clampf(amount, 0.0, 1.0) * (0.30 - float(i) * 0.075))

func aura_tween(color: Color, peak: float, hold: float) -> void:
	set_aura(color, 0.0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: set_aura(color, v), 0.0, peak, 0.22)
	tw.tween_method(func(v: float) -> void: set_aura(color, v), peak, hold, 0.55)

func set_dimmed(dimmed: bool) -> void:
	is_dimmed = dimmed
	modulate = Color(1, 1, 1, 0.55) if dimmed else Color.WHITE
	_refresh_render_mode()

func set_glow(color: Color, strength: float) -> void:
	_glow_override = clampf(strength, 0.0, 1.0)
	_glow_color = color
	_update_card_shadow()

func _update_card_shadow() -> void:
	if _glow == null:
		return
	# Subtle edge gleam on face-down 4★/5★ cards ONLY while cursor hovers them (no table-wide spoiler!)
	if _flip_deg > 90.0:
		var style_back := _glow.get_theme_stylebox("panel") as StyleBoxFlat
		if _hovered and not is_revealed and data != null and data.star >= 4 and not is_dimmed:
			var edge_tint: Color = data.star_color()
			style_back.shadow_color = Color(edge_tint.r, edge_tint.g, edge_tint.b, 0.24 if data.star == 4 else 0.34)
			style_back.shadow_size = 16 if data.star == 4 else 22
			style_back.shadow_offset = Vector2.ZERO
		else:
			style_back.shadow_color = Color(0.04, 0.025, 0.02, 0.46)
			style_back.shadow_size = 8
			style_back.shadow_offset = Vector2(0, 5)
		return
	var index: int = data.star_index() if data != null else 0
	var strength: float = HALO_STRENGTHS[index]
	if index == 1 and motion_enabled and live and not is_dimmed:
		strength += sin(_light_time * 1.9) * 0.03
	var tint: Color = data.star_color() if index > 0 else Color.BLACK
	if _glow_override >= 0.0 and index > 0:
		strength = _glow_override
		tint = _glow_color
	var style := _glow.get_theme_stylebox("panel") as StyleBoxFlat
	style.shadow_color = Color(tint, strength) if strength > 0.0 else Color(0.04, 0.025, 0.02, 0.46)
	style.shadow_size = 8 + index * 3
	style.shadow_offset = Vector2(0, 5 if strength == 0.0 else 1)

func set_live(enabled: bool) -> void:
	live = enabled
	_refresh_render_mode()

func _refresh_render_mode() -> void:
	if _sv == null:
		return
	if not is_visible_in_tree():
		_sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	elif live and motion_enabled and not is_dimmed and _front.visible and data != null and data.star > 1:
		_sv.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else:
		_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	_refresh_processing()

func set_fan_hover_enabled(enabled: bool) -> void:
	if enabled == _fan_hover_enabled:
		return
	_fan_hover_enabled = enabled
	if enabled:
		_fan_z = z_index
		if get_viewport().gui_get_hovered_control() == self:
			_start_hover()
	else:
		_end_hover(true)

func _start_hover() -> void:
	if _fan_hover_enabled and is_visible_in_tree():
		_hovered = true
		_hover_pointer = get_local_mouse_position()
		z_index = 35 if is_revealed else _fan_z + 12
		_update_card_shadow()
		card_hovered.emit(self)
		_animate_hover(1.0, 0.19)

func _end_hover(immediate := false) -> void:
	if not _hovered and (_hover_progress == 0.0 or not immediate):
		return
	_hovered = false
	_update_card_shadow()
	_animate_hover(0.0, 0.0 if immediate else 0.24)

func _animate_hover(goal: float, duration: float) -> void:
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	if duration == 0.0 or not motion_enabled:
		_set_hover_progress(goal if motion_enabled else 0.0)
		if goal == 0.0:
			z_index = _fan_z
	else:
		_hover_tween = create_tween()
		_hover_tween.tween_method(_set_hover_progress, _hover_progress, goal, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if goal == 0.0:
			_hover_tween.tween_callback(func() -> void: z_index = _fan_z)
	_refresh_processing()

func _set_hover_progress(value: float) -> void:
	_hover_progress = value
	# Hit testing and the coin award stay at the original fan position.
	var lift := 0.065 if is_revealed else 0.042
	var grow := 0.065 if is_revealed else 0.038
	_surface.position.y = -CARD_SIZE.y * lift * value
	_surface.scale = Vector2.ONE * (1.0 + grow * value)
	_surface.rotation = -rotation * value * (0.76 if is_revealed else 0.45)

func _pose_art(tilt: Vector2) -> void:
	var index: int = data.star_index()
	_art.position = _art_home + tilt * (2.5 + index * 2.1)
	_art_shadow.position = _art.position + Vector2(2.0, 5.0 + index * 0.6)

func _refresh_processing() -> void:
	var green_halo: bool = is_revealed and live and not is_dimmed and data != null and data.star == 2
	set_process(is_visible_in_tree() and motion_enabled and
		(green_halo or _hovered or is_inspecting or _tilt != Vector2.ZERO or _tilt_target != Vector2.ZERO))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			accept_event()
			# 背面：按下立刻翻，手感要脆
			if not is_revealed:
				clicked.emit(self)
				return
			_pressing = true
			_drag_hold = false
			_press_pos = mb.position
			_press_ms = Time.get_ticks_msec()
		elif _pressing:
			_pressing = false
			accept_event()
			var held := Time.get_ticks_msec() - _press_ms
			var moved := (mb.position - _press_pos).length()
			if not _drag_hold and held <= CLICK_MAX_MS and moved <= CLICK_MAX_MOVE:
				clicked.emit(self)
	elif event is InputEventMouseMotion:
		_hover_pointer = event.position
		if _pressing and (event.position - _press_pos).length() > CLICK_MAX_MOVE:
			_drag_hold = true

func _process(delta: float) -> void:
	var following := (_hovered or is_inspecting) and not is_dimmed
	var local := get_local_mouse_position() if is_inspecting else _hover_pointer
	var pointer_inside := following and Rect2(Vector2.ZERO, size).has_point(local)
	var target := _tilt_target
	if pointer_inside:
		target = ((local / size - Vector2(0.5, 0.5)) * 2.0).clamp(-Vector2.ONE, Vector2.ONE)
	_tilt = _tilt.lerp(target, 1.0 - exp(-14.0 * delta))
	if _tilt.length_squared() < 0.00001 and target == Vector2.ZERO:
		_tilt = Vector2.ZERO
	_update_tilt(1.0 if pointer_inside else 0.0)
	if is_revealed and live and not is_dimmed and data != null and data.star == 2:
		_light_time += delta
		_update_card_shadow()
	_refresh_processing()

func _update_tilt(attention: float) -> void:
	if _persp_mat == null or (_tilt.distance_squared_to(_last_tilt) < 0.000002
			and attention == _last_attention):
		return
	_last_tilt = _tilt
	_last_attention = attention
	_persp_mat.set_shader_parameter("tilt_deg", Vector2(-_tilt.y * MAX_TILT_DEG, _tilt.x * MAX_TILT_DEG))
	_foil_mat.set_shader_parameter("tilt_xy", _tilt)
	_foil_mat.set_shader_parameter("attention", maxf(attention, minf(_tilt.length(), 1.0)))
	if data != null and data.star >= 3:
		_pose_art(_tilt)
		_medallion.position = ART_AREA.get_center() * SUPERSAMPLE - _medallion.size * 0.5 - _tilt * (3.0 + data.star)
	if is_visible_in_tree() and _sv.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		_sv.render_target_update_mode = SubViewport.UPDATE_ONCE

func _kill_flip() -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip_tween = null

func _exit_tree() -> void:
	_kill_flip()
	if _new_badge_tween != null and _new_badge_tween.is_valid():
		_new_badge_tween.kill()
