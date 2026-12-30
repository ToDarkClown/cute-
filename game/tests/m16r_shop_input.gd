extends "res://tests/m16_final_probe.gd"
## Test-only, fresh four-dir accounts. Win32 mouse input to this process's checked HWND.
var input_seq:int=0
var sview
var dir_r:String

func _initialize()->void:
	task=option_("--qa=")
	dir_r=OS.get_environment("GG_M16R_SHOP").replace("\\","/").simplify_path()
	if task not in ["before","after","trade","reopen","matrix","extra"] or "--test-user" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless" or not dir_r.is_absolute_path() or not dir_r.get_file().begins_with("m16r-shop-"):quit(2);return
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		if dir_r.path_join(str(key).to_lower()).nocasecmp_to(OS.get_environment(key).replace("\\","/").simplify_path())!=0:quit(2);return
	report_path=dir_r.path_join("native.json");call_deferred("run")

func os_input(point:Vector2,action:String,what:String,w:Window=null,popup_client:=false)->bool:
	if w==null:w=app.get_window()
	var base:=Vector2(w.size) if popup_client else Vector2(w.content_scale_size)
	var k:=minf(w.size.x/base.x,w.size.y/base.y)
	var pos:=Vector2i((point*k+(Vector2(w.size)-base*k)*.5).round())
	if popup_client:pos=Vector2i(point.round())
	var seq:=input_seq;input_seq+=1
	var path:=dir_r.path_join("input-%03d.json"%seq);var reply:=dir_r.path_join("ack-%03d.json"%seq)
	var req:={"pid":OS.get_process_id(),"hwnd":DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,w.get_window_id()),"action":action,"label":what,"title":w.title,"size":[w.size.x,w.size.y],"xy":[pos.x,pos.y]}
	var f:=FileAccess.open(path+".partial",FileAccess.WRITE);f.store_string(JSON.stringify(req));f.close();DirAccess.rename_absolute(path+".partial",path)
	var until:=Time.get_ticks_msec()+3500
	while Time.get_ticks_msec()<until and not FileAccess.file_exists(reply):await frames(1)
	var d:Variant=JSON.parse_string(FileAccess.get_file_as_string(reply)) if FileAccess.file_exists(reply) else null
	await frames(4)
	return require_(d is Dictionary and d.get("ok",false),"native "+action+" "+what)

func press_(c:Control,what:String)->bool:
	if not require_(is_instance_valid(c) and c.is_visible_in_tree(),what+" control actually visible"):return false
	return await os_input(c.get_global_rect().get_center(),"click",what)

func open_()->bool:
	var nav:=app.main_view.find_child("CosmeticShopButton",true,false) as Button
	if not await press_(nav,"open official storefront"):return false
	var until:=Time.get_ticks_msec()+8000
	while Time.get_ticks_msec()<until and not app.shop_open():await frames(2)
	if not require_(app.shop_open(),"real store opened"):return false
	sview=app.shop_view;await frames(10);return true

func choose_actor(id:String)->bool:
	var sel:OptionButton=sview.targets
	if sel.get_item_metadata(sel.selected)==id:return true
	var idx:=-1
	for j in sel.item_count:
		if sel.get_item_metadata(j)==id:idx=j;break
	if not require_(idx>=0,"existing actor option "+id):return false
	if not await press_(sel,"open actor choices"):return false
	var popup:PopupMenu=sel.get_popup()
	if not require_(popup.visible,"native actor chooser shown"):return false
	# PopupMenu is a native child or an embedded subwindow, not the OptionButton's rect.
	var pt:=Vector2(popup.size.x*.5,popup.size.y*(idx+.5)/float(sel.item_count))
	log_.get_or_add("choosers",[]).append({"embedded":popup.is_embedded(),"popup_pos":str(popup.position),"popup_size":str(popup.size),"index":idx,"count":sel.item_count,"text":sel.get_item_text(idx)})
	if popup.is_embedded():
		if not await os_input(Vector2(popup.position)+pt,"click","pick actor "+id):return false
	else:
		if not await os_input(pt,"click","pick actor "+id,popup,true):return false
	await frames(8)
	return require_(sview.target==id,"player chooser selected "+id)

