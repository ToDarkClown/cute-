extends RefCounted
const Catalog=preload("res://scripts/garden_guard/m14/resource_catalog.gd")
const Integers=preload("res://scripts/garden_guard/m14/generated/core/m45_catalog.gd")
const Model=preload("res://scripts/garden_guard/m14/economy_model.gd")
static var last_error:=""
static func deny(reason:String):
	last_error=reason
	return null
static func build(gid:String,persistent:Callable=Callable(),resuming:bool=false):
	var candidate:Dictionary=Integers.integers(Catalog.read_map(gid))
	if candidate.is_empty():return deny(Catalog.last_error)
	var packet:Dictionary=Integers.integers(Catalog.read_packet(gid))
	if packet.is_empty():return deny(Catalog.last_error)
	var model=preload("res://scripts/garden_guard/m19/honor_model.gd").new() if Engine.get_meta("garden_guard_player",false)==true else Model.new()
	if not model.enable_trial_session() or not model.configure_m67(candidate,packet):return deny("关卡初始化失败："+gid+" "+str(model.last_error))
	if not model.apply_progress():return deny("成长基础数据不完整："+gid)
	if persistent.is_valid() and not persistent.call(model,gid):return deny("无法还原本关进度："+gid)
	if not model.available_level(gid):return deny("本关尚未解锁："+gid)
	var prior_routes:Array=model.state.profile.route_history.duplicate() if resuming else []
	if not model.start_mission(false,gid) or not model.active() or not model.m1_active() or not model.m12_active():return deny("无法开始战役："+gid+" "+str(model.last_error))
	# Cold continuation reconstitutes the same preparation board. Do not count
	# that as another route visit if this board was already recorded. The next
	# recommended level after victory has a different recipe and must be recorded.
	# Restart/select remains a real new visit. Always keep the fresh mission ID.
	if resuming and not prior_routes.is_empty() and prior_routes.back()==model.state.battle.route.recipe_id:
		model.state.profile.route_history=prior_routes
	last_error=""
	return model
