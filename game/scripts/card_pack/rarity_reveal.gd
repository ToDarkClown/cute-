extends Control
## 稀有度揭晓演出，挂在屏幕层。只做视觉，不改变卡片状态与奖励。
## 层次：压暗 → 柔光柱 → 核心光束 → 闪白 → 多层冲击波 → 放射线 → 粒子 → 卡片弹跳 → 徽标。
signal finished

const TIER_NORMAL := 0
const TIER_RARE := 1
const TIER_SR := 2
const TIER_SSR := 3

const RaysShader = preload("res://scripts/card_pack/shaders/rays.gdshader")

var _dim: ColorRect
var _flash: ColorRect
var _beam: TextureRect
var _beam_core: ColorRect
var _beam_glow: TextureRect
var _beam_tex2: Texture2D
var _rays_fx: ColorRect
var _rays_mat: ShaderMaterial
var _rings: Array = []
var _badge: Label
var _tween: Tween
var _charge_tween: Tween
var _bounce_tween: Tween
var _beam_tex: Texture2D
var _burst_tweens: Array[Tween] = []
var _particle_layer: Control

var _shake_target: Control
var _shake_amount := 0.0
var _shake_time := 0.0
var _shake_total := 0.0
var _shake_origin := Vector2.ZERO

var _card_view
var _card_base_scale := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(true)
	_beam_tex = _make_beam_texture()

	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.01, 0.05, 0.0)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 本层 z_index=60，卡是 40；暗场必须压在卡下面而不是盖住卡面
	_dim.z_index = -40
	add_child(_dim)

	_beam_glow = TextureRect.new()
	_beam_glow.texture = _beam_tex
	_beam_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_beam_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_beam_glow.visible = false
	_beam_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 光要从卡背后射出来，不能糊在卡面上
	_beam_glow.z_index = -35
	add_child(_beam_glow)

	_beam_tex2 = _make_beam_soft(48, 192)
	_beam = TextureRect.new()
	_beam.texture = _beam_tex2
	_beam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_beam.stretch_mode = TextureRect.STRETCH_SCALE
	_beam.modulate = Color(1.0, 0.9, 0.55, 0.0)
	_beam.visible = false
	_beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beam.z_index = -30
	add_child(_beam)

	_beam_core = ColorRect.new()
	_beam_core.color = Color(1, 1, 1, 0)
	_beam_core.visible = false
	_beam_core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beam_core.z_index = -29
	add_child(_beam_core)

	_rays_fx = ColorRect.new()
	_rays_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays_fx.z_index = -25
	_rays_fx.visible = false
	_rays_mat = ShaderMaterial.new()
	_rays_mat.shader = RaysShader
	_rays_fx.material = _rays_mat
	add_child(_rays_fx)

	for i in 3:
		var ring := _make_ring(68.0, Color(1, 1, 1, 0.9), 6.0)
		add_child(ring)
		_rings.append(ring)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)

	_badge = Label.new()
	_badge.text = ""
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.add_theme_font_size_override("font_size", 38)
	_badge.add_theme_color_override("font_color", Color("ffe9a8"))
	_badge.add_theme_color_override("font_shadow_color", Color(0.2, 0.1, 0.02, 0.9))
	_badge.add_theme_constant_override("shadow_offset_x", 2)
	_badge.add_theme_constant_override("shadow_offset_y", 3)
	_badge.add_theme_constant_override("outline_size", 8)
	_badge.add_theme_color_override("font_outline_color", Color(0.16, 0.08, 0.02, 0.92))
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.visible = false
	add_child(_badge)
	_particle_layer = Control.new()
	_particle_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_particle_layer)

	var font_path := "res://assets/fonts/noto_sans_cjk_sc_regular.otf"
	if ResourceLoader.exists(font_path):
		_badge.add_theme_font_override("font", load(font_path))

	hide_all()

## 2D 柔光柱：横向柔边 + 纵向从底部向上淡出，比纯色矩形有体积
func _make_beam_soft(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var t := float(y) / float(maxi(1, h - 1))
		var vy := clampf((1.0 - t) * 1.25, 0.0, 1.0)
		vy *= vy
		for x in w:
			var u := float(x) / float(maxi(1, w - 1))
			var hx := 1.0 - absf(u - 0.5) * 2.0
			var a := pow(clampf(hx, 0.0, 1.0), 2.4) * vy
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

## 横向柔边渐变，用来做有衰减的光柱而不是一根实心色条
func _make_beam_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0,Color(1,1,1,0))
	g.set_color(1,Color(1,1,1,0))
	g.add_point(0.26, Color(1, 1, 1, 0.35))
	g.add_point(0.5, Color(1, 1, 1, 1.0))
	g.add_point(0.74, Color(1, 1, 1, 0.35))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0.0, 0.0)
	t.fill_to = Vector2(1.0, 0.0)
	t.width = 128
	t.height = 8
	return t

