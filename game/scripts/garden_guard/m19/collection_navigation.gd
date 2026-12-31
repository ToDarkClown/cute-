extends RefCounted
## Only the installed player is routed to the new non-economic collection.
## The host owns modal lifetime, input blocking and the existing explicit pause state.

static func open_honors(app, back: Callable = Callable(), bookmark:Dictionary={}) -> void:
	if not Engine.has_meta("garden_guard_player") or not is_instance_valid(app):
		return
	if not app.model.has_method("m19_honor_snapshot"):
		return
	var catalog = load("res://scripts/garden_guard/m14/generated/core/campaign_codex/catalog.gd").new()
	catalog.bind_m11(app.model)
	var body: VBoxContainer = app.s4_menu.page("收藏与荣誉", false, true, 1080)
	var book = load("res://scripts/garden_guard/m19/honor_book.gd").new()
	book.name = "M19HonorBook"
	for key in ["tab_id","detail","partner_id","branch_id","stage","boss_gid","treasure_area","treasure_page","region_page"]:
		if bookmark.has(key):book.set(key,bookmark[key])
	book.configure(app.model.m19_honor_snapshot(), catalog, bool(app.model.state.settings.large_text), bool(app.model.state.settings.reduced_motion))
	var leave := func() -> void:
		if back.is_valid():
			back.call()
		else:
			app.close_modal()
	app.modal_back = _honors_back.bind(app, weakref(book), leave)
	book.close_requested.connect(leave)
	book.graduation_requested.connect(func():
		var restore:=open_honors.bind(app,back,_honor_bookmark(book))
		preload("res://scripts/garden_guard/m20/graduation_show.gd").present(app,restore,true)
	)
	book.album_requested.connect(func(): app.s4_menu.card_dex(open_honors.bind(app, back, _honor_bookmark(book))))
	book.codex_requested.connect(func(tab: int, id: String):
		if app.has_method("m11_handbook_open") and app.m11_handbook_open():
			load("res://scripts/garden_guard/m14/generated/core/m11_codex_bridge.gd").open(app, open_honors.bind(app, back, _honor_bookmark(book)), tab, id)
		else:
			app.show_codex()
	)
	book.level_requested.connect(func(gid: String):
		if app.small_mode():
			app.notify("请在主线战役中查看关卡")
		elif app.model.available_level(gid):
			app.mission_prompt(gid)
		else:
			app.notify("先解锁对应关卡")
	)
	body.add_child(book)
	if bookmark.has("scroll_y"):book.call_deferred("restore_scroll",int(bookmark.scroll_y))

static func _honors_back(app, ref:WeakRef, leave:Callable)->void:
	var book=ref.get_ref()
	if is_instance_valid(book) and book.handle_back():
		app.modal_back=_honors_back.bind(app,ref,leave)
	else:
		leave.call()

static func _honor_bookmark(book)->Dictionary:
	var data:Dictionary={}
	for key in ["tab_id","detail","partner_id","branch_id","stage","boss_gid","treasure_area","treasure_page","region_page"]:
		data[key]=book.get(key)
	data.scroll_y=book.scroll_position()
	return data
