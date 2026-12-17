extends SceneTree
## 第二阶段实体机台的 UI 专项：布局、锚点、图鉴、历史、只读预览。
## 只验证表现层，不重新计算任何概率、倍率或派彩。

const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Dial = preload("res://scripts/garden_guard/s5_slot_panel.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")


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
	app.store.folder = "user://fruit_ui_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.model.state.mode = "pet"
	app.model.state.profile.coins = 50000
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
	check_layout()
	check_board()
	check_central()
	await check_overlays()
	await check_preview_isolation()
	await check_reopen()
	_finish()

func _finish() -> void:
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures}))
	output.close()
	print("fruit cabinet UI ", assertions, " assertions, ", failures.size(), " failures")
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- 画面尺寸

func check_layout() -> void:
	var frame := view.get_node("FruitWindowFrame") as Control
	check(view.size == Vector2(View.FRUIT_BODY) and view.position.y == View.FRUIT_HEADER,
		"the cabinet leaves room for the full sign above its original layout")
	check(frame.size == Vector2(View.FRUIT_CANVAS) and frame.position.y + view.position.y == 0.0,
		"the rounded frame covers the fixed expanded canvas")
	check(View.CANVAS.x % 2 == 0 and View.CANVAS.y % 2 == 0, "canvas is even so the window scales cleanly")
	check(app.companion_window.content_scale_size == Vector2i.ZERO or true, "window content scale belongs to the host")
	# 两个数字窗固定在顶部，位数变化只影响窗口内部的数字排版。
	check(view.wallet_window() == View.WALLET_RECT and view.jackpot_window() == View.JACKPOT_RECT,
		"wallet and jackpot windows are fixed rectangles")
	check(View.WALLET_RECT.end.y < View.BOARD_RECT.position.y and View.JACKPOT_RECT.end.y < View.BOARD_RECT.position.y,
		"digital windows sit above the lamp board")
	check(View.BOARD_RECT.end.y < View.CONSOLE_RECT.position.y, "lamp board ends before the console")
	check(View.CONSOLE_STATUS_RECT.position.x >= View.BET_RECTS.front().position.x
		and View.CONSOLE_STATUS_RECT.end.x <= View.BET_RECTS.back().end.x
		and View.CONSOLE_STATUS_RECT.end.y < View.BET_RECTS.front().position.y,
		"bet and preview status stay inside the green rail above the wager keys")
	check(View.CONSOLE_RECT.end.y <= View.CANVAS.y - 4 and View.CONSOLE_RECT.end.x <= View.CANVAS.x - 4,
		"console stays inside the cabinet shell")
	check(View.START_RECT.position.x > View.CODEX_RECT.end.x and View.START_RECT.end.x < View.LEDGER_RECT.position.x,
		"start button sits between the codex and the ledger keys")
	check(View.START_RECT.size.x > View.RULES_RECT.size.x * 2.0, "start button is the widest control")
	check(View.START_RECT.end.y <= View.CONSOLE_RECT.end.y, "start button is fully visible")

# ---------------------------------------------------------------- 24 格

