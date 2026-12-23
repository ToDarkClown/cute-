extends SceneTree
## Isolated and read-only: exercise every catalog/face on a clean technical map,
## then every eligible skin on its actual B2 map(s), using the rendering fit itself.
const A=preload("res://tests/m32_directional_homes.gd")
const M=preload("res://tests/m32_layout.gd")
const Catalog=preload("res://scripts/garden_guard/s5_campaign_catalog.gd")
var failures:Array=[];var checks:=0;var rows:Array=[];var missing:Array=[];var n_actual:=0;var n_tech:=0
var images:Dictionary={}
var transform_pixels:Dictionary={}
func _initialize()->void:call_deferred("run")
func ck(a:bool,s:String)->void:
	checks+=1
	if not a:failures.append(s);printerr(s)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args or DisplayServer.get_name()!="headless":quit(2);return
	var tmp:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/").get_base_dir().path_join("tmp")
	var common:=""
	for n:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var v:=OS.get_environment(n).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(v) or v.get_file().to_upper()!=n or (common!="" and common!=v.get_base_dir()):quit(2);return
		common=v.get_base_dir()
	var target:=args[0].replace("\\","/").simplify_path()
	if common.get_base_dir().nocasecmp_to(tmp)!=0 or not common.get_file().begins_with("s5_m32_home_four_test_") or target.get_file()!="m32_home_four_test.json" or not target.begins_with(tmp+"/checks/"):quit(2);return
	var filter:="";var only_skin:=""
	for arg:String in args:
		if arg.begins_with("--theme="):filter=arg.trim_prefix("--theme=")
		if arg.begins_with("--skin="):only_skin=arg.trim_prefix("--skin=")
	var cat:=Catalog.new();var layouts:Array=[]
	for s:String in M.Samples:
		if s!="P10":layouts.append(M.build(cat.level(M.progress_for(s)),s,true,"B2"))
	var total:=0
	for row:Dictionary in A.Homes.catalog().skins:
		if (filter!="" and row.theme!=filter) or (only_skin!="" and row.skin_id!=only_skin):continue
		total+=1
		for face:Vector2i in A.DIRS:
			var end:=Vector2i(7,4);var home:=end-face;var start:=end+2*face
			var ly:={"goal_cells":[home],"lane_meta":[{"end_cell":end,"last_dir":-face,"goal_index":0}],"paths":[[[start.x,start.y],[end.x,end.y]]]}
			inspect(row,face,ly,"technical")
		for lay:Dictionary in layouts:
			if lay.region==row.region_id:inspect(row,A.Term.directions(lay,0).face,lay,lay.sample)
		await process_frame
	ck(total>0,"skin scope nonempty")
	if filter=="" and only_skin=="":
		ck(total==31,"31 registered default/purchasable warehouse types")
		ck(n_tech==124,"124 distinct loaded technical direction cases")
	var f:=FileAccess.open(target,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"complete":true,"failures":failures,"missing":missing,"checks":checks,"technical":n_tech,"actual":n_actual,"examined_types":total,"rows":rows},"\t"));f.close()
	print("M32 directional homes: ",total," skins, ",n_tech," individual directions, ",n_actual," live map/skin combinations; ",checks," checks, ",failures.size()," failures.");quit(0 if failures.is_empty() else 1)

func inspect(spec:Dictionary,face:Vector2i,lay:Dictionary,label:String)->void:
	var id:String=spec.skin_id;var word:String=A.DIRS[face];var tag:=label+"/"+id+"/"+word
	var g:=A.source_for(spec,face)
	if g.is_empty():missing.append(tag);ck(false,tag+" missing image or valid calibrated sill");return
	var rr:=A.fit(lay,0,spec)
	if rr.is_empty():ck(false,tag+" native drawing missing");return
	if label=="technical":
		n_tech+=1
		var hash:=FileAccess.get_sha256(g.path)
		ck(not hash.is_empty() and not images.has(hash),tag+" distinct image bytes");images[hash]=tag
		var thumb:Image=g.raster.duplicate()
		thumb.resize(48,48,Image.INTERPOLATE_LANCZOS)
		var canonical:Array[String]=[]
		for mirror in 2:
			for turn in 4:
				var hc:=HashingContext.new();hc.start(HashingContext.HASH_SHA256);hc.update(thumb.get_data())
				canonical.append(hc.finish().hex_encode());thumb.rotate_90(CLOCKWISE)
			thumb.flip_x()
		canonical.sort()
		var visual_key:String=canonical[0]
		ck(not transform_pixels.has(visual_key),tag+" different normalized pixels, not a mirrored/rotated duplicate")
		transform_pixels[visual_key]=tag
	else:n_actual+=1
	ck(rr.native_skin==id and rr.native_face==word and rr.native_file==g.path,tag+" exact skin and native facing")
	ck(rr.mirrored==false and rr.draw_rect.size.is_equal_approx(Vector2(g.size)*float(g.scale)),tag+" same aspect; no rotation, flip or warp")
	ck(absf(rr.door_clear_width-54.)<.25,tag+" door and road width match")
	ck(rr.press_px>=8.0 and rr.cap_visible==0,tag+" complete real road end concealed")
	ck(rr.covered_feet==0 and rr.other_road_centers_covered==0 and rr.treasure_conflicts==0,tag+" legal pads, other roads and treasure clear")
	ck(A.Edge.OUT.encloses(rr.body),tag+" board encloses house")
	if lay.get("home_spur",false) and face==Vector2i.DOWN:ck(rr.exposed_bay_px>=9.,tag+" visible bank-to-house gap")
	var pts:=0
	for i in 21:
		var at:Vector2=Vector2(rr.threshold_a).lerp(rr.threshold_b,i/20.)
		pts+=int(A.opaque(g,rr.body.position,at))
	ck(pts==21,tag+" painted sill spans real width")
	rows.append({"test":tag,"skin":id,"direction":word,"path":g.path,"cap_visible":rr.cap_visible,"covered_feet":rr.covered_feet,
		"covered_road_centers":rr.other_road_centers_covered,"treasure_conflicts":rr.treasure_conflicts,"exposed_bay_px":rr.exposed_bay_px,
		"ink_sill":pts,"press":rr.press_px,"side":rr.side_offset_px,"size":str(rr.body.size),"origin":str(rr.body.position)})
