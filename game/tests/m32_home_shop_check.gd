extends RefCounted
## Uses the real buy/equip transaction; only this explicit isolated display fixture
## tops up its temporary test wallet. Never installs artwork as a reward or touches
## an official profile. Batch 2's P maps determine region, not their source stage.
const Art=preload("res://tests/m32_directional_homes.gd")
const ModelHomes=preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
static func equip_sample(m,token:String)->String:
	var lay:Dictionary=m.m1_layout()
	if lay.scenery!="B2" or m.state.battle.goal.kind=="dual":return "只适用于 B2 仓库图（双筐除外）"
	var region:String=lay.region
	for row:Dictionary in ModelHomes.region_skins(region):
		if token!=row.skin_id and token!=str(row.battle_texture).get_file().get_basename():continue
		if row.available_by_default:
			return "" if Art.spec_for(region,m.state.profile).skin_id==row.skin_id else "请在新隔离档启动默认款"
		var id:String=row.skin_id
		if id not in m.state.profile.cosmetics.owned:
			m.state.profile.coins=maxi(m.state.profile.coins,int(row.price_gold))
		return str(m.buy_and_equip_cosmetic(id,"scene_home",{region:id}))
	return "无此区域商品: "+token

# Use the actual shop controls for visible QA. The trial user is isolated;
# simulated access tops up only the test wallet and never changes product data.
static func buy_in_shop(t,row:Dictionary,region:String)->String:
	await t.app.open_shop()
	await t.frames(4)
	var shop=t.app.shop_view
	if not is_instance_valid(shop):return "open shop failed"
	shop.change_scope("scene");await t.frames(2)
	for i in shop.targets.item_count:
		if str(shop.targets.get_item_metadata(i))=="scene_home":
			shop.targets.select(i);shop.targets.item_selected.emit(i);break
	await t.frames(2)
	for i in shop.category_picker.item_count:
		if str(shop.category_picker.get_item_metadata(i))==region:
			shop.category_picker.select(i);shop.category_picker.item_selected.emit(i);break
	await t.frames(3)
	var tile:=shop.find_child("Product_"+str(row.skin_id),true,false) as Button
	if tile==null or not tile.is_visible_in_tree():t.app.close_modal();return "region SKU tile absent"
	tile.pressed.emit();await t.frames(3)
	var button:=shop.action_button as Button
	if button==null or button.disabled or not button.is_visible_in_tree() or shop.selected.get("id","")!=row.skin_id:
		t.app.close_modal();return "real buy/equip control disabled"
	button.pressed.emit();await t.frames(2)
	var ok:bool=row.skin_id in t.app.model.state.profile.cosmetics.owned
	t.app.close_modal();await t.frames(3)
	return "" if ok else "purchase did not grant selected SKU"

static func run(t)->void:
	var m=t.app.model;var v=t.app.main_view;var lay:Dictionary=m.m1_layout()
	if lay.scenery!="B2" or m.state.battle.goal.kind=="dual":t.verify(false,"use B2 warehouse, not baskets");return
	var region:String=lay.region;var def:Dictionary=ModelHomes.default_skin(region)
	var d:Dictionary=Art.Term.directions(lay,0);var want:String=Art.DIRS[d.face]
	var native:bool=DisplayServer.get_name()!="headless"
	t.verify(v.active_granary_spec().skin_id==def.skin_id,"regional default before any transaction")
	var taken:Array=[]
	for row:Dictionary in ModelHomes.region_skins(region):
		var id:String=row.skin_id
		if not row.available_by_default:
			var price:int=row.price_gold
			m.state.profile.coins=price-1
			var err0:String=m.buy_and_equip_cosmetic(id,"scene_home",{region:id})
			t.verify(not err0.is_empty() and id not in m.state.profile.cosmetics.owned and m.state.profile.coins==price-1,id+" real underfunded transaction rejected")
			var old:int=price+7;m.state.profile.coins=old
			var err:String=await buy_in_shop(t,row,region) if native else equip_sample(m,id)
			t.verify(err.is_empty() and m.state.profile.coins==old-price and id in m.state.profile.cosmetics.owned,id+" exact real shop price & ownership")
			if not err.is_empty():continue
		v.queue_redraw();await t.frames(2)
		var rr:Dictionary=v.active_granary_layout()
		t.verify(v.active_granary_spec().skin_id==id and rr.get("native_skin","")==id and rr.get("native_face","")==want,id+" installed art for actual goal direction")
		var ref:Vector2=Art.accepted_body_box(id,want);var body:Rect2=rr.get("body",Rect2())
		t.verify(rr.has("tex") and rr.get("native_art",false) and body.has_area() and body.get_area()<=ref.x*ref.y*1.001 and maxf(body.size.x/ref.x,body.size.y/ref.y)<=1.151,id+" native model constrained by previous whole-house size")
		if want in ["north","south"]:t.verify(float(rr.get("door_delta_y",999.))<.05,id+" level native front or rear door")
		if native:
			# Capture the actual purchase feedback first. For the review image wait
			# for the real debit badge to finish its own tween; never hide it.
			await t.frames(2)
			if not row.available_by_default and taken.size()==1:await t.shot("purchase-feedback")
			var expired:int=Time.get_ticks_msec()+6000
			while t.app.resource_badges!=null and t.app.resource_badges.get_child_count()>0 and Time.get_ticks_msec()<expired:
				await t.process_frame
			t.verify(t.app.resource_badges==null or t.app.resource_badges.get_child_count()==0,id+" purchase badge finishes before art evidence")
			await t.shot("home-"+str(row.battle_texture).get_file().get_basename())
		taken.append({"id":id,"path":rr.get("native_file",""),"face":want,"ui_purchase":native and not row.available_by_default,"cap_visible":rr.get("cap_visible",-1),"covered_feet":rr.get("covered_feet",-1),"treasure_conflicts":rr.get("treasure_conflicts",-1),"hp":m.state.battle.hp})
	t.opening.home_shop=taken
