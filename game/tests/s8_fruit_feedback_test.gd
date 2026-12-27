extends SceneTree
## 方案 A 水果机中奖正反馈专项（支持无窗口断言 + 真实 companion_window 可见截图取证）。
## 验证：
##   1. 中央铭牌彻底移除「投入/净赚/净亏」算账小字，Lv.3~5 大奖展示纯正向荣誉签；
##   2. 全部 22 种奖项收尾庆祝时长完整，不再在 0.65s 被截断；
##   3. 按「奖项级别 + 倍率 + 真实派彩」分级，高倍与特殊大奖均有震动/光芒/金币喷泉/礼花；
##   4. 双倍派奖 / 大满贯 ×2 砸印顿帧与翻倍数值完整运行，随时可跳过、不改钱包与概率；
##   5. 零派彩绝不触发假庆祝，反复播放无节点泄漏。

const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Dial = preload("res://scripts/garden_guard/s5_slot_panel.gd")
const FruitWin = preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass

class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var assertions := 0
var failures := PackedStringArray()
var shots: Array = []
var app: Node
var view: Control
var report_path := ""
var visible_mode := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func snap(tag: String) -> void:
	if not visible_mode:
		return
	view.queue_redraw()
	if view.fruit_win != null:
		view.fruit_win.queue_redraw()
	await frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = app.companion_window.get_texture().get_image()
	if img == null or img.is_empty():
		check(false, "capture " + tag)
		return
	var out_dir := report_path.get_base_dir().path_join("fruit_feedback_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var file := out_dir.path_join(tag + ".png")
	check(img.save_png(file) == OK, "saved shot " + tag)
	shots.append(file)

func run() -> void:
	report_path = OS.get_cmdline_user_args()[0]
	visible_mode = DisplayServer.get_name() != "headless"
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://fruit_feedback_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.switch_mode("pet")
	app.model.state.profile.coins = 40000
	app.model.state.settings.reduced_motion = false
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Slots.FRUIT):
		check(false, "fruit cabinet starts")
		_finish()
		return
	app.apply_mode()
	await frames(10)
	if visible_mode:
		app.companion_window.size = Vector2i(View.FRUIT_CANVAS)
		await frames(6)
		view = app.desktop_view.get_child(0) as Control
	else:
		view = View.new()
		app.root.add_child(view)
		view.setup(app, app.desktop_view)
	view.set_process(false)
	view.set_process_unhandled_key_input(false)
	view.preview_enabled = true
	await frames(4)

	check_close_durations_and_badges()
	check_grade_tiers()
	await check_ordinary_small_win()
	await check_high_single_win()
	await check_double_slam_and_grand_slam()
	await check_jackpot_cascade()
	await check_zero_payout_and_reduced_motion()
	_finish()

func _finish() -> void:
	var out := FileAccess.open(report_path, FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "shots": shots}, "\t"))
	out.close()
	print("fruit feedback ", assertions, " assertions, ", failures.size(), " failures, shots=", shots.size())
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)

func check_close_durations_and_badges() -> void:
	for id in Slots.Fruit.config.awards:
		var meta: Dictionary = Slots.Fruit.config.awards[id]
		var lv := int(meta.level)
		var span := Dial.close_time(id)
		check(span >= 1.0, id + " close duration is never truncated to 0.65s")
		if lv >= 5:
			check(span >= 2.5, id + " Lv.5 keeps full grand celebration span")
		elif lv == 4:
			check(span >= 2.3, id + " Lv.4 keeps compound celebration span")
		elif lv == 3:
			check(span >= 2.0, id + " Lv.3 keeps central plate celebration span")
	var grand := {"special": "grand_slam", "paid": 52000}
	var badge_grand := Dial.honor_badge(grand)
	check(badge_grand == "★ 大满贯 ×2 ★" and not badge_grand.contains("投入") and not badge_grand.contains("亏"),
		"grand slam uses pure positive honor badge")
	check(Dial.honor_badge({"special": "jackpot", "paid": 5000}) == "★ 幸运彩金 ★",
		"jackpot uses pure positive honor badge")
	check(Dial.honor_badge({"special": "small_triple", "paid": 4500}).is_empty(),
		"Lv.2 award keeps clean bottom without badge")
	check(Dial.honor_badge({"special": "grand_slam", "paid": 0}).is_empty(),
		"zero-payout special gets no honor badge")

