extends SceneTree

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Opening = preload("res://scripts/card_pack/card_pack_opening.gd")
const CardData = preload("res://scripts/card_pack/card_data.gd")
const CardArt = preload("res://scripts/card_pack/card_art.gd")
const CardView = preload("res://scripts/card_pack/card_view.gd")
const Payload = preload("res://scripts/card_pack/pack_payload.gd")
const RewardStyle = preload("res://scripts/card_pack/reward_style.gd")
const Collection = preload("res://scripts/garden_guard/s5_card_collection.gd")
const Model = preload("res://scripts/garden_guard/model.gd")

var failures: Array[String] = []
var environment_notes: Array[String] = []
var assertions := 0
var economy := {}
var portraits := {}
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

func hover_input(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	root.push_input(event, true)

func click_card(card: Control) -> void:
	var at := card.get_global_transform_with_canvas() * (card.size * 0.5)
	button_input(at, true)
	button_input(at, false)

func click_book_button(window: Window, button: Control) -> void:
	click_book_point(window, button.get_global_transform_with_canvas() * (button.size * 0.5))

func click_book_point(window: Window, at: Vector2) -> void:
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
	check_portraits()
	for entry in Collection.catalog():
		if entry.kind=="monster":
			var card:=Collection.make_card(entry,1,app.art)
			check(card.front_texture!=null and String(card.card_id)==entry.id,"current monster art preserves card id "+entry.id)
	purge("user://s5_card_pack_test")
	app.store.folder="user://s5_card_pack_test"
	# 本机主存档里可能已经有卡，先清空图鉴，断言才算得准
	app.model.state.profile.card_dex={}
	app.model.state.profile.card_dex_new=[]
	app.model.state.profile.card_pity.deluxe = 11
	app.model.state.settings.reduced_motion=false
	app.model.state.settings.large_text=true
	app.model.state.profile.coins=20000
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
	check(app.model.state.profile.coins==20000,"进台不扣费")
	check(opening._balance_label.visible and opening._balance_label.text == "金币 20,000", "选包界面显示当前金币")
	check(app.modal.find_child("PackCard_normal",true,false)!=null and app.modal.find_child("PackCard_deluxe",true,false)!=null,"三档卡包并排展示在同一个界面里")
	for style in ["normal", "premium", "deluxe"]:
		var pack := opening.find_child("PackCard_" + style, true, false) as Control
		var summary := opening.find_child("PackOdds_" + style, true, false) as Button
		check(pack != null and summary != null, "卡包和价格文字已显示 " + style)
		if pack == null or summary == null:
			continue
		for mode in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			check(summary.get_theme_stylebox(mode) is StyleBoxEmpty, "卡包文字没有底框 " + style + " " + mode)
		var summary_rect := summary.get_global_rect()
		check(pack.get_global_rect().end.y + 10.0 <= summary_rect.position.y
			and summary_rect.end.y + 10.0 <= opening._hint.get_global_rect().position.y,
			"价格文字与卡包和选包提示之间都有间距 " + style)
	check(not opening._hint.has_theme_stylebox_override("normal"), "选包提示没有底框")
	await shot(root,"shop")
	var plate := opening.find_child("PackOdds_deluxe", true, false) as Button
	check(plate != null, "豪华价牌可以打开概率公示")
	if plate != null:
		var rate := plate.get_child(0).get_child(2) as Label
		check(rate.text == "五星 1.0%/张 · 每包 4.9%", "价牌公示单张与每包五星概率")
		var pity_line := plate.get_child(0).get_child(3) as Label
		check(pity_line.text == "保底 11/14 包", "价牌显示该档保底进度")
		click_card(plate)
		await process_frame
		var popup := opening.find_child("PackOddsDetails", true, false) as Control
		check(popup != null and popup.visible, "点击价牌弹出概率表且不购买")
		if popup != null and popup.visible:
			var notes := popup.find_child("PackOddsNotes", true, false) as Label
			var info := Collection.stand_item("deluxe", 11)
			var expected_rate := "长期卡片总价值约为包价的 %.1f%%" % (100.0 * info.rtp)
			check(notes.text.contains(expected_rate) and notes.text.contains("最多再开 3 包"), "弹层公示长期价值比例和当前离保底的包数")
			await shot(root, "pack_odds")
			var close := popup.find_child("PackOddsClose", true, false) as Button
			click_card(close)
			await process_frame
			check(not is_instance_valid(popup) or not popup.visible, "关闭概率表后回到选包台")
			click_card(plate)
			await process_frame
			press_escape()
			check(opening.find_child("PackOddsDetails", true, false) == null and app.card_stage, "Esc 关闭概率表并留在选包台")
		check(opening._payload == null and app.model.state.profile.coins == 20000, "查看概率不扣费")
	# 三包并排后要先点一个包才会聚焦到中间
	var premium = app.modal.find_child("PackCard_premium",true,false)
	check(premium != null,"高级卡包节点存在")
	if premium == null:finish();return
	app.model.state.profile.coins = 0
	click_card(premium)
	check(opening._hint.visible and opening._hint.text == "还差 3,900 金币"
		and opening._payload == null and opening._pack == null, "余额不足时在卡桌引导区显示缺少的金币")
	check(opening._hint.mouse_filter == Control.MOUSE_FILTER_IGNORE and not app.toast.text.contains("还差 3,900 金币"),
		"卡桌提示不拦截选择，也不会出现在主线通知层")
	check(not opening._hint.has_theme_stylebox_override("normal"), "选包时的余额不足提示没有底框")
	await shot(root,"pack_funds_warning")
	if opening._hint_timer == null:finish();return
	opening._hint_timer.custom_step(4.1)
	check(opening._hint.text == "点一个卡包", "警示到期后恢复选包引导")
	app.model.state.profile.coins = 20000
	click_card(premium)
	check(not opening._hint.visible, "成功选包时立即收起旧提示")
	check(app.model.state.profile.coins == 16100 and opening._balance_label.text == "金币 16,100", "点选高级包立即扣除 39 金币并更新余额")
	var cost: Node = opening.find_child("CardPackCoinCost", true, false)
	check(cost != null and (cost as Label).text == "−3,900", "扣费同时播放减金币飘字")
	var disk: Dictionary = app.store.load_state()
	check(disk.profile.coins == 16100 and disk.profile.card_dex.size() == 5 and disk.profile.has("card_pack_pending"), "选包时保存已扣费的待翻卡包")
	check(disk.profile.card_pack_pending.price == 3900, "存档记录实际扣除的包价")
	var first_has_five: bool = opening._payload.cards.any(func(card): return card.star == 5)
	check(disk.profile.card_pity == {"normal":0, "premium":0 if first_has_five else 1, "deluxe":11}, "购买只保存所选档位的保底变化")
	check(disk.profile.card_dex_new.size() == 5 and disk.mode == "main", "首包五张新卡和主线模式写入存档")
	await create_timer(0.55).timeout
	check(opening._pack != null and opening._pack.input_enabled,"点包后卡包聚焦到中间")
	check(not opening._stand_bar.visible and opening._action.visible
		and opening._hint.get_global_rect().end.y <= opening._action.get_global_rect().position.y,
		"选包文字已收起，撕包提示与按钮分别显示")
	# 起点与终点都在卡包外，且不与封口同高。
	var swipe_start := Vector2(128, 118)
	for delta in [Vector2(110, 0), Vector2(-102, 0), Vector2(40, 155)]:
		button_input(swipe_start, true)
		drag_input(swipe_start + delta)
		button_input(swipe_start + delta, false)
		check(opening.state==opening.State.WAIT_TEAR and app.model.state.profile.coins==16100,"短拖、反向和纵向拖动不撕开，也不再扣费")
	# 有些快速拖动先收到按下和松开，松开位置仍应完成手势。
	button_input(swipe_start, true)
	button_input(swipe_start + Vector2(180, 12), false)
	if opening._payload == null:finish();return
	var first_payout: int = opening._payload.meta.coin_total
	var first_balance := 16100 + first_payout
	check(first_payout > 0, "首包五张新卡也计算金币")
	for card in opening._payload.cards:
		check(Collection.has_cell(disk.profile.card_dex, String(card.card_id), card.star), "首包各星级卡位可从磁盘恢复")
	check(await wait_for_state(opening, opening.State.WAIT_SELECTION),"空白处拖动可以撕尽并飞出五张卡")
	await shot(root,"fan")
	var first: Control = opening._cards[0]
	click_card(first)
	check(await wait_for_state(opening, opening.State.WAIT_SELECTION) and first.is_revealed and first._fan_hover_enabled,"部分翻开时卡片可悬停检视")
	if not await activate(app.modal,"PackAction"):finish();return
	check(await wait_for_state(opening, opening.State.RESULTS),"一键翻开后进入结果态")
	for card in opening._cards:
		check(card.is_revealed and card._fan_hover_enabled and card.live,"所有卡翻开后可悬停检视")
		var glow: Color = card._glow.get_theme_stylebox("panel").shadow_color
		check((glow.r < 0.1 and glow.g < 0.1 and glow.b < 0.1) if card.data.star == 1
			else glow == Color(card.data.star_color(), glow.a) and glow.a > 0.0, "普通卡使用阴影，高星卡使用对应颜色的光晕")
		var base: int = int(Model.Economy.config().packs.premium.pay[card.data.star - 1])
		check(card.data.coin_value == ceili(1.5 * base) and card._price_row.visible, "首次获得的卡显示加成后的金币")
		check(is_zero_approx(card._price_row.get_global_transform().get_rotation()), "单卡金额保持水平")
	var hover_at := first.get_global_transform_with_canvas() * Vector2(70, 96)
	var price_pos: Vector2 = first._price_row.global_position
	hover_input(hover_at)
	await create_timer(0.23).timeout
	check(first._surface.position.y < 0.0 and first._surface.scale.x > 1.05 and first.z_index == 35
		and first._tilt.length() > 0.15 and first._price_row.global_position.is_equal_approx(price_pos),
		"悬停抬升、缩放、提层及鼠标倾斜，金币保持在原位")
	hover_input(Vector2(20, 120))
	await create_timer(0.30).timeout
	check(is_zero_approx(first._surface.position.y) and first.z_index == 10, "离开卡面后回到原扇形位置和层级")
	click_card(first)
	await create_timer(0.25).timeout
	check(first.scale.x > 1.0 and opening._focused,"全部翻开后仍能点卡放大")
	click_card(first)
	check(await wait_for_state(opening, opening.State.RESULTS) and first.scale.x < 1.0 and opening._finish_bar.visible,"再次点击后回到扇形和结算按钮")
	opening.skip_to_results()
	opening.skip_to_results()
	check(app.model.state.profile.coins == first_balance, "跳过不重复结算")
	check(opening._reward_number.text == opening._signed(first_payout - 3900) and opening._reward_details.text.contains(Model.Economy.format(first_payout)), "首包持续显示净收益、总价值和原包价")
	await shot(root,"results")
	if not await activate(app.modal,"CardPackDex"):finish();return
	await check_book(root, "arcade")
	check(app.flush_save() and app.store.load_state().profile.card_dex_new.is_empty(), "打开小游戏图鉴后新卡标记清除并保存")
	press_escape()
	await process_frame
	check(opening._finish_bar.visible and first._fan_hover_enabled and app.card_stage, "图鉴 Esc 返回到可检视的翻卡结果")
	app.model.state.profile.card_pity.normal = 24
	opening._on_replay()
	await process_frame
	await process_frame
	var again = app.card_opening
	check(is_instance_valid(again) and again!=opening and again._payload==null,"再来一包回到新的选包台")
	check(app.model.state.profile.coins == first_balance, "返回选包不会自动购买")
	var second_balance := first_balance - Collection.pack_price("normal")
	var second: Control = again.find_child("PackCard_normal", true, false)
	var saved_profile: Dictionary = app.model.state.profile.duplicate(true)
	var save_folder: String = app.store.folder
	app.store.folder=save_folder.path_join("save.json")
	click_card(second)
	app.store.folder=save_folder
	check(again.state==again.State.WAIT_TEAR and again._pack==null and again._payload==null and app.model.state.profile==saved_profile,"购买落盘失败时留在选包台，且不变更卡片与金币")
	check(app.model.state.profile.card_pity.normal == 24, "保底包保存失败时保底进度也回滚")
	check(again._hint.visible and again._hint.text == "保存失败，购买已撤销", "存档失败时在卡桌上说明购买已撤销")
	click_card(second)
	await create_timer(0.45).timeout
	var second_disk: Dictionary = app.store.load_state()
	var pending: Dictionary = second_disk.profile.card_pack_pending
	var purchased_id: StringName = again._payload.pack_id
	check(pending.cards.any(func(card): return card.star == 5) and second_disk.profile.card_pity.normal == 0, "第 25 包至少一张五星，保底归零与待翻包一起保存")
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
	check(app.model.state.profile.card_pity == second_disk.profile.card_pity, "待翻包恢复不重复累计或补发保底")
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
	check(again._cards.all(func(card):return card._fan_hover_enabled and card.live),"逐张翻完也保留实时检视")
	var replay_payload: Resource = again._payload
	var awarded: int = replay_payload.meta.coins_awarded
	check(awarded == replay_payload.meta.coin_total, "本包到账金币等于五张卡的金额之和")
	var shown: int = awarded - again._pack_coins_left
	check(shown < awarded and again._balance_label.text == "金币 %s" % Model.Economy.format(second_balance + shown), "保存完成后钱包等待金币到达再滚动")
	again.skip_to_results()
	var settled: Dictionary = app.store.load_state()
	check(settled.profile.coins == second_balance + awarded and app.model.state.profile.coins == settled.profile.coins and not settled.profile.has("card_pack_pending"), "翻完后奖励只入账一次且已保存")
	check(settled.profile.card_pity == second_disk.profile.card_pity, "翻完结算也不重复累计保底")
	check(again._balance_label.text == "金币 %s" % Model.Economy.format(settled.profile.coins) and again._reward_number.text == again._signed(awarded - 1900), "跳过演出立即显示实收余额和净收益")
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
	await check_interrupted_wallet()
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
	await check_card_faces()
	check_economy()
	finish()

func check_portraits() -> void:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	var field := Rect2(CardView.ART_AREA.position * 2.0, CardView.ART_AREA.size * 2.0)
	for entry in Collection.catalog():
		var card := Collection.make_card(entry, 1, app.art)
		image.texture = card.front_texture
		var metrics := CardArt.profile(image.texture)
		var bounds: Rect2 = metrics.bounds
		var source_path: String = image.texture.atlas.resource_path if image.texture is AtlasTexture else image.texture.resource_path
		portraits[entry.id] = {"name": entry.name, "source": source_path, "effective_px": str(bounds.size),
			"canvas_px": str(image.texture.get_size())}
		var previous_width := 0.0
		for star in range(1, 6):
			CardArt.place(image, field, star, card.card_art_scale)
			var fit := image.size / image.texture.get_size()
			var effective := Rect2(image.position + bounds.position * fit, bounds.size * fit)
			check(is_equal_approx(fit.x, fit.y) and field.encloses(effective)
				and (image.position + image.pivot_offset).is_equal_approx(field.get_center())
				and effective.size.x >= previous_width - 0.001,
				"等比适配并将视觉重心放在安全区内 %s %d 星" % [entry.name, star])
			previous_width = effective.size.x
	var offset := Vector2(14.0, -9.0)
	var angle := deg_to_rad(8.0)
	CardArt.place(image, field, 5, 1.1, offset, angle)
	var effective: Rect2 = CardArt.profile(image.texture).bounds
	var fit := image.size / image.texture.get_size()
	var rotated := Transform2D(image.rotation, image.position + image.pivot_offset) * Rect2(
		effective.position * fit - image.pivot_offset, effective.size * fit)
	check(field.encloses(rotated) and is_equal_approx(image.rotation, angle)
		and (image.position + image.pivot_offset).is_equal_approx(field.get_center() + offset),
		"独立缩放、偏移和旋转修正仍将立绘限制在安全区内")
	image.free()

func check_card_faces() -> void:
	app.close_modal()
	app.switch_mode("main")
	await process_frame
	await process_frame
	var opening := Opening.new()
	opening.set_coin_balance(500)
	root.add_child(opening)
	var entries := Collection.catalog()
	var selection := ["longneck", "sprout_slime", "roller", "bigmouth", "healer"]
	for stars in [[1, 1, 1, 1, 1], [1, 2, 3, 4, 5], [5, 5, 5, 5, 5]]:
		var payload := Payload.new()
		payload.pack_id = StringName("faces_" + str(stars))
		for i in selection.size():
			var entry: Dictionary = entries.filter(func(item): return item.id == selection[i])[0]
			var card := Collection.make_card(entry, stars[i], app.art)
			card.coin_value = 12
			payload.cards.append(card)
		check(opening.open_pack(payload), "使用正式开包组件显示固定的五张卡")
		opening.skip_to_results()
		await create_timer(0.25).timeout
		await shot(root, "faces_" + str(stars[0]) + "_" + str(stars[4]))
		if stars[0] == 5:
			var center: Control = opening._cards[2]
			var elapsed := float(Time.get_ticks_usec())
			for frame in 24:
				await process_frame
			var frame_ms := (float(Time.get_ticks_usec()) - elapsed) / 24000.0
			environment_notes.append("五张五星卡同时显示时，24 帧平均 %.1f ms" % frame_ms)
			var left := center.get_global_transform_with_canvas() * Vector2(65, 170)
			hover_input(left)
			await create_timer(0.28).timeout
			var tilt: Vector2 = center._foil_mat.get_shader_parameter("tilt_xy")
			var art_x: float = center._art.position.x
			await shot(root, "foil_left")
			hover_input(center.get_global_transform_with_canvas() * Vector2(215, 170))
			await create_timer(0.28).timeout
			check(tilt.x < -0.3 and center._tilt.x > 0.3 and center._art.position.x > art_x,
				"全息光与立绘视差跟随鼠标方向")
			await shot(root, "foil_right")
		opening.close_opening()
	root.remove_child(opening)
	opening.queue_free()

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
	check(book.inspection_enabled == (skin == "arcade"), "card inspection is exclusive to the arcade pack")
	if skin == "arcade":
		var inspected := false
		for leaf in book._leaves:
			var grid: Control = leaf.get_node("Content").get_child(1)
			for cell in grid.get_children():
				if cell.mouse_filter != Control.MOUSE_FILTER_STOP:
					continue
				click_book_button(window, cell)
				var overlay: CanvasLayer = book.get_node_or_null("DexInspection")
				check(overlay != null, "clicking a collected card opens its full-face preview")
				if overlay != null:
					await create_timer(.22).timeout
					var card: Control = overlay.get_child(0).get_child(0)
					check(card.is_revealed and card.is_inspecting and is_equal_approx(card.scale.x, card.FOCUS_SCALE),
						"the dex preview uses the same focused CardView")
					await shot(window, "dex_card_inspection")
					click_book_point(window, card.get_global_rect().get_center())
					check(book.get_node_or_null("DexInspection") == null, "clicking the enlarged card dismisses it")
					click_book_button(window, cell)
					click_book_point(window, Vector2(10, 10))
					check(book.get_node_or_null("DexInspection") == null, "clicking outside also dismisses the preview")
				inspected = true
				break
			if inspected:
				break
		check(inspected, "the pack test includes a collected card on this spread")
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
	replay.set_coin_balance(542)
	root.add_child(replay)
	check(replay.open_pack(payload), "直接打开已结算的卡包")
	await process_frame
	check(replay.state == replay.State.WAIT_TEAR and not replay._reward_header.visible, "独立开包等待撕包时不显示累计结果")
	replay.skip_to_results()
	replay.skip_to_results()
	check(replay._reward_number.text == replay._signed(int(payload.meta.coin_total) - int(payload.meta.price)), "减少动态效果时立即显示正确净收益")
	check(replay._balance_label.text == "金币 542" and replay._wallet_tween == null, "减少动态效果时钱包立即落定")
	check(replay.state == replay.State.RESULTS and replay._cards.all(func(card):return card.is_revealed and card.visible), "立即跳过能翻开所有卡")
	root.remove_child(replay)
	replay.queue_free()

func check_result_feedback() -> void:
	# 包价 39。固定结果让星级和金额可独立变化。
	for fixture in [
		[[3, 5, 6, 5, 3], [1, 1, 1, 1, 1], RewardStyle.Profit.LOSS],
		[[6, 6, 9, 9, 9], [1, 1, 1, 1, 1], RewardStyle.Profit.EVEN],
		[[4, 8, 8, 8, 14], [1, 1, 1, 1, 5], RewardStyle.Profit.SMALL],
		[[14, 14, 14, 14, 14], [1, 1, 1, 1, 1], RewardStyle.Profit.HIGH],
		[[3, 5, 6, 5, 246], [1, 1, 1, 1, 5], RewardStyle.Profit.EXCEPTIONAL],
	]:
		var opening := Opening.new()
		var payload := Payload.new()
		var tier: int = fixture[2]
		payload.pack_id = StringName("feedback_%d" % tier)
		payload.meta.price = 39
		var total := 0
		for i in fixture[0].size():
			var card := CardData.new()
			card.star = fixture[1][i]
			card.coin_value = fixture[0][i]
			card.front_texture = app.art.portrait("bigmouth")
			payload.cards.append(card)
			total += card.coin_value
		payload.meta.coin_total = total
		var net := total - 39
		var ledger := {"coins": 961, "settlements": 0}
		opening.set_coin_balance(ledger.coins)
		opening.settle_hook = func(_payload: Resource) -> int:
			ledger.coins += total
			ledger.settlements += 1
			opening.set_coin_balance(ledger.coins)
			return total
		var cues: Array[AudioStream] = []
		opening.cabinet_sound_hook = func(stream: AudioStream, _pitch: float) -> void: cues.append(stream)
		root.add_child(opening)
		opening.open_pack(payload)
		await wait_for_state(opening, opening.State.WAIT_TEAR)
		opening._advance()
		await wait_for_state(opening, opening.State.WAIT_SELECTION)
		check(opening._reward_number.text == "0" and opening._reward_details.text.contains("-39"), "展开时从零开始，净收益显示已支付包价")
		if tier == RewardStyle.Profit.EXCEPTIONAL:
			var running := 0
			for i in range(4):
				opening._on_card_clicked(opening._cards[i])
				await wait_for_state(opening, opening.State.WAIT_SELECTION)
				running += int(fixture[0][i])
				for frame in range(50):
					if opening._running_total == running:
						break
					await create_timer(0.02).timeout
				check(opening._reward_number.text == str(running) and ledger.coins == 961, "单张转入累计 %d，钱包未变" % running)
			var rare: Control = opening._cards[4]
			opening._on_card_clicked(rare)
			await wait_for_state(opening, opening.State.RARITY_REVEAL)
			check(rare.is_revealed and not rare._price_row.visible and opening._reveal._badge.visible, "五星先登场，再显示金币")
			await shot(root, "reward_legendary")
		elif tier == RewardStyle.Profit.LOSS:
			for card in opening._cards:
				opening._on_card_clicked(card)
				opening._on_card_clicked(card)
		else:
			opening._advance()
		check(await wait_for_state(opening, opening.State.RESULTS), "每档都能到达结算 %d" % tier)
		check(ledger.settlements == 1 and ledger.coins == 961 + total and opening._balance_label.text == "金币 961", "业务先入账一次，显示余额等待粒子 %d" % tier)
		check(RewardStyle.profit_tier(net, 39) == tier, "收益档位由金额和包价决定 %d" % tier)
		var saw_wallet_roll := false
		var saw_total := false
		var captured_flight := false
		for frame in range(180):
			saw_total = saw_total or opening._reward_number.text == str(total)
			saw_wallet_roll = saw_wallet_roll or (opening._pack_coins_left > 0 and opening._pack_coins_left < total)
			if tier == RewardStyle.Profit.EXCEPTIONAL and not captured_flight and opening._reward_fx._wallet and opening._reward_fx._progress > 0.35:
				captured_flight = true
				await shot(root, "reward_wallet_flight")
			if opening._value_queue.is_empty() and opening._value_tween == null and opening._wallet_tween == null:
				break
			await create_timer(0.02).timeout
		check(saw_total and saw_wallet_roll, "先累计到总价值，再滚动钱包 %d" % tier)
		check(opening._reward_number.text == opening._signed(net) and opening._reward_details.text.contains(str(total))
			and opening._balance_label.text == "金币 %s" % Model.Economy.format(ledger.coins), "净收益、总价值、到账余额准确且持续展示 %d" % tier)
		if tier >= RewardStyle.Profit.SMALL:
			check(cues.count(Opening._cabinet_sounds.clip(Opening.RESULT_CUES[tier])) == 1, "收益档音效只播放一次 %d" % tier)
		else:
			check(not cues.has(Opening._cabinet_sounds.clip("win")), "亏损和持平没有盈利音效 %d" % tier)
		await shot(root, "reward_tier_%d" % tier)
		opening._on_card_clicked(opening._cards.back())
		await create_timer(0.25).timeout
		var price_row: Control = opening._cards.back()._price_row
		check(opening._reward_header.visible and price_row.visible and price_row.get_global_transform().get_scale().x > 1.0
			and price_row.get_global_rect().end.y < opening.size.y and ledger.settlements == 1, "放大检视保留价值和结算，金额仍在窗内")
		if tier == RewardStyle.Profit.EXCEPTIONAL:
			await shot(root, "reward_inspection")
		opening.skip_to_results()
		opening.close_opening()
		check(opening._reward_header == null and ledger.settlements == 1, "退出清理演出且不重复入账")
		root.remove_child(opening)
		opening.queue_free()

func check_interrupted_wallet() -> void:
	var opening := Opening.new()
	var payload := Payload.new()
	payload.pack_id = &"interrupt_wallet"
	payload.meta.price = 19
	payload.meta.coin_total = 68
	var card := CardData.new()
	card.star = 5
	card.coin_value = 68
	card.front_texture = app.art.portrait("bigmouth")
	payload.cards.append(card)
	var ledger := {"coins": 999999997, "calls": 0}
	opening.set_coin_balance(ledger.coins)
	opening.settle_hook = func(_payload: Resource) -> int:
		ledger.calls += 1
		ledger.coins = 1000000000
		opening.set_coin_balance(ledger.coins)
		return 3
	root.add_child(opening)
	opening.open_pack(payload)
	await wait_for_state(opening, opening.State.WAIT_TEAR)
	opening._advance()
	await wait_for_state(opening, opening.State.WAIT_SELECTION)
	opening._advance()
	await wait_for_state(opening, opening.State.RESULTS)
	check(opening._balance_label.text == "金币 999,999,997" and opening._pack_coins_left == 3, "钱包动画只滚动实际收取的金额，兼容金币上限")
	for frame in range(100):
		if opening._wallet_tween != null and opening._reward_fx._wallet:
			break
		await create_timer(0.02).timeout
	check(opening._reward_fx._wallet and opening._pack_coins_left > 0, "退出测试在金币飞行期间执行")
	opening.close_opening()
	await create_timer(0.25).timeout
	check(ledger.calls == 1 and ledger.coins == 1000000000 and opening._wallet_tween == null, "入账动画中途退出保留已提交的实际余额")
	opening.open_pack(payload)
	opening.skip_to_results()
	check(ledger.calls == 1 and opening._reward_number.text == "-16" and opening._reward_details.text.contains("实际到账 3")
		and opening._cards.front().is_revealed, "跳过重播继续显示实际到账减去包价，且不重复结算")
	root.remove_child(opening)
	opening.queue_free()

func check_companion_exit(mode: String) -> void:
	var area := DisplayServer.screen_get_usable_rect()
	var origin := area.position + Vector2i(65, 65)
	if mode == "pet":
		origin = area.end - app.companion_window.size - Vector2i(24, 40)
	app.companion_window.position = origin
	app.s4_menu.play_menu()
	if not await activate(app.modal, "Arcade_play_pack"):
		return
	var opening: Control = app.card_opening
	check(is_instance_valid(opening) and app.current_window() == root and app.model.state.mode == mode, "小窗开包仍保留模式 " + mode)
	check(root.position == origin, "开包台沿用打开它的小窗位置 " + mode)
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
		payload.pack_id = StringName("legendary_%s" % bulk)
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
			check(await wait_for_state(opening, opening.State.RARITY_REVEAL) and opening._reveal._badge.visible, "一键翻开保留传说演出")
			check(opening._action.visible and opening._action.text == "跳过动画", "一键翻开时保留跳过入口")
			check(not is_instance_valid(opening._finish_bar), "五星稀有度演出先于结算按钮")
			check(await wait_for_state(opening, opening.State.RESULTS), "一键翻开顺序完成后进入结算")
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
	var save_folder: String = app.store.folder
	var first_page: Array[int] = [0]
	var invalid_pages: Array[int] = [1, -1, pages.size()]
	check(app.flush_save(), "先完成窗口切换的存档，再模拟图鉴保存故障")
	app.store.folder = save_folder.path_join("save.json")
	app.mark_card_dex_pages_viewed(first_page)
	app.store.folder = save_folder
	check(profile.card_dex_completed_seen.is_empty() and profile.coins == balance, "图鉴奖励保存失败时金币和首看记录一起回滚")
	app.mark_card_dex_pages_viewed(invalid_pages)
	check(profile.card_dex_completed_seen.is_empty() and profile.coins == balance, "忽略未集齐的册与无效索引")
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
	check(book._leaves[1].get_node_or_null("PageCompletionReveal") == null and profile.card_dex_completed_seen == [0],
		"未完成的同跨页不触发，首次奖励保存状态 " + app.store.error)
	check(app.store.load_state().profile.coins == balance + 2000, "首次看到集齐的一星册立即保存 2,000 金币")
	check(book._leaves[0].get_node_or_null("Content/Claim") == null, "集齐的图鉴页也没有领金币按钮")
	await shot(root, "dex_complete_reveal")
	click_book_button(root, book._next)
	await create_timer(.48).timeout
	check(profile.card_dex_completed_seen == [0, 2] and book._leaves[0].get_node_or_null("PageCompletionReveal") != null, "翻到另一完成页时独立触发")
	check(profile.coins == balance + 6000 and profile.card_dex_pages == claimed, "一星册与二星册各发一次，对应 2,000 和 4,000 金币")
	var saved: Dictionary = app.store.load_state()
	check(saved.profile.card_dex_completed_seen == [0, 2] and saved.profile.coins == balance + 6000, "完成页首看标记和奖励从同一次保存恢复")
	app.switch_mode("pet")
	await process_frame
	app.s4_menu.dex_spread = 0
	app.s4_menu.card_dex()
	for frame in 6:
		await process_frame
	book = app.modal.find_child("CardDexBook", true, false)
	check(book != null and book.find_child("PageCompletionReveal", true, false) == null and profile.card_dex_completed_seen == [0, 2], "换入口重开完成页不重播")
	var repeat_pages: Array[int] = [0, 2, 0]
	app.mark_card_dex_pages_viewed(repeat_pages)
	check(profile.coins == balance + 6000, "重复打开和重复首看事件均不重复发奖")
	var old: Dictionary = app.model.state.duplicate(true)
	old.profile.erase("card_dex_completed_seen")
	check(app.store.valid(old) and app.model.migrate(old).profile.card_dex_completed_seen.is_empty(), "没有首看记录的旧存档可以迁移")

func check_economy() -> void:
	var model := Model.new()
	model.state=model.fresh()
	var profile: Dictionary=model.state.profile
	profile.coins=1000
	check(Collection.catalog().size() == 15, "八位守卫和七位来客")
	var expected := {
		"normal": [19, [2,4,5,14,68], [665,265,50,16,4], 93.0, 96.0, 25],
		"premium": [39, [3,6,11,30,164], [648,252,72,22,6], 90.0, 92.5, 20],
		"deluxe": [79, [6,8,12,34,340], [630,252,88,20,10], 89.0, 92.0, 14],
	}
	for style in expected:
		var tier: Dictionary = Collection.PACKS[style]
		var target: Array = expected[style]
		check(tier.price == target[0] and tier.pay == target[1] and tier.weights == target[2], "价格、返币、权重与文档一致 " + style)
		check(Collection.weight_total(tier.weights) == 1000, "千分比权重合计 1000 " + style)
		check(tier.pay[4] >= 3.5 * tier.price and 5 * tier.pay[4] > 10 * tier.price, "单卡五星和整包天花板 " + style)
		check(tier.pity == target[5], "该档保底包数与阶梯一致 " + style)
		check_pity_chain(model, style)
		simulate_economy(style, target[3], target[4])
	check(Collection.PACKS.deluxe.weights[4] > Collection.PACKS.premium.weights[4]
		and Collection.PACKS.deluxe.weights[4] > Collection.PACKS.normal.weights[4], "豪华包的基础五星权重最高")
	# 三档是"稳 → 均衡 → 赌"的阶梯，玩家能感知的每个维度都必须单调，不能是同一件东西三个价。
	var normal := Collection.stand_item("normal", 0)
	var premium := Collection.stand_item("premium", 0)
	var deluxe := Collection.stand_item("deluxe", 0)
	check(normal.card_five < premium.card_five and premium.card_five < deluxe.card_five, "单张五星概率随档位递增")
	check(normal.five_star < premium.five_star and premium.five_star < deluxe.five_star, "每包五星概率随档位递增")
	check(normal.pay[4] < premium.pay[4] and premium.pay[4] < deluxe.pay[4], "五星返币随档位递增")
	check(normal.pity > premium.pity and premium.pity > deluxe.pity, "保底包数随档位递减")
	check(normal.rtp > premium.rtp and premium.rtp > deluxe.rtp, "长期返还率随档位递减")
	var normal_five_coin: float = normal.five_star * normal.pay[4] / normal.price
	var premium_five_coin: float = premium.five_star * premium.pay[4] / premium.price
	var deluxe_five_coin: float = deluxe.five_star * deluxe.pay[4] / deluxe.price
	check(normal_five_coin < premium_five_coin and premium_five_coin < deluxe_five_coin,
		"每金币的五星期望随档位递增")
	check(Collection.roll_star([0, 0, 17, 0, 0]) == 3, "轮盘按权重总和抽取")
	profile.card_pity.normal = 0
	# 预先拥有所有角色的五星格，让同角色的低星格仍能验证首获。
	for entry in Collection.catalog():
		profile.card_dex[entry.id] = {"best_star":5, "count":1, "stars":[5]}
	seed(20261122)
	var pack := Collection.collect(model, app.art, "normal", &"first_copy")
	profile.card_pity.normal = 0
	seed(20261122)
	var repeat := Collection.collect(model, app.art, "normal", &"repeat")
	var first_total := 0
	var repeat_total := 0
	check(not pack.meta.new_ids.is_empty() and repeat.meta.new_ids.is_empty(), "已有角色的新星级格触发标记，重复格不再标记")
	for i in pack.cards.size():
		var card: Resource = pack.cards[i]
		var duplicate: Resource = repeat.cards[i]
		var base: int = int(Model.Economy.config().packs.normal.pay[card.star - 1])
		var first_amount := ceili(1.5 * base) if card.star != 5 else base
		check(card.card_id == duplicate.card_id and card.star == duplicate.star and card.front_texture != null, "相同种子复现同一格")
		check(card.coin_value == first_amount and duplicate.coin_value == base, "同一星级格首获只加一次")
		check(Collection.has_cell(profile.card_dex, String(card.card_id), card.star), "获得卡位登记入图鉴")
		first_total += first_amount
		repeat_total += base
	check(pack.meta.coin_total == first_total and repeat.meta.coin_total == repeat_total and profile.coins == 1000, "按首次与重复金额合计，抽卡登记不直接发币")
	model.state.profile.card_pack_pending = Collection.pending_record(pack)
	var current: Dictionary = profile.card_pack_pending
	check(app.store.valid(model.state) and Collection.pending_record(Collection.restore_pending(current, app.art)) == current,
		"新包恢复保留金额和首获标记")
	current.cards[0].coins += 1
	check(not app.store.valid(model.state), "拒绝与返币表及首获标记不一致的新待翻包")

	var legacy: Dictionary = model.state.profile.card_pack_pending
	legacy.erase("pay_version")
	legacy.style = "premium"
	legacy.price = 29
	var previous_total := 0
	for card in legacy.cards:
		card.erase("first_copy")
		card.coins = Collection.PREVIOUS_PAYOUTS[int(card.star) - 1]
		previous_total += int(card.coins)
	profile.erase("card_pity")
	var restored := Collection.restore_pending(legacy, app.art)
	check(app.store.valid(model.state) and restored.meta.price == 2900 and restored.meta.coin_total == previous_total * 100, "调价前待翻包保留原价格与币额")
	var migrated: Dictionary = model.migrate(model.state)
	check(migrated.profile.card_pity == {"normal":0,"premium":0,"deluxe":0}
		and migrated.profile.card_pack_pending == legacy, "无保底字段的旧档可迁移且不修改待翻包")
	migrated.profile.card_pity.premium = 25
	check(not app.store.valid(migrated), "拒绝已达到阈值却未清零的保底计数")
	migrated.profile.card_pity = {"normal":0,"premium":0,"other":0}
	check(not app.store.valid(migrated), "拒绝未知档位的保底记录")

	legacy.bonus = 30
	legacy.price = 30
	var legacy_total := 0
	for i in legacy.cards.size():
		var card: Dictionary = legacy.cards[i]
		card.coins = 0 if i == 0 else Collection.LEGACY_DUPLICATE_PAYOUTS[int(card.star) - 1]
		legacy_total += Collection.PAYOUTS[int(card.star) - 1] if i == 0 else int(card.coins)
	check(app.store.valid(model.state), "旧版未翻卡包含零金额和收藏奖励时仍可读档")
	restored = Collection.restore_pending(legacy, app.art)
	check(restored.meta.price == 3000 and restored.meta.coin_total == legacy_total * 100 and not restored.meta.has("guard_bonus"),
		"旧含 bonus 包沿用改版前的结算金额")
	legacy.erase("price")
	check(Collection.restore_pending(legacy, app.art).meta.price == 3000, "更早的无价格待翻包使用历史兜底价格")
	var old: Dictionary=app.model.state.duplicate(true)
	old.profile.erase("card_dex")
	old.profile.erase("card_dex_new")
	check(app.store.valid(old),"旧 S5 档可校验")
	old.profile.card_dex={"slimelet":{"count":1,"best_star":5}}
	check(not app.store.valid(old),"派生怪物不能出现在图鉴存档")

func check_pity_chain(model: RefCounted, style: String) -> void:
	var pity: Dictionary = model.state.profile.card_pity
	var limit: int = Collection.PACKS[style].pity
	var first_seed := 0
	var pack: Resource
	# 每包复现同一个未自然出五星的抽样，从零走完真正的购买抽卡逻辑。
	for probe_seed in range(1, 51):
		pity[style] = 0
		seed(probe_seed)
		pack = Collection.collect(model, app.art, style, &"pity_seed_probe")
		if pity[style] == 1:
			first_seed = probe_seed
			break
	check(first_seed > 0, "可复现未自然出五星的包 " + style)
	if first_seed == 0:
		return
	pity[style] = 0
	for i in limit:
		seed(first_seed)
		pack = Collection.collect(model, app.art, style, &"pity_chain")
		var has_five: bool = pack.cards.any(func(card): return card.star == 5)
		check(has_five == (i == limit - 1) and pity[style] == (0 if has_five else i + 1),
			"未出五星累积进度，第 %d 包保底并归零 %s/%d" % [limit, style, i + 1])

	var preserved_natural_five := false
	for probe_seed in range(1, 501):
		seed(probe_seed)
		var stars := Collection.roll_pack(style, 0)
		if 5 in stars:
			seed(probe_seed)
			preserved_natural_five = Collection.roll_pack(style, limit - 1) == stars
			preserved_natural_five = preserved_natural_five and Collection.pity_after(7, stars) == 0
			break
	check(preserved_natural_five, "自然五星会清零，保底包自然命中时保留原抽取 " + style)

func simulate_economy(style: String, low: float, high: float) -> void:
	const SAMPLES := 20000
	const SIMULATION_SEED := 20261126
	var pack: Dictionary = Collection.PACKS[style]
	var total := 0
	var squared_total := 0.0
	var break_even := 0
	var five_packs := 0
	var missed := 0
	var amounts: Array[int] = []
	var floor_pay: int = 4 * pack.pay[0] + pack.pay[1]
	seed(SIMULATION_SEED)
	for i in SAMPLES:
		var stars := Collection.roll_pack(style, missed)
		missed = Collection.pity_after(missed, stars)
		if missed == 0:
			five_packs += 1
		var amount := 0
		for star in stars:
			amount += int(pack.pay[star - 1])
		total += amount
		squared_total += float(amount) * amount
		break_even += int(amount >= int(pack.price))
		amounts.append(amount)
	var rtp := 100.0 * total / (SAMPLES * int(pack.price))
	var mean := float(total) / SAMPLES
	var item := Collection.stand_item(style, 0)
	amounts.sort()
	check(rtp >= low and rtp <= high, "%s 固定种子 20000 包 RTP %.2f%%" % [style, rtp])
	check(amounts.front() == floor_pay and floor_pay < pack.price, "各档都将全一星升级且最低返币低于售价 " + style)
	check(absf(rtp - 100.0 * item.rtp) < 1.5, "实测与公示长期返还率相符 " + style)
	check(absf(float(five_packs) / SAMPLES - item.five_star) < 0.005, "实测与公示长期五星概率相符 " + style)
	check(Collection.stand_item(style, pack.pity - 1).next_five == 1.0, "距保底一包时，下一包五星概率显示 100% " + style)
	economy[style] = {"samples":SAMPLES, "seed":SIMULATION_SEED, "rtp_pct":rtp,
		"break_even_pct":100.0 * break_even / SAMPLES, "five_star_pct":100.0 * five_packs / SAMPLES,
		"min":amounts.front(), "p25":amounts[4999], "p50":amounts[9999], "p75":amounts[14999],
		"p90":amounts[17999], "p95":amounts[18999], "p99":amounts[19799], "sample_max":amounts.back(),
		"max_possible":5 * pack.pay[4], "standard_deviation":sqrt(squared_total / SAMPLES - mean * mean),
		"long_run_rtp_pct":100.0 * item.rtp, "long_run_five_pct":100.0 * item.five_star}

func finish() -> void:
	var report := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"environment_notes":environment_notes,"economy":economy,"portraits":portraits}, "\t"))
	report.close()
	print("S5_CARD_PACK ",assertions," assertions ",failures)
	quit(0 if failures.is_empty() else 1)
