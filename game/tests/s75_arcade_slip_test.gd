extends "res://tests/s7_3_result_shot.gd"
## 沿用 S7-3 真实开局、Rules.end 和关中弹层夹具，额外验 1×/2×、减动及排版。
## 仅在隔离 --test-user 会话运行；采集自身视口，不接系统键盘。
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var assertions := 0
var layouts := []
var chip_metrics := []

func check(ok: bool, reason: String) -> void:
	assertions += 1
	if not ok:
		failures.append(reason)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args.has("--test-user") or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var report := args[0]
	folder = report.get_base_dir().path_join("shots")
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s75_score_slip_%d" % Time.get_ticks_msec()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(10)
	app.switch_mode("pet")
	app.model.state.profile.coins = 6100
	await frames(4)

	# 五款游戏 × 典型状态
	await page("play_pea", "01-pea-normal", {"score": 268, "catches": 163, "goldens": 6,
		"harvests": 5, "best_combo": 41, "stage": 8, "won": true, "credit": 268, "ms": 118000})
	await page("play_pea", "02-pea-zero", {"score": 0, "catches": 4, "goldens": 0,
		"harvests": 0, "best_combo": 0, "stage": 1, "won": true, "credit": 0, "ms": 30000})
	await page("play_pea", "03-pea-record", {"score": 720, "catches": 268, "goldens": 24,
		"harvests": 12, "best_combo": 96, "stage": 12, "won": true, "credit": 720, "ms": 120000,
		"best_before": {"arcade_best": {"play_pea": 300}}})
	await page("play_bubble", "04-bubble-normal", {"score": 240, "best_combo": 4,
		"won": false, "credit": 240, "ms": 96000, "bubble": {"max_pop": 6, "max_fall": 4,
		"reached": 4, "cleared": 3, "reason": "泡泡到达警戒线"}})
	await page("play_bubble", "05-bubble-zero", {"score": 0, "best_combo": 0,
		"won": false, "credit": 0, "ms": 12000, "bubble": {"max_pop": 0, "max_fall": 0,
		"reached": 1, "cleared": 0, "reason": "泡泡到达警戒线"}})
	await page("play_ball", "06-ball-normal", {"score": 380, "best_combo": 7, "stage": 3,
		"won": false, "credit": 380, "ms": 150000})
	await page("play_ball", "07-ball-record", {"score": 920, "best_combo": 18, "stage": 3,
		"won": true, "credit": 920, "ms": 170000,
		"best_before": {"breakout_best": {"stage": 1, "combo": 2, "cleared": 0}}})
	await page("play_pinball", "08-pinball-normal", {"score": 210, "best_combo": 9,
		"won": false, "credit": 210, "ms": 140000, "missions": 3})
	await page("play_pinball", "09-pinball-zero", {"score": 0, "best_combo": 0,
		"won": false, "credit": 0, "ms": 9000, "missions": 0})
	await page("play_marble", "10-marble-page", {"score": 460, "best_combo": 8, "level": 3,
		"wave": 2, "waves": 3, "level_done": true, "won": true, "credit": 460, "ms": 130000})
	# 连珠小径局内弹窗：通关与失守都留在同一局里
	await popup("play_marble", "11-marble-popup-clear", {"level": 3, "score": 320,
		"best_combo": 6, "done": true, "ms": 118000})
	await popup("play_marble", "12-marble-popup-fail", {"level": 4, "score": 180,
		"best_combo": 3, "done": false, "ms": 96000})
	# 长数字：大额金币 + 六位余额
	app.model.state.profile.coins = 1234567
	await page("play_pea", "13-pea-long", {"score": 9980, "catches": 620, "goldens": 120,
		"harvests": 40, "best_combo": 240, "stage": 12, "won": true, "credit": 9980, "ms": 120000})
	# 大字号：同一套版式在 large_text 下不能挤爆
	app.model.state.settings.large_text = true
	app.model.state.profile.coins = 6100
	await page("play_pinball", "16-pinball-large-text", {"score": 210, "best_combo": 9,
		"won": false, "credit": 210, "ms": 140000, "missions": 3})
	await popup("play_marble", "17-marble-popup-large-text", {"level": 4, "score": 180,
		"best_combo": 3, "done": false, "ms": 96000})
	app.model.state.settings.reduced_motion = true
	app.model.state.profile.coins = 987654321
	await page("play_bubble", "18-large-reduced", {"score": 9999999, "best_combo": 610,
		"stage": 1000000, "won": false, "credit": 999999, "ms": 600000, "bubble": {"max_pop": 27, "max_fall": 88,
		"reached": 1000000, "cleared": 999999, "reason": "泡泡到达警戒线"}})
	app.model.state.settings.large_text = false
	app.model.state.camp.breakout_best = {"stage": 5, "combo": 13, "cleared": 4}
	await page("play_ball", "19-ball-first", {"score": 15, "best_combo": 2, "stage": 1,
		"won": false, "credit": 15, "ms": 150000})
	for spec in [["20-ball-1x", Vector2i(480, 400)], ["21-ball-2x", Vector2i(960, 800)]]:
		app.companion_window.size = spec[1]
		await frames(8)
		await capture(spec[0])
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null, "no live input bridge")
	log_rows.append({"assertions": assertions, "layouts": layouts, "chip_metrics": chip_metrics})
	write_report(report)

