extends Control
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const NoticeStyle=preload("res://scripts/garden_guard/s5_notice_style.gd")
const BubbleFeedback=preload("res://scripts/garden_guard/s5_bubble_feedback.gd")
const COLORS=[Color("e68676"),Color("81b59b"),Color("8badd3"),Color("c5a2ce")]
var app: Node
var owner_view: Control
var heading: Label
var status: Label
var shot_count: Label
var guide: Label
var bubble_feedback: BubbleFeedback
var controls_tip: String
var last_score=0
func setup(controller: Node,parent_view: Control) -> void:
	app=controller;owner_view=parent_view;size=Vector2(480,400);mouse_filter=Control.MOUSE_FILTER_STOP
	var kind=app.model.state.camp.activity.kind;heading=app.label(self,Arcade.NAMES[kind],Vector2(16,9),21);status=app.label(self,"",Vector2(16,38),14)
	var row := Vector2(352, 34) if kind=="play_bubble" else Vector2(342, 29)
	if kind=="play_pinball":
		app.button(self,"A / 左挡板",Rect2(12,342,108,29),func():fire(Vector2(140,310)))
		app.button(self,"D / 右挡板",Rect2(130,342,108,29),func():fire(Vector2(340,310)))
	else:
		app.button(self,"换色 X",Rect2(12,row.x,100,row.y),func():var a=app.model.state.camp.activity;Arcade.input(a,Vector2(a.aim[0],a.aim[1]),false,true))
	# Keep the vintage cabinets' tool buttons clear of the window resize grip.
	owner_view.add_arcade_toolbar(self, 440 if kind == "play_bubble" else 434, row.x, row.y)
	if kind == "play_bubble":
		shot_count = app.label(self, "", Vector2(335, 17), 12)
		guide = app.label(self, "鼠标 / ← → 瞄准\n左键 / Enter 发射", Vector2(155, 7), 12)
		guide.name = "BubbleGuide"
		guide.size.x = 170
		guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		guide.add_theme_color_override("font_color", Color("6d5647"))
		bubble_feedback = BubbleFeedback.new()
		bubble_feedback.add_theme_font_size_override("font_size", 14 if app.model.state.settings.large_text else 12)
		add_child(bubble_feedback)
	else:
		controls_tip = "A / D 或点击挡板击球\n碰撞弹台得分" if kind=="play_pinball" else "鼠标 / ← → 瞄准\n左键 / Enter 发射 · X 换色"
		guide = app.label(self, "", Vector2(268, 7), 11)
		guide.name = "ArcadeGuide"
		guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		guide.size = Vector2(195, 44)
		NoticeStyle.arcade_guide(guide, kind, controls_tip, false)
func fire(p: Vector2) -> void:
	var a=app.model.state.camp.activity
	if not a.is_empty():Arcade.input(a,p,true)
func _gui_input(event: InputEvent) -> void:
	var a=app.model.state.camp.activity
	if a.is_empty() or event.position.y<55 or event.position.y>336:return
	if event is InputEventMouseMotion:Arcade.input(a,event.position)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:fire(event.position)
func _input(event: InputEvent) -> void:
	var a=app.model.state.camp.activity
	if a.is_empty() or app.modal_open or not event is InputEventKey or not event.pressed or event.echo or owner_view.arcade_volume_has_focus():return
	if a.kind=="play_pinball" and event.keycode in [KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT]:fire(Vector2(140 if event.keycode in [KEY_A,KEY_LEFT] else 340,310));get_viewport().set_input_as_handled()
	elif event.keycode in [KEY_ENTER,KEY_Z]:fire(Vector2(a.aim[0],a.aim[1]));get_viewport().set_input_as_handled()
	elif event.keycode==KEY_X:Arcade.input(a,Vector2(a.aim[0],a.aim[1]),false,true);get_viewport().set_input_as_handled()
	elif event.keycode in [KEY_LEFT,KEY_RIGHT]:Arcade.input(a,Vector2(a.aim[0]+(-20 if event.keycode==KEY_LEFT else 20),a.aim[1]));get_viewport().set_input_as_handled()
