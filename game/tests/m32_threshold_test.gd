extends SceneTree
## Presentation-only probe in a fresh test user. Measures image alpha at the
## threshold and at actual entrances; never starts a game or moves a grid cell.
const Maps=preload("res://tests/m32_layout.gd")
const Fit=preload("res://tests/m32_door_fit.gd")
const Catalog=preload("res://scripts/garden_guard/s5_campaign_catalog.gd")
const Homes=preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
var checks:=0
var bad:Array=[]
var rows:Array=[]
func ck(b:bool,s:String)->void:
	checks+=1
	if not b:bad.append(s);printerr(s)
func _initialize()->void:call_deferred("go")
func go()->void:
	var args:=OS.get_cmdline_user_args()
	var rootdir:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/").get_base_dir().path_join("tmp")
	if args.is_empty() or "--test-user" not in args or DisplayServer.get_name()!="headless":quit(2);return
	var base:=""
	for n:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(n).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=n or (base!="" and base!=p.get_base_dir()):quit(2);return
		base=p.get_base_dir()
	var out:=args[0].replace("\\","/").simplify_path()
	if not base.get_file().begins_with("s5_m32_threshold_test_") or base.get_base_dir().nocasecmp_to(rootdir)!=0 or not out.begins_with(rootdir+"/checks/") or out.get_file()!="m32_threshold_test.json":quit(2);return
	var c:=Catalog.new()
	for sample:String in Maps.Samples:
		if sample=="P10":continue # dual upright crates, explicitly not warehouses
		for mode:String in ["B1","B2"]:
			var lay:=Maps.build(c.level(Maps.progress_for(sample)),sample,true,mode)
			var spec:=Homes.default_skin(lay.region)
			inspect(lay,spec,sample+"/"+mode)
	# Real templates have E/W/S openings. Isolated centered straight lanes
	# exercise N too without adding a map or pretending it was player-tested.
	for id:int in range(1,7):
		var spec:=Homes.default_skin("region-%02d"%id)
		for axis:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var end:=Vector2i(7,4);var home:=end-axis;var head:=end+2*axis
			var lay:={"goal_cells":[home],"lane_meta":[{"end_cell":end,"last_dir":-axis,"goal_index":0}],"boxes":{},"pad_to_cell":[],"paths":[[[head.x,head.y],[end.x,end.y]]]}
			inspect(lay,spec,"technical/%d/%s"%[id,str(axis)])
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"scope":"11 actual warehouse layouts x B1/B2; 6 skins x 4 directions using technical lanes, P10 excluded","checks":checks,"failures":bad,"rows":rows},"\t"));f.close()
	print("M32 threshold: ",checks," assertions, ",bad.size()," failed.");quit(0 if bad.is_empty() else 1)
func inspect(lay:Dictionary,spec:Dictionary,tag:String)->void:
	var source:Texture2D=load(spec.battle_texture)
	var native:bool=lay.get("scenery","")=="B2"
	var r:=preload("res://tests/m32_directional_homes.gd").fit(lay,0,spec) if native else Fit.fit(lay,0,spec,source)
	var coord_scale:=1./float(r.get("source_scale",1.)) if native else Fit.Q
	ck(not r.is_empty(),tag+" loaded artwork")
	if r.is_empty():return
	var opaque:=0
	var tex:Texture2D=r.tex;var raster:=tex.get_image()
	var bounds:Rect2=r.body
	for k in 21:
		var at:Vector2=Vector2(r.threshold_a).lerp(r.threshold_b,k/20.)
		var uv:=Vector2i(((at-bounds.position)*coord_scale).floor())
		if Rect2i(Vector2i.ZERO,raster.get_size()).has_point(uv) and raster.get_pixelv(uv).a>.50:opaque+=1
	if native:
		var g:=preload("res://tests/m32_directional_homes.gd").source_for(spec,r.face)
		ck(r.native_art and absf(r.door_clear_width-g.source_width*r.source_scale)<.03 and absf(g.measure.source_door_span-g.measure.model_door_span)<.0001,tag+" physical original door proportions under one whole-house scale")
		if r.face.y!=0:ck(g.door_delta_y_source_px<.05,tag+" horizontal native front/back threshold")
	else:ck(absf(r.door_clear_width-r.road_width)<.25,tag+" legacy comparator keeps its original road-width rule")
	ck(opaque==21,tag+" opaque painted threshold across all 21 samples")
	ck(Fit.OUT.encloses(bounds),tag+" inside board")
	ck(r.press_px>=8.,tag+" threshold pushed onto approach")
	ck(r.cap_visible==0,tag+" physical cap/center occluded")
	ck(r.covered_feet==0,tag+" no legal pad center hidden")
	ck(r.treasure_conflicts==0,tag+" no sampled treasure-body/leaf overlap")
	if lay.get("home_spur",false) and r.face==Vector2i.DOWN:
		ck(r.exposed_bay_px>=9.0,tag+" actual visible north spur outside the entire warehouse and main trunk")
	var seen:Dictionary={};var passing_road:Array=[];var target:Vector2i=r.end_cell
	for line:Array in lay.paths:
		for i in range(line.size()-1):
			var q:=Vector2i(line[i][0],line[i][1]);var stop:=Vector2i(line[i+1][0],line[i+1][1])
			var axis:Vector2i=(stop-q).sign()
			while true:
				if q!=target and not seen.has(q):
					seen[q]=true
					var uv:=Vector2i(((Fit.Terminal.point(q)-bounds.position)*coord_scale).floor())
					if Rect2i(Vector2i.ZERO,raster.get_size()).has_point(uv) and raster.get_pixelv(uv).a>.5:passing_road.append(q)
				if q==stop:break
				q+=axis
	ck(passing_road.is_empty(),tag+" no other traversed cell center buried")
	r["other_road_centers"]=passing_road
	r.erase("tex");r["key"]=tag;r["visible_throat_samples"]=opaque
	rows.append(r)
