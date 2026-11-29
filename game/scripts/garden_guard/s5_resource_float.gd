extends Control
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")
## Presentation only: balances are already committed before this node is created.
const LIFETIME := 2.0
var rise := 0.0
var stack_offset := 0.0
var stack_target := 0.0
var line_stride := 88.0
var sparkle := 0.0
var text_extent := Vector2.ZERO
var accent := Color.WHITE
var stack_tween: Tween

func setup(base_font: Font, currency: String, amount: int, compact: bool, large_text: bool, reduced_motion: bool, amount_first: bool = false) -> void:
	name="ResourceFloat"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var font := FontVariation.new()
	font.base_font=base_font
	font.variation_embolden=.8
	font.spacing_glyph=1
	var settings := LabelSettings.new()
	settings.font=font
	settings.font_size=(32 if compact else 48)+(2 if large_text else 0)
	settings.font_color=Color("f8d779") if currency=="金币" and amount>0 else Color("c4e6a0") if amount>0 else Color("f5afa0")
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
	var delta := ("+" if amount >= 0 else "") + CoinFormat.format(amount)
	value.text=delta+currency if amount_first else currency+delta
	if compact and value.text.length() > 10:
		settings.font_size = 24 + int(large_text) * 2
	value.label_settings=settings
	value.mouse_filter=Control.MOUSE_FILTER_IGNORE
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	add_child(value)
	text_extent=value.get_minimum_size()
	value.size=text_extent
	value.position=-text_extent*.5
	line_stride=text_extent.y+18
	accent=Color("fff2bd") if amount>0 else Color("f7d5c6")
	sparkle=1.0 if amount>0 and not reduced_motion else 0.0
	modulate.a=0.0
	scale=Vector2.ONE if reduced_motion else Vector2.ONE*.86
	position=get_parent_control().size*.5
	var visibility := create_tween()
	visibility.tween_property(self,"modulate:a",1.0,.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	visibility.tween_interval(1.36)
	visibility.tween_property(self,"modulate:a",0.0,.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	visibility.tween_callback(queue_free)
	if not reduced_motion:
		var lift := create_tween()
		lift.tween_property(self,"rise",-38.0 if compact else -84.0,LIFETIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		var pop := create_tween()
		pop.tween_property(self,"scale",Vector2.ONE*1.045,.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		pop.tween_property(self,"scale",Vector2.ONE,.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var glint := create_tween()
		glint.tween_property(self,"sparkle",0.0,.55).set_delay(.12)

func lift_for_next(reduced_motion: bool) -> void:
	stack_target-=line_stride
	if stack_tween!=null:stack_tween.kill()
	stack_tween=create_tween()
	stack_tween.tween_property(self,"stack_offset",stack_target,.01 if reduced_motion else .18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _process(_dt: float) -> void:
	# Follow the active viewport even when the companion window is resized.
	position=get_parent_control().size*.5+Vector2(0,rise+stack_offset)
	queue_redraw()

func _draw() -> void:
	if sparkle<=0.0:return
	var color := accent
	color.a=sparkle*.85
	for side in [-1,1]:
		var center := Vector2(side*(text_extent.x*.5+18),-5-10*(1-sparkle))
		var radius := 3.0+sparkle*2.0
		draw_colored_polygon(PackedVector2Array([center+Vector2(0,-radius),center+Vector2(radius*.55,0),center+Vector2(0,radius),center+Vector2(-radius*.55,0)]),color)
