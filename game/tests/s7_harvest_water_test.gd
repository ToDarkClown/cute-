extends "res://tests/s5_campaign_test.gd"
const Pads=preload("res://scripts/garden_guard/s7_grain_pads.gd")
const Water=preload("res://scripts/garden_guard/s7_harvest_water.gd")
const Scene=preload("res://scenes/garden_guard/app.tscn")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var evidence: String
var observations := {}

func profile_for(m: RefCounted, id: String) -> void:
	super.profile_for(m,id)
	if id == "G017":
		# Legacy regression must continue to exercise all three seats after the
		# new single-seat teaching revision becomes the official latest.
		var original: Dictionary = m.campaign.base_level(id,3)
		if not original.is_empty():m.campaign.cached_levels[id]=original

func score_pad(m: RefCounted, actor: String, pad: int) -> float:
	return -100000.0 if Pads.blocked(m.state.battle,pad) else super.score_pad(m,actor,pad)

func fresh(id: String="G017") -> RefCounted:
	var m:=Model.new()
	profile_for(m,id)
	check(m.start_mission(false,id),"official stage entry "+id)
	return m

func roundtrip(m: RefCounted, tag: String) -> RefCounted:
	var store:=Store.new()
	store.folder="user://grain_pad_test_"+tag+"_"+str(Time.get_ticks_usec())
	check(store.save(m.state),"save "+tag+": "+store.error)
	var recovered: Variant=store.load_state()
	check(recovered is Dictionary,"read "+tag+": "+store.error)
	var next:=Model.new()
	next.state=recovered if recovered is Dictionary else m.state.duplicate(true)
	return next

func lose(m: RefCounted) -> void:
	check(m.start_wave(),"start wave for failure/retry")
	m.state.battle.hp=0;m.tick()
	check(m.can_retry_wave(),"real terminal can retry")