func check_grade_tiers() -> void:
	var full_bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	full_bets.fill(100)
	var small_bet := [0, 100, 0, 0, 0, 0, 0, 0]
	var jp := Slots.Fruit.preview("jackpot", small_bet, 1, 9, [], 500)
	var jp_round := Slots.new_game(Slots.FRUIT, 1)
	Slots.apply_fruit_result(jp_round, jp)
	check(FruitWin.grade(jp_round) == 4, "jackpot celebrates at grade 4 even on a 500 pool")

	var lt := Slots.Fruit.preview("large_triple", full_bets, 1, 9)
	var lt_round := Slots.new_game(Slots.FRUIT, 1)
	Slots.apply_fruit_result(lt_round, lt)
	check(FruitWin.grade(lt_round) >= 3, "large triple celebrates at grade 3+")

	var gs := Slots.Fruit.preview("grand_slam", full_bets, 1, 9)
	var gs_round := Slots.new_game(Slots.FRUIT, 1)
	Slots.apply_fruit_result(gs_round, gs)
	check(FruitWin.grade(gs_round) == 4, "grand slam celebrates at grade 4")

	var s5 := Slots.Fruit.preview("", full_bets, 1, 5)
	var s5_round := Slots.new_game(Slots.FRUIT, 1)
	Slots.apply_fruit_result(s5_round, s5)
	check(FruitWin.grade(s5_round) == 1, "5x small win stays snappy at grade 1")

	var s40 := Slots.Fruit.preview("", full_bets, 1, 15)
	var s40_round := Slots.new_game(Slots.FRUIT, 1)
	Slots.apply_fruit_result(s40_round, s40)
	check(FruitWin.grade(s40_round) == 3, "40x high-multiplier single cell reaches grade 3")

func make_round(id: String, stop: int, bets: Array, pool: int = 5000) -> Dictionary:
	var snap_data := Slots.Fruit.preview(id, bets, 1, stop, [], pool)
	var a := Slots.new_game(Slots.FRUIT, 1)
	a.round_revision = 1
	a.spun = true
	Slots.apply_fruit_result(a, snap_data)
	return a

func check_ordinary_small_win() -> void:
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	bets.fill(100)
	var a := make_round("", 5, bets)
	view.fruit_preview = a
	view.motion = "spin"
	view.elapsed = 0.0
	view.begin_fruit_round(a)
	view.elapsed = view.duration
	view._process(.01)
	check(view.fruit_win.active and view.fruit_win.level == 1, "5x win plays snappy tier-1 effect")
	check(view.fruit_win.coin_kin.size() == 12, "tier-1 launches 12 tidy gold coins")
	check(view.fruit_win.confetti_kin.is_empty(), "tier-1 keeps zero confetti so big wins stay distinct")
	check(int(FruitWin.LEVELS[1].rays) == 0, "tier-1 keeps zero sunburst rays")
	check(view.fruit_win.shake_offset().is_equal_approx(Vector2.ZERO), "tier-1 never shakes the cabinet")
	# 命中格金豆与轻星芒瞬间
	view._process(.13)
	await snap("01a_small_win_500_spark")
	# 滚数与金币轻弧飞入钱包瞬间（确认 T1 不再空屏，而是真实滚数 + 轻扫光 + 12 枚金币）
	view._process(.35)
	check(view.fruit_win.active and view.fruit_win.gleam_position() > -50.0,
		"tier-1 sweeps a gentle gold gleam across the rolling payout")
	await snap("01b_small_win_500_coins")
	for i in range(15):
		if not view.fruit_win.active:
			break
		view._process(.08)
	check(not view.fruit_win.active and Dial.state_of(view) == Dial.RESULT, "small win settles cleanly")
	await snap("01_small_win_500_no_footer")
	view.skip_fruit_win()

func check_high_single_win() -> void:
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	bets.fill(100)
	var a := make_round("", 15, bets) # 萝卜猫 ×40 -> +4,000
	view.fruit_preview = a
	view.motion = "spin"
	view.elapsed = 0.0
	view.begin_fruit_round(a)
	view.elapsed = view.duration
	view._process(.01)
	check(view.fruit_win.active and view.fruit_win.level == 3, "40x cat reaches tier 3")
	view._process(.55)
	check(view.fruit_win.shake_offset().length() > .1, "high single win triggers cabinet shake on climax")
	check(view.fruit_win.coin_kin.size() >= 40 and view.fruit_win.confetti_kin.size() >= 40,
		"tier-3 climax launches abundant coin fountain and confetti")
	await snap("02_high_single_x40_climax")
	view.skip_fruit_win()

