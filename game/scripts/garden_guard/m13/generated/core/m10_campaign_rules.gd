extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m10_campaign_rules.gd
## M10 only adds separately signed behavior. Native M9 projection is
## validated by the preceding M9 gate; no data-derived changes are permitted.
static func profile_tag(early:bool,old_spacing:bool)->String:
	return "m10"+("-early-dual" if early else "")+("-old-spacing" if old_spacing else "")

static func packet_ok(c:Dictionary,e:Dictionary)->bool:
	var ten:Dictionary=e.get("m10",{})
	var nine:Dictionary=e.get("m9",{})
	if ten.get("schema")!="m10.runtime/1" or ten.get("id")!=c.get("id") or nine.is_empty() or not ten.get("early_dual") is bool or not ten.get("old_spacing") is bool:return false
	if ten.early_dual!=nine.get("early_dual") or ten.get("profile_tag")!=profile_tag(ten.early_dual,ten.old_spacing):return false
	if ten.old_spacing!=("--m10-old-spacing" in OS.get_cmdline_user_args()):return false
	if ten.get("wave_sha256")!=nine.get("wave_sha256") or ten.get("wave_index_sha256")!=nine.get("wave_index_sha256"):return false
	var paths:Variant=ten.get("scripts")
	if not paths is Dictionary or not paths.has("tests/m10_campaign_rules.gd") or not paths.has("tests/m67_combat.gd"):return false
	for n:String in paths:
		if n.contains("..") or not (n.begins_with("tests/") or n.begins_with("scripts/garden_guard/")) or FileAccess.get_sha256("res://"+n)!=str(paths[n]):return false
	return true
