extends Control
## 可撕卡包。上下两片 Polygon2D 共享同一张包装纹理与 UV 空间；
## 拖动推进裂口时只移动几何、不重算 UV，避免纹理被重铺或拉伸。
signal tear_started
signal tear_progress_changed(progress)
signal tear_step(progress)
signal tear_completed
signal tear_cancelled
## 货架上点击选中（不受 input_enabled 限制）
signal clicked
signal stand_hovered(hovered)

const PackShineShader = preload("res://scripts/card_pack/shaders/pack_shine.gdshader")
const Crest = preload("res://scripts/card_pack/card_crest.gd")
const FONT = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const PACK_SIZE := Vector2(240.0, 340.0)
## 三档外观的美术图。写成字面量是为了让资源检查器能直接看到引用；
## 缺图的档位会自动退回下面的程序化贴图。
const PACK_ART := {
	"normal": "res://assets/garden_guard_s5/card_pack/pack_normal.png",
	"premium": "res://assets/garden_guard_s5/card_pack/pack_deluxe.png",
	"deluxe": "res://assets/garden_guard_s5/card_pack/pack_premium.png",
}
## 三档外观：颜色 + 流光强度。越贵越亮、越会流动。
const PACK_STYLES := {
	"normal": {"c1": Color("1d2a52"), "c2": Color("34426f"), "accent": Color("a8bcf0"), "shine": 0.0},
	"premium": {"c1": Color("2a2018"), "c2": Color("5a4418"), "accent": Color("ffd97a"), "shine": 0.36, "warm": 0.72},
	"deluxe": {"c1": Color("2c1d52"), "c2": Color("54307f"), "accent": Color("d9b6ff"), "shine": 0.5, "warm": 0.2},
}
const SEAM_Y := 52.0
## 有美术图时封口线按画上去的撕裂带位置走（美术图 480x680，换算到 240x340 空间）
const ART_SEAM_Y := {"normal": 62.0, "premium": 26.0, "deluxe": 62.0}
## 有美术图时标题落在画好的铭牌里，没有铭牌的档位就不写字
const ART_TITLE_Y := {"normal": 298.0, "premium": 300.0, "deluxe": 270.0}
const PACK_TITLES := {"normal": "普通田园包", "premium": "高级珍藏包", "deluxe": "豪华典藏包"}
const SEAM_POINTS := 20
const SEED := 20261122
const DRAG_TARGET_RATIO := 0.69
const COMPLETE_AT := 0.88
const MAX_LIFT := 15.0
const FOIL_STEP_DELTA := 0.075
static var pack_textures: Dictionary = {}
static var pack_has_art: Dictionary = {}

var progress := 0.0
var is_dragging := false
var is_completed := false
## 控制器在入场动画结束前设为 false，避免提前拖动。
var input_enabled := true
var drag_area: Control
var drag_exclusions: Array[Control] = []
var can_complete: Callable
## 外观档位，在 add_child 之前设置
var style := "normal"
var hint_text := "按住金色封口，向右拖动"
var show_hint := true
var reduced_motion := false
## 包内透出的稀有度色光。调用方按本包最高星设置，撕开前是边缘微光，撕开后从袋口喷出来。
var glow_color := Color("ffe08a")

var _seam := PackedVector2Array()
var _top: Polygon2D
var _bottom: Polygon2D
var _line: Line2D
var _line_glow: Line2D
var _edge: Line2D
var _glint: Line2D
var _inside: TextureRect
var _aura: Panel
var _shadow: Panel
var _inside_tex: ImageTexture
var _uv_scale := Vector2.ONE
var _seam_y := SEAM_Y
var _hint: Label
var _drag_start := Vector2.ZERO
var _snap_tween: Tween
var _exit_tween: Tween
var _hover_tween: Tween
var _shine_mat: ShaderMaterial
var _last_step := -1.0
var _stand_hover := false
var stand_selectable := false

func _style_conf() -> Dictionary:
	return PACK_STYLES.get(style, PACK_STYLES["normal"])

func _ready() -> void:
	size = PACK_SIZE
	pivot_offset = PACK_SIZE * 0.5
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not pack_textures.has(style):
		pack_textures[style] = _load_pack_art(style)
	# 封口线对齐画上去的撕裂带：美术图的带子位置各档不同，硬套一个常量会撕歪
	if pack_has_art.get(style, false):
		_seam_y = float(ART_SEAM_Y.get(style, SEAM_Y))
	_seam = _make_seam()
	_build()
	mouse_entered.connect(_on_stand_enter)
	mouse_exited.connect(_on_stand_exit)

