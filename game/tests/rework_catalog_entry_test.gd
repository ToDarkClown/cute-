extends SceneTree
## Enumerate actual runtime entry and point placement, not 300 simulated victories.
const Session=preload("res://tests/rework_trial_session.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var args=OS.get_cmdline_user_args()
	var m=Session.new()
	if args.is_empty() or not m.enable_trial_session():quit(2);return
	var rows:=[]
	var failures:=[]
	var unavailable:=[]
	var geometry_off:=[]
	var scopes:={}
	for id in m.campaign.ids():
		var started:bool=m.start_mission(false,id)
		if not started or not m.active():
			failures.append([id,m.last_error,m.session_error])
			continue
		var b=m.state.battle
		var capacity:int=m.capacity()
		var remote:bool=m.RouteUpgrades.RANGED.any(func(actor):return m.can_recruit(actor))
		var reason:="可选寻宝" if m.hunt_active() else ("尚未开放远程" if not remote else "不足三个安全点")
		if not remote:unavailable.append(id)
		elif not m.hunt_active():geometry_off.append(id)
		var sites:={}
		for key in m.points:
			var p:Vector2=m.points[key]
			sites[key]=[p.x,p.y]
		if m.hunt_active() and m.points.size()!=3:failures.append([id,"not 3 active points"])
		if id in ["G001","G002"] and not m.available_routes().is_empty():failures.append([id,"tutorial unexpectedly offers route"])
		rows.append({"id":id,"capacity":capacity,"goal":b.goal.kind,"waves":m.level().waves.size(),"routes":b.route.paths.size(),"treasure":reason,"sites":sites,"whole_battle_verified_here":false})
		scopes[capacity]=int(scopes.get(capacity,0))+1
		# Simulated unlock prerequisites only, no wallet income, wins or assertions about balance.
		m.state.profile.cleared.append(id)
		m.unlock_clear(id)
	if rows.size()!=300:failures.append(["catalog",rows.size(),300])
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"failures":failures,"entry_only":rows.size(),"scopes":scopes,"no_remote":unavailable,"insufficient_geometry":geometry_off,"rows":rows},"\t"))
	f.close();quit(0 if failures.is_empty() else 1)

