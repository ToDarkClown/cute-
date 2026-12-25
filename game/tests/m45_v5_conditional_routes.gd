extends "res://tests/rework_t10_tiers_test.gd"
## Controlled resolver bench, same actual V5 model, route, purchase and effect code.
## Fake target positions/resources/damage thresholds are explicit: NEVER a natural clear.
const Q=preload("res://tests/m45_session.gd")
const InputQ=preload("res://tests/m45_input.gd")
const EffectiveQ=preload("res://tests/m45_effective.gd")
class QBench extends Q:
	var coordinates:Dictionary={}
	func pad_position(index:int)->Vector2:
		return coordinates[index] if coordinates.has(index) else super.pad_position(index)
	func enemy_position(e:Dictionary)->Vector2:
		return Vector2(float(e.get("distance",0)),56.0*int(e.get("lane",0)))
var current:Dictionary={}
var report_path:String
func workspace_tmp()->String:
	return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp"
func bench(id:String,n:int)->Dictionary:
	var m=QBench.new()
	var e=InputQ.effective
	m.range_mode=e.range_mode
	m.original_range=false
	if not m.enable_trial_session() or not m.configure_candidate(current,e):
		check(false,"Q model setup "+id);return {}
	var lid:String=m.m3_level_id()
	var prev:Array=m.campaign.predecessors(lid)
	for p in prev:m.state.profile.cleared.append(p);m.unlock_clear(p)
	Growth.install(m,"C",prev.size());m.state.settings.tutorial=false
	if not m.start_mission(false,lid) or not m.v5_growth_active():
		check(false,"real V5 Q active "+id);return {}
	var b:Dictionary=m.state.battle
	var members:Array=[]
	b.food=100
	for actor in teams[id]+[Book.ROUTES[id].actor]:
		for pad in m.m1_layout().pad_to_cell.size():
			if m.placement_error(actor,pad)!="" or not m.place(actor,pad):continue
			var g:Dictionary=b.guardians.back()
			m.coordinates[pad]=Vector2(330+members.size()*16,8)
			members.append(g);break
	if members.size()!=teams[id].size()+1:
		check(false,"legal placement Q "+id);return {}
	var twin:Dictionary=members.pop_back()
	m.coordinates[twin.pad]=Vector2(-1000,-1000)
	m.chosen_routes[Book.ROUTES[id].actor]=id
	var guard:Dictionary=members[0];var money:int=b.food
	for i in n:
		var ticket:Array=m.quote(guard.id)
		check(m.train(ticket) and not m.train(ticket),"real Q paid tier with single-use quote")
	check(m.tier(twin.id)==0 and m.tier(guard.id)==n and money-int(b.food)==4*n,"Q same type pays separately")
	if not m.start_wave():check(false,"start Q encounter");return {}
	m.combat.rebuild_values()
	return {"m":m,"b":b,"c":m.combat,"g":guard,"u":members,"twin":twin}
func run():
	if DisplayServer.get_name()!="headless" or "--m45-v5" not in OS.get_cmdline_user_args():quit(2);return
	current=InputQ.read(self,"m45_v5_conditional_routes")
	if current.is_empty():quit(2);return
	for route:String in ["healer_leaf","fog_runner","mushroom_mat","claude_fold","bell_duet","bell_watch"]:
		var stages:Array=[];var events:Array=[]
		for stage in 3:
			var f=bench(route,stage)
			if f.is_empty():continue
			stages.append(metric(f,route))
			events.append(f.m.route_events.filter(func(ev):return ev.kind not in ["train","learn_route"]).duplicate(true))
		check(stages.size()==3 and (stages==minima[route] if minima.has(route) else stages[2]>stages[1] and stages[1]>stages[0]),"real V5 controlled stage effect "+route+" actual="+str(stages))
		traces.append({"route":route,"effect_by_tier":stages,"actual_events_by_tier":events})
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"complete":true,"failures":failures,"assertions":assertions,"map":current.id,"effective_id":InputQ.effective.effective_id,"traces":traces,"scope":"Controlled native V5 runner; high diagnostic grain, chosen branch, straight-lane geometry and damage setups. NOT naturally drafted, NOT player victories or proof of tactical frequency."},"\t"));f.close()
	quit(int(not failures.is_empty()))
