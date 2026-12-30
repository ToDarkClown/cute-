extends RefCounted
const Wardrobe16 = preload("res://scripts/garden_guard/m16_wardrobe.gd")
## Isolated native acceptance: click real controls; never credit, unlock, change health or force victory.
static func mode_shot(t,label:String)->void:
	var w:Window=t.app.current_window()
	if not require_(t,is_instance_valid(w) and w.visible,"actual mode window visible "+label):return
	await RenderingServer.frame_post_draw
	var pixels:=w.get_texture().get_image()
	var colors:Dictionary={}
	if pixels!=null and not pixels.is_empty():
		for y in range(1,pixels.get_height(),4):
			for x in range(1,pixels.get_width(),4):
				var c:=pixels.get_pixel(x,y)
				if c.a>.2:colors[c.to_rgba32()]=true
			if colors.size()>96:break
	var useful:bool=colors.size()>30 and pixels.get_used_rect().has_area()
	t.verify(useful,"nonblank actual mode rendering "+label)
	if not useful:return
	var saved:=pixels.save_png(t.report_path.get_base_dir().path_join(label+".png"))
	t.verify(saved==OK,"saved visible mode window "+label)
	t.opening.get_or_add("native_modes",{})[label]={"title":w.title,"pixels":str(pixels.get_size()),"used":str(pixels.get_used_rect()),"sampled_visible_colors":colors.size()}
static func monitors(t,label:String)->void:
	await t.frames(5)
	var p="res://tests/m14_pressure_probe.gd"
	if ResourceLoader.exists(p):
		var watch=load(p)
		if watch and watch.has_method("monitors"):t.opening.get_or_add("render_monitors",{})[label]=watch.monitors()
static func require_(t,valid:bool,msg:String)->bool:
	t.verify(valid,msg)
	return valid
static func keep_snapshot(t,stage:String)->void:
	var m=t.app.model
	var v:Dictionary=t.host.store.snapshot(m,t.host.current)
	t.opening[stage]={"current":v.current,"profile":v.profile.duplicate(true),"tools":v.tools.duplicate(true),"settings":v.settings.duplicate(true),"read_lessons":v.read_lessons.duplicate(true),"treasure_book":v.treasure_book.duplicate(true),"camp":v.camp.duplicate(true)}
static func compare_assets(t)->void:
	var path:=OS.get_environment("GG_M14_EXPECTED")
	if not require_(t,FileAccess.file_exists(path),"previous actual native session evidence available"):return
	var old:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not require_(t,old is Dictionary and old.get("complete",false) and old.ready.has("outgoing"),"previous receipt without failure"):return
	var expected:Dictionary=old.ready.outgoing
	keep_snapshot(t,"reopened")
	# The driver receipt went through JSON. Compare the fresh native values in the
	# same domain (Godot parses JSON numbers as floats) rather than declaring every
	# integer wallet/speed/rank different. Keep the raw reopening snapshot intact.
	var new_value:Dictionary=JSON.parse_string(JSON.stringify(t.opening.reopened))
	var old_settings:Dictionary=expected.get("settings",{})
	var new_settings:Dictionary=new_value.get("settings",{})
	if not old_settings.has("typing_window") and new_settings.has("typing_window") and old_settings.has("companion_window") and new_settings.typing_window==old_settings.companion_window:
		# The untouched, not-yet-opened typing window has exactly the prior shared
		# companion geometry as its inherited default. Never ignore changed geometry.
		t.opening["materialized_default"]={"field":"settings.typing_window","from":"settings.companion_window","value":new_settings.typing_window.duplicate(true)}
		new_settings.erase("typing_window")
	var differences:Array=[]
	for k in expected:
		if var_to_str(expected[k])==var_to_str(new_value.get(k)):continue
		if expected[k] is Dictionary and new_value.get(k) is Dictionary:
			for j in expected[k].keys()+new_value[k].keys():
				if not expected[k].has(j) or not new_value[k].has(j) or JSON.stringify(expected[k].get(j))!=JSON.stringify(new_value[k].get(j)):
					if str(k)+"."+str(j) not in differences:differences.append(str(k)+"."+str(j))
		elif JSON.stringify(new_value.get(k))!=JSON.stringify(expected[k]):differences.append(k)
	t.opening["reopened_differences"]=differences
	if Wardrobe16.active() and old.ready.get("natural_purchase",{}).get("id","")==Wardrobe16.CUFF:
		var paid:Dictionary=old.ready.natural_purchase
		var profile:Dictionary=t.app.model.state.profile
		t.verify(Wardrobe16.CUFF in profile.cosmetics.owned and t.app.model.cosmetic_shop.outfit(profile,paid.actor).get("head","")==Wardrobe16.CUFF,"actual M16 bought ear cuff remains worn after cold restart")
	t.verify(differences.is_empty(),"same player: complete inventory/settings/progression/treasures/talents after process restart")
	await t.shot("reopened-main")
