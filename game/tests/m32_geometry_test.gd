extends SceneTree
## Dedicated headless atlas check; does not start a real campaign or make a model save.
const M = preload("res://tests/m32_layout.gd")
const R = preload("res://scripts/garden_guard/s5_routes.gd")
const Base = preload("res://scripts/garden_guard/s5_campaign_catalog.gd")
var checks:=0
var failed:Array=[]
var cases:Dictionary={}

func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:failed.append(label);printerr(label)

func _initialize()->void:
	call_deferred("_run")

func allowed(args:PackedStringArray)->bool:
	if args.is_empty() or "--test-user" not in args or DisplayServer.get_name()!="headless":return false
	var common:=""
	var root:=ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir().path_join("tmp").simplify_path()
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k:return false
		if not common.is_empty() and p.get_base_dir()!=common:return false
		common=p.get_base_dir()
	var out:=args[0].replace("\\","/").simplify_path()
	return common.get_base_dir().nocasecmp_to(root)==0 and common.get_file().begins_with("s5_m32_geometry_test_") and out.get_file()=="m32_geometry_test.json" and out.to_lower().begins_with(root.to_lower().path_join("checks")+"/")

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	if not allowed(args):printerr("Use isolated short-test runner.");quit(2);return
	var catalog:=Base.new()
	for sample:String in M.Samples:
		inspect_layout(catalog,sample)
		if "--scenery=B2" in args:
			cases[sample].B2=preload("res://tests/m32_b2_layout_test.gd").inspect(catalog.level(M.progress_for(sample)),sample,ck)
	ck(not M.build({},"P05").get("validation_errors",[]).is_empty(),"refuses wrong bottom stage")
	ck(not M.build({},"unknown").get("validation_errors",[]).is_empty(),"refuses unknown id")
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	if f==null:printerr("Cannot write evidence.");quit(2);return
	f.store_string(JSON.stringify({"scope":"real Godot route resolver, registered texture and pad checks; not combat, native input, performance or visual acceptance","checks":checks,"failures":failed,"maps":cases},"\t"));f.close()
	print("M32 geometry: %d checked, %d failed."%[checks,failed.size()]);quit(0 if failed.is_empty() else 1)

func inspect_layout(catalog,sample:String)->void:
	var spec:=M.row(sample)
	var src:Dictionary=catalog.level(M.progress_for(sample))
	var frozen:=JSON.stringify(src)
	var b1:=M.build(src,sample,false)
	var lay:=M.build(src,sample)
	ck(b1.get("validation_errors",["missing"]).is_empty(),sample+" B1")
	ck(lay.get("validation_errors",["missing"]).is_empty(),sample+" holiday")
	if not b1.has("level") or not lay.has("level"):return
	ck(b1.permanent==lay.permanent and b1.pad_to_cell==lay.pad_to_cell,sample+" atmosphere costs no extra ground")
	ck(frozen==JSON.stringify(src),sample+" leaves original nested data intact")
	var route:=R.resolve(lay.level.recipe,"A",sample=="P10")
	ck(M.validate_geometry(route,lay)=="",sample+" native resolver accepted")
	ck(route.paths==spec.P and lay.initial_free==spec.free and route.cells.size()==spec.P.size(),sample+" frozen geometry")
	ck(lay.goal_cells.size()==spec.rs.size(),sample+" depot count")
	for i in route.cells.size():
		ck(route.cells[i].size()-1==spec.len[i] and route.cells[i].back()==spec.P[i][-1],sample+" lane "+str(i))
	for k in 120:
		var idx:int=lay.cell_to_pad.get(k,-1)
		var pos:=M.M3.Old.center(k)
		var right_pad:bool=idx>=0 and route.pads[idx]==[int(pos.x),int(pos.y)] and int(lay.pad_to_cell[idx])==k
		ck(M.M3.Old.cell_at(pos)==k and right_pad!=lay.permanent.has(k),sample+" pad at "+str(k))
	var ids:Dictionary={};var fir:=0;var pine:=0
	for obj:Dictionary in lay.props+lay.decors:
		var unique:bool=not ids.has(obj.id)
		ids[obj.id]=true
		ck(unique and ResourceLoader.exists(obj.asset) and obj.rect.has_area() and obj.source_rect.has_area(),sample+" registered art "+str(obj.id))
		if obj.alias=="s74_g250_star_fir":fir+=1
		if obj.alias=="s74_g250_snowy_pine":pine+=1
	if sample=="P04" or sample=="P07":ck(fir>=3 and fir<=5 and pine>=1,sample+" winter motifs")
	var bad:=route.duplicate(true);bad.pads.reverse()
	ck(not M.validate_geometry(bad,lay).is_empty(),sample+" reject reversed pad IDs")
	bad=route.duplicate(true);bad.cells[0].pop_front()
	ck(not M.validate_geometry(bad,lay).is_empty(),sample+" reject skipped birth tile")
	cases[sample]={"name":spec.name,"lengths":spec.len,"free":lay.initial_free,"terrain":lay.level.enabled_terrain,"water":route.wetland_cells,"fir":fir,"pine":pine,"original_intact":frozen==JSON.stringify(src)}
