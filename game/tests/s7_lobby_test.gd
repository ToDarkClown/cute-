extends SceneTree
## S7 游乐园大厅回归：1+2+6 结构、九款游戏不重叠、真实数据、封面异步替换、
## 悬停/减少动态与重进不重建。只读界面状态，不改存档结构。
## Run: godot --path game --script res://tests/s7_lobby_test.gd -- <report.json> --test-user

const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const Lobby = preload("res://scripts/garden_guard/s7_arcade_lobby.gd")
const AppScene = preload("res://scenes/garden_guard/app.tscn")

var app: Node
var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func label_fits(node: Label) -> bool:
	if node == null or not node.visible or node.text.is_empty():
		return true
	var font := node.get_theme_font("font")
	if font == null:
		font = ThemeDB.fallback_font
	var fsize := node.get_theme_font_size("font_size")
	if node.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return font.get_string_size(node.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= node.size.x + 1.0
	return node.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING \
		and node.get_line_count() == node.get_visible_line_count() \
		and float(node.get_line_count() * node.get_line_height()) <= node.size.y + 4.0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(2)
		return
	var report: String = args[0]
	root.size = Vector2i(1280, 720)
	app = AppScene.instantiate()
	app.store.folder = "user://s7_lobby_test_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	for id in app.model.campaign.levels:
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
			app.model.unlock_clear(id)
	app.model.state.profile.coins = 12345
	app.model.state.camp.bubble_best = 12840
	app.model.state.camp.bubble_stage = {"reached": 7, "cleared": 6}
	app.model.state.camp.arcade_best = {"play_pea": 3200, "play_marble": 8800, "play_ball": 4100}
	app.model.state.camp.breakout_checkpoint = 4

	app.open_arcade_hub()
	await frames(14)
	var hub: Control = app.arcade_hub
	check(app.arcade_hub_open and hub.visible and not app.small_mode(), "hub owns the main canvas")
	check(hub.size == Vector2(1280, 720), "hub keeps the 1280x720 logical canvas")
	check(hub.find_child("ArcadeTabs", true, false) == null, "the six category tabs are gone")
	check(hub.hero_row != null and hub.grid != null, "featured band and compact grid both exist")
	check(hub.stalls.size() == 9 and hub.grid.get_child_count() == 6, "nine unique entries: 1+2+6")
	check(hub.grid.get_child_count() + hub.hero_row.get_child_count() == 9, "no duplicated or missing entry")

	# 尺寸与位置：主推荐 > 次推荐 > 普通位，且互不重叠。
	var hero: Control = hub.stalls["play_bubble"]
	var side_a: Control = hub.stalls["play_fruit"]
	var side_b: Control = hub.stalls["play_sky"]
	var tile: Control = hub.stalls["play_slots"]
	check(is_equal_approx(hero.size.x, 620) and is_equal_approx(hero.size.y, 294), "hero is the 620x294 poster")
	check(is_equal_approx(side_a.size.x, 600) and is_equal_approx(side_a.size.y, 141), "side cards are 600x141")
	check(is_equal_approx(tile.size.x, 400) and is_equal_approx(tile.size.y, 142), "tiles are 400x142")
	check(hero.get_global_rect().get_area() > side_a.get_global_rect().get_area() * 1.8, "hero carries the most visual weight")
	check(side_a.get_global_rect().get_area() > tile.get_global_rect().get_area(), "side cards outrank tiles")
	var rects: Array[Rect2] = []
	for id in hub.stalls:
		var card: Control = hub.stalls[id]
		var rect := card.get_global_rect()
		rects.append(rect)
		check(rect.position.x >= 0.0 and rect.position.y >= 0.0
			and rect.end.x <= 1280.0 and rect.end.y <= 720.0, "card stays inside the page: " + str(id))
	var overlaps := 0
	for i in range(rects.size()):
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j], false):
				overlaps += 1
	check(overlaps == 0, "no two cards overlap")

	# 封面：异步加载后九张都到位。
	await frames(10)
	for id in hub.stalls:
		check(hub.stalls[id].cover != null, "cover ready: " + str(id))

	# 真实数据：主推荐显示关卡与最高分，空数据不出现 0 占位。
	check(hero.kicker_label.text == "游乐园精选", "featured copy does not imply a weekly rotation")
	check(hub.stalls["play_bubble"].stat_label.text.contains("12840"), "hero shows the real best score")
	check(hub.stalls["play_bubble"].stat_label.text.contains("第 7 关"), "hero shows the real stage")
	check(hub.stalls["play_sky"].stat_label.text.is_empty(), "sky hides empty statistics")
	check(hub.stalls["play_pea"].meta_text.contains("3200"), "tile shows the real best score")
	check(hub.stalls["play_pinball"].meta_text.contains("花灯"), "tile falls back to a real genre note")
	for id in hub.stalls:
		var card = hub.stalls[id]
		if card.kind == "tile":
			check(not card.meta_text.contains("可续玩"), "no repeated continue tag: " + str(id))
			check(card.meta_text.find("最高 0 分") < 0, "no zero placeholder: " + str(id))

	# 精选位由配置决定，不是写死在布局里。
	var configured: Array = []
	for item in Lobby.featured():
		configured.append(str(item.id))
	check(configured == ["play_bubble", "play_fruit", "play_sky"], "featured order comes from config")
	check(str(Lobby.featured()[0].slot) == "hero", "the config marks the hero slot")

	# 最近游玩：没有记录时给占位，有记录时显示名字并可点。
	hub.recent.clear()
	hub._update_recent()
	check(hub.recent_chip.visible and hub.recent_hit.disabled and hub.recent_name.text == "还没有记录",
		"empty recent entry is explicit")
	check(not hub.recent_chevron.visible and hub.recent_hit.focus_mode == Control.FOCUS_NONE
		and hub.recent_hit.mouse_default_cursor_shape == Control.CURSOR_ARROW, "empty recent entry is visibly inactive")
	var recent_launches: Array[String] = []
	hub.game_requested.connect(func(id: String, _stage: int): recent_launches.append(id))
	hub.recent_hit.pressed.emit()
	check(recent_launches.is_empty() and app.arcade_hub_open, "empty recent activation stays in the lobby")
	hub._remember("play_marble")
	hub._update_recent()
	check(hub.recent_name.text == str(Registry.game("play_marble").title) and not hub.recent_hit.disabled,
		"recent entry names the last game")
	check(hub.recent_chevron.visible and hub.recent_hit.focus_mode == Control.FOCUS_ALL,
		"a valid recent game restores the arrow and keyboard focus")
	hub.recent.push_front("unknown_game")
	hub.recent_hit.pressed.emit()
	check(recent_launches.is_empty() and app.arcade_hub_open, "an unknown recent ID cannot launch, even before refresh")
	hub._update_recent()
	check(hub.recent_hit.disabled and not hub.recent_chevron.visible and hub.recent_name.text == "还没有记录",
		"an unknown recent ID renders the same inactive state")
	hub.recent.pop_front()
	hub._update_recent()

	# 悬停：整卡反馈，不缩放控件，不产生黑角。
	var before_scale := hero.scale
	hero.action.mouse_entered.emit()
	await create_timer(.24).timeout
	check(hero.hovered_now and hero.hover > .5, "hover lights the card")
	check(hero.scale == before_scale, "hover never scales the control")
	hero.action.mouse_exited.emit()
	await create_timer(.24).timeout
	check(not hero.hovered_now and hero.hover == 0.0, "hover releases cleanly")

	var ordinary: Control = hub.stalls["play_pea"]
	ordinary.action.mouse_entered.emit()
	await create_timer(.24).timeout
	check(ordinary.hovered_now and ordinary.hover > .5 and ordinary.scale == Vector2.ONE,
		"ordinary card shows hover without changing geometry")
	ordinary.action.mouse_exited.emit()
	await create_timer(.24).timeout
	check(not ordinary.hovered_now and ordinary.hover == 0.0, "ordinary card clears hover on exit")

	# 减少动态：即时生效、无补间。
	app.model.state.settings.reduced_motion = true
	var tile2: Control = hub.stalls["play_ball"]
	tile2.action.mouse_entered.emit()
	await frames(2)
	check(tile2.hovered_now and tile2.hover_tween == null and is_equal_approx(tile2.hover, 1.0),
		"reduced motion keeps the highlight without a tween")
	tile2.action.mouse_exited.emit()
	await frames(2)
	check(tile2.hover == 0.0, "reduced motion resets instantly")
	app.model.state.settings.reduced_motion = false

	# 大字号：字号 +2，卡片尺寸不变，文字不越界且不截断关键文案。
	app.close_arcade_hub()
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	app.open_arcade_hub()
	await frames(8)
	check(hub.stalls["play_slots"].title_label.get_theme_font_size("font_size") == 20, "large text bumps tile titles")
	check(is_equal_approx(hub.stalls["play_slots"].size.y, 142), "large text keeps tile height")
	check(hub.stalls["play_slots"].title_label.size.x <= 400 - 40, "title keeps room inside the card")
	check(hero.stat_label.text.contains("通关 6") and label_fits(hero.stat_label),
		"large text hero stats render completely without ellipsis: " + hero.stat_label.text)
	check(label_fits(hero.blurb_label), "large text hero blurb renders completely")
	check(label_fits(side_a.blurb_label), "large text side card A blurb renders completely")
	check(side_b.blurb_label.text.ends_with("首领") and label_fits(side_b.blurb_label),
		"large text sky blurb renders completely without ellipsis: " + side_b.blurb_label.text)
	check(label_fits(side_b.title_label) and label_fits(side_b.action_label),
		"large text sky title and action render completely")
	for id in hub.stalls:
		var card = hub.stalls[id]
		if card.kind == "tile":
			check(label_fits(card.title_label) and label_fits(card.meta_label),
				"large text tile copy fits without truncation: " + str(id))
	app.close_arcade_hub()
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	app.open_arcade_hub()
	await frames(8)

	# 重进不重建：卡片实例与绑定保持不变。
	var first: Dictionary = hub.stalls.duplicate()
	var bindings: int = hub.stalls["play_pack"].action.pressed.get_connections().size()
	app.close_arcade_hub()
	await frames(2)
	app.open_arcade_hub()
	await frames(6)
	check(hub.stalls == first and hub.stalls["play_pack"].action.pressed.get_connections().size() == bindings,
		"re-entry reuses the same cards and bindings")

	# 封面临时替换：第二阶段换图只走 cover_ready。
	var original: Texture2D = hero.cover
	var probe := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	hub.cover_ready("play_bubble", probe)
	check(hub.stalls["play_bubble"].cover == probe, "cover_ready swaps the poster texture")
	hub.cover_ready("play_bubble", original)

	# 分类方法保留为兼容空操作。
	hub.select_filter("最近游玩")
	check(hub.filter == hub.ALL and hub.stalls["play_pea"].visible, "obsolete category filters are inert")

	# 九款小游戏专属收藏与三档挑战：顶栏不重叠、弹窗展示 9 项收藏与 9 项成就、Esc 仅关收藏窗、新成就落盘可校验。
	var col_rect: Rect2 = hub.collection_chip.get_global_rect()
	var recent_rect: Rect2 = hub.recent_chip.get_global_rect()
	var peek_rect: Rect2 = hub.peek.get_global_rect() if hub.peek != null else Rect2()
	check(not col_rect.intersects(recent_rect, false) and not col_rect.intersects(peek_rect, false),
		"collection chip sits cleanly between peek and recent without overlap")
	check(hub.collection_text.text.contains("/27 星"), "collection chip shows live star progress")
	hub.collection_hit.pressed.emit()
	await frames(3)
	check(hub.collection_modal.visible and hub.collection_modal.grid.get_child_count() == 9
		and hub.collection_modal.ach_grid.get_child_count() == 9,
		"collection modal displays all 9 minigame milestones and 9 arcade achievements")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc, true)
	await frames(2)
	check(not hub.collection_modal.visible and app.arcade_hub_open, "Esc closes collection modal without exiting lobby")

	# 验证 6 项新增小游戏成就与老虎机统计通过存档校验器。
	app.model.state.camp.sky_progress = {"cleared": 9, "best_score": 18000}
	app.model.state.camp.bubble_stage = {"reached": 16, "cleared": 15}
	app.model.camp_goals.Levels.note(app.model.state.camp, "play_marble", 17, true)
	app.model.state.camp.arcade_best = {"play_pea": 600, "play_pinball": 620, "play_ball": 9000, "play_marble": 9000}
	app.model.state.camp.breakout_best = {"stage": 15, "combo": 25, "cleared": 15}
	var fruit_book: Dictionary = app.model.camp_goals.fruit_book().duplicate(true)
	fruit_book.rounds = 20
	fruit_book.counts = {"small_triple": 1, "large_triple": 1, "train": 1, "grand_slam": 1, "chicken_super": 1}
	app.model.state.camp.fruit_v4 = fruit_book
	for card_idx in range(8):
		app.model.state.profile.card_dex["card_%d" % card_idx] = {"count": 5, "best_star": 5, "stars": [1, 2, 3, 4, 5]}
	app.model.state.camp.slot_stats = {"spins": 40, "wins": 30, "best_lines": 5}
	app.model.update_achievements()
	var unlocked: Array = app.model.state.profile.achievements
	for ach_id in ["sky_ace", "bubble_climber", "marble_climber", "fruit_collector", "pack_collector", "arcade_collector"]:
		check(ach_id in unlocked, "new arcade achievement unlocks: " + ach_id)
	hub._update_collection_chip()
	check(hub.collection_text.text.begins_with("25/27 星") or hub.collection_text.text.begins_with("24/27 星") or hub.collection_text.text.begins_with("26/27 星") or hub.collection_text.text.begins_with("27/27 星"),
		"collection chip reflects high star count: " + hub.collection_text.text)
	app.model.state.profile.card_dex.clear()
	app.model.state.camp.erase("fruit_v4")
	var valid_store := preload("res://scripts/garden_guard/s5_save_store.gd").new()
	check(valid_store.valid(app.model.state), "save store validates new arcade achievements and slot_stats: " + valid_store.error)

	app.close_arcade_hub()
	var before_slots: Array = Lobby.featured()
	Lobby.data()["featured"] = [{"id": "play_pinball", "slot": "hero"},
		{"id": "play_pack", "slot": "side"}, {"id": "play_ball", "slot": "side"}]
	var alternate := preload("res://scripts/garden_guard/s5_arcade_hub.gd").new()
	app.root.add_child(alternate)
	alternate.size = Vector2(1280, 720)
	alternate.enter(app.model, app.art)
	await frames()
	check(alternate.stalls.size() == 9 and alternate.grid.get_child_count() == 6,
		"promoting three ordinary cards leaves six ordinary entries")
	check(alternate.stalls.play_pinball.slot == "hero" and alternate.stalls.play_bubble.kind == "tile",
		"the original hero also has a tile cover")
	var launches: Array[String] = []
	alternate.game_requested.connect(func(id: String, _stage: int): launches.append(id))
	alternate.cta.pressed.emit()
	alternate.stalls.play_pack.action.pressed.emit()
	check(launches == ["play_pinball", "play_pack"], "the swapped CTA and side entrance emit their game IDs")
	var swapped = alternate.stalls.play_pinball
	check(swapped.cover == app.art.texture("s7_lobby_play_pinball"), "a promoted tile uses its full master image")
	alternate.leave()
	alternate.queue_free()
	Lobby.data()["featured"] = before_slots

	var out := FileAccess.open(report, FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions": assertions, "failures": failures}, "\t"))
	out.close()
	print("S7 lobby: %d assertions, %d failures" % [assertions, failures.size()])
	for message in failures:
		print("  FAIL ", message)
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
