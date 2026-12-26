extends RefCounted
const QS=preload("res://tests/m67_session.gd")
const QInput=preload("res://tests/m45_input.gd")
const Effective=preload("res://tests/m45_effective.gd")
const C=preload("res://tests/m45_catalog.gd")
static var effective:Dictionary={}
static func read(t,name:String)->Dictionary:
	var a:=OS.get_cmdline_user_args()
	for flag in ["--test-user","--preview","--rework","--m67","--m45-v5","--m32-timing","--m3-wave-floor","--m32-opt","--scenery=B2"]:
		if flag not in a:return {}
	if a.is_empty():return {}
	var tmp:String=t.workspace_tmp()
	var env_root:=""
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var dir:=OS.get_environment(key).replace("\\","/").simplify_path()
		var base:=dir.get_base_dir()
		if not DirAccess.dir_exists_absolute(dir) or dir.get_file().to_upper()!=key or base.get_base_dir().nocasecmp_to(tmp)!=0 or not base.get_file().begins_with("s5_"+name+"_") or (env_root!="" and base!=env_root):return {}
		env_root=base
	var p:=a[0].replace("\\","/").simplify_path()
	if p.get_base_dir().get_base_dir().nocasecmp_to(tmp+"/checks")!=0 or not p.get_base_dir().get_file().begins_with("m67-") or p.get_file()!=name+".json":return {}
	var f:=p.get_base_dir()+"/candidate.json";var sha:="";var sidecar_sha:=""
	for arg in a:
		if arg.begins_with("--candidate-sha="):sha=arg.trim_prefix("--candidate-sha=")
		if arg.begins_with("--effective-sha="):sidecar_sha=arg.trim_prefix("--effective-sha=")
	if sha.length()!=64 or FileAccess.get_sha256(f)!=sha:return {}
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(f))
	if not data is Dictionary or not C.valid_id(str(data.get("id",""))) or data.qid!=data.id:return {}
	var raw_eff:Dictionary=Effective.read_snapshot(p.get_base_dir(),sidecar_sha,data)
	if raw_eff.get("m67",{}).get("identity")!=data.id:return {}
	effective=C.integers(raw_eff)
	QInput.effective=effective
	t.report_path=p
	return C.integers(data)
static func model(c:Dictionary,snap:Dictionary={}):
	var packet:Dictionary=snap if not snap.is_empty() else effective
	var m=QS.new()
	if not m.enable_trial_session() or not m.configure_m67(c,packet) or not m.apply_progress():
		push_warning("M67 装载或合法成长失败: "+str(m.last_error));return null
	var id:String=m.m3_level_id()
	if not m.start_mission(false,id) or not m.active() or not m.m1_active():
		push_warning("M67 开局被拒: "+str(m.last_error));return null
	# The signed actor table is the neutral coverage reference. Unlike archived Q,
	# the actual G snapshot may be live, A, C or D; publish its actual stats.
	var actual:Dictionary={}
	for actor:String in Effective.policy().actors:
		var plain:Dictionary=m.guardian_stats({"actor":actor,"id":-1,"pad":-999})
		var hi:=int(m.state.battle.route.get("highground_pad",-1))
		var high:Dictionary=m.guardian_stats({"actor":actor,"id":-1,"pad":hi}) if hi>=0 else plain
		var source:Dictionary=m.Balance.stats(m,actor)
		var expected:=Effective.radius_for(actor,float(source.radius),"trial_60")
		var high_bonus:=32 if hi>=0 and actor in ["longneck","mushroom","deepseek","claude"] and "highground" in m.level().enabled_terrain else 0
		if plain.radius!=expected or high.radius!=expected+high_bonus or int(packet.native.actors[actor].cost)!=int(m.definition(actor).cost) or bool(packet.native.actors[actor].unlocked)!=m.can_recruit(actor):return null
		actual[actor]={"radius":plain.radius,"high_radius":high.radius,"cost":m.definition(actor).cost,"unlocked":m.can_recruit(actor),"damage":plain.damage,"hp":plain.hp}
	m.m67_actual_actors=actual
	var compare:Dictionary=packet.duplicate(true)
	for actor:String in actual:
		compare.native.actors[actor].radius=actual[actor].radius
		compare.native.actors[actor].high_radius=actual[actor].high_radius
	var why:String=Effective.mismatch(m,compare)
	if not why.is_empty():
		push_warning("M67 effective/native mismatch: "+why);return null
	return m
