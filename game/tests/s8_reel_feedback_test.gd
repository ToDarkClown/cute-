extends SceneTree
## 摇杆老虎机「C+B 融合精修版 + 双线加强」专项（支持无窗口断言 + 真实 companion_window 可见截图与性能基准）。
## 验证：
##   1. 概率分布、派彩倍率与钱包提交零改动；
##   2. 高阈值听牌（普通局 0 延时，4+ 线潜力 1 级听牌，前两列 6 同色 2 级满盘听牌）；
##   3. 五档阶梯落差（T1 轻脆不喧宾夺主；T2 双线赚翻明显加强；T3~T5 摇杆充能发炮 + 中心大金字破档飙升）；
##   4. 左下 8 张迷你线卡实时联动、荣誉保持态、改注清零、跳过/轻量/震动开关/零节点泄漏；
##   5. 可见模式抓取 8 张实机渲染帧 + 短时 8 线满盘性能采样。

const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const ReelWin = preload("res://scripts/garden_guard/s5_slot_win_effect.gd")
const Profile = preload("res://scripts/garden_guard/s5_slot_win_profile.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass

class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var assertions := 0
var failures := PackedStringArray()
var shots: Array = []
var perf: Dictionary = {}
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
	if view.reel_win != null:
		view.reel_win.queue_redraw()
	if view.reel_glass != null:
		view.reel_glass.queue_redraw()
	if view.reel_effects != null:
		view.reel_effects.queue_redraw()
		view.reel_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = app.companion_window.get_texture().get_image()
	if img == null or img.is_empty():
		check(false, "capture " + tag)
		return
	var out_dir := report_path.get_base_dir().path_join("reel_feedback_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var file := out_dir.path_join(tag + ".png")
	check(img.save_png(file) == OK, "saved shot " + tag)
	shots.append(file)

func seed_for_lines(count: int) -> int:
	for candidate in range(1, 100000):
		var g := Slots.new_game(Slots.REELS, candidate)
		Slots.reel_outcome(g)
		if Slots.winning_lines(g.grid).size() == count:
			return candidate
	return 1

func run() -> void:
	report_path = OS.get_cmdline_user_args()[0]
	visible_mode = DisplayServer.get_name() != "headless"
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://reel_feedback_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.switch_mode("pet")
	app.model.state.profile.coins = 62250
	app.model.state.settings.reduced_motion = false
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Slots.REELS):
		check(false, "reel cabinet starts")
		_finish()
		return
	app.apply_mode()
	await frames(10)
	if visible_mode:
		app.companion_window.size = Vector2i(View.CANVAS)
		await frames(6)
		view = app.desktop_view.get_child(0) as Control
	else:
		view = View.new()
		app.root.add_child(view)
		view.setup(app, app.desktop_view)
	view.set_process(false)
	view.set_process_unhandled_key_input(false)
	view.preview_enabled = true
	view.activity().stake = 500
	view.refresh()
	await frames(4)

	check_rules_and_tease_levels()
	await check_spin_tease_and_bounce()
	await check_tier1_snappy()
	await check_tier2_double_boosted()
	await check_tier3_cb_charge_and_hero()
	await check_tier4_six_lines()
	await check_tier5_full_board_and_hold()
	await check_switches_and_zero_leak()
	if visible_mode:
		await check_realtime_perf()
	_finish()

func _finish() -> void:
	var out := FileAccess.open(report_path, FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "shots": shots, "perf": perf}, "\t"))
	out.close()
	print("reel feedback ", assertions, " assertions, ", failures.size(), " failures, shots=", shots.size())
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)