func _make_ring(radius: float, color: Color, width: float) -> Line2D:
	var pts := PackedVector2Array()
	var n := 72
	for i in n + 1:
		var a := TAU * float(i) / float(n)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	var line := Line2D.new()
	line.points = pts
	line.width = width
	line.default_color = color
	line.antialiased = true
	line.visible = false
	return line

func hide_all() -> void:
	visible = false
	_dim.color = Color(0.02, 0.01, 0.05, 0.0)
	_flash.color = Color(1, 1, 1, 0)
	_beam.visible = false
	_beam_core.visible = false
	_beam_glow.visible = false
	for r in _rings:
		r.visible = false
	_rays_fx.visible = false
	_badge.visible = false

func cancel() -> void:
	_kill()
	_stop_shake()
	hide_all()

func _kill() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _charge_tween != null and _charge_tween.is_valid():
		_charge_tween.kill()
	_charge_tween = null
	if _bounce_tween != null and _bounce_tween.is_valid():
		_bounce_tween.kill()
		if is_instance_valid(_card_view):
			_card_view.scale = Vector2.ONE * _card_base_scale
	_bounce_tween = null
	for tween in _burst_tweens:
		tween.kill()
	_burst_tweens.clear()
	for particle in _particle_layer.get_children():
		_particle_layer.remove_child(particle)
		particle.queue_free()

