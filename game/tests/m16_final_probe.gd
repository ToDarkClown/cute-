extends "res://tests/m15_player_journey.gd"
## Test-only native observer. Parent run() resolves the actual default scene, normal
## economy and fresh formal namespace before invoking observe_game(). Never used by release.
const Budget := preload("res://tests/m16_qa_budget.gd")
const Games := preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const NativeCoords := preload("res://tests/m16_native_coords.gd")
const Ward16 := preload("res://scripts/garden_guard/m16_wardrobe.gd")
var log_: Dictionary = {}
var caveats: Array = []

func _initialize()->void:
	task=option_("--qa=")
	var dir:=OS.get_environment("GG_M16_QA").replace("\\","/").simplify_path()
	if not (task in ["windows","arcade","pet","typing","shop"]) or "--test-user" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless" or not dir.is_absolute_path() or not DirAccess.dir_exists_absolute(dir):
		quit(2);return
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var val:String=OS.get_environment(k).replace("\\","/").simplify_path()
		if val.nocasecmp_to(dir.path_join(str(k).to_lower()))!=0:
			quit(2);return
	report_path=dir.path_join("native.json")
	call_deferred("run")

func write_report(ok:bool)->void:
	if report_path.is_empty():return
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"schema":"m16.formal.native/1","complete":ok,"task":task,"entry":opening,"observed":log_,"checks":observations,"failures":failures,"limits":caveats},"  "))

func picture(w:Window,label:String)->void:
	if not require_(is_instance_valid(w) and w.visible,"actual visible viewport: "+label):return
	await RenderingServer.frame_post_draw
	var file:=report_path.get_base_dir().path_join(label+".png")
	var bitmap:=w.get_texture().get_image()
	verify(bitmap!=null and not bitmap.is_empty() and bitmap.save_png(file)==OK,"rendered game viewport to "+label+".png")

func extent(w:Window, target:String, fraction:float, proof:=true)->Dictionary:
	var id:=w.get_window_id()
	var si:=DisplayServer.window_get_current_screen(id)
	var area:=DisplayServer.screen_get_usable_rect(si)
	var screen:=DisplayServer.screen_get_size(si)
	var native:=DisplayServer.window_get_size(id)
	var pos:=DisplayServer.window_get_position(id)
	var rect:=Rect2i(pos,native)
	var ratio:=maxf(float(native.x)/maxi(1,area.size.x),float(native.y)/maxi(1,area.size.y))
	var xy:=DisplayServer.screen_get_position(si)
	var item:={"screen_xy":[xy.x,xy.y],"screen_wh":[screen.x,screen.y],"window_id":id,"window_rect":str(rect),"screen":str(screen),"usable":str(area),"dpi":DisplayServer.screen_get_dpi(si),"logical":str(w.content_scale_size),"scale":w.content_scale_factor,"max_axis_fraction":ratio}
	log_.get_or_add("geometry",{})[target]=item
	verify(w.visible and native==w.size and area.grow(4).encloses(rect),"onscreen real OS client bounds: "+target)
	if proof:verify(ratio>=fraction-.075 and ratio<=fraction+.08,"intended prominent first-open screen fraction: "+target)
	var expected:=option_("--screen=")
	if not expected.is_empty():verify(expected=="%dx%d"%[screen.x,screen.y],"actual physical display matches "+expected+" for "+target)
	return item

func observe_game()->void:
	if not require_(host.current=="G001" and not host.had_save,"default new G001 account without injected progress"):return
	caveats.append("Application input callbacks, native DisplayServer geometry and game-viewport captures. No OS screenshots, no external keyboard input recording, no human playtest.")
	match task:
		"windows":await check_windows()
		"arcade":await check_arcade()
		"pet":await check_pet()
		"typing":await check_typing()
		"shop":await check_shop()