func capture(label: String) -> void:
	# 避开合成首档“小院开场”遮挡；只清当前测试档成就，不吞错误。
	app.model.state.profile.achievement_tips.clear()
	if app.toast.text.begins_with("成就达成"):
		app.clear_notice()
	var popup := "-popup-" in label
	var result: Variant = app.desktop_view.find_child("MarbleResultPopup" if popup else "ArcadeResultPanel", true, false)
	check(result != null, label + " has the real result panel")
	if result == null:
		return
	if popup:
		await create_timer(1.4).timeout
	if label.ends_with("-settled") or label.begins_with("2"):
		check(not result.is_processing(), label + " refresh ended")
		check(result.count_shown == result.count_total, label + " final coin text")
		if popup:
			check(result.wallet == null and not result.data.coins_paid, label + " preview only")
			check("尚未入账" in result.get_node("ResultCoinNote").text, label + " no bank claim")
		else:
			check(int(result.count_total) == int(app.model.state.camp.activity_result.coins), label + " exact settlement")
			check(result.wallet.text == "余额 " + app.model.Economy.format(int(app.model.state.profile.coins)), label + " exact balance")
		if result.count_total == 0:
			check(result.hero.text == "0" and not result.spark_on and result.flies.is_empty(), label + " no fake reward")
		if bool(app.model.state.settings.reduced_motion):
			check(result.count_tween == null and result.appear == null, label + " no tween")
		inspect_layout(result, label)
	if label == "18-large-reduced-settled":
		check("1000000" in result.status_label.text, label + " full stage number")
	if label.begins_with("16-"):
		check(result.status_label == null, label + " no repeated status")
	await super.capture(label)
	if label.ends_with("-settled") or label.begins_with("2"):
		await inspect_chip_ink(result, label)
	if label in ["06-ball-normal-settled", "18-large-reduced-settled"] and OS.get_cmdline_user_args().has("--chip-scales"):
		var window := result.get_window() as Window
		var original := window.size
		for pixels in [Vector2i(480, 400), Vector2i(960, 800)]:
			window.size = pixels
			await frames(8)
			var sample := label + "-%d" % pixels.x
			await super.capture(sample)
			await inspect_chip_ink(result, sample)
		window.size = original
		await frames(4)
	if popup:
		await press_popup(result, label)

