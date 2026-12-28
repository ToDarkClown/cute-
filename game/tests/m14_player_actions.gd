extends RefCounted
## Isolated native acceptance: click real controls; never credit, unlock, change health or force victory.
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
	var new_value:Dictionary=t.opening.reopened
	var differences:Array=[]
	for k in expected:
		if var_to_str(expected[k])==var_to_str(new_value.get(k)):continue
		if expected[k] is Dictionary and new_value.get(k) is Dictionary:
			for j in expected[k].keys()+new_value[k].keys():
				if not expected[k].has(j) or not new_value[k].has(j) or JSON.stringify(expected[k].get(j))!=JSON.stringify(new_value[k].get(j)):
					if str(k)+"."+str(j) not in differences:differences.append(str(k)+"."+str(j))
		elif JSON.stringify(new_value.get(k))!=JSON.stringify(expected[k]):differences.append(k)
	t.opening["reopened_differences"]=differences
	t.verify(differences.is_empty(),"same player: complete inventory/settings/progression/treasures/talents after process restart")
	await t.shot("reopened-main")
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
	app.show_codex();await t.frames(5);t.verify(app.modal_open,"real game codex available");await t.shot("g004-codex");app.close_modal()
	var shop_button:=app.main_view.find_child("CosmeticShopButton",true,false) as Button
	if not require_(t,is_instance_valid(shop_button) and shop_button.is_visible_in_tree(),"store reachable from main navigation"):return
	await t.click_control(shop_button)
	for _i in 140:
		if app.shop_open() and is_instance_valid(app.shop_view) and app.shop_view.grid.get_child_count()>0:break
		await t.frames(2)
	if not require_(t,app.shop_open() and is_instance_valid(app.shop_view),"real shop loaded"):return
	var shop=app.shop_view
	var best=""
	var price:=2147483647
	var tile:Control
	for cell in shop.grid.get_children():
		var key:=str(cell.name).trim_prefix("Product_")
		var item:Dictionary=m.cosmetic_shop.by_id.get(key,{})
		if item.get("kind","")!="hat" or key in p.cosmetics.owned or item.has("exchange") or item.has("token"):continue
		var cost:=int(item.get("price",-1))
		if cost>0 and cost<price and cost<=int(p.coins):
			best=key;price=cost;tile=cell
	if not require_(t,is_instance_valid(tile),"affordable genuine guardian hat from natural G004 income"):return
	var before:=int(p.coins)
	var ancestor:Node=tile.get_parent()
	while ancestor!=null and not ancestor is ScrollContainer:ancestor=ancestor.get_parent()
	if ancestor is ScrollContainer:ancestor.ensure_control_visible(tile);await t.frames(3)
	await t.click_control(tile);await t.frames(5)
	if not require_(t,not shop.buy_button.disabled,"real purchase control enabled"):return
	await t.click_control(shop.action_button);await t.frames(5)
	t.verify(best in p.cosmetics.owned and int(p.coins)==before-price,"actual hat ownership and exact single debit")
	# Current player storefront buys and equips atomically with one button.
	var actor:=str(shop.target)
	t.verify(m.cosmetic_shop.outfit(p,actor).head==best,"equipped on actual selected guardian")
	t.opening["natural_purchase"]={"id":best,"actor":actor,"price":price,"before":before,"after":p.coins}
	await t.shot("shop-equipped");app.close_modal()
	for mode:String in ["garden","pet","main"]:
		app.switch_mode(mode);await t.frames(7)
		t.verify(m.state.mode==mode and m.cosmetic_shop.outfit(p,actor).head==best,"same visible/account wardrobe on "+mode)
		await t.shot("mode-"+mode)
	await monitors(t,"warm_main")
	app.open_arcade_hub();await t.frames(9)
	var pea:Button=app.arcade_hub.find_child("Arcade_play_pea",true,false)
	if not require_(t,is_instance_valid(pea) and not pea.disabled,"minigame available in actual amusement park"):return
	await t.click_control(pea);await t.frames(14)
	t.verify(app.desktop_view.activity_open(),"seed catching actually entered")
	await t.shot("actual-minigame")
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
		if button.actor_id=="healer":btn=button
	if not require_(t,is_instance_valid(btn) and not btn.disabled,"healer available"):return
	await t.click_control(btn)
	for index in m.level().pads.size():
		if m.placement_error("healer",index).is_empty():
			await t.click_point(v.board.get_global_transform_with_canvas()*m.pad_position(index));break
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
	await t.click_control(retry);await t.frames(12)
	t.app=t.host.app
	t.verify(t.app.model.state.battle.wave==old_wave and t.app.model.state.battle.phase=="prep" and t.app.model.state.profile.coins==before,"retry restores real failed wave without a repeated payout")
