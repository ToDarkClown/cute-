extends "res://tests/t3_test.gd"
const Scene=preload("res://scenes/garden_guard/app.tscn")
var app
var marker
var report_path
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

class Menu extends "res://scripts/garden_guard/s5_menus.gd":
	func preview(id:String,kind:String)->Dictionary:
		if id!="trial_pair":return super.preview(id,kind)
		var m=app.model
		var boom=m.stage=="T3b"
		return {"title":"拦截爆散" if boom else "反撞护田",
			"change":"优先攻击大嘴拦住的来客。" if boom else "医师给大嘴回血后，大嘴下次咬敌人，还能打到后面的小怪。",
			"limit":"手动集火优先 · 不追加爆炸" if boom else "后面的小怪受到一半伤害",
			"tip":"只对选定伙伴生效 · 本局有效","actor":"mushroom" if boom else "bigmouth","icon":""}

	func selected_form(battle:Dictionary)->String:
		var m=app.model
		if m.active() and m.pair_enabled and m.owner>=0:return "trial_pair"
		return super.selected_form(battle)

	func chosen_reward_detail(id:String,kind:String)->Dictionary:
		if id!="trial_pair":return super.chosen_reward_detail(id,kind)
		var info=preview(id,kind)
		return {"title":info.title,"actor":info.actor,"icon":"","effect":info.change}

	func allow_switch():
		return true

	func reward()->void:
		super.reward()
		var m=app.model
		if not allow_switch() or not m.active() or "trial_pair" not in m.state.battle.candidates:return
		var toggle=menu_button(app.modal_actions,"",cycle)
		toggle.name="TrialLead"
		toggle.disabled=m.choices.size()==1
		refresh_lead(toggle)

	func cycle():
		var m=app.model
		m.choice_index=(m.choice_index+1)%m.choices.size()
		refresh_lead(app.modal_actions.get_node("TrialLead"))

	func refresh_lead(button):
		var m=app.model
		var g=m.unit(m.choices[m.choice_index])
		var p=m.pad_position(g.pad)
		var side="左侧" if p.x<675 else "右侧"
		button.text=("切换主力 · "+side+"大嘴" if m.choices.size()>1 else "主力 · "+m.definition(g.actor).name)+" #%d" % g.id
		button.tooltip_text="仅影响第一张搭档卡，当前守位 %d" % g.pad

class Badge extends Control:
	var game
	func _ready():
		mouse_filter=MOUSE_FILTER_IGNORE
		z_index=9
	func _process(_delta):
		queue_redraw()
	func caption(p,s,color,fs=17):
		var font=game.ui_theme.default_font
		draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,5,Color("483024"))
		draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)
	func _draw():
		var m=game.model
		if not m.active() or m.owner<0:return
		var g=m.unit(m.owner)
		var boom=m.stage=="T3b"
		var ink=Color("593727")
		var paper=Color("ffedb2")
		var title="拦截爆散" if boom else "反撞护田"
		var status="命中拦截目标" if boom else ("已蓄叶" if m.leaf else "等待治疗")
		if g.is_empty():status="主力已离场"
		caption(Vector2(320,36),"%s  #%d   ·   %s   ·   %d 次" % [title,m.owner,status,m.count],paper)
		if g.is_empty():return
		var p=m.pad_position(g.pad)+Vector2(-30,14)
		draw_circle(p,14,ink)
		draw_circle(p,12,Color("ffbe64") if not m.leaf else Color("b6ef87"))
		draw_string(game.ui_theme.default_font,p+Vector2(-9,6),"爆" if boom else "撞",HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)
		if m.leaf:
			draw_colored_polygon([p+Vector2(0,-13),p+Vector2(4,-21),p+Vector2(15,-24),p+Vector2(10,-14)],Color("80e65c"))
		if m.cue.is_empty() or game.modal_open:return
		var t=(Time.get_ticks_msec()-m.cue.time)/620.0
		if t>=1:return
		var at=m.cue.to
		if not m.state.settings.reduced_motion:
			draw_dashed_line(m.cue.from,at,paper,3,7)
			draw_arc(at,14+14*t,0,TAU,24,Color(1,.75,.35,1-t),3,true)
		caption(at+Vector2(-28,-56),"拦截优先" if boom else "反撞 −%d" % m.cue.amount,paper)

func _process(_delta):
	if not is_instance_valid(app) or not is_instance_valid(app.main_view):return false
	var board=app.main_view.board
	if is_instance_valid(board) and (not is_instance_valid(marker) or marker.get_parent()!=board):
		marker=Badge.new()
		marker.game=app
		board.add_child(marker)
	return false

func frames(n):
	for i in n:await process_frame

func tap(button):
	var p=button.get_global_transform_with_canvas()*(button.size/2)
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.global_position=p
		e.pressed=down
		root.push_input(e,true)
		await process_frame
	await frames(4)

func snap(id):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(report_path.get_base_dir().path_join(id+".png"))==OK,id)

func run():
	var args=OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" not in args:
		quit(2)
		return
	report_path=args[0]
	Engine.max_fps=60
	var stage="T3a" if "T3a" in args else ("T3b" if "T3b" in args else "T3c")
	var original="--original" in args
	var m=setup(stage,original)
	app=Scene.instantiate()
	app.model=m
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	m.state.settings.tutorial=false
	root.add_child(app)
	await frames(16)
	app.close_modal()
	app.s4_menu=Menu.new(app)
	app.focused=true
	var b=m.state.battle
	if "--full" not in args:
		seek(m,stage)
		m.events=[]
		app.main_view.rebuild()
		app.clear_notice()
		app.show_reward()
	await frames(8)
	if "--manual" in args:
		FileAccess.open(report_path,FileAccess.WRITE).store_string(JSON.stringify({"ready":b.level,"stage":stage,"failures":failures}))
		return
	await create_timer(0.2).timeout
	await snap(stage+"-cards")
	if stage=="T3c" and not original:
		var toggle=app.modal_actions.get_node("TrialLead")
		await tap(toggle)
		check(m.choice_index==1,"second leader")
		await tap(toggle)
		check(m.choice_index==0,"first leader")
	await tap(app.reward_buttons[0])
	check(b.phase=="prep","picked")
	if not original and stage!="T3a":check(m.owner>0 and b.form=="","individual")
	if not original and stage=="T3a":check("bite" in b.upgrades,"bite")
	await tap(app.main_view.start)
	check(b.phase=="battle","start")
	app.paused=true
	for i in 1000:
		if b.phase!="battle" or m.count>0 or (stage=="T3a" and b.tick>300):break
		if stage=="T3b" and b.tick==310:m.use_tool("whistle_focus",Vector2(396,424))
		m.tick()
	if not original and stage!="T3a":check(m.count>0,"trigger")
	app.main_view.refresh()
	await frames(3)
	await snap(stage+"-field")
	traces.append([stage,b.phase,m.owner,m.count,m.log_rows,m.comparisons])
	save_report()
