extends Control
const Actor = preload("res://scripts/garden_guard/actor_view.gd")
var app: Node
var bunny: Node2D
var guard: Node2D
var visitor: Node2D
var plot: Button
var water_button: Button
var supply: Label
var status: Label
var crop: TextureRect
var watering: TextureRect
var water_time = 0.0
var heart_time = 0.0
var feed_time = 0.0
var heart: TextureRect
var food: TextureRect
var drag_food = false
var handle_down = false
var handle_delta = Vector2i.ZERO
var elapsed = 0.0
var decor: TextureRect
var decor_nodes: Dictionary={}
var last_raid_event=-1
var heal_effect: TextureRect
var goal: Label

func setup(controller: Node) -> void:
	app = controller
	size = Vector2(480,300)
	app.picture(self,app.model.state.camp.theme if not app.model.state.camp.theme.is_empty() else "s3_desktop_island",Rect2(0,20,480,240))
	app.picture(self,"tree_decoration",Rect2(354,34,80,97))
	app.picture(self,"flower_decoration",Rect2(70,155,30,34))
	app.picture(self,"rest_mat",Rect2(96,167,115,58))
	app.picture(self,"guard_pad",Rect2(320,150,80,53))
	app.picture(self,"food_bowl",Rect2(202,183,65,43))
	for slot in app.model.data.desktop_s3.decor_slots:
		var r=slot.rect
		decor_nodes[slot.id]=app.picture(self,"camp_decor_01",Rect2(r[0],r[1],r[2],r[3]));decor_nodes[slot.id].visible=false
	decor=decor_nodes.A
	app.picture(self,"planter",Rect2(38,198,112,32))
	crop = app.picture(self,"sprout_icon",Rect2(76,158,32,30))
	bunny = Actor.new(); bunny.setup(app.art,"bunny",1.05); bunny.show_bar = false; bunny.position = Vector2(152,182); add_child(bunny)
	guard = Actor.new(); guard.setup(app.art,"bigmouth",.72); guard.show_bar = false; guard.position = Vector2(355,168); add_child(guard)
	visitor = Actor.new(); visitor.setup(app.art,"slime",.6); visitor.show_bar = false; visitor.visible = false; add_child(visitor)
	heal_effect=app.picture(self,"gg_heal_particle",Rect2(344,120,55,55));heal_effect.visible=false
	plot = app.button(self,"播种",Rect2(37,218,112,36),func():
		var old = app.model.state.camp.crop
		if not old: app.choose_seed(0,true);return
		if old and app.model.state.camp.remaining > 0: app.notify(app.model.crop_name(app.model.state.camp.crop_id)+"正在慢慢长大"); return
		app.commit(app.model.camp_farm(),"harvest"),"sprout_icon")
	water_button = app.button(self,"",Rect2(8,178,38,38),func():
		if app.model.water(): water_time = 1.0; app.commit("浇水 · 少等15秒","water")
		else: app.notify("每株只能浇一次水"),"water_icon")
	var touch = app.button(self,"",Rect2(104,115,92,75),func(): interact("pet"),""); touch.modulate.a = 0.0; touch.tooltip_text = "摸摸团子兔"
	app.button(self,"",Rect2(164,204,38,32),func(): interact("sleep"),"rest_mat").tooltip_text = "休息 / 唤醒"
	app.button(self,"",Rect2(146,240,38,32),func(): interact("pet"),"hand_icon").tooltip_text = "摸摸"
	food = app.picture(self,"crop_daikon",Rect2(211,241,24,32))
	var food_button = app.button(self,"",Rect2(202,237,42,38),func(): pass,""); food_button.modulate.a = 0; food_button.tooltip_text = "互动用萝卜 · 拖到食碗，不消耗资源"
	food_button.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed: drag_food = true)
	app.label(self,"互动用",Vector2(244,246),12)
	supply = app.label(self,"",Vector2(315,229),15)
	app.picture(self,"supply_satchel",Rect2(282,225,32,32))
	status = app.label(self,"",Vector2(100,87),15)
	var bubble = app.picture(self,"speech_bubble",Rect2(102,70,95,50)); bubble.modulate.a = .65
	move_child(bubble,0)
	var handle = app.button(self,"···  拖动",Rect2(128,30,104,30),func(): pass,"")
	handle.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			handle_down = e.pressed
			if e.pressed:
				var factor = minf(app.get_window().size.x/480.0,app.get_window().size.y/300.0)
				var inset = (Vector2(app.get_window().size)-Vector2(480,300)*factor)/2
				handle_delta = Vector2i(e.global_position*factor+inset))
	app.button(self,"返回",Rect2(240,30,73,32),func(): app.switch_mode("main"),"play_button")
	app.button(self,"",Rect2(317,30,34,32),app.open_settings,"settings_button")
	app.button(self,"—",Rect2(355,30,32,32),func(): app.hide_desktop(),"").tooltip_text = "最小化 · 暂停桌边时间"
	app.button(self,"",Rect2(391,30,34,32),app.quit_game,"cancel_button")
	app.button(self,"营地",Rect2(20,65,72,32),app.s4_menu.camp_menu,"")
	goal=app.label(self,"",Vector2(103,65),13);goal.size=Vector2(330,48);goal.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var note=app.label(self,"主线已暂停 · 可见在线照料",Vector2(250,207),12);note.tooltip_text="补给可在出征时抵1点仓库伤害；材料用于心愿和赠礼"
	heart = app.picture(self,"heart_icon",Rect2(164,107,28,28)); heart.visible = false
	watering = app.picture(self,"watering_frame_1",Rect2(90,134,49,63)); watering.visible = false
	refresh()