func check_double_slam_and_grand_slam() -> void:
	var before_children := view.get_child_count()
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	bets.fill(100)
	var a := make_round("grand_slam", 9, bets)
	view.fruit_preview = a
	view.motion = "spin"
	view.elapsed = 0.0
	view.begin_fruit_round(a)
	# Mid-hits capture (right after ×120 center chicken cell lands!)
	view.elapsed = view.award_times[0].z + .09
	view._process(.01)
	check(view.director.hit_shake().length() > .1, "landing on x120 chicken produces impact shake")
	await snap("03_grand_slam_x120_hit_burst")

	# Move to climax start -> ×2 slam seal dropping
	view.elapsed = view.duration
	view._process(.01)
	check(view.fruit_win.active and view.fruit_win.is_double_slam and not view.fruit_win.double_slammed,
		"grand slam enters x2 slam windup")
	check(view.fruit_win.displayed_special_total(a) == int(a.paid) / 2,
		"displays base payout right before x2 slam")
	view._process(.18)
	await snap("04_grand_slam_x2_slam_drop")

	# Cross SLAM_AT -> hit-stop + slammed + full payout + heavy shake!
	view._process(.14)
	check(view.fruit_win.double_slammed and view.fruit_win.hit_stop_left > 0.0,
		"x2 seal impacts with micro hit-stop")
	check(view.fruit_win.displayed_special_total(a) == int(a.paid),
		"displayed total doubles instantly on impact")
	# Advance past hit-stop into peak carnival explosion
	view._process(.10)
	view._process(.24)
	check(view.fruit_win.shake_offset().length() > .2, "grand slam shakes the cabinet")
	check(view.fruit_win.coin_kin.size() >= 70 and view.fruit_win.confetti_kin.size() >= 70,
		"grand slam launches full tier-4 coin and confetti storm")
	await snap("05_grand_slam_carnival_climax")

	# Settle cleanly into hold
	for i in range(35):
		if not view.fruit_win.active:
			break
		view._process(.10)
	check(not view.fruit_win.active and view.hold_live(), "grand slam settles smoothly into hold")
	await snap("06_grand_slam_settled_hold")
	view.skip_fruit_win()
	check(view.get_child_count() == before_children, "no nodes leaked after full grand slam cycle")

func check_jackpot_cascade() -> void:
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	bets.fill(100)
	var a := make_round("jackpot", 9, bets, 5000)
	view.fruit_preview = a
	view.motion = "spin"
	view.elapsed = 0.0
	view.begin_fruit_round(a)
	view.elapsed = view.awards_at + 1.1
	view._process(.01)
	await snap("07_jackpot_gold_waterfall")
	view.elapsed = view.duration
	view._process(.01)
	check(view.fruit_win.active and view.fruit_win.is_jackpot and view.fruit_win.level == 4,
		"jackpot enters full tier-4 climax without 0.65s truncation")
	view._process(.75)
	check(view.fruit_win.active, "jackpot celebration is still vibrantly active past 0.75s")
	await snap("08_jackpot_climax_burst")
	view.skip_fruit_win()

func check_zero_payout_and_reduced_motion() -> void:
	var a := make_round("large_triple", 9, Slots.Fruit.EMPTY_BETS.duplicate())
	view.fruit_preview = a
	view.motion = "spin"
	view.elapsed = 0.0
	view.begin_fruit_round(a)
	view.elapsed = view.duration
	view._process(.01)
	check(not view.fruit_win.active and view.fruit_grade == 0,
		"zero-payout special never launches fake celebration")
	view.skip_fruit_win()

	# Reduced motion skips shake & active climax cleanly
	app.model.state.settings.reduced_motion = true
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	bets.fill(100)
	var gs := make_round("grand_slam", 9, bets)
	view.fruit_preview = gs
	view.motion = "spin"
	view.elapsed = 0.0
	view.begin_fruit_round(gs)
	view.finish_motion()
	check(not view.fruit_win.active, "reduced motion skips coin/flash climax cleanly")
	app.model.state.settings.reduced_motion = false
	view.skip_fruit_win()
