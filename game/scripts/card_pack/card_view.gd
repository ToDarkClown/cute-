extends Control
## 单张卡牌。外层 SubViewportContainer 负责透视（翻面 + 倾斜），
## 内层 foil 材质只负责卡面镭射：两层各自独立 ShaderMaterial，不叠在同一个 CanvasItem 上。
## SubViewport 不在主场景的主题继承链上，所以卡面文字必须显式给字体。
signal clicked(view)
signal flip_completed(data)
signal charge_started(data)

const PerspectiveShader = preload("res://scripts/card_pack/shaders/perspective.gdshader")
const FoilShader = preload("res://scripts/card_pack/shaders/holographic_foil.gdshader")
const Crest = preload("res://scripts/card_pack/card_crest.gd")
const CoinIcon = preload("res://scripts/card_pack/coin_icon.gd")
const CARD_SIZE := Vector2(280, 392)
const SUPERSAMPLE := 2.0
const MAX_TILT_DEG := 10.0
static var shared_back: ImageTexture
static var _back_pattern_cache: ImageTexture
static var _back_overlay_cache: ImageTexture
static var _front_rays_cache: ImageTexture
static var _back_art: Texture2D
static var _back_art_loaded := false
var motion_enabled := true
const FONT_PATH := "res://assets/fonts/noto_sans_cjk_sc_regular.otf"
const FOIL_PRESETS := [
	{"foil": 0.0, "rainbow": 0.0, "sweep": 0.0, "glitter": 0.0},
	{"foil": 0.18, "rainbow": 0.22, "sweep": 0.26, "glitter": 0.0},
	{"foil": 0.42, "rainbow": 0.42, "sweep": 0.42, "glitter": 0.16},
	{"foil": 0.44, "rainbow": 0.5, "sweep": 0.42, "glitter": 0.24},
]

var data: Resource
var is_flipping := false
var is_revealed := false
var is_inspecting := false
var is_dimmed := false
var live := true

var _built := false
var _persp: SubViewportContainer
var _sv: SubViewport
var _canvas: Control
var _back: Control
var _front: Control
var _base: Panel
var _frame: Panel
var _gold_inner: Panel
var _art: TextureRect
var _rays: TextureRect
var _foil: ColorRect
var _glow: Panel
var _price: Label
var _price_target := 0
var _price_tween: Tween
var _aura: Array = []
var _art_shadow: TextureRect
var _grain: TextureRect
static var _grain_tex: Texture2D
var _price_row: HBoxContainer
var _price_coin: TextureRect
var _title: Label
var _stars: Label
var _role: Label
var _kind: Label
var _persp_mat: ShaderMaterial
var _foil_mat: ShaderMaterial
var _flip_deg := 180.0
var _flip_tween: Tween
var _tilt := Vector2.ZERO
var _tilt_target := Vector2.ZERO
var _ui_font: Font
var _last_tilt := Vector2(99, 99)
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
	_built = true
	_apply_data()
	show_back_immediately()

func _build() -> void:
	var w := CARD_SIZE.x * SUPERSAMPLE
	var h := CARD_SIZE.y * SUPERSAMPLE

	_glow = Panel.new()
	_glow.size = CARD_SIZE
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow_style := StyleBoxFlat.new()
	glow_style.bg_color = Color(0, 0, 0, 0)
	glow_style.set_corner_radius_all(14)
	glow_style.shadow_color = Color(1.0, 0.85, 0.45, 0.0)
	glow_style.shadow_size = 18
	_glow.add_theme_stylebox_override("panel", glow_style)
	add_child(_glow)

	_persp = SubViewportContainer.new()
	# stretch 会把 SubViewport 的 size 强制同步成容器尺寸，所以容器本身按超采样尺寸建，
	# 再用 scale 缩回 CARD_SIZE：既拿到高清卡面，又保持 280x392 的布局尺寸。
	_persp.size = CARD_SIZE * SUPERSAMPLE
	_persp.scale = Vector2.ONE / SUPERSAMPLE
	_persp.stretch = true
	_persp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_persp)

	_persp_mat = ShaderMaterial.new()
	_persp_mat.shader = PerspectiveShader
	_persp_mat.set_shader_parameter("rect_size", CARD_SIZE * SUPERSAMPLE)
	_persp_mat.set_shader_parameter("flip_deg", 180.0)
	_persp_mat.set_shader_parameter("tilt_deg", Vector2.ZERO)
	_persp.material = _persp_mat

	_sv = SubViewport.new()
	_sv.size = Vector2i(int(w), int(h))
	_sv.transparent_bg = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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

