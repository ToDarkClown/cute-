extends RefCounted
## Immutable player data compiled during development, decoded from the local PCK.
## No user data, external paths, diagnostic fixtures or runtime producer.
const Stamp = preload("res://scripts/garden_guard/m14/resource_stamp.gd")
const Deployment = preload("res://scripts/garden_guard/m14/deployment_stamp.gd")
const INDEX := "res://data/m14/index.json"
static var last_error := ""
static var _registry: Dictionary = {}

static func _reject(reason: String) -> Dictionary:
	last_error = reason
	push_error("M14 resource: " + reason)
	return {}

static func _sha(b: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256) != OK or ctx.update(b) != OK: return ""
	return ctx.finish().hex_encode()

static func verify_registry() -> bool:
	if not _registry.is_empty(): return true
	if not FileAccess.file_exists(INDEX):
		_reject("资源目录缺失")
		return false
	var f := FileAccess.open(INDEX, FileAccess.READ)
	if f == null or f.get_length() != Stamp.SIZE or Stamp.SIZE > 8*1024*1024:
		_reject("资源目录长度不符")
		return false
	var b := f.get_buffer(Stamp.SIZE)
	if _sha(b) != Stamp.SHA:
		_reject("资源目录签名不符")
		return false
	var v: Variant = JSON.parse_string(b.get_string_from_utf8())
	if not v is Dictionary or v.get("schema") != "garden-guard.player-resources/1" or not v.get("maps") is Dictionary or v.maps.size()!=300 or not v.get("homes") is Dictionary or v.homes.size()!=31:
		_reject("资源目录版本或项目数量不符")
		return false
	if not (_verify_formal_package(v) if Engine.has_meta("garden_guard_player") and OS.has_feature("template") else _verify_runtime(v)):
		return false
	_registry = v
	last_error = ""
	return true

static func _match_file(path: String, length: int, digest: String) -> bool:
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()!=length or digest.length()!=64: return false
	var ctx := HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256)!=OK: return false
	var left := length
	while left>0:
		var b:=f.get_buffer(mini(left,512*1024))
		if b.is_empty() or ctx.update(b)!=OK: return false
		left-=b.size()
	return ctx.finish().hex_encode()==digest

static func _verify_runtime(v: Dictionary) -> bool:
	if not Deployment.BUILT:
		# Editor/source play never consults history, only the actual candidate assets.
		if not OS.has_feature("editor"):
			_reject("发行资源尚未经过实际导入登记")
			return false
		for r: Dictionary in v.get("runtime",{}).values():
			if not _match_file(str(r.path),int(r.bytes),str(r.sha256)):
				_reject("运行资源缺失或被更改 "+str(r.path).get_file())
				return false
		return true
	var deployed_path:="res://data/m14/deployed.json"
	if not _match_file(deployed_path,Deployment.SIZE,Deployment.SHA):
		_reject("发行媒体登记文件缺失或损坏")
		return false
	var packed: Variant=JSON.parse_string(FileAccess.get_file_as_string(deployed_path))
	if not packed is Dictionary or packed.get("schema")!="m14.packed-media/1" or not packed.get("bytes") is Dictionary or packed.bytes.is_empty():
		_reject("发行媒体登记版本无效")
		return false
	for path: String in packed.bytes:
		var r: Array=packed.bytes[path]
		if r.size()!=2 or not _match_file(path,int(r[0]),str(r[1])):
			_reject("包内运行媒体缺失或损坏 "+path.get_file())
			return false
	for r: Dictionary in v.get("runtime",{}).values():
		if str(r.path).ends_with(".gdshader") and not ResourceLoader.exists(str(r.path),"Shader"):
			_reject("运行着色器缺失 "+str(r.path).get_file())
			return false
	return true