## SSR 翻到侧边时的"金光漏出"
func flash_charge(center: Vector2, color: Color) -> void:
	if _charge_tween != null and _charge_tween.is_valid():
		_charge_tween.kill()
	visible = true
	_beam_glow.visible = true
	_beam_glow.position = center + Vector2(-52, -200)
	_beam_glow.size = Vector2(104, 400)
	_beam_glow.scale = Vector2(1.0, 1.0)
	_beam_glow.modulate = Color(color.r, color.g, color.b, 0.0)
	_beam.visible = true
	_beam.position = center + Vector2(-4, -200)
	_beam.size = Vector2(8, 400)
	_beam.scale = Vector2(1.0, 1.0)
	_beam.modulate = Color(1.0, 0.96, 0.82, 0.0)
	_charge_tween = create_tween()
	# 翻到侧边时先把背景压低，让人只看得到那道金光
	_charge_tween.tween_property(_dim, "color", Color(0.06, 0.04, 0.02, 0.55), 0.16)
	_charge_tween.parallel().tween_property(_beam_glow, "modulate", Color(color.r, color.g, color.b, 0.55), 0.1)
	_charge_tween.parallel().tween_property(_beam, "modulate", Color(1.0, 0.96, 0.82, 0.9), 0.1)
	_charge_tween.parallel().tween_property(_beam_glow, "scale", Vector2(1.0, 1.2), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_spawn_dots(center, 10, [Color("ffcc72"), Color("e6b671")], 75.0, 154.0, 2.0, 5.0, true)

func play(center: Vector2, tier: int, color: Color, card_view = null, shake_target: Control = null, lightweight: bool = false) -> void:
	cancel()
	visible = true
	position = Vector2.ZERO
	_card_view = card_view
	if card_view != null and is_instance_valid(card_view):
		_card_base_scale = card_view.scale.x
	else:
		_card_base_scale = 1.0
	_shake_target = shake_target
	_shake_origin = shake_target.position if is_instance_valid(shake_target) else Vector2.ZERO
	_place(center)
	if lightweight:
		_play_local(center, tier, color)
		return
	match tier:
		TIER_RARE:
			_play_rare(center, color)
		TIER_SR:
			_play_sr(center, color)
		TIER_SSR:
			_play_ssr(center, color)
		_:
			_play_normal(center, color)

## 多张卡同时揭晓时的局部版：只出环、粒子和卡体弹跳，不叠全屏闪光和光柱
func _play_local(center: Vector2, tier: int, color: Color) -> void:
	var ring: Line2D = _rings[0]
	ring.position = center
	ring.default_color = Color(color.r, color.g, color.b, 0.95)
	ring.scale = Vector2(0.14, 0.14)
	ring.visible = true
	_tween = create_tween()
	_tween.tween_property(ring, "scale", Vector2(1.5 + float(tier) * 0.32, 1.5 + float(tier) * 0.32), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(ring, "modulate", Color(1, 1, 1, 0.0), 0.42)
	var count: int = [10, 22, 40, 54][clampi(tier, 0, 3)]
	_spawn_dots(center, count, [color, Color(1, 1, 1)], 110.0, 360.0, 4.0, 12.0)
	_bounce_card(0.0, 1.03 + float(tier) * 0.035)
	_tween.tween_interval(0.1)
	_tween.tween_callback(_done)

func _place(center: Vector2) -> void:
	for i in _rings.size():
		var r: Line2D = _rings[i]
		r.position = center
		r.scale = Vector2(0.1, 0.1)
		r.modulate = Color.WHITE
		r.visible = false
	_rays_fx.visible = false
	_beam.visible = false
	_beam_core.visible = false
	_beam_glow.visible = false
	_badge.position = Vector2(size.x * 0.5 - 220.0, 72.0)
	_badge.size = Vector2(440, 56)

func _play_normal(center: Vector2, color: Color) -> void:
	_spawn_dots(center, 10, [color, Color(1, 1, 1)], 70.0, 150.0, 4.0, 8.0)
	var ring: Line2D = _rings[0]
	ring.position = center
	ring.default_color = Color(color.r, color.g, color.b, 0.85)
	ring.scale = Vector2(0.2, 0.2)
	ring.visible = true
	_tween = create_tween()
	_tween.tween_property(ring, "scale", Vector2(0.8, 0.8), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(ring, "modulate", Color(1, 1, 1, 0.0), 0.26)
	_tween.tween_callback(_done)

func _play_rare(center: Vector2, color: Color) -> void:
	_spawn_dots(center, 22, [Color(0.7, 0.86, 1.0), Color(1, 1, 1), color], 120.0, 300.0, 4.0, 11.0)
	_rings[0].position = center
	_rings[0].default_color = Color(0.55, 0.8, 1.0, 0.95)
	_rings[0].scale = Vector2(0.16, 0.16)
	_rings[0].visible = true
	_rings[1].position = center
	_rings[1].default_color = Color(0.85, 0.95, 1.0, 0.7)
	_rings[1].scale = Vector2(0.16, 0.16)
	_rings[1].visible = true
	_tween = create_tween()
	_tween.tween_property(_rings[0], "scale", Vector2(1.15, 1.15), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_rings[0], "modulate", Color(1, 1, 1, 0.0), 0.34)
	_tween.parallel().tween_property(_rings[1], "scale", Vector2(1.6, 1.6), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_rings[1], "modulate", Color(1, 1, 1, 0.0), 0.42)
	_tween.tween_interval(0.06)
	_tween.tween_callback(_done)

func _play_sr(center: Vector2, color: Color) -> void:
	_spawn_dots(center, 52, [Color(0.9, 0.62, 1.0), Color(0.7, 0.5, 1.0), Color(1, 1, 1), Color(1.0, 0.9, 0.6)], 180.0, 440.0, 5.0, 15.0)
	_fire_rays(center, Color(0.86, 0.7, 1.0), 0.48)
	_bounce_card(0.06, 1.08)
	_shake(6.0, 0.22)
	_dim.color = Color(0.02, 0.01, 0.05, 0.0)
	_flash.color = Color(0.94, 0.86, 1.0, 0.22)
	_rings[0].position = center
	_rings[0].default_color = Color(0.82, 0.55, 1.0, 1.0)
	_rings[0].scale = Vector2(0.14, 0.14)
	_rings[0].visible = true
	_rings[1].position = center
	_rings[1].default_color = Color(1.0, 0.88, 0.55, 0.9)
	_rings[1].scale = Vector2(0.14, 0.14)
	_rings[1].visible = true
	_rings[2].position = center
	_rings[2].default_color = Color(1, 1, 1, 0.85)
	_rings[2].scale = Vector2(0.14, 0.14)
	_rings[2].visible = true
	_tween = create_tween()
	_tween.tween_property(_dim, "color", Color(0.02, 0.01, 0.05, 0.36), 0.14)
	_tween.parallel().tween_property(_flash, "color:a", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_rings[0], "scale", Vector2(1.95, 1.95), 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_rings[0], "modulate", Color(1, 1, 1, 0.0), 0.50)
	_tween.parallel().tween_property(_rings[1], "scale", Vector2(2.55, 2.55), 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_rings[1], "modulate", Color(1, 1, 1, 0.0), 0.58)
	_tween.parallel().tween_property(_rings[2], "scale", Vector2(3.15, 3.15), 0.66).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_rings[2], "modulate", Color(1, 1, 1, 0.0), 0.66)
	_tween.parallel().tween_property(_dim, "color", Color(0.02, 0.01, 0.05, 0.0), 0.40).set_delay(0.28)
	_tween.tween_interval(0.10)
	_tween.tween_callback(_done)

func _play_ssr(center: Vector2, color: Color) -> void:
	_fire_rays(center, Color("e6b85c"), 0.72)
	_bounce_card(0.01, 1.15)
	_shake(10.5, 0.32)
	_flash.color = Color(1.0, 0.96, 0.84, 0.42)
	_badge.text = "★ 传说 ★"
	_badge.visible = true
	_badge.size = Vector2(210, 56)
	_badge.position = Vector2(clampf(center.x - 105.0, 0.0, size.x - 210.0), center.y - 228.0)
	_badge.modulate = Color(1, 1, 1, 0)
	_badge.scale = Vector2(0.55, 0.55)
	_badge.pivot_offset = _badge.size * 0.5
	_beam_glow.position = center + Vector2(-280, -330)
	_beam_glow.size = Vector2(560, 660)
	_beam_glow.modulate = Color(color.r, color.g, color.b, 0.0)
	_beam_glow.scale = Vector2(1.0, 0.25)
	_beam_glow.pivot_offset = Vector2(280, 330)
	_beam_glow.visible = true
	_beam.position = center + Vector2(-110, -340)
	_beam.size = Vector2(220, 680)
	_beam_core.position = center + Vector2(-30, -340)
	_beam_core.size = Vector2(60, 680)
	_beam_core.color = Color(1, 1, 1, 0)
	_beam_core.scale = Vector2(1.0, 0.25)
	_beam_core.pivot_offset = Vector2(30, 340)
	_beam_core.visible = true
	_beam.modulate = Color(1.0, 0.97, 0.86, 0.0)
	_beam.scale = Vector2(1.0, 0.25)
	_beam.pivot_offset = Vector2(110, 340)
	_beam.visible = true
	for i in _rings.size():
		var r: Line2D = _rings[i]
		r.position = center
		r.scale = Vector2(0.1, 0.1)
		r.visible = true
	_rings[0].default_color = Color(1, 1, 1, 1.0)
	_rings[1].default_color = Color(1.0, 0.86, 0.45, 1.0)
	_rings[2].default_color = Color(1.0, 0.6, 0.25, 0.9)
	_rings[0].width = 6.0
	_rings[1].width = 4.0
	_rings[2].width = 2.0
	_tween = create_tween()
	# 蓄力：压暗 + 柔光柱抬起 + 金白闪光衰减
	_tween.tween_property(_dim, "color", Color(0.06, 0.04, 0.02, 0.52), 0.1)
	_tween.parallel().tween_property(_flash, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_beam_glow, "modulate", Color(color.r, color.g, color.b, 0.92), 0.16)
	_tween.parallel().tween_property(_beam_glow, "scale", Vector2(1.0, 1.15), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_beam, "modulate", Color(1.0, 0.94, 0.76, 0.78), 0.18)
	_tween.parallel().tween_property(_beam, "scale", Vector2(1.0, 1.15), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_beam_core, "color", Color(1, 0.98, 0.9, 0.40), 0.18)
	_tween.parallel().tween_property(_beam_core, "scale", Vector2(1.0, 1.15), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_callback(_ssr_burst).set_delay(0.05)
	# 收束
	_tween.parallel().tween_property(_beam_glow, "modulate", Color(color.r, color.g, color.b, 0.0), 0.62)
	_tween.parallel().tween_property(_beam_glow, "scale", Vector2(1.0, 1.95), 0.66).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_beam, "modulate", Color(1.0, 0.97, 0.86, 0.0), 0.52)
	_tween.parallel().tween_property(_beam, "scale", Vector2(1.0, 1.95), 0.56).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_beam_core, "color", Color(1, 1, 1, 0.0), 0.44)
	_tween.parallel().tween_property(_beam_core, "scale", Vector2(1.0, 1.95), 0.52).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_dim, "color", Color.TRANSPARENT, 0.42).set_delay(0.16)
	_tween.parallel().tween_property(_badge, "modulate", Color.WHITE, 0.14)
	_tween.parallel().tween_property(_badge, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(0.16)
	_tween.tween_property(_badge, "modulate", Color(1, 1, 1, 0), 0.16)
	_tween.tween_callback(_done)

## 保底或保底保底升星的破格裂框特效：先闪原星级裂片，再爆新星级光环
func play_upgrade_crack(center: Vector2, from_color: Color, to_color: Color, label_text: String, shake_target: Control = null) -> void:
	if is_instance_valid(shake_target):
		_shake_target = shake_target
		_shake_origin = shake_target.position
		_shake(7.5, 0.24)
	visible = true
	_spawn_dots(center, 18, [from_color, Color.WHITE], 90.0, 210.0, 3.0, 7.0)
	_spawn_dots(center, 26, [to_color, Color("fff4d4"), Color.WHITE], 130.0, 310.0, 4.0, 10.0)
	var banner := Label.new()
	banner.text = label_text
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 22)
	banner.add_theme_color_override("font_color", Color("fff6dc"))
	banner.add_theme_constant_override("outline_size", 6)
	banner.add_theme_color_override("font_outline_color", Color(0.22, 0.10, 0.03, 0.94))
	var font_path := "res://assets/fonts/noto_sans_cjk_sc_regular.otf"
	if ResourceLoader.exists(font_path):
		banner.add_theme_font_override("font", load(font_path))
	banner.size = Vector2(240, 36)
	banner.position = Vector2(clampf(center.x - 120.0, 12.0, size.x - 252.0), center.y - 188.0)
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(0.65, 0.65)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_particle_layer.add_child(banner)
	var tw := banner.create_tween()
	tw.tween_property(banner, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(banner, "position:y", banner.position.y - 18.0, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(banner, "modulate:a", 0.0, 0.24).set_delay(0.32)
	tw.chain().tween_callback(banner.queue_free)

func _ssr_burst() -> void:
	var center: Vector2 = _rings[0].position
	_spawn_dots(center, 38, [Color("ffe4ad"), Color("eac16a"), Color("d69345")], 155.0, 320.0, 3.0, 8.0)
	_spawn_rise(center, 10, Color("ffe1a0"))
	# 三层冲击波，速度与宽度不同
	var rt := create_tween()
	_burst_tweens.append(rt)
	rt.tween_property(_rings[0], "scale", Vector2(2.2, 2.2), 0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rt.parallel().tween_property(_rings[0], "modulate", Color(1, 1, 1, 0.0), 0.46)
	rt.parallel().tween_property(_rings[1], "scale", Vector2(2.9, 2.9), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rt.parallel().tween_property(_rings[1], "modulate", Color(1, 1, 1, 0.0), 0.6)
	rt.parallel().tween_property(_rings[2], "scale", Vector2(3.6, 3.6), 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rt.parallel().tween_property(_rings[2], "modulate", Color(1, 1, 1, 0.0), 0.78)

## 向上飘的光屑
func _spawn_rise(center: Vector2, count: int, tint: Color) -> void:
	for i in count:
		var dot := Panel.new()
		var sz := randf_range(4.0, 10.0)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(1.0, 0.99, 0.92, 1.0)
		st.set_corner_radius_all(int(sz * 0.5))
		st.shadow_color = Color(tint.r, tint.g, tint.b, 0.95)
		st.shadow_size = int(sz * 1.2)
		dot.add_theme_stylebox_override("panel", st)
		dot.size = Vector2(sz, sz)
		dot.position = center + Vector2(randf_range(-140.0, 140.0), randf_range(40.0, 200.0))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_particle_layer.add_child(dot)
		var life := randf_range(0.55, 1.05)
		var tw := dot.create_tween()
		tw.tween_property(dot, "position", dot.position + Vector2(randf_range(-40.0, 40.0), randf_range(-300.0, -170.0)), life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(dot, "modulate", Color(1, 1, 1, 0.0), life).set_delay(life * 0.25)
		tw.chain().tween_callback(dot.queue_free)

## 卡后放射光束。用 csk_rays 思路的 canvas_item 版，比若干条 Line2D 更连贯。
func _fire_rays(center: Vector2, color: Color, life: float) -> void:
	var span := 870.0
	_rays_fx.size = Vector2(span, span)
	_rays_fx.position = center - Vector2(span, span) * 0.5
	_rays_fx.pivot_offset = _rays_fx.size * 0.5
	_rays_fx.rotation = randf_range(-0.1, 0.1)
	_rays_fx.scale = Vector2(0.85, 0.85)
	_rays_fx.modulate = Color.WHITE
	_rays_mat.set_shader_parameter("color", Color(color.r, color.g, color.b, 1.0))
	_rays_mat.set_shader_parameter("amount", 0.57)
	_rays_mat.set_shader_parameter("rays", 14.0)
	_rays_fx.visible = true
	var tw := create_tween()
	_burst_tweens.append(tw)
	tw.tween_property(_rays_fx, "rotation", randf_range(-0.22, 0.22), life).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_rays_fx, "scale", Vector2(1.35, 1.35), life).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_rays_fx, "modulate", Color(1, 1, 1, 0.0), life)

## 爆发时卡片瞬间放大再回弹
func _bounce_card(delay: float, factor: float) -> void:
	if _card_view == null or not is_instance_valid(_card_view):
		return
	var base := Vector2(_card_base_scale, _card_base_scale)
	_bounce_tween = create_tween()
	_bounce_tween.tween_interval(delay)
	_bounce_tween.tween_property(_card_view, "scale", base * factor, 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_bounce_tween.tween_property(_card_view, "scale", base, 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## 屏幕层抖动。抖的是整个演出层的父节点，所以卡与特效一起晃。
func _shake(amount: float, duration: float) -> void:
	if _shake_target == null or not is_instance_valid(_shake_target):
		return
	_shake_amount = amount
	_shake_time = duration
	_shake_total = duration

func _stop_shake() -> void:
	if _shake_target != null and is_instance_valid(_shake_target):
		_shake_target.position = _shake_origin
	_shake_time = 0.0
	_shake_amount = 0.0
	_shake_target = null

func _process(delta: float) -> void:
	if _shake_time <= 0.0 or _shake_target == null or not is_instance_valid(_shake_target):
		return
	_shake_time -= delta
	if _shake_time <= 0.0:
		_shake_target.position = _shake_origin
		return
	var k := _shake_time / maxf(0.001, _shake_total)
	k = k * k
	_shake_target.position = _shake_origin + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_amount * k

## 爆发粒子。用 Tween 驱动的精灵而不是 CPUParticles2D：
## 后者在本工程的兼容渲染器 + 一次性触发组合下没有稳定出图。
func _spawn_dots(center: Vector2, count: int, palette: Array, speed_lo: float, speed_hi: float, size_lo: float, size_hi: float, converge: bool = false) -> void:
	for i in count:
		var dot := Panel.new()
		var tint: Color = palette[randi() % palette.size()]
		var sz := randf_range(size_lo, size_hi)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1.0, 0.99, 0.94, 1.0)
		style.set_corner_radius_all(int(maxf(1.0, sz * 0.5)))
		style.shadow_color = Color(tint.r, tint.g, tint.b, 0.95)
		style.shadow_size = int(sz * 1.1)
		dot.add_theme_stylebox_override("panel", style)
		dot.size = Vector2(sz, sz)
		dot.pivot_offset = Vector2(sz, sz) * 0.5
		dot.position = center - Vector2(sz, sz) * 0.5
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.z_index = 6
		var angle := randf() * TAU
		var dist := randf_range(speed_lo, speed_hi)
		var offset := Vector2(cos(angle), sin(angle)) * dist
		if converge:
			dot.position += offset
		_particle_layer.add_child(dot)
		var life := 0.28 if converge else randf_range(0.42, 0.95)
		var tw := dot.create_tween()
		tw.tween_property(dot, "position", dot.position - offset if converge else dot.position + offset, life).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(dot, "scale", Vector2(0.2, 0.2), life)
		tw.parallel().tween_property(dot, "modulate", Color(1, 1, 1, 0.0), life).set_delay(life * 0.35)
		tw.chain().tween_callback(dot.queue_free)

func _done() -> void:
	visible = false
	_stop_shake()
	finished.emit()

func _exit_tree() -> void:
	_kill()
	_stop_shake()
