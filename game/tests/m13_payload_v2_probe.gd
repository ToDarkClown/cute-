extends "res://tests/m13_play.gd"
## Test-only post-serialization engine probe. No change to actual gameplay or art.
const Catalogue=preload("res://data/m13/catalog.tres")
const Stamp=preload("res://data/m13/catalog_stamp.gd")
const NativeHomes=preload("res://scripts/garden_guard/m13/homes.gd")
const Directions=preload("res://scripts/garden_guard/m13/generated/core/m32_directional_homes.gd")
func on_player_ready()->void:
	await frames(8)
	var m=app.model
	var gid:String=m.m3_level_id()
	verify(m.get_script().resource_path=="res://scripts/garden_guard/m13/generated/session.gd","actual M13 model on real viewport")
	var rows:Dictionary=Catalogue.read_verified(Stamp.SHA256,Stamp.GZIP_SHA256).get("maps",{})
	verify(rows.size()==300,"native v2 catalogue, full registered map table")
	var row:Dictionary=rows.get(gid,{})
	var map=load("res://data/m13/maps/"+gid+".tres")
	if not row.is_empty() and map!=null:
		var expected:String=row.map_sha256
		var gz:String=row.compressed_sha256
		verify(map.payload_format==2 and map.read_verified(expected,gz).get("id")==gid,"verified gzip and canonical raw map via engine")
		var bad=map.duplicate()
		verify(bad.read_verified(expected,"0".repeat(64)).is_empty(),"unregistered compressed digest rejected")
		bad.gzip_hex=("1" if bad.gzip_hex[0]=="0" else "0")+bad.gzip_hex.substr(1)
		verify(bad.read_verified(expected,gz).is_empty(),"corrupted gzip bytes refused before decompression")
		bad=map.duplicate();bad.length=4*1024*1024+1
		verify(bad.read_verified(expected,gz).is_empty(),"raw byte bound enforced")
		bad=map.duplicate();bad.payload_format=1
		verify(bad.read_verified(expected,gz).is_empty(),"unsupported payload version refused")
	else:verify(false,"actual level map resource required")
	opening.checks=observations.duplicate();write_report(false)
	var renderer=app.main_view
	var cache:Dictionary=renderer.m32_terminal_cache
	verify(cache.get("native_art",false) and cache.get("cap_visible",-1)==0 and cache.get("press_px",0.0)>=8.0,"real warehouse fit, not fallback")
	var dir:String=cache.get("native_face","")
	var old:String=cache.get("native_file","")
	var picked:Dictionary=Directions.sources.get(old,{})
	verify(not picked.is_empty(),"actual painter warehouse source was loaded")
	if not picked.is_empty():
		var current:Dictionary=NativeHomes.payload(picked.spec,dir)
		verify(not current.is_empty(),"native v2 approved warehouse payload")
		if not current.is_empty():
			var im:Image=current.image;im.convert(Image.FORMAT_RGBA8)
			var raw:=Image.new()
			verify(raw.load_png_from_buffer(FileAccess.get_file_as_bytes(old))==OK,"read-only approved original comparison")
			raw.convert(Image.FORMAT_RGBA8)
			verify(im.get_size()==raw.get_size() and im.get_data()==raw.get_data(),"exact same approved PNG pixels")
			var texture:ImageTexture=cache.tex
			var painted:Image=texture.get_image()
			verify(painted.get_data()==im.get_region(picked.crop).get_data() and cache.tex==picked.tex,"real painter consumed exact cropped pixels")
			verify(current.measure==picked.measure and current.accepted==picked.body_reference,"approved door/size anchors unchanged")
			var warehouse=ResourceLoader.load(current.resource)
			var damaged=warehouse.duplicate()
			damaged.png_hex=("1" if damaged.png_hex[0]=="0" else "0")+damaged.png_hex.substr(1)
			verify(damaged.decoded().is_empty(),"damaged PNG payload rejected")
			damaged=warehouse.duplicate();damaged.png_length+=1
			verify(damaged.decoded().is_empty(),"incorrect PNG length rejected")
			damaged=warehouse.duplicate();damaged.payload_format=1
			verify(damaged.decoded().is_empty(),"wrong PNG version refused")
			opening["native_warehouse"]={"resource":current.resource,"source":old,"art_sha256":warehouse.art_sha256,"face":dir,"cap_visible":cache.cap_visible,"press_px":cache.press_px,"actual_texture_size":str(painted.get_size())}
	await shot("payload-v2-real-opening")
	opening.checks=observations
	finish()