## Use the real GUI input queue, never ensure_control_visible() or mutate the
## scrollbar. A product with only a clipped edge is not safe to select by its
## full rect centre. The historical driver uses Viewport.push_input too; the
## M16R standalone test separately proves native Win32 wheel/button delivery.
static func select_visible_product(t,shop,tile:Control,best:String)->bool:
	var scroll:ScrollContainer=shop.scroll
	if not require_(t,is_instance_valid(scroll) and scroll.is_ancestor_of(tile),"purchase card belongs to actual scrollable shelf"):return false
	var vp:Viewport=scroll.get_viewport()
	var trace:Array=[]
	t.opening["natural_shop_scroll"]={"sku":best,"method":"Viewport.push_input wheel and actual clipped card click","trace":trace}
	var stuck:=0
	await t.frames(6)
	for i in 64:
		var card:Control=shop.grid.get_node_or_null("Product_"+best) as Control
		if not require_(t,is_instance_valid(card) and card.is_visible_in_tree(),"target product remains on actual shelf"):return false
		var field:Rect2=scroll.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,scroll.size)
		var clip:Rect2=field.intersection(scroll.get_viewport_rect())
		if not require_(t,clip.size.x>32 and clip.size.y>32,"actual product scroller is exposed"):return false
		var full:Rect2=card.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,card.size)
		var exposed:Rect2=full.intersection(clip.grow(-8))
		var pos:=scroll.scroll_vertical
		var step:Dictionary={"position":pos,"card":str(full),"visible":str(exposed),"shelf":str(clip)}
		trace.append(step)
		if exposed.size.x>=20 and exposed.size.y>=30:
			var target:=exposed.get_center()
			step["click"]=str(target)
			await t.click_point(target)
			await t.frames(6)
			return require_(t,shop.selected.get("id","")==best,"actual click selected exact SKU "+best)
		var direction:=MOUSE_BUTTON_WHEEL_DOWN if full.position.y>=clip.end.y-38.0 else MOUSE_BUTTON_WHEEL_UP
		var hover:=clip.get_center()
		var move:=InputEventMouseMotion.new();move.position=hover;move.global_position=hover;move.relative=Vector2.ONE
		vp.push_input(move,true)
		for pressed in [true,false]:
			var wheel:=InputEventMouseButton.new()
			wheel.position=hover;wheel.global_position=hover;wheel.button_index=direction;wheel.pressed=pressed;wheel.factor=1.0
			vp.push_input(wheel,true);await t.frames(1)
		await t.frames(4)
		step["after_wheel"]=scroll.scroll_vertical
		step["wheel"]="down" if direction==MOUSE_BUTTON_WHEEL_DOWN else "up"
		stuck=stuck+1 if pos==scroll.scroll_vertical else 0
		if stuck>=4:break
	return require_(t,false,"product unavailable after real wheel input; see natural_shop_scroll trace")

