extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m11_campaign_rules.gd
## Signed, additive M11 only. Validate the exact trusted M9 base and M11 overlay separately.
const Effective=preload("res://scripts/garden_guard/m13/generated/core/m45_effective.gd")
const M9=preload("res://scripts/garden_guard/m13/generated/core/m9_campaign_rules.gd")
const WAVES="res://tests/m11_waves/"
static func profile_tag(early:bool,old:bool,no_fx:bool)->String:
	return "m11"+("-early-dual" if early else "")+("-m10-waves" if old else "")+("-no-fx" if no_fx else "")

static func prior_ok(c:Dictionary,e:Dictionary)->bool:
	var old:=M9.load_projection(str(c.get("id","")))
	if old.is_empty():return false
	var prev:Dictionary=e.duplicate(true)
	prev.native.wave_spawns=old.candidate.wave.waves.map(func(w):return w.spawns)
	return M9.packet_ok(old.candidate,prev)

static func packet_ok(c:Dictionary,e:Dictionary)->bool:
	var rules:Dictionary=e.get("m11",{})
	if rules.get("schema")!="m11.runtime/1" or rules.get("id")!=c.get("id") or not rules.get("early_dual") is bool or not rules.get("m10_waves") is bool or not rules.get("no_fx") is bool:return false
	if rules.early_dual!=e.get("m10",{}).get("early_dual") or rules.get("profile_tag")!=profile_tag(rules.early_dual,rules.m10_waves,rules.no_fx):return false
	if rules.m10_waves!=("--m11-m10-waves" in OS.get_cmdline_user_args()) or rules.no_fx!=("--m11-no-fx" in OS.get_cmdline_user_args()):return false
	if e.get("m10",{}).get("old_spacing",true):return false
	if rules.get("economy",{})!={"longneck_cost":4,"cat_cost":5,"evolution":[4,4],"active_cost":2,"commands_first_cost":1}:return false
	if int(e.get("native",{}).get("actors",{}).get("longneck",{}).get("cost",-1))!=4:return false
	var old:=M9.load_projection(str(c.id))
	if old.is_empty():return false
	var expected:Dictionary=old.candidate.duplicate(true)
	var meta:Dictionary=rules.get("waves",{})
	if rules.m10_waves:
		if meta.get("mode")!="m10-control" or meta.get("wave_sha256")!=e.m10.wave_sha256 or meta.get("wave_index_sha256")!=e.m10.wave_index_sha256:return false
	else:
		var index_path:=WAVES+"index.json"
		var wave_path:=WAVES+str(c.id)+".json"
		var index:Variant=JSON.parse_string(FileAccess.get_file_as_string(index_path))
		var wave:Variant=JSON.parse_string(FileAccess.get_file_as_string(wave_path))
		if not index is Dictionary or not wave is Dictionary:return false
		var row:Dictionary=index.get("levels",{}).get(c.id,{})
		if wave.get("schema")!="m11.wave-overlay/1" or wave.get("id")!=c.id or wave.get("revision")!=index.get("revision"):return false
		if meta.get("mode")!="m11-ranged" or meta.get("index_sha256")!=FileAccess.get_sha256(index_path) or meta.get("wave_sha256")!=FileAccess.get_sha256(wave_path):return false
		if row.get("sha256")!=meta.wave_sha256 or row.get("source_sha256")!=wave.get("source_sha256") or wave.get("source_sha256")!=e.m9.wave_sha256 or meta.get("source_wave_sha256")!=e.m9.wave_sha256:return false
		if meta.get("queue_sha256")!=row.get("queue_sha256") or row.get("queue_sha256")!=wave.get("queue_sha256"):return false
		expected.wave=wave.wave
	if not Effective.approx_value(c,expected):return false
	if not Effective.approx_value(e.get("wave",{}).get("waves"),expected.wave.waves) or not Effective.approx_value(e.get("native",{}).get("wave_spawns"),expected.wave.waves.map(func(w):return w.spawns)):return false
	var paths:Variant=rules.get("scripts")
	if not paths is Dictionary or not paths.has("tests/m11_campaign_rules.gd") or not paths.has("tests/m67_session.gd"):return false
	for n:String in paths:
		if n.contains("..") or not(n.begins_with("tests/") or n.begins_with("scripts/garden_guard/")) or FileAccess.get_sha256("res://"+n)!=str(paths[n]):return false
	return true