# M18 expanded the catalog substantially. Use the actual player's category selector,
# not a fixed pre-M18 scroll distance, and continue to click the real product card.
func choose_category_(id:String)->bool:
	var sel:OptionButton=sview.category_picker
	if sel.selected>=0 and sel.get_item_metadata(sel.selected)==id:return true
	var idx:=-1
	for j in sel.item_count:
		if sel.get_item_metadata(j)==id:idx=j;break
	if not require_(idx>=0,"actual category exists "+id):return false
	if not await press_(sel,"open category choices"):return false
	var popup:PopupMenu=sel.get_popup()
	if not require_(popup.visible,"native category chooser shown"):return false
	var pt:=Vector2(popup.size.x*.5,popup.size.y*(idx+.5)/float(sel.item_count))
	if popup.is_embedded():
		if not await os_input(Vector2(popup.position)+pt,"click","category "+id):return false
	else:
		if not await os_input(pt,"click","category "+id,popup,true):return false
	await frames(8)
	return require_(sview.category==id,"player category selected "+id)

func choose_sku(id:String)->bool:
	var tile:=sview.grid.get_node_or_null("Product_"+id) as Button
	if not require_(tile!=null,"actual shelf contains "+id):return false
	var scroll:ScrollContainer=sview.scroll
	for i in 50:
		var rect:=tile.get_global_rect();var sc:=scroll.get_global_rect()
		var part:=rect.intersection(sc.grow(-6))
		if part.size.x>12 and part.size.y>30:
			if not await os_input(part.get_center(),"click","choose "+id):return false
			await frames(8)
			return require_(sview.selected.get("id","")==id,"selected SKU matches clicked card "+id)
		var prev:=scroll.scroll_vertical
		if not await os_input(sc.get_center(),"down" if rect.position.y>=sc.end.y-40 else "up","scroll to "+id):return false
		log_.get_or_add("wheel",[]).append([prev,scroll.scroll_vertical])
		if prev==scroll.scroll_vertical and i>3:break
	return require_(false,"visible card reachable by native wheel "+id)

func collect_(label:String)->Dictionary:
	var btn:Button=sview.action_button
	var row:Control=btn.get_parent();var panel:PanelContainer=sview.scroll.get_parent().get_parent()
	var bounds:=panel.get_global_rect();var hit:=btn.get_global_rect()
	var sty:=btn.get_theme_stylebox("disabled" if btn.disabled else "normal")
	var painted:=hit;var vp:=btn.get_viewport_rect()
	if sty is StyleBoxTexture or sty is StyleBoxFlat:painted=hit.grow_individual(sty.get_expand_margin(SIDE_LEFT),sty.get_expand_margin(SIDE_TOP),sty.get_expand_margin(SIDE_RIGHT),sty.get_expand_margin(SIDE_BOTTOM))
	var r:={"sku":sview.selected.get("id",""),"state":btn.text,"disabled":btn.disabled,"panel":str(bounds),"row":str(row.get_global_rect()),"button":str(hit),"painted":str(painted),"viewport":str(vp),"size":str(app.get_window().size),"left_inset":hit.position.x-bounds.position.x,"right_inset":bounds.end.x-hit.end.x,"paint_right_inset":bounds.end.x-painted.end.x,"row_right_inset":bounds.end.x-row.get_global_rect().end.x,"minimum":str(btn.get_combined_minimum_size()),"column":str(sview.scroll.get_parent().get_global_rect()),"bottom_inset":bounds.end.y-painted.end.y}
	log_.get_or_add("layouts",{})[label]=r
	return r

