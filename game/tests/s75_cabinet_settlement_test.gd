extends SceneTree
## Run from tools/run_s5_runtime.py (headless) or X03/native.py (private desktop).
const Scene = preload("res://scenes/garden_guard/app.tscn")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Strip = preload("res://scripts/garden_guard/s5_slot_panel.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_slot_view.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var view: Control
var native := false
var report := ""
var checks := 0
var failures: Array[String] = []
var rounds := {}
var stage := "main"

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(stage + ": " + label)

func frames(n := 3) -> void:
	for i in n: await process_frame

func capture() -> void:
	if not native: return
	await create_timer(.46).timeout
	await RenderingServer.frame_post_draw
	var im: Image = app.companion_window.get_texture().get_image()
	check(im != null and im.save_png(report.get_base_dir().path_join(stage+".png")) == OK, "own viewport saved")

func choose_seed(a: Dictionary, mode: int) -> int:
	for seed_value in range(1,30000):
		if view.fruit:
			var trial := Rules.Fruit.roll({"rng":seed_value},a.repeat_bets,app.model.camp_goals.fruit_jackpot())
			if stage.begins_with("wide-") and int(Rules.TRACK[trial.stop][1]) != 60:
				continue
			if mode == 2 and trial.paid > 300000 and not trial.events.is_empty(): return seed_value
			if mode == 1 and trial.paid > 0 and trial.events.is_empty(): return seed_value
			if mode == 0 and trial.paid == 0 and trial.events.is_empty(): return seed_value
		else:
			var game := Rules.new_game(Rules.REELS,seed_value)
			Rules.reel_outcome(game)
			if Rules.winning_lines(game.grid).size()==mode: return seed_value
	return 0

func open_cabinet(kind: String) -> void:
	stage = kind
	var entry: Button = app.arcade_hub.find_child("Arcade_"+kind,true,false)
	check(entry != null and entry.is_visible_in_tree() and not entry.disabled,"real lobby button")
	entry.pressed.emit()
	await frames(6)
	view = app.desktop_view.get_child(0)
	check(view.get_script() == Cabinet and view.activity().kind == kind and app.arcade_source == "hub","real cabinet")
	view.set_process(false)
	check(view.font_size_bonus == (2 if app.model.state.settings.large_text else 0), "font mode applied")
	check(not view.activity().spun and not app.modal_open,"idle on entry")
	if view.fruit: check(Strip.state_of(view)==Strip.IDLE,"idle dial")

func play(label: String, mode: int, reduced: bool = false) -> void:
	stage = label
	var a: Dictionary = view.activity()
	app.model.state.settings.reduced_motion = reduced
	if view.fruit:
		var bets: Array = Rules.Fruit.EMPTY_BETS.duplicate()
		if mode == 0: bets[1 if label=="wide-empty" else 0] = 100
		else: bets.fill(Rules.FRUIT_BET_MAX if mode==2 or label=="wide-single" else 100)
		a.repeat_bets = bets
		view.reset_result()
		view.refresh()
	var seed_value := choose_seed(a,mode)
	check(seed_value>0,"synthetic deterministic fixture")
	if seed_value<=0: return
	a.rng = seed_value
	var stake: int = Rules.bet_total(a.repeat_bets) if view.fruit else a.stake
	var before: int = app.model.state.profile.coins
	var revision: int = a.round_revision
	check(not view.start_button.disabled,"continue button remains available")
	view.start_button.pressed.emit()
	var paid: int = a.paid
	check(a.round_revision==revision+1 and a.spun, "one round")
	check(app.model.state.profile.coins == before-stake+paid,"actual wallet")
	if not reduced:
		check(view.motion=="spin","started before settlement")
		if view.fruit: check(Strip.state_of(view)==Strip.SPINNING,"previous result cleared")
		else: check(view.reel_shown_payout()==0,"previous payout cleared")
		view.elapsed = view.duration
		view._process(.01)
		if view.fruit and view.fruit_win.active: view.skip_fruit_win()
		elif not view.fruit and view.reel_win.active: view.skip_reel_win()
	view._process(.1)
	view.queue_redraw()
	await frames(2)
	var detail := ""
	if view.fruit:
		check(Strip.state_of(view)==(Strip.AWARD_RESULT if mode==2 else Strip.RESULT),"correct result state")
		check(view.result_visible(a),"retained on cabinet")
		detail = Strip.result_detail(stake,paid-stake)
		if native:
			var amount: Label = view.total_label if mode==2 else view.fruit_win.payout_label
			check(amount.visible and amount.text==Strip.money(paid),"gross amount displayed")
			check(amount.get_theme_font("font").get_string_size(amount.text,HORIZONTAL_ALIGNMENT_LEFT,-1,amount.get_theme_font_size("font_size")).x<=Strip.AMOUNT_RECT.size.x, "amount fits")
	else:
		check(view.reel_shown_payout()==paid and view.reel_lines.size()==mode,"gross amount and line count")
		detail = Cabinet.reel_result_text(paid)
		check(detail == ("获得 %s 金币" % Strip.money(paid,false) if paid else "本轮未获奖励"),"gross phrase")
	check(view.motion.is_empty() and not app.modal_open and view.display_balance()==before-stake+paid,"no additional screen; real balance")
	await capture()
	check(app.model.state.profile.coins==before-stake+paid and a.round_revision==revision+1,"retained state never pays twice")
	rounds[stage] = {"stake":stake,"paid":paid,"balance":app.model.state.profile.coins,"caption":detail,"special":a.special,"lines":0 if view.fruit else mode,"reduced":reduced,"fixture":seed_value}

func leave() -> void:
	app.desktop_view.exit_activity()
	await frames(5)
	check(app.arcade_hub.is_visible_in_tree() and app.model.state.camp.activity.is_empty(),"clean return to hub")

func run() -> void:
	native = DisplayServer.get_name() != "headless"
	var args := OS.get_cmdline_user_args()
	var location := OS.get_user_data_dir().replace("\\","/").to_lower()
	if "--test-user" not in args or not ("/s5_s75_cabinet_settlement_test_" in location or "/tmp/checks/cabinet_settle_" in location) or (native and (OS.get_environment("S6_PRIVATE_DESKTOP").is_empty())):
		quit(2)
		return
	report = args[0]
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(14)
	app.close_modal()
	app.model.state.profile.coins = 1000000
	app.model.state.settings.arcade_scale = 1.0
	app.model.state.settings.large_text = "--large" in args
	app.main_view.get_node("ArcadeMenuButton").pressed.emit()
	await frames()
	check(app.arcade_hub.is_visible_in_tree(),"hub")
	check(app.boss_key.runner.is_empty() and app.typing_input.worker==null, "input bridges off")
	await open_cabinet(Rules.FRUIT)
	await play("fruit-single",1)
	if "--fruit-edges" in args:
		await play("wide-empty",0,true)
		await play("wide-single",1)
		check(rounds["wide-single"].paid==Rules.FRUIT_BET_MAX*60,"large ordinary payout")
	else:
		await play("fruit-empty",0,true)
	await play("fruit-award",2)
	check(view.adjust_bet(0,-1) and Strip.state_of(view)==Strip.IDLE,"valid new bet retires old display")
	await leave()
	if "--fruit-edges" in args:
		check(rounds.size()==4 and not app.save_failure,"four fruit rounds")
	else:
		await open_cabinet(Rules.REELS)
		await play("reel-two",2)
		await play("reel-miss",0)
		await play("reel-short",1,true)
		await play("reel-eight",8)
		await leave()
		check(rounds.size()==7 and not app.save_failure,"all seven rounds")
	if "--edges" in args:
		await open_cabinet(Rules.FRUIT)
		await play("wide-empty",0,true)
		await play("wide-single",1)
		check(rounds["wide-single"].paid==Rules.FRUIT_BET_MAX*60,"large ordinary payout")
		await leave()
	while app.save_thread != null or not app.pending_save.is_empty(): await process_frame
	var saved: Variant = app.store.load_state()
	check(saved is Dictionary and saved.profile.coins == app.model.state.profile.coins,"wallet survives save")
	var f := FileAccess.open(report, FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"native":native,"failures":failures,"rounds":rounds,"large":app.model.state.settings.large_text},"\t"))
	f.close()
	app.audio.stop_all()
	app.queue_free()
	await frames(8)
	print("Cabinet settlement: ",checks, " / ", failures)
	quit(0 if failures.is_empty() else 1)
