extends RefCounted
## Run only from the M11 test host. Pointer and Esc are delivered to the
## actual viewport. Real recruitment/start/pause occur only in the isolated
## fixture. No injected food, artificial combat ticks or production data writes.
const FarmPolicy=preload("res://tests/m32_test_policy.gd")

static func frames(app,n:int=2)->void:
	for _t in n:await app.get_tree().process_frame

static func click(app,node:Control)->bool:
	if not is_instance_valid(node) or not node.is_visible_in_tree():return false
	await click_point(app,node.get_global_rect().get_center())
	return true

static func click_point(app,pos:Vector2)->void:
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=down;ev.position=pos;ev.global_position=pos
		app.get_viewport().push_input(ev,true)
		await frames(app,1)

static func esc(app)->void:
	for down in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=KEY_ESCAPE;ev.pressed=down
		app.get_viewport().push_input(ev,true)
		await frames(app,1)

static func snapshot(app,folder:String,name:String,out:Dictionary)->void:
	if folder.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var img:Image=app.get_viewport().get_texture().get_image()
	if img==null or img.is_empty():out.errors.append("empty native capture: "+name);return
	var path:=folder.path_join("m11-book-"+name+".png")
	if img.save_png(path)!=OK:out.errors.append("capture: "+name)
	else:out.images.append(path)

static func run(app,folder:String="")->Dictionary:
	var out:Dictionary={"errors":[],"images":[],"mode":DisplayServer.get_name(),"size":str(app.get_viewport().get_visible_rect().size)}
	if not "--test-user" in OS.get_cmdline_user_args() or not app.model.has_method("m11_active") or not app.model.m11_active():
		out.errors.append("requires isolated M11")
		return out
	var b:Dictionary=app.model.state.battle
	var player_pause:bool=app.paused
	var old_speed:Variant=b.get("speed",null)
	var wallet_before:int=app.model.state.profile.coins
	var phase:String=b.phase
	if app.modal_open:app.close_modal()
	app.s4_menu.guide()
	await frames(app)
	var guide_link:Control=app.modal_actions.get_node_or_null("M11HandbookReference")
	if not await click(app,guide_link):out.errors.append("normal guide link absent");return out
	await frames(app)
	if app.modal.get_node_or_null("AdventureHandbook")==null:out.errors.append("ordinary guide did not mount book");return out
	await esc(app);await frames(app)
	if app.get_viewport().gui_get_focus_owner()!=app.modal_actions.get_node_or_null("M11HandbookReference"):out.errors.append("ordinary guide focus not restored")
	app.s4_menu.card_dex()
	await frames(app)
	var ref:Control=null
	for n:Node in app.modal_actions.get_children():
		if n is Button and n.text=="战斗资料":ref=n;break
	if not await click(app,ref):out.errors.append("normal entry not clickable");return out
	await frames(app)
	var book=app.modal.get_node_or_null("AdventureHandbook")
	if book==null:out.errors.append("normal entry did not reach existing book");return out
	if not book.catalog.is_m11 or book.catalog.campaign_index.get("levels",{}).size()!=300:out.errors.append("M11 wave index missing")
	for tab in 4:
		book._open(tab)
		if book.entries.size()!=[8,14,14,13][tab]:out.errors.append("chapter "+str(tab))
	book._open(0)
	var forms:Dictionary={};var badges:Dictionary={}
	for i in book.entries.size():
		book._select(i)
		for direction in 2:
			for tier in [1,2]:
				book._choose(direction,tier)
				var rid:String=book.catalog.tabs[0][i].routes[direction]
				if not is_instance_valid(book.frames) or not book.frames.has_animation("attack"):out.errors.append(rid)
				else:forms[book.frames.get_instance_id()]=true
				if book.catalog.badge(rid)!=null:badges[rid]=true
				await frames(app,1)
				if book.paper.size.x>book.scroll.size.x+1:out.errors.append("overflow: "+rid)
	if forms.size()!=32 or badges.size()!=16:out.errors.append("forms/badges")
	out.forms=forms.size();out.badges=badges.size()
	book._open(1)
	book.finder.text="G006";book._filter("G006")
	var shell:=-1
	for ei:int in book.catalog.tabs[1].size():
		if book.catalog.tabs[1][ei].id=="shell_thrower":shell=ei;break
	if shell<0 or not book.entries[shell].visible:out.errors.append("G006 search")
	else:book._select(shell)
	await frames(app)
	if not book.catalog.control_waves:
		var integer_waves:=false
		for label in book.paper.find_children("*","Label",true,false):
			if label.text=="G006：第2、5、6波直接出场（拆窝前）":integer_waves=true;break
		out.integer_wave_label=integer_waves
		if not integer_waves:out.errors.append("wave label not integer")
	await snapshot(app,folder,"enemy-search",out)
	var t:int=b.tick
	await frames(app,5)
	if b.tick!=t:out.errors.append("battle advanced inside book")
	await esc(app);await frames(app)
	if not app.modal_open or app.modal.get_node_or_null("AdventureHandbook")!=null:out.errors.append("Esc did not return exactly one page")
	var card_focus:Control=app.get_viewport().gui_get_focus_owner()
	out.card_return_focus=str(card_focus)
	if card_focus!=app.modal_actions.get_node_or_null("CardDexReference"):out.errors.append("card dex focus not restored")
	app.close_modal()
	# Keep original manual pause on the second entry as it was on entry.
	app.paused=true
	app.s4_menu.battle_info()
	await frames(app)
	var button:Control=app.modal_actions.get_node_or_null("BattleReference")
	if not await click(app,button):out.errors.append("battle info reference absent")
	await frames(app)
	book=app.modal.get_node_or_null("AdventureHandbook")
	if book==null:out.errors.append("battle reference did not reach existing book")
	else:
		book._open(0);book._select(7);book._choose(1,2)
		await frames(app)
		await snapshot(app,folder,"guard-evolved",out)
		var close=book.ribbon.get_child(-1)
		await click(app,close);await frames(app)
		if app.modal.get_node_or_null("AdventureHandbook")!=null or not app.modal_open:out.errors.append("close button did not return exactly one page")
		if app.get_viewport().gui_get_focus_owner()!=app.modal_actions.get_node_or_null("BattleReference"):out.errors.append("focus not restored")
	if not app.paused:out.errors.append("already-paused player was unpaused")
	app.close_modal()
	app.paused=player_pause
	if app.model.state.profile.coins!=wallet_before or b.get("speed",null)!=old_speed:out.errors.append("wallet or speed changed")
	out.phase=phase
	await layout_check(app,folder,out)
	await battle_check(app,folder,out)
	return out