static func _verify_formal_package(v:Dictionary)->bool:
	# Source play validates source bytes; only export templates use this seal.
	# It is built from real native imports, never trusted from an unpinned manifest.
	var stamp=preload("res://scripts/garden_guard/player_media_stamp.gd")
	var path:="res://data/campaign/player_media.bin"
	if not _match_file(path,stamp.SIZE,stamp.SHA):
		_reject("发行媒体清单缺失或损坏")
		return false
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not manifest is Dictionary or manifest.get("schema")!="m14.packed-media/1" or not manifest.get("bytes") is Dictionary or manifest.bytes.is_empty() or not manifest.get("media") is Dictionary:
		_reject("发行媒体清单无效")
		return false
	for target:String in manifest.bytes:
		var row:Array=manifest.bytes[target]
		if row.size()!=2 or not _match_file(target,int(row[0]),str(row[1])):
			_reject("发行资源缺失或损坏："+target.get_file())
			return false
	for key:String in manifest.media:
		var targets:Array=manifest.media[key]
		if targets.is_empty() or not ResourceLoader.exists(key):
			_reject("发行资源导入关系缺失："+key.get_file())
			return false
		for target:String in targets:
			if not manifest.bytes.has(target):
				_reject("发行资源没有受签章保护："+key.get_file())
				return false
	for r:Dictionary in v.get("runtime",{}).values():
		if str(r.path).ends_with(".gdshader") and not ResourceLoader.exists(str(r.path),"Shader"):
			_reject("运行着色器缺失："+str(r.path).get_file())
			return false
	return true

static func _bytes(meta: Dictionary) -> PackedByteArray:
	var path := str(meta.get("path",""))
	var n := int(meta.get("bytes",0))
	if not path.begins_with("res://data/m14/") or path.contains("..") or n < 1 or n > 16*1024*1024:
		_reject("非法的内置资源记录")
		return PackedByteArray()
	var f := FileAccess.open(path,FileAccess.READ)
	if f == null or f.get_length()!=n:
		_reject("内置资源缺失或长度不符 " + path.get_file())
		return PackedByteArray()
	var b := f.get_buffer(n)
	if b.size()!=n or _sha(b)!=str(meta.get("sha256","")):
		_reject("内置资源签名不符 " + path.get_file())
		return PackedByteArray()
	return b

static func _document(gid: String, kind: String) -> Dictionary:
	if not verify_registry(): return {}
	if not _registry.maps.has(gid): return _reject("关卡不存在 " + gid)
	var row: Dictionary = _registry.maps[gid]
	var meta: Dictionary = row[kind]
	var b := _bytes(meta)
	if b.is_empty(): return {}
	var n := int(meta.get("expanded",0))
	if n < 1 or n > 16*1024*1024: return _reject("关卡展开长度不合法")
	var raw := b.decompress(n,FileAccess.COMPRESSION_GZIP)
	if raw.size()!=n: return _reject("关卡无法解压 " + gid)
	var v: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not v is Dictionary or v.get("id")!=gid or v.get("candidate_id")!=row.candidate_id:
		return _reject("关卡身份不匹配 " + gid)
	last_error = ""
	return v

static func read_map(gid: String) -> Dictionary:
	return _document(gid, "map")

static func read_packet(gid: String) -> Dictionary:
	return _document(gid, "packet")

static func home(spec: Dictionary, word: String) -> Dictionary:
	if not verify_registry(): return {}
	var area := str(spec.get("theme",""))
	var skin := str(spec.get("battle_texture","")).get_file().get_basename()
	var id := str(spec.get("skin_id",""))
	if id!="s74_landmark_home_"+area+"_"+skin or not word in ["west","east","north","south"] or not _registry.homes.has(id): return _reject("仓体身份不匹配")
	var r: Dictionary = _registry.homes[id].get(word,{})
	if r.is_empty():return _reject("仓体方向未登记")
	var b := _bytes(r)
	if b.is_empty(): return {}
	var art := Image.new()
	if art.load_png_from_buffer(b)!=OK: return _reject("仓体图片损坏")
	var xy: Array = r.accepted
	return {"image":art,"measure":r.measure.duplicate(true),"accepted":Vector2(xy[0],xy[1]),"resource":r.path}