static func cross_mode(t)->void:
	var app=t.app
	var m=app.model
	var p:Dictionary=m.state.profile
	if not require_(t,m.m3_level_id()=="G004" and not m.m67_quick and ["G001","G002","G003"].all(func(id):return id in p.cleared),"G004 after actual victories, not debug C profile"):return
	await monitors(t,"first_main")
	app.show_levels();await t.frames(6)
	var current:=app.modal.find_child("CampaignLevel_G004",true,false) as Button
	var locked:=app.modal.find_child("CampaignLevel_G005",true,false) as Button
	t.verify(current!=null and not current.disabled and locked!=null and locked.disabled,"campaign selector preserves actual reachability")
	await t.shot("g004-selector");app.close_modal()
	app.show_codex();await t.frames(5)
	var book=app.modal.find_child("AdventureHandbook",true,false)
	t.verify(app.modal_open and is_instance_valid(book) and is_instance_valid(book.finder) and book.finder.is_visible_in_tree() and is_instance_valid(book.list) and book.list.get_child_count()>0,"actual handbook and populated page visible")
	await t.shot("g004-codex")
	if is_instance_valid(book) and is_instance_valid(book.ribbon):
		var boss_tab:Button
		for button in book.ribbon.find_children("*","Button",true,false):
			if button.text.begins_with(book.TABS[2]):boss_tab=button;break
		if require_(t,is_instance_valid(boss_tab) and not boss_tab.disabled,"actual boss tab accessible"):
			await t.click_control(boss_tab);await t.frames(3)
			t.verify(book.tab==2 and book.entries.size()==book.catalog.tabs[2].size() and not book.entries.is_empty(),"packaged map projections populated real boss tab")
			if not book.entries.is_empty():
				await t.click_control(book.entries[0]);await t.frames(3)
			t.opening["handbook_boss_entries"]=book.entries.size()
			await t.shot("g004-codex-boss")
	app.close_modal()
	var shop_button:=app.main_view.find_child("CosmeticShopButton",true,false) as Button
	if not require_(t,is_instance_valid(shop_button) and shop_button.is_visible_in_tree(),"store reachable from main navigation"):return
	await t.click_control(shop_button)
	for _i in 140:
		if app.shop_open() and is_instance_valid(app.shop_view) and app.shop_view.grid.get_child_count()>0:break
		await t.frames(2)
	if not require_(t,app.shop_open() and is_instance_valid(app.shop_view),"real shop loaded"):return
	var shop=app.shop_view
	var modern:=Wardrobe16.active()
	if modern:
		t.verify(shop.target=="bigmouth","actual M16 fittings use the starting corgi")
		t.verify(shop.grid.find_child("Product_straw_hat",true,false)==null and shop.grid.find_child("Product_night_cap",true,false)==null,"retired corgi hats do not appear in actual stock")
		t.verify(m.cosmetic_shop.by_id.straw_hat.targets.is_empty() and m.cosmetic_shop.by_id.night_cap.targets.is_empty(),"withdrawn legacy corgi hats stay registered but cannot sell")
	var best=""
	var price:=2147483647
	var tile:Control
	for cell in shop.grid.get_children():
		var key:=str(cell.name).trim_prefix("Product_")
		var item:Dictionary=m.cosmetic_shop.by_id.get(key,{})
		# The real player store no longer sells hats on the corgi in M16.
		# Historical candidate/source runs must still buy their real legacy hat.
		var intended:bool=key==Wardrobe16.CUFF if modern else item.get("kind","")=="hat"
		if not intended or key in p.cosmetics.owned or item.has("exchange") or item.has("token"):continue
		var cost:=int(item.get("price",-1))
		if cost>0 and cost<price and cost<=int(p.coins):
			best=key;price=cost;tile=cell
	if not require_(t,is_instance_valid(tile),("affordable actual M16 ear cuff from natural G004 income" if modern else "affordable genuine guardian hat from natural G004 income")):return
	var before:=int(p.coins)
	if not await select_visible_product(t,shop,tile,best):return
	if not require_(t,shop.draft().get(m.cosmetic_shop.by_id[best].slot,"")==best and best not in p.cosmetics.owned and int(p.coins)==before,"real product trial previews exact item without charging"):return
	if not require_(t,shop.buy_button.is_visible_in_tree() and not shop.buy_button.disabled,"real purchase control enabled"):return
	await t.click_control(shop.action_button);await t.frames(5)
	t.verify(best in p.cosmetics.owned and int(p.coins)==before-price,("actual ear cuff ownership and exact single debit" if modern else "actual hat ownership and exact single debit"))
	# Current player storefront buys and equips atomically with one button.
	var actor:=str(shop.target)
	t.verify(m.cosmetic_shop.outfit(p,actor).head==best,"equipped on actual selected guardian")
	t.opening["natural_purchase"]={"id":best,"actor":actor,"price":price,"before":before,"after":p.coins,"policy":"M16" if modern else "legacy"}
	await t.shot("shop-equipped");app.close_modal()
	for mode:String in ["garden","pet","main"]:
		app.switch_mode(mode);await t.frames(7)
		t.verify(m.state.mode==mode and m.cosmetic_shop.outfit(p,actor).head==best,"same visible/account wardrobe on "+mode)
		await mode_shot(t,"mode-"+mode)
	await monitors(t,"warm_main")
	app.open_arcade_hub();await t.frames(9)
	var pea:Button=app.arcade_hub.find_child("Arcade_play_pea",true,false)
	if not require_(t,is_instance_valid(pea) and not pea.disabled,"minigame available in actual amusement park"):return
	await t.click_control(pea);await t.frames(14)
	t.verify(app.desktop_view.activity_open(),"seed catching actually entered")
	await mode_shot(t,"actual-minigame")
	if app.desktop_view.activity_open():app.desktop_view.exit_activity()
	await t.frames(9)
	t.verify(app.arcade_hub_open,"minigame returned to park")
	app.close_arcade_hub();await t.frames(8)
	await app.show_card_pack_shop();await t.frames(30)
	if not require_(t,is_instance_valid(app.card_opening),"real card stand accessible"):return
	var stand=app.card_opening
	var pack:Control
	for c in stand.find_children("PackCard_*","Control",true,false):
		if is_instance_valid(c) and c.is_visible_in_tree():pack=c;break
	if not require_(t,is_instance_valid(pack),"selectable card pack on actual stand"):return
	var money:=int(p.coins);var seq:=int(p.get("card_pack_counter",0))
	await t.click_control(pack);await t.frames(45)
	var pending:Dictionary=p.get("card_pack_pending",{})
	if not require_(t,not pending.is_empty() and int(p.coins)<money and int(p.get("card_pack_counter",0))==seq+1,"affordable card pack debits normal wallet and really opens"):return
	t.opening["card_pack"]={"counter":seq+1,"wallet_before":money,"paid":money-int(p.coins)}
	await t.shot("pack-paid")
	var until:=Time.get_ticks_msec()+26000
	while not p.get("card_pack_pending",{}).is_empty() and Time.get_ticks_msec()<until:
		var action=stand.find_child("PackAction",true,false)
		if action and action.is_visible_in_tree() and not action.disabled:await t.click_control(action)
		await t.frames(8)
	t.verify(p.get("card_pack_pending",{}).is_empty() and int(p.get("card_pack_counter",0))==seq+1,"card reveal and actual one-time receipt")
	t.opening.card_pack["wallet_after"]=p.coins
	await t.shot("pack-settled")
	var exit=stand.find_child("CardPackExit",true,false)
	if exit and exit.is_visible_in_tree():await t.click_control(exit)
	elif stand.has_method("close_opening"):stand.close_opening()
	await t.frames(8)
	if app.arcade_hub_open:app.close_arcade_hub()
	if app.modal_open:app.close_modal()
	app.switch_mode("main");await t.frames(8)
	for mode:String in ["garden","pet","main"]:
		app.switch_mode(mode);await t.frames(8)
	await monitors(t,"repeat_main")
	t.verify(m.state.mode=="main" and m.cosmetic_shop.outfit(p,actor).head==best,"actual mode return retains paid assets")
	t.verify(t.host.save_checkpoint(),"actual player store saved current state")
	keep_snapshot(t,"outgoing")
