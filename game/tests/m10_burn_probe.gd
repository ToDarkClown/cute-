extends "res://tests/m9_ember_probe.gd"
## Additional visual-state tests against actual damage, not invented debuffs.
## All resource/position changes are explicit controlled inputs.
const Visual=preload("res://tests/m10_burn_state.gd")

func fixture_fire(route:String="claude_trap",tier:int=2,count:int=1)->Dictionary:
	var f:=stage("claude",route,tier,count)
	f.m.m9_enabled=true;f.m.m10_enabled=true
	f.viz=Visual.new()
	check(f.m.m10_active(),"M10 controlled visual arm is explicit")
	return f

func paint(f:Dictionary)->Dictionary:
	return f.viz.sync(f.m,Visual.collect_sources(f.m))

func mode(f:Dictionary,id:int)->String:
	return str(paint(f).get(id,{}).get("mode",""))

func log_frame(f:Dictionary,tag:String)->void:
	traces.append({"case":tag,"tick":int(f.b.tick),"rows":paint(f).duplicate(true),
		"enemies":f.b.enemies.map(func(e):return {"id":e.id,"hp":e.hp,"at":e.distance})})

func ground_cases()->void:
	var f:=fixture_fire("claude_fold")
	var main:=foe(f,360.);var side:=foe(f,315.);var back:=foe(f,274.)
	var wrong:=foe(f,360.,"slime",1)
	toss(f,f.g,main)
	advance(f,4)
	check(paint(f).is_empty(),"flight alone paints no body burn")
	advance(f,5)
	check(mode(f,main.id)=="burn" and main.hp<200 and mode(f,side.id)=="","real impact marks only the injured recipient, not every fire occupant")
	check(mode(f,wrong.id)=="","parallel road never receives the body mark")
	log_frame(f,"actual_impact_only")
	advance(f,15)
	check(mode(f,main.id)=="burn" and mode(f,side.id)=="burn" and side.hp<200 and back.hp==200,"first real field pulse marks its actual victims")
	check(paint(f)[side.id].pulse_tick==15 and paint(f)[side.id].pulse_leg=="fire_ground","spark exactly on real field injury")
	log_frame(f,"actual_ground_dot")
	side.distance=500.;advance(f,22)
	check(mode(f,side.id)=="" and paint(f)[main.id].pulse_tick<0,"real exit clears a normal field-body status after last pulse")
	side.distance=315.;advance(f,23)
	check(mode(f,side.id)=="burn","returning to the SAME live field reuses its injury proof")
	advance(f,25)
	check(back.hp<200 and mode(f,back.id)=="burn","second E2 field pulse adds a genuinely damaged rear target")
	advance(f,38)
	check(paint(f).is_empty(),"field expiry plus completed actual contact pulses clears all bodies")
	log_frame(f,"all_ground_done")
	var z:=fixture_fire("claude_fold",0);var healthy:=foe(z,360.)
	toss(z,z.g,healthy,0);advance(z,18)
	check(healthy.hp==200 and paint(z).is_empty(),"zero damage field/impact does not fabricate a body injury or spark")
	var old:=fixture_fire();old.m.m10_enabled=false
	var oldbody:=foe(old,360.);toss(old,old.g,oldbody);advance(old,15)
	check(oldbody.hp<200 and paint(old).is_empty(),"old M9 damage unchanged; M10 presentation not active")
	check(not old.m.route_events.any(func(ev):return ev.has("m10_fire_serial")),"M9 receipt schema unmodified")

