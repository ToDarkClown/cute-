extends "res://tests/treasure_test.gd"
const Scene=preload("res://scenes/garden_guard/app.tscn")
const Overlay=preload("res://tests/treasure_overlay.gd")
var app
var overlay
var report_path
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

func _process(_dt):
	if not is_instance_valid(app) or not is_instance_valid(app.main_view):return false
	if not app.model.active():return false
	var board=app.main_view.board
	if not is_instance_valid(board):return false
	if not is_instance_valid(overlay) or overlay.get_parent()!=board:
		overlay=Overlay.new()
		overlay.app=app
		board.add_child(overlay)
	var m=app.model
	if m.active() and m.state.battle.phase in ["victory","defeat"] and app.modal_open and is_instance_valid(app.content_body):
		var card=app.content_body.find_child("ResultSummary",true,false)
		if card and not card.has_node("TrialCoins"):
			var line=Label.new()
			line.name="TrialCoins"
			line.text="试验金币 · 不入账    本次 +%d    已领 %d/3" % [m.paid,m.claimed.size()]
			line.add_theme_color_override("font_color",Color("195947"))
			card.add_child(line)
	return false

func frames(n):
	for i in n:await process_frame

func tap(node,p):
	var point=node.get_global_transform_with_canvas()*p
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.global_position=point
		event.pressed=down
		root.push_input(event,true)
		await process_frame
	await frames(3)

func snap(id):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(report_path.get_base_dir().path_join(id+".png"))==OK,id)

func run():
	var args=OS.get_cmdline_user_args()
	if "--test-user" not in args:
		quit(2)
		return
	report_path=args[0]
	Engine.max_fps=60
	app=Scene.instantiate()
	var slope="G134" in args
	var original="original" in args
	var m=Trial.new()
	prepare(m,"G134" if slope else "G017")
	if not original:m.enable({},slope and "active" not in args)
	if slope:
		m.farm(0)
		m.farm(m.state.battle.route.fertile_plot)
		for pair in [["bigmouth",4],["bigmouth",5],["mushroom",7],["healer",3]]:
			check(m.place(pair[0],pair[1]),"deploy "+str(pair))
		check(m.state.battle.food==3,"opening reserve")
	else:deploy(m)
	app.model=m
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	m.state.settings.tutorial=false
	root.add_child(app)
	await frames(18)
	app.close_modal()
	app.clear_notice()
	app.focused=true
	var view=app.main_view
	var b=m.state.battle
	check(m.active()!=original and b.phase=="prep","isolated "+b.level)
	if "--manual" in args:
		FileAccess.open(report_path,FileAccess.WRITE).store_string(JSON.stringify({"failures":failures,"ready":b.level}))
		return
	if original:
		check(not is_instance_valid(overlay),"clean board")
		save_report()
		return
	await tap(view.board,m.points.hay)
	check(overlay.preview_key=="hay","hay preview")
	await tap(view.board,m.points.vault)
	check(overlay.preview_key=="vault","vault preview")
	await tap(view.board,m.points.box)
	print("prep ",overlay.preview_key,view.visible,app.modal_open,view.selected)
	check(overlay.preview_key=="box" and m.order=="","preview")
	await snap("prep")
	await tap(view.start,view.start.size/2)
	print("start ",b.phase,app.paused,app.modal_open)
	check(b.phase=="battle","start")
	await tap(view.board,m.points.box)
	await frames(12)
	print("hit ",m.history)
	check(m.left.box<m.LIFE.box and m.left.box>0,"click")
	await snap("attack")
	await tap(view.start,view.start.size/2)
	var tick=b.tick
	await tap(view.board,m.points.hay)
	check(app.paused and tick==b.tick and m.order=="box","pause")
	traces.append([m.history.duplicate(true),root.size])
	if slope:
		advance(m,500)
		await frames(3)
		check(m.history.any(func(e):return e.size()>3 and e[2]=="splash")==m.splash,"splash mode")
		traces.append(m.history)
		await snap("slope")
		save_report()
		return
	# Advance via the same resolver with presentation paused, then inspect the result sheet.
	for i in 4:
		advance(m)
		choose(m)
		if b.phase!="prep":break
		if i==0:m.farm(0)
		if not m.start_wave():break
	check(b.phase=="victory" and m.paid==10,"victory")
	app.show_result()
	await frames(8)
	check(app.content_body.find_child("TrialCoins",true,false)!=null,"result line")
	await snap("result")
	app.close_modal()
	app.retry_current_mission()
	await frames(5)
	check(m.left.box==0 and m.pending()==0 and m.paid==0,"replay")
	check(m.place("longneck",10),"longneck")
	view.rebuild()
	await frames(5)
	root.size=Vector2i(960,540)
	m.state.settings.reduced_motion=true
	m.state.settings.main_speed_index=2
	await frames(8)
	await tap(view.start,view.start.size/2)
	await tap(view.board,m.points.vault)
	check(m.order=="vault" and m.left.vault<40,"vault click")
	await snap("small")
	await tap(view.board,m.points.vault)
	check(m.order=="","cancel")
	traces.append([m.history.duplicate(true),root.size])
	app.paused=true
	# New isolated session inside the harness to reach a real failed fourth wave.
	check(m.restart_campaign(),"new session")
	m.enable({})
	deploy(m)
	lose_last_wave(m)
	check(m.defeat_pending(),"loss")
	view.rebuild()
	app.show_result()
	await frames(8)
	await snap("loss")
	var retry=app.modal_actions.get_node_or_null("ResultRetryWave")
	check(retry!=null and app.content_body.find_child("TrialCoins",true,false)!=null,"retry button")
	if retry:
		await tap(retry,retry.size/2)
		check(m.pending()==20 and m.left.box==1 and m.left.hay==0 and m.left.vault==40 and m.state.battle.phase=="reward","retry click")
		traces.append([m.history,m.left])
	save_report()
