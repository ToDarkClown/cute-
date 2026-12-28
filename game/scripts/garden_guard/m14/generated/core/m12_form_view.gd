extends RefCounted
## M12 isolated new-art registry, read only. This class schedules no gameplay.
const INDEX := "res://data/m14/runtime/m12_forms/manifest.json"
const PREFIX := "res://data/m14/runtime/m12_forms/"
const V2_INDEX := "res://data/m14/runtime/m12_forms_v2/manifest.json"
const V2_PREFIX := "res://data/m14/runtime/m12_forms_v2/"
const V2_ROUTES := ["bigmouth_bump","bigmouth_cover","fog_corridor","fog_runner","mushroom_burst","mushroom_mat"]
const PENDING := ["bigmouth_bump","bigmouth_cover","bell_duet","bell_watch","fog_corridor","fog_runner","mushroom_burst","mushroom_mat"]
const ALIASES := {"idle":["idle","move","celebrate"], "attack":["attack","heal","skill","brace","aura"], "death":["death","retreat"], "hurt":["hurt"], "recover":["recover"], "m12_bite":["m12_bite"],"m12_paw":["m12_paw"],"m12_bump":["m12_bump"]}
static var _loaded := false
static var _forms := {}
static var _v2_forms := {}
static var _v2_enabled := false
static var _clips := {}
static var _textures := {}
static var _miss := {}

static func _ensure() -> void:
	if _loaded: return
	_loaded = true
	_v2_enabled = not (false)
	if _v2_enabled and FileAccess.file_exists(V2_INDEX):
		var v:Variant=JSON.parse_string(FileAccess.get_file_as_string(V2_INDEX))
		if v is Dictionary and v.get("version","")=="m12-forms-v2" and v.get("forms",null) is Dictionary: _v2_forms=v.forms
	if not FileAccess.file_exists(INDEX): return
	var r = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	if r is Dictionary and r.get("version","") == "m12-forms-v1" and r.get("forms",null) is Dictionary: _forms = r.forms

static func is_v2_key(key:String)->bool:
	_ensure()
	var parts:=key.split(":")
	return _v2_enabled and parts.size()==2 and parts[0] in V2_ROUTES and parts[1] in ["1","2"]

static func approved_portrait(key:String)->Texture2D:
	if not is_v2_key(key):return null
	return _texture(str(spec(key).get("portrait_texture","")))

static func spec(key:String) -> Dictionary:
	_ensure()
	return _v2_forms.get(key,{}) if is_v2_key(key) else _forms.get(key,{})

static func has_form(key:String) -> bool:
	return not spec(key).is_empty() and clips(key) != null

static func _texture(path:String) -> Texture2D:
	if _textures.has(path): return _textures[path]
	if not (path.begins_with(PREFIX) or path.begins_with(V2_PREFIX)) or path.contains("..") or not path.ends_with(".png"): return null
	var tex:Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if tex == null and FileAccess.file_exists(path):
		var im := Image.load_from_file(path)
		if im != null and not im.is_empty(): tex = ImageTexture.create_from_image(im)
	if tex != null: _textures[path] = tex
	return tex

static func clips(key:String) -> SpriteFrames:
	if _clips.has(key): return _clips[key]
	if _miss.has(key): return null
	var s := spec(key)
	if s.is_empty(): return null
	var defs:Dictionary = s.get("clips",{})
	if not defs.has_all(["idle","attack","death"]): return null
	var cell:Array = s.get("cell",[])
	if cell.size()!=2 or int(cell[0])<1 or int(cell[1])<1: return null
	var out := SpriteFrames.new()
	out.remove_animation(&"default")
	for p in defs:
		if not ALIASES.has(p): continue
		var c:Dictionary = defs[p]
		var source:=str(c.get("path",""))
		if not source.begins_with(V2_PREFIX if is_v2_key(key) else PREFIX):return null
		var img := _texture(source)
		var n := int(c.get("frames",0))
		var w := int(cell[0])
		var h := int(cell[1])
		if img==null or n<1 or img.get_width()!=n*w or img.get_height()!=h:
			_miss[key]=true
			push_error("M12 invalid sheet: %s %s" % [key,p])
			return null
		var names:Array = ALIASES[p].duplicate()
		if p=="death" and not defs.has("hurt"): names.append("hurt")
		for a in names:
			out.add_animation(a)
			out.set_animation_loop(a,p=="idle")
			out.set_animation_speed(a,maxf(0.1,float(c.get("fps",8))))
		for i in n:
			var at := AtlasTexture.new()
			at.atlas=img
			at.region=Rect2(i*w,0,w,h)
			var times:Array = c.get("durations", [])
			var duration:float = maxf(0.01,float(times[i])) if times.size()==n else 1.0
			for a in names: out.add_frame(a,at,duration)
	_clips[key]=out
	return out

static func portrait(key:String, pose:String="idle", frame_index:int=0) -> Texture2D:
	if pose=="idle" and frame_index==0 and is_v2_key(key):return approved_portrait(key)
	var f:=clips(key)
	if f==null or not f.has_animation(pose): return null
	var n:=f.get_frame_count(pose)
	return f.get_frame_texture(pose,clampi(frame_index,0,n-1)) if n>0 else null
