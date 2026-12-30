extends RefCounted
## M20 test-side identity gate. Read from the live tree, datastream and assets.
## No autoload, production imports, save access, purchase or scene mutation.
const SCENE := "res://scenes/garden_guard/campaign.tscn"
const PLAYER := "res://scripts/garden_guard/campaign.gd"
const MODEL := "res://scripts/garden_guard/m19/honor_model.gd"
const RENDER := "res://scripts/garden_guard/m14/render_view.gd"
const ART := "res://scripts/garden_guard/m14/generated/core/m12_corgi_library.gd"
const ATLAS := "res://data/m14/runtime/m12_corgi/battle_default.png"
const PORTRAIT := "res://data/m14/runtime/m12_corgi/f1_idle_source.png"
const INDEX := "res://data/m14/index.json"
static func script_path(o)->String:
	if not is_instance_valid(o) or o.get_script()==null:return ""
	return str(o.get_script().resource_path)
static func norm(p:String)->String:
	return p.replace("\\","/").simplify_path().trim_suffix("/").to_lower()
static func require_(r:Dictionary,condition:bool,message:String)->bool:
	if not condition:r.issues.append(message)
	return condition
static func inspect(host,app,scope:String="formal-default")->Dictionary:
	var r:Dictionary={"schema":"gg.formal-source/1","scope":scope,"ok":false,"issues":[],"default_scene":str(ProjectSettings.get_setting("application/run/main_scene","")),"namespace":str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")),"project":ProjectSettings.globalize_path("res://"),"user_dir":ProjectSettings.globalize_path("user://"),"dirs":{},"requested_preview":"--preview" in OS.get_cmdline_user_args(),"engine":Engine.get_version_info().string,"display":DisplayServer.get_name()}
	var parent:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=norm(OS.get_environment(key))
		r.dirs[key]=d
		require_(r,d.is_absolute_path() and d.get_file()==key.to_lower() and (parent=="" or parent==d.get_base_dir()),"missing distinct isolated "+key)
		parent=d.get_base_dir()
	require_(r,"--test-user" in OS.get_cmdline_user_args() and not r.requested_preview,"requires isolated player, not --preview")
	require_(r,r.namespace=="GardenGuard" and norm(r.user_dir)==str(r.dirs.APPDATA).path_join("gardenguard") and OS.get_environment("GG_M14_PROFILE_ROOT").is_empty(),"wrong account root or candidate slot")
	r.scene=host.scene_file_path if is_instance_valid(host) and host is Node else ""
	r.host=script_path(host)
	r.player_meta=Engine.get_meta("garden_guard_player",false)
	var same_live:bool=is_instance_valid(host) and host is Node and host.is_inside_tree() and host.get_tree().current_scene==host
	require_(r,scope in ["formal-default","controlled-level","controlled-workbench"],"unknown source classification")
	var expected_scene:=SCENE
	var expected_host:=PLAYER
	if scope=="controlled-level":
		expected_scene="res://tests/campaign_level_host.tscn";expected_host="res://tests/campaign_level_host.gd"
	elif scope=="controlled-workbench":
		expected_scene="res://tests/campaign_workbench_host.tscn";expected_host="res://tests/campaign_workbench_host.gd"
	require_(r,r.default_scene==SCENE and r.scene==expected_scene and r.host==expected_host and same_live,"not the live configured campaign root for "+scope)
	if not require_(r,is_instance_valid(host) and host.has_method("uses_player_profile") and host.uses_player_profile() and r.player_meta==true,"not a formal player host"):return r
	if not require_(r,is_instance_valid(app) and host.app==app and app.get_parent()==host and not host.blocked and not host.loading and host.opened,"actual assembled app is not ready"):return r
	r.app=script_path(app);r.model=script_path(app.model);r.art=script_path(app.art);r.renderer=script_path(app.main_view);r.preview=app.preview
	require_(r,not r.preview and r.app=="res://scripts/garden_guard/m14/generated/core/m67_app.gd","preview or non-player shell")
	if not require_(r,r.model==MODEL and r.art==ART and r.renderer==RENDER,"wrong gameplay, art or field renderer"):return r
	r.script_sha256={}
	for path:String in [r.host,r.app,r.model,r.art,r.renderer]:
		r.script_sha256[path]=FileAccess.get_sha256(path)
	var m=app.model
	r.gid=str(host.current);r.battle_gid=str(m.state.battle.level);r.candidate_id=str(m.held_candidate.get("candidate_id",""));r.free_layout=m.m1_active();r.current_art=m.m12_active();r.pad_count=m.m1_layout().pad_to_cell.size()
	var actual_pads:Array=[]
	for c in m.m1_layout().pad_to_cell:actual_pads.append(int(c))
	actual_pads.sort()
	r.layout_cells=actual_pads
	var index=JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	var row:Dictionary=index.maps.get(r.gid,{}) if index is Dictionary and index.get("maps") is Dictionary else {}
	if not require_(r,not row.is_empty() and r.battle_gid==r.gid and m.m3_level_id()==r.gid and row.get("candidate_id")==r.candidate_id and r.free_layout and r.current_art and not m.m67_quick and r.pad_count>0,"legacy map/deployment or candidate mismatch"):return r
	r.index_sha256=FileAccess.get_sha256(INDEX)
	var packet:Dictionary=host.Catalog.read_packet(r.gid)
	var signed_pads:Array=[]
	for c in packet.get("native",{}).get("pad_cells",[]):signed_pads.append(int(c))
	signed_pads.sort()
	require_(r,actual_pads==signed_pads,"active free-grid cell geometry differs from signed packet")
	for kind:String in ["map","packet"]:
		var meta:Dictionary=row[kind]
		r[kind]={"path":str(meta.path),"actual_sha256":FileAccess.get_sha256(str(meta.path)),"expected_sha256":str(meta.sha256)}
		require_(r,r[kind].actual_sha256==meta.sha256,kind+" data does not match signed registry")
	var portrait:Texture2D=app.art.portrait("bigmouth")
	var frames:SpriteFrames=app.art.battle_frames("bigmouth")
	var frame:AtlasTexture=frames.get_frame_texture(&"idle",0) as AtlasTexture if frames!=null and frames.has_animation(&"idle") else null
	r.portrait=portrait.resource_path if portrait!=null else ""
	r.atlas=frame.atlas.resource_path if frame!=null and frame.atlas!=null else ""
	require_(r,r.portrait==PORTRAIT and r.atlas==ATLAS and is_instance_valid(app.cosmetic_visuals) and app.cosmetic_visuals.get_meta("m12_f1_installed",false)==true,"formal Corgi and deployed wardrobe provider not assembled")
	if r.portrait==PORTRAIT:r.portrait_sha256=FileAccess.get_sha256(r.portrait)
	if r.atlas==ATLAS:r.atlas_sha256=FileAccess.get_sha256(r.atlas)
	r.ok=r.issues.is_empty()
	return r
