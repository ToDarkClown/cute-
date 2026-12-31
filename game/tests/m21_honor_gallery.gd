extends "res://tests/m20_collection_navigation.gd"
## Controlled viewport input on formal live campaign, not human QA. Never grants an honor.
func run()->void:
	if not await boot():stop();return
	if app.modal_open:app.close_modal()
	var m=app.model
	var placed:=false
	for idx:int in m.m1_layout().pad_to_cell.size():
		if m.placement_error("bigmouth",idx).is_empty() and m.place("bigmouth",idx):placed=true;break
	if not rec(placed and m.start_wave(),"normal recruitment; live battle, no tutorial overlay"):stop();return
	app.paused=true
	var profile_before:Dictionary=m.state.profile.duplicate(true)
	var profile_sample_ms:=Time.get_ticks_msec()
	if "--m21-narrow" in OS.get_cmdline_user_args():
		if not rec(root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,"true player window keeps project canvas_items scaling"):stop();return
		root.size=Vector2i(1050,700)
		m.state.settings.large_text=true;m.state.settings.reduced_motion=true
		await frames(6)
	var display:=DisplayServer.window_get_current_screen()
	rec(DisplayServer.get_name()!="headless","native screen metrics",{"screen":str(DisplayServer.screen_get_size(display)),"dpi":DisplayServer.screen_get_dpi(display),"workarea":str(DisplayServer.screen_get_usable_rect(display)),"window":str(root.size),"logical_viewport":str(root.get_visible_rect()),"stretch_mode":root.content_scale_mode,"large_text":bool(m.state.settings.large_text),"reduced_motion":bool(m.state.settings.reduced_motion)})
	app.show_codex();await frames(4)
	var journal=app.modal.get_node_or_null("AdventureHandbook")
	if not rec(is_instance_valid(journal),"real campaign handbook"):stop();return
	if not await choose(by_caption(journal,"收藏荣誉"),"honor entry"):stop();return
	await frames(5)
	var book=app.modal.find_child("M19HonorBook",true,false)
	if not rec(is_instance_valid(book),"live honor drawer from real handbook"):stop();return
	for section:String in ["regions","partners","bosses","treasure","games","graduation"]:
		var tab:=book.find_child("M19HonorTab"+section,true,false) as Button
		if not rec(is_instance_valid(tab),"native tab "+section):stop();return
		if not await choose(tab,"honor tab "+section):stop();return
		await frames(5)
		if not rec(book.tab_id==section,"real hit selected "+section):stop();return
		var bounds:Rect2=book.get_global_rect()
		var outliers:Array=[]
		for child in book.find_children("*","Button",true,false):
			if not child.is_visible_in_tree():continue
			var rect:Rect2=child.get_global_rect()
			if rect.position.x<bounds.position.x-2 or rect.end.x>bounds.end.x+2:outliers.append(str(child.name))
		rec(outliers.is_empty(),"horizontal button geometry "+section,{"outside":outliers,"book":str(bounds),"viewport":str(root.size)})
		await photo("honor-"+section)
	if "--m21-extra" in OS.get_cmdline_user_args():
		var snap:Dictionary=book.snapshot_data
		rec(snap.regions.size()==6 and snap.partners.size()==8 and snap.bosses.size()==14 and snap.games.size()==9 and int(snap.forms.total)==32 and int(snap.treasure.total)==891,"effective M19 records and eight complete route pairs")
		if not await choose(book.find_child("M19HonorTabregions",true,false),"region tab again"):stop();return
		if not await choose(book.find_child("M19Regionspring",true,false),"one actual region pin"):stop();return
		await esc()
		rec(app.modal.find_child("M19HonorBook",true,false)==book and book.detail.is_empty(),"first ESC closes detail only")
		if not await choose(book.find_child("M19HonorTabbosses",true,false),"boss tab again"):stop();return
		var chips=book.find_children("M19BossG*","Button",true,false)
		if not rec(chips.size()==14,"all actual boss posts selectable"):stop();return
		if not await choose(chips[2],"third boss post"):stop();return
		var boss_id:String=book.boss_gid
		if not await choose(book.find_child("M19BossCodex",true,false),"honor to actual boss codex"):stop();return
		rec(app.modal.has_node("AdventureHandbook"),"boss link opens primary handbook")
		await esc();book=app.modal.find_child("M19HonorBook",true,false)
		if not rec(is_instance_valid(book) and book.tab_id=="bosses" and book.boss_gid==boss_id,"boss filter and entry retained across actual codex return"):stop();return
		if not await choose(book.find_child("M19HonorTabgames",true,false),"tickets tab again"):stop();return
		if not await choose(book.find_child("M19GamesAlbum",true,false),"tickets open actual album"):stop();return
		rec(app.modal.find_child("CardDexBook",true,false)!=null,"campaign card album")
		await esc();book=app.modal.find_child("M19HonorBook",true,false)
		rec(is_instance_valid(book) and book.tab_id=="games","ESC restored ticket drawer")
	await esc()
	rec(app.modal.has_node("AdventureHandbook"),"close honor drawer returns to entry")
	# Gallery navigation is still read-only. M21 separately keeps real online
	# time while the player remains in the main campaign, including its albums.
	# Verify the only permissible value change; every other field remains equal.
	var observed:Dictionary=app.model.state.profile.duplicate(true)
	var original:Dictionary=profile_before.duplicate(true)
	if original.has("m21_online_gift"):
		var old_gift:Dictionary=original["m21_online_gift"].duplicate(true)
		var new_gift:Dictionary=observed.get("m21_online_gift",{}).duplicate(true)
		var a:int=old_gift.get("elapsed_ms",-1)
		var z:int=new_gift.get("elapsed_ms",-1)
		var wall:=Time.get_ticks_msec()-profile_sample_ms
		var expected:=mini(wall,300000-a)
		var tolerance:=maxi(800,int(wall*.03))
		rec(a>=0 and z>=a and z<=300000 and old_gift.get("elapsed_ms") is int and new_gift.get("elapsed_ms") is int and absi(z-a-expected)<=tolerance,"only bounded, real online elapsed time advanced in the gallery",{"before_ms":a,"after_ms":z,"wall_ms":wall,"expected_ms":expected,"tolerance_ms":tolerance})
		old_gift.erase("elapsed_ms");new_gift.erase("elapsed_ms")
		rec(old_gift==new_gift and observed.has("m21_online_gift"),"gallery preserves gift version, cycle and every other gift field")
		original.erase("m21_online_gift");observed.erase("m21_online_gift")
	rec(original==observed,"read-only gallery: every non-clock profile field unchanged")
	stop()