func check_windows()->void:
	extent(app.get_window(),"main",.88)
	await picture(app.get_window(),"main-first")
	for pair in [["garden",.57],["typing",.43],["pet",.38]]:
		var mode:String=pair[0]
		app.switch_mode(mode);await frames(6)
		var end:=Time.get_ticks_msec()+10000
		var count:=0;var last:=Vector2i.ZERO
		while Time.get_ticks_msec()<end and count<4:
			var win:Window=app.current_window()
			var expected:Vector2i=Vector2i(480,300) if mode=="garden" else Vector2i(236,200)
			if mode=="typing":
				expected=app.desktop_view.typing_view.canvas if is_instance_valid(app.desktop_view.typing_view) else Vector2i.ZERO
			count=count+1 if win.size==last and win.content_scale_size==expected and win.visible and (mode!="typing" or app.typing_window_wait_until==0) else 0
			last=win.size;await frames(2)
		if not require_(count>=4,"actual mode-specific client and logical content settled: "+mode):return
		if not require_(app.model.state.mode==mode and app.current_window()==app.companion_window,"entered actual "+mode):return
		extent(app.current_window(),mode,pair[1]);await picture(app.current_window(),mode+"-first")
	var w:Window=app.companion_window
	var pet_old:=w.size
	var scale0:float=app.companion_scale("pet")
	var menu_lib=load("res://scripts/garden_guard/s6_pet_menu.gd").new(app)
	menu_lib.show_pet();await frames(10)
	var menu:Window=app.companion_menu
	var menu0:=menu.size
	var hit0:=Vector2.ZERO
	extent(menu,"menu-at-default",0,false)
	await picture(menu,"pet-menu-default")
	hit0=await NativeCoords.click_probe(self,menu,"default")
	app.close_modal();await frames(6)
	# Most high-DPI screens start above 1x. Stay inside the supported range.
	var to:float=scale0*.75 if scale0>=2.6 else scale0*1.25
	app.set_companion_scale("pet",to);await frames(12)
	var pet_new:=w.size
	menu_lib.show_pet();await frames(12)
	var hit1:=Vector2.ZERO
	var scaled_menu_size:=menu.size
	extent(menu,"menu-after-scale",0,false);await picture(menu,"pet-menu-after-resize")
	hit1=await NativeCoords.click_probe(self,menu,"scaled")
	var screen_ratio:=float(pet_new.x)/maxi(1,pet_old.x)
	var menu_ratio:=float(scaled_menu_size.x)/maxi(1,menu0.x)
	log_["menu_resize"]={"old_pet":str(pet_old),"new_pet":str(pet_new),"old_menu":str(menu0),"new_menu":str(scaled_menu_size),"old_hit":str(hit0),"new_hit":str(hit1),"pet_ratio":screen_ratio,"menu_ratio":menu_ratio}
	verify(absf(screen_ratio-1.0)>.045 and absf(menu_ratio-1.0)>.045 and (menu_ratio-1.0)*(screen_ratio-1.0)>0,"physical menu grows/shrinks with actual companion client")
	verify(hit0.x>0 and hit1.x>0 and (hit1.x-hit0.x)*(screen_ratio-1)>0,"visible button hit-region changes with companion, not only menu shell")
	app.close_modal();app.switch_mode("main")

func check_arcade()->void:
	var entries:=Games.entries()
	verify(entries.size()==9,"nine real registered arcade entries")
	# Card packs are a shared main-window cabinet; open last, no irreversible purchase.
	entries.sort_custom(func(a,b):return int(a.id=="play_pack")<int(b.id=="play_pack"))
	for row in entries:
		var id:String=row.id
		app.start_arcade_game(id,1)
		var limit:=Time.get_ticks_msec()+13000
		while Time.get_ticks_msec()<limit:
			if (id=="play_pack" and app.card_stage) or (id!="play_pack" and app.desktop_view.activity_open() and app.companion_window.visible):break
			await frames(2)
		if id=="play_pack":
			if not require_(bool(app.card_stage),"actual shared card-pack cabinet loaded"):return
			extent(app.get_window(),id,.88);await picture(app.get_window(),id)
			await cabinet_volume(id,app.get_window(),app.modal)
		else:
			if not require_(app.desktop_view.activity_open() and Games.session_kind(app.model.state.camp)==id,"actual requested minigame loaded: "+id):return
			await frames(7)
			extent(app.companion_window,id,.78);await picture(app.companion_window,id)
			await cabinet_volume(id,app.companion_window,app.desktop_view)
			app.desktop_view.exit_activity();await frames(8)
			if not require_(not app.desktop_view.activity_open() and app.arcade_source.is_empty(),"clean exit of "+id):return

func native_click(w:Window,pt:Vector2)->void:
	var move:=InputEventMouseMotion.new()
	move.position=pt;move.global_position=pt;move.relative=Vector2.ONE;w.push_input(move,true)
	for down in [true,false]:
		var ev:=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=down;ev.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.position=pt;ev.global_position=pt;w.push_input(ev,true);await frames(1)
	await frames(2)

