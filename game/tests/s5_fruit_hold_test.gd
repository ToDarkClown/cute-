extends SceneTree
## V4.1 专项：开奖结果持续保持状态。
##
## 验证的是「演出结束之后机台还在显示什么、什么时候才允许清掉」：
## 灯、铭牌、金额、奖项名一直留到下一局或有效改注；一次性演出不重播、
## 钱包不重复结算、跳过与预览都能正确回到真实结果。
##
## 只读已提交的快照，不重新开奖、不改概率、不写任何正式存档。
## Run: godot --path game --headless --script res://tests/s5_fruit_hold_test.gd -- <report.json>

const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Dial = preload("res://scripts/garden_guard/s5_slot_panel.gd")
const FruitWin = preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")
const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")

var assertions := 0
var failures := PackedStringArray()
var app: Node
var view: Control
var pool := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

func run() -> void:
	pool = int(Slots.Fruit.config.jackpot.seed)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_hold_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.main_view.hide()
	app.model.state.mode = "pet"
	app.model.state.profile.coins = 900000
	app.model.state.settings.reduced_motion = false
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Slots.FRUIT):
		check(false, "fruit cabinet starts")
		_finish()
		return
	view = View.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.set_process_unhandled_key_input(false)
	await frames(4)
	await normal_round()
	await unpaid_stop()
	await lucky_lamp_round()
	await lucky_lamp_miss_cue()
	await alternating_awards()
	await multi_cell_round()
	await big_win_round()
	await zero_payout_round()
	await clearing_rules()
	await overlay_and_preview()
	await every_award_has_a_loop()
	await skip_and_reentry()
	await no_repeat_and_no_settle()
	_finish()

func _finish() -> void:
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures}))
	output.close()
	print("fruit hold ", assertions, " assertions, ", failures.size(), " failures")
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)

func every_award_has_a_loop() -> void:
	for id in Slots.Fruit.config.awards:
		check(view.preview_award(id), id + " preview starts")
		view.elapsed = view.duration
		view._process(.01)
		await settle()
		hold_seconds(30.0)
		check(view.hold_live() and view.hold.kind == id, id + " persists after preview")
		for parity in [0, 1]:
			view.hold_age = View.HOLD_BULB_PERIOD * .5 * parity
			for lamp in range(Slots.TRACK.size()):
				check(is_equal_approx(view.hold_bulb_power(lamp), 1.0 if lamp % 2 == parity else 0.0),
					id + " alternating lamp %d in phase %d" % [lamp, parity])
		view.start()
		check(view.fruit_preview.is_empty(), id + " exits on start")


# ---------------------------------------------------------------- 驱动

func bets_for(values: Dictionary) -> Array:
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	for actor in values:
		bets[int(actor)] = int(values[actor])
	return bets

## 真实掷局：改注 → 找种子 → 走正式提交路径 → 起跑。钱包照常扣款与入账。
func spin(seed_value: int, bets: Array) -> bool:
	view.skip_fruit_win()
	await frames(1)
	var a: Dictionary = view.activity()
	a.repeat_bets = bets.duplicate()
	a.rng = seed_value
	view.start()
	if view.motion != "spin":
		return false
	return true

## 把这一局直接推到结束，并让收尾庆祝完整播完（不跳时间，走真实 advance）。
func settle(steps: int = 40) -> void:
	view.elapsed = view.duration
	view._process(0.01)
	for i in range(steps):
		if not view.fruit_win.active:
			break
		view._process(.12)
	await frames(1)

func hold_seconds(seconds: float) -> void:
	var step := .25
	var count := int(ceil(seconds / step))
	for i in range(count):
		view._process(step)

func seed_for(predicate: Callable) -> int:
	for candidate in range(1, 60000):
		var result := Slots.Fruit.roll({"rng": candidate}, bets_for({0: 100}), pool)
		if predicate.call(result):
			return candidate
	return 0

func any_cell(round: Dictionary) -> Array:
	var cells: Array = []
	for entry in round.events:
		for cell in entry.cells:
			cells.append(int(cell.cell))
	return cells

# ---------------------------------------------------------------- 普通开奖

