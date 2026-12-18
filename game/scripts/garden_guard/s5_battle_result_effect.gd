extends Control
## The field reacts before the only result sheet. No mission or wallet mutation here.
signal finished

const GOLD := Color("ffe590")
const HONEY := Color("ffa047")
const MINT := Color("d4f3a4")
const EMBER := Color("ffc599")
const COCOA := Color("5d3529")
const WIN_SECONDS := 1.32
const LOSS_SECONDS := preload("res://scripts/garden_guard/s7_campaign_cadence.gd").LOSS_SECONDS

var won := false
var elapsed := 0.0
var started_usec := 0
var opening_frame := 0
var duration := 0.0
var reduced_motion := false
var skipped := false
var closed := false
var center := Vector2.ZERO
var focus_point := Vector2.ZERO
var targets := PackedVector2Array()
var guards := PackedVector2Array()
var field := Rect2()
var heading: Control
var skip_hint: Label
var caption_at := Vector2.ZERO
var bloom: GradientTexture2D

func play(victory: bool, detail: String, arena: Rect2, points: PackedVector2Array, survivors: PackedVector2Array, reduced: bool, large: bool, evidence := "", tips := PackedStringArray()) -> void:
	started_usec = Time.get_ticks_usec()
	opening_frame = Engine.get_process_frames()
	won = victory
	reduced_motion = reduced
	duration = (.64 if reduced else WIN_SECONDS) if won else LOSS_SECONDS
	field = arena
	center = field.get_center()
	targets = points
	guards = survivors
	if not targets.is_empty():
		focus_point = targets[0]
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 40
	bloom = GradientTexture2D.new()
	bloom.width = 192
	bloom.height = 192
	bloom.fill = GradientTexture2D.FILL_RADIAL
	bloom.fill_from = Vector2(.5, .5)
	bloom.fill_to = Vector2(1, .5)
	bloom.gradient = Gradient.new()
	bloom.gradient.offsets = PackedFloat32Array([0, .30, .70, 1])
	bloom.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,.72), Color(1,1,1,.16), Color(1,1,1,0)])
	# Keep the objective visible: put the lettering along the opposite edge when needed.
	var explain := not won and not evidence.is_empty()
	caption_at = Vector2(center.x, field.position.y + 94)
	for p in targets:
		if absf(p.y - caption_at.y) < (142 if explain else 104) and absf(p.x - center.x) < (350 if explain else 284):
			caption_at.y = field.end.y - (150 if explain else 107)
			break
	heading = Control.new()
	heading.name = "OutcomeLettering"
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(heading)
	var ink := Color("304332") if won else Color("502e33")
	var title := _caption(heading, "守住了！" if won else "守护未完成", Rect2(-300,-45,600,60), 48 if large else 44, Color("fff5d5") if won else Color("ffefda"), ink, 9)
	title.name = "Headline"
	if explain:
		# The large CJK font expands a nominal 60-pixel label to ~72px.
		# Keep the title's real bottom six pixels above the first reason.
		title.position.y = 11.0 - maxf(title.size.y, title.get_combined_minimum_size().y)
	var note := _caption(heading, detail, Rect2(-340,17,680,32), 22 if large else 20, GOLD if won else EMBER, ink, 6)
	note.name = "Objective"
	if explain:
		var fact := _caption(heading, evidence, Rect2(-370,55,740,32), 20 if large else 18, Color("fff4da"), ink, 5)
		fact.name = "FailureEvidence"
	if not won and not tips.is_empty():
		_add_tips(tips, large, 87.0 if explain else 52.0)
	skip_hint = _caption(self, "点击或按空格查看结算", Rect2(center.x-165, field.end.y-38,330,26), 17 if large else 15, Color("fff9e9"), Color("493829"), 5)
	skip_hint.name = "Skip"
	_update_lettering()

