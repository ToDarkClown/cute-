extends SceneTree
## Native fixture. Loads the real App scene in isolated profiles, no desktop input hooks.
const Rules = preload("res://scripts/garden_guard/s5_onboarding.gd")
const Scene = preload("res://scenes/garden_guard/app.tscn")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const PROFILE := "user://test_garden_guard_s5"

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var report: String
var evidence := {}
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)
		print("FAIL ", why)

func frames(n := 6) -> void:
	for i in n:
		await process_frame

func capture(key: String) -> void:
	await frames()
	var b: Dictionary = app.model.state.battle
	var win: Window = app.current_window()
	evidence[key] = {"level":b.level, "seed":b.seed, "wave":b.wave, "phase":b.phase, "food":b.food,
		"clears":app.model.state.profile.cleared.duplicate(), "guardians":b.guardians.size(),
		"notice":app.main_view.hint.text, "modal":app.modal_open, "dpi":DisplayServer.screen_get_dpi(),
		"size":str(win.size), "large":app.model.state.settings.large_text}
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(win.get_texture().get_image().save_png(report.get_base_dir().path_join(key + ".png")) == OK, key + " screenshot")

func boot() -> void:
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)

func prepare_old(kind: String) -> void:
	var old := Model.new()
	var store := Store.new()
	store.folder = PROFILE
	if kind == "older":
		old.state.profile.cleared.append_array(["G001","G002","G003","G004","G005"])
		check(old.start_mission(false, "G006"), "existing account starts G006")
	else:
		check(old.start_mission(false, "G001") and old.place("bigmouth", 0) and old.start_wave(), "mid first wave")
		for i in 50: old.tick()
	old.state.settings.s5_tutorials = []
	check(store.save(old.state), "save old fixture: " + store.error)

func expected(id: String, sample: String) -> void:
	await frames(10)
	var guide: Control = app.field_guide
	check(guide.current == id,sample+" expected "+id+" got "+guide.current+" notice "+app.toast.text)
	if not id.is_empty() and guide.visible:
		check(Rect2(Vector2.ZERO,guide.size).encloses(guide.bubble.get_rect()),sample+" within viewport")
		check(not guide.bubble.get_rect().intersects(guide.anchor),sample+" target free")
		check(guide.copy.get_line_count() <= 2 and guide.copy.get_rect().end.x < guide.bubble.size.x and guide.copy.get_rect().end.y <= guide.bubble.size.y,sample+" 2 lines fit")
		check(guide.skip_button.focus_mode==Control.FOCUS_NONE and guide.mouse_filter==Control.MOUSE_FILTER_IGNORE,sample+" no focus trap")
	await capture(sample)
	evidence[sample].step=guide.current
	evidence[sample].copy=guide.raw_copy
	evidence[sample].anchor=str(guide.anchor)
	evidence[sample].bubble=str(guide.bubble.get_rect())

func click(p: Vector2, key := MOUSE_BUTTON_LEFT, win: Window = null) -> void:
	if win == null: win=root
	var motion:=InputEventMouseMotion.new()
	motion.position=p
	win.push_input(motion,true)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=p
		event.button_index=key
		event.pressed=pressed
		win.push_input(event,true)
	await frames(3)

func character(id: String) -> Button:
	for item in app.main_view.guard_buttons:
		if item.actor_id == id: return item
	return null