## 普通停灯：停灯格与中央结果一直留到下一局。
func normal_round() -> void:
	var bets := bets_for({0: 100})
	var seed_value := seed_for(func(result): return result.events.is_empty() and int(result.paid) > 0)
	check(seed_value > 0, "a plain paying stop exists")
	if seed_value == 0:
		return
	check(await spin(seed_value, bets), "plain round starts")
	var a: Dictionary = view.activity()
	check(a.special.is_empty(), "the plain round carries no special award")
	await settle()
	check(view.hold_live(), "the plain result stays on the cabinet")
	check(view.hold.cells.is_empty(), "a plain stop lights no extra award cells")
	check(Dial.state_of(view) == Dial.RESULT, "the centre screen keeps the settled result")
	check(int(view.hold.paid) == int(a.paid), "the held result is the committed payout")
	# 停灯格：暖金背光 + 灯珠，30 秒后仍然亮着。
	var stop: int = int(a.stop)
	var before: Dictionary = view.hold_light(stop)
	hold_seconds(30.0)
	var after: Dictionary = view.hold_light(stop)
	check(before.is_empty() and after.is_empty(), "the stop lamp is not an award cell")
	check(view.result_visible(a), "the stop lamp stays part of the visible result")
	check(view.marked_lamp(stop), "a paid ordinary stop gets a permanent frame")
	check(view.highlight() == stop, "the stop lamp stays the highlighted lamp")
	var original_age: float = view.hold_age
	view.hold_age = 0.0
	var bright: float = view.hold_bulb_power(stop)
	view.hold_age = View.HOLD_BULB_PERIOD * .5
	check(absf(bright - view.hold_bulb_power(stop)) > .5, "an ordinary win keeps pulsing after settlement")
	view.hold_age = original_age
	check(Dial.state_of(view) == Dial.RESULT and int(view.hold.paid) == int(a.paid),
		"30 s later the plain result is still there")

func unpaid_stop() -> void:
	var seed_value := seed_for(func(result): return result.events.is_empty() and int(result.paid) == 0)
	check(seed_value > 0, "a plain unpaid stop exists")
	if seed_value == 0:
		return
	check(await spin(seed_value, bets_for({0: 100})), "unpaid round starts")
	await settle()
	var stop := int(view.activity().stop)
	check(view.hold.paid == 0 and view.hold.kind.is_empty(), "ordinary stop pays zero")
	hold_seconds(30.0)
	for lamp in range(Slots.TRACK.size()):
		check(view.marked_lamp(lamp) == (lamp == stop), "only the drawn lamp stays marked %d" % lamp)
	view.hold_age = View.HOLD_BULB_PERIOD * .5
	check(is_equal_approx(view.hold_bulb_power(stop), 1.0), "unpaid stop stays lit even at the pulse minimum")
	check(view.change_wager(1, 1) and view.marked_lamp(stop), "betting keeps an unpaid stop visible")
	check(is_zero_approx(view.hold_bulb_power(stop)), "betting turns the small bulb off")

# ---------------------------------------------------------------- 幸运送灯

## 幸运送灯：命中格持续亮灯，24 颗灯珠奇偶交替，不重播跑灯音效。
func lucky_lamp_round() -> void:
	var bets := bets_for({0: 1000, 1: 500, 2: 100, 3: 100})
	var seed_value := seed_for_cells("lucky_lamp", bets)
	check(seed_value > 0, "a lucky-lamp stop exists")
	if seed_value == 0:
		return
	check(await spin(seed_value, bets), "lucky lamp round starts")
	var a: Dictionary = view.activity()
	check(a.special == "lucky_lamp", "the round really is a lucky lamp")
	await settle()
	check(view.hold_live(), "the lucky lamp keeps its result")
	var cells: Array = view.hold.cells.keys()
	check(cells.size() == 1, "a lucky lamp holds exactly one award cell")
	var lamp: int = int(cells[0])
	var light: Dictionary = view.hold_light(lamp)
	check(not light.is_empty() and float(light.glow) > .7, "the awarded lamp keeps its internal backlight")
	hold_seconds(15.0)
	var later: Dictionary = view.hold_light(lamp)
	check(not later.is_empty() and float(later.glow) > .7, "15 s later the awarded lamp is still lit")
	view.hold_age = 0.0
	var lit := 0
	for index in range(Slots.TRACK.size()):
		if view.hold_bulb_power(index) > 0.0:
			lit += 1
	check(lit == 12, "half of the ring lights at a time")
	check(view.hold_light(int(a.stop + 3) % Slots.TRACK.size()).is_empty(),
		"a lamp that was not awarded gets no internal backlight")
	check(not view.fruit_phase.playing and not view.fruit_voice.playing,
		"the held result never replays the chase or the announcement")