func cabinet_volume(id:String,w:Window,area:Control)->void:
	var panel:=area.find_child("ArcadeVolumeSettings",true,false) as Panel
	if not require_(is_instance_valid(panel) and not panel.visible and panel.get_window()==w and not w.is_embedded(),"real standalone volume panel available "+id):return
	var button:=panel.get_parent().get_node_or_null("ArcadeToolbar/Volume") as Button
	if not require_(is_instance_valid(button) and button.is_visible_in_tree(),"volume click target visible "+id):return
	var point:=button.get_global_transform_with_canvas()*(button.size*.5)
	var physical:=w.get_final_transform()*point
	verify(Rect2(Vector2.ZERO,Vector2(w.size)).has_point(physical),"volume click target is inside physical client "+id)
	await native_click(w,point);var opened:=panel.is_visible_in_tree()
	verify(opened,"clicking icon actually opens slider at native size "+id)
	await native_click(w,Vector2(4,4))
	verify(not panel.visible,"outside click dismisses native slider "+id)
	log_.get_or_add("cabinet_volume",{})[id]={"center_px":str(physical),"opened":opened,"closed":not panel.visible}
func ensure_corgi()->bool:
	if app.model.state.camp.selected_companion_id!="bigmouth":
		app.model.camp_goals.select_actor("bigmouth");app.commit("","click")
	app.switch_mode("pet");await frames(15)
	var life=app.desktop_view.pet_life
	return require_(is_instance_valid(life) and life.actor=="bigmouth" and is_instance_valid(life.motion.body),"actual pet life + body bound to corgi")

