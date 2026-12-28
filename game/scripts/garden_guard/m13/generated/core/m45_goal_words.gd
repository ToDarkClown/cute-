extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m45_goal_words.gd
## Display names only. Stable goal/lane/raid IDs and coordinates are unchanged.
static func basket_names(a:int,b:int)->Array:
	var delta:=Vector2i(b%15-a%15,floori(b/15.0)-floori(a/15.0))
	if absi(delta.x)>=absi(delta.y) and delta.x!=0:
		return ["左筐","右筐"] if delta.x>0 else ["右筐","左筐"]
	return ["上筐","下筐"] if delta.y>0 else ["下筐","上筐"]

static func nest_name(lane:int)->String:return "%d号窝"%(lane+1)
static func entrance_name(lane:int)->String:return "%d号入口"%(lane+1)
