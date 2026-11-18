extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
var assertions=0
var failures=[]
func check(ok: bool,message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var m=Model.new();var store=Store.new();var seen=[]
	check(m.campaign.levels.size()==100,"100 authored levels")
	for id in m.campaign.levels:
		var l=m.campaign.levels[id];var issue=m.Campaign.validate(l)
		check(issue.is_empty(),id+" "+issue)
		var key=JSON.stringify(l.recipe.variants[0].paths);check(not key in seen,"distinct geometry "+id);seen.append(key)
		if l.unlock_after!=null and not l.unlock_after in m.state.profile.cleared:m.state.profile.cleared.append(l.unlock_after);m.unlock_clear(l.unlock_after)
		check(m.start_mission(false,id),"start "+id)
		var b=m.state.battle
		check(store.valid(m.state),"valid prep "+id+" "+store.error)
		m.farm(0);check(m.place("bigmouth",0),"place "+id);check(m.start_wave(),"start wave "+id);m.tick()
		for lane in range(b.route.paths.size()):check(b.enemies.any(func(e):return e.lane==lane),"live entrance "+id+str(lane))
		check(store.valid(m.state),"valid active "+id+" "+store.error)
	var report={"assertions":assertions,"failures":failures}
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