static func layout_check(app,folder:String,out:Dictionary)->void:
	out.layouts=[]
	if DisplayServer.get_name()=="headless":
		out.layout_scope="headless: no native window evidence"
		return
	var root:Window=app.get_tree().root
	var old_size:=root.size
	var old_large:bool=app.model.state.settings.large_text
	var arms:Array=[{"size":Vector2i(1280,720),"large":true,"name":"1280-large"},{"size":Vector2i(960,540),"large":false,"name":"960-normal"},{"size":Vector2i(960,540),"large":true,"name":"960-large"}]
	for arm:Dictionary in arms:
		root.size=arm.size
		app.model.state.settings.large_text=arm.large
		await frames(app,8)
		app.show_codex()
		await frames(app,5)
		var book=app.modal.get_node_or_null("AdventureHandbook")
		if not is_instance_valid(book):
			out.errors.append("layout book absent "+arm.name)
			continue
		var viewport:Rect2=app.get_viewport().get_visible_rect()
		var row:Dictionary={"name":arm.name,"window":str(root.size),"viewport":str(viewport.size),"large":book.large_type,"finder_font":book.finder.get_theme_font_size("font_size"),"pages":[]}
		if root.size!=arm.size or book.large_type!=arm.large or row.finder_font!=(17 if arm.large else 15):out.errors.append("native size/type "+arm.name)
		for tab in range(4):
			book._open(tab)
			if tab==0:
				book._select(7);book._choose(1,2)
			elif tab==1:
				book._select(12)
			await frames(app,4)
			var close:Control=book.ribbon.get_child(-1)
			var view_ok:bool=viewport.grow(2.0).encloses(book.get_global_rect()) and viewport.grow(2.0).encloses(close.get_global_rect()) and viewport.grow(2.0).encloses(book.finder.get_global_rect())
			var horizontal_ok:bool=book.paper.size.x<=book.scroll.size.x+1.0
			row.pages.append({"tab":tab,"visible":view_ok,"horizontal":horizontal_ok,"paper_width":book.paper.size.x,"scroll_width":book.scroll.size.x})
			if not view_ok or not horizontal_ok:out.errors.append("clipped page %s / %d"%[arm.name,tab])
			if tab==0:await snapshot(app,folder,arm.name,out)
		out.layouts.append(row)
		await esc(app);await frames(app)
		if app.modal_open:out.errors.append("layout close "+arm.name);app.close_modal()
	root.size=old_size
	app.model.state.settings.large_text=old_large
	await frames(app,8)

