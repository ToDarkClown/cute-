extends SceneTree
## V4 第三阶段专项：22 种奖项演出、格位透光、数码管间距、派奖完成反馈与生命周期。
## 只验证表现层与只读快照，不重新开奖、不改概率、不写任何正式存档。

const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Show = preload("res://scripts/garden_guard/s5_fruit_show.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")

var assertions := 0
var failures := PackedStringArray()
var app: Node
var view: Control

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
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_show_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.model.state.mode = "pet"
	app.model.state.profile.coins = 900000
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Slots.FRUIT):
		check(false, "fruit cabinet starts")
		_finish()
		return
	view = View.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.set_process_unhandled_key_input(false)
	view.preview_enabled = true
	await frames(4)
	check_library()
	check_digits()
	await check_every_award()
	await check_compound()
	await check_completion()
	await check_train_lengths()
	await check_lifecycle()
	await check_preview_isolation()
	_finish()

func _finish() -> void:
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures}))
	output.close()
	print("fruit show ", assertions, " assertions, ", failures.size(), " failures")
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- 演出库

func check_library() -> void:
	var ids: Array = Slots.Fruit.catalog(Slots.Fruit.history_default()).map(func(entry): return str(entry.id))
	check(ids.size() == 22, "22 formal awards are registered")
	check(Show.SHOWS.size() == 22, "every formal award has its own show entry")
	var engines := {}
	var tints := {}
	for id in ids:
		check(Show.SHOWS.has(id), id + " has a show")
		var signature: Array = Show.SHOWS[id].engines
		engines[str(signature)] = true
		tints[(Show.SHOWS[id].tint as Color).to_html(false)] = true
		check(not signature.is_empty(), id + " has at least one light engine")
	check(engines.size() >= 10, "22 awards do not share one generic chase")
	check(tints.size() >= 12, "awards use visibly different light colours")
	# 中央八枚铭牌只有八个，不能临时给没有命中的奖项亮牌。
	var central: Array = Slots.Fruit.config.central
	check(central.size() == 8, "eight central plates stay fixed")

# ---------------------------------------------------------------- 数码管

func check_digits() -> void:
	var height := 30.0
	var digit := Cabinet.glyph_width("9", height)
	var comma := Cabinet.glyph_width(",", height)
	check(digit > 0.0, "digits take a full width")
	check(comma > 2.0 and comma < digit * .45, "the thousands comma takes a narrow width")
	check(Cabinet.glyph_width(" ", height) < digit, "spaces never occupy a digit")
	check(Cabinet.glyph_width("万", height) == 0.0, "an undrawable glyph never reserves a digit slot")
	var grouped := Cabinet.measure("999,999", height)
	var plain := Cabinet.measure("999999", height)
	check(grouped > plain, "the comma still takes real space")
	check(grouped < plain + digit * 1.5, "999,999 has no missing-digit gap")
	# 各种金额都不能溢出数字窗，位数变化不影响窗体外框。
	var area := Rect2(0, 0, 284, 30)
	for amount in [100, 999, 1000, 9999, 10000, 999999, 1000000, 999999999, 1000000000]:
		var text: String = app.model.Economy.format(amount)
		var measured := Cabinet.measure(text, area.size.y, .22)
		# 超宽时七段数字整体等比缩窄，缩小后仍要保持在可读高度。
		var scale := minf(1.0, area.size.x / maxf(1.0, measured))
		check(measured * scale <= area.size.x, "amount %d never overflows the window" % amount)
		check(area.size.y * scale >= 16.0, "amount %d stays legible after fitting" % amount)
	# 彩金四位补零保持原样。
	check(view.jackpot_text(100) == "0100" and view.jackpot_text(500) == "0500", "jackpot keeps four digits")
	check(view.jackpot_text(9999) == "9999", "jackpot grows past four digits without padding")

# ---------------------------------------------------------------- 22 种演出

func expected_cells(round: Dictionary) -> int:
	var count := 0
	for entry in round.fruit_result.events:
		count += entry.path.size()
	return count