## 卡面星芒：从插画中心向外的细放射线，白底上给一点"有背景"的感觉
func _make_front_rays(w: int, h: int) -> ImageTexture:
	if _front_rays_cache != null:
		return _front_rays_cache
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(w * 0.5, h * 0.40)
	var r0 := w * 0.19
	var r1 := w * 0.55
	for i in 16:
		var a := TAU * float(i) / 16.0
		var d := Vector2(cos(a), sin(a))
		for s in 110:
			var t := float(s) / 109.0
			var p := c + d * lerpf(r0, r1, t)
			var alpha := 0.17 * (1.0 - t)
			for ox in 2:
				var x := int(p.x) + ox
				var y := int(p.y)
				if x < 1 or y < 1 or x > w - 2 or y > h - 2:
					continue
				img.set_pixel(x, y, Color(1, 1, 1, alpha))
	_front_rays_cache = ImageTexture.create_from_image(img)
	return _front_rays_cache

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

func _circle(center: Vector2, radius: float, color: Color, width: float) -> Panel:
	var p := Panel.new()
	var d := radius * 2.0
	p.size = Vector2(d, d)
	p.position = center - Vector2(radius, radius)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.set_corner_radius_all(int(radius))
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

	_base = Panel.new()
	_base.size = Vector2(w, h)
	_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(_base)

	_rays = TextureRect.new()
	_rays.texture = _make_front_rays(int(w), int(h))
	_rays.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rays.stretch_mode = TextureRect.STRETCH_SCALE
	_rays.size = Vector2(w, h)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(_rays)

	_front.add_child(_circle(Vector2(w*.5,350),205,Color(.36,.27,.15,.24),2.0))
	_front.add_child(_circle(Vector2(w*.5,350),191,Color(.36,.27,.15,.13),1.0))
	_front.add_child(_hline(Vector2(48,h-193),Vector2(w-48,h-193),Color(.36,.27,.15,.24)))
	_grain = TextureRect.new()
	_grain.texture = _grain_texture()
	_grain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_grain.stretch_mode = TextureRect.STRETCH_TILE
	_grain.size = Vector2(w, h)
	_grain.modulate = Color(0.5, 0.48, 0.44, 0.10)
	_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(_grain)

	_art_shadow = TextureRect.new()
	_art_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_art_shadow.modulate = Color(0.18, 0.12, 0.06, 0.2)
	_art_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(_art_shadow)

	_art = TextureRect.new()
	_art.position = Vector2(34, 66)
	_art.size = Vector2(w - 68, h - 232)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(_art)

	_foil = ColorRect.new()
	_foil.size = Vector2(w, h)
	_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foil_mat = ShaderMaterial.new()
	_foil_mat.shader = FoilShader
	_foil_mat.set_shader_parameter("card_size", Vector2(w, h))
	_foil_mat.set_shader_parameter("time_scale",1.0 if motion_enabled else 0.0)
	_foil.material = _foil_mat
	_front.add_child(_foil)

	_frame = Panel.new()
	_frame.size = Vector2(w, h)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(_frame)

	# 镀金内线：只在出金时显示，和加粗外框一起做出"双金框"
	_gold_inner = Panel.new()
	_gold_inner.position = Vector2(26, 26)
	_gold_inner.size = Vector2(w, h) - Vector2(52, 52)
	_gold_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gold_inner_style := StyleBoxFlat.new()
	gold_inner_style.bg_color = Color(0, 0, 0, 0)
	gold_inner_style.set_corner_radius_all(16)
	gold_inner_style.set_border_width_all(3)
	gold_inner_style.border_color = Color("ffeeae")
	_gold_inner.add_theme_stylebox_override("panel", gold_inner_style)
	_gold_inner.visible = false
	_front.add_child(_gold_inner)

	_kind = _make_label("", int(25), Color("241c12"), 7)
	_kind.position = Vector2(38, 36)
	_kind.size = Vector2(w - 76, 36)
	_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_front.add_child(_kind)

	_title = _make_label("", int(43), Color("1c1206"), 7)
	_title.position = Vector2(20, h - 192)
	_title.size = Vector2(w - 40, 58)
	_front.add_child(_title)

	_stars = _make_label("", int(40), Color("a8791a"), 7)
	_stars.position = Vector2(20, h - 132)
	_stars.size = Vector2(w - 40, 44)
	_front.add_child(_stars)

	_role = _make_label("", int(27), Color("372716"), 6)
	_role.position = Vector2(20, h - 84)
	_role.size = Vector2(w - 40, 34)
	_front.add_child(_role)

	# 镭射层要压在金边框上（边框彩虹是最好认的"全息"信号），但文字仍然在它之上
	_front.move_child(_foil, _frame.get_index() + 1)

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
	_price_row.position = Vector2(-50, CARD_SIZE.y + 2)
	_price_row.size = Vector2(CARD_SIZE.x + 100, 36)
	_price_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_price_row.add_theme_constant_override("separation", 6)
	_price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price_row.visible = false
	add_child(_price_row)

	_price = Label.new()
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price.add_theme_font_size_override("font_size", 26)
	_price.add_theme_color_override("font_color", Color("ffd35f"))
	_price.add_theme_constant_override("outline_size", 8)
	_price.add_theme_color_override("font_outline_color", Color(0.22, 0.12, 0.03, 0.95))
	if _ui_font != null:
		_price.add_theme_font_override("font", _ui_font)
	_price_row.add_child(_price)

	_price_coin = CoinIcon.make(26)
	_price_coin.custom_minimum_size = Vector2(26, 26)
	_price_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_price_row.add_child(_price_coin)