func check_rules_and_tease_levels() -> void:
	check(Slots.reel_distribution() == [7302, 8472, 3036, 648, 150, 48, 24, 0, 3],
		"exact 3^9 payline distribution is completely untouched")
	check(Slots.reel_payout(500, 1) == 250 and Slots.reel_payout(500, 2) == 1250
		and Slots.reel_payout(500, 3) == 2500 and Slots.reel_payout(500, 6) == 20000
		and Slots.reel_payout(500, 8) == 50000,
		"reel payouts remain completely unchanged")
	check(ReelWin.format_multiplier(1) == "×0.5" and ReelWin.format_multiplier(2) == "×2.5"
		and ReelWin.format_multiplier(3) == "×5" and ReelWin.format_multiplier(4) == "×12"
		and ReelWin.format_multiplier(6) == "×40" and ReelWin.format_multiplier(8) == "×100",
		"multiplier badges format cleanly across all winning line counts")
	# High-threshold tease rules
	check(View.reel_tease_level([0, 1, 2,  2, 1, 0,  1, 0, 2]) == 0, "miss board has no tease")
	check(View.reel_tease_level([1, 1, 1,  0, 2, 0,  2, 0, 2]) == 0, "ordinary 1-line board has no tease")
	check(View.reel_tease_level([0, 0, 0,  2, 0, 1,  1, 0, 2]) == 0, "ordinary 2-line board has no tease")
	check(View.reel_tease_level([2, 2, 2,  2, 2, 0,  2, 0, 2]) == 1, "4-line high-potential board triggers tier-1 tease")
	check(View.reel_tease_level([0, 0, 1,  0, 0, 2,  0, 0, 1]) == 2, "6-same col0+col1 triggers tier-2 full-board tease even on near-miss")
	check(View.reel_tease_level([0, 0, 0,  0, 0, 0,  0, 0, 0]) == 2, "full board triggers tier-2 tease")

func check_spin_tease_and_bounce() -> void:
	var a: Dictionary = view.activity()
	var before: int = app.model.state.profile.coins
	# 1. Ordinary 1-line spin: zero extra tease duration!
	a.rng = seed_for_lines(1)
	view.start()
	check(view.motion == "spin" and view.reel_tease == 0 and is_equal_approx(view.duration, View.REEL_SPIN_TIME),
		"1-line spin keeps standard 1.65s duration without tease delay")
	check(app.model.state.profile.coins == before - 500 + 250, "wallet commits exactly once on start")
	view.elapsed = view.duration
	view.finish_motion()
	view.skip_reel_win()
	for child in app.resource_badges.get_children():
		child.free()

	# 2. Full-board spin: triggers tier-2 tease on col 2!
	a.rng = seed_for_lines(8)
	view.start()
	check(view.motion == "spin" and view.reel_tease == 2 and view.duration > View.REEL_SPIN_TIME + .50,
		"full-board spin activates tier-2 tease extension")
	# Advance past col 1 stop into active tease window
	view.elapsed = 1.48
	view._process(.02)
	check(view.stops_played == 2 and view.reel_is_teasing(), "col 2 enters live tease after col 1 stops")
	view.refresh()
	await snap("01_tease_full_board")
	view.elapsed = view.duration
	view.finish_motion()
	view.skip_reel_win()
	for child in app.resource_badges.get_children():
		child.free()

func check_tier1_snappy() -> void:
	var grid := [1, 1, 1,  0, 2, 0,  2, 0, 2]
	var lines := Slots.winning_lines(grid)
	check(lines.size() == 1, "tier-1 fixture has 1 line")
	view.preview_grid = grid
	view.preview_lines = lines
	view.preview_paid = 250
	view.build_reel_hold(lines, 250)
	view.reel_win.play(lines, 250, 500, false, true, grid)
	var fx: Control = view.reel_win
	check(fx.active and fx.tier == 1 and not fx.hero_active and fx.coin_traits.size() == 10
		and fx.confetti_kin.is_empty() and int(fx.profile.rays) == 0,
		"tier-1 keeps 10 tidy coins, 0 confetti, 0 rays, and no center hero banner")
	fx.advance(fx.burst + .12)
	view.refresh()
	check(fx.shake_offset().is_equal_approx(Vector2.ZERO), "tier-1 never shakes the cabinet")
	check(fx.lit_line_indices.size() == 1, "tier-1 lights exactly 1 payline mini-card")
	await snap("02_tier1_small_1line")
	view.skip_reel_win()

