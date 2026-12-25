extends RefCounted
const Effective=preload("res://tests/m45_effective.gd")
static var effective:Dictionary={}
const QS=preload("res://tests/m45_session.gd")
const C=preload("res://tests/m45_catalog.gd")
const Growth=preload("res://scripts/garden_guard/s7_growth_profiles.gd")
static func read(t,name:String)->Dictionary:
	var a:=OS.get_cmdline_user_args()
	for flag in ["--test-user","--preview","--rework","--m32-timing","--m3-wave-floor","--m32-opt","--scenery=B2"]:
		if flag not in a:return {}
	if a.is_empty():return {}
	var tmp:String=t.workspace_tmp();var env_root:=""
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var dir:=OS.get_environment(key).replace("\\","/").simplify_path();var base:=dir.get_base_dir()
		if not DirAccess.dir_exists_absolute(dir) or dir.get_file().to_upper()!=key or base.get_base_dir().nocasecmp_to(tmp)!=0 or not base.get_file().begins_with("s5_"+name+"_") or env_root!="" and base!=env_root:return {}
		env_root=base
	var p:=a[0].replace("\\","/").simplify_path()
	if p.get_base_dir().get_base_dir().nocasecmp_to(tmp+"/checks")!=0 or not p.get_base_dir().get_file().begins_with("m45-") or p.get_file()!=name+".json":return {}
	var f:=p.get_base_dir()+"/candidate.json";var sha:="";var sidecar_sha:=""
	effective={}
	for arg in a:
		if arg.begins_with("--candidate-sha="):sha=arg.trim_prefix("--candidate-sha=")
		if arg.begins_with("--effective-sha="):sidecar_sha=arg.trim_prefix("--effective-sha=")
	if sha.length()!=64 or FileAccess.get_sha256(f)!=sha:return {}
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(f))
	if not data is Dictionary or not C.approved(str(data.get("qid",""))):return {}
	var raw_eff:Dictionary=Effective.read_snapshot(p.get_base_dir(),sidecar_sha,data)
	if raw_eff.is_empty():push_error("Missing or stale Q rule projection");return {}
	effective=C.integers(raw_eff)
	t.report_path=p
	return C.integers(data)
static func model(c:Dictionary,observed:bool=false):
	var m=preload("res://tests/m45_qa_session.gd").new() if observed else QS.new()
	if not m.enable_trial_session() or not m.configure_candidate(c,effective):
		push_warning("Q装载失败: "+str(m.last_error));return null
	var id:String=m.m3_level_id();var prev:Array=m.campaign.predecessors(id)
	for p in prev:m.state.profile.cleared.append(p);m.unlock_clear(p)
	Growth.install(m,"C",prev.size());m.state.settings.tutorial=false
	if not m.start_mission(false,id) or not m.active() or not m.m1_active() or m.m1_layout().sample!=c.qid:
		push_warning("Q开局被拒: "+str(m.last_error));return null
	if not effective.is_empty():
		if effective.candidate_id!=c.candidate_id:push_warning("Candidate / effective identity mismatch");return null
		var why:String=Effective.mismatch(m,effective)
		if not why.is_empty():push_warning("Q effective/native mismatch: "+why);return null
	return m
