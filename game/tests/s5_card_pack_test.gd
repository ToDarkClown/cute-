extends SceneTree

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Opening = preload("res://scripts/card_pack/card_pack_opening.gd")
const CardData = preload("res://scripts/card_pack/card_data.gd")
const Payload = preload("res://scripts/card_pack/pack_payload.gd")
const Collection = preload("res://scripts/garden_guard/s5_card_collection.gd")
const Model = preload("res://scripts/garden_guard/model.gd")

var failures: Array[String] = []
var assertions := 0
var app: Node

func _initialize() -> void:
	# 这条测试要真的切窗口、点机台、等 modal 显示；无头模式下主窗停在 MINIMIZED，
	# 流程会卡在 switch_mode/apply_mode，跑不完也不产出结果。无头时明确跳过而不是挂死。
	if DisplayServer.get_name() == "headless":
		print("S5_CARD_PACK SKIP: 需要真实窗口，请去掉 --headless 运行")
		quit(0)
		return
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message)

func button_input(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position=at
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	root.push_input(event,true)

func drag_input(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position=at
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)

func click_card(card: Control) -> void:
	var at := card.get_global_transform_with_canvas() * (card.size * 0.5)
	button_input(at, true)
	button_input(at, false)

func click_book_button(window: Window, button: Button) -> void:
	var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		window.push_input(event, true)

func press_escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event, true)

func wait_for_state(opening: Control, expected: int) -> bool:
	for attempt in 100:
		if opening.state == expected:
			return true
		await create_timer(0.05).timeout
	return false

func shot(window: Window, name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].get_base_dir().path_join("s5_cards_"+name+".png")
	check(window.get_texture().get_image().save_png(path)==OK,"截图保存失败 "+name)

func activate(host: Node, id: String) -> bool:
	var button := host.find_child(id,true,false) as Button
	check(button!=null,"入口缺失 "+id)
	if button==null:return false
	if button.disabled:
		check(false,"入口不可用 "+id)
		return false
	button.pressed.emit()
	await process_frame
	await process_frame
	if id=="Arcade_play_pack":
		var deadline := Time.get_ticks_msec()+3000
		while not is_instance_valid(app.card_opening) and Time.get_ticks_msec()<deadline:await process_frame
		check(is_instance_valid(app.card_opening),"开包台加载后显示")
		return is_instance_valid(app.card_opening)
	return true