func _make_seam() -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED ^ int(Time.get_ticks_usec() & 0x7fffffff) ^ (get_instance_id() & 0x7fffffff)
	var raw: Array = []
	for i in SEAM_POINTS:
		raw.append(rng.randf_range(-5.8, 5.8))
	var out := PackedVector2Array()
	for i in SEAM_POINTS:
		var prev: float = raw[maxi(i - 1, 0)]
		var cur: float = raw[i]
		var next: float = raw[mini(i + 1, SEAM_POINTS - 1)]
		var smooth: float = (prev + cur * 2.0 + next) / 4.0
		out.append(Vector2(PACK_SIZE.x * float(i) / float(SEAM_POINTS - 1), _seam_y + smooth))
	return out

func _build() -> void:
	# 包体渗光：贴在卡包矩形外面的一圈有色外发光，颜色 = 本包最高星
	_aura = Panel.new()
	_aura.position = Vector2.ZERO
	_aura.size = PACK_SIZE
	_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var aura_style := StyleBoxFlat.new()
	aura_style.bg_color = Color(0, 0, 0, 0)
	aura_style.set_corner_radius_all(18)
	aura_style.shadow_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.09)
	aura_style.shadow_size = 16
	_aura.add_theme_stylebox_override("panel", aura_style)
	add_child(_aura)

	_shadow = Panel.new()
	_shadow.position = Vector2(6, 10)
	_shadow.size = PACK_SIZE
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow_style := StyleBoxFlat.new()
	shadow_style.bg_color = Color(0.02, 0.02, 0.06, 0.5)
	shadow_style.set_corner_radius_all(16)
	shadow_style.shadow_color = Color(0, 0, 0, 0.45)
	shadow_style.shadow_size = 16
	_shadow.add_theme_stylebox_override("panel", shadow_style)
	add_child(_shadow)

	if not pack_textures.has(style):pack_textures[style] = _load_pack_art(style)
	var tex: Texture2D = pack_textures[style]
	# UV 用像素坐标写死会更省事，但美术图是 2 倍分辨率，采样前要按纹理尺寸换算
	_uv_scale = tex.get_size() / PACK_SIZE

	# 袋口内腔：撕开后露出的是"内壁渐亮 + 深处暗"，不再是死黑一块。
	# 必须画在下半片之下：内腔只有缝隙里那一截该露出来，露出更多就成了压在包面上的黑块。
	_inside_tex = _make_inside_texture()
	_inside = TextureRect.new()
	_inside.texture = _inside_tex
	_inside.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inside.stretch_mode = TextureRect.STRETCH_SCALE
	_inside.position = Vector2(4, _seam_y - 14)
	_inside.size = Vector2(PACK_SIZE.x - 8, 40)
	_inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_inside)

	_bottom = Polygon2D.new()
	_bottom.texture = tex
	var bp := PackedVector2Array()
	for p in _seam:
		bp.append(p)
	bp.append(Vector2(PACK_SIZE.x, PACK_SIZE.y))
	bp.append(Vector2(0, PACK_SIZE.y))
	_bottom.polygon = bp
	_bottom.uv = _uvs(bp)
	add_child(_bottom)
	_shine_mat = ShaderMaterial.new()
	_shine_mat.shader = PackShineShader
	_shine_mat.set_shader_parameter("strength", _style_conf().shine)
	_shine_mat.set_shader_parameter("warm", _style_conf().get("warm", 0.0))
	_shine_mat.set_shader_parameter("speed",0.0 if reduced_motion else 0.2)
	_bottom.material = _shine_mat
	# 有美术图时，胡萝卜纹章和标题已经画在图上了，再叠一层就是重影。
	var has_art: bool = pack_has_art.get(style, false)
	if not has_art:
		var crest := Crest.new()
		crest.ink = _style_conf().accent
		crest.position = Vector2(58,103)
		crest.size = Vector2(124,124)
		_bottom.add_child(crest)
	if not has_art or ART_TITLE_Y.has(style):
		# 美术图底部有空白铭牌，标题正好写进去；没有铭牌的档位不加字
		var title := Label.new()
		title.text = str(PACK_TITLES.get(style, "萝卜卡包"))
		title.position = Vector2(0, float(ART_TITLE_Y.get(style, 237.0)) if has_art else 237.0)
		title.size = Vector2(PACK_SIZE.x,46)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_theme_font_override("font",FONT)
		title.add_theme_font_size_override("font_size",20 if has_art else 27)
		# 普通包是苔绿封面配黄铜件，铭牌字用淡金，不用它的蓝色光效色。
		title.add_theme_color_override("font_color", Color("ecdca4") if has_art and style == "normal" else _style_conf().accent)
		title.add_theme_constant_override("outline_size", 4)
		title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.85))
		_bottom.add_child(title)

	_top = Polygon2D.new()
	_top.texture = tex
	_top.material = _shine_mat
	_apply_progress(0.0)
	add_child(_top)

	_line = Line2D.new()
	_line.width = 3.0
	_line.default_color = Color("ffe9a8")
	_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_line.antialiased = true
	_line.visible = false
	add_child(_line)

	# 裂口漏光：比裂线更粗更柔的同色光晕，撕到哪亮到哪
	_line_glow = Line2D.new()
	_line_glow.width = 11.0
	_line_glow.default_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.42)
	_line_glow.joint_mode = Line2D.LINE_JOINT_ROUND
	_line_glow.antialiased = true
	_line_glow.visible = false
	add_child(_line_glow)

	# 撕口纸边：撕开后沿封口有一条暗线，袋口才读得出"纸有厚度"
	_edge = Line2D.new()
	_edge.width = 5.0
	_edge.default_color = Color(0.0, 0.0, 0.0, 0.0)
	_edge.points = _seam
	_edge.visible = false
	add_child(_edge)

	_glint = Line2D.new()
	_glint.width = 2.0
	_glint.default_color = Color(1.0, 0.93, 0.72, 0.55)
	_glint.points = PackedVector2Array([Vector2(14, _seam_y), Vector2(PACK_SIZE.x - 14, _seam_y)])
	add_child(_glint)

	_hint = Label.new()
	_hint.text = hint_text
	_hint.position = Vector2(-40, PACK_SIZE.y + 18)
	_hint.size = Vector2(PACK_SIZE.x + 80, 26)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", Color("c9bda4"))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = show_hint
	add_child(_hint)