func screen(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func play_t1(large: bool) -> void:
	if large:
		app.model.state.settings.large_text=true
		app.model.state.settings.reduced_motion=true
		app.main_size=Vector2i(960,540)
		root.size=app.main_size
		app.refresh_text_size()
		await frames(8)
	var m: RefCounted=app.model
	var v: Control=app.main_view
	var guide=app.field_guide
	var b: Dictionary=m.state.battle
	await expected("M01","01_select")
	var focus: bool=app.focused
	app.focused=false
	var hold: float=guide.hint_time
	guide.update_guide(.2)
	check(is_equal_approx(hold,guide.hint_time),"focus loss freezes idle clock")
	app.focused=true
	guide.hint_time=12.1
	guide.update_guide(.1)
	check("右边" in guide.raw_copy,"second hint, not another popup")
	guide.hint_time=.3
	guide.update_guide(.01)
	app.focused=focus
	app.show_levels()
	await expected("M00","00_select_level")
	app.close_modal()
	await frames()
	await click(screen(v.start))
	check(v.board.has_node("BattleFailureFloat") and not guide.visible,"start error owns feedback")
	await create_timer(2.1).timeout
	check(not v.board.has_node("BattleFailureFloat"),"game feedback retired")
	await click(screen(character("healer")))
	await expected("healer_first","01_wrong")
	await click(screen(character("bigmouth")))
	await expected("M02","02_pad")
	await click(Vector2(360,320),MOUSE_BUTTON_RIGHT)
	check(guide.current=="M01" and v.selected.is_empty(),"right click cancels")
	await click(screen(character("bigmouth")))
	var pick: Dictionary=Rules.recommend(m,"bigmouth",Rules.lanes(m))
	if pick.pad<0: return
	var point: Vector2=v.board.get_global_transform_with_canvas()*m.pad_position(pick.pad)
	await click(point)
	check(b.guardians.size()==1 and b.guardians.front().pad==pick.pad,"first actual deployment")
	await expected("M03","03_start")
	if b.guardians.is_empty():return
	await click(screen(v.start))
	check(b.phase=="battle" and not app.paused,"actual start via view")
	await expected("M04","04_watch")
	guide.opening_age=2.51
	guide.update_guide(.05)
	check(not guide.visible,"opening auto retracts")
	while b.phase=="battle" and b.kills==0 and b.tick<3500: m.tick()
	guide.update_guide(.05)
	if b.kills>0 and app.focused:
		check(not guide.bubble.is_visible_in_tree(),"kill without a second bubble")
		if large: check(not guide.nod_badge.visible,"reduced motion no nod")
	while b.phase=="battle" and b.tick<3500: m.tick()
	if b.phase=="reward":
		check(m.choose_upgrade(b.candidates[0]),"take first improvement")
	app.refresh_active_views()
	await expected("M05","05_next")
	var guard:=0
	while b.phase in ["prep","battle","reward"] and guard<20:
		guard+=1
		if b.phase=="prep":
			for i in b.plots.size():
				if m.mature(i): m.farm(i)
			for i in m.map_data().pads.size():
				if m.placement_error("bigmouth",i).is_empty(): check(m.place("bigmouth",i),"legal extra guard")
			if not m.start_wave(): break
		elif b.phase=="reward":
			if not m.choose_upgrade(b.candidates[0]):break
		else:
			for i in 4000:
				m.tick()
				if b.phase!="battle":break
	check(b.phase=="victory" and b.id in m.state.profile.settled,"G001 natural victory paid")
	if b.phase=="victory":
		app.show_result()
		await frames()
		while app.toast_time>0: await process_frame
		await expected("M06","06_result")
		var amount:int=m.state.profile.coins
		var next: Control=app.modal_actions.get_node_or_null("ResultContinue")
		if next!=null: await click(screen(next))
		check(m.state.profile.coins==amount,"no second payout")
	app.close_modal()
	app.new_mission(false,"G002")
	app.clear_notice()
	await expected("lanes","G002")
	for id in ["G002","G003","G004","G005"]:
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id)
	app.new_mission(false,"G006")
	app.clear_notice()
	m.state.battle.wave=1
	app.refresh_active_views()
	await expected("thrower","G006")
	await click(screen(guide.close_button))
	check(not guide.visible and not app.guide_seen("skip.main"),"only folds this step")
	b=m.state.battle
	var pick2:=Rules.recommend(m,"bigmouth",Rules.lanes(m))
	check(m.place("bigmouth",pick2.pad) and m.start_wave(),"start genuine two-lane wave")
	for i in 200:
		if not b.enemies.is_empty(): break
		m.tick()
	app.paused=false
	app.refresh_active_views()
	app.clear_notice()
	await expected("whistle_focus","G006_Q")
	var casts: int=b.report.commands.size()
	app.use_tool_slot(b.tools.find("whistle_focus"))
	await frames(3)
	check(b.report.commands.size()==casts+1 and app.guide_seen("whistle_focus") and guide.current!="whistle_focus","only successful use completes Q")

func failed_restart() -> void:
	var m: RefCounted = app.model
	var guide: Control = app.field_guide
	for attempt in 2:
		var b: Dictionary=m.state.battle
		if b.phase!="prep": break
		check(m.place("bigmouth",0) and m.start_wave(),"start retry fixture")
		b.hp=1
		app.paused=true
		for i in 120:
			m.tick()
			if not b.enemies.is_empty(): break
		if b.enemies.is_empty():
			check(false,"enemy for leak")
			return
		b.enemies.front().distance=m.path_length(b.enemies.front().lane)-.01
		m.tick()
		check(b.phase=="defeat" and m.defeat_pending(),"actual endpoint and pending retry")
		if b.phase!="defeat": return
		check(app.commit("",""),"defeat saved")
		app.show_result()
		await expected("M07","07_retry_"+str(attempt))
		check(("挪" in guide.raw_copy)==(attempt>0),"only advise after two failures")
		var retry: Control=app.modal_actions.get_node_or_null("ResultRetryWave")
		if retry == null:
			check(false,"retry available")
			return
		await click(screen(retry))
		app.clear_notice()
		await frames()
		check(m.state.battle.phase=="prep" and m.state.battle.guardians.is_empty(),"restored deployment")
		check(guide.current=="M01","retry derives current state")
	await click(screen(guide.skip_button))
	check(not guide.visible and app.guide_seen("skip.main"),"skip chapter persists for attempt")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" in args or DirAccess.dir_exists_absolute(PROFILE):
		quit(2)
		return
	report = args[0]
	var kind := str(args[1]) if args.size() > 2 else "new"
	if kind in ["older", "mid"]:
		prepare_old(kind)
	await boot()
	var b: Dictionary = app.model.state.battle
	check(not app.modal_open and not app.store.blocked, "player entry")
	check(b.level == ("G006" if kind == "older" else "G001"), "expected level")
	check(b.phase == ("battle" if kind == "mid" else "prep"), "expected phase")
	if kind in ["older","mid"]:
		check(not app.field_guide.visible and not app.guide_enabled("main"),"old save untouched")
	if kind in ["t1","large"]:
		await play_t1(kind=="large")
	elif kind == "loss": await failed_restart()
	else: await capture(kind)
	check(app.flush_save(), "worker stopped")
	var result := {"assertions":checks,"failures":failures,"evidence":evidence}
	var out := FileAccess.open(report,FileAccess.WRITE)
	out.store_string(JSON.stringify(result, "  "))
	out.close()
	print("GUIDE ", checks, " checks ", failures.size(), " failures")
	quit(int(not failures.is_empty()))
