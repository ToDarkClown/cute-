extends "res://tests/s5_campaign_test.gd"
## P2/C01. Exercise the real tree and its normal mouse and keyboard input.
## From tools: run_s5_runtime.run("s7_talent_preview_test", extra=("--preview",), timeout=45)
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Pointer := preload("res://tests/s7_talent_input.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var app: Node
var shots: Array[String] = []
var returns := 0
var output: String


func frames(n := 5) -> void:
	for i in n:
		await process_frame


func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var file := output.get_base_dir().path_join(name + ".png")
	check(root.get_texture().get_image().save_png(file) == OK, "截图：" + name)
	shots.append(name)


func return_to_origin() -> void:
	returns += 1
	app.close_modal()


func key(code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.shift_pressed = shift
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func fits(tree: Control, id: String) -> void:
	var tip = tree.tip
	var rect: Rect2 = tip.get_global_rect()
	check(tip.visible and tree.map.get_global_rect().grow(.1).encloses(rect),
			"%s 逐级预览完整可见，矩形 %s / %s" % [id, rect, tree.map.get_global_rect()])
	check(not rect.intersects(tree.buttons[id].get_global_rect()), id + " 不遮挡选中节点")
	if tip.current.visible:
		var left: Rect2 = tip.owned_box.get_global_rect()
		var right: Rect2 = tip.future_box.get_global_rect()
		var cost: Rect2 = tip.price.get_global_rect()
		check(left.end.x < right.position.x and left.grow(.1).encloses(tip.total.get_global_rect())
				and right.grow(.1).encloses(tip.future.get_global_rect()), id + " 当前和升级后分栏完整")
		check(cost.position.y > right.end.y and rect.grow(.1).encloses(cost), id + " 消耗单列在对比栏下方")
		for condition in [tip.gate, tip.prerequisite, tip.next_rank, tip.no_gate]:
			if condition.visible:
				var row: Rect2 = condition.get_global_rect()
				check(row.end.x < cost.position.x and row.position.y > left.end.y and rect.grow(.1).encloses(row),
						id + " 条件不穿过对比栏或价格：" + condition.text)
	if tip.ladder.visible:
		check(rect.grow(.1).encloses(tip.ladder.get_global_rect()), id + " 等级列表留在面板内")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args or not "--preview" in args:
		quit(2)
		return
	output = args[0]
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(18)
	root.size = Vector2i(1280,720)
	app.close_modal()
	var m = app.model
	var original: Dictionary = m.state.battle.duplicate(true)
	var profile: Dictionary = m.state.profile.duplicate(true)
	var entry := app.main_view.find_child("TalentButton",true,false) as Button
	check(entry != null and entry.is_visible_in_tree(), "主界面保留正式天赋树入口")
	if entry == null:
		quit(1)
		return
	Pointer.click(entry)
	await frames(10)
	var tree = app.modal.find_child("TalentTree",true,false)
	if tree == null:
		push_error("主界面鼠标点击未打开天赋树")
		quit(1)
		return
	Pointer.click(tree.buttons.bark)
	await frames(7)
	var tip = tree.tip
	check(tree.selected == "bark" and tip.ladder.visible and tip.ranks.size() == 24, "单击硬皮查看五级")
	check("第 6 关" in tip.gate.text and "未达成" in tip.gate.text and "守望" in tip.prerequisite.text
			and "未达成" in tip.prerequisite.text, "关卡和前置分别显示")
	check("+4" in tip.future.text and "+20" in tip.ranks[23].text and "第 250 关" in tip.ranks[21].text, "硬皮当前、一级和五级累计效果")
	check(profile == m.state.profile and original == m.state.battle, "浏览不改档案或战斗")
	fits(tree, "bark")
	capture("talent-gate")
	Pointer.click(tree.buttons.bark, true)
	check(m.state.profile.coins == profile.coins, "锁定双击不扣钱")
	app.close_modal()

	m.add_coins(100000)
	m.preview_growth_after = 300
	app.observed_coins = m.state.profile.coins
	app.clear_notice()
	profile = m.state.profile.duplicate(true)
	app.s4_menu.talents(return_to_origin, "返回目标", "healer", true)
	await frames(9)
	tree = app.modal.find_child("TalentTree",true,false)
	check(tree.read_only and tree.selected == "spec_healer" and tree.tip.ladder.visible, "按伙伴 ID 定位医师而非默认专精")
	check(m.growth_offer("spec_healer").ready, "只读验证拥有充足金币和已满足门槛")
	Pointer.click(tree.buttons.spec_healer, true)
	tree.buttons.spec_healer.grab_focus()
	key(KEY_ENTER,true)
	await frames(6)
	check(m.state.profile == profile and m.state.battle == original, "预览双击与 Shift 回车均不购买")
	check("+2" in tree.tip.ranks[7].text and "+4" in tree.tip.ranks[11].text
			and "+6" in tree.tip.ranks[15].text, "指定伙伴一二三星累计值")
	capture("talent-healer-preview")
	key(KEY_ESCAPE)
	await frames()
	check(returns == 1 and not app.modal_open, "Esc 仅回原页一次")
	app.s4_menu.talents(return_to_origin, "返回结算", "spec_mushroom", true)
	await frames(8)
	tree = app.modal.find_child("TalentTree",true,false)
	check(tree.selected == "spec_mushroom", "精确专精 ID 也可定位")
	Pointer.click(app.modal.find_child("TalentReturn",true,false))
	await frames()
	check(returns == 2 and not app.modal_open, "鼠标单击返回结算一次")

	m.state.settings.large_text = true
	m.state.settings.reduced_motion = true
	app.refresh_text_size()
	app.s4_menu.talents()
	await frames(9)
	tree = app.modal.find_child("TalentTree",true,false)
	for id in tree.buttons:
		tree.focus_node(id)
		await frames(5)
		fits(tree, id)
		var maximum: int = m.Growth.items()[id].levels.size()
		if maximum > 1:
			check(tree.tip.ladder.visible, id + " 大字号逐级变化可见")
			for rank in range(1,maximum+1):
				var step: Dictionary = m.Growth.level(id,rank)
				var displayed_price: String = m.Economy.format(step.cost)
				check(tree.tip.ranks[rank*4+2].text == displayed_price, id + " 真实等级报价 " + str(rank))
			# The same live renderer against isolated profile copies for each intermediate state.
			for owned in range(1,maximum):
				var fixture: Dictionary = m.state.profile.duplicate(true)
				fixture.growth_ranks[id] = owned
				fixture.coins = 0
				var quote: Dictionary = m.Growth.offer(fixture,id)
				tree.tip.show_talent(id,tree.tip.title.text,quote,0,true)
				tree.queue_tip_layout()
				await frames(5)
				fits(tree,id)
	tree.focus_node("bark")
	tree.zoom_center(3.0)
	await frames(6)
	fits(tree, "bark")
	check(profile == m.state.profile and original == m.state.battle, "遍历所有天赋和伙伴不改档案快照")
	tree.reset_view()
	await frames()
	var before: int = m.state.profile.coins
	var cost: int = m.growth_offer("roots").price
	Pointer.click(tree.buttons.roots, true)
	await frames()
	check(m.Growth.rank(m.state.profile,"roots") == 1 and m.state.profile.coins == before-cost,
			"正常入口双击按真实报价扣款一次")
	check("已满级" in tree.tip.progress_title.text and not tree.tip.current.visible, "满级不显示多余下一级")
	check(tree.debit.visible and tree.debit.text == "−%s 金币" % m.Economy.format(before - m.state.profile.coins)
			and tree.debit.get_global_rect().end.x < tree.balance.get_global_rect().position.x
			and not tree.debit.get_global_rect().intersects(tree.map.get_global_rect()),
			"减动模式按实际扣款列账，在余额左侧，不占用树内空间")
	Pointer.move(root, Pointer.center(tree.buttons.watch))
	await frames(7)
	check(tree.hovered == "watch" and tree.tip.total.text == "尚未解锁"
			and "扎根" in tree.tip.prerequisite.text and "已达成" in tree.tip.prerequisite.text
			and "+15%" in tree.tip.future.text and "治疗 +1" in tree.tip.future.text,
			"只悬停守望：已达成扎根，未购买，右栏显示实际一级效果")
	fits(tree, "watch")
	capture("talent-watch-hover")
	before = m.state.profile.coins
	Pointer.click(tree.buttons.watch, true)
	await frames(8)
	check(tree.debit.visible and tree.debit.text == "−%s 金币" % m.Economy.format(before - m.state.profile.coins)
			and tree.find_children("TalentDebit", "Label", true, false).size() == 1
			and app.resource_badges.get_child_count() == 0,
			"连续激活只更新单条扣款，不重复飘字")
	check("已达成" in tree.tip.next_rank.text and "15%" in tree.tip.total.text and "治疗 +2" in tree.tip.future.text,
			"旧等级与新等级合并展示，同时显示上一级状态")
	fits(tree,"watch")
	capture("talent-watch-large")
	await create_timer(2.15).timeout
	await frames(3)
	check(not tree.debit.visible and tree.balance.text == "金币 %s" % m.Economy.format(m.state.profile.coins),
			"短时扣款自动收起，余额保留")
	var funds: int = m.state.profile.coins
	m.state.profile.coins = 0
	tree.focus_node("spec_longneck")
	await frames(7)
	Pointer.click(tree.buttons.spec_longneck, true)
	await frames()
	check("还差" in tree.tip.price.text and "已达成" in tree.tip.gate.text and m.Growth.rank(m.state.profile,"spec_longneck") == 0,
			"只缺金币不能购买")
	fits(tree, "spec_longneck")
	check(not tree.debit.visible, "金币不足时不生成扣款提示")
	capture("talent-insufficient")
	m.state.profile.coins = funds
	check(m.state.battle == original, "档案购买没有重建当前出征快照")
	app.close_modal()
	check(app.s4_menu.can_open_growth_garden(), "首波准备阶段可使用原小院入口")
	for phase in ["battle", "goal", "reward"]:
		m.state.battle.phase = phase
		app.s4_menu.open_growth_garden()
		check(m.state.mode == "main" and not app.manage_open(), phase+" 不离开战斗")
	m.state.battle.phase = original.phase
	app.queue_free()
	await frames(8)
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"images":shots}, "\t"))
	file.close()
	print("Talent preview: ",assertions," checks, ",failures.size()," failed")
	quit(0 if failures.is_empty() else 1)
