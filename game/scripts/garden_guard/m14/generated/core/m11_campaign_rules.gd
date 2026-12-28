extends RefCounted
static func profile_tag(early:bool,old:bool,no_fx:bool)->String:
	return "m11"+("-early-dual" if early else "")+("-m10-waves" if old else "")+("-no-fx" if no_fx else "")
