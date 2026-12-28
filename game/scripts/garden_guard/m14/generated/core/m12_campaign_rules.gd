extends RefCounted
static func profile_tag(early:bool,no_perf:bool)->String:
	return "m12"+("-early-dual" if early else "")+("-no-perf" if no_perf else "")
