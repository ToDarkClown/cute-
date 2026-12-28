extends RefCounted
## Map/catalogue are genuine Godot resources, binding exact registered gzip and JSON digests.
## No dependence on export preset collecting raw json or gzip. Nothing is exported here.
const Catalogue=preload("res://data/m13/catalog.tres")
const Stamp=preload("res://data/m13/catalog_stamp.gd")
static var rows:Dictionary={}
static func read_map(gid:String,expected:String)->Dictionary:
	if rows.is_empty():
		var doc:Dictionary=Catalogue.read_verified(Stamp.SHA256,Stamp.GZIP_SHA256)
		if doc.get("schema")!="m13.map-catalog/1" or doc.get("maps",{}).size()!=300:return {}
		rows=doc.maps
	var row:Dictionary=rows.get(gid,{})
	if row.is_empty() or row.get("map_sha256")!=expected or row.get("resource")!="res://data/m13/maps/"+gid+".map.gz":return {}
	var path:="res://data/m13/maps/"+gid+".tres"
	if not ResourceLoader.exists(path):return {}
	var store=ResourceLoader.load(path,"Resource",ResourceLoader.CACHE_MODE_IGNORE)
	if store==null or not store.has_method("read_verified"):return {}
	var result:Dictionary=store.read_verified(expected,str(row.get("compressed_sha256","")))
	if result.get("id")!=gid or result.get("candidate_id")!=row.get("candidate_id"):return {}
	return result
