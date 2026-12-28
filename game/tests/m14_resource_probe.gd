extends SceneTree
## Explicitly non-player data qualification. Run only under a fresh isolated --test-user.
## Does not boot a game, import, edit or use an existing save; output goes to stdout.
const Catalog = preload("res://scripts/garden_guard/m14/resource_catalog.gd")

func _initialize() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		print("M14_RESOURCE_NOT_RUN test identity required")
		quit(2)
		return
	if not Catalog.verify_registry():
		print("M14_RESOURCE_FAILURE "+Catalog.last_error)
		quit(3)
		return
	var registry: Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/m14/index.json"))
	var maps:=0
	var waves:=0
	var count:=0
	var faces:=0
	for gid: String in registry.maps:
		var m:=Catalog.read_map(gid)
		var p:=Catalog.read_packet(gid)
		if m.is_empty() or p.is_empty() or not m.has("report") or not m.report.has("advantages") or p.m67.progress!=null or str(p.m67.growth_profile)!="live":
			print("M14_RESOURCE_FAILURE map ",gid," ",Catalog.last_error)
			quit(4)
			return
		maps+=1
		for w:Dictionary in m.wave.waves:
			waves+=1
			count+=w.spawns.size()
	for id: String in registry.homes:
		for face: String in registry.homes[id]:
			var row:Dictionary=registry.homes[id][face]
			var h:=Catalog.home({"theme":row.area,"skin_id":id,"battle_texture":str(row.skin)+".png"},face)
			if h.is_empty() or not h.image is Image or h.image.is_empty() or not h.measure.has_all(["a","b"]) or h.accepted.x<=0:
				print("M14_RESOURCE_FAILURE home ",id," ",face)
				quit(5)
				return
			faces+=1
	var forms:=0
	var clips:=0
	var portraits:=0
	for folder: String in ["m8_forms","m12_forms","m12_forms_v2"]:
		var md:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/m14/runtime/"+folder+"/manifest.json"))
		for key:String in md.forms:
			var spec:Dictionary=md.forms[key]
			forms+=1
			for pose:String in spec.clips:
				var clip:Dictionary=spec.clips[pose]
				var tex:=ResourceLoader.load(str(clip.path),"Texture2D") as Texture2D
				if tex==null or tex.get_width()!=int(spec.cell[0])*int(clip.frames) or tex.get_height()!=int(spec.cell[1]):
					print("M14_RESOURCE_FAILURE clip ",key," ",pose)
					quit(6)
					return
				clips+=1
			if spec.has("portrait_texture"):
				var t:=ResourceLoader.load(str(spec.portrait_texture),"Texture2D") as Texture2D
				if t==null or t.get_width()<1:
					print("M14_RESOURCE_FAILURE portrait ",key)
					quit(7)
					return
				portraits+=1
	var ok:=maps==300 and waves==2652 and count==52442 and faces==124 and forms==32 and clips==128 and portraits==12
	print("M14_RESOURCE_QUALIFICATION ",JSON.stringify({"ok":ok,"map_packets":maps,"waves":waves,"direct_before_choice":count,"home_faces":faces,"evolved_forms":forms,"native_clips":clips,"native_portraits":portraits,"scope":"source project / resource loader; not player wins, independent PCK or human QA"}))
	quit(0 if ok else 8)