func carrier_cases()->void:
	var f:=fixture_fire("claude_trap",1)
	var host:=foe(f,360.)
	toss(f,f.g,host);advance(f,5)
	check(mode(f,host.id)=="burn","new real carrier overlaps original ground, ordinary burn state")
	host.distance=480.;advance(f,9)
	check(mode(f,host.id)=="ember","actual departure with a live carrier reveals trailing ember")
	log_frame(f,"actual_departure")
	host.distance=360.;advance(f,12)
	check(mode(f,host.id)=="burn","return clears departure ember and restores ordinary fire")
	host.distance=480.;advance(f,16)
	check(mode(f,host.id)=="ember" and paint(f)[host.id].pulse_leg=="fire_ember","actual later exit and subsequent real carrier damage")
	advance(f,33);check(mode(f,host.id)=="ember","legitimate left state persists beyond field expiry if extra damage still pending")
	advance(f,35)
	check(mode(f,host.id)=="pulse" and paint(f)[host.id].pulse_leg=="fire_afterburn","afterburn only paints real committed spark once carrier ends")
	log_frame(f,"additional_true_damage")
	advance(f,42);check(paint(f).is_empty(),"finished carried damage plus spark lifetime leaves no stale overlay")
	var stay:=fixture_fire("claude_trap",1);var stationary:=foe(stay,360.)
	toss(stay,stay.g,stationary);advance(stay,28)
	check(mode(stay,stationary.id)=="burn","stationary actual injured host still on active ground")
	advance(stay,32)
	check(mode(stay,stationary.id)=="" and stationary.hp==194,"natural expiry does not create fake on-body ember")
	advance(stay,40)
	check(paint(stay).is_empty() and burns(stay,stationary.id).is_empty(),"old stationary t35 bonus and visual phantom both absent")
	log_frame(stay,"stationary_expiry")
	var replacement:=fixture_fire("claude_trap",1)
	var a:=foe(replacement,360.);var d:=foe(replacement,470.)
	toss(replacement,replacement.g,a);advance(replacement,9);paint(replacement)
	toss(replacement,replacement.g,d);advance(replacement,14)
	check(mode(replacement,a.id)=="burn" and mode(replacement,d.id)=="burn","same owner replacement leaves only the valid regular carry, never fake departure")
	advance(replacement,32)
	check(mode(replacement,a.id)=="" and burns(replacement,a.id).is_empty(),"old source serial expires cleanly after replacement")
	log_frame(replacement,"same_owner_replacement")
	var under:=fixture_fire("claude_trap",2)
	var victim:=foe(under,360.);toss(under,under.g,victim);advance(under,5);paint(under)
	victim.burrow_state="underground";advance(under,6)
	check(not paint(under).has(victim.id),"underground/untargetable body has no stale burn overlay")
	log_frame(under,"underground_clear")

func many_and_death()->void:
	var f:=fixture_fire("claude_trap",2,3);var host:=foe(f,360.)
	for g in f.u:toss(f,g,host)
	advance(f,5)
	check(paint(f).size()==1 and paint(f)[host.id].source_ids.size()==3,"three real direct hits/valid carries share one body row, no stacked visual entities")
	host.distance=480.;advance(f,16)
	check(paint(f).size()==1 and mode(f,host.id)=="ember","multiple real carried sources still one local body treatment")
	advance(f,40)
	check(burns(f,host.id).size()==2,"only two equal-source afterburn damage receipts; visual did not spend HP")
	check(mode(f,host.id)=="pulse" or mode(f,host.id)=="","no persisted body fire after all carry deadlines")
	log_frame(f,"three_sources_merge")
	var jump:=fixture_fire("claude_trap",2)
	var dead:=foe(jump,360.);var recipient:=foe(jump,407.);var wrong:=foe(jump,360.,"slime",1)
	toss(jump,jump.g,dead);advance(jump,5);paint(jump)
	jump.c.extra(jump.g,dead,999,{},"controlled_lethal");jump.c.departures();advance(jump,7)
	check(not paint(jump).has(dead.id),"confirmed dead host never retains its body")
	check(mode(jump,recipient.id)=="ember" and not paint(jump).has(wrong.id) and seen(jump,"ember_spread")==1,"legitimate same-road actual E2 transfer is distinct; no parallel jump")
	log_frame(jump,"real_transfer")
	advance(jump,17)
	check(recipient.hp<200 and paint(jump)[recipient.id].pulse_leg=="fire_spark","transfer recipient only sparks on actual received injury")
	advance(jump,36)
	check(not paint(jump).has(recipient.id) and seen(jump,"ember_spread")==1,"transferred carrier finishes without recursion or lingering overlay")
	var lost:=fixture_fire();var target:=foe(lost,360.)
	toss(lost,lost.g,target);advance(lost,5);paint(lost)
	lost.g.hp=0;lost.c.departures();advance(lost,14)
	check(not paint(lost).has(target.id),"fallen source clears fire and carried body state")
	for i in 12:foe(lost,lost.m.path_length(0)+5)
	lost.m.tick()
	check(lost.b.phase=="defeat" and lost.m.can_retry_wave(),"real old mission failure reaches retry")
	check(paint(lost).is_empty() and lost.m.retry_wave() and paint(lost).is_empty(),"failure/retry resets projection and every prior receipt")
	log_frame(lost,"wave_cleanup")

func run():
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args or "--m10" not in args or DisplayServer.get_name()!="headless":quit(2);return
	var base:=ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir().path_join("tmp").simplify_path().to_lower()+"/"
	if not str(args[0]).replace("\\","/").simplify_path().to_lower().begins_with(base+"checks/"):quit(2);return
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		if not OS.get_environment(key).replace("\\","/").simplify_path().to_lower().begins_with(base):quit(2);return
	ground_cases();carrier_cases();many_and_death()
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"scope":"M10 read-only visual projection on controlled real combat, not human review","assertions":assertions,"failures":failures,"traces":traces},"\t"))
	f.close();quit(int(not failures.is_empty()))