## 真实美术图优先；缺图时退回程序化贴图，预览和测试环境不会被图挡住
func _load_pack_art(kind: String) -> Texture2D:
	var path: String = PACK_ART.get(kind, "")
	if path != "" and ResourceLoader.exists(path):
		var art := load(path)
		if art is Texture2D:
			pack_has_art[kind] = true
			return art
	pack_has_art[kind] = false
	return _make_pack_texture()

func _uvs(points: PackedVector2Array) -> PackedVector2Array:
	if is_equal_approx(_uv_scale.x, 1.0) and is_equal_approx(_uv_scale.y, 1.0):
		return points
	var out := PackedVector2Array()
	for p in points:
		out.append(p * _uv_scale)
	return out

func _make_pack_texture() -> ImageTexture:
	var w := int(PACK_SIZE.x)
	var h := int(PACK_SIZE.y)
	var conf := _style_conf()
	var top_col: Color = conf.c1
	var bot_col: Color = conf.c2
	var accent: Color = conf.accent
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	# 竖向渐变底
	for y in h:
		var t := float(y) / float(h - 1)
		img.fill_rect(Rect2i(0, y, w, 1), top_col.lerp(bot_col, t))

	# 稀疏斜织纹：只提亮 12%，斜向而不是竖条，才不会像条形码
	for i in range(0, w + h, 30):
		for y in h:
			var x := i - y
			if x >= 0 and x < w:
				var t := float(y) / float(h - 1)
				img.set_pixel(x, y, top_col.lerp(bot_col, t).lightened(0.12))

	# 斜向金属反光带（从左上扫到右下）
	var band_w := 26
	for y in h:
		var cx := int(w * 0.42 + (float(y) - h * 0.5) * 0.42)
		for dx in range(-band_w, band_w + 1):
			var x := cx + dx
			if x < 0 or x >= w:
				continue
			var k := 1.0 - absf(float(dx)) / float(band_w)
			var cur := img.get_pixel(x, y)
			img.set_pixel(x, y, cur.lerp(Color(1, 1, 1, 1), k * 0.09))

	# 封口带
	var seam := int(SEAM_Y)
	var seal := Color("cfa62c")
	img.fill_rect(Rect2i(0, seam - 9, w, 18), seal.darkened(0.28))
	img.fill_rect(Rect2i(0, seam - 8, w, 4), seal.lightened(0.22))
	img.fill_rect(Rect2i(0, seam - 8, w, 1), seal.lightened(0.6))
	img.fill_rect(Rect2i(0, seam + 7, w, 1), seal.darkened(0.55))

	# 边框
	img.fill_rect(Rect2i(0, 0, w, 3), accent.darkened(0.2))
	img.fill_rect(Rect2i(0, h - 3, w, 3), accent.darkened(0.2))
	img.fill_rect(Rect2i(0, 0, 3, h), accent.darkened(0.2))
	img.fill_rect(Rect2i(w - 3, 0, 3, h), accent.darkened(0.2))

	for i in 9:
		for edge in [12,h-16]:
			img.fill_rect(Rect2i(17+i*24,edge,14,2),accent.darkened(0.26))
	return ImageTexture.create_from_image(img)