func purge(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file in dir.get_files():
		dir.remove(file)
	for sub in dir.get_directories():
		purge(path.path_join(sub))
	DirAccess.remove_absolute(path)

func run() -> void:
	app=AppScene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	for entry in Collection.catalog():
		if entry.kind=="monster":
			var card:=Collection.make_card(entry,1,app.art)
			check(card.front_texture!=null and String(card.card_id)==entry.id,"current monster art preserves card id "+entry.id)
	purge("user://s5_card_pack_test")
	app.store.folder="user://s5_card_pack_test"
	# 本机主存档里可能已经有卡，先清空图鉴，断言才算得准
	app.model.state.profile.card_dex={}
	app.model.state.profile.card_dex_new=[]
	app.model.state.settings.reduced_motion=false
	app.model.state.settings.large_text=true
	app.model.state.profile.coins=200
	# 真实入口在主窗：桌宠/打字模式下街机是另一套窗口，代表不了主流程
	app.switch_mode("main")
	await process_frame
	await process_frame
	app.s4_menu.play_menu()
	if not await activate(app.modal,"Arcade_play_pack"):finish();return
	await process_frame
	await process_frame
	check(app.card_stage and not app.small_mode() and app.model.state.mode == "main","第 6 台直接开在主窗且不切换存档模式")
	check(app.model.state.camp.activity.is_empty(),"机台没有分数局状态")
	await shot(root,"cabinet")
	# 第 6 台机器直接打开开包台，中间不再有"去开包"那一层
	for i in 6:
		await process_frame
	check(app.card_stage and root==app.current_window() and app.modal.get_parent()==app.root,"开包台位于主窗的全屏层")
	# 只检查节点存在不够：modal 没显示时玩家看到的是主线，之前就是这样漏掉的
	check(app.modal_open and app.modal.visible,"开包台的全屏层真的显示出来了")
	var opening = app.card_opening
	check(is_instance_valid(opening),"开包台已创建")
	if not is_instance_valid(opening):finish();return
	check(opening.size==Vector2(1280,720),"演出使用 1280×720 逻辑尺寸")
	check(opening._stand and opening._payload==null,"进台只是选包，还没购买")
	check(app.model.state.profile.coins==200,"进台不扣费")
	check(opening._balance_label.visible and opening._balance_label.text == "金币 200", "选包界面显示当前金币")
	check(app.modal.find_child("PackCard_normal",true,false)!=null and app.modal.find_child("PackCard_deluxe",true,false)!=null,"三档卡包并排展示在同一个界面里")
	await shot(root,"shop")
	# 三包并排后要先点一个包才会聚焦到中间
	var premium = app.modal.find_child("PackCard_premium",true,false)
	check(premium != null,"高级卡包节点存在")
	if premium == null:finish();return
	app.model.state.profile.coins = 0
	click_card(premium)
	check(opening._hint.visible and opening._hint.text == "还差 29 金币"
		and opening._payload == null and opening._pack == null, "余额不足时在卡桌引导区显示缺少的金币")
	check(opening._hint.mouse_filter == Control.MOUSE_FILTER_IGNORE and not app.toast.text.contains("还差 29 金币"),
		"卡桌提示不拦截选择，也不会出现在主线通知层")
	await shot(root,"pack_funds_warning")
	opening._hint_timer.custom_step(4.1)
	check(opening._hint.text == "点一个卡包", "警示到期后恢复选包引导")
	app.model.state.profile.coins = 200
	click_card(premium)
	check(not opening._hint.visible, "成功选包时立即收起旧提示")
	check(app.model.state.profile.coins == 171 and opening._balance_label.text == "金币 171", "点选高级包立即扣除 29 金币并更新余额")
	var cost: Node = opening.find_child("CardPackCoinCost", true, false)
	check(cost != null and cost.get_node("ResourceFloat/Value").text == "-29金币", "扣费同时播放减金币飘字")
	var disk: Dictionary = app.store.load_state()
	check(disk.profile.coins == 171 and disk.profile.card_dex.size() == 5 and disk.profile.has("card_pack_pending"), "选包时保存已扣费的待翻卡包")
	check(disk.profile.card_pack_pending.price == 29, "存档记录实际扣除的包价")
	check(disk.profile.card_dex_new.size() == 5 and disk.mode == "main", "首包五张新卡和主线模式写入存档")
	await create_timer(0.55).timeout
	check(opening._pack != null and opening._pack.input_enabled,"点包后卡包聚焦到中间")
	# 起点与终点都在卡包外，且不与封口同高。
	var swipe_start := Vector2(128, 118)
	for delta in [Vector2(110, 0), Vector2(-102, 0), Vector2(40, 155)]:
		button_input(swipe_start, true)
		drag_input(swipe_start + delta)
		button_input(swipe_start + delta, false)
		check(opening.state==opening.State.WAIT_TEAR and app.model.state.profile.coins==171,"短拖、反向和纵向拖动不撕开，也不再扣费")
	# 有些快速拖动先收到按下和松开，松开位置仍应完成手势。
	button_input(swipe_start, true)
	button_input(swipe_start + Vector2(180, 12), false)
	if opening._payload == null:finish();return
	var first_payout: int = opening._payload.meta.coin_total
	var first_balance := 171 + first_payout
	check(first_payout > 0, "首包五张新卡也计算金币")
	for card in opening._payload.cards:
		check(Collection.has_cell(disk.profile.card_dex, String(card.card_id), card.star), "首包各星级卡位可从磁盘恢复")
	check(await wait_for_state(opening, opening.State.WAIT_SELECTION),"空白处拖动可以撕尽并飞出五张卡")
	await shot(root,"fan")
	var first: Control = opening._cards[0]
	click_card(first)
	check(await wait_for_state(opening, opening.State.WAIT_SELECTION) and first.is_revealed and first.is_inspecting,"部分翻开时卡片可悬停检视")
	if not await activate(app.modal,"PackAction"):finish();return
	check(await wait_for_state(opening, opening.State.RESULTS),"一键翻开后进入结果态")
	for card in opening._cards:
		check(card.is_revealed and card.is_inspecting and card.live,"所有卡翻开后保留实时渲染和检视")
		check(card._glow.get_theme_stylebox("panel").shadow_color.a > 0.0,"所有卡翻开后保留稀有度光效")
		check(card.data.coin_value == Collection.PAYOUTS[card.data.star - 1] and card._price_row.visible, "首次获得的卡显示该星级金币")
	var hover_at := first.get_global_transform_with_canvas() * Vector2(70, 96)
	root.warp_mouse(hover_at)
	await create_timer(0.2).timeout
	check(first._tilt.length() > 0.15,"结算态鼠标移到卡面会倾斜")
	click_card(first)
	await create_timer(0.25).timeout
	check(first.scale.x > 1.0 and opening._focused,"全部翻开后仍能点卡放大")
	click_card(first)
	check(await wait_for_state(opening, opening.State.RESULTS) and first.scale.x < 1.0 and opening._finish_bar.visible,"再次点击后回到扇形和结算按钮")
	opening.skip_to_results()
	opening.skip_to_results()
	check(app.model.state.profile.coins == first_balance, "跳过不重复结算")
	check(opening.find_child("CardPackCoinReward", true, false) != null, "首包结算也显示金币飘字")
	await shot(root,"results")
	if not await activate(app.modal,"CardPackDex"):finish();return
	await check_book(root, "arcade")
	check(app.flush_save() and app.store.load_state().profile.card_dex_new.is_empty(), "打开小游戏图鉴后新卡标记清除并保存")
	press_escape()
	await process_frame
	check(opening._finish_bar.visible and first.is_inspecting and app.card_stage, "图鉴 Esc 返回到可检视的翻卡结果")
	opening._on_replay()
	await process_frame
	await process_frame
	var again = app.card_opening
	check(is_instance_valid(again) and again!=opening and again._payload==null,"再来一包回到新的选包台")
	check(app.model.state.profile.coins == first_balance, "返回选包不会自动购买")
	var second_balance := first_balance - int(Collection.PACKS.normal.price)
	var second: Control = again.find_child("PackCard_normal", true, false)
	var saved_profile: Dictionary = app.model.state.profile.duplicate(true)
	var save_folder: String = app.store.folder
	app.store.folder=save_folder.path_join("save.json")
	click_card(second)
	app.store.folder=save_folder
	check(again.state==again.State.WAIT_TEAR and again._pack==null and again._payload==null and app.model.state.profile==saved_profile,"购买落盘失败时留在选包台，且不变更卡片与金币")
	check(again._hint.visible and again._hint.text == "保存失败，购买已撤销", "存档失败时在卡桌上说明购买已撤销")
	click_card(second)
	await create_timer(0.45).timeout
	var pending: Dictionary = app.store.load_state().profile.card_pack_pending
	var purchased_id: StringName = again._payload.pack_id
	check(app.model.state.profile.coins == second_balance and again._payload.meta.coin_total > 0, "有返还的卡包选中时也只扣包价")
	press_escape()
	await process_frame
	await process_frame
	check(app.model.state.profile.coins == second_balance and app.store.load_state().profile.coins == second_balance, "未翻牌退出时余额保留扣费结果")
	app.model.state = app.store.load_state()
	if not await activate(app.modal,"Arcade_play_pack"):finish();return
	again = app.card_opening
	check(await wait_for_state(again, again.State.WAIT_TEAR) and again._payload.pack_id == purchased_id, "读档后重新进入机台继续打开同一包")
	check(Collection.pending_record(again._payload) == pending and app.model.state.profile.coins == second_balance, "恢复原卡牌与返还金额，只扣一次包价")
	if not await activate(app.modal,"PackAction"):finish();return
	check(await wait_for_state(again, again.State.WAIT_SELECTION),"撕开按钮可以打开已购买的卡包")
	check(app.model.state.profile.coins == second_balance, "撕包后余额仍为扣费后的金额")
	for card in again._cards:
		if card == again._cards.back():
			app.store.folder = save_folder.path_join("save.json")
		click_card(card)
		var expected: int = again.State.RESULTS if card == again._cards.back() else again.State.WAIT_SELECTION
		check(await wait_for_state(again, expected) and card.is_revealed,"逐张翻卡可以到达结果")
		check(app.model.state.profile.coins == second_balance, "部分翻牌和结算保存失败时都未加金币")
	app.store.folder = save_folder
	check(again._action.visible and again._hint.visible and again._hint.text.contains("尚未入账"), "最后一张翻开后，保存失败提示出现在重试按钮上方")
	check(again._hint.get_rect().end.y < again._action.position.y, "结算警示与重试按钮留有间距")
	await shot(root,"pack_settle_warning")
	check(again.get_node_or_null("CardPackResultLight") == null, "保存失败时不播放结算特效")
	if not await activate(app.modal,"PackAction"):finish();return
	check(again._cards.all(func(card):return card.is_inspecting and card.live),"逐张翻完也保留实时检视")
	var replay_payload: Resource = again._payload
	var awarded: int = replay_payload.meta.coins_awarded
	var reward: Node = again.find_child("CardPackCoinReward", true, false)
	check(awarded == replay_payload.meta.coin_total, "本包到账金币等于五张卡的金额之和")
	var shown: int = awarded - again._coins_left_to_show
	check(reward != null and shown < awarded and reward.get_node("ResourceFloat/Value").text == "+%d金币" % shown, "逐张翻完后飘字从零滚动到实收金币")
	check(again._balance_label.text == "金币 %d" % (second_balance + shown), "卡包余额与飘字同步增长")
	again.skip_to_results()
	var settled: Dictionary = app.store.load_state()
	check(settled.profile.coins == second_balance + awarded and app.model.state.profile.coins == settled.profile.coins and not settled.profile.has("card_pack_pending"), "翻完后奖励只入账一次且已保存")
	await create_timer(0.85).timeout
	check(again._balance_label.text == "金币 %d" % settled.profile.coins and reward.get_node("ResourceFloat/Value").text == "+%d金币" % awarded, "滚动结束后余额和飘字均显示实收结果")
	press_escape()
	await process_frame
	await process_frame
	check(not app.small_mode() and not app.card_stage and app.modal.find_child("Arcade_play_pack", true, false) != null, "按一次 Esc 回到主线小游戏菜单")
	app.s4_menu.achievements()
	if not await activate(app.modal,"CardDex"):finish();return
	await check_book(root, "main")
	await check_reduced_skip(replay_payload)
	await check_legendary_reveal()
	app.close_modal()
	await check_result_feedback()
	var shortcuts: Node = app.main_view.find_child("BattleShortcuts", true, false)
	var main_dex := shortcuts.get_child(3) as Button
	check(main_dex.text == "图鉴", "主战场保留图鉴快捷入口")
	main_dex.pressed.emit()
	await process_frame
	check(app.modal.find_child("CardDexBook",true,false) != null, "主战场图鉴直接打开卡牌书")
	app.switch_mode("garden")
	await process_frame
	await check_companion_exit("garden")
	app.s4_menu.garden_menu("图鉴")
	await check_book(app.companion_menu, "companion")
	app.switch_mode("pet")
	await process_frame
	await check_companion_exit("pet")
	app.s4_menu.pet_menu()
	for button in app.modal.find_children("*", "Button", true, false):
		if button.text == "卡牌图鉴":
			button.pressed.emit()
			break
	await process_frame
	var pet_book: Node = app.modal.find_child("CardDexBook", true, false)
	check(pet_book != null and pet_book.skin == "companion", "桌宠菜单打开同一本小窗卡牌书")
	await check_book(app.companion_menu, "companion")
	app.model.state.settings.reduced_motion = true
	app.s4_menu.card_dex()
	await process_frame
	var static_book: Node = app.modal.find_child("CardDexBook", true, false)
	static_book.turn(1)
	check(static_book.spread == 1 and static_book._turn == null, "减少动态效果时直接换页")
	await check_page_completion_fx()
	check_economy()
	finish()

func check_book(window: Window, skin: String) -> void:
	await process_frame
	var book: Node = app.modal.find_child("CardDexBook", true, false)
	check(book != null and book.skin == skin, "入口使用相应风格的卡牌书 " + skin)
	if book == null:
		return
	check(book.spread == 0 and book._leaves.size() == 2 and book._previous.disabled, "一星书页左右并排，首页不能往前翻")
	if skin != "arcade":
		var returns: Array[Node] = app.modal_actions.get_children().filter(func(node): return node is Button and node.text.begins_with("返回"))
		check(returns.size() == 1, "图鉴底部只显示一个返回按钮 " + skin)
	if skin == "companion":
		await process_frame
		var scroll: ScrollContainer = app.companion_menu_scroll
		check(app.modal_actions.is_ancestor_of(book._next) and not scroll.is_ancestor_of(book._next), "小窗翻页固定在正文下方")
		check(book._next.get_global_rect().position.y >= scroll.get_global_rect().end.y and app.active_box.get_global_rect().encloses(book._next.get_global_rect()), "小窗无需滚动即可点到翻页按钮")
	for side in 2:
		var content: VBoxContainer = book._leaves[side].get_node("Content")
		check(content.get_child(0).text.begins_with("★ "), "同一星级卡片放在同一跨页")
		check(content.get_child(1).get_child_count() == Collection.PAGE_SIZE, "每页保留原收藏分组及卡位")
		check(content.get_node_or_null("Claim") == null, "图鉴各入口只显示收藏")
	await shot(window, "dex_" + skin)
	click_book_button(window, book._next)
	check(book._turn != null and book._next.disabled, "点击下一页启动动画 " + skin)
	if book._turn != null:
		book._turn.pause()
		book._turn.custom_step(0.1)
		check(book._leaves[1].scale.x < 1.0, "下一页从右向书脊翻动 " + skin)
		if skin == "arcade":
			await shot(window, "dex_turn")
		book._turn.play()
	await create_timer(0.43).timeout
	check(book.spread == 1 and book._summary.text.begins_with("2 星"), "动画完成后显示二星跨页 " + skin)
	click_book_button(window, book._previous)
	check(book._turn != null and book._previous.disabled, "点击上一页启动动画 " + skin)
	if book._turn != null:
		book._turn.custom_step(0.1)
		check(book._leaves[0].scale.x < 1.0, "上一页从左向书脊翻动 " + skin)
	await create_timer(0.43).timeout
	check(book.spread == 0 and book._previous.disabled, "可以返回最初的跨页 " + skin)

func check_reduced_skip(payload: Resource) -> void:
	var replay := Opening.new()
	replay.reduced_motion = true
	root.add_child(replay)
	check(replay.open_pack(payload), "直接打开已结算的卡包")
	await process_frame
	check(replay.state == replay.State.WAIT_TEAR, "独立开包入口进入等待撕包")
	payload.meta.coins_awarded = 42
	check(replay.find_child("CardPackCoinReward", true, false) == null, "翻完之前没有领奖飘字")
	replay.skip_to_results()
	replay.skip_to_results()
	var reward := replay.find_child("CardPackCoinReward", true, false)
	check(reward != null and reward.get_node("ResourceFloat/Value").text == "+42金币", "全部翻完后用金币增加样式显示金额")
	check(replay.find_children("CardPackCoinReward", "Control", false, false).size() == 1, "重复打开结果只显示一次飘字")
	check(replay.state == replay.State.RESULTS, "直接跳到结果仍显示全部正面")
	check(replay._cards.all(func(card):return card.is_revealed and card.visible), "立即跳过也能翻开所有卡")
	root.remove_child(replay)
	replay.queue_free()

func check_result_feedback() -> void:
	for result in [[0, 0], [99, 1], [100, 2], [200, 2], [201, 3]]:
		var card_value: int = result[0]
		var tier: int = result[1]
		var opening := Opening.new()
		var payload := Payload.new()
		payload.pack_id = StringName("feedback_%d" % card_value)
		payload.meta.coin_total = card_value
		# 集齐奖励也滚入余额，彩光门槛仍以卡片总价为准。
		payload.meta.coins_awarded = card_value + (30 if card_value == 200 else 0)
		var card := CardData.new()
		card.front_texture = app.art.portrait("bigmouth")
		payload.cards.append(card)
		var cues: Array[AudioStream] = []
		var pitches: Array[float] = []
		opening.cabinet_sound_hook = func(stream: AudioStream, pitch: float) -> void:
			cues.append(stream)
			pitches.append(pitch)
		var aliases: Array[String] = []
		opening.sound_hook = func(alias: String) -> void: aliases.append(alias)
		opening.set_coin_balance(500 + payload.meta.coins_awarded)
		root.add_child(opening)
		opening.open_pack(payload)
		await process_frame
		check(opening.get_node_or_null("CardPackResultLight") == null and cues.is_empty(), "翻完之前不播放结算特效 %d" % card_value)
		opening.skip_to_results()
		opening.skip_to_results()
		var light := opening.get_node("CardPackResultLight") as ColorRect
		var material := light.material as ShaderMaterial
		check(material.get_shader_parameter("tier") == tier and light.size == opening.size, "结算特效覆盖演出台并按卡片总价分档 %d" % card_value)
		check(light.mouse_filter == Control.MOUSE_FILTER_IGNORE and opening.is_ancestor_of(light), "结算特效不影响卡片点击")
		if tier == 0:
			check(aliases.count("results") == 1 and cues.is_empty(), "零返还保留原结算音效并只播放一次")
		else:
			check(cues == [Opening._cabinet_sounds.clip(Opening.RESULT_CUES[tier])], "结算档位播放对应机台音效一次 %d" % card_value)
		if card_value == 201:
			await create_timer(0.28).timeout
			await shot(root, "jackpot_rainbow")
			var tick := Opening._cabinet_sounds.clip("coin_count")
			check(cues.count(tick) > 1 and pitches.back() > pitches[1], "数字增长时播放水果机金币声并逐渐提高音高")
			await create_timer(0.32).timeout
			await shot(root, "jackpot_rainbow_later")
		opening.close_opening()
		check(opening.get_node_or_null("CardPackResultLight") == null, "离开结算立即收起彩光")
		root.remove_child(opening)
		opening.queue_free()

func check_companion_exit(mode: String) -> void:
	app.s4_menu.play_menu()
	if not await activate(app.modal, "Arcade_play_pack"):
		return
	var opening: Control = app.card_opening
	check(is_instance_valid(opening) and app.current_window() == root and app.model.state.mode == mode, "小窗开包仍保留模式 " + mode)
	check(await wait_for_state(opening, opening.State.WAIT_TEAR) and opening._payload == null, "退出前停留在选包台 " + mode)
	var balance: int = app.model.state.profile.coins
	var back := opening.find_child("CardPackExit", true, false) as Button
	check(back != null and back.visible and back.text == "退出小游戏", "开包台右上角显示退出小游戏")
	if back == null:
		return
	click_book_button(root, back)
	await process_frame
	await process_frame
	check(not app.card_stage and app.model.state.mode == mode and app.companion_menu.visible, "从开包台返回原小窗小游戏菜单 " + mode)
	check(app.model.state.profile.coins == balance, "没有点选卡包时退出不扣金币 " + mode)

func check_legendary_reveal() -> void:
	var opening := Opening.new()
	root.add_child(opening)
	var payload := Payload.new()
	payload.pack_id = &"legendary_regression"
	for stars in [5, 2]:
		var data := CardData.new()
		data.star = stars
		data.front_texture = app.art.portrait("bigmouth")
		payload.cards.append(data)
	for bulk in [false, true]:
		check(opening.open_pack(payload), "打开传说卡测试卡包")
		check(await wait_for_state(opening, opening.State.WAIT_TEAR), "可撕开传说卡测试卡包")
		opening._advance()
		check(await wait_for_state(opening, opening.State.WAIT_SELECTION), "进入传说卡翻牌台")
		if not bulk:
			click_card(opening._cards[0])
			var flip: Tween = opening._cards[0]._flip_tween
			if flip != null:
				flip.custom_step(0.23)
			check(opening.state == opening.State.CARD_FLIPPING and opening._reveal._charge_tween != null and opening._reveal.visible, "五星卡翻到侧边时播放金光蓄力")
			opening.skip_to_results()
			check(opening.state == opening.State.RESULTS and not opening._reveal.visible, "跳过蓄力立即收起特效")
		else:
			opening._advance()
			for attempt in 60:
				if not opening._bulk_effects.is_empty():
					break
				await create_timer(0.025).timeout
			check(not opening._bulk_effects.is_empty(), "一键翻开播出传说演出")
			if not opening._bulk_effects.is_empty():
				var effect: Control = opening._bulk_effects[0]
				effect._tween.custom_step(1.03)
				check(effect.visible and not is_instance_valid(opening._finish_bar), "传说演出仍在播放时不显示结算按钮")
			check(await wait_for_state(opening, opening.State.RESULTS) and opening._bulk_effects.is_empty(), "演出结束后再进入结算")
		opening.close_opening()
	root.remove_child(opening)
	opening.queue_free()

func check_page_completion_fx() -> void:
	app.close_modal()
	app.switch_mode("main")
	var profile: Dictionary = app.model.state.profile
	var pages: Array = Collection.dex_pages()
	profile.card_dex = {}
	profile.card_dex_new = []
	profile.card_dex_completed_seen = []
	for index in [0, 2]:
		for cell in pages[index]:
			if not profile.card_dex.has(cell.id):
				profile.card_dex[cell.id] = {"stars": [], "best_star": int(cell.star), "count": 1}
			var record: Dictionary = profile.card_dex[cell.id]
			if not cell.star in record.stars:
				record.stars.append(cell.star)
				record.best_star = maxi(record.best_star, cell.star)
	var balance: int = profile.coins
	var claimed: Array = profile.card_dex_pages.duplicate()
	app.model.state.settings.reduced_motion = false
	app.s4_menu.dex_spread = 0
	app.s4_menu.card_dex()
	for frame in 6:
		await process_frame
	var book: Node = app.modal.find_child("CardDexBook", true, false)
	var effect: Control = book._leaves[0].get_node_or_null("PageCompletionReveal")
	check(effect != null and effect.visible and effect._rings[2].visible, "首次打开已完成的图鉴页触发同款紫卡三层冲击波")
	if effect != null:
		check(effect._rings[0].position.is_equal_approx(book._leaves[0].size * Vector2(0.5, 0.45)), "图鉴布局完成后特效从完成页内发出")
	check(book._leaves[1].get_node_or_null("PageCompletionReveal") == null and profile.card_dex_completed_seen == [0], "未完成的同跨页不触发")
	check(book._leaves[0].get_node_or_null("Content/Claim") == null, "集齐的图鉴页也没有领金币按钮")
	await shot(root, "dex_complete_reveal")
	click_book_button(root, book._next)
	await create_timer(.48).timeout
	check(profile.card_dex_completed_seen == [0, 2] and book._leaves[0].get_node_or_null("PageCompletionReveal") != null, "翻到另一完成页时独立触发")
	check(profile.coins == balance and profile.card_dex_pages == claimed, "播放图鉴特效不发奖也不修改领取状态")
	check(app.flush_save() and app.store.load_state().profile.card_dex_completed_seen == [0, 2], "完成页首看标记可以从磁盘恢复")
	app.switch_mode("pet")
	app.s4_menu.dex_spread = 0
	app.s4_menu.card_dex()
	for frame in 6:
		await process_frame
	book = app.modal.find_child("CardDexBook", true, false)
	check(book.find_child("PageCompletionReveal", true, false) == null and profile.card_dex_completed_seen == [0, 2], "换入口重开完成页不重播")
	var old: Dictionary = app.model.state.duplicate(true)
	old.profile.erase("card_dex_completed_seen")
	check(app.store.valid(old) and app.model.migrate(old).profile.card_dex_completed_seen.is_empty(), "没有首看记录的旧存档可以迁移")

func check_economy() -> void:
	seed(20261122)
	var model := Model.new()
	model.state=model.fresh()
	var profile: Dictionary=model.state.profile
	profile.coins=1000
	var entries:=Collection.catalog()
	check(entries.size()==15,"八位守卫和七位来客")
	for entry in entries:
		if entry.id!="bigmouth":profile.card_dex[entry.id]={"best_star":1,"count":1}
	for attempt in 40:
		var before: int=profile.coins
		var pack:=Collection.collect(model,app.art,"deluxe",StringName(str(attempt)))
		var refund:=0
		for card in pack.cards:
			check(card.star>=2 and card.front_texture!=null,"豪华卡星级及立绘有效")
			check(Collection.has_cell(profile.card_dex, String(card.card_id), card.star), "每次抽到的星级都登记到相应卡位")
			var paid: int = Collection.PAYOUTS[card.star - 1]
			check(card.coin_value == paid, "卡面金币数量与实际返还一致")
			refund += paid
		check(pack.meta.coin_total == refund and not pack.meta.has("guard_bonus") and profile.coins == before, "只计算五张牌按星级返还的金币")
	# 每包有五次抽牌，返还率按整包计算。
	check(Collection.PACKS.normal.price == 19 and Collection.PACKS.premium.price == 29 and Collection.PACKS.deluxe.price == 59,
		"普通、高级、豪华卡包使用设定包价")
	check(Collection.PAYOUTS == [2, 5, 8, 28, 66], "三档共用新的每星返币额")
	var deluxe_weights: Array = Collection.PACKS.deluxe.weights
	check(deluxe_weights[0] == 0 and deluxe_weights[1] < 30, "豪华包保证至少二星并提高三星及以上的概率")
	for entry in Collection.PACKS.values():
		var total_weight := 0
		var weighted_payout := 0
		for i in Collection.PAYOUTS.size():
			total_weight += int(entry.weights[i])
			weighted_payout += int(entry.weights[i]) * int(Collection.PAYOUTS[i])
		check(total_weight == 100, "卡包星级权重合计为 100")
		check(5 * weighted_payout == 100 * int(entry.price), "%s平均返还等于售价" % entry.name)
	var pack := Collection.collect(model, app.art, "normal", &"legacy_pending")
	model.state.profile.card_pack_pending = Collection.pending_record(pack)
	var legacy: Dictionary = model.state.profile.card_pack_pending
	var previous_total := 0
	for card in legacy.cards:
		card.coins = Collection.PREVIOUS_PAYOUTS[int(card.star) - 1]
		previous_total += int(card.coins)
	check(app.store.valid(model.state) and Collection.restore_pending(legacy, app.art).meta.coin_total == previous_total,
		"调价前已购买的待翻包按原金额结算")
	legacy.erase("price")
	legacy.bonus = 30
	var legacy_total := 0
	for i in legacy.cards.size():
		var card: Dictionary = legacy.cards[i]
		card.coins = 0 if i == 0 else Collection.LEGACY_DUPLICATE_PAYOUTS[int(card.star) - 1]
		legacy_total += Collection.PAYOUTS[int(card.star) - 1] if i == 0 else int(card.coins)
	check(app.store.valid(model.state), "旧版未翻卡包含零金额和收藏奖励时仍可读档")
	var restored := Collection.restore_pending(legacy, app.art)
	check(restored.meta.price == 20 and restored.meta.coin_total == legacy_total and not restored.meta.has("guard_bonus"),
		"旧卡包恢复历史包价和已记录金额，补齐零金额，集齐奖励不计入结算")
	var old: Dictionary=app.model.state.duplicate(true)
	old.profile.erase("card_dex")
	old.profile.erase("card_dex_new")
	check(app.store.valid(old),"旧 S5 档可校验")
	old.profile.card_dex={"slimelet":{"count":1,"best_star":5}}
	check(not app.store.valid(old),"派生怪物不能出现在图鉴存档")

func finish() -> void:
	var report := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures}))
	report.close()
	print("S5_CARD_PACK ",assertions," assertions ",failures)
	quit(0 if failures.is_empty() else 1)