func cases() -> void:
	var m=fresh()
	var b:Dictionary=m.state.battle
	var opening:int=b.food
	var wallet:int=m.state.profile.coins
	var cap:int=m.team_cap()
	check(m.map_data().pads.size()==12 and Pads.sealed(b)==[2,4,9] and cap==5,"three of twelve pads sealed; roster cap unchanged")
	check(b.plots[1]==-1,"no preset planting or crop gate for new G017")
	check(not m.place("bigmouth",2),"closed pad rejects direct placement")
	check(m.place("bigmouth",0),"normal pad permits placement")
	check(not m.swap_guardian(b.guardians[0].id,2),"cannot move existing unit onto sealed pad")
	var after_guard:int=b.food
	b.food=1
	check(not Pads.buy(m,2).is_empty() and b.food==1 and Pads.blocked(b,2),"insufficient grain: no payment or unseal")
	b.food=after_guard
	m.economy_persist=func():return false
	check(not Pads.buy(m,2).is_empty() and b.food==after_guard and Pads.blocked(b,2),"failed save: neither grain nor seal changes")
	m.economy_persist=Callable()
	check(Pads.buy(m,2)=="" and b.food==after_guard-2 and Pads.sealed(b)==[4,9],"exact single purchase in grain")
	check(not Pads.buy(m,2).is_empty() and b.food==after_guard-2 and m.state.profile.coins==wallet,"same spot cannot charge again; wallet unchanged")
	check(m.swap_guardian(b.guardians[0].id,2),"opened pad permits moving a guardian")
	m=roundtrip(m,"opened")
	check(Pads.sealed(m.state.battle)==[4,9] and m.state.battle.guardians[0].pad==2 and m.state.battle.food==after_guard-2,"save restores opened pad, deployed guardian and grain")
	lose(m)
	check(m.retry_wave(),"retry back to boundary")
	check(Pads.sealed(m.state.battle)==[2,4,9] and m.state.battle.food==opening and m.state.profile.coins==wallet,"retry rolls back purchases in the failed wave only")
	check(not m.retry_wave() and m.state.battle.food==opening,"cannot refund the same failed-wave purchase twice")
	check(Pads.buy(m,4)=="","reopen a different pad after retry")
	spend(m,0)
	check(m.start_wave(),"play first wave naturally after opening north pad")
	var steps:=0
	while m.state.battle.phase=="battle" and steps<10000:
		m.tick();steps+=1
	while m.state.battle.phase=="reward":
		if not m.choose_upgrade(upgrade(m),m.state.battle.reward_queue[0].source):break
	check(m.state.battle.phase=="prep" and m.state.battle.wave==1,"first wave finished naturally; second boundary exists")
	var second_food:int=m.state.battle.wave_checkpoint.payload.food
	check(Pads.buy(m,9)=="","open south pad in second wave")
	lose(m)
	var restored: bool=m.retry_wave()
	observations["wave_two"]={"restored":restored,"sealed":Pads.sealed(m.state.battle),"grain_expected":second_food,"grain_restored":m.state.battle.food}
	check(restored and Pads.sealed(m.state.battle)==[2,9] and m.state.battle.food==second_food,"second retry re-seals south but not north; returns only this wave's grain")
	m=roundtrip(m,"retry")
	check(Pads.sealed(m.state.battle)==[2,9],"wave boundary restored state survives disk")
	m=fresh();b=m.state.battle;b.erase("grain_sealed_pads");b.harvest_ridge_open=true;b.plots[1]=1;m._remember_wave_start()
	check(m.place("bigmouth",2),"legacy opened ridge can still be occupied")
	m=roundtrip(m,"legacy_open")
	check(Pads.sealed(m.state.battle).is_empty() and m.state.battle.guardians[0].pad==2 and m.state.battle.plots[1]==1,"legacy opened ridge/guardian/plot remain untouched")
	m=fresh();b=m.state.battle;b.erase("grain_sealed_pads");b.harvest_ridge_open=false;b.plots[1]=1;m._remember_wave_start()
	m=roundtrip(m,"legacy_closed")
	check(Pads.sealed(m.state.battle).is_empty() and m.state.battle.plots[1]==1,"old optional harvest marker no longer gates placement; old crop stays")
	check(m.start_mission(false,"G017","",false,true) and Pads.sealed(m.state.battle).is_empty(),"restart of an old active mission uses old unsealed layout")
	m=fresh("G016")
	check(not m.state.battle.has("grain_sealed_pads"),"adjacent G016 never loses available pads")
	m=fresh();b=m.state.battle;b.grain_sealed_pads=[2,2]
	check(not Store.new().valid(m.state),"duplicate malformed seal is rejected")
	m=fresh()
	m.farm(0);m.farm(0)
	check(Water.use(m,0).contains("商城"),"optional watering no-stock hint is unchanged")
	check(Water.buy(m)=="" and m.state.profile.coins==wallet-6000 and Water.stock(m.state.profile)==1,"watering remains 6000 permanent gold")
	var planted:int=m.state.battle.plots[0]
	check(Water.use(m,0)=="" and m.state.battle.plots[0]==planted+1 and Pads.sealed(m.state.battle)==[2,4,9],"watering advances one wave and cannot open any pad")
	check(m.place("bigmouth",0),"deploy before triggering watering retry fixture")
	lose(m)
	check(m.retry_wave() and Water.stock(m.state.profile)==1 and m.state.profile.coins==wallet-6000,"rollback keeps watering's original independent refund contract")
	for strategy in [0,3]:
		var r: Dictionary=play("G017","G017_map","A",strategy)
		observations["free_lineup_"+str(strategy)]={"outcome":r.outcome,"hp":r.get("hp"),"leaks":r.get("leaks"),"waves":r.get("samples",[]).size(),"error":r.get("error")}
		check(r.outcome=="victory","no paid pads or watering, zero-talent actual battle strategy "+str(strategy)+": "+str(r.get("error","")))

func frames(n: int) -> void:
	for i in n:await process_frame

func capture(label: String) -> void:
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		check(img.save_png(evidence.path_join(label+".png"))==OK,"captured "+label)