## 袋口内腔纹理：上缘是本包稀有度色光，往下迅速衰减成暗腔，两侧内壁压暗读出厚度
func _make_inside_texture() -> ImageTexture:
	var w := 232
	var h := 44
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var dark := Color("0a1018")
	var hot := glow_color.lerp(Color(1, 1, 1), 0.45)
	for y in h:
		var t := float(y) / float(h - 1)
		var k: float = clampf(1.0 - t / 0.62, 0.0, 1.0)
		img.fill_rect(Rect2i(0, y, w, 1), dark.lerp(hot, k * k))
	for y in h:
		for x in 12:
			var f := float(x) / 12.0
			img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.55 * (1.0 - f)))
			img.set_pixel(w - 1 - x, y, img.get_pixel(w - 1 - x, y).darkened(0.55 * (1.0 - f)))
	return ImageTexture.create_from_image(img)

## 换透光色：买到包之后才知道最高星，这时才把档位色换成真正的稀有度色
func set_glow_color(color: Color) -> void:
	glow_color = color
	if _inside != null:
		_inside_tex = _make_inside_texture()
		_inside.texture = _inside_tex
	if _line_glow != null:
		_line_glow.default_color = Color(color.r, color.g, color.b, 0.42)
	if _aura != null:
		var aura_style2: StyleBoxFlat = _aura.get_theme_stylebox("panel")
		if aura_style2 != null:
			aura_style2.shadow_color = Color(color.r, color.g, color.b, 0.09 + 0.33 * progress)

func _apply_progress(value: float) -> void:
	progress = clampf(value, 0.0, 1.0)
	var front := progress * PACK_SIZE.x
	var poly := PackedVector2Array()
	var uvs := PackedVector2Array()
	poly.append(Vector2(0, 0))
	uvs.append(Vector2(0, 0))
	poly.append(Vector2(PACK_SIZE.x, 0))
	uvs.append(Vector2(PACK_SIZE.x, 0))
	for i in range(SEAM_POINTS - 1, -1, -1):
		var base := _seam[i]
		var lift := clampf((front - base.x) / 26.0, 0.0, 1.0)
		var curve := lift * lift * (3.0 - 2.0 * lift)
		poly.append(Vector2(base.x, base.y - MAX_LIFT * curve))
		uvs.append(base)
	if _top != null:
		_top.polygon = poly
		_top.uv = _uvs(uvs)
	_update_line()
	if _glint != null:
		_glint.modulate = Color(1, 1, 1, 0.45 + progress * 0.55)
	if _edge != null:
		_edge.visible = progress > 0.04
		_edge.default_color = Color(0.0, 0.0, 0.0, 0.16 + 0.26 * progress)
	if _inside != null:
		# 未撕开时内腔必须藏起来，否则会在封口下方露出一条黑边
		_inside.visible = progress > 0.02
		# 内腔必须几乎不透明：半透明压在深色桌面上会读成一条黑带
		_inside.modulate = Color(1, 1, 1, 0.92 + 0.08 * progress)
	# 包体渗光随撕开增强：越接近撕开，外面那圈色光越亮越大
	if _aura != null:
		var aura_style: StyleBoxFlat = _aura.get_theme_stylebox("panel")
		if aura_style != null:
			aura_style.shadow_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.09 + 0.33 * progress)
			aura_style.shadow_size = int(14.0 + 18.0 * progress)
	# 拖动中整包轻微抖，手感更像在撕；松手/完成时归零
	if is_dragging:
		rotation = sin(float(Time.get_ticks_msec()) * 0.048) * (0.008 + 0.012 * progress) * (0.5 + 0.5 * progress)
		if progress - _last_step >= FOIL_STEP_DELTA:
			_last_step = progress
			_emit_foil_flake(front)
			tear_step.emit(progress)
	tear_progress_changed.emit(progress)

