extends RefCounted
## GardenGuard M19. Reading a journal never creates a key, pays a reward, or alters progress.
const Index = preload("res://scripts/garden_guard/m19/honor_index.gd")
const Routes = preload("res://scripts/garden_guard/m14/generated/core/rework_route_catalog.gd")
const Draft = preload("res://scripts/garden_guard/m14/generated/core/m8_draft_rules.gd")
const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const Arcade = preload("res://scripts/garden_guard/s5_arcade_milestones.gd")
const Cards = preload("res://scripts/garden_guard/s5_card_collection.gd")
const KEY := "m19_honors"
const VERSION := 1
const CHOSEN := 1
const FIRST := 2
const SECOND := 4
const ENCOUNTER := 1
const DEFEAT := 2
const ACTORS := {
	"bigmouth":"菜叶柯基","healer":"叶帽医师","fog":"雾团守护","bell":"铃铛团子",
	"deepseek":"鸡太美","claude":"萝卜猫","longneck":"长颈哨兵","mushroom":"蘑菇投手",
}
const GAME_LABELS := {
	"play_ball":"最高到达","play_bubble":"已通过","play_marble":"已通过","play_sky":"已通过",
	"play_pinball":"最高分","play_pea":"最高分","play_pack":"已入册","play_fruit":"已见灯彩","play_slots":"单次最多连线",
}

static func _book(profile:Dictionary)->Dictionary:
	var value:Variant=profile.get(KEY,{})
	if not value is Dictionary or value.get("version")!=VERSION:return {}
	return value

static func _dict(parent:Dictionary,key:String)->Dictionary:
	var x:Variant=parent.get(key,{})
	return x if x is Dictionary else {}

## Optional namespace; a future/invalid version is neither reset nor overwritten on read or write.
static func valid_book(p:Dictionary)->bool:
	if not p.has(KEY):return true
	var b:Variant=p[KEY]
	if not b is Dictionary or b.get("version")!=VERSION:return false
	for field:String in ["routes","bosses"]:
		var rows:Variant=b.get(field)
		if not rows is Dictionary:return false
		for id:Variant in rows:
			if not id is String or not rows[id] is int:return false
			if field=="routes":
				if not Routes.ROUTES.has(id) or rows[id]<1 or rows[id]>7:return false
			else:
				if not Index.BOSSES.has(id) or rows[id]<1 or rows[id]>3:return false
	return true

## Returns true only on a previously unrecorded, explicitly certified event.
## This API touches only the M19 dictionary. No Wallet, economics commit, date or pseudo-counter.
static func record(p:Dictionary,field:String,id:String,flag:int)->bool:
	if not valid_book(p):return false
	if field=="routes":
		if flag not in [CHOSEN,FIRST,SECOND] or not Routes.ROUTES.has(id):return false
	elif field=="bosses":
		if flag not in [ENCOUNTER,DEFEAT] or not Index.BOSSES.has(id):return false
	else:return false
	var b:Dictionary=_book(p)
	if b.is_empty():
		b={"version":VERSION,"routes":{},"bosses":{}}
		p[KEY]=b
	var old:=int(b[field].get(id,0))
	if (old & flag)!=0:return false
	b[field][id]=old|flag
	return true

static func snapshot(m)->Dictionary:
	var labels:Dictionary={}
	for id:String in Routes.ROUTES:
		var route:Dictionary=m.route_info(id)
		if not route.is_empty():labels[id]=str(route.get("name",id))
	return from_state(m.state,m.m67_treasure_book,labels)