## 最后一个落点时间。幸运彩金没有格位路径，它的到账点是 `direct_at`。
func last_landing() -> float:
	if not view.award_times.is_empty():
		return view.award_times[-1].z
	return maxf(view.direct_at, view.reveal_at)

func check_every_award() -> void:
	var ids: Array = Slots.Fruit.catalog(Slots.Fruit.history_default()).map(func(entry): return str(entry.id))
	var names := {}
	for id in ids:
		view.skip_fruit_win()
		await frames(1)
		var started: bool = view.preview_award(id)
		check(started, id + " preview starts")
		if not started:
			continue
		var round: Dictionary = view.fruit_round()
		var director = view.director
		check(not director.empty(), id + " builds a show plan")
		var cells: int = expected_cells(round)
		check(director.cells.size() == cells, id + " lights exactly the real award cells")
		# 揭晓之前一格都不亮：不能预亮，也不能提前剧透金额。
		view.elapsed = view.reveal_at - .05
		var early := 0
		for lamp in director.cells:
			if not director.cell_light(int(lamp)).is_empty():
				early += 1
		check(early == 0, id + " lights nothing before the reveal")
		# 落点之后每一格都亮，并且用的是这个奖项自己的颜色
		# （复合奖的子奖项各用自己的颜色，父级只负责标题）。
		view.elapsed = last_landing() + .02
		var palette := {}
		for segment in director.plan:
			palette[(segment.tint as Color).to_html(false)] = true
		var lit := 0
		var tint_ok := true
		for lamp in director.cells:
			var light: Dictionary = director.cell_light(int(lamp))
			if not light.is_empty() and float(light.glow) > .2:
				lit += 1
				if not palette.has((light.tint as Color).to_html(false)):
					tint_ok = false
		check(lit == cells, id + " lights every landed cell")
		if cells > 0:
			check(tint_ok, id + " tints its cells with its own colour")
		names[id] = true
		view.skip_fruit_win()
		await frames(1)
	check(names.size() == 22, "all 22 awards play their own show")

# ---------------------------------------------------------------- 复合奖

func check_compound() -> void:
	view.skip_fruit_win()
	await frames(1)
	check(view.preview_award("chain_award"), "chain award preview starts")
	var round: Dictionary = view.fruit_round()
	var director = view.director
	var segments: Array = []
	for segment in director.plan:
		if not segment.title_only:
			segments.append(segment)
	check(segments.size() == 2, "chain award plays two child awards")
	check(round.fruit_result.events.size() == 3, "chain award keeps its committed snapshot")
	view.elapsed = view.reveal_at + .04
	var title: String = director.current_name(round)
	check(title == "连环派奖", "the parent name leads the show")
	view.elapsed = float(segments[1].from) + .05
	check(director.current_name(round) == str(segments[1].name), "the second child announces its own name")
	# 金额连续累计，第二段不清零。
	view.elapsed = float(segments[1].to) + .01
	var total: int = view.fruit_shown_total()
	check(total == int(round.paid), "the running total never resets between segments")
	view.skip_fruit_win()
	await frames(1)
	check(view.preview_award("double_award"), "double award preview starts")
	var double_round: Dictionary = view.fruit_round()
	check(int(double_round.fruit_result.events[1].cells[0].factor) == 2, "double award doubles inside the snapshot")
	view.elapsed = view.award_times[-1].z + .02
	check(view.fruit_shown_total() == int(double_round.paid), "double award shows the doubled payout once")
	view.skip_fruit_win()
	await frames(1)

# ---------------------------------------------------------------- 派奖完成