func _emit_foil_flake(front_x: float) -> void:
	if reduced_motion or not is_inside_tree():
		return
	var accent: Color = _style_conf().get("accent", glow_color)
	for _k in 2:
		var flake := Panel.new()
		var sz := randf_range(3.5, 7.0)
		var st := StyleBoxFlat.new()
		st.bg_color = accent.lerp(Color.WHITE, randf_range(0.35, 0.8))
		st.set_corner_radius_all(1)
		flake.add_theme_stylebox_override("panel", st)
		flake.size = Vector2(sz, sz * 0.72)
		flake.pivot_offset = flake.size * 0.5
		flake.position = Vector2(clampf(front_x, 8.0, PACK_SIZE.x - 8.0), _seam_y) + Vector2(randf_range(-5.0, 5.0), randf_range(-4.0, 4.0))
		flake.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flake.z_index = 8
		add_child(flake)
		var drift := Vector2(randf_range(16.0, 52.0), randf_range(-34.0, 14.0))
		var tw := flake.create_tween()
		tw.tween_property(flake, "position", flake.position + drift, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(flake, "rotation", randf_range(-2.6, 2.6), 0.28)
		tw.parallel().tween_property(flake, "modulate:a", 0.0, 0.28)
		tw.chain().tween_callback(flake.queue_free)

func _on_stand_enter() -> void:
	if not stand_selectable or input_enabled or is_completed or reduced_motion:
		return
	_stand_hover = true
	stand_hovered.emit(true)
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	z_index = 12
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "scale", Vector2.ONE * 0.885, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _aura != null:
		var st := _aura.get_theme_stylebox("panel") as StyleBoxFlat
		if st != null:
			st.shadow_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.28)
			st.shadow_size = 24

func _on_stand_exit() -> void:
	if not _stand_hover:
		return
	_stand_hover = false
	stand_hovered.emit(false)
	if not stand_selectable or input_enabled or is_completed:
		return
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	z_index = 5
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "scale", Vector2.ONE * 0.82, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _aura != null:
		var st := _aura.get_theme_stylebox("panel") as StyleBoxFlat
		if st != null:
			st.shadow_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.09)
			st.shadow_size = 16

func _update_line() -> void:
	if _line == null:
		return
	var front := progress * PACK_SIZE.x
	var pts := PackedVector2Array()
	for i in SEAM_POINTS:
		var base := _seam[i]
		if base.x > front + 1.0:
			break
		pts.append(base + Vector2(0, 1))
	if pts.size() < 2:
		_line.visible = false
		if _line_glow != null:
			_line_glow.visible = false
		return
	pts.append(Vector2(front, _seam_y + 1))
	_line.points = pts
	_line.visible = true
	if _line_glow != null:
		_line_glow.points = pts
		_line_glow.visible = true

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		clicked.emit()

## 在等待撕包时，整个操作台都可以开始拖动。按钮继续接收自己的点击。
func _input(event: InputEvent) -> void:
	if not input_enabled or is_completed or not is_visible_in_tree():
		return
	var surface := drag_area if is_instance_valid(drag_area) else self
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not is_dragging:
			var local: Vector2 = surface.get_global_transform_with_canvas().affine_inverse() * event.position
			if not Rect2(Vector2.ZERO, surface.size).has_point(local):
				return
			for control in drag_exclusions:
				if is_instance_valid(control) and control.is_visible_in_tree():
					var button_pos: Vector2 = control.get_global_transform_with_canvas().affine_inverse() * event.position
					if Rect2(Vector2.ZERO, control.size).has_point(button_pos):
						return
			_kill_snap()
			_last_step = -1.0
			_apply_progress(0.0)
			_drag_start = local
			is_dragging = true
			tear_started.emit()
		elif not event.pressed and is_dragging:
			_update_drag(surface, event.position)
			_release()
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and is_dragging:
		_update_drag(surface, event.position)
		if progress >= COMPLETE_AT:
			complete_now()
		get_viewport().set_input_as_handled()