func _process(_dt: float) -> void:
	if app==null:return
	var a=app.model.state.camp.activity
	if a.is_empty():return
	if a.score>last_score:app.audio.sound("s5_pet_play")
	last_score=a.score
	if a.kind == "play_pinball":
		status.text = "%d分　♥ %d" % [a.score, a.lives]
	else:
		status.text = "%d分" % a.score
		if a.kind != "play_bubble":
			status.text += "　射出%d球" % a.shots
	if bubble_feedback != null:
		shot_count.text = "射出 %d 球" % a.shots
		bubble_feedback.show_feedback(a.feedback, a.feedback_for, app.model.state.settings.reduced_motion)
		guide.visible = not bubble_feedback.visible
	else:
		var has_feedback: bool = a.feedback_for > 0 and not a.feedback.is_empty()
		NoticeStyle.arcade_guide(guide, a.kind, a.feedback if has_feedback else controls_tip, has_feedback)
	if app.small_mode() and a.kind=="play_pinball":
		var left=Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT);var right=Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
		if left or right:fire(Vector2(240 if left and right else 140 if left else 340,310))
	queue_redraw()
func ball(p: Vector2,color: int,radius: float=16) -> void:
	draw_circle(p+Vector2(0,2),radius+1,Color(.25,.2,.17,.13));draw_circle(p,radius,COLORS[color]);draw_arc(p,radius,0,TAU,32,Color("624e46"),1.5,true);draw_circle(p+Vector2(-5,-5),4,Color(1,1,1,.45));draw_string(app.ui_theme.default_font,p+Vector2(-4,5),str(color+1),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("493126"))
func _draw() -> void:
	if app==null:return
	var a=app.model.state.camp.activity
	if a.is_empty():return
	var bg=StyleBoxFlat.new();bg.bg_color=Color("fff5e2");bg.border_color=Color("ad8d6f");bg.set_border_width_all(2);bg.set_corner_radius_all(18);draw_style_box(bg,Rect2(2,2,476,396));draw_rect(Rect2(15,59,450,278),Color("f0ead8"))
	if a.kind=="play_bubble":
		draw_dashed_line(Vector2(20,286),Vector2(460,286),Color("c07b66"),1.5,5)
		for b in a.grid:ball(Arcade.bubble_position(b),b.color)
	elif a.kind=="play_marble":
		draw_polyline(PackedVector2Array(Arcade.PATH),Color("d7caad"),32,true);draw_polyline(PackedVector2Array(Arcade.PATH),Color("b7a483"),2,true)
		for i in range(a.chain.size()-1,-1,-1):ball(Arcade.path_point(a.progress-i*30),a.chain[i],14)
		draw_arc(Arcade.PATH[-1],20,0,TAU,32,Color("a86c59"),3,true)
	else:
		draw_polyline(PackedVector2Array([Vector2(32,325),Vector2(32,64),Vector2(448,64),Vector2(448,325)]),Color("9b8065"),5,true)
		var centers=[Vector2(155,135),Vector2(325,135),Vector2(240,205)]
		for i in range(3):
			draw_circle(centers[i],23,COLORS[i]);draw_arc(centers[i],23+(4 if a.bumper_cd[i]>0 else 0),0,TAU,32,Color("6e6252"),3,true);draw_string(app.ui_theme.default_font,centers[i]+Vector2(-11,5),"10",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("493126"))
		draw_line(Vector2(120,310),Vector2(220,285 if a.left_for>0 else 323),Color("81a48b"),12,true);draw_line(Vector2(360,310),Vector2(260,285 if a.right_for>0 else 323),Color("81a48b"),12,true)
		var p=Vector2(a.ball[0],a.ball[1]);draw_circle(p,8,Color("ecebe4"));draw_arc(p,8,0,TAU,24,Color("795247"),2,true)
	if a.kind!="play_pinball":
		var origin=Vector2(240,330);var direction=(Vector2(a.aim[0],a.aim[1])-origin).normalized()
		if direction.y>-.15:direction=Vector2(direction.x,-.15).normalized()
		var p=origin
		for i in range(30):
			p+=direction*9
			if p.x<23 or p.x>457:direction.x=-direction.x;p.x=clampf(p.x,23,457)
			if p.y<62:break
			draw_circle(p,1.5,Color("9b8d76"))
		ball(origin,a.color);ball(Vector2(288,330),a.next,11)
		if not a.shot.is_empty():ball(Vector2(a.shot.x,a.shot.y),a.shot.color,15)