func check_pet()->void:
	if not await ensure_corgi():return
	var life=app.desktop_view.pet_life
	var body:AnimatedSprite2D=life.motion.body
	var sheet:SpriteFrames=body.sprite_frames
	var clips:={}
	for clip in sheet.get_animation_names():
		var n:=sheet.get_frame_count(clip)
		var unique:={}
		var samples:=mini(n,8)
		if not require_(n>0,"actual clip has frames: "+str(clip)):return
		var strip:=Image.create_empty(samples*112,112,false,Image.FORMAT_RGBA8)
		var selected:=[]
		for j in samples:selected.append(roundi(j*(n-1.0)/maxi(samples-1,1)))
		for i in n:
			var frame:=sheet.get_frame_texture(clip,i)
			if not require_(frame!=null and frame.get_size().x>0,"load frame "+str(clip)+" "+str(i)):return
			var im:=frame.get_image()
			if not require_(im!=null and not im.is_empty() and im.get_used_rect().has_area(),"nontransparent pixels "+str(clip)+" "+str(i)):return
			unique[hash(im.get_data())]=true
			var col:=selected.find(i)
			if col>=0:
				# Fit the whole source frame rather than align by its alpha box: walking/bobbing
				# and cropping remain visible. Full-size original pixels are never altered.
				var scale_:float=minf(108.0/im.get_width(),108.0/im.get_height())
				im.resize(maxi(1,roundi(im.get_width()*scale_)),maxi(1,roundi(im.get_height()*scale_)),Image.INTERPOLATE_LANCZOS)
				im.convert(Image.FORMAT_RGBA8)
				strip.blit_rect(im,Rect2i(Vector2i.ZERO,im.get_size()),Vector2i(col*112+(112-im.get_width())/2,(112-im.get_height())/2))
		var strip_name:="bound-animation-%s.png"%str(clip).validate_filename()
		verify(strip.save_png(report_path.get_base_dir().path_join(strip_name))==OK,"contact strip of real bound frames: "+str(clip))
		var first:=sheet.get_frame_texture(clip,0)
		clips[clip]={"frames":n,"distinct_pixel_frames":unique.size(),"sample_indices":selected,"native_frame_strip":strip_name,"dimensions":str(first.get_size())}
		if clip in [&"walk",&"sleep_loop"]:verify(n>=2 and unique.size()>=2,"motion has distinct rendered source frames: "+str(clip))
	log_["actual_bound_clips"]=clips
	log_["visible_pet"]={"actor":life.actor,"body_scale":str(body.scale),"foot":str(life.foot()),"mouth":str(life.food_contact()),"texture_filter":body.texture_filter}
	await picture(app.companion_window,"corgi-default")
	if app.desktop_view.food_available("snack"):
		life.offer_food("snack",life.foot())
		var fed:=false;var samples:=[]
		for i in 280:
			await frames(1)
			if life.meal_left>0:
				fed=true
				samples.append({"remaining":life.meal_left,"contact":str(life.food_contact()),"clip":str(body.animation),"frame":body.frame})
				if samples.size()==1 or (life.meal_left<.19 and not log_.has("last_bite")):
					if samples.size()!=1:log_.last_bite=true
					await picture(app.companion_window,"biscuit-"+("approach" if samples.size()==1 else "contact"))
			elif fed:break
		log_["biscuit"]=samples;verify(fed and life.meal_left<=0,"real feeding sequence reached and completed")
	else:verify(false,"fresh QA account has normal snack for native feed interaction")
	# Use the PUBLIC desktop-furniture menu transaction, not the retired in-pet prop.
	var piece:="cushion"
	var menu_ui=load("res://scripts/garden_guard/s6_pet_menu.gd").new(app)
	if not await Budget.buy_cushion(self,life,menu_ui):return
	if require_(app.desk_furniture.placed(piece) and app.desk_furniture.windows.has(piece),"real cushion bought/placed through normal furniture menu"):
		var fw:Window=app.desk_furniture.windows[piece]
		var tex:=body.sprite_frames.get_frame_texture(body.animation,body.frame)
		var alpha:Rect2i=tex.get_image().get_used_rect()
		var visible:Vector2=Vector2(alpha.size)*body.get_global_transform().get_scale().abs()*float(app.desktop_view.window_factor())
		var fim:=fw.get_texture().get_image()
		var fvis:=Vector2(fim.get_used_rect().size)*Vector2(fw.size)/Vector2(fim.get_size())
		var ratio:=fvis.x/maxf(1,visible.x)
		log_["cushion_fit"]={"pet_body_visible":str(visible),"furniture_visible":str(fvis),"furniture_to_pet_width":ratio,"actual_cost":log_.cushion_purchase.price,"physical_pet":str(app.companion_window.position),"physical_cushion":str(fw.position)}
		verify(ratio>1.0 and ratio<2.55,"native cushion fits the visible body, not a transparent source cell")
		await picture(fw,"cushion-native")
		life.begin_desk_visit(piece,true)
		var end:=Time.get_ticks_msec()+22000
		var trace:=[]
		var last:=""
		while Time.get_ticks_msec()<end and life.state!="desk_sleep":
			if life.state!=last:
				last=life.state;trace.append({"state":last,"clip":str(body.animation),"foot":str(app.desktop_foot())})
			await frames(2)
		log_["rest_visit_states"]=trace
		verify(life.state=="desk_sleep","actual pet completed the walk/board/settle on separately placed cushion")
		if life.state=="desk_sleep":
			await frames(12)
			log_["native_rest"]={"action":life.state,"clip":str(body.animation),"pet_rect":str(Rect2i(app.companion_window.position,app.companion_window.size)),"cushion_rect":str(Rect2i(fw.position,fw.size)),"foot":str(app.desktop_foot())}
			await picture(app.companion_window,"corgi-cushion-sleep-native")
			await join_sleep_layers(app.companion_window,fw)
			verify(body.animation in [&"sleep",&"sleep_loop"],"sleep selects the actual lying clip, not idle/walk or held")
	caveats.append("Every bound animation was sampled from real sprite frames; absence of hover, foot sliding, edge blur and exact anatomic mouth contact requires movement contact sheet / native review. Pixel differences alone do not prove articulation.")
	app.switch_mode("main")

func join_sleep_layers(pet_window:Window,cushion_window:Window)->void:
	# Privacy-preserving reconstruction, NOT an OS screen capture. Actual companion
	# and furniture viewports only; align native positions and keep each layer's alpha.
	await RenderingServer.frame_post_draw
	var total:=Rect2i(pet_window.position,pet_window.size).merge(Rect2i(cushion_window.position,cushion_window.size))
	if not total.has_area() or total.size.x>5000 or total.size.y>4000:return
	var canvas:=Image.create_empty(total.size.x,total.size.y,false,Image.FORMAT_RGBA8)
	canvas.fill(Color("#f2f0e9"))
	for win:Window in [cushion_window,pet_window]:
		var im:=win.get_texture().get_image()
		if im==null or im.is_empty():return
		im.convert(Image.FORMAT_RGBA8)
		if im.get_size()!=win.size:im.resize(win.size.x,win.size.y,Image.INTERPOLATE_LANCZOS)
		canvas.blend_rect(im,Rect2i(Vector2i.ZERO,im.get_size()),win.position-total.position)
	verify(canvas.save_png(report_path.get_base_dir().path_join("native-pet-over-cushion-reconstructed.png"))==OK,"actual native pet and cushion layers shown at measured screen positions")
	caveats.append("The cushion composition is reconstructed from two game window framebuffers on neutral background; no application outside the game or OS Z-order was captured.")