func _update_drag(surface: Control, pointer: Vector2) -> void:
	var local := surface.get_global_transform_with_canvas().affine_inverse() * pointer
	var delta := local - _drag_start
	var target := PACK_SIZE.x * DRAG_TARGET_RATIO
	if delta.x <= 0.0 or delta.x < absf(delta.y) * 0.68:
		_apply_progress(0.0)
		return
	var raw := clampf(delta.x / target, 0.0, 1.15)
	# Tactile nonlinear foil resistance: taut bite on initial seal, smooth tear, quick snap past 78%
	var shaped := raw * 0.78 if raw < 0.18 else (0.1404 + (raw - 0.18) * 1.055 if raw < 0.78 else 0.7734 + (raw - 0.78) * 1.25)
	_apply_progress(shaped)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_dragging:
			_release()

func _release() -> void:
	is_dragging = false
	rotation = 0.0
	if progress >= COMPLETE_AT:
		complete_now()
	else:
		tear_cancelled.emit()
		snap_back()

func snap_back() -> void:
	_kill_snap()
	var tw := create_tween()
	tw.tween_method(_apply_progress, progress, 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_snap_tween = tw

func auto_tear() -> void:
	if is_completed or is_dragging:
		return
	input_enabled = false
	_kill_snap()
	tear_started.emit()
	var tw := create_tween()
	tw.tween_method(_apply_progress, progress, 1.0, 0.13 if reduced_motion else 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(complete_now)
	_snap_tween = tw

func complete_now() -> void:
	if is_completed:
		return
	if can_complete.is_valid() and not can_complete.call():
		input_enabled = true
		is_dragging = false
		rotation = 0.0
		tear_cancelled.emit()
		snap_back()
		return
	is_completed = true
	is_dragging = false
	rotation = 0.0
	_kill_snap()
	_apply_progress(1.0)
	if _hint != null:
		_hint.visible = false
	var time := 0.12 if reduced_motion else 0.28
	var tw := create_tween()
	tw.tween_property(_top, "modulate", Color.TRANSPARENT, time)
	if not reduced_motion:
		tw.parallel().tween_property(_top, "position", Vector2(112,-96), time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_top, "rotation", 0.32, time)
		tw.parallel().tween_property(_bottom, "position", Vector2(0,12), time)
	tw.parallel().tween_property(_line, "modulate", Color.TRANSPARENT, time)
	if _line_glow != null:
		tw.parallel().tween_property(_line_glow, "modulate", Color.TRANSPARENT, time)
	if _edge != null:
		tw.parallel().tween_property(_edge, "modulate", Color(1, 1, 1, 0), time)
	tw.parallel().tween_property(_glint, "modulate", Color.TRANSPARENT, time)
	# 袋口内腔与投影必须跟着一起退场，否则撕开后会在包顶留下一块深色矩形
	if _inside != null:
		tw.parallel().tween_property(_inside, "modulate", Color(1, 1, 1, 0), time)
	if _shadow != null:
		tw.parallel().tween_property(_shadow, "modulate", Color(1, 1, 1, 0), 0.12)
	if _aura != null:
		tw.parallel().tween_property(_aura, "modulate", Color(1, 1, 1, 0), time)
	_exit_tween = tw
	tw.tween_callback(tear_completed.emit)

func reset_pack() -> void:
	_kill_snap()
	if _exit_tween != null and _exit_tween.is_valid():
		_exit_tween.kill()
	is_completed = false
	is_dragging = false
	rotation = 0.0
	_top.position = Vector2.ZERO
	_top.rotation = 0.0
	_top.modulate = Color.WHITE
	_bottom.position = Vector2.ZERO
	_shadow.position = Vector2(6, 10)
	_shadow.modulate = Color.WHITE
	_line.modulate = Color.WHITE
	if _line_glow != null:
		_line_glow.modulate = Color.WHITE
	if _edge != null:
		_edge.modulate = Color.WHITE
	if _inside != null:
		_inside.modulate = Color.WHITE
	if _aura != null:
		_aura.modulate = Color.WHITE
	_glint.modulate = Color.WHITE
	_hint.visible = true
	_apply_progress(0.0)

func _kill_snap() -> void:
	if _snap_tween != null and _snap_tween.is_valid():
		_snap_tween.kill()
	_snap_tween = null

func _exit_tree() -> void:
	_kill_snap()
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	if _exit_tween != null and _exit_tween.is_valid():
		_exit_tween.kill()
