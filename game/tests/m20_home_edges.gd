extends "res://tests/m20_battle_probe.gd"
## Formal authored M18 upright global skin against four actual road closures.
func _initialize()->void:
	var a:=OS.get_cmdline_user_args()
	if a.size()!=2 or a[1]!="--test-user" or DisplayServer.get_name()=="headless":quit(2);return
	report_path=a[0];task="four-road-facings"
	var common:=""
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(k).replace("\\","/").to_lower().simplify_path()
		if d.get_file()!=k.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m20_home_edges_") or common!="" and common!=d.get_base_dir():quit(2);return
		common=d.get_base_dir()
	if ProjectSettings.globalize_path("user://").replace("\\","/").to_lower().trim_suffix("/")!=OS.get_environment("APPDATA").replace("\\","/").to_lower().path_join("gardenguard"):quit(2);return
	var t:=FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges()
	var f:=FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	if f==null or t.is_empty():quit(2);return
	f.store_string(t.sha256_text());f.close();call_deferred("run")

func cap_count(tex:Texture2D,draw:Rect2,pts:Array)->int:
	if tex==null or not draw.has_area():return -1
	var img:Image=tex.get_image()
	if img==null or img.is_empty():return -1
	var size:=Vector2(img.get_size());var missed:=0
	for point:Vector2 in pts:
		var p:=Vector2i(((point-draw.position)/draw.size*size).floor())
		if p.x<0 or p.y<0 or p.x>=size.x or p.y>=size.y or img.get_pixelv(p).a<.55:missed+=1
	return missed

func observe_game()->void:
	probe["facings"]=[]
	for gid:String in ["G001","G004","G006","G012"]:
		if not await prep_level(gid):return
		var v=app.main_view;var m=app.model
		if not await outfit("scene_home",{}):return
		var lay:Dictionary=m.m1_layout()
		var spec:Dictionary=v.active_granary_layout()
		var contact:Dictionary=v.Terminal.directions(lay,0)
		var pts:Dictionary=v.DirectionArt.sample_lists(lay,contact)
		var baseline:Dictionary=v.scenery_feedback._hits.get("granary",{})
		if not require_(not baseline.is_empty(),"native regional hit texture on "+gid):return
		var before:=cap_count(baseline.texture,baseline.rect,pts.cap)
		for sku:String in ["m18_home_neon","m18_home_cardboard","m18_home_winpopup","m18_home_word3d"]:
			if not await outfit("scene_home",{Store18.HOME_GLOBAL_SLOT:sku}):return
			var life:int=m.state.battle.hp
			for variant:String in ["default","damaged"]:
				m.state.battle.hp=life if variant=="default" else 4;v.queue_redraw();await frames(2)
				var after:Dictionary=v.active_granary_layout();var h:Dictionary=v.scenery_feedback._hits.get("granary",{})
				var tx:Texture2D=h.get("texture")
				var opaque:=cap_count(tx,h.get("rect",Rect2()),pts.cap)
				var same:bool=Vector2(spec.door).is_equal_approx(after.door) and Rect2(spec.body).is_equal_approx(after.body)
				var row:Dictionary={"gid":gid,"gate":probe.provenance,"regional_face":str(spec.get("native_face",contact.face)),"global_art":"authored upright only","sku":sku,"variant":variant,"actual_equipped":tx!=null and tx==Skin18.scene_texture(sku,variant),"same_footprint_and_door":same,"road_cap_samples":pts.cap.size(),"uncovered_default_regional":before,"uncovered_m18":opaque,"uniform_fit_bounds":after.get("global_fit",{}),"regional_slot":str(spec.body),"road_arrival":str(spec.door)}
				probe.facings.append(row)
				verify(row.actual_equipped and same,"same native physical door and authored texture "+gid+"/"+sku+"/"+variant)
				verify(opaque==0 and before==0,"entire road end masked by original authored opaque areas "+gid+"/"+sku+"/"+variant)
				if sku=="m18_home_neon" and variant=="default":await shot("geometry-"+str(row.regional_face))
			m.state.battle.hp=life
