extends RefCounted
static func profile_tag(early:bool,old_spacing:bool)->String:
	return "m10"+("-early-dual" if early else "")+("-old-spacing" if old_spacing else "")
