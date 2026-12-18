extends RefCounted
const DUAL_TITLE_SPACE := 54
## Presentation only: immediate HP, a short damage trail, no gameplay callbacks.
var hp := -1
var maximum := 10
var trail := 0.0
var hold := 0.0
var hit_time := 0.0
var frame := StyleBoxFlat.new()
var track := StyleBoxFlat.new()
var fill := StyleBoxFlat.new()
var chip := StyleBoxFlat.new()
var shine := StyleBoxFlat.new()

func _init() -> void:
	frame.bg_color=Color("fff8ea")
	frame.border_color=Color("9e7550")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(11)
	frame.shadow_color=Color("584029",.22)
	frame.shadow_size=4
	frame.shadow_offset=Vector2(0,2)
	track.bg_color=Color("dfcfa9")
	track.border_color=Color("bfa57d")
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)
	fill.set_corner_radius_all(3)
	chip.bg_color=Color("e5b96f")
	chip.set_corner_radius_all(3)
	shine.bg_color=Color("fff9e4",.32)
	shine.set_corner_radius_all(2)

func set_value(value: int, cap: int, reduced: bool = false) -> void:
	value=clampi(value,0,cap)
	if hp<0 or cap!=maximum or value>hp or reduced:
		trail=value;hold=0.0;hit_time=0.0
	elif value<hp:
		hold=.32;hit_time=.45
	hp=value;maximum=cap

func advance(dt: float, reduced: bool) -> void:
	if reduced:trail=hp;hold=0.0;hit_time=0.0;return
	hit_time=maxf(0.0,hit_time-dt)
	var drain_time := maxf(0.0,dt-hold)
	hold=maxf(0.0,hold-dt)
	if drain_time>0.0:trail=move_toward(trail,float(hp),maximum*drain_time/.55)

func draw_bar(canvas: CanvasItem, center: Vector2, font: Font, icon: Texture2D, title: String, large: bool = false) -> void:
	var critical := hp*10<=maximum*3
	frame.border_color=Color("b65d44") if critical else Color("9e7550")
	# A 144x44 plate covered most of the barn roof. The compact plate keeps the
	# same information and lets the building stay the subject.
	canvas.draw_style_box(frame,Rect2(center+Vector2(-59,-18),Vector2(118,36)))
	if icon:canvas.draw_texture_rect(icon,Rect2(center+Vector2(-51,-13),Vector2(16,16)),false)
	var font_size := 13 if large else 12
	var baseline := center+Vector2(-32,0)
	var status := "失守" if hp==0 else "告急" if critical else title
	# Dual goals can have four Chinese characters. Keep the existing right
	# edge of the numeric HP label, and leave warehouse plates unchanged.
	var title_space := DUAL_TITLE_SPACE if maximum == 6 else 40
	canvas.draw_string(font,baseline,status,HORIZONTAL_ALIGNMENT_LEFT,title_space,font_size,Color("98523d") if critical else Color("69533c"))
	canvas.draw_string(font,center+Vector2(4,0),"%d/%d" % [hp,maximum],HORIZONTAL_ALIGNMENT_RIGHT,48,font_size,Color("49372d"))
	var bar := Rect2(center+Vector2(-51,6),Vector2(102,8))
	canvas.draw_style_box(track,bar.grow(2))
	var color := Color("91aa6b") if hp*2>maximum else Color("c5a160") if not critical else Color("cc8a70")
	fill.bg_color=color.lightened(hit_time*.3)
	var cell_width := (bar.size.x-2*(maximum-1))/maximum
	for i in range(maximum):
		var cell := Rect2(bar.position+Vector2(i*(cell_width+2),0),Vector2(cell_width,bar.size.y))
		var remaining := clampf(trail-i,0.0,1.0)
		if remaining>0.0:canvas.draw_style_box(chip,Rect2(cell.position,Vector2(cell_width*remaining,cell.size.y)))
		if i<hp:
			canvas.draw_style_box(fill,cell)
			canvas.draw_style_box(shine,Rect2(cell.position,Vector2(cell_width,3)))
