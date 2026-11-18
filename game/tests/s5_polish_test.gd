extends SceneTree
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
var app: Node
var assertions=0
var failures=[]
var gameplay=[]
func check(ok: bool,message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func frames() -> void:await process_frame;await process_frame;await process_frame
func find_button(node: Node,title: String) -> Button:
	if node is Button and title in node.text:return node
	for child in node.get_children():
		var found=find_button(child,title)
		if found!=null:return found
	return null
func find_text(node: Node,value: String) -> bool:
	if node is Label and value in node.text:return true
	for child in node.get_children():
		if find_text(child,value):return true
	return false
func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var window=app.companion_menu if app.companion_menu.visible else app.current_window()
	window.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_polish_"+name+".png")
func click(win: Window,p: Vector2) -> void:
	var motion=InputEventMouseMotion.new();motion.position=p;win.push_input(motion,true)
	var down=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=p;win.push_input(down,true)
	var up=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;up.position=p;win.push_input(up,true);await frames()
func settle(a: Dictionary) -> void:
	for i in range(70):
		if a.shot.is_empty() or a.ended:break
		Arcade.tick(a,.025)
func aiming_trajectory(kind: String) -> void:
	var a=Arcade.legacy_new_game(kind,12345,false);var shots=0
	while a.score<90 and not a.ended and shots<14:
		var best={};var merit=-INF
		var points=a.grid.map(func(b):return Arcade.bubble_position(b)) if kind=="play_bubble" else range(a.chain.size()).map(func(i):return Arcade.path_point(a.progress-i*30))
		for swap in [false,true]:
			for p in points:
				var trial=a.duplicate(true)
				if swap:Arcade.input(trial,p,false,true)
				if not Arcade.input(trial,p,true):continue
				settle(trial);var score=trial.score-a.score-(100 if trial.ended and not trial.won else 0)
				if score>merit:merit=score;best=trial
		if best.is_empty():break
		a=best;shots+=1
	check(a.score>=90,"real aiming trajectory reaches first reward "+kind+str([a.score,shots]))
	gameplay.append({"kind":kind,"score":a.score,"shots":shots,"elapsed":a.elapsed})
func rules() -> void:
	var b=Arcade.legacy_new_game("play_bubble",1,false)
	b.grid=[{"row":0,"col":2,"color":0},{"row":1,"col":2,"color":1},{"row":1,"col":3,"color":1},{"row":2,"col":3,"color":2}]
	Arcade.attach_bubble(b,Arcade.bubble_position({"row":1,"col":1}),1)
	check(b.score==50 and b.grid.size()==1,"bubble match removes three and drops detached bubble")
	check(b.color==0 and b.next==0,"launcher colors follow surviving board")
	b=Arcade.legacy_new_game("play_bubble",2,false);Arcade.input(b,Vector2(20,250),true);var old_vx=b.shot.vx;Arcade.tick(b,.65)
	check(not b.shot.is_empty() and b.shot.vx>old_vx,"shot reflects off side wall")
	var p=Arcade.legacy_new_game("play_marble",3,false);p.chain=[0,0,1,1,0,0];Arcade.insert_marble(p,3,1)
	check(p.score==70 and p.chain.is_empty() and p.won,"inserted marble causes a true two-stage chain reaction")
	p=Arcade.legacy_new_game("play_marble",3,false);var positions=[]
	for i in range(p.chain.size()):positions.append(Arcade.path_point(p.progress-i*30))
	check(positions.size()==18 and positions[16]!=positions[17],"initial chain has distinct physical positions")
	var f=Arcade.legacy_new_game("play_pinball",4,false);f.ball=[155.0,108.0];f.velocity=[0.0,160.0];Arcade.tick(f,.02)
	check(f.score==10 and f.velocity[1]<0,"bumper grants score and reflects ball")
	f=Arcade.legacy_new_game("play_pinball",4,false);f.ball=[170.0,309.0];f.velocity=[0.0,180.0];Arcade.input(f,Vector2(140,310),true);Arcade.tick(f,.02)
	check(f.velocity[1]<-300 and f.left_for>0 and f.right_for==0,"left flipper launches independently")
	f.ball=[310.0,309.0];f.velocity=[0.0,180.0];Arcade.input(f,Vector2(340,310),true);Arcade.tick(f,.02);check(f.velocity[1]<-300 and f.right_for>0,"right flipper launches independently")
	f.ball=[240.0,354.0];f.velocity=[0.0,250.0];Arcade.tick(f,.03);check(f.lives==2,"center drain consumes one chance")
	for kind in Arcade.KINDS:
		var a=Arcade.legacy_new_game(kind,23,false);var snapshot=a.duplicate(true);a.paused=true;snapshot.paused=true;Arcade.tick(a,1);check(a==snapshot,"pause freezes all game state "+kind)
		a.paused=false;check(Arcade.valid(a),"fresh state valid "+kind)
		var m=Model.new();m.start_mission();m.state.mode="pet";var c=m.state.camp;m.camp_goals.start_activity_legacy(kind);var store=Store.new();store.folder="user://polish_"+kind
		check(store.save(m.state),"active state persists "+kind+store.error)
		var loaded=store.load_state();check(loaded!=null and loaded.camp.activity==Model.normalize(c.activity),"active state reload exact "+kind)
		c.activity.score=Arcade.GOALS[kind][1];c.activity.elapsed=59.99;m.state.profile.supply=0;m.camp_goals.activity_tick(.05)
		check(c.activity.is_empty() and c.activity_result.reward==2 and m.state.profile.supply==2,"new game milestone rewards committed "+kind)
		check(store.save(m.state),"result and reward persist "+kind+store.error)
		m.camp_goals.animate("idle");m.camp_goals.start_activity_legacy(kind);c.activity.score=Arcade.GOALS[kind][1];c.activity.elapsed=59.99;m.camp_goals.activity_tick(.05)
		check(c.activity_result.reward==0 and m.state.profile.supply==2,"new game replay cannot duplicate rewards "+kind)
		check(c.arcade_best[kind]==Arcade.GOALS[kind][1],"highest score persists separately "+kind)
		var bad=m.state.duplicate(true);bad.camp.arcade_best[kind]=-1;check(not store.valid(bad),"invalid highest score rejected "+kind)
	aiming_trajectory("play_bubble");aiming_trajectory("play_marble")
	var table=Arcade.legacy_new_game("play_pinball",63,false)
	for i in range(3600):
		if table.ended:break
		Arcade.input(table,Vector2(240,310),true);Arcade.tick(table,1.0/60)
	check(table.score>=Arcade.GOALS.play_pinball[0],"real bumper and flipper trajectory reaches first pinball reward "+str(table.score))
	gameplay.append({"kind":"play_pinball","score":table.score,"elapsed":table.elapsed,"lives":table.lives})
	var real_model=Model.new();real_model.start_mission();real_model.state.mode="pet";real_model.state.profile.supply=0;real_model.camp_goals.start_activity_legacy("play_pinball");table.id=real_model.state.camp.activity.id;table.actor=real_model.state.camp.selected_companion_id;real_model.state.camp.activity=table;real_model.camp_goals.finish_activity()
	check(real_model.state.profile.supply==1 and real_model.state.camp.activity_result.score==80,"real pinball trajectory awards exactly one earned milestone")
	var malformed=Arcade.legacy_new_game("play_bubble",1,false);malformed.erase("duration");check(not Arcade.valid(malformed),"missing required game field is safely rejected")
func run() -> void:
	rules()
	app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);await frames()
	var battle: Dictionary=app.model.state.battle.duplicate(true)
	var arcade_entry:=app.main_view.get_node("ArcadeMenuButton") as Button
	await click(root,arcade_entry.get_global_rect().get_center())
	check(app.modal_open and not app.small_mode(),"main toolbar opens the arcade library in the main window")
	var start_game:=app.modal.find_child("Arcade_play_pea",true,false) as Button
	check(start_game!=null,"main arcade card has a start action")
	await shot("main_game_library")
	if start_game!=null:
		await click(root,start_game.get_global_rect().get_center())
		check(app.companion_window.visible and app.model.state.camp.activity.get("kind")=="play_pea","main arcade card opens the existing game window")
		app.desktop_view.exit_activity();await frames()
		check(not app.small_mode() and root.visible and not app.companion_window.visible,"exiting a game launched from the main window restores it")
		check(app.model.state.battle==battle,"the arcade round preserves battle state")
	app.switch_mode("garden");await frames()
	check(app.desktop_view.buttons.size()==5,"garden exposes only plot, water, play, main and menu")
	for btn in app.desktop_view.buttons:check(btn.get_rect().end.x<=480 and btn.get_rect().end.y<=300,"garden action within viewport "+btn.text)
	var visitors=app.model.rules.visitors.duplicate();visitors.sort_custom(func(a,b):return a.name.length()>b.name.length())
	app.model.state.camp.visitor=visitors[0].id;app.desktop_view.refresh();await shot("garden_clean")
	await click(app.companion_window,Vector2(408,28));check(app.modal_open,"single menu entry opens categories")
	app.s4_menu.garden_menu("伙伴");await frames();var visitor=app.model.lookup(app.model.rules.visitors,app.model.state.camp.visitor)
	check(find_text(app.modal,visitor.name),"complete visitor name appears in wrapped list")
	await shot("visitor_list");app.desktop_view.visitor_menu();await frames();check(find_text(app.modal,visitor.name),"visitor detail preserves full name")
	await shot("visitor_detail");app.close_modal()
	app.s4_menu.play_menu();await frames()
	for kind in Arcade.NAMES.keys()+Arcade.Slots.NAMES.keys():
		var title: String=(Arcade.NAMES if kind in Arcade.NAMES else Arcade.Slots.NAMES)[kind]
		check(find_text(app.modal,title) and app.modal.find_child("Arcade_"+kind,true,false)!=null,"game library includes a card and action for "+title)
	await shot("game_library")
	app.close_modal()
	app.model.state.settings.large_text=true
	app.refresh_text_size()
	app.s4_menu.garden_menu("种植");await frames()
	for section in [["种植","料理台"],["伙伴",visitor.name],["收藏","当前心愿"],["系统","窗口与桌宠"]]:
		var tab:=find_button(app.modal,section[0])
		await click(app.companion_menu,tab.get_global_rect().get_center())
		var close:=find_button(app.modal,"返回游戏")
		check(find_text(app.modal,section[1]) and app.companion_menu_scroll.get_global_rect().end.y<=close.get_global_rect().position.y,"large-text garden cards keep tabs and return action available for "+section[0])
		await shot("garden_large_"+str(section[0]))
	app.s4_menu.play_menu();await frames()
	var scroll: ScrollContainer=app.companion_menu_scroll
	var scrollbar:=scroll.get_v_scroll_bar()
	check(scrollbar.max_value>scrollbar.page,"large-text arcade library scrolls")
	scroll.scroll_vertical=roundi(scrollbar.max_value);await frames()
	var easy:=find_button(app.modal,"轻松模式")
	check(scroll.get_global_rect().has_point(easy.get_global_rect().get_center()),"light mode action is reachable by scrolling")
	var easy_before: bool=app.model.state.settings.easy_play
	await shot("game_library_large_bottom")
	await click(app.companion_menu,easy.get_global_rect().get_center())
	check(app.model.state.settings.easy_play!=easy_before,"light mode card updates the existing setting")
	app.close_modal()
	app.model.state.settings.large_text=false
	app.refresh_text_size()
	app.switch_mode("pet");await frames()
	app.notify("伙伴已放下");await frames();check(app.toast_back.visible and app.toast.get_theme_color("font_color").r<.4 and app.toast_back.get_theme_stylebox("panel").bg_color.r>.9,"pet notification uses cream panel and dark brown text")
	check(app.toast_back.position.x>=0 and app.toast_back.get_rect().end.x<=160 and app.toast_back.get_rect().end.y<=192,"notification stays inside pet window")
	await shot("pet_readable_notice");app.toast_time=0;app.model.camp_goals.animate("idle");app.desktop_view.autonomous_time=0
	var static_frames=0;var moving_frames=0
	for i in range(140):
		app.model.camp_tick(.05);app.desktop_view.refresh()
		if app.desktop_view.sprite.frame==0:static_frames+=1
		else:moving_frames+=1
	check(static_frames>130 and app.model.state.camp.life_clip=="idle","quiet pet remains still for more than 95 percent of idle time")
	app.model.state.camp.life_elapsed=8.8;app.desktop_view.refresh();check(app.desktop_view.sprite.frame==2,"quiet idle briefly blinks")
	app.model.state.camp.life_elapsed=9.1;app.desktop_view.refresh();check(app.desktop_view.sprite.frame==0,"blink returns to neutral pose")
	app.model.camp_goals.animate("idle");app.model.state.camp.care_in=0;app.desktop_view.interact("pet");check(app.model.state.camp.life_clip=="pet_start","tap does not cut off pet-start animation")
	for i in range(10):app.model.camp_tick(.05)
	app.desktop_view.refresh();check(app.model.state.camp.life_clip=="pet_loop","tap reaches full pet reaction")
	await shot("pet_reaction")
	for i in range(32):app.model.camp_tick(.05)
	check(app.model.state.camp.life_clip=="idle","pet reaction returns naturally to idle")
	app.model.care("pet");app.model.state.camp.pet_held=true
	for i in range(70):app.model.camp_tick(.05)
	check(app.model.state.camp.life_clip=="pet_loop","held petting sustains loop without repeated business action")
	app.model.camp_goals.end_pet()
	for i in range(24):app.model.camp_tick(.05)
	check(app.model.state.camp.life_clip=="idle","release ends held loop normally")
	app.s4_menu.pet_menu();await frames()
	var feeding=find_button(app.modal,"喂食")
	await click(app.companion_menu,feeding.get_global_rect().get_center())
	var food=find_button(app.modal,"喂食");check(find_text(app.modal,"免费小点心") and food!=null,"free feeding available from the floating context menu")
	await click(app.companion_menu,food.get_global_rect().get_center())
	check(app.model.state.camp.life_clip=="eat" and not app.modal_open,"selecting food immediately plays eating and dismisses the window")
	await shot("eat_reaction")
	for i in range(30):app.model.camp_tick(.05)
	check(app.model.state.camp.life_clip=="idle","eating finishes without being overwritten")
	for kind in ["play_ball","play_pea"]+Arcade.KINDS:
		app.model.camp_goals.stop_activity();app.model.camp_goals.animate("idle");app.model.camp_goals.start_activity_legacy(kind);app.resize_companion();await frames()
		check(app.desktop_view.sprite==null if kind!="play_pea" else not app.desktop_view.sprite.is_playing(),"game avatar rule "+kind)
		if kind in Arcade.KINDS:
			check(app.companion_window.content_scale_size==Vector2i(480,400),"new game has dedicated playfield "+kind)
			await click(app.companion_window,Vector2(210,150));check(not app.model.state.camp.activity.shot.is_empty() or kind=="play_pinball","mouse fires through real input pipeline "+kind)
		await shot(kind)
		var exit_button := app.desktop_view.find_child("Exit",true,false) as Button
		await click(app.companion_window,exit_button.get_global_rect().get_center())
		check(app.model.state.camp.activity.is_empty(),"exit icon closes "+kind)
	app.audio.stop_all();var report={"assertions":assertions,"failures":failures,"gameplay":gameplay};var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close();print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
func _initialize() -> void:call_deferred("run")