func check_leaf_signs(pads: Array, tag: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var view=app.main_view
	var xf: Transform2D=root.get_final_transform()*view.board.get_global_transform_with_canvas()
	for pad in pads:
		var p: Vector2=app.model.pad_position(pad)
		var board_pixel:=img.get_pixelv(Vector2i(xf*(p+Vector2(9,-11))))
		var soil:=img.get_pixelv(Vector2i(xf*(p+Vector2(-13,0))))
		var full_ref: Vector2=app.model.pad_position(0)
		var normal:=img.get_pixelv(Vector2i(xf*(full_ref+Vector2(1,-8))))
		observations[tag+"_"+str(pad)]={"wood":board_pixel.to_html(),"soil":soil.to_html(),"ordinary":normal.to_html()}
		check(board_pixel.r-board_pixel.b>.14 and board_pixel.get_luminance()>soil.get_luminance()+.08,
			tag+" warm wooden sign visible above the original footprint "+str(pad))

func battle_hint() -> String:
	var label := app.main_view.board.get_node_or_null("BattleFailureFloat/Value") as Label
	return label.text if label else ""

func click_pad(pad: int, double_click: bool = false) -> void:
	var view=app.main_view
	var at:Vector2=view.board.get_global_transform_with_canvas()*app.model.pad_position(pad)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;e.position=at;e.global_position=at
		e.double_click=pressed and double_click
		root.push_input(e,true)
		await process_frame

func ui_case() -> void:
	app=Scene.instantiate();app.boss_key=NoKeys.new();app.typing_input=NoTyping.new();root.add_child(app)
	await frames(15)
	app.model.state.settings.tutorial=false
	app.model.state.settings.reduced_motion=false
	profile_for(app.model,"G017")
	app.close_modal();app.new_mission(false,"G017");await frames(4)
	check(app.model.state.battle.level=="G017" and app.store.folder=="user://test_garden_guard_s5","official selected G017 in isolated app")
	app.close_modal()
	var m=app.model
	var food:int=m.state.battle.food
	var coins:int=m.state.profile.coins
	var view=app.main_view
	await capture("G017_01_sealed")
	await check_leaf_signs([2,4,9],"normal 1600")
	await click_pad(2,true)
	check(not app.modal_open and m.state.battle.food==food and Pads.blocked(m.state.battle,2),"flag without first click is harmless")
	await click_pad(2)
	check(not app.modal_open and m.state.battle.food==food and battle_hint().contains("双击") and Pads.blocked(m.state.battle,2),"single click only gives unobtrusive two-grain hint")
	await capture("G017_02_single_hint")
	await click_pad(2)
	check(not app.modal_open and m.state.battle.food==food and Pads.blocked(m.state.battle,2),"two independent unflagged presses do not purchase")
	await click_pad(4,true)
	check(not app.modal_open and m.state.battle.food==food and Pads.sealed(m.state.battle)==[2,4,9],"double-click flag on a different sealed pad cannot buy")
	check(view.select_recruit("bigmouth"),"select a real guardian offer")
	await click_pad(2)
	await click_pad(2,true)
	check(not app.modal_open and Pads.sealed(m.state.battle)==[4,9] and m.state.battle.food==food-2 and m.state.profile.coins==coins and m.state.battle.guardians.is_empty(),"double-click spends exactly two grain but cannot recruit")
	view.cancel_drag()
	await capture("G017_03_unsealed")
	app.model.state.settings.large_text=true
	app.model.state.settings.reduced_motion=true
	app.main_size=Vector2i(960,540);root.size=app.main_size;app.refresh_text_size();await frames(8)
	var reduced_clock:float=view.ambient_clock
	await click_pad(4)
	check(not app.modal_open and Pads.blocked(m.state.battle,4) and battle_hint().contains("双击") and view.ambient_clock==reduced_clock,"small large-text first press works even with frozen motion")
	await capture("G017_04_small_hint")
	await check_leaf_signs([4,9],"reduced 960")
	await click_pad(4,true)
	check(not app.modal_open and Pads.sealed(m.state.battle)==[9] and m.state.battle.food==food-4,"small large-text double-click opens same tag without modal")
	await capture("G017_05_small_open")
	await app.open_shop();await frames(4)
	if not is_instance_valid(app.shop_view):check(false,"real shop opens");return
	var shop=app.shop_view
	shop.scope_buttons["toys"].pressed.emit();await frames(4)
	var tile=shop.find_child("Product_field_water",true,false)
	if tile==null:check(false,"watering still in shop");return
	tile.pressed.emit();await frames(2)
	check(not shop.buy_button.disabled and shop.selected.id=="field_water","watering still purchasable via original shop button")
	await capture("G017_06_water")
	app.close_modal();await frames(4)
	check(m.place("bigmouth",0),"remaining grain buys a guardian on an ordinary pad")
	await click_pad(9)
	await click_pad(9,true)
	check(not app.modal_open and Pads.blocked(m.state.battle,9) and m.state.battle.food==0 and battle_hint().contains("还差"),"insufficient grain never buys the pad")
	m.state.battle.food=3
	check(m.start_wave(),"start battle for locked-pad rejection")
	app.paused=true;app.refresh_active_views();await frames(4)
	await click_pad(9)
	await click_pad(9,true)
	check(not app.modal_open and Pads.blocked(m.state.battle,9) and m.state.battle.food==3,"locked-pad clicking during battle never unlocks")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(1);return
	evidence=args[0].get_base_dir()
	cases()
	await ui_case()
	var result={"complete":true,"assertions":assertions,"failures":failures,"trajectories":observations}
	var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(result,"\t"));f.close()
	print(JSON.stringify(result))
	if is_instance_valid(app):app.queue_free();await frames(5)
	quit(0 if failures.is_empty() else 1)
