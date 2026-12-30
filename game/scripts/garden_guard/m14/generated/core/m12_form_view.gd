extends RefCounted
## M12 isolated new-art registry, read only. This class schedules no gameplay.
const INDEX := "res://data/m14/runtime/m12_forms/manifest.json"
const PREFIX := "res://data/m14/runtime/m12_forms/"
const V2_INDEX := "res://data/m14/runtime/m12_forms_v2/manifest.json"
const V2_PREFIX := "res://data/m14/runtime/m12_forms_v2/"
const IMPACT = preload("res://scripts/garden_guard/m16r_corgi_impact.gd")
const M16_INDEX := "res://data/m14/runtime/m16r_corgi/manifest.json"
const M16_PREFIX := "res://data/m14/runtime/m16r_corgi/"
# Measured from the actual 128px silhouettes, not the F1 costume table.
# Includes the M12 actions reused by M16R, as well as new idle and strike.
const M16_EAR_POINTS := {
	"bigmouth_bump:1": {
		"attack": [[64,77],[64,78],[69,75],[67,68]],
		"hurt": [[83,59],[73,68],[75,67]],
		"death": [[81,59],[74,64],[57,97]],
		"recover": [[57,92],[65,69],[72,68]],
		"m12_bite": [[68,67],[64,78],[67,78],[68,74],[68,67]],
		"m12_paw": [[68,65],[72,72],[79,63],[71,69],[68,65]],
		"m12_bump": [[69,67],[64,86],[59,90],[61,83],[67,68],[68,67]],
		"idle": [[71,59],[72,57],[71,60],[71,59]],
		"strike": [[71,59],[69,69],[65,75],[63,70],[71,67],[71,59]]
	},
	"bigmouth_bump:2": {
		"attack": [[59,64],[56,67],[57,63],[67,51]],
		"hurt": [[73,48],[68,67],[64,53]],
		"death": [[73,48],[68,67],[48,77]],
		"recover": [[49,84],[59,62],[70,50]],
		"m12_bite": [[68,59],[59,66],[66,65],[62,60],[67,59]],
		"m12_paw": [[68,59],[61,62],[71,57],[67,62],[67,59]],
		"m12_bump": [[67,57],[55,78],[54,76],[55,74],[61,63],[67,56]],
		"idle": [[66,58],[64,55],[65,63],[65,58]],
		"strike": [[66,58],[59,81],[53,78],[55,70],[64,72],[66,58]]
	},
	"bigmouth_cover:1": {
		"attack": [[75,61],[76,61],[74,62],[75,47]],
		"hurt": [[88,55],[93,60],[78,45]],
		"death": [[88,55],[93,60],[58,77]],
		"recover": [[59,77],[74,65],[78,45]],
		"m12_bite": [[79,43],[78,58],[77,61],[74,60],[79,43]],
		"m12_paw": [[78,47],[80,54],[88,48],[80,53],[78,47]],
		"m12_bump": [[79,46],[71,59],[62,66],[70,61],[74,60],[79,46]],
		"idle": [[78,52],[79,50],[83,59],[76,53]],
		"strike": [[78,52],[81,68],[80,74],[80,66],[81,58],[78,52]]
	},
	"bigmouth_cover:2": {
		"attack": [[71,58],[75,63],[70,61],[74,43]],
		"hurt": [[92,56],[91,59],[71,38]],
		"death": [[92,56],[91,59],[58,74]],
		"recover": [[59,68],[71,60],[73,41]],
		"m12_bite": [[72,43],[75,62],[75,66],[68,59],[75,43]],
		"m12_paw": [[72,44],[80,49],[85,46],[80,49],[72,44]],
		"m12_bump": [[72,44],[60,63],[58,69],[55,62],[71,56],[71,44]],
		"idle": [[70,47],[68,46],[69,49],[68,47]],
		"strike": [[70,47],[72,73],[69,71],[71,64],[78,58],[70,47]]
	}
}
static var _m16_forms:Dictionary={}
static var _m16_read:=false
static var _m16_shapes:Dictionary={}
const V2_ROUTES := ["bigmouth_bump","bigmouth_cover","fog_corridor","fog_runner","mushroom_burst","mushroom_mat"]
const PENDING := ["bigmouth_bump","bigmouth_cover","bell_duet","bell_watch","fog_corridor","fog_runner","mushroom_burst","mushroom_mat"]
const ALIASES := {"idle":["idle","move","celebrate"], "attack":["attack","heal","skill","brace","aura"], "death":["death","retreat"], "hurt":["hurt"], "recover":["recover"], "m12_bite":["m12_bite"],"m12_paw":["m12_paw"],"m12_bump":["m12_bump"],"strike":["m16_strike"]}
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