func observe_game()->void:
	if not require_(host.current=="G001","genuine formal G001"):return
	if task=="extra":await extra_();return
	if task=="matrix":await matrix_();return
	if task=="trade" or task=="reopen":
		await trading_(task=="reopen");return
	if not await open_():return
	if not await choose_actor("fog"):return
	if not await choose_sku("fog_fieldwear"):return
	var d:=collect_("locked-fog")
	if not require_(sview.action_button.disabled and sview.action_button.text=="需先解锁守卫","actual locked product state"):return
	await picture(app.get_window(),"locked-fog")
	print("SHOP_GEOMETRY ",JSON.stringify(d))
	if task=="before":return
	layout_ok_(d,"locked product")
	# Real shared product on a locked wearer, as in the owner's screenshot.
	if not await choose_sku("m16_paper_moth"):return
	if not require_(sview.action_button.disabled and sview.action_button.text=="需先解锁守卫","shared 7200 item cannot be purchased/applied for this locked target"):return
	await picture(app.get_window(),"locked-paper-moth")
	var w:Window=app.get_window();var initial:=w.size
	for mode in ["compact","maximized","restored"]:
		if mode=="compact":w.size=Vector2i(1280,720)
		elif mode=="maximized":w.mode=Window.MODE_MAXIMIZED
		else:w.mode=Window.MODE_WINDOWED;await frames(3);w.size=initial
		await frames(12)
		layout_ok_(collect_(mode),mode+" ordinary font")
	# Controlled setting only, rebuilding the real shop with the actual large text setting.
	if not await close_():return
	app.model.state.settings.large_text=true;app.refresh_text_size();await frames(12)
	if not await open_():return
	if not await choose_actor("fog") or not await choose_sku("m16_paper_moth"):return
	layout_ok_(collect_("large"),"large font locked")
	await picture(w,"locked-paper-moth-large")
	w.size=Vector2i(1280,720);await frames(10);layout_ok_(collect_("large-compact"),"compact large")
	w.mode=Window.MODE_MAXIMIZED;await frames(10);layout_ok_(collect_("large-max"),"max large")
	w.mode=Window.MODE_WINDOWED;await frames(4);w.size=initial;await frames(8);layout_ok_(collect_("large-restore"),"restore large")

func layout_ok_(d:Dictionary,what:String)->void:
	verify(d.paint_right_inset>=6 and d.bottom_inset>=6 and d.left_inset>=0,what+" hit and nine-slice paint strictly inside paper")
	var b:Button=sview.action_button
	var st:StyleBox=b.get_theme_stylebox("disabled" if b.disabled else "normal")
	var tx:float=b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
	verify(b.size.x+.5>=tx+st.get_margin(SIDE_LEFT)+st.get_margin(SIDE_RIGHT),what+" full label fits without clipping")

func close_()->bool:
	var c:=sview.find_child("JournalClose",true,false) as Button
	if not await press_(c,"dismiss actual store"):return false
	await frames(8)
	return require_(not app.shop_open(),"store fully closed")