## 细纸纹，铺在底色上让卡面有纤维感
static func _grain_texture() -> Texture2D:
	if _grain_tex != null:
		return _grain_tex
	var size := 48
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261123
	for y in size:
		for x in size:
			var v := rng.randf_range(0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	_grain_tex = ImageTexture.create_from_image(img)
	return _grain_tex

func _make_label(text: String, font_size: int, color: Color, outline: int = 0) -> Label:
	var node := Label.new()
	node.text = text
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	if outline > 0:
		node.add_theme_constant_override("outline_size", outline)
		node.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.95))
		# 白色描边 + 深色投影，字才有浮在卡面上的厚度
		node.add_theme_color_override("font_shadow_color", Color(0.12, 0.09, 0.05, 0.45))
		node.add_theme_constant_override("shadow_offset_x", 0)
		node.add_theme_constant_override("shadow_offset_y", 3)
	if _ui_font != null:
		node.add_theme_font_override("font", _ui_font)
	return node

## 传说卡的"镀金"：边框换成亮金、加粗、外发光拉到最大。
## 出金瞬间整张卡从白框变金框，才叫"出金"。
var _gold_frame := false

func set_gold_frame(enabled: bool) -> void:
	_gold_frame = enabled
	if _frame == null:
		return
	var style: StyleBoxFlat = _frame.get_theme_stylebox("panel")
	if style == null:
		return
	if enabled:
		style.border_color = Color("f3b32c")
		style.set_border_width_all(12)
		style.shadow_color = Color(1.0, 0.70, 0.16, 0.5)
		style.shadow_size = 16
	else:
		style.border_color = data.star_color().darkened(0.12) if data != null else Color.WHITE
		style.set_border_width_all(8)
		style.shadow_color = Color(0, 0, 0, 0)
		style.shadow_size = 0
	if _gold_inner != null:
		_gold_inner.visible = enabled

func is_gold_frame() -> bool:
	return _gold_frame

func configure(card: Resource) -> void:
	data = card
	if _built:
		_apply_data()