static func wait_live(app,b:Dictionary,after:int,needs_enemy:bool=false)->bool:
	var end:=Time.get_ticks_msec()+3000
	while b.phase=="battle" and Time.get_ticks_msec()<end:
		if b.tick>after and (not needs_enemy or not b.enemies.is_empty()):return true
		await frames(app,1)
	return false

static func battle_book(app)->bool:
	var info:Control=app.main_view.find_child("BattleInfo",true,false)
	if not await click(app,info):return false
	await frames(app)
	if not app.modal_open or not is_instance_valid(app.modal_actions):return false
	var ref:Control=app.modal_actions.get_node_or_null("BattleReference")
	if not await click(app,ref):return false
	await frames(app)
	return is_instance_valid(app.modal.get_node_or_null("AdventureHandbook"))

static func battle_back(app)->bool:
	await esc(app);await frames(app)
	if not app.modal_open or is_instance_valid(app.modal.get_node_or_null("AdventureHandbook")):return false
	await esc(app);await frames(app)
	return not app.modal_open

static func battle_check(app,folder:String,out:Dictionary)->void:
	var m=app.model
	var v=app.main_view
	var b:Dictionary=m.state.battle
	var bank:int=b.food
	var count:int=b.guardians.size()
	var bought:=false
	var receipt:Dictionary={"phase_before":b.phase,"food_before":bank,"guards_before":count,"scope":"real normal-food native short battle, not a clear"}
	out.battle=receipt
	if app.modal_open or b.phase!="prep":out.errors.append("battle probe initial prep");return
	for actor:String in ["longneck","bigmouth","mushroom"]:
		if not m.can_recruit(actor) or b.food<int(m.definition(actor).cost):continue
		var pad:int=FarmPolicy.score_pad(m,actor,"forward",0)
		if pad<0 or not m.placement_error(actor,pad).is_empty():continue
		for btn in v.guard_buttons:
			if btn.actor_id!=actor:continue
			var before:int=b.food
			var price:int=m.definition(actor).cost
			if not await click(app,btn):break
			await click_point(app,v.board.get_global_transform_with_canvas()*m.pad_position(pad))
			await frames(app)
			if b.guardians.size()==count+1 and b.food==before-price and b.guardians.back().actor==actor and b.guardians.back().pad==pad:
				bought=true
				receipt.recruit={"actor":actor,"pad":pad,"paid":price,"food_after":b.food}
			break
		if bought:break
	if not bought:out.errors.append("no legal recruit purchase through native roster and real foot");return
	if not await click(app,v.start) or b.phase!="battle" or app.paused:
		out.errors.append("real first wave did not start");return
	if not await wait_live(app,b,int(b.tick),true):
		out.errors.append("real combat not advancing or no live enemy");return
	var first_tick:int=b.tick
	receipt.started_tick=first_tick
	receipt.live_enemies=b.enemies.size()
	var coins:int=m.state.profile.coins
	var speed_before:float=app.speed
	if not await battle_book(app):
		out.errors.append("active combat could not open actual reference");return
	var frozen:int=b.tick
	await app.get_tree().create_timer(0.45).timeout
	receipt.running_modal={"before":frozen,"after":b.tick,"paused":app.paused}
	if b.phase!="battle" or b.tick!=frozen or app.paused:out.errors.append("running combat not suspended by book")
	await snapshot(app,folder,"live-combat-modal",out)
	if not await battle_back(app):out.errors.append("running combat parent close");return
	if not await wait_live(app,b,frozen):
		out.errors.append("running combat failed to resume");return
	receipt.running_resumed_tick=b.tick
	if app.paused:out.errors.append("running combat became manually paused")
	if not await click(app,v.start) or not app.paused:
		out.errors.append("pause via real battle button failed");return
	var held:int=b.tick
	if not await battle_book(app):
		out.errors.append("paused combat could not open actual reference");return
	await app.get_tree().create_timer(0.45).timeout
	if not app.paused or b.tick!=held:out.errors.append("manual pause changed inside book")
	if not await battle_back(app):out.errors.append("paused combat parent close");return
	await app.get_tree().create_timer(0.45).timeout
	receipt.paused_modal={"before":held,"after":b.tick,"paused":app.paused}
	if not app.paused or b.tick!=held or b.phase!="battle":out.errors.append("manual pause not preserved on dismissal")
	if m.state.profile.coins!=coins or app.speed!=speed_before:out.errors.append("active combat book changed wallet or speed")
	await snapshot(app,folder,"live-combat-still-paused",out)