func check_tier2_double_boosted() -> void:
	var grid := [0, 0, 0,  2, 0, 1,  1, 0, 2]
	var lines := Slots.winning_lines(grid)
	check(lines.size() == 2, "tier-2 fixture has 2 lines")
	view.preview_grid = grid
	view.preview_lines = lines
	view.preview_paid = 1250
	view.build_reel_hold(lines, 1250)
	view.reel_win.play(lines, 1250, 500, false, true, grid)
	var fx: Control = view.reel_win
	check(fx.active and fx.tier == 2 and not fx.hero_active and fx.coin_traits.size() == 26
		and fx.confetti_kin.size() == 14 and int(fx.profile.rays) == 6,
		"boosted tier-2 launches 26 coins, 14 light confetti, 6 soft rays, and keeps center clear")
	fx.advance(fx.burst + .12)
	view.refresh()
	check(fx.combo_count == 2 and fx.lit_line_indices.size() == 2 and fx.shake_offset().length() > .05,
		"boosted tier-2 reaches COMBO x2, lights 2 payline cards, and delivers crisp micro-shake")
	await snap("03_tier2_double_2lines_boosted")
	view.skip_reel_win()

func check_tier3_cb_charge_and_hero() -> void:
	var grid := [1, 1, 1,  0, 1, 2,  1, 1, 0]
	var lines := Slots.winning_lines(grid)
	check(lines.size() == 3, "tier-3 fixture has 3 lines")
	view.preview_grid = grid
	view.preview_lines = lines
	view.preview_paid = 2500
	view.build_reel_hold(lines, 2500)
	view.reel_win.play(lines, 2500, 500, false, true, grid)
	var fx: Control = view.reel_win
	check(fx.active and fx.tier == 3 and fx.hero_active, "tier-3 enables C+B hero money plaque")
	# Mid-lines: charging arcs into red lever knob!
	fx.advance(fx.resonance - .08)
	view.refresh()
	check(fx.lever_charge > .5 and fx.arcs.size() >= 2 and fx.floaters.size() >= 2,
		"tier-3 lines charge the red lever knob with electric arcs and per-line floaters")
	await snap("04_tier3_lines_lever_charge")
	# Post-impact: center big money plaque rolling up!
	fx.advance(fx.burst + .45 - fx.time)
	view.refresh()
	check(fx.orb_hit and fx.hero_shown_amount > 0 and fx.shown_amount() == 2500 and fx.lit_line_indices.size() == 3,
		"tier-3 orb impact reveals center rolling payout and lights 3 payline cards")
	view.skip_reel_win()

func check_tier4_six_lines() -> void:
	var grid := [1, 1, 1,  1, 1, 0,  1, 1, 1]
	var lines := Slots.winning_lines(grid)
	check(lines.size() == 6, "tier-4 fixture has 6 lines")
	view.preview_grid = grid
	view.preview_lines = lines
	view.preview_paid = 20000
	view.build_reel_hold(lines, 20000)
	view.reel_win.play(lines, 20000, 500, false, true, grid)
	var fx: Control = view.reel_win
	check(fx.active and fx.tier == 4 and fx.hero_active and fx.win_symbol == 1,
		"6-line super win targets tier 4 and tracks winning mascot symbol")
	fx.advance(fx.burst + .70)
	view.refresh()
	check(fx.tier_reached >= 2 and fx.hero_shown_amount > 10000 and fx.lit_line_indices.size() == 6,
		"6-line super win climbs through tier-ups and lights 6 payline cards")
	await snap("08_tier4_six_lines_climax")
	view.skip_reel_win()