func _apply_data() -> void:
	if data == null:
		return
	var tint: Color = data.star_color()
	var tier: int = data.tier()
	var base_style := StyleBoxFlat.new()
	# 高星的金色只留在边框和星级上，卡底再淡一档，否则立绘会被染成土黄
	var bg_tint: Color = tint if data.tier() < 3 else tint.lerp(Color.WHITE, 0.5)
	base_style.bg_color = Color("ffffff").lerp(bg_tint, data.bg_mix())
	base_style.set_corner_radius_all(24)
	base_style.set_border_width_all(4)
	base_style.border_color = tint.darkened(0.12)
	_base.add_theme_stylebox_override("panel", base_style)

	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0, 0, 0, 0)
	frame_style.set_corner_radius_all(24)
	frame_style.set_border_width_all(8)
	frame_style.border_color = tint
	_frame.add_theme_stylebox_override("panel", frame_style)

	_art.texture = data.front_texture
	_fit_art()
	if _rays != null:
		# 纹理本身是白芒，用品质色染一下：紫卡出紫芒、金卡出金芒
		_rays.modulate = Color(tint.r, tint.g, tint.b, 1.0)
	_title.text = data.display_name
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_size_override("font_size",30 if data.display_name.length()>10 else 38)
	_title.add_theme_color_override("font_color", Color("3d2b1d"))
	_stars.text = data.star_marks()
	_stars.add_theme_color_override("font_color", tint.darkened(0.52))
	_role.text = data.role_text
	_kind.text = "%s   /   %s" % ["守卫" if data.kind=="guard" else "来客",data.star_title()]

	var preset: Dictionary = FOIL_PRESETS[clampi(tier, 0, 3)]
	_foil_mat.set_shader_parameter("foil_strength", preset.foil)
	_foil_mat.set_shader_parameter("glitter", preset.glitter)
	_foil_mat.set_shader_parameter("use_mask", data.foil_mask != null)
	if data.foil_mask != null:
		_foil_mat.set_shader_parameter("foil_mask", data.foil_mask)
	_foil_mat.set_shader_parameter("highlight_color", data.accent_color if data.accent_color != Color.WHITE else tint)
	_foil_mat.set_shader_parameter("glow_color", Color(tint.r, tint.g, tint.b, 0.4 if tier >= 3 else 0.0))
	_foil.visible = tier > 0
	if _price != null:
		_price.text = "+%d" % data.coin_value if data.coin_value > 0 else ""
	if _price_row != null:
		_price_row.visible = false
	if _gold_frame:
		set_gold_frame(true)

## KEEP_ASPECT_CENTERED 不会放大小图，角色 idle 帧只有 128 像素，会缩成一小块，
## 所以按原始比例手工撑满插画区（用 SCALE 拉伸，比例不变）。
static var _trim_cache := {}

## 精灵帧常带大片透明边，按实际内容裁一刀，插画才会落在正中间
func _trimmed(tex: Texture2D) -> Texture2D:
	if tex == null or tex is AtlasTexture:
		return tex
	var key := tex.get_instance_id()
	if _trim_cache.has(key):
		return _trim_cache[key]
	var result := tex
	var img := tex.get_image()
	if img != null:
		var used := img.get_used_rect()
		if used.size.x > 4 and used.size.y > 4 and used.size != img.get_size():
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(used)
			result = atlas
	_trim_cache[key] = result
	return result

func _fit_art() -> void:
	if _art == null or _art.texture == null:
		return
	_art.texture = _trimmed(_art.texture)
	var w := CARD_SIZE.x * SUPERSAMPLE
	var h := CARD_SIZE.y * SUPERSAMPLE
	var area := Vector2(w - 68.0, h - 232.0)
	var tex := _art.texture.get_size()
	if tex.x <= 0.0 or tex.y <= 0.0:
		return
	var fit := minf(area.x / tex.x, area.y / tex.y)
	var draw := tex * fit
	_art.size = draw
	_art.position = Vector2(34.0 + (area.x - draw.x) * 0.5, 66.0 + (area.y - draw.y) * 0.5)
	if _art_shadow != null:
		_art_shadow.texture = _art.texture
		_art_shadow.size = draw * 1.02
		_art_shadow.position = _art.position + Vector2(0.0, 7.0)

func show_back_immediately() -> void:
	_kill_flip()
	is_flipping = false
	is_revealed = false
	_flip_deg = 180.0
	if _persp_mat != null:
		_persp_mat.set_shader_parameter("flip_deg", 180.0)
	if _back != null:
		_back.visible = true
		_front.visible = false
	if _price_row != null:
		_price_row.visible = false

func reveal(animated: bool = true, speed: float = 1.0) -> void:
	if is_revealed or is_flipping:
		return
	if not animated:
		_kill_flip()
		_set_flip(0.0)
		# 一次性翻开时再显式切一次：只靠 _set_flip 的 visible 判断在批量切换里偶发不生效
		_flip_deg = 0.0
		if _persp_mat != null:
			_persp_mat.set_shader_parameter("flip_deg", 0.0)
		if _back != null:
			_back.visible = false
		if _front != null:
			_front.visible = true
		is_flipping = false
		is_revealed = true
		if _price_row != null and not _price.text.is_empty():
			_price_row.visible = true
		flip_completed.emit(data)
		return
	is_flipping = true
	_kill_flip()
	var tier: int = data.tier() if data != null else 0
	var tw := create_tween()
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
	_flip_deg = deg
	if _persp_mat != null:
		_persp_mat.set_shader_parameter("flip_deg", deg)
	var rear := deg > 90.0 and deg < 270.0
	if _back != null:
		_back.visible = rear
		_front.visible = not rear
	# 翻到侧边时卡面宽度归零，外发光仍是整块矩形，会变成一块金色方块，所以只在正对时显示
	if _glow != null:
		_glow.visible = deg < 8.0

