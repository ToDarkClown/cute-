extends "res://tests/t3_play.gd"
const Full=preload("res://tests/t45_model.gd")
const Hunt=preload("res://tests/treasure_overlay.gd")
var hunt

class CompactHunt extends Hunt:
	func tag(_p,s,bg,fg,_fs=16):
		var hint=s.get_slice(" | ",1).strip_edges()
		super.tag(Vector2(520,24),"模拟币  +%d 待结算   ·   %s" % [m.pending() if m.state.battle.phase!="defeat" else 0,hint],bg,fg,15)

class TrainingMenu extends Menu:
	func allow_switch():
		return false

	func preview(id:String,kind:String)->Dictionary:
		var info=super.preview(id,kind)
		if id=="trial_pair":
			var boom=app.model.stage=="T3b"
			info.change="蘑菇优先炸大嘴拦住的敌人。" if boom else "医师给大嘴回血后，大嘴下次咬敌人，还能打到后面的小怪。"
			info.tip="本局所有"+("蘑菇" if boom else "大嘴")+"生效"
			info.limit="" if app.model.variant=="C" else "右键单独升级 · 每只 4 粮"
		return info

	func guard_tip_extra(g:Dictionary,box:VBoxContainer,actions:HBoxContainer)->void:
		var m=app.model
		if not m.active():return
		var boom=m.stage=="T3b"
		if m.route_member(g.id):
			text(box,"优先炸大嘴拦住的敌人" if boom else "大嘴被治疗后，下一口也能打到后排",14)
		var effect="再炸一次后排" if boom else "把后面的小怪推远"
		if m.trained.has(g.id):
			text(box,"已升级 · 每波一次 · "+effect,15)
		elif m.eligible(g):
			var ticket=m.quote(g.id)
			var left=ticket[3]-m.PRICE
			text(box,"升级后每波一次 · "+effect,15)
			var buy=menu_button(actions,"升级 4 粮" if left>=0 else "还差 %d 粮" % -left,purchase.bind(ticket),"",left<0)
			buy.name="Train"
			buy.theme_type_variation="JournalPrimaryAction"
			buy.tooltip_text="只升级这一只，余 %d 粮。不回血，撤回不退升级费。" % maxi(0,left)

	func purchase(ticket):
		if not app.model.train(ticket):return
		app.main_view.close_guard_tip()
		app.commit("升级成功 · 每波一次","order")

class TrainingBadge extends Badge:
	func _draw():
		var m=game.model
		if not m.active():return
		var b=m.state.battle
		var boom=m.stage=="T3b"
		var ink=Color("593727")
		var paper=Color("ffedb2")
		for g in b.guardians:
			if g.hp<=0 or not (m.route_member(g.id) or m.trained.has(g.id)):continue
			var p=m.pad_position(g.pad)+Vector2(-30,14)
			draw_circle(p,14,ink)
			draw_circle(p,12,Color("b6ef87") if m.has_leaf(g.id) else Color("ffbe64") if m.trained.has(g.id) else paper)
			draw_string(game.ui_theme.default_font,p+Vector2(-9,6),"爆" if boom else "撞",HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)
			if m.trained.has(g.id):caption(p+Vector2(6,-6),"↑",Color("bcff86"),18)
		if game.modal_open:return
		if b.phase=="prep" and b.guardians.any(func(g):return m.eligible(g)):
			caption(Vector2(385,59 if m.hunt_active() else 32),"右键"+("蘑菇" if boom else "大嘴")+"升级 · 每只 4 粮",paper,16)
		if not m.cue.is_empty():
			var age=(Time.get_ticks_msec()-m.cue.time)/620.0
			if age<1:
				if not m.state.settings.reduced_motion:draw_dashed_line(m.cue.from,m.cue.to,paper,3,7)
				caption(m.cue.to+Vector2(-28,-56),"拦截优先" if boom else "后排 −%d" % m.cue.amount,paper)
		if m.flash.is_empty() or game.modal_open:return
		var t=(Time.get_ticks_msec()-m.flash.time)/800.0
		if t>=1:return
		var at=m.flash.point
		if not game.model.state.settings.reduced_motion:
			draw_arc(at,16+t*38,0,TAU,36,Color(.6,1,.75,1-t),4,true)
		super.caption(at+Vector2(-38,-26),("二爆 −%d" if boom else "推退 %d") % m.flash.amount,Color("abffcf"),18)

func _process(_dt):
	if not is_instance_valid(app) or not is_instance_valid(app.main_view):return false
	var board=app.main_view.board
	var m=app.model
	if not is_instance_valid(board) or not m.active():return false
	if not is_instance_valid(marker) or marker.get_parent()!=board:
		marker=TrainingBadge.new()
		marker.game=app
		board.add_child(marker)
		if m.hunt_active():
			hunt=CompactHunt.new()
			hunt.app=app
			board.add_child(hunt)
	if m.state.battle.phase in ["victory","defeat"] and app.modal_open and is_instance_valid(app.content_body):
		var card=app.content_body.find_child("ResultSummary",true,false)
		if card and not card.has_node("TrainingResult"):
			var line=Label.new()
			line.name="TrainingResult"
			line.text="搭档 %d 次   培养触发 %d 次" % [m.count,m.effects.size()]
			if m.hunt_active():line.text+="   模拟金币 +%d（不入账）" % m.paid
			line.add_theme_color_override("font_color",Color("195947"))
			card.add_child(line)
			app.queue_modal_fit()
	return false

