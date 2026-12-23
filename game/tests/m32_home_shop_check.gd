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
			var err:String=equip_sample(m,id)
			t.verify(err.is_empty() and m.state.profile.coins==old-price and id in m.state.profile.cosmetics.owned,id+" exact real shop price & ownership")
			if not err.is_empty():continue
		v.queue_redraw();await t.frames(2)
		var rr:Dictionary=v.active_granary_layout()
		t.verify(v.active_granary_spec().skin_id==id and rr.get("native_skin","")==id and rr.get("native_face","")==want,id+" installed art for actual goal direction")
		t.verify(rr.has("tex") and rr.get("native_art",false) and absf(float(rr.get("door_clear_width",0.))-54.)<.25,id+" directly rendered directional texture and road scale")
		if native:await t.shot("home-"+str(row.battle_texture).get_file().get_basename())
		taken.append({"id":id,"path":rr.get("native_file",""),"face":want,"cap_visible":rr.get("cap_visible",-1),"covered_feet":rr.get("covered_feet",-1),"treasure_conflicts":rr.get("treasure_conflicts",-1),"hp":m.state.battle.hp})
	t.opening.home_shop=taken
