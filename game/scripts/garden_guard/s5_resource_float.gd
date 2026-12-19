extends Control
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")
## Presentation only: balances are already committed before this node is created.
const LIFETIME := 2.0
## 机台投入只是「这一注已经扣掉」的普通操作反馈：0.40 s 内出现、轻移、淡出。
## 它压在中央显示屏上，不能像获得金币那样长时间占位，也不阻塞跑灯。
const STAKE_LIFETIME := .40
const STAKE_RISE := -10.0
var rise := 0.0
var grain := false
var stack_offset := 0.0
var stack_target := 0.0
var line_stride := 88.0
var sparkle := 0.0
var text_extent := Vector2.ZERO
var accent := Color.WHITE
var stack_tween: Tween
var anchor_ratio := Vector2(.5,.5)

func setup(base_font: Font, currency: String, amount: int, compact: bool, large_text: bool, reduced_motion: bool, cabinet_stake: bool = false) -> void:
	name="ResourceFloat"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var font := FontVariation.new()
	font.base_font=base_font
	font.variation_embolden=.8
	font.spacing_glyph=1
	var settings := LabelSettings.new()
	settings.font=font
	settings.font_size=(32 if compact else 48)+(2 if large_text else 0)
	settings.font_color=Kit.COIN_LIGHT if currency == "金币" else Color("c4e6a0") if amount>0 else Color("f5afa0")
	# Cream inner edge and warm brown outer edge echo the painted UI outlines.
	settings.outline_color=Color("fff5dc")
	settings.outline_size=3
	settings.add_stacked_outline()
	settings.set_stacked_outline_color(0,Color("694637"))
	settings.set_stacked_outline_size(0,8)
	settings.shadow_color=Color(.24,.13,.08,.4)
	settings.shadow_size=9
	settings.shadow_offset=Vector2(1,4)
	var value := Label.new()
	value.name="Value"
	# 正常收益读作「获得金币 +X」；扣除（开包、下注）用「-X 金币」，单位跟在后面。
	if currency == "金币" and amount > 0:
		value.text = "获得金币 +" + CoinFormat.format(amount)
	else:
		value.text = CoinFormat.format(amount) + " " + currency
	if not compact and value.text.length() > 12:
		settings.font_size = 38 + (2 if large_text else 0)
	if compact and value.text.length() > 10:
		settings.font_size = 24 + int(large_text) * 2
	if cabinet_stake:
		# 机台投入是玩家最需要确认的一次扣款，保留公共金币反馈的字号与描边，
		# 只比常驻窗口略小，绝不再退化成 14px 的角标。
		settings.font_size = 30 + (2 if large_text else 0)
		if value.text.length() > 9:
			settings.font_size = 26 + (2 if large_text else 0)
	grain = currency == "粮" and not compact
	if grain:
		settings.font_size = 28 if large_text else 25
		settings.outline_size = 1
		settings.set_stacked_outline_size(0, 4)
		settings.shadow_size = 3
		settings.shadow_offset = Vector2(0, 2)
		if amount > 0: value.text = "+" + value.text
	add_value(value, settings)
	line_stride=text_extent.y+18
	accent=Color("fff2bd") if amount>0 else Color("f7d5c6")
	sparkle=1.0 if amount>0 and not reduced_motion else 0.0
	modulate.a=0.0
	scale=Vector2.ONE if reduced_motion else Vector2.ONE*.86
	position=get_parent_control().size*anchor_ratio
	if grain:
		line_stride = text_extent.y + 4
		sparkle = 0.0
		scale = Vector2.ONE
		rise = 18.0 if reduced_motion else 35.0
		var cue := create_tween()
		cue.tween_property(self, "modulate:a", 1.0, .08)
		cue.tween_interval(.52)
		cue.tween_property(self, "modulate:a", 0.0, .28)
		cue.tween_callback(queue_free)
		if not reduced_motion:
			create_tween().tween_property(self, "rise", -12.0, .88).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		return
	if cabinet_stake:
		# 短的独立时间轴：0.06 出现 + 0.10 停留 + 0.24 淡出 = 0.40 s。
		var brief := create_tween()
		brief.tween_property(self,"modulate:a",1.0,.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		brief.tween_interval(.10)
		brief.tween_property(self,"modulate:a",0.0,.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		brief.tween_callback(queue_free)
		if not reduced_motion:
			var drift := create_tween()
			drift.tween_property(self,"rise",STAKE_RISE,STAKE_LIFETIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			var settle := create_tween()
			settle.tween_property(self,"scale",Vector2.ONE*1.02,.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			settle.tween_property(self,"scale",Vector2.ONE,.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	animate_float(-38.0 if compact else -84.0, reduced_motion)

func setup_battle_failure(base_font: Font, message: String, large_text: bool, reduced_motion: bool, anchor := Vector2(.5,.67), reading_hint := false) -> void:
	name = "BattleFailureFloat"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 40
	# Leave room for balance numbers, which start at the center and rise.
	anchor_ratio = anchor
	var settings := LabelSettings.new()
	settings.font = Kit.font(base_font, .65)
	settings.font_size = 28 if large_text else 24
	settings.font_color = Color("ffe4ce")
	settings.outline_color = Color("59372c")
	settings.outline_size = 7
	settings.shadow_color = Color(.24, .13, .08, .45)
	settings.shadow_size = 5
	settings.shadow_offset = Vector2(0, 3)
	var value := Label.new()
	value.name = "Value"
	value.text = message
	var max_width := get_parent_control().size.x * .75
	if settings.font.get_multiline_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, settings.font_size).x > max_width:
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.size.x = max_width
	add_value(value, settings)
	modulate.a = 0.0
	scale = Vector2.ONE if reduced_motion else Vector2.ONE * .94
	position = get_parent_control().size * anchor_ratio
	animate_float(-30.0, reduced_motion, 2.65 if reading_hint and message.length() > 20 else 1.36)

func add_value(value: Label, settings: LabelSettings) -> void:
	value.label_settings = settings
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(value)
	text_extent = value.size.max(value.get_minimum_size())
	value.size = text_extent
	value.position = -text_extent * .5

func animate_float(travel: float, reduced_motion: bool, hold_seconds := 1.36) -> void:
	var visibility := create_tween()
	visibility.tween_property(self,"modulate:a",1.0,.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	visibility.tween_interval(hold_seconds)
	visibility.tween_property(self,"modulate:a",0.0,.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	visibility.tween_callback(queue_free)
	if not reduced_motion:
		var lift := create_tween()
		lift.tween_property(self,"rise",travel,LIFETIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		var pop := create_tween()
		pop.tween_property(self,"scale",Vector2.ONE*1.045,.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		pop.tween_property(self,"scale",Vector2.ONE,.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if sparkle > 0.0:
			var glint := create_tween()
			glint.tween_property(self,"sparkle",0.0,.55).set_delay(.12)

func lift_for_next(reduced_motion: bool) -> void:
	stack_target += line_stride if grain else -line_stride
	if stack_tween!=null:stack_tween.kill()
	stack_tween=create_tween()
	stack_tween.tween_property(self,"stack_offset",stack_target,.01 if reduced_motion else .18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _process(_dt: float) -> void:
	# Follow the active viewport even when the companion window is resized.
	position=get_parent_control().size*anchor_ratio+Vector2(0,rise+stack_offset)
	queue_redraw()

func _draw() -> void:
	if sparkle<=0.0:return
	var color := accent
	color.a=sparkle*.85
	for side in [-1,1]:
		var center := Vector2(side*(text_extent.x*.5+18),-5-10*(1-sparkle))
		var radius := 3.0+sparkle*2.0
		draw_colored_polygon(PackedVector2Array([center+Vector2(0,-radius),center+Vector2(radius*.55,0),center+Vector2(0,radius),center+Vector2(-radius*.55,0)]),color)