static func loss(t)->void:
	var m=t.app.model
	var b:Dictionary=m.state.battle
	if not require_(t,m.m3_level_id()=="G004" and b.phase=="prep" and b.wave==0,"independent G004 natural failure attempt"):return
	# Intentionally weak but legal deployment. No forced loss, HP edits, resource grants or invisible defenders.
	var v=t.app.main_view
	var btn:Button
	for button in v.guard_buttons:
		if button.actor_id=="bigmouth":btn=button
	if not require_(t,is_instance_valid(btn) and not btn.disabled,"legal basic attacking guard available"):return
	await t.click_control(btn)
	for index in m.map_data().pads.size():
		if m.placement_error("bigmouth",index).is_empty():
			await t.click_point(v.board.get_global_transform_with_canvas()*m.pad_position(index));break
	t.opening["weak_initial"]={"food":b.food,"guardians":b.guardians.map(func(unit):return {"actor":unit.actor,"id":unit.id,"pad":unit.pad})}
	if not require_(t,m.can_start(),"legal weak deployment can start"):return
	for i in m.level().waves.size():
		if b.phase!="prep":break
		await t.click_control(v.start);await t.wait_for_ready(i)
		if b.phase=="defeat":break
	t.verify(b.phase=="defeat","actual enemy reached warehouse and caused defeat")
	if b.phase!="defeat":return
	await t.shot("natural-loss")
	var retry=t.app.modal.find_child("ResultRetryWave",true,false)
	var old_wave:int=b.wave
	if not require_(t,is_instance_valid(retry) and retry.is_visible_in_tree() and not retry.disabled,"actual result panel offers retrying failed wave"):return
	var before:int=m.state.profile.coins
	var checkpoint:Dictionary=preload("res://scripts/garden_guard/s7_wave_checkpoint.gd").decode(m,b)
	if not require_(t,not checkpoint.is_empty() and int(checkpoint.wave)==old_wave,"actual pre-wave checkpoint belongs to the failed wave"):return
	t.opening["retry"]={"label":retry.text,"expected_phase":checkpoint.phase,"prior_wave":old_wave,"prior_hp":b.hp,"prior_coins":before,"expected_hp":checkpoint.hp,"expected_food":checkpoint.food,"guide":t.app.field_guide.current}
	await t.click_control(retry);await t.frames(12)
	t.app=t.host.app
	var restored:Dictionary=t.app.model.state.battle
	var out:Dictionary=t.opening.retry
	out.merge({"phase":restored.phase,"wave":restored.wave,"hp":restored.hp,"food":restored.food,"coins":m.state.profile.coins,"modal":t.app.modal_open,"error":m.last_error,"guide_after":t.app.field_guide.current})
	await t.shot("retry-boundary")
	if not require_(t,restored.phase==checkpoint.phase and restored.wave==old_wave and restored.hp==checkpoint.hp and restored.food==checkpoint.food and m.state.profile.coins==before,"retry restores exact real pre-choice or preparation boundary without repeat payout"):return
	if restored.phase=="reward":
		await t.wait_for_ready(old_wave-1)
	out["after_choice"]={"phase":m.state.battle.phase,"wave":m.state.battle.wave,"coins":m.state.profile.coins}
	t.verify(m.state.battle.phase=="prep" and m.state.battle.wave==old_wave and m.state.profile.coins==before,"ordinary in-game choice returns to same wave preparation with unchanged wallet")
	await t.shot("retry-preparation")
