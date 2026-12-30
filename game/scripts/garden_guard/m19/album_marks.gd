extends RefCounted
## Exact unread collectible cells in the installed player's existing profile.
## Version 1 is optional and cosmetic. Unknown versions are read-only;
## opening, inspecting or acknowledging an album never awards anything.
const Collection = preload("res://scripts/garden_guard/s5_card_collection.gd")
const KEY := "m19_album_marks"
const VERSION := 1

static func _known() -> Dictionary:
	var ids := {}
	for entry in Collection.catalog(): ids[str(entry.id)] = true
	return ids

static func _key(id:String, star:int)->String:
	return "%s:%d" % [id,star]

static func _v1(profile:Dictionary)->bool:
	if not profile.has(KEY):return true
	var entry:Variant=profile[KEY]
	return entry is Dictionary and entry.get("version",0)==VERSION and entry.get("cells") is Array

static func read(profile: Dictionary) -> Array:
	if not profile.has(KEY) or not _v1(profile):return []
	var out:Array=[]
	var seen:Dictionary={}
	var known:=_known()
	var dex:Dictionary=profile.get("card_dex",{})
	for cell in profile[KEY].cells:
		if not cell is Dictionary or not cell.get("id") is String or not cell.get("star") is int:continue
		var id:String=cell.id
		var star:int=cell.star
		var key:=_key(id,star)
		if star<1 or star>5 or not known.has(id) or seen.has(key) or not Collection.has_cell(dex,id,star):continue
		seen[key]=true
		out.append({"id":id,"star":star})
		if out.size()>=75:break
	return out

static func record_purchase(profile: Dictionary, payload: Resource) -> void:
	if payload==null or not _v1(profile):return
	var cells:=read(profile)
	var keys:Dictionary={}
	for cell in cells:keys[_key(cell.id,cell.star)]=true
	var changed:=false
	var ids:Array=payload.meta.get("new_ids",[])
	var known:=_known()
	for card in payload.cards:
		var id:=str(card.card_id)
		var star:=int(card.star)
		var key:=_key(id,star)
		if id not in ids or not known.has(id) or keys.has(key) or star<1 or star>5:continue
		if not Collection.has_cell(profile.get("card_dex",{}),id,star):continue
		keys[key]=true
		cells.append({"id":id,"star":star})
		changed=true
	if changed:profile[KEY]={"version":VERSION,"cells":cells}

static func acknowledge(profile:Dictionary, visible:Array)->bool:
	if visible.is_empty() or not profile.has(KEY) or not _v1(profile):return false
	var remove:Dictionary={}
	for cell in visible:
		if cell is Dictionary and cell.get("id") is String and cell.get("star") is int:
			remove[_key(cell.id,cell.star)]=true
	var old:=read(profile)
	var keep:Array=[]
	for cell in old:
		if not remove.has(_key(cell.id,cell.star)):keep.append(cell)
	if keep.size()==old.size():return false
	if keep.is_empty():profile.erase(KEY)
	else:profile[KEY]={"version":VERSION,"cells":keep}
	return true