func check_typing()->void:
	app.switch_mode("typing");await frames(15);await create_timer(1.45).timeout
	if not require_(app.typing_mode() and app.current_window().visible and not app.modal_open,"normal live typing mode open"):return
	var streams:=[]
	for player in app.audio.music_players():
		if is_instance_valid(player):
			streams.append({"db":player.volume_db,"active":player.has_stream_playback()})
			verify(not player.has_stream_playback() and player.volume_db<=-79,"typing BGM stopped, not just masked")
	log_["music_while_typing"]=streams
	var view=app.desktop_view.typing_view
	app.dispatch_typing_events(PackedInt32Array([30]))
	var voice=app.typing_voice
	if not require_(is_instance_valid(voice) and voice.playing and voice.prepared=="keyboard" and voice.bus==app.audio.WINDOW_BUS,"key-down started mechanical PCM on window volume bus"):return
	var step:int=voice.key_variant
	log_["key_down"]={"phase":step,"stream_class":voice.stream.get_class(),"hz":voice.stream.mix_rate,"bus":voice.bus}
	await create_timer(.09).timeout
	app.dispatch_typing_events(PackedInt32Array([30,30|view.RELEASE,2049]))
	verify(voice.key_variant==step,"held repeat, release and mouse add no key strike")
	app.dispatch_typing_events(PackedInt32Array([31]))
	verify(voice.key_variant!=step and voice.playing,"next independent key starts a fresh strike")
	app.dispatch_typing_events(PackedInt32Array([31|view.RELEASE]))
	app.switch_mode("main");await create_timer(1.4).timeout
	var positions:={}
	for player in app.audio.music_players():
		if is_instance_valid(player) and player.playing and not player.stream_paused and player.volume_db> -65:positions[player]=player.get_playback_position()
	await create_timer(.17).timeout
	var advancing:=false
	for p in positions:advancing=advancing or p.get_playback_position()>float(positions[p])
	verify(advancing,"main music resumed and playback clock advanced")
	caveats.append("Tests audio playback and stream state, not physical loudspeaker subjective timbre.")

