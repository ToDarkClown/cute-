extends "res://tests/s7_campaign_curve_audit.gd"
## Sensitivity comparison, NOT part of the two optimized policies. Uses only public actions.
## First deployment coordinates are actor-wise median logical cells across C0 G004..G069,
## using each actor's first placement in each level, with no knowledge of today's target stage.
const HABIT:Dictionary={"bigmouth":Vector2(12,3),"longneck":Vector2(8,3.5),"healer":Vector2(9,2),"fog":Vector2(10,3),"mushroom":Vector2(9,3),"deepseek":Vector2(6,4),"claude":Vector2(5,2)}
func policy_roster(m:RefCounted,_id:String,_policy:String)->Array:
	return ["bigmouth","healer","longneck","mushroom","bigmouth","fog","longneck","deepseek","claude"].filter(m.can_recruit)
func setup_guards(m:RefCounted,roster:Array,policy:String,history:Array,support:bool)->void:
	var b:Dictionary=m.state.battle
	if b.wave>0:
		super.setup_guards(m,roster,policy,history,support)
		return
	var cells:Array=m.level().recipe.pad_cells
	var roads:=road_samples(m)
	for ix in range(mini(m.team_cap(),roster.size())):
		var actor:String=roster[ix]
		if b.guardians.size()>=m.team_cap():break
		# Do not subtract or inject grain: simply elect to keep enough to use a skill
		# after buying the core. If the next type cannot be afforded, try a cheaper one.
		var reserve:int=m.ACTIVE_SKILL_FOOD_COST if b.guardians.size()>=2 else 0
		if b.food < reserve+int(m.stats(actor).cost):continue
		var aim:Vector2=HABIT[actor]
		if ix>=4 and actor in ["bigmouth","longneck"]:aim+=Vector2(-1,2)
		var opts:=coverage_scores(m,actor,roads)
		var best:float=0.0
		for c in opts:best=maxf(best,float(c.value))
		var choices:Array=[]
		for c in opts:
			# A knowledgeable casual player does not put a damaging guard in an empty corner:
			# if the remembered spot is on the wrong map, use the nearest workable pad.
			if best>0 and c.value < best*.33:continue
			var cell:Array=cells[int(c.pad)];var delta:=Vector2(cell[0],cell[1]).distance_squared_to(aim)
			choices.append({"pad":int(c.pad),"dist":delta,"value":float(c.value)})
		choices.sort_custom(func(a,c):
			if a.dist!=c.dist:return a.dist<c.dist
			if a.value!=c.value:return a.value>c.value
			return a.pad<c.pad)
		for c in choices:
			var before:int=b.food
			if m.place(actor,c.pad):
				var g:Dictionary=b.guardians.back()
				log_action(b,history,"place",{"id":g.id,"actor":actor,"pad":c.pad,"habit":true},before)
				break
func audit(id:String,profile:String,variant:int)->Dictionary:
	var r:=super.audit(id,profile,variant)
	r["habitual_comparator"]={"training":"first used position per actor, per map across G004-069 C0","fixed_core":["bigmouth","healer","longneck"],"reserve_after_two":2,"never_deducted":true,"adapt_from_wave":2,"not_population_or_original_four_runs":true}
	r["policy"]="habitual_core_then_adapt"
	return r
