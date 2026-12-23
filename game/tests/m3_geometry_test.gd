extends SceneTree
## Isolated runtime geometry contract. Authored asset registrations and previews
## never trump the actual route resolver. No grants or claims; no battle timings.
const Layout = preload("res://tests/m3_layout.gd")
const R = preload("res://scripts/garden_guard/s5_routes.gd")
const Catalogue = preload("res://scripts/garden_guard/s5_campaign_catalog.gd")
const EXPECTED = {
	"S0":[[20,17],35,22,58], "S1":[[35],36,11,67], "S2":[[22,17],37,15,62],
	"S3":[[9,9,8,9],34,17,63], "S3i":[[8,9,8,9],33,17,64],
	"TN":[[14],15,0,100], "TS":[[14],15,0,100], "TW":[[23],24,0,91]}
var checks:=0
var failures:Array=[]
var rows:Dictionary={}

func _initialize():
	call_deferred("_run")

func ck(ok:bool, label:String):
	checks+=1
	if not ok:failures.append(label);printerr(label)

func _isolated(args:PackedStringArray)->bool:
	if args.is_empty() or "--test-user" not in args or DisplayServer.get_name()!="headless":return false
	var parent:=""
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var folder:=OS.get_environment(key).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(folder) or folder.get_file().to_upper()!=key:return false
		if parent!="" and parent!=folder.get_base_dir():return false
		parent=folder.get_base_dir()
	var root_tmp:=ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir().path_join("tmp").simplify_path()
	var out:=args[0].replace("\\","/").simplify_path()
	return parent.get_base_dir().nocasecmp_to(root_tmp)==0 and parent.get_file().begins_with("s5_m3_geometry_test_") and out.get_file()=="m3_geometry_test.json" and out.to_lower().begins_with(root_tmp.to_lower().path_join("checks")+"/")

func _run():
	var args:=OS.get_cmdline_user_args()
	if not _isolated(args):
		printerr("Use the project test wrapper and isolated user directory.");quit(2);return
	var catalogue:=Catalogue.new()
	for sample:String in EXPECTED:
		var source:=catalogue.level(Layout.progress_for(sample))
		var original:=JSON.stringify(source)
		var lay:=Layout.build(source,sample)
		var pre:Array=lay.get("validation_errors",["layout missing"])
		ck(pre.is_empty(),sample+" load: "+str(pre))
		if not pre.is_empty():continue
		var geom:=R.resolve(lay.level.recipe,"A")
		ck(Layout.validate_geometry(geom,lay).is_empty(),sample+" resolved coords/pads")
		var lengths:Array=[];var starts:Array=[];var ends:Array=[]
		for lane:Dictionary in lay.lane_meta:
			lengths.append(lane.length);starts.append(lane.entrance);ends.append(lane.exit)
		var actual:=[lengths,lay.permanent.values().count("road"),lay.permanent.values().count("prop"),lay.initial_free]
		ck(actual==EXPECTED[sample],sample+" independent expected route lengths and count "+str(actual))
		ck(original==JSON.stringify(source),sample+" source level left unmodified")
		for id in 120:
			var p:=Layout.Old.center(id)
			var pad_idx:int=lay.cell_to_pad.get(id,-1)
			var stable:bool=pad_idx>=0 and geom.pads[pad_idx]==[int(p.x),int(p.y)]
			ck(Layout.Old.cell_at(p)==id and (stable!=lay.permanent.has(id)),sample+" click / render / pad "+str(id))
		for obj:Dictionary in lay.props+lay.decors:
			ck(ResourceLoader.exists(obj.asset),sample+" approved registered art: "+str(obj.alias))
		var bad:=geom.duplicate(true)
		bad.paths[0][0]=[13,7]
		ck(not Layout.validate_geometry(bad,lay).is_empty(),sample+" rejects mismatched start")
		bad=geom.duplicate(true);bad.pads.reverse()
		ck(not Layout.validate_geometry(bad,lay).is_empty(),sample+" refuses shifted mapping")
		if sample=="S3" or sample=="S3i":ck(ends.count("interior")==4,sample+" four lanes finish on center")
		if sample=="S3i":ck(starts[0]=="interior" and not lay.permanent.has(30),"S3i former west gate is free")
		if sample=="TW":ck(starts==["west"] and ends==["west"] and lay.lane_meta[0].start_cell!=lay.goal_cell,"same side different cells")
		rows[sample]={"lengths":lengths,"road":actual[1],"props":actual[2],"free":actual[3],"start_sides":starts,
			"end_sides":ends,"reward_namespace":lay.reward_namespace,"revision":lay.revision,"free_pad_count_after_all_open":lay.pad_to_cell.size()}
	ck(not Layout.build(catalogue.level("G134"),"S1").get("validation_errors",[]).is_empty(),"wrong source progress fails closed")
	ck(not Layout.build(catalogue.level("G134"),"missing").get("validation_errors",[]).is_empty(),"unknown sample fails closed")
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	if out==null:printerr("Unable to create geometry evidence.");quit(2);return
	out.store_string(JSON.stringify({"complete":true,"checks":checks,"failures":failures,"samples":rows,
		"scope":"loaded Godot routes and registered art; no combat or native input claimed"},"\t"));out.close()
	print("M3 geometry ",checks," checks, ",failures.size()," failed");quit(0 if failures.is_empty() else 1)