# A non-interactive note in field coordinates. Measure the live font so
# large text and longer specialty names stay clear of the skip prompt.
func _add_tips(tips: PackedStringArray, large: bool, below: float) -> void:
	var card := Panel.new()
	card.name = "FailureTips"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(card)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("fff7e6f4")
	paper.set_corner_radius_all(15)
	paper.set_border_width_all(2)
	paper.border_color = Color("b68a58")
	paper.shadow_size = 6
	paper.shadow_color = Color(0.18,0.10,0.04,0.24)
	paper.shadow_offset = Vector2(0, 3)
	card.add_theme_stylebox_override("panel", paper)
	var width := 0.0
	var y := 11.0
	for i in tips.size():
		var accent := i == 2
		var ink := Color("9c4d20") if accent else Color("4a3221")
		var line := _caption(card, tips[i], Rect2(35,y,1,1), 21 if large else 19, ink, Color("fff8eb"), 0)
		line.name = "Tip%d" % i
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.add_theme_color_override("font_shadow_color", Color(1.0, 0.98, 0.92, 0.45))
		line.add_theme_constant_override("shadow_offset_y", 1)
		line.size = line.get_combined_minimum_size().ceil()
		width = maxf(width, line.size.x)
		var leaf := ColorRect.new()
		leaf.color = Color("c98b2e") if accent else Color("6f8f4f")
		leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		leaf.size = Vector2(7,7)
		leaf.position = Vector2(21,roundf(y + line.size.y*.5) - 5)
		leaf.rotation = PI*.25
		card.add_child(leaf)
		y += line.size.y + 5
	card.size = Vector2(width+55, y+6)
	card.position = Vector2(-roundf(card.size.x*.5), below+13)
	caption_at.y = minf(caption_at.y, field.end.y - 58 - card.position.y - card.size.y)

func _caption(host: Control, text: String, bounds: Rect2, points: int, tint: Color, ink: Color, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = bounds.position
	label.size = bounds.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_outline_color", ink)
	label.add_theme_constant_override("outline_size", outline)
	label.add_theme_color_override("font_shadow_color", Color(.11,.06,.03,.48))
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.add_theme_constant_override("shadow_outline_size", outline)
	host.add_child(label)
	return label

func skip_click() -> void:
	# A final delivery/command can create this overlay during its own input
	# dispatch. Consume the old gesture; accept the next fresh press.
	if won or Engine.get_process_frames() > opening_frame:
		complete(true)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		skip_click()

func complete(skip: bool) -> void:
	if closed:
		return
	closed = true
	skipped = skip
	set_process(false)
	finished.emit()

func _process(_delta: float) -> void:
	# The first frame's delta may include the previous wave or a slow save. Only
	# time after play() belongs to this cue, independent of battle ticks.
	advance_to((Time.get_ticks_usec() - started_usec) * .000001)

func advance_to(seconds: float) -> void:
	if closed:
		return
	elapsed = maxf(elapsed, seconds)
	if elapsed >= duration:
		complete(false)
		return
	_update_lettering()
	queue_redraw()

func _update_lettering() -> void:
	heading.position = caption_at
	if not won:
		# The reason is readable from the first field frame until the sheet
		# replaces it. Reduced motion removes movement, not reading time.
		heading.modulate.a = 1.0
		skip_hint.modulate.a = .87 if reduced_motion else .9 * smoothstep(.39,.62,elapsed)
		return
	var appear := smoothstep(0, .10, elapsed) if reduced_motion else smoothstep(.18, .41, elapsed)
	var fade := 1.0 - smoothstep(duration - .115, duration, elapsed)
	heading.modulate.a = appear * fade
	if not reduced_motion:
		heading.position.y += (1 - appear) * 14
		heading.scale = Vector2.ONE * (.95 + .05 * appear + .055 * sin(PI * appear))
	skip_hint.modulate.a = fade * (.87 if reduced_motion else .9 * smoothstep(.39,.62,elapsed))

func guardian_lift(id: int) -> float:
	if not won or reduced_motion:
		return 0.0
	var hop := clampf((elapsed - .135 - (id % 4) * .043) / .56, 0.0, 1.0)
	return 19 * sin(hop * PI)

func _draw() -> void:
	if not is_instance_valid(heading):
		return
	var shade := smoothstep(0, .12 if reduced_motion else .29, elapsed)
	draw_rect(Rect2(Vector2.ZERO,size), Color(.10,.17,.13,.21*shade) if won else Color(.16,.09,.14,.43*shade))
	for p in targets:
		_draw_target(p, shade)
	if won and not reduced_motion:
		_celebrate()
	var alpha := heading.modulate.a
	if alpha > .01:
		for side in [-1,1]:
			_sprig(side, alpha)

func _draw_target(at: Vector2, shade: float) -> void:
	var colour := GOLD if won else EMBER
	var strength := .28 if won else .16
	var progress := 1.0 if reduced_motion else smoothstep(.04, .50, elapsed)
	var radius := 82.0 + progress * 37.0
	draw_texture_rect(bloom, Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2),false, Color(colour, strength * shade))
	# Short brackets point towards the real object. No radius resembling a skill.
	for direction in [-1,1]:
		var distance := 61.0 + (1-progress)*13.0
		var x: float = at.x + direction*distance
		var points := PackedVector2Array([Vector2(x,at.y-10),Vector2(x-direction*7,at.y),Vector2(x,at.y+10)])
		draw_polyline(points,Color(COCOA, .82 * shade),6,true)
		draw_polyline(points,Color(colour, shade),3,true)
	if reduced_motion:
		return
	if won:
		# Basket captions sit just above the target: sweep sideways rather than
		# crossing the name or its exact remaining durability.
		for j in 8:
			var age := clampf((elapsed - j*.038)/.69,0,1)
			var side := -1 if j%2 else 1
			var point := at + Vector2(side*(19 + 27*age), 6 + (j%4)*4 - 9*age)
			_twinkle(point,(4 + j%3)*sin(PI*age), Color(GOLD,.94))
	else:
		for j in 8:
			var age := clampf((elapsed-.026*j)/.66,0,1)
			var drift := Vector2(-1 if j%2 else 1,0) * (12.0 + (13.0+j*4.0)*age)
			var point := at + drift + Vector2(0, 4.0 - 5.0*sin(age*PI)+48.0*age*age)
			_leaf(point, j*.62+age*2.1, 4.8 + j%3, Color(EMBER, .92*sin(age*PI)))

