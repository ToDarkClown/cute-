extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m12_campaign_rules.gd
## M12 only: retain exact signed M11 candidate/queue and a separate profile namespace.
static func profile_tag(early:bool,no_perf:bool)->String:
	return "m12"+("-early-dual" if early else "")+("-no-perf" if no_perf else "")
static func packet_ok(c:Dictionary,e:Dictionary)->bool:
	var r:Dictionary=e.get("m12",{})
	var eleven:Dictionary=e.get("m11",{})
	if r.get("schema")!="m12.runtime/1" or r.get("id")!=c.get("id") or not r.get("early_dual") is bool or not r.get("no_perf") is bool:return false
	if eleven.get("m10_waves",true) or eleven.get("no_fx",true) or r.early_dual!=eleven.get("early_dual") or r.no_perf!=("--m12-no-perf" in OS.get_cmdline_user_args()):return false
	if r.get("profile_tag")!=profile_tag(r.early_dual,r.no_perf) or str(r.get("base_m11_effective_id","")).length()!=64:return false
	var paths:Variant=r.get("scripts")
	if not paths is Dictionary or not paths.has("tests/m12_campaign_rules.gd") or not paths.has("tests/m67_session.gd"):return false
	for n:String in paths:
		if n.contains("..") or not(n.begins_with("tests/") or n.begins_with("scripts/garden_guard/")) or FileAccess.get_sha256("res://"+n)!=str(paths[n]):return false
	return true
