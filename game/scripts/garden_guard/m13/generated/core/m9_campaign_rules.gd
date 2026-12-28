extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m9_campaign_rules.gd
## The new launch packet is opt-in and bound to the original frozen map, no
## authored level, original M8 policy, geometry, or permanent inventory edits.
const Effective=preload("res://scripts/garden_guard/m13/generated/core/m45_effective.gd")
const BASE="res://tests/m67_frozen/"
const WAVES="res://tests/m9_waves/"
const CAT_COST=5

static func capacity(gid:String,early:bool)->int:
	var n:=int(gid.substr(1))
	return 3 if n>=200 else (2 if n>=100 or (early and n>=31) else 1)

static func schedule(gid:String,total:int,early:bool)->Array:
	if int(gid.substr(1))<=2:return []
	var cap:=capacity(gid,early)
	if cap==1 or total<=3:return [1]
	if cap==2:return [1,mini(total-2,maxi(2,(total+1)/3+int(total in [6,7])))]
	var d2:=maxi(2,(total+1)/3)
	return [1,d2,mini(total-2,maxi(d2+1,(total+3)/2))]

static func load_projection(gid:String)->Dictionary:
	if gid.length()!=4 or not gid.begins_with("G") or not gid.substr(1).is_valid_int() or int(gid.substr(1))<1 or int(gid.substr(1))>300:return {}
	var path:=WAVES+gid+".json"
	var base_path:=BASE+gid+".json"
	var index:Variant=JSON.parse_string(FileAccess.get_file_as_string(WAVES+"index.json"))
	var o:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not index is Dictionary or index.get("schema")!="m9.wave-index/1" or not o is Dictionary or o.get("schema")!="m9.wave-overlay/1" or o.get("id")!=gid:return {}
	var row:Dictionary=index.get("levels",{}).get(gid,{})
	if row.get("source_sha256")!=o.get("source_sha256") or row.get("sha256")!=FileAccess.get_sha256(path) or o.get("source_sha256")!=FileAccess.get_sha256(base_path) or index.get("revision")!=o.get("revision"):return {}
	if int(row.get("waves",-1))!=o.get("wave",{}).get("waves",[]).size():return {}
	var c:Variant=JSON.parse_string(FileAccess.get_file_as_string(base_path))
	if not c is Dictionary or c.get("id")!=gid:return {}
	c.wave=o.wave
	if not o.get("special",{}).is_empty():c.goal.special=o.special
	return {"candidate":c,"overlay":o}

static func packet_ok(c:Dictionary,e:Dictionary)->bool:
	var rules:Dictionary=e.get("m9",{})
	if rules.get("schema")!="m9.runtime/1" or rules.get("id")!=c.get("id") or not rules.get("early_dual") is bool:return false
	if e.get("m8",{}).get("mode")!="full":return false
	var p:=load_projection(str(c.id))
	if p.is_empty() or not Effective.approx_value(c,p.candidate):return false
	var overlay:Dictionary=p.overlay
	if rules.get("wave_index_sha256")!=FileAccess.get_sha256(WAVES+"index.json") or rules.get("wave_sha256")!=FileAccess.get_sha256(WAVES+str(c.id)+".json") or rules.get("source_sha256")!=overlay.source_sha256 or rules.get("revision")!=overlay.revision:return false
	if not Effective.approx_value(rules.get("old_to_new"),overlay.old_to_new) or not Effective.approx_value(rules.get("rhythm"),overlay.rhythm):return false
	var code:Variant=rules.get("scripts")
	if not code is Dictionary or not code.has("tests/m9_campaign_rules.gd"):return false
	for n:String in code:
		if n.contains("..") or not n.begins_with("tests/") and not n.begins_with("scripts/garden_guard/") or FileAccess.get_sha256("res://"+n)!=str(code[n]):return false
	var cap:=capacity(str(c.id),rules.early_dual)
	if int(rules.get("route_capacity",-1))!=cap or not Effective.approx_value(rules.get("offer_waves"),schedule(str(c.id),c.wave.waves.size(),rules.early_dual)):return false
	if rules.get("profile_tag")!=("m9-early-dual" if rules.early_dual else "m9"):return false
	if rules.get("economy",{})!={"cat_cost":CAT_COST,"e1":4,"e2":4,"harvest":"unchanged-m8-per-harvest"}:return false
	var native:Dictionary=e.get("native",{})
	if int(native.get("actors",{}).get("claude",{}).get("cost",0))!=CAT_COST:return false
	if not Effective.approx_value(native.get("wave_spawns"),c.wave.waves.map(func(w):return w.spawns)) or not Effective.approx_value(e.get("goal",{}).get("special",{}),c.goal.get("special",{})):return false
	return true
