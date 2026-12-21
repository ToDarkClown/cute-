extends "res://tests/t10_food_accounts_test.gd"
## For the 20 T9 single-free-pad box IDs (source: rework_applicability_test), verify an actual opening,
## the seat cost, one actual battlefield wave under realistic enemy contention, and returns to targeting.
const SITES=["G094/box","G098/box","G116/box","G123/box","G124/box","G138/box","G149/hay","G160/vault","G176/box","G191/hay","G203/hay","G207/box","G210/hay","G238/hay","G249/box","G251/box","G253/box","G264/hay","G269/box","G283/box"]
func single_site(key:String):
	var id=key.get_slice("/",0)
	var box=key.get_slice("/",1)
	var data=build(id,"base","A",false,false)
	if data==null:
		check(false,"single pad start "+id)
		return {}
	var m=data[0]
	var b=m.state.battle
	var best={}
	var pads=[]
	var blocked=0
	for i in m.map_data().pads.size():
		if m.GrainPads.blocked(b,i):
			blocked+=1
			continue
		for a in m.RouteUpgrades.RANGED:
			if not m.can_recruit(a) or not m.covers({"id":-1,"hp":1,"actor":a,"pad":i},box):continue
			if i not in pads:pads.append(i)
			var price=int(m.definition(a).cost)
			if best.is_empty() or price<best.price:best={"actor":a,"pad":i,"price":price}
	var row={"id":key,"free_pads":pads,"closed_total":blocked,"opening":b.food,"window_ticks":0,"blocked_ticks":0,"first_hit":-1,"last_hit":-1,"hits":0,"remaining":m.left[box],"starts_after_tick":0}
	check(pads.size()==1,"original single-free-pad input corroborated "+key)
	if best.is_empty():return row
	var pre=int(b.food)
	var ok:bool=m.place(best.actor,best.pad)
	row.deployment=best
	row.spent=pre-int(b.food)
	row.placement_ok=ok
	if not ok:return row
	check(row.spent==best.price,"actual charge at free site")
	var planted=0
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]==-1:m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
	var recruit_bill={"recruit":0}
	for a in ["bigmouth","healer"]:recruit_real(m,a,recruit_bill)
	if not m.start_wave():check(false,"launch site wave");return row
	row.command=m.command_box(b.id,b.wave,box)
	var source:int=b.guardians[0].id
	var elapsed:=0
	while b.phase=="battle" and elapsed<5000:
		var prior=int(m.left[box]);var was_active=m.order==box
		m.tick()
		if was_active:row.window_ticks+=1
		if was_active and m.busy.get(source,false):row.blocked_ticks+=1
		if m.left[box]<prior:
			row.hits+=prior-int(m.left[box])
			if row.first_hit<0:row.first_hit=elapsed
			row.last_hit=elapsed
		elapsed+=1
	row.wave_ticks=elapsed
	row.end_phase=b.phase
	row.remaining=m.left[box]
	row.end_goal=objective(b)
	check(elapsed<5000 and (not row.command or row.remaining==m.LIFE[box]-row.hits),"measured one wave whole, no fake rewards")
	return row

func run():
	var args=OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" not in args or "--rework" not in args:quit(2);return
	for key in SITES:traces.append(single_site(key))
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"method":"one real opening wave per original narrow site, zero purchased growth; cheapest legit ranged recruit at original free pad, no forced extension or extra food; remaining HP not a level clear","failures":failures,"assertions":assertions,"sites":traces},"  "))
	f.close()
	quit(int(not failures.is_empty()))