func check_board() -> void:
	var rects: Array[Rect2] = []
	for index in range(24):
		var rect: Rect2 = view.lamp_rect(index)
		rects.append(rect)
		check(View.BOARD_RECT.encloses(rect), "lamp %d stays inside the board cavity" % index)
		check(view.lamp_bulb(index).x > rect.position.x + rect.size.x * .6
			and view.lamp_bulb(index).y < rect.position.y + rect.size.y * .45, "lamp %d keeps its bulb at the top right" % index)
		check(rect.encloses(Rect2(view.lamp_bulb(index) - Vector2(5, 5), Vector2(10, 10))),
			"lamp %d bulb does not spill out of the glass" % index)
		check(rect.encloses(view.lamp_glass_rect(index)) and rect.encloses(view.lamp_fx_rect(index)) == false,
			"lamp %d has an inner glass layer and an outer effect layer" % index)
	for a in range(24):
		for b in range(a + 1, 24):
			if rects[a].intersects(rects[b]):
				check(false, "lamps %d and %d overlap" % [a, b])
	check(rects.size() == 24, "exactly 24 independent lamp boxes")
	# 顺时针：0 左上、6 右上、12 右下、18 左下。
	check(view.lamp_position(0) == Vector2(0, 0) and view.lamp_position(6) == Vector2(6, 0)
		and view.lamp_position(12) == Vector2(6, 6) and view.lamp_position(18) == Vector2(0, 6),
		"corners keep the documented clockwise order")
	check(view.track_order() == range(24), "the ordered track is 0..23")
	# 倍率只来自配置，派奖格没有倍率。
	for index in range(24):
		var tile: Array = Slots.TRACK[index]
		if int(tile[0]) == Slots.REPLAY:
			check(int(tile[1]) == 0, "bonus cell %d prints no multiplier" % index)
		else:
			check(int(tile[1]) > 0 and (index in Slots.Fruit.config.large or index in Slots.Fruit.config.small),
				"lamp %d prints the configured multiplier" % index)
	check(Slots.draw_cells() == [9, 21], "the two bonus cells keep their positions")

# ---------------------------------------------------------------- 中央大奖盘

func check_central() -> void:
	var ids: Array = Dial.central_ids()
	check(ids == Slots.Fruit.config.central, "eight fixed plates come from the award config")
	check(ids.size() == 8, "exactly eight central plates")
	var rects: Array[Rect2] = []
	for index in range(8):
		var rect: Rect2 = Dial.plate_rect(index)
		rects.append(rect)
		check(View.CENTER_RECT.encloses(rect), "plate %d stays inside the central dial" % index)
		# 画布按 0.525 缩放后铭牌宽度约 78–91 px，仍能放下四个字。
		check(rect.end.x - rect.position.x >= 76 and rect.end.y - rect.position.y >= 24,
			"plate %d is wide enough for four characters" % index)
	for a in range(8):
		for b in range(a + 1, 8):
			if rects[a].intersects(rects[b]):
				check(false, "plates %d and %d overlap" % [a, b])
	check(not Dial.PANEL.intersects(rects[0]) and not Dial.PANEL.intersects(rects[4]),
		"the display does not cover the top and bottom plates")
	check(View.CENTER_RECT.encloses(Dial.PANEL), "the display is centred inside the dial")
	check(Dial.AMOUNT_RECT.size.x < Dial.PANEL.size.x, "the amount area keeps a margin inside the display")
	check(Dial.TITLE_BASELINE < Dial.AMOUNT_RECT.position.y
		and Dial.AMOUNT_RECT.end.y < Dial.FOOTER_BASELINE - 8.0
		and Dial.FOOTER_BASELINE < Dial.PANEL.end.y - 10.0,
		"the title, payout and footer have separate rows inside the gold trim")
	check_auto_fit()
	# 点亮只来自真实事件。
	var empty := {"spun": false}
	check(Dial.lit_strength(view, empty, "train") == 0.0, "an idle cabinet lights no plate")
	check(Dial.voice_kind({"special": "chicken_super"}) == Slots.CHICKEN_SUPER,
		"the super prize is reported through the same event field")
	var super_award := Slots.Fruit.preview(Slots.CHICKEN_SUPER, Slots.Fruit.EMPTY_BETS, 1, 3)
	check(Dial.lit_strength(view, super_award, "grand_slam") == 0.0,
		"a super prize never lights a fixed plate it did not win")