func interact(kind: String) -> void:
	if app.model.care(kind):
		if kind == "feed": feed_time = 1.4
		if kind != "sleep": heart_time = 1.5
		app.commit("团子兔安心休息了" if kind == "sleep" and app.model.state.camp.sleep else "团子兔很开心", "care")
	else:
		heart_time = .25; app.notify("轻轻摸一下 · 让它慢慢享受")

func refresh() -> void:
	var c = app.model.state.camp
	var mature = c.crop and c.remaining <= 0
	plot.text = "收获 +1" if mature else "%d:%02d" % [int(ceil(c.remaining))/60,int(ceil(c.remaining))%60] if c.crop else "播种"
	plot.icon = app.art.texture("harvest_icon" if mature else "sprout_icon")
	crop.visible = c.crop
	crop.texture = app.art.texture(app.main_view.CROP_ART[c.crop_id] if mature else "sprout_icon")
	crop.position = Vector2(64,144) if mature else Vector2(77,177)
	crop.size = Vector2(48,63) if mature else Vector2(30,23)
	water_button.disabled = not c.crop or c.watered or mature
	supply.text = "%d / 3" % app.model.state.profile.supply
	status.text = "可以收下啦" if mature else "" if c.crop else "一小畦，慢慢长"
	goal.text=app.model.camp_goals.status()
	status.text="访客在等你 · 点营地" if not c.visitor.is_empty() else status.text
	status.visible=false
	bunny.set_pose("sleep" if c.sleep else "idle")
	if guard.actor!=c.guardian:
		guard.queue_free();guard=Actor.new();guard.setup(app.art,c.guardian,.72);guard.show_bar=false;guard.position=Vector2(355,168);add_child(guard)
	for slot in decor_nodes:
		var id=c.decor_slots[slot]
		decor_nodes[slot].visible=not id.is_empty()
		if not id.is_empty():decor_nodes[slot].texture=app.art.texture(id)

func _input(event: InputEvent) -> void:
	if not visible or app.modal_open: return
	if event is InputEventMouseMotion:
		if handle_down: app.get_window().position = DisplayServer.mouse_get_position()-handle_delta
		if drag_food: food.position = get_local_mouse_position()-Vector2(12,16)
	if event is InputEventMouseButton and not event.pressed:
		handle_down = false
		if drag_food:
			drag_food = false
			if Rect2(198,178,75,52).has_point(get_local_mouse_position()): interact("feed")
			else: app.notify("把互动萝卜放进碗里")
			food.position = Vector2(211,241)

func _process(dt: float) -> void:
	if not visible: return
	# No-activate overlay windows may not deliver every motion event. Follow the
	# global pointer while held so dragging also works without keyboard focus.
	if handle_down:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): app.get_window().position = DisplayServer.mouse_get_position()-handle_delta
		else: handle_down = false
	elapsed += dt
	water_time = maxf(0,water_time-dt); heart_time = maxf(0,heart_time-dt); feed_time = maxf(0,feed_time-dt)
	watering.visible = water_time > 0
	if watering.visible: watering.texture = app.art.texture("watering_frame_1" if water_time > .5 else "watering_frame_2")
	heart.visible = heart_time > 0
	heart.position.y = 107-(1.5-heart_time)*12
	var reduced = app.model.state.settings.reduced_motion
	bunny.reduced_motion = reduced; guard.reduced_motion = reduced; visitor.reduced_motion = reduced
	bunny.position = Vector2(152,182)
	if feed_time > 0:
		var t = 1-feed_time/1.4
		bunny.position = Vector2(152,182).lerp(Vector2(205,185),sin(t*PI))
		food.position = Vector2(222,176); food.scale = Vector2.ONE*(1-t)
	elif not drag_food: food.position = Vector2(211,241); food.scale = Vector2.ONE
	var c=app.model.state.camp;var raid=c.raid_elapsed
	visitor.visible=not c.visitor.is_empty();heal_effect.visible=false
	if visitor.visible:
		var spec=app.model.lookup(app.model.rules.visitors,c.visitor)
		if visitor.actor!=spec.actor:
			visitor.queue_free();visitor=Actor.new();visitor.setup(app.art,spec.actor,.55);visitor.show_bar=false;add_child(visitor)
		visitor.position=Vector2(lerpf(465,410,minf(1,raid/3)),184);visitor.modulate.a=1;visitor.set_pose("move" if raid<3 else "idle")
	guard.set_pose("idle")
	queue_redraw()

func _draw() -> void:
	if app == null: return
	var c = app.model.state.camp
	if c.crop and c.remaining > 0:
		draw_arc(Vector2(92,187),25,-PI/2,-PI/2+TAU*(1-c.remaining/float(app.model.crop(c.crop_id).desktop_seconds)),48,Color("729765"),3,true)