func seed_for_cells(id: String, bets: Array) -> int:
	for candidate in range(1, 60000):
		var result := Slots.Fruit.roll({"rng": candidate}, bets, pool)
		if result.events.size() == 1 and str(result.events[0].id) == id and int(result.paid) > 0:
			return candidate
	return 0

func lucky_lamp_miss_cue() -> void:
	var bets := bets_for({0: 100})
	var seed_value := seed_for(func(result):
		return result.events.size() == 1 and result.events[0].id == "lucky_lamp" and int(result.paid) == 0)
	var started := seed_value > 0 and await spin(seed_value, bets)
	check(started, "a zero-payout lucky lamp starts")
	if not started:
		return
	var landing: float = view.award_times[0].z
	check(view.fruit_events.any(func(cue):
		return is_equal_approx(cue[0], landing) and cue[1] == Sounds.FRUIT_AWARDS[0][2]),
		"zero-payout lucky lamp plays the regular impact on landing")
	await settle()

func alternating_awards() -> void:
	var bets := bets_for({0: 100, 1: 100, 2: 100, 3: 100, 4: 100, 5: 100, 6: 100, 7: 100})
	for id in ["small_four", "small_slam"]:
		var seed_value := seed_for_cells(id, bets)
		var started := seed_value > 0 and await spin(seed_value, bets)
		check(started, id + " starts")
		if not started:
			continue
		view.elapsed = view.duration
		view._process(.01)
		check(view.fruit_win.active and view.hold_bulb_power(0) > .9,
			id + " starts flashing while the payout fanfare plays")
		await settle()
		hold_seconds(20.0)
		check(view.hold_live(), id + " keeps celebrating after the fanfare")
		view.hold_age = 0.0
		for index in range(Slots.TRACK.size()):
			check(is_equal_approx(view.hold_bulb_power(index), 1.0 if index % 2 == 0 else 0.0),
				id + " lights even bulbs at %d" % index)
		view.hold_age = View.HOLD_BULB_PERIOD * .5
		for index in range(Slots.TRACK.size()):
			check(is_equal_approx(view.hold_bulb_power(index), 0.0 if index % 2 == 0 else 1.0),
				id + " lights odd bulbs at %d" % index)
		view.reset_result()
		check(is_zero_approx(view.hold_bulb_power(0)), id + " stops flashing when the result clears")

# ---------------------------------------------------------------- 多格派奖

## 多格奖励：每一格都保持自己的奖项色，铭牌只亮真实命中的那几枚。
func multi_cell_round() -> void:
	var bets := bets_for({0: 1000, 1: 500, 2: 100, 3: 100})
	var seed_value := seed_for_cells("nine_lotus", bets)
	check(seed_value > 0, "a nine-lotus stop exists")
	if seed_value == 0:
		return
	check(await spin(seed_value, bets), "nine lotus round starts")
	var a: Dictionary = view.activity()
	await settle()
	check(view.hold_live(), "the nine lotus result stays")
	var cells: Array = view.hold.cells.keys()
	check(cells.size() == 9, "all nine awarded cells are held")
	var steady := true
	var tinted := true
	var tint: Color = view.hold_light(int(cells[0])).tint
	for lamp in cells:
		var light: Dictionary = view.hold_light(int(lamp))
		steady = steady and not light.is_empty() and float(light.glow) > .7
		tinted = tinted and (light.tint as Color) == tint
	check(steady, "every awarded cell keeps a steady backlight")
	check(tinted, "all cells of one award share its colour")
	hold_seconds(20.0)
	var still := 0
	for lamp in cells:
		if not view.hold_light(int(lamp)).is_empty():
			still += 1
	check(still == cells.size(), "20 s later every awarded cell is still lit")
	view.hold_age = 0.0
	var early: float = view.hold_bulb_power(cells[1])
	view.hold_age = View.HOLD_BULB_PERIOD * .5
	check(absf(early - view.hold_bulb_power(cells[1])) > .25, "multi-cell award bulbs still cycle after their one-shot show")
	check(view.director.empty() == false or view.motion.is_empty(),
		"the held result is not a running show")
	check(Dial.lit_strength(view, a, "nine_lotus") > .7, "the real plate stays lit")
	check(Dial.lit_strength(view, a, "grand_slam") < .01, "a plate that did not win stays dark")
	check(int(view.hold.paid) == int(a.paid) and Dial.state_of(view) == Dial.AWARD_RESULT,
		"the held result keeps the real amount and the award layout")

