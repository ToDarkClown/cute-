extends RefCounted

const NAMESPACE:="GardenGuardCandidateM14"
const PLAYER_NAMESPACE:="GardenGuard"
const MARKER:=".m14-isolated-profile-root"

static func norm(raw:String)->String:
	return raw.replace("\\","/").simplify_path().trim_suffix("/")

static func named_slot(name:String)->bool:
	if name.length()<1 or name.length()>60:return false
	for i in name.length():
		var code:=name.unicode_at(i)
		if not ((code>=97 and code<=122) or (code>=48 and code<=57) or code in [45,95]):return false
	# Windows reserved file/folder names. Prefix on-disk names as a second guard.
	return name not in ["con","prn","aux","nul"]

static func redirected(path:String)->bool:
	var here:=norm(path)
	while here.length()>3:
		var parent:=here.get_base_dir()
		if parent==here or parent.is_empty():break
		var d:=DirAccess.open(parent)
		if d and d.is_link(here.get_file()):return true
		here=parent
	return false

static func roots(player_profile:bool=false)->Dictionary:
	var namespace_name:String=PLAYER_NAMESPACE if player_profile else NAMESPACE
	var explicit:=OS.get_environment("GG_M14_PROFILE_ROOT")
	var isolated:bool="--test-user" in OS.get_cmdline_user_args()
	var current:=norm(ProjectSettings.globalize_path("user://"))
	if player_profile:
		if not explicit.is_empty() or not OS.get_environment("GG_M14_SLOT").is_empty():
			return {"error":"正式存档不接受外部档位重定向。"}
		if not bool(ProjectSettings.get_setting("application/config/use_custom_user_dir",false)) or str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))!=PLAYER_NAMESPACE or current.get_file()!=PLAYER_NAMESPACE:
			return {"error":"游戏存档目录与应用配置不符，未读取或更改其他资料。"}
		# The terms receipt is read before a bank exists. Never follow a redirect
		# in that path, even when the four sandbox parents or namespace are valid.
		if redirected(current) or redirected(current.path_join("audio_terms.sha256")):
			return {"error":"存档目录或音乐条款记录被重定向，未打开其他资料。"}
	if not isolated:
		if not explicit.is_empty() or not bool(ProjectSettings.get_setting("application/config/use_custom_user_dir",false)) or str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))!=namespace_name or current.get_file()!=namespace_name:
			return {"error":"需要独立存档目录，未访问其他资料。"}
		return {"path":current}
	var siblings:Dictionary={}
	var values:Array[String]=[]
	var unique:Dictionary={}
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var raw:=OS.get_environment(key)
		var path:=norm(raw)
		if raw.is_empty() or not path.is_absolute_path() or not DirAccess.dir_exists_absolute(path):
			return {"error":"测试目录缺失。"}
		if path.get_file().nocasecmp_to(key)!=0 or redirected(path):return {"error":"隔离目录名称不匹配或被重定向。"}
		unique[path.to_lower()]=true
		siblings[path.get_base_dir().to_lower()]=true
		values.append(path)
	# The four process directories are all children of a disposable run, never
	# the actual user's normal roaming/local app and temp roots.
	if siblings.size()!=1 or unique.size()!=4:
		return {"error":"测试目录不符合隔离约定。"}
	if explicit.is_empty():
		var target:=values[0].path_join(namespace_name)
		if player_profile and current.nocasecmp_to(target)!=0:return {"error":"未进入本次专用的隔离存档目录。"}
		return {"path":target}
	var p:=norm(explicit)
	if not p.is_absolute_path() or redirected(p):
		return {"error":"拒绝重定向或相对的测试档。"}
	# Regular launchers use repository tmp/m14-profiles/profile-N; the standalone
	# probe is allowed an explicit child of this same run's disposable parent.
	var in_repo:=p.to_lower().contains("/tmp/m14-profiles/") and p.get_file().begins_with("profile-")
	var in_run:=p.to_lower().begins_with(values[0].get_base_dir().to_lower()+"/")
	if not (in_repo or in_run):return {"error":"不是指定的候选测试目录。"}
	var marker:=p.path_join(MARKER)
	if not FileAccess.file_exists(marker) or redirected(marker) or FileAccess.get_file_as_string(marker).strip_edges()!=NAMESPACE:
		return {"error":"缺少隔离档标记，原文件未更改。"}
	return {"path":p}