## Pure projection used by both live journal and isolated fixtures. No current battle preview is a receipt.
static func from_state(state:Dictionary,treasure_book:Dictionary,labels:Dictionary={})->Dictionary:
	var p:Dictionary=_dict(state,"profile")
	var h:=_book(p) if valid_book(p) else {}
	var paid:=_dict(h,"routes")
	var bosses_seen:=_dict(h,"bosses")
	var achievements:=_dict(_dict(p,"m14_rewards"),"awards")
	var cleared:Dictionary={}
	for gid:Variant in p.get("cleared",[]):
		if gid is String and Index.MAPS.has(gid):cleared[gid]=true
	var per_area:Dictionary={}
	for area:String in Index.REGIONS:
		per_area[area]={"id":area,"name":Index.REGIONS[area],"cleared":0,"total":0,
			"treasure_owned":0,"treasure_total":0,"missing_levels":[],"missing_clears":[],"complete":false}
	var count:=0
	var possible:=0
	for gid:String in Index.MAPS:
		var entry:Array=Index.MAPS[gid]
		var region:Dictionary=per_area[entry[0]]
		region.total+=1
		if cleared.has(gid):region.cleared+=1
		else:region.missing_clears.append(gid)
		var all_found:=true
		var ledger:=_dict(treasure_book,gid)
		for key:String in entry[1]:
			var tag:=gid+"/"+key
			var award:Dictionary=_dict(achievements,"treasure/"+tag)
			# Receiving a signed victory entitlement is already a discovery even if a full wallet has not redeemed it yet.
			var eligible:bool=award.get("kind")=="treasure" and award.get("gid")==gid and award.get("cache")==key and int(award.get("total",0))>0
			if eligible or int(ledger.get(tag,0))>0:
				region.treasure_owned+=1
				count+=1
			else:all_found=false
			region.treasure_total+=1
			possible+=1
		if not all_found:region.missing_levels.append(gid)
	var region_list:Array=[]
	for area:String in Index.REGIONS:
		var region:Dictionary=per_area[area]
		region.complete=int(region.cleared)>0 and region.cleared==region.total
		region["treasure_complete"]=int(region.treasure_total)>0 and region.treasure_owned==region.treasure_total
		region_list.append(region)
	var partners:Array=[]
	var forms:=0
	for actor:String in ACTORS:
		var cards:Array=[]
		var stages:=0
		for rid:String in Routes.ROUTES:
			if Routes.ROUTES[rid].actor!=actor:continue
			var raw:Variant=paid.get(rid,0)
			var mask:int=raw if raw is int and raw>=0 and raw<=7 else 0
			var e1:bool=(mask&FIRST)!=0
			var e2:bool=(mask&SECOND)!=0
			stages+=int(e1)+int(e2)
			cards.append({"id":rid,"name":str(labels.get(rid,Draft.COPY[rid][0])),
				"chosen":bool(mask&CHOSEN),"e1":e1,"e2":e2})
		partners.append({"id":actor,"name":ACTORS[actor],"routes":cards,"complete":stages==4,"earned":stages})
		forms+=stages
	var found_family:Dictionary={}
	var discovery:Array=_dict(state,"settings").get("s5_enemy_encounters",[])
	for gid:String in Index.BOSSES:
		var identity:String=Index.BOSSES[gid][0]
		if int(bosses_seen.get(gid,0))!=0 or ("encounter1.boss."+identity) in discovery:found_family[identity]=true
	var bosses:Array=[]
	for gid:String in Index.BOSSES:
		var node:Array=Index.BOSSES[gid]
		var spec:Dictionary=Mechanics.boss_definition(node[0])
		var events:=int(bosses_seen.get(gid,0))
		var area:String=Index.MAPS[gid][0]
		bosses.append({"id":node[0],"gid":gid,"actor":node[1],"name":spec.get("name",node[0]),
			"area":Index.REGIONS[area],"area_id":area,"wave":node[2],"tactic":node[3],"discovered":found_family.has(node[0]),
			"encountered":bool(events&ENCOUNTER),"defeated":bool(events&DEFEAT),"cleared":cleared.has(gid)})
	var games:Array=[]
	var metrics:=Arcade.metrics(state)
	for spec:Dictionary in Arcade.SPECS:
		var id:String=spec.id
		var value:=int(metrics.get(spec.metric,0))
		var unit:String=spec.unit
		if id=="play_slots":value=int(_dict(_dict(state,"camp"),"slot_stats").get("best_lines",0));unit="线"
		if id=="play_pack":
			value=0
			var dex:=_dict(p,"card_dex")
			for ent:Dictionary in Cards.catalog():
				for star:int in range(1,6):
					if Cards.has_cell(dex,str(ent.id),star):value+=1
		# Only passive factual records: no stake, net result, streak or "play again" goals.
		games.append({"id":id,"name":spec.title,"record":GAME_LABELS[id],"value":value,"unit":unit})
	return {"regions":region_list,"partners":partners,"bosses":bosses,"games":games,"treasure":{"owned":count,"total":possible},
		"forms":{"owned":forms,"total":32},"graduation":{"cleared":cleared.size(),"total":Index.MAPS.size(),"earned":cleared.size()==Index.MAPS.size()}}
