extends "res://tests/m8_attack_probe.gd"
## Paid contribution diagnostics use the signed G125 isolated real resolver.
## Forced rivals, coordinates, draft and starting food are controlled, not a win.
func q(f:Dictionary,what:String,req:int,proof:String="realized")->float:
	var out:=0.
	for v:Dictionary in f.c.m67_contribution_report().get("effects",{}).values():
		if v.effect==what and int(v.required_tier)==req and v.proof==proof:out+=float(v.quantity)
	return out

func save_case(f:Dictionary,id:String)->void:
	var report:Dictionary=f.c.m67_contribution_report()
	check(report.get("violations",[]).is_empty(),"no illegal paid-stage receipt "+id)
	traces.append({"case":id,"effects":report.get("effects",{}),"actual_witnesses":report.get("witnesses",{})})

func field_ticks(f:Dictionary,to:int)->void:
	while int(f.b.tick)<to:
		f.b.tick+=1;f.c.fog_fields()

func leaf(stage:int)->void:
	var f:=setup_m8("healer_leaf",stage)
	if f.is_empty():return
	var who:Dictionary=f.u[1]
	var t:int=f.b.tick
	for j in 40:f.c.guardians([],[]);f.b.tick+=1
	check(bool(f.c.rt(f.g).get("leaf",false)),"leaf armed through real full ally")
	var hp:int=f.m.stats(who.actor).hp
	who.hp=ceili(hp*.35)+1
	damage(f,who,1)
	check(q(f,"leaf_shield_absorbed",1)==0,"healthy/light damage does not count grant or HP as paid shield")
	who.hp=ceili(hp*.35)+1
	damage(f,who,18)
	var result:=q(f,"leaf_shield_absorbed",1)
	check(result==([0,4,6][stage] if f.m.m12_active() else 0),"only actual own shield spent (no fabricated survival) E%d"%stage)
	var r:Dictionary=f.c.rt(f.g)
	r.leaf=false
	f.c.grant_shield(who,4,"basket")
	damage(f,who,1)
	check(q(f,"leaf_shield_absorbed",1)==result,"other-source shield absorption not claimed")
	if stage==2:
		f.b.tick+=120;f.c.expire_shield(who)
		for j in 2:
			who.hp=3
			f.c.settle_heals([{"from":f.g.id,"to":who.id,"amount":2,"snail":false}])
		who.hp=5
		damage(f,who,6)
		check((q(f,"leaf_rescue_heal",2)>0)==f.m.m12_active(),"E2 second rescue reports only actual healed HP")
	check(f.b.tick>=t,"real clock not reset")
	save_case(f,"leaf/E%d"%stage)

func pool_case()->void:
	var f:=setup_m8("deepseek_pool",1)
	if f.is_empty():return
	var e:=foe(f,355)
	f.c.tidal(f.g)
	var z:Dictionary=f.c.zone_for(f.g,"tide")
	if z.is_empty():check(false,"real pool cast required");return
	f.b.tick+=1;f.c.move_enemies()
	e.distance=450.
	f.b.tick+=1;f.c.move_enemies()
	check(q(f,"tidal_relocation",1,"state_grant")>0 and q(f,"tidal_relocated_step",1)==0,"actual relocation is not yet observed slow")
	f.b.tick+=1
	var before:float=e.distance
	f.c.move_enemies()
	var step:float=e.distance-before
	check(step>0. and is_equal_approx(float(e.slow),.3),"native movement in relocated court")
	var paid:=q(f,"tidal_relocated_step",1)
	var expected:=step*(1./.7-1.)
	check(absf(paid-(expected if f.m.m12_active() else 0.))<.002,"positive isolated net, not pool relocation distance")
	e.trap_until=f.b.tick+10;e.trap_slow=.4
	f.b.tick+=1;f.c.move_enemies()
	check(q(f,"tidal_relocated_step",1)==paid,"stronger slow receives no false pool attribution")
	save_case(f,"relocated_pool")

func fire_case(ember:bool)->void:
	var route_id:="claude_trap" if ember else "claude_fold"
	var f:=setup_m8(route_id,2)
	if f.is_empty():return
	var primary:=foe(f,360);var extra:=foe(f,300)
	shot(f,f.g,primary,12)
	field_ticks(f,5)
	check(primary.hp<200 and extra.hp==200,"only native target hit at landing "+route_id)
	if ember:primary.distance=460.
	field_ticks(f,35)
	check(q(f,"fire_tick",0)>0,"base burn actually hit "+route_id)
	if f.m.m12_active():
		check(q(f,"fire_tick",1)>0,"additional real burn kept separate from base "+route_id)
		var native_delta:int=400-int(extra.hp)-int(primary.hp)
		check(absf(native_delta-q(f,"fire_tick",0)-q(f,"fire_tick",1)-q(f,"fire_tick",2)-q(f,"fire_impact",0))<.001,"no HP double counted "+route_id)
	save_case(f,route_id)

func mist(chase:bool)->void:
	var rid:="fog_runner" if chase else "fog_corridor"
	var f:=setup_m8(rid,1)
	if f.is_empty():return
	var e:=foe(f,360)
	f.g.skill_in=0;f.c.fog_fields();field_ticks(f,10)
	check(seen(f,"rain_start")==1,"verified native cloud landed "+rid)
	f.c.move_enemies()
	var edge:=foe(f,290)
	if chase:e.target=f.g.id
	field_ticks(f,11);f.c.move_enemies()
	if f.m.m12_active():
		check(q(f,"rain_net_step",0)>0 and q(f,"rain_net_step",1)>0,"eligible extra rain real net px distinct from baseline "+rid)
		check(float(edge.slow)>=.399,"not merely marked: resolver applied it "+rid)
	save_case(f,rid)

func duet()->void:
	var f:=setup_m8("bell_duet",1)
	if f.is_empty():return
	var e:=foe(f,365)
	f.c.bells()
	var a:Dictionary=f.u[1];var d:Dictionary=f.u[2]
	a.cooldown=100;d.cooldown=100
	shot(f,a,e);shot(f,a,e)
	check(q(f,"duet_advance",1)==0,"one participant cannot complete duet")
	shot(f,d,e)
	check(q(f,"duet_advance",1)>0 and q(f,"actual_action_after_advance",1)==0,"cooldown improved not evidence of return hit")
	f.b.tick+=1;shot(f,a,e)
	check(q(f,"actual_action_after_advance",1)==1,"one confirmed ally action after advance")
	save_case(f,"bell_duet")

func run()->void:
	if DisplayServer.get_name()!="headless" or "--m11" not in OS.get_cmdline_user_args():quit(2);return
	candidate=InputM.read(self,"m12_benefit_probe")
	if candidate.get("id")!="G125":quit(2);return
	for n in 3:leaf(n)
	pool_case();fire_case(false);fire_case(true);mist(false);mist(true);duet()
	var out:=FileAccess.open(report_path,FileAccess.WRITE)
	if out==null:quit(2);return
	out.store_string(JSON.stringify({"complete":true,"map":candidate.id,"effective_id":InputM.effective.effective_id,"assertions":assertions,"failures":failures,"traces":traces,"scope":"Controlled native signed G125, actual effect & payment; not a natural victory or human test."},"\t"))
	out.close();quit(int(not failures.is_empty()))