func point_click(p,button):
	var at=app.main_view.board.get_global_transform_with_canvas()*p
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=button
		e.position=at
		e.global_position=at
		e.pressed=down
		root.push_input(e,true)
		await process_frame
	await frames(6)

func run():
	var args=OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" not in args:
		quit(2)
		return
	report_path=args[0]
	Engine.max_fps=60
	var route="T3b" if "G134" in args else "T3c"
	var mode=args[1]
	var m=Full.new()
	prepare(m,Trial.LEVELS[route])
	m.configure(route,mode,"--inherit" in args)
	if "--empty" not in args:check(m.deploy_trial(route),"deploy")
	app=Scene.instantiate()
	app.model=m
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	m.state.settings.tutorial=false
	root.add_child(app)
	await frames(18)
	app.close_modal()
	app.clear_notice()
	app.s4_menu=TrainingMenu.new(app)
	app.focused=true
	var b=m.state.battle
	check(b.phase=="prep" and m.variant==mode,"ready")
	if "--manual" in args:
		FileAccess.open(report_path,FileAccess.WRITE).store_string(JSON.stringify({"ready":b.level,"mode":mode,"failures":failures}))
		return
	var two="--two" in args
	if two:
		await tap(app.main_view.plot_buttons[1])
		check(b.plots[1]>=0,"plant extra crop")
	await snap("opening")
	for n in 4:
		if b.phase!="prep":break
		if n>0:
			for i in b.plots.size():
				if m.mature(i):m.farm(i)
			app.main_view.refresh()
			if (m.trained.is_empty() or (two and n==2)) and b.food>=4 and mode in ["B","D","E"]:
				var g=m.unit(3 if route=="T3b" else 2 if two and n==2 else 1)
				await point_click(m.pad_position(g.pad),MOUSE_BUTTON_RIGHT)
				check(not app.modal_open and is_instance_valid(app.main_view.guard_tip),"nonmodal")
				await point_click(Vector2(120,350),MOUSE_BUTTON_LEFT)
				check(not is_instance_valid(app.main_view.guard_tip),"click away")
				await point_click(m.pad_position(g.pad),MOUSE_BUTTON_RIGHT)
				await snap("second" if two and n==2 else "quote")
				var buy=app.main_view.guard_tip.find_child("Train",true,false) if is_instance_valid(app.main_view.guard_tip) else null
				check(is_instance_valid(buy),"right click")
				if not is_instance_valid(buy):break
				var before=b.food
				await tap(buy)
				check(m.trained.has(g.id) and b.food==before-4 and not app.modal_open,"purchased")
		if n in [1,3]:
			var shown=app.main_view.route_icons.filter(func(icon):return icon.visible)
			check(shown.size()==(1 if n==1 else 2),"chosen only")
			if not shown.is_empty():
				await tap(shown[0])
				await frames(5)
				check(app.modal_open and app.content_body.name=="RouteUpgradeModal","chosen cards")
				await snap("choices"+str(n))
				app.close_modal()
				await frames(4)
		await tap(app.main_view.start)
		check(b.phase=="battle","battle")
		if mode=="E" and n==0:
			await point_click(m.points.box,MOUSE_BUTTON_LEFT)
			check(m.order==("box" if route=="T3b" else ""),"ranged hunt")
		for i in 5000:
			if b.phase!="battle":break
			if n==1 and route=="T3b" and i==300:m.use_tool("whistle_focus",Vector2(396,424))
			m.tick()
			if not m.spent.is_empty() and not m.flash.is_empty() and b.tick==m.effects.back()[1]+1:
				app.main_view.refresh()
				await frames(3)
				await snap("trigger"+str(n))
		m.events=[]
		app.main_view.rebuild()
		if b.phase=="reward":
			app.show_reward()
			await frames(20)
			print("reward ",n," ",Time.get_ticks_msec()-app.reward_ready_at,b.candidates,app.modal_open)
			await snap("cards"+str(n))
			await tap(app.reward_buttons[0])
			print("selected ",b.phase,m.owner)
		await frames(5)
	if two:check(m.trained.size()==2,"two independent purchases")
	check(b.phase in ["victory","defeat"],"result")
	if b.phase in ["victory","defeat"]:
		app.show_result()
		await frames(10)
		await snap("result")
		check(app.content_body.find_child("TrainingResult",true,false)!=null or mode=="A","summary")
	traces.append([mode,b.level,b.phase,m.effects,m.paid])
	save_report()
