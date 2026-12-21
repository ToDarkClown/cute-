extends "res://tests/t10_r2_economy_test.gd"
## Follow-up only. G278 companion sample survives both installments; G134 uses a naturally spread team.
func goal_contract()->Dictionary:
	rflags={"food":true};fix="";use_species=""
	var m=build("G134","base","C",true,true)[0]
	var b:Dictionary=m.state.battle
	# No extended sample has a harvest goal. This is an explicitly synthetic
	# terminal boundary (not a claimed G134 clear). Native farm/settle/archive still execute.
	var i:int=b.plots.find_custom(func(v):return v>=0)
	check(i>=0 and m.mature(i),"sample has its normal ripe opening plot")
	b.phase="goal";b.wave=m.level().waves.size();b.harvest_count=1
	b.goal.kind="harvest";b.goal_deferred=true
	var old:int=b.food
	var expected:int=m.plot_harvest_food(i)
	var msg:String=m.farm(i)
	check(b.phase=="victory" and m.archive_food.size()==1,"real terminal snapshot fired once")
	check(b.food==old+expected and m.archive_food[0]==b.food,"posted/archived harvest == actual preview")
	return {"synthetic_boundary":true,"before":old,"preview":expected,"after":b.food,"archived_food":m.archive_food,"message":msg,"phase":b.phase}
func run():
	var args=OS.get_cmdline_user_args()
	if not ("--test-user" in args and "--preview" in args and "--rework" in args):quit(2);return
	fixed_id="G278";var groups:={}
	for arm in ["sparse","ordinary","shell","ember","diet"]:
		var row=fixed_replay(arm);groups[arm]=row
		if arm=="sparse":continue
		var reference="sparse" if arm=="ordinary" else "ordinary"
		var ref:Dictionary=groups[reference]
		var n:int=mini(row.actions.size(),ref.actions.size())
		check(row.actions.slice(0,n)==ref.actions.slice(0,n) and row.seed==ref.seed and row.route==ref.route,"matched through latest common stage "+arm)
		var changed:=0
		for w in manifests[reference].size():
			var d:=delta(manifests[reference][w],manifests[arm][w])
			check(d[0].is_empty(),"all other actors, times, lanes retained")
			for e in d[1]:
				check(e[0] in ["slime","armadillo"] if arm=="ordinary" else e[0]==("shell_thrower" if arm=="shell" else "chestnut_slinger"),"only source changed")
				changed+=1
		check(changed==0 if arm=="diet" else changed>0,"non-empty distinct factor")
	for hunt in ["none","near","all"]:natural("G134","spread","replace",hunt,true)
	var boundary:=goal_contract()
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"checked_crop_quotes":all_quotations,"goal_boundary":boundary,"fixed":groups,"natural":rows,"manifest":manifests},"  "));f.close()
	quit(int(not failures.is_empty()))