# ---------------------------------------------------------------- 大奖庆祝

## 一次性庆祝结束后只留低强度持续灯光：不重飞金币、不重播音乐。
func big_win_round() -> void:
	var bets := bets_for({0: 1000, 1: 500, 2: 100, 3: 100})
	var seed_value := seed_for_cells("grand_slam", bets)
	check(seed_value > 0, "a grand-slam stop exists")
	if seed_value == 0:
		return
	check(await spin(seed_value, bets), "grand slam round starts")
	var a: Dictionary = view.activity()
	await settle()
	check(int(a.paid) > 0 and FruitWin.grade(a) >= 3, "the sample pays enough to celebrate")
	check(view.celebration_age >= 0.0, "the one-shot celebration ran")
	var length: float = view.celebration_length()
	hold_seconds(length + 2.0)
	check(view.hold_live(), "the grand slam result stays after the celebration")
	check(view.celebration_age >= length, "the one-shot celebration has ended")
	check(view.celebration_rim.visible, "the frame keeps a slow rim flow")
	var strength: float = view.celebration_strength()
	check(strength > .05 and strength < .45, "the rim flow drops to a low intensity (%.2f)" % strength)
	check(not view.fruit_win.active, "the coin flight never restarts")
	check(not view.fruit_fanfare.playing and not view.fruit_voice.playing,
		"the win music and the announcement stay silent while holding")
	var coins := int(app.model.state.profile.coins)
	hold_seconds(20.0)
	check(int(app.model.state.profile.coins) == coins, "holding the result never settles again")
	check(view.celebration_strength() < .45, "the rim flow stays low after 20 s")

# ---------------------------------------------------------------- 零派彩

## 零派彩：演出完整、金额是真实的 0，不出现假金币。
func zero_payout_round() -> void:
	# 只押 0 号角色，找一个「特殊奖但打到别的角色」的局面。
	var bets := bets_for({0: 100})
	var seed_value := 0
	for candidate in range(1, 80000):
		var result := Slots.Fruit.roll({"rng": candidate}, bets, pool)
		if not result.events.is_empty() and int(result.paid) == 0:
			seed_value = candidate
			break
	check(seed_value > 0, "a zero-payout special exists")
	if seed_value == 0:
		return
	check(await spin(seed_value, bets), "zero-payout round starts")
	var a: Dictionary = view.activity()
	check(not a.special.is_empty() and int(a.paid) == 0, "the round is a special award that pays nothing")
	var show_len: float = view.duration
	await settle()
	check(is_equal_approx(show_len, view.award_times[-1].z + View.AWARD_HOLD + View.AWARD_DISSIPATE)
		or view.award_times.is_empty(), "the zero-payout show still ran its full timeline")
	check(view.hold_live(), "the zero-payout result stays on the cabinet")
	check(int(view.hold.paid) == 0 and int(view.hold.net) < 0, "the held result shows the real zero")
	check(not view.fruit_win.active, "no coin flight runs for a zero payout")
	check(Dial.state_of(view) == Dial.AWARD_RESULT, "the award layout stays with the real amount")
	# 无窗口模式下不跑 `_draw`，这里验证同一条排版数据；真实像素由截图脚本负责。
	check(Dial.money(int(view.hold.paid), true) == FruitWin.coin_text(0, true),
		"the big number would read a real zero")
	check(int(view.fruit_shown_total()) == 0, "the running total never invents coins")
	var coins := int(app.model.state.profile.coins)
	hold_seconds(10.0)
	check(int(app.model.state.profile.coins) == coins, "a zero payout never mints coins while holding")
	var unpaid := true
	for lamp in view.hold.cells.keys():
		var info: Dictionary = view.hold.cells[lamp]
		check(view.marked_lamp(lamp), "unpaid gift stays marked")
		unpaid = unpaid and int(info.amount) == 0 and view.fruit_award(int(view.hold.cells.keys().find(lamp))) == 0
	check(unpaid, "marking an unpaid gift does not change its amount")