func _celebrate() -> void:
	for pos in guards:
		for j in 4:
			var age := clampf((elapsed-.11-.05*j)/.53,0,1)
			var ray := Vector2.from_angle(PI*(1.12+.25*j))
			_twinkle(pos + ray*(21+age*29), (3+j%2)*sin(PI*age), Color("fff7b2"))
	for i in 24:
		var age := clampf((elapsed-.21-(i%7)*.044)/.91,0,1)
		if age <= 0.0 or age >= 1.0:
			continue
		var side := -1 if i%2 else 1
		var start := Vector2(center.x+side*215,field.end.y-28)
		var velocity := Vector2(side*(60.0 + (i*37)%170), -(420.0 + (i*79)%420))
		var point := start+velocity*age+Vector2(0,475.0*age*age)
		var tint: Color = [GOLD,MINT,HONEY,Color("ffefc0")][i%4]
		tint.a = sin(age*PI)
		if field.has_point(point):
			_leaf(point, i*.71+side*age*5.1,5.0+i%5,tint)

func _sprig(side: int, alpha: float) -> void:
	var radius := 132 if won else 157
	var base := heading.position + Vector2(side*radius,-10 if won else -21)
	var stem := Vector2(side*41,-14 if won else 11)
	var primary := GOLD if won else EMBER
	draw_line(base,base+stem,Color(COCOA,alpha),5,true)
	draw_line(base,base+stem,Color(primary,alpha),2,true)
	for j in 4:
		var point := base + stem * (.24+.20*j)
		var angle := stem.angle() + side*(.74 if j%2 else -.86)
		point += Vector2.from_angle(angle)*8
		_leaf(point,angle,10.0,Color(COCOA,alpha))
		_leaf(point,angle,8.0,Color(MINT if won and j%2 else primary,alpha))
	_twinkle(base+stem*1.32,5.0, Color(primary,alpha))

func _leaf(p: Vector2, angle: float, extent: float, tint: Color) -> void:
	var axis := Vector2.from_angle(angle)*extent
	var mid := axis.orthogonal()*.46
	draw_colored_polygon(PackedVector2Array([p-axis,p-.25*axis+mid,p+.47*axis+.71*mid,p+axis,p+.18*axis-mid,p-.56*axis-.61*mid]),tint)

func _twinkle(p: Vector2, extent: float, tint: Color) -> void:
	if extent < .2:
		return
	var h := Vector2(extent,0)
	var v := Vector2(0,extent*1.45)
	draw_colored_polygon(PackedVector2Array([p-h,p-(h+v)*.22,p-v,p+(h-v)*.22,p+h,p+(h+v)*.22,p+v,p+(v-h)*.22]),tint)