# A battle-only derived registry. Approved M12 portraits, gallery and original
# SpriteFrames stay byte-identical; historical viewers never activate the new strips.
static func revised_key(key:String)->bool:
	return key in ["bigmouth_bump:1","bigmouth_bump:2","bigmouth_cover:1","bigmouth_cover:2"] and is_v2_key(key) and IMPACT.active()

static func battle_spec(key:String)->Dictionary:
	if not revised_key(key):return spec(key)
	if _m16_shapes.has(key):return _m16_shapes[key]
	if not _m16_read:
		_m16_read=true
		if FileAccess.file_exists(M16_INDEX):
			var index:Variant=JSON.parse_string(FileAccess.get_file_as_string(M16_INDEX))
			if index is Dictionary and index.get("forms") is Dictionary:_m16_forms=index.forms
	var addition:Dictionary=_m16_forms.get(key,{})
	var defs:Dictionary=addition.get("clips",{})
	if not defs.has_all(["idle","strike"]):return {}
	var copy:=spec(key).duplicate(true)
	if copy.is_empty():return {}
	for pose:String in ["idle","strike"]:
		var row:Dictionary=defs[pose].duplicate(true)
		var file:=str(row.get("path","")).get_file()
		if file.is_empty() or not file.ends_with(".png") or file.contains(".."):return {}
		row.path=M16_PREFIX+file
		copy.clips[pose]=row
	for field:String in ["idle_opaque_pixels","idle_alpha_bounds","foot"]:
		if addition.has(field):copy[field]=addition[field]
	_m16_shapes[key]=copy
	return copy

static func has_form(key:String) -> bool:
	return not spec(key).is_empty() and clips(key) != null

static func _texture(path:String) -> Texture2D:
	if _textures.has(path): return _textures[path]
	if not (path.begins_with(PREFIX) or path.begins_with(V2_PREFIX) or path.begins_with(M16_PREFIX)) or path.contains("..") or not path.ends_with(".png"): return null
	var tex:Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if tex == null and FileAccess.file_exists(path):
		var im := Image.load_from_file(path)
		if im != null and not im.is_empty(): tex = ImageTexture.create_from_image(im)
	if tex != null: _textures[path] = tex
	return tex

static func clips(key:String,at_battle:bool=false) -> SpriteFrames:
	var revised:=at_battle and revised_key(key)
	var cache_key:=key+"@16r" if revised else key
	if _clips.has(cache_key): return _clips[cache_key]
	if _miss.has(cache_key): return null
	var s := battle_spec(key) if revised else spec(key)
	if s.is_empty(): return null
	var defs:Dictionary = s.get("clips",{})
	if not defs.has_all(["idle","attack","death"]): return null
	var cell:Array = s.get("cell",[])
	if cell.size()!=2 or int(cell[0])<1 or int(cell[1])<1: return null
	var out := SpriteFrames.new()
	out.remove_animation(&"default")
	var ear_tracks:Dictionary={}
	for p in defs:
		if not ALIASES.has(p): continue
		var c:Dictionary = defs[p]
		var source:=str(c.get("path",""))
		var directory:=M16_PREFIX if revised and p in ["idle","strike"] else (V2_PREFIX if is_v2_key(key) else PREFIX)
		if not source.begins_with(directory):return null
		var img := _texture(source)
		var n := int(c.get("frames",0))
		var w := int(cell[0])
		var h := int(cell[1])
		if img==null or n<1 or img.get_width()!=n*w or img.get_height()!=h:
			_miss[cache_key]=true
			push_error("M12 invalid sheet: %s %s" % [key,p])
			return null
		var names:Array = ALIASES[p].duplicate()
		if p=="death" and not defs.has("hurt"): names.append("hurt")
		# Metadata travels with the exact authored body, even if the same actor's
		# equipment rig survives E1->E2, facing, costume reload or a retry.
		if revised:
			var landmarks:Array=M16_EAR_POINTS.get(key,{}).get(p,[])
			if landmarks.size()!=n:
				push_error("M16R corgi ear track does not match the actual sheet: %s %s" % [key,p])
				return null
			var centered:Array=[]
			for point:Array in landmarks:
				if point.size()!=2 or point[0]<0 or point[0]>=w or point[1]<0 or point[1]>=h:
					push_error("M16R corgi ear landmark outside frame: %s %s" % [key,p])
					return null
				centered.append(Vector2(point[0],point[1])-Vector2(w,h)*.5)
			for alias in names:ear_tracks[alias]=centered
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
	if revised:out.set_meta(&"m16r_ear_tracks",ear_tracks)
	_clips[cache_key]=out
	return out

static func portrait(key:String, pose:String="idle", frame_index:int=0) -> Texture2D:
	if pose=="idle" and frame_index==0 and is_v2_key(key):return approved_portrait(key)
	var f:=clips(key)
	if f==null or not f.has_animation(pose): return null
	var n:=f.get_frame_count(pose)
	return f.get_frame_texture(pose,clampi(frame_index,0,n-1)) if n>0 else null
