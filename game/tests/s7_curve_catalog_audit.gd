extends SceneTree
const Catalog=preload("res://scripts/garden_guard/s5_campaign_catalog.gd")
func _initialize()->void: run.call_deferred()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<3 or "--test-user" not in args:quit(2);return
	var input=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if not input is Array or input.is_empty():quit(2);return
	var rows:Array=[]
	var invalid:=0
	for item in input:
		var path:String=item.path
		var level:=Catalog.read_json(path)
		var error:=Catalog.validate(level)
		var digest:=FileAccess.get_sha256(path)
		if str(item.sha)!=digest:error="source hash changed: "+error
		if str(item.id)!=str(level.get("id","")):error="wrong level id: "+error
		rows.append({"group":item.group,"id":item.id,"path":path,"sha":digest,"error":error})
		if error!="":invalid+=1
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":rows.size(),"invalid":invalid,"failures":[],"rows":rows}, "  "));f.close()
	print("FORMAL CATALOG VALIDATE: ",rows.size()," tested; ",invalid," invalid")
	quit(0)