func check_tier5_full_board_and_hold() -> void:
	var grid := [0, 0, 0,  0, 0, 0,  0, 0, 0]
	var lines := Slots.winning_lines(grid)
	check(lines.size() == 8, "tier-5 fixture has 8 lines")
	view.preview_grid = grid
	view.preview_lines = lines
	view.preview_paid = 50000
	view.build_reel_hold(lines, 50000)
	view.reel_win.play(lines, 50000, 500, false, true, grid)
	var fx: Control = view.reel_win
	check(fx.active and fx.full_board and fx.tier == 5 and fx.coin_traits.size() == 64
		and fx.star_times.size() == 80 and fx.confetti_kin.size() == 84 and fx.get_child_count() == 5,
		"full board keeps 64 coins, 80 stars, 84 confetti, and fixed 5 children")
	# Mid-orb flight from red lever ball to board center!
	fx.advance(fx.resonance + .11)
	view.refresh()
	check(fx.orb_launched and not fx.orb_hit and fx.lever_recoil() > .2,
		"full board launches blazing x100 orb from lever knob with recoil")
	await snap("05_tier5_orb_launch")
	# Peak hero climax after orb impact + tier-ups!
	fx.advance(fx.burst + .75 - fx.time)
	view.refresh()
	check(fx.orb_hit and fx.tier_reached >= 2 and fx.shake_offset().length() > .05,
		"full board triggers heavy center money climax and tier-up hits")
	await snap("06_tier5_hero_money_climax")
	# Advance to natural end -> honor hold!
	fx.advance(fx.total - fx.time + .02)
	view.refresh()
	check(not fx.active and view.reel_hold_live() and view.reel_hold_tier == 5
		and view.reel_hold_line_indices.size() == 8 and view.reel_hold_mult == "×100",
		"full board transitions smoothly into honor hold with all 8 payline cards lit")
	await snap("07_tier5_settled_honor_hold")
	# Adjusting stake clears honor hold immediately!
	var old_stake := int(view.activity().stake)
	check(view.adjust_stake(1) and not view.reel_hold_live(), "adjusting stake clears honor hold")
	view.activity().stake = old_stake
	view.skip_reel_win()

func check_switches_and_zero_leak() -> void:
	var fx: Control = view.reel_win
	var wallet: int = app.model.state.profile.coins
	# Light effects & shake off
	view.toggle_effects()
	view.toggle_shake()
	view.preview_reel_win(8)
	fx.advance(fx.burst + .10)
	check(fx.coin_traits.size() == 32 and fx.star_times.size() == 40 and fx.confetti_kin.size() == 42
		and fx.shake_offset().is_equal_approx(Vector2.ZERO),
		"light mode halves coins/stars/confetti and shake-off zeroes cabinet shake")
	view.skip_reel_win()
	view.toggle_effects()
	view.toggle_shake()

	# Repeated rapid restarts leak zero nodes and never touch wallet
	for i in range(16):
		view.preview_reel_win(i % 8 + 1)
		fx.advance(.25)
		view.skip_reel_win()
	check(fx.get_child_count() == 5 and app.model.state.profile.coins == wallet,
		"repeated restarts retain fixed 5 nodes and never touch wallet")

	# Zero-line miss never triggers win effect or hold
	view.preview_reel_win(0)
	check(not fx.active and not view.reel_hold_live(), "0-line miss never launches celebration or hold")

func check_realtime_perf() -> void:
	view.set_process(true)
	view.preview_reel_win(8)
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var prev := start
	var samples := PackedFloat64Array()
	while view.reel_win.active and Time.get_ticks_usec() - start < 3800000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append(float(now - prev) / 1000.0)
		prev = now
	samples.sort()
	if not samples.is_empty():
		var p95 := samples[int(float(samples.size() - 1) * .95)]
		var fps := float(samples.size()) * 1000000.0 / maxf(1.0, float(prev - start))
		perf = {"frames": samples.size(), "fps": fps, "p95_ms": p95, "max_ms": samples[-1]}
		check(p95 < 33.3, "full-board climax stays smoothly above 30 FPS (p95=%.2fms)" % p95)
	view.set_process(false)
	view.skip_reel_win()
