extends RefCounted
## Per-approach lossless warehouse source; no new scaling/cropping/anchor policy.
static func part_ok(v:String)->bool:
	return not v.is_empty() and v.is_valid_identifier() and v==v.to_lower()
static func payload(spec:Dictionary,word:String)->Dictionary:
	var area:=str(spec.get("theme",""))
	var skin:=str(spec.get("battle_texture","")).get_file().get_basename()
	if not part_ok(area) or not part_ok(skin) or not word in ["west","east","north","south"]:return {}
	if spec.get("skin_id")!="s74_landmark_home_"+area+"_"+skin:return {}
	var path:="res://data/m13/homes/"+area+"/"+skin+"/"+word+".tres"
	if not ResourceLoader.exists(path):return {}
	var r=ResourceLoader.load(path,"Resource",ResourceLoader.CACHE_MODE_IGNORE)
	if r==null or not r.has_method("decoded"):return {}
	var source:Dictionary=r.decoded()
	if not source.is_empty():source.resource=path
	return source