# ---------------------------------------------------------------- 清除规则

## 只有下一局或有效改注才清结果；无效改注、悬停、打开面板都不清。
func clearing_rules() -> void:
	var bets := bets_for({0: 100})
	var seed_value := seed_for_cells("small_four", bets)
	if seed_value == 0:
		seed_value = seed_for(func(result): return not result.events.is_empty())
	check(await spin(seed_value, bets), "clearing test round starts")
	var a: Dictionary = view.activity()
	await settle()
	check(view.hold_live(), "the result is held before the clearing checks")
	var lamp: int = int(view.hold.cells.keys()[0]) if not view.hold.cells.is_empty() else int(a.stop)
	# 无效改注：已经顶到上限，再加也不会变。
	var top := -1
	for index in range(Slots.FRUIT_ACTORS.size()):
		if int(a.repeat_bets[index]) == Slots.FRUIT_BET_MAX:
			top = index
	if top >= 0:
		check(not view.change_wager(top, 1), "a capped bet cannot be raised")
		check(view.hold_live(), "a rejected bet never clears the held result")
	# 另一种无效操作：对 0 注再减，同样不算「实际修改下注」。
	var empty := -1
	for index in range(Slots.FRUIT_ACTORS.size()):
		if int(a.repeat_bets[index]) == 0:
			empty = index
	if empty >= 0:
		check(not view.change_wager(empty, -1), "an empty bet cannot be lowered")
		check(view.hold_live(), "a zero-bet decrement never clears the held result")
	# 悬停与移动不改变任何状态。
	view.hover_bet(3)
	view.hover_bet(-1)
	check(view.hold_live(), "hovering never clears the held result")
	# 有效改注后静态标记保留。
	var actor := 0
	check(view.change_wager(actor, -1), "a real bet change is accepted")
	check(not view.hold_live() and view.marked_lamp(lamp), "a bet stops effects but keeps the award marked")
	check(view.hold_hidden, "the cleared result stays hidden until the next round")
	check(Dial.state_of(view) == Dial.IDLE, "the centre screen returns to idle")
	check(view.hold_light(lamp).is_empty(), "the awarded cell stops glowing after the bet change")
	check(not view.result_visible(view.activity()), "the stop lamp stops counting as a result")
	check(view.highlight() == -1, "the moving head stops after a bet change")
	# 再点一次同样的方向：下注真的变了，说明机台仍然可用。
	check(view.ready_to_act(), "betting is not blocked by the held state")
	check(view.preview_award("lightning"), "preview opens after a bet")
	await settle()
	view.start()
	check(view.marked_lamp(lamp) and not view.hold_live(), "leaving preview preserves static marks without restarting lights")
	# 下一局：结果被新回替换。
	check(await spin(seed_value, bets_for({0: 100})), "the next round starts after a cleared result")
	check(not view.hold_hidden and view.hold.is_empty(), "starting a round clears the old result")
	check(view.motion == "spin", "the cabinet is spinning the new round")
	await settle()
	check(view.hold_live(), "the new round builds its own held result")

# ---------------------------------------------------------------- 面板与预览