func _on_flip_done() -> void:
	is_flipping = false
	is_revealed = true
	if _price_row != null and not _price.text.is_empty():
		_price_row.visible = true
	flip_completed.emit(data)

func begin_inspection() -> void:
	is_inspecting = true

func end_inspection() -> void:
	is_inspecting = false
	_tilt_target = Vector2.ZERO

func set_tilt_normalized(input_xy: Vector2) -> void:
	_tilt_target = Vector2(clampf(input_xy.x, -1.0, 1.0), clampf(input_xy.y, -1.0, 1.0))

func reset_view() -> void:
	_tilt = Vector2.ZERO
	_tilt_target = Vector2.ZERO
	_last_tilt = Vector2(99, 99)
	if _persp_mat != null:
		_persp_mat.set_shader_parameter("tilt_deg", Vector2.ZERO)
	if _foil_mat != null:
		_foil_mat.set_shader_parameter("tilt_xy", Vector2.ZERO)

## 价格：数字从 0 滚到目标值，同时从下方淡入升起
func _show_price(instant: bool) -> void:
	if _price == null or _price_target <= 0:
		return
	if _price_tween != null and _price_tween.is_valid():
		_price_tween.kill()
	_price.visible = true
	_price.modulate = Color.WHITE
	var base_y: float = CARD_SIZE.y + 4.0
	_price.position.y = base_y
	if instant:
		_price.text = "+%d" % _price_target
		return
	_price.text = "+0"
	_price.modulate = Color(1, 1, 1, 0)
	_price.position.y = base_y + 20.0
	_price_tween = create_tween()
	_price_tween.tween_property(_price, "modulate", Color.WHITE, 0.2)
	_price_tween.parallel().tween_property(_price, "position:y", base_y, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_price_tween.parallel().tween_method(_set_price_text, 0.0, float(_price_target), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _set_price_text(value: float) -> void:
	if _price != null:
		_price.text = "+%d" % int(round(value))

## 空间不够时收起价格（放大后卡底可能贴到屏幕边）
func set_price_visible(shown: bool) -> void:
	if _price_row != null:
		_price_row.visible = shown and not _price.text.is_empty()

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

func set_glow(color: Color, strength: float) -> void:
	if _glow == null:
		return
	var style: StyleBoxFlat = _glow.get_theme_stylebox("panel")
	if style == null:
		return
	style.shadow_color = Color(color.r, color.g, color.b, clampf(strength, 0.0, 1.0))
	style.shadow_size = int(20.0 + 48.0 * clampf(strength, 0.0, 1.0))
	style.set_corner_radius_all(26)

func set_live(enabled: bool) -> void:
	if live == enabled:
		return
	live = enabled
	if _sv != null:
		_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_ONCE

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
	elif event is InputEventMouseMotion and _pressing:
		if (event.position - _press_pos).length() > CLICK_MAX_MOVE:
			_drag_hold = true

func _process(delta: float) -> void:
	if not _built:
		return
	if is_inspecting and motion_enabled and not is_dimmed:
		var local := get_local_mouse_position()
		if Rect2(Vector2.ZERO, size).has_point(local):
			var n := (local / size - Vector2(0.5, 0.5)) * 2.0
			_tilt_target = Vector2(clampf(n.x, -1.0, 1.0), clampf(n.y, -1.0, 1.0))
		else:
			_tilt_target = Vector2.ZERO
	else:
		_tilt_target = Vector2.ZERO
	var k := 1.0 - exp(-14.0 * delta)
	_tilt = _tilt.lerp(_tilt_target, k)
	if _tilt.distance_squared_to(_last_tilt) < 0.000002:
		return
	_last_tilt = _tilt
	if _persp_mat != null:
		_persp_mat.set_shader_parameter("tilt_deg", Vector2(-_tilt.y * MAX_TILT_DEG, _tilt.x * MAX_TILT_DEG))
	if _foil_mat != null:
		_foil_mat.set_shader_parameter("tilt_xy", _tilt)

func _kill_flip() -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip_tween = null

func _exit_tree() -> void:
	_kill_flip()