func check_shop()->void:
	var model=app.model
	var shop=model.cosmetic_shop
	var profile:Dictionary=model.state.profile
	var cuff:="m16_folded_leaf_cuff";var moth:="m16_paper_moth"
	if not require_(shop.by_id.has(cuff) and shop.by_id.has(moth),"new products live on real formal model"):return
	var damaged_fixture:=false;var old_snapshot_ok:=false
	var records:=[]
	for item in shop.items:
		if not Ward16.is_hat(item):continue
		var targets:Array=item.targets
		for target in targets:verify(target in ["fog","longneck"],"hat offered only for fog or longneck "+str(item.id))
		records.append({"id":item.id,"targets":targets})
	log_["retail_hats"]=records
	for legacy_id in shop.archive_targets:
		var legacy_targets:Array=shop.archive_targets[legacy_id]
		for target in legacy_targets:
			if target in ["fog","longneck"]:continue
			var copy:Dictionary=profile.duplicate(true)
			if not copy.cosmetics.owned.has(legacy_id):copy.cosmetics.owned.append(legacy_id)
			copy.cosmetics.equipped[target]={"head":legacy_id}
			var before:Dictionary=copy.duplicate(true)
			if not shop.validate(copy).is_empty():damaged_fixture=true;continue
			old_snapshot_ok=shop.outfit(copy,target).get("head","")!=legacy_id and copy==before and not shop.apply_outfit(copy,target,{"head":legacy_id}).is_empty()
			if old_snapshot_ok:log_["compat_fixture"]={"target":target,"id":legacy_id,"scope":"detached clone only; not actual save migration"};break
		if old_snapshot_ok:break
	verify(old_snapshot_ok and not damaged_fixture,"archived owned hat survives validation and remains owned; cannot re-equip on retired target")
	if not Budget.fund(self,int(shop.by_id[cuff].price),"ear-cuff"):return
	var coins:int=profile.coins
	var before_owned:Array=profile.cosmetics.owned.duplicate()
	var nav:=app.main_view.find_child("CosmeticShopButton",true,false) as Button
	if not require_(is_instance_valid(nav) and nav.is_visible_in_tree(),"real store navigation button available"):return
	await click_control(nav)
	var end:=Time.get_ticks_msec()+16000
	while Time.get_ticks_msec()<end:
		if app.shop_open() and is_instance_valid(app.shop_view) and app.shop_view.grid.get_child_count()>0:break
		await frames(2)
	if not require_(app.shop_open() and is_instance_valid(app.shop_view),"opened actual formal storefront"):return
	var sv=app.shop_view
	var tile:=sv.grid.find_child("Product_"+cuff,true,false) as Control
	if not require_(sv.target=="bigmouth" and is_instance_valid(tile),"new ear cuff visible in real corgi catalogue"):return
	for node in sv.grid.get_children():
		var id:=str(node.name).trim_prefix("Product_")
		if shop.by_id.has(id):verify(not Ward16.is_hat(shop.by_id[id]),"corgi storefront contains no archived hat: "+id)
	# An oversized tile can still be partly clipped after ensure_control_visible.
	# A player clicks the visible part, not the geometrical centre outside a ScrollContainer.
	await frames(10)
	var scroller:ScrollContainer=sv.scroll
	var trace:=[]
	var hovered:Vector2=scroller.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new();move.position=hovered;move.relative=Vector2.ONE;move.global_position=hovered;app.get_window().push_input(move,true)
	for turn in 18:
		var exposed:=tile.get_global_rect().intersection(scroller.get_global_rect())
		trace.append({"turn":turn,"position":scroller.scroll_vertical,"max":scroller.get_v_scroll_bar().max_value,"page":scroller.get_v_scroll_bar().page,"visible":str(exposed),"hover":str(app.get_window().gui_get_hovered_control())})
		if exposed.size.y>=30 and exposed.size.x>=24:break
		for down in [true,false]:
			var wheel:=InputEventMouseButton.new();wheel.position=hovered;wheel.global_position=hovered;wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN;wheel.pressed=down;wheel.factor=1.0
			app.get_window().push_input(wheel,true);await frames(1)
		await frames(2)
	log_["actual_wheel_scroll"]=trace
	var tile_box:=tile.get_global_rect()
	var visible_box:Rect2=tile_box.intersection(sv.scroll.get_global_rect()).intersection(tile.get_viewport_rect())
	var target:=visible_box.get_center()
	log_["shop_hit_before"]={"tile":str(tile_box),"scroll":str(sv.scroll.get_global_rect()),"visible":str(visible_box),"point":str(target),"scrolled":sv.scroll.scroll_vertical,"selected_before":sv.selected.get("id","")}
	await picture(app.get_window(),"corgi-cuff-before-hit")
	if not require_(visible_box.has_area() and visible_box.size.x>8 and visible_box.size.y>8,"ear cuff has actual exposed pixels within scroll clip"):return
	await native_click(app.get_window(),target);await frames(7)
	log_["shop_hit_after"]={"selected":sv.selected.get("id",""),"hover":str(app.get_window().gui_get_hovered_control()),"detail":sv.detail.text,"visible":sv.action_button.visible,"disabled":sv.action_button.disabled,"money":profile.coins,"save_failure":app.save_failure,"store_blocked":app.store.blocked}
	await picture(app.get_window(),"corgi-cuff-hit-result")
	if not require_(sv.selected.get("id","")==cuff,"actual click on visible corgi-ear-cuff card selected the requested SKU"):return
	if not require_(is_instance_valid(sv.action_button) and not sv.action_button.disabled,"real buy-and-wear button enabled"):return
	await picture(app.get_window(),"corgi-cuff-shop-preview")
	await click_control(sv.action_button);await frames(9)
	var price:int=shop.by_id[cuff].price
	verify(profile.coins==coins-price and shop.outfit(profile,"bigmouth").get("head","")==cuff and before_owned.all(func(i):return profile.cosmetics.owned.has(i)),"real buy-and-wear UI charges exactly one normal price, equips cuff and preserves previous items")
	log_["purchase"]={"before":coins,"after":profile.coins,"price":price,"visible":shop.outfit(profile,"bigmouth")}
	await picture(app.get_window(),"corgi-cuff-shop-equipped");app.close_modal()
	if await ensure_corgi():await picture(app.companion_window,"corgi-ear-cuff")
	app.switch_mode("main")
	caveats.append("Detached historical purchase compatibility is separate from the fresh-account model transaction. Pixel attachment correctness remains an anatomical visual review.")