# Compare only our own rendered viewport, with and without the real labels.
# This checks glyph ink rather than a guessed font line-height or node bounds.
func inspect_chip_ink(result: Control, sample: String) -> void:
	var labels: Array[Label] = []
	for child in result.get_children():
		if child is Label and str(child.name).begins_with("ResultChip"):
			labels.append(child)
	var chips: Array = result.get("chips")
	check(labels.size() == chips.size() and not labels.is_empty(), sample + " rendered chip labels")
	if labels.is_empty() or labels.size() != chips.size(): return
	var window := result.get_window()
	var printed := window.get_texture().get_image()
	var scale_px := Vector2(printed.get_size()) / window.get_visible_rect().size
	var canvas := result.get_global_transform_with_canvas()
	for item in labels: item.hide()
	await RenderingServer.frame_post_draw
	var blank := window.get_texture().get_image()
	for item in labels: item.show()
	if printed.get_size() != blank.get_size():
		check(false, sample + " viewport size changed during measurement")
		return
	for i in labels.size():
		var tag := sample + " " + labels[i].text
		var logical: Rect2 = canvas * Rect2(chips[i].rect)
		var frame := Rect2(logical.position * scale_px, logical.size * scale_px)
		var bounds := Rect2i(frame.grow(3.0)).intersection(Rect2i(Vector2i.ZERO, printed.get_size()))
		var left_top := bounds.end
		var right_bottom := bounds.position
		for y in range(bounds.position.y, bounds.end.y):
			for x in range(bounds.position.x, bounds.end.x):
				var delta := printed.get_pixel(x, y) - blank.get_pixel(x, y)
				if maxf(absf(delta.r), maxf(absf(delta.g), absf(delta.b))) < .20: continue
				left_top = left_top.min(Vector2i(x, y))
				right_bottom = right_bottom.max(Vector2i(x + 1, y + 1))
		var ink := Rect2(Vector2(left_top), Vector2(right_bottom - left_top))
		var error_px := ink.get_center() - frame.get_center()
		chip_metrics.append({"sample": sample, "text": labels[i].text,
			"font_px": labels[i].get_theme_font_size("font_size"), "viewport": str(printed.get_size()),
			"frame": str(frame), "ink": str(ink), "dx": error_px.x, "dy": error_px.y})
		check(ink.has_area() and frame.encloses(ink), tag + " ink inside the badge: " + str(ink))
		check(absf(error_px.x) <= 1.5 and absf(error_px.y) <= 1.5, tag + " ink center offset (px): " + str(error_px))

## 真实窗口处理鼠标移动和按放；不派发到其它应用，也不直调按钮回调。
func press_popup(result: Variant, label: String) -> void:
	var host := app.companion_window as Window
	var parent_ui: Variant = result.get_parent()
	var clear := "clear" in label
	var action: Button = parent_ui.next_button if clear else parent_ui.retry_button
	var before: int = app.model.state.profile.coins
	var level: int = app.model.state.camp.activity.level
	var point := action.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = Vector2.ONE
	host.push_input(motion, true)
	check(action.is_visible_in_tree() and action.is_hovered(), label + " button reachable")
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		host.push_input(event, true)
	await frames(6)
	var current: Dictionary = app.model.state.camp.activity
	check(not bool(current.get("level_done", true)) and not bool(current.get("ended", true)), label + " playing")
	check(current.get("level", 0) == level + (1 if clear else 0), label + " next or replay same level")
	check(int(app.model.state.profile.coins) == before, label + " button does not pay")
	check(not is_instance_valid(result) or not result.is_visible_in_tree(), label + " overlay closed")
	await super.capture(label + "-after")

func inspect_layout(result: Variant, label: String) -> void:
	var boxes := {}
	var row := {"label": label, "coins": result.count_total, "labels": {}}
	for child in result.get_children():
		if not child is Label or child.text.is_empty():
			continue
		var control := child as Label
		var extent := control.get_minimum_size()
		var origin := control.position
		if control.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			origin.x += (control.size.x - extent.x) * .5
		elif control.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			origin.x += control.size.x - extent.x
		if control.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
			origin.y += (control.size.y - extent.y) * .5
		var rect := Rect2(origin, extent)
		var content := label + " " + control.text
		check(result.ticket.encloses(rect), content + " inside paper: " + str(rect))
		for key in boxes:
			check(not rect.grow(-1).intersects(boxes[key].grow(-1)), content + " intersects " + str(key))
		boxes[control.name] = rect
		row.labels[control.name] = {"text": control.text, "box": str(rect)}
	var unit: Rect2 = boxes.ArcadeCoinUnit
	var amount: Rect2 = boxes.ArcadeCoinResult
	check(unit.position.x - amount.end.x >= 3 and unit.position.x - amount.end.x <= 10, label + " tight coin unit")
	if result.mode == "page":
		check(unit.end.x < result.record_box.position.x, label + " coin unit before best")
		for button in result.action_buttons:
			check(button.get_rect().end.x < 315 and button.position.y >= result.ticket.end.y, label + " tool strip clear")
	layouts.append(row)
