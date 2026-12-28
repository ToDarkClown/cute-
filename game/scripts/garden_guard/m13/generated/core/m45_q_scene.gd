extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m45_q_scene.gd
const Registry="res://data/art_library.json"
static var textures:Dictionary={}
static func prepare(scene:Dictionary,sample:String,opt:Dictionary)->String:
	if textures.is_empty():
		var lib:Variant=JSON.parse_string(FileAccess.get_file_as_string(Registry))
		if not lib is Dictionary:return "找不到正式景物索引"
		textures=lib.textures
	for layer:String in ["props","low"]:
		var out:Array=[]
		for t:Array in scene[layer]:
			if t.size()<6:return "景群结构无效"
			var item:Dictionary=scene.resources.get(t[0],{});var alias:String=str(item.get("alias",""));var path:String=str(item.get("path",""))
			if alias.is_empty() or not textures.has(alias) or textures[alias]!=path:return "无原画登记 "+alias+" "+path
			var src:Array=item.source_size;var dst:Array=item.display_size;var foot:Array=item.footprint
			if src.size()!=2 or dst.size()!=2 or foot.size()!=2 or mini(foot[0],foot[1])<1:return "景物体量无效"
			var extent:=Vector2(dst[0],dst[1]);var k:int=t[1]
			out.append({"id":"%s/%s/%02d/b2"%[sample,layer,out.size()],"alias":alias,"asset":path,"origin":Vector2i(k%15,floori(k/15.0)),"size":Vector2i(foot[0],foot[1]),"pivot":Vector2(.5,.85),"source_rect":Rect2(0,0,src[0],src[1]),"rect":Rect2(Vector2(t[2],t[3])-extent*.5,extent),"group":t[4],"why":str(t[5]),"holiday":false})
		opt[layer]=out
	for layer:String in ["accents","edges"]:
		var out:Array=[]
		for t:Array in scene.get(layer,[]):
			if t.size()<5 or not textures.has(t[0]):return "环境别名未登记 "+str(t)
			out.append({"alias":t[0],"asset":textures[t[0]],"rect":Rect2(t[1],t[2],t[3],t[4]),"alpha":1.0,"flip":false,"host_cell":int(t[5]) if t.size()>5 else -1})
		opt[layer]=out
	return ""