## 规则/记录是只读覆盖层：开关都不影响上一局结果。图鉴预览演完要回到真实结果。
func overlay_and_preview() -> void:
	var a: Dictionary = view.activity()
	var paid: int = int(a.paid)
	view.open_ledger()
	await frames(2)
	check(view.overlay_open(), "the ledger opens over the held result")
	view.ledger.close()
	await frames(1)
	check(view.hold_live() and int(view.hold.paid) == paid, "closing the ledger restores the held result")
	view.open_codex()
	await frames(2)
	check(view.codex.visible, "the codex opens over the held result")
	view.codex.close()
	await frames(1)
	check(view.hold_live() and Dial.state_of(view) != Dial.IDLE, "closing the codex restores the held result")
	# 图鉴预览：临时演出结束后回到上一局真实结果，不写钱包与历史。
	var coins := int(app.model.state.profile.coins)
	var history: Dictionary = app.model.camp_goals.fruit_history().duplicate(true)
	var real_paid: int = int(view.activity().paid)
	var real_special := str(view.activity().special)
	check(view.preview_award("nine_lotus"), "the codex preview starts")
	check(not view.fruit_preview.is_empty(), "the preview has its own snapshot")
	await settle()
	hold_seconds(60.0)
	check(not view.fruit_preview.is_empty() and view.hold.kind == "nine_lotus", "preview waits for input")
	view.skip_fruit_win()
	check(view.fruit_preview.is_empty(), "manual exit releases the preview")
	check(view.hold_live(), "the real held result comes back after the preview")
	check(str(view.hold.kind) == real_special and int(view.hold.paid) == real_paid,
		"the restored result is the real previous round")
	check(int(app.model.state.profile.coins) == coins, "a preview never charges the wallet")
	check(app.model.camp_goals.fruit_history().hash() == history.hash(), "a preview never writes history")
	check(Dial.state_of(view) != Dial.IDLE, "the cabinet never falls back to idle after a preview")

# ---------------------------------------------------------------- 跳过与重进

## 跳过演出 = 直接进入结果保持；关闭再打开机台仍然保留上一局。
func skip_and_reentry() -> void:
	var bets := bets_for({0: 100})
	var seed_value := seed_for_cells("large_triple", bets)
	if seed_value == 0:
		seed_value = seed_for(func(result): return not result.events.is_empty())
	check(await spin(seed_value, bets), "the skip test round starts")
	var a: Dictionary = view.activity()
	view.elapsed = view.awards_at + .1
	check(view.can_skip_fruit(), "a running award can be skipped")
	view.skip_fruit_win()
	check(view.motion.is_empty() and not view.fruit_win.active, "skipping stops every one-shot effect")
	check(view.hold_live(), "skipping still lands in the held result")
	check(view.displayed_payout == int(a.paid), "skipping shows the real committed payout")
	check(not view.fruit_phase.playing and not view.fruit_fanfare.playing and not view.fruit_voice.playing,
		"skipping also stops the pending audio")
	var held_kind := str(view.hold.kind)
	var held_paid: int = int(view.hold.paid)
	# 关闭机台：换一个新的视图，重新进入时状态从快照重建。
	view.queue_free()
	await frames(2)
	view = View.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.set_process_unhandled_key_input(false)
	await frames(2)
	check(view.hold_live(), "reopening the cabinet restores the held result")
	check(str(view.hold.kind) == held_kind and int(view.hold.paid) == held_paid,
		"the restored result matches the committed snapshot")
	check(view.hold_light(int(view.hold.cells.keys()[0])).is_empty() == view.hold.cells.is_empty(),
		"the restored award cells keep their backlight")

# ---------------------------------------------------------------- 不重播、不重算

func no_repeat_and_no_settle() -> void:
	var a: Dictionary = view.activity()
	var coins := int(app.model.state.profile.coins)
	var paid: int = int(a.paid)
	var events: int = view.fruit_events.size()
	var cues: int = view.voice_cues.size()
	var nodes: int = view.get_child_count()
	hold_seconds(60.0)
	check(int(app.model.state.profile.coins) == coins, "a held result never moves the wallet")
	check(int(a.paid) == paid, "a held result never re-settles the round")
	check(view.voice_cues.size() == cues and view.next_voice_cue == cues,
		"a held result queues no new announcement")
	check(view.fruit_events.size() == events, "a held result adds no new sound event")
	check(not view.fruit_phase.playing and not view.fruit_fanfare.playing and not view.fruit_voice.playing,
		"nothing keeps playing after a minute of holding")
	check(view.get_child_count() == nodes, "a held result allocates no new nodes")
	check(view.motion.is_empty() and not view.fruit_win.active, "the cabinet never re-enters the show state")
	check(view.ready_to_act(), "the start button stays usable while holding")
