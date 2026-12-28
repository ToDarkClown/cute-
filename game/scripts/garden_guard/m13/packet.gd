extends RefCounted
## Candidate model factory; transport receives verified map + effective snapshot.
## No A/C/D policy, simulated command queue, QA observer or filesystem save path here.
const Model = preload("res://scripts/garden_guard/m13/generated/session.gd")
const Carry = preload("res://scripts/garden_guard/m13/carry.gd")
const Effective = preload("res://scripts/garden_guard/m13/generated/core/m45_effective.gd")

static func model(c:Dictionary, packet:Dictionary):
	if not "--m13" in OS.get_cmdline_user_args() or c.is_empty() or packet.get("m67",{}).get("identity","")!=c.get("id"):return null
	var m=Model.new()
	if not m.enable_trial_session():push_warning("M13 enable_trial_session failed");return null
	if not m.configure_m67(c,packet):push_warning("M13 configure_m67 failed: "+str(m.last_error));return null
	if not m.apply_progress():push_warning("M13 apply_progress failed: "+str(m.last_error));return null
	if not Carry.restore_context(m,packet.m67.get("progress")):push_warning("M13 context failed");return null
	if not m.start_mission(false,c.id) or not m.active() or not m.m1_active() or not m.m12_active():push_warning("M13 start failed: "+str(m.last_error));return null
	var actual:Dictionary={}
	var compare:Dictionary=packet.duplicate(true)
	for actor:String in Effective.policy().actors:
		var plain:Dictionary=m.guardian_stats({"actor":actor,"id":-1,"pad":-999})
		var hi:=int(m.state.battle.route.get("highground_pad",-1))
		var high:Dictionary=m.guardian_stats({"actor":actor,"id":-1,"pad":hi}) if hi>=0 else plain
		var source:Dictionary=m.Balance.stats(m,actor)
		var expected:=Effective.radius_for(actor,float(source.radius),"trial_60")
		var bonus:=32 if hi>=0 and actor in ["longneck","mushroom","deepseek","claude"] and "highground" in m.level().enabled_terrain else 0
		if plain.radius!=expected or high.radius!=expected+bonus or int(packet.native.actors[actor].cost)!=int(m.definition(actor).cost) or bool(packet.native.actors[actor].unlocked)!=m.can_recruit(actor):push_warning("M13 actor mismatch "+actor+" "+str([plain,high,expected,bonus,packet.native.actors[actor],m.can_recruit(actor)]));return null
		actual[actor]={"radius":plain.radius,"high_radius":high.radius,"cost":m.definition(actor).cost,"unlocked":m.can_recruit(actor),"damage":plain.damage,"hp":plain.hp}
		compare.native.actors[actor].radius=plain.radius
		compare.native.actors[actor].high_radius=high.radius
	m.m67_actual_actors=actual
	var problem:String=Effective.mismatch(m,compare)
	if not problem.is_empty():push_warning("M13 native effective: "+problem);return null
	return m