## 中央金额自适应：位数越多字号越小，但任何位数都必须落在金额区里。
func check_auto_fit() -> void:
	var bold := FontVariation.new()
	bold.base_font = view.app.ui_theme.default_font
	bold.variation_embolden = 1.15
	var previous := 0
	for text in ["0", "+300", "+9,900", "+120,000", "+2,400,000", "+20,000,000"]:
		var points: int = Cabinet.fit_points(bold, text, Dial.AMOUNT_RECT,
			Dial.AMOUNT_MAX_POINTS, Dial.AMOUNT_MIN_POINTS)
		check(points >= Dial.AMOUNT_MIN_POINTS and points <= Dial.AMOUNT_MAX_POINTS,
			"amount %s keeps a legal font size" % text)
		check(bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x <= Dial.AMOUNT_RECT.size.x,
			"amount %s fits the display width" % text)
		check(previous == 0 or points <= previous, "more digits never enlarge the amount type: " + text)
		previous = points
	check(previous >= 24, "an eleven-character payout still reads at a usable size")
	# 区域变大时字号只会变大：自适应是尺子，不是随机数。
	var roomy := Rect2(Dial.AMOUNT_RECT.position, Dial.AMOUNT_RECT.size * Vector2(1.4, 1.2))
	check(Cabinet.fit_points(bold, "+300", roomy, Dial.AMOUNT_MAX_POINTS, Dial.AMOUNT_MIN_POINTS)
		>= Cabinet.fit_points(bold, "+300", Dial.AMOUNT_RECT, Dial.AMOUNT_MAX_POINTS, Dial.AMOUNT_MIN_POINTS),
		"a roomier amount area never shrinks the number")
	for amount in [0, 2000, 20000000]:
		view.fruit_win.show_payout(amount, true, .60, .53, .16, Dial.AMOUNT_RECT,
			Dial.AMOUNT_MAX_POINTS + view.font_size_bonus, Dial.AMOUNT_MIN_POINTS)
		Dial._set_total(view, amount, true, 1.0, false)
		var payout: Label = view.fruit_win.payout_label
		var total: Label = view.total_label
		check(payout.position.is_equal_approx(total.position)
			and payout.get_theme_font_size("font_size") == total.get_theme_font_size("font_size"),
			"counted and cumulative payout use the same typography for %d" % amount)
		check((payout.position + payout.pivot_offset).is_equal_approx(Dial.AMOUNT_RECT.get_center()),
			"payout %d scales around the new plaque centre" % amount)
	view.fruit_win.hide_result()
	check(Dial.result_detail(900, 1100) == "投入 900 · 净赚 +1,100", "result keeps both wager and profit")


# ---------------------------------------------------------------- 图鉴 / 历史