func mem_()->Dictionary:
	return {"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"objects":Performance.get_monitor(Performance.OBJECT_COUNT),"orphan":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"video_texture_bytes":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)}

func at_(actor:String,slot:String)->String:
	return str(app.model.cosmetic_shop.outfit(app.model.state.profile,actor).get(slot,""))

func extra_()->void:
	var model=app.model
	var p:Dictionary=model.state.profile
	if not require_(not host.had_save and p.coins==6000,"fresh isolated stock exercise with explicit receipts"):return
	caveats.append("CONTROLLED STOCK ONLY. Added required crop/badge counts to this throwaway fixture; neither was naturally earned. No ownership or purchase result injected. The subsequent exchanges/purchases were real buttons and actual debits.")
	if not await open_() or not await press_(sview.scope_buttons.scene,"enter scene goods for controlled exchange"):return
	if not await choose_sku("scene_plot_keyhole"):return
	var mats:Dictionary=model.state.camp.materials
	var material:String=model.Garden.material("daikon")
	var oldstock:int=mats.get(material,0)
	mats[material]=3;await frames(6)
	log_.get_or_add("controlled_exchange",{})["crop"]={"name":material,"old_stock":oldstock,"test_stock":3}
	if not require_(not sview.action_button.disabled and "兑换并应用" in sview.action_button.text,"sufficient crops display real exchange action"):return
	layout_ok_(collect_("enough-crops"),"sufficient crop price")
	if not await press_(sview.action_button,"redeem three crops through retail"):return
	verify(mats[material]==0 and p.coins==6000 and at_("scene_plot","skin")=="scene_plot_keyhole","actual material debit and skin equip; no currency debit")
	if not await choose_sku("scene_plot_sundial"):return
	var oldtoken:int=p.arcade_tokens.get("play_ball",0)
	p.arcade_tokens.play_ball=2;await frames(6)
	log_.controlled_exchange["token"]={"name":"play_ball","old_stock":oldtoken,"test_stock":2}
	if not require_(not sview.action_button.disabled and "兑换并应用" in sview.action_button.text,"sufficient arcade badges enable real exchange"):return
	layout_ok_(collect_("enough-tokens"),"adequate badge price")
	if not await press_(sview.action_button,"redeem two badges through retail"):return
	verify(p.arcade_tokens.play_ball==0 and p.coins==6000 and at_("scene_plot","skin")=="scene_plot_sundial","actual badge debit and skin equip, no currency debit")
	if not await press_(sview.scope_buttons.toys,"open toys"):return
	var toy:="bell_ball"
	var price:int=model.Economy.shop_price(model.camp_goals.TOYS[toy].price)
	if not await choose_sku(toy):return
	if not require_(toy not in model.state.camp.companion_affection.toys,"isolated bell ball not previously bought"):return
	if not Budget.fund(self,price,"toy-bell-ball"):return
	# Refresh through two real selections, not an internal chosen-index write.
	if not await choose_sku("pinwheel") or not await choose_sku(toy):return
	var start:int=p.coins
	if not require_(not sview.action_button.disabled,"toy purchase button enabled with sufficient funds"):return
	if not await press_(sview.action_button,"buy toy with quoted price"):return
	if not require_(model.state.profile.coins==start-price and toy in model.state.camp.companion_affection.toys and sview.action_button.disabled and sview.action_button.text=="已拥有","actual toy payment, then already-owned disabled state"):return
	layout_ok_(collect_("owned-toy"),"owned toy")
	await picture(app.get_window(),"owned-toy")

func matrix_()->void:
	var c:="m16_folded_leaf_cuff"
	var p:Dictionary=app.model.state.profile
	if not require_(host.had_save and p.coins==1800 and c in p.cosmetics.owned,"isolated cold copy from real purchase, no funds added"):return
	if not await open_():return
	var normal_px:int=sview.action_button.get_theme_font_size("font_size")
	if not await choose_actor("claude") or not await choose_sku(c):return
	if not require_(sview.action_button.disabled and sview.action_button.text=="需先解锁守卫" and "已拥有" in sview.detail.text,"unlocked entitlement, locked wearer permits trial but not apply"):return
	if not await press_(sview.action_button,"disabled owned item on locked wearer"):return
	verify(at_("claude","head")!=c and p.coins==1800,"locked-wearer disabled press never equips or charges")
	layout_ok_(collect_("owned-locked-wearer"),"owned / locked")
	var money:int=p.coins
	for style in ["monster","scene","toys","owned"]:
		if not await press_(sview.scope_buttons[style],"open shop category "+style):return
		if style=="toys":
			verify(sview.observed_exchange_stock==-1,"toy shelf cancels prior badge and crop observers before idle redraw")
		if style=="owned":
			if not await choose_actor("bigmouth") or not await choose_sku(c):return
		elif style=="scene":
			if not await choose_actor("scene_plot") or not await choose_sku("scene_plot_keyhole"):return
			verify(sview.action_button.disabled and sview.action_button.text=="材料不足","material-shortage transaction")
			layout_ok_(collect_("material"),"material shortage")
			if not await choose_sku("scene_plot_sundial"):return
			verify(sview.action_button.disabled and sview.action_button.text=="徽章不足","badge-shortage transaction")
		else:
			var first:Node=sview.grid.get_child(0)
			if not await choose_sku(str(first.name).trim_prefix("Product_")):return
		layout_ok_(collect_("category-"+style),style)
	verify(p.coins==money,"category and preview browsing do not debit")
	# Invoke the genuine settings callback, including rebuilding the global theme.
	if not await close_():return
	app.model.state.settings.large_text=true;app.refresh_text_size();await frames(12)
	if not await open_() or not await choose_actor("fog") or not await choose_sku("m16_paper_moth"):return
	var large_px:int=sview.action_button.get_theme_font_size("font_size")
	log_["action_font"]={"normal":normal_px,"large":large_px}
	verify(large_px>normal_px,"global retail button font truly enlarged")
	var w:Window=app.get_window();var old:=w.size
	for layout in ["prominent","compact","maximized","restored"]:
		if layout=="compact":w.size=Vector2i(1280,720)
		if layout=="maximized":w.mode=Window.MODE_MAXIMIZED
		if layout=="restored":w.mode=Window.MODE_WINDOWED;await frames(3);w.size=old
		await frames(10)
		layout_ok_(collect_("true-large-"+layout),"actual large font "+layout)
	await picture(w,"locked-moth-global-large")
	if not await close_():return
	var deployed:=0
	if app.model.state.battle.guardians.is_empty():
		var v=app.main_view
		for b_ in v.guard_buttons:
			if b_.actor_id=="bigmouth" and not b_.disabled:
				await press_(b_,"select owned corgi for main visual proof")
				await frames(6)
				var pad:int=app.field_guide.opening_pad()
				if pad>=0:await os_input(v.board.get_global_transform_with_canvas()*app.model.pad_position(pad),"click","deploy corgi for main visual proof")
				break
		await frames(10)
	for u in app.model.state.battle.guardians:
		if str(u.actor)=="bigmouth":deployed+=1
	if not require_(deployed>0,"actual deployed main corgi present for sight check"):return
	if deployed>0:
		var actual_rigs:=[]
		for sp in app.main_view.find_children("*","AnimatedSprite2D",true,false):
			if c not in str(sp.get_meta("cosmetic_equipment_key","")):continue
			if sp.has_meta("cosmetic_rig"):
				var r=sp.get_meta("cosmetic_rig")
				actual_rigs.append({"sprite":str(sp.get_path()),"shown":sp.is_visible_in_tree() and r.head.is_visible_in_tree(),"texture":r.head.texture.resource_path if r.head.texture else "","correct_texture":r.head.texture!=null and r.head.texture==app.cosmetic_visuals.equipment_texture(c)})
		log_["main_rig"]=actual_rigs
		verify(actual_rigs.any(func(z):return z.shown and z.correct_texture),"loaded deployed corgi actually binds and draws purchased head texture")
		await picture(w,"main-rig")
	var pet:=app.main_view.find_child("PetModeButton",true,false) as Button
	if not await press_(pet,"inspect actual pet attachment"):return
	await frames(15)
	var body:AnimatedSprite2D=app.desktop_view.pet_life.motion.body
	var rig=body.get_meta("cosmetic_rig",null)
	verify(is_instance_valid(rig) and rig.head.is_visible_in_tree() and rig.head.texture==app.cosmetic_visuals.equipment_texture(c),"pet body actually draws owned cuff on its animated rig")
	await picture(app.companion_window,"pet-rig")

func trading_(reopen:bool)->void:
	var c:="m16_folded_leaf_cuff";var m:="m16_paper_moth"
	var p:Dictionary=app.model.state.profile
	var slot:String=app.model.cosmetic_shop.by_id[c].slot
	if reopen:
		if not require_(host.had_save and p.coins==1800 and c in p.cosmetics.owned and at_("bigmouth",slot)==c,"cold player balance, ownership and exact equipped SKU survived"):return
		if not await open_() or not await choose_category_("hair") or not await choose_sku(c):return
		if not require_(sview.action_button.disabled and sview.action_button.text=="使用中","cold store reflects equipment"):return
		await picture(app.get_window(),"cold-equipped")
		return
	if not require_(not host.had_save and p.coins==6000 and c not in p.cosmetics.owned,"new trade without test funding"):return
	if not await open_():return
	var sc:ScrollContainer=sview.scroll
	var pt:=sc.get_global_rect().get_center()
	var orig:=sc.scroll_vertical
	if not await os_input(pt,"down","real player scroll down"):return
	var down:=sc.scroll_vertical
	if not await os_input(pt,"up","real player scroll up"):return
	if not require_(down>orig and sc.scroll_vertical<down,"wheel physically moved list both ways"):return
	if not await choose_category_("hair") or not await choose_sku(c):return
	var pos:=sc.scroll_vertical
	if not require_(sview.draft().get(slot)==c and c not in p.cosmetics.owned and sview.action_button.visible and not sview.action_button.disabled and at_("bigmouth",slot)!=c,"try-on and buy available; preview has not charged or equipped"):return
	await picture(app.get_window(),"cuff-try-on")
	layout_ok_(collect_("can-buy"),"normal buy item")
	if not await press_(sview.action_button,"buy and wear amber ear cuff"):return
	await frames(12);p=app.model.state.profile
	log_["trade"]={"cost":app.model.cosmetic_shop.by_id[c].price,"starting_balance":6000,"after_purchase":p.coins,"after_refresh_scroll":sc.scroll_vertical,"before_refresh_scroll":pos,"owned":c in p.cosmetics.owned,"equipped":at_("bigmouth",slot)}
	if not require_(p.coins==1800 and c in p.cosmetics.owned and at_("bigmouth",slot)==c and sview.selected.get("id")==c and absi(pos-sc.scroll_vertical)<=2,"real one-time 4200 debit, equips and preserves list selection + position"):return
	verify(sview.action_button.disabled and sview.action_button.text=="使用中","equipped item cannot be charged twice")
	layout_ok_(collect_("equipped"),"equipped")
	if not await press_(sview.default_button,"unequip and restore default"):return
	if not require_(at_("bigmouth",slot)!=c and c in p.cosmetics.owned and p.coins==1800,"unequip retains existing entitlement and currency"):return
	# Apply the still-selected owned card directly after removing it; no extra trial click.
	if not require_(sview.action_button.text=="应用装扮" and not sview.action_button.disabled,"owned/apply action present"):return
	layout_ok_(collect_("can-equip"),"equip owned")
	if not await press_(sview.action_button,"equip owned cuff"):return
	if not require_(at_("bigmouth",slot)==c and app.model.state.profile.coins==1800,"re-equipped owned item free"):return
	if not await choose_category_("aura") or not await choose_sku(m):return
	if not require_(sview.action_button.text=="金币不足" and sview.action_button.disabled,"insufficient 1800 for 7200"):return
	layout_ok_(collect_("insufficient"),"insufficient coins")
	if not await press_(sview.action_button,"click disabled insufficient button"):return
	verify(app.model.state.profile.coins==1800 and m not in p.cosmetics.owned,"disabled click has zero economic effect")
	var measures:=[]
	for i in 3:
		if not await close_():return
		await frames(14);measures.append(mem_())
		if not await open_():return
	log_["short_close_cycles"]=measures
	verify(measures[2].orphan==measures[0].orphan and measures[2].nodes<=measures[0].nodes+4,"no short-cycle orphan or node accumulation")
	if not await close_():return
	var pet:=app.main_view.find_child("PetModeButton",true,false) as Button
	if not await press_(pet,"enter pet with purchased outfit"):return
	await frames(12)
	if not require_(app.model.state.mode=="pet" and app.desktop_view.pet_life.actor=="bigmouth" and at_("bigmouth",slot)==c,"actual pet entered with purchased corgi loadout"):return
	await picture(app.companion_window,"pet-cuff")
	app.tray_action("main");await frames(12)
	if not require_(app.model.state.mode=="main" and at_("bigmouth",slot)==c,"real main scene regained with cuff equipped"):return
	var view=app.main_view;var model=app.model
	# G001: sow via the real plot, recruit via the real card and click a legal foot.
	if model.state.battle.guardians.is_empty():
		for card_ in view.guard_buttons:
			if card_.actor_id=="bigmouth" and not card_.disabled:
				await press_(card_,"select corgi to deploy")
				await frames(6)
				var pad:int=app.field_guide.opening_pad()
				if pad>=0:await os_input(view.board.get_global_transform_with_canvas()*model.pad_position(pad),"click","place corgi at its actual foot")
				break
	await frames(10)
	log_["main_deployed_corgi"]=model.state.battle.guardians.any(func(g):return g.actor=="bigmouth")
	await picture(app.get_window(),"main-cuff")
	caveats.append("Native input to this isolated game's HWND only. Three short reopen cycles are not a long-duration leak test. The HUD screenshot alone does not prove cuff art registered on an undeployed guardian.")