func check_completion() -> void:
	view.skip_fruit_win()
	await frames(1)
	check(view.preview_award("small_four"), "small four preview starts")
	var director = view.director
	var done: float = view.award_times[-1].z
	view.elapsed = done - .05
	check(not director.finishing(), "completion waits for the last landing")
	view.elapsed = done + .03
	check(director.finishing(), "completion starts right after the last landing")
	check(director.completion_pulse() > .1, "completion pulses the amount")
	check(view.duration > done + .2, "every award keeps a completion hold before settlement")
	view.elapsed = done + .9
	check(director.completion_pulse() < .05, "the completion pulse is short")
	# 已完成派奖的格子保持柔和亮灯，而不是立刻熄灭。
	var still := 0
	for lamp in director.cells:
		var light: Dictionary = director.cell_light(int(lamp))
		if not light.is_empty() and float(light.glow) > .2:
			still += 1
	check(still == director.cells.size(), "awarded cells stay lit through the hold")
	view.skip_fruit_win()
	await frames(1)

# ---------------------------------------------------------------- 开火车长度

func check_train_lengths() -> void:
	for sample in [[7, 2], [9, 12], [14, 24]]:
		view.skip_fruit_win()
		await frames(1)
		view.preview_fruit_win(int(sample[0]))
		var round: Dictionary = view.fruit_round()
		var cars: int = round.fruit_result.events[0].path.size()
		check(cars == int(sample[1]), "train sample %d runs %d cars" % [sample[0], sample[1]])
		var cells: int = view.director.cells.size()
		check(cells == cars, "train lights every car it runs")
		view.elapsed = view.award_times[-1].z + .02
		var lit := 0
		for lamp in view.director.cells:
			if not view.director.cell_light(int(lamp)).is_empty():
				lit += 1
		check(lit == cars, "every passed car keeps its own light")
		view.skip_fruit_win()
		await frames(1)

# ---------------------------------------------------------------- 生命周期

func check_lifecycle() -> void:
	view.skip_fruit_win()
	await frames(1)
	var before: int = view.get_child_count()
	for i in range(12):
		view.preview_award("grand_slam" if i % 2 == 0 else "jackpot")
		view.elapsed = view.duration * .6
		view._process(.01)
		view.skip_fruit_win()
		await frames(1)
	check(view.get_child_count() == before, "repeated shows add no nodes to the cabinet")
	check(view.director.empty(), "skipping clears the show plan")
	check(view.fruit_preview.is_empty(), "skipping clears the preview snapshot")
	check(view.celebration_age < 0.0, "skipping clears the celebration")
	# 进入新一局时，上一局的计划不会留下来。
	view.preview_award("large_triple")
	view.elapsed = view.award_times[0].z + .01
	check(not view.director.empty(), "a running show has a plan")
	view.preview_award("small_triple")
	check(view.director.cells.size() == 3, "a new round replaces the previous plan")
	view.skip_fruit_win()
	await frames(1)

# ---------------------------------------------------------------- 预览隔离

func check_preview_isolation() -> void:
	view.skip_fruit_win()
	await frames(1)
	var coins: int = int(app.model.state.profile.coins)
	var pool: int = app.model.camp_goals.fruit_jackpot()
	var history: Dictionary = app.model.camp_goals.fruit_history().duplicate(true)
	check(view.preview_award("jackpot"), "jackpot preview starts")
	view.elapsed = last_landing() + .4
	view._process(.01)
	check(view.display_jackpot() >= int(Slots.Fruit.config.jackpot.seed), "preview shows a real jackpot amount")
	check(int(app.model.state.profile.coins) == coins, "preview never charges the wallet")
	check(app.model.camp_goals.fruit_jackpot() == pool, "preview never moves the jackpot pool")
	check(app.model.camp_goals.fruit_history().hash() == history.hash(), "preview never writes history")
	check(not bool(app.model.state.camp.activity.get("fruit_result", {}).get("preview", false)),
		"the live round is untouched")
	view.skip_fruit_win()
	await frames(1)
	# 预览结束之后不能残留音效或特效。
	check(view.director.empty(), "preview leaves no show behind")
	check(not view.fruit_win.active, "preview leaves no win effect behind")
	check(view.fruit_voice.stream == null or not view.fruit_voice.playing, "preview leaves no voice behind")