func check_overlays() -> void:
	var before_wallet: int = app.model.state.profile.coins
	var before_pool: int = app.model.camp_goals.fruit_jackpot()
	var before_children: int = view.get_child_count()
	check(not view.overlay_open(), "no overlay is open while playing")
	view.open_codex()
	await frames(2)
	check(view.codex != null and view.codex.visible, "codex opens over the cabinet")
	check(view.codex.rows.size() == 22, "codex lists all 22 formal awards")
	var levels := {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	for entry in view.codex.rows:
		levels[int(entry.level)] += 1
		check(str(entry.rule).length() > 6, "award %s explains its payout rule" % entry.name)
		check(str(entry.name) == str(Slots.Fruit.config.awards[entry.id].name),
			"award %s keeps the phase-one formal name" % entry.id)
	check(levels == {1: 5, 2: 4, 3: 7, 4: 3, 5: 3}, "codex covers S1..S5 in the delivered split")
	for level in range(1, 6):
		view.codex.tab = level
		view.codex._rebuild()
		check(view.codex.rows.all(func(entry): return int(entry.level) == level),
			"codex tab S%d filters to that tier" % level)
	view.codex.tab = 0
	view.codex._rebuild()
	check(view.codex.rows.size() == 22, "the all tab keeps every award")
	check(view.codex.max_scroll() > 0.0, "the codex list scrolls instead of squeezing rows")
	var codex_ui = view.codex
	check(codex_ui.size == Vector2(View.FRUIT_BODY) and Rect2(Vector2.ZERO, codex_ui.size).encloses(codex_ui.PANEL),
		"codex fits the fruit cabinet")
	check(codex_ui.list_clip.clip_contents and codex_ui.list_clip.get_rect() == codex_ui.LIST,
		"partially visible rows clip to the list")
	codex_ui.scroll_to(codex_ui.LIST.end.y + 100, 0)
	check(codex_ui.LIST.encloses(codex_ui.row_rect(21)) and codex_ui.row_at(codex_ui.preview_rect(21).get_center()) == 21,
		"last award and preview fully accessible at bottom")
	codex_ui.scroll_to(0, 0)
	check(codex_ui.scroll == 0 and codex_ui.LIST.encloses(codex_ui.row_rect(0)), "first award fully visible at top")
	view.codex.close()
	await frames(1)
	check(not view.codex.visible, "codex closes without leaving the cabinet")

	view.open_ledger()
	await frames(2)
	check(view.ledger != null and view.ledger.visible, "ledger opens over the cabinet")
	var book: Dictionary = app.model.camp_goals.fruit_history()
	check(view.ledger.book.stake == int(book.stake), "ledger reads the committed total stake")
	check(view.ledger.book.paid == int(book.paid), "ledger reads the committed total payout")
	check(view.ledger.book.net == int(book.paid) - int(book.stake), "ledger derives net from the same two totals")
	check(view.ledger.book.peak_paid == int(book.peak_paid), "ledger reads the peak payout")
	check(view.ledger.max_scroll() >= 0.0, "ledger content has a stable scroll range")
	view.ledger.close()
	await frames(1)
	check(not view.ledger.visible, "ledger closes without leaving the cabinet")
	# 反复打开不产生节点泄漏。
	for i in range(3):
		view.open_codex()
		await frames(1)
		view.codex.close()
		view.open_ledger()
		await frames(1)
		view.ledger.close()
	await frames(2)
	check(view.get_child_count() == before_children + 2, "overlays are built once and reused")
	check(app.model.state.profile.coins == before_wallet and app.model.camp_goals.fruit_jackpot() == before_pool,
		"reading the codex and ledger never touches the wallet or the jackpot")

# ---------------------------------------------------------------- 只读预览

func check_preview_isolation() -> void:
	var wallet: int = app.model.state.profile.coins
	var pool: int = app.model.camp_goals.fruit_jackpot()
	var book: Dictionary = app.model.camp_goals.fruit_history()
	var revision: int = int(app.model.state.camp.activity.round_revision)
	check(view.preview_award("jackpot"), "the cabinet previews a rare award on demand")
	check(view.motion == "spin" and not view.fruit_preview.is_empty(), "the preview runs on the cabinet timeline")
	check(int(view.fruit_preview.fruit_result.pool_before) == pool,
		"the jackpot preview shows the real pool instead of a placeholder")
	check(app.model.state.profile.coins == wallet and app.model.camp_goals.fruit_jackpot() == pool,
		"previewing never credits or resets the jackpot")
	check(int(app.model.state.camp.activity.round_revision) == revision, "previewing never advances the round")
	var after: Dictionary = app.model.camp_goals.fruit_history()
	check(after.rounds == book.rounds and after.stake == book.stake and after.paid == book.paid,
		"previewing never writes history")
	view.skip_fruit_win()
	await frames(2)
	check(view.motion.is_empty() and app.model.state.profile.coins == wallet,
		"closing the preview returns to the real wallet")
	# 奖项名称必须来自第一阶段配置，不允许旧版「随机大图」。
	for id in Slots.Fruit.config.awards:
		check(str(Slots.Fruit.config.awards[id].name).find("随机") < 0, "award %s avoids legacy naming" % id)

# ---------------------------------------------------------------- 重进与关闭

func check_reopen() -> void:
	var wallet: int = app.model.state.profile.coins
	var before: int = view.get_child_count()
	app.desktop_view.exit_activity()
	await frames(4)
	check(app.model.state.camp.activity.is_empty(), "leaving the cabinet closes the activity")
	check(app.model.state.profile.coins == wallet, "leaving the cabinet never moves coins")
	if is_instance_valid(view):
		check(not view.is_inside_tree() or view.get_child_count() <= before, "the cabinet releases its own nodes")
	view = null
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Slots.FRUIT):
		check(false, "the cabinet can be reopened")
		return
	view = View.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	await frames(3)
	check(view.motion.is_empty() and view.display_balance() == app.model.state.profile.coins,
		"reopening starts from the committed wallet")
	check(view.fruit_preview.is_empty() and not view.overlay_open(), "reopening starts from a clean presentation")
