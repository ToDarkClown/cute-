extends "res://tests/m15_player_journey.gd"
## Native provenance tests: positive actual project default plus two real negative probes.
const SourceM20=preload("res://tests/m20_formal_source.gd")
var identity:Dictionary={}
var negative:Dictionary={}
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[1]!="--test-user":quit(2);return
	report_path=args[0]
	var parent:=""
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=SourceM20.norm(OS.get_environment(k))
		if not d.is_absolute_path() or d.get_file()!=k.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m20_source_probe_") or (parent!="" and d.get_base_dir()!=parent):
			quit(2);return
		parent=d.get_base_dir()
	if SourceM20.norm(ProjectSettings.globalize_path("user://"))!=SourceM20.norm(OS.get_environment("APPDATA")).path_join("gardenguard"):
		quit(2);return
	# Model a previously-consented synthetic QA account, not user consent.
	var terms:=FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges()
	var f:=FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	if f==null or terms.is_empty():quit(3);return
	f.store_string(terms.sha256_text());f.close()
	call_deferred("run")
func write_report(ok:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"complete":ok,"checks":observations,"failures":failures,"provenance":identity,"rejected":negative,"scope":"actual project default, isolated account; negative probes never start or use a personal slot"},"  "))
func observe_game()->void:
	identity=SourceM20.inspect(host,app)
	if not require_(identity.ok,"actual formal source gate: "+str(identity.issues)):return
	var old:Node=(load("res://scenes/garden_guard/app.tscn") as PackedScene).instantiate()
	old.set("preview",true)
	negative.legacy=SourceM20.inspect(old,old)
	# Legacy _ready normally adopts this Node; this intentionally unmounted
	# negative fixture must own its constructor-created tooltip before freeing.
	old.add_child(old.get("tooltip_style"))
	old.free()
	if not require_(not negative.legacy.ok and negative.legacy.scene=="res://scenes/garden_guard/app.tscn","real instantiated legacy app rejected despite identical root name"):return
	var initial:bool=app.preview
	app.preview=true
	negative.forged=SourceM20.inspect(host,app)
	app.preview=initial
	if not require_(not negative.forged.ok and negative.forged.preview,"even a legitimate host may not certify forged preview mode"):return
	if not require_(SourceM20.inspect(host,app).ok,"restored production scope passes"):return
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		verify(image!=null and not image.is_empty() and image.save_png(report_path.get_base_dir().path_join("formal-native.png"))==OK,"native assembled campaign snapshot")
