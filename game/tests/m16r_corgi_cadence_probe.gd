extends "res://tests/m16r_corgi_combat_probe.gd"
## Real 20 Hz battle resolver. Playback grouping is NOT a window-speed test.
func cadence(group:int,boost:bool,branch:String)->Dictionary:
	var f:=field(branch,2)
	f.m.coordinates[f.twin.pad]=Vector2(-1000,-1000)
	var e:=foe(f,330)
	e.hp=9000;e.max_hp=9000;e.cooldown=5000
	f.b.spawn_cursor=f.m.wave_queue().size()
	f.g.cooldown=0
	if boost:
		f.g.buff_until=f.b.tick+1000
		f.g.buff_multiplier=.6
	var kind:String="m16_charge_wave" if branch==Codes.Bump else "m16_heavy_bash"
	var tick0:int=f.b.tick
	var strikes:Array=[]
	var earned:Array=[]
	var before_damage:int=e.hp
	var elapsed:=0
	var primary_sum:=0
	while elapsed<180:
		# Reproduce rendering frames advancing one, two or three model ticks,
		# using the real guardian cooldown, target selection, incoming queue,
		# healing, brace, shield expiry, attack resolver and wave progression.
		for i in mini(group,180-elapsed):
			var at:int=f.b.tick
			precondition(f.b.phase=="battle","isolated fight remains active")
			var before:int=e.hp
			var prior:int=seen(f,kind)
			f.c.tick()
			if before>e.hp:
				var exact:=0
				for h in f.m.events:
					if h.kind=="hit" and h.get("from",-1)==f.g.id and h.get("to",-1)==e.id:exact+=1
				check(exact==1,"one original attack transaction per tick")
				strikes.append(at-tick0)
				primary_sum+=before-e.hp
			if seen(f,kind)>prior:earned.append(at-tick0)
			elapsed+=1
	check(strikes.size()>=6 and earned.size()==floori(strikes.size()/3.0),"native attack cadence grants every third hit")
	for j in earned.size():check(earned[j]==strikes[j*3+2],"real release falls on third contact")
	check(primary_sum==before_damage-e.hp,"total HP loss reconciles across all ticks")
	return {"tick_span":180,"attack_ticks":strikes,"third_ticks":earned,"lost":primary_sum,"interval":f.m.effective_interval(f.g)}

func precondition(ok:bool,message:String)->void:
	if not ok:check(false,message)

func lethal_sequence()->void:
	for branch in [Codes.Bump,Codes.Cover]:
		var f:=field(branch,2)
		var rear:=foe(f,295)
		var kind:String="m16_charge_wave" if branch==Codes.Bump else "m16_heavy_bash"
		for n in 3:
			var e:=foe(f,330)
			e.hp=1
			var pre:int=seen(f,kind)
			check(shot(f,f.g,e,10)==1 and e.hp==0,"lethal contact limited to actual HP")
			check(seen(f,kind)-pre==int(n==2),"first+second kills prime; third kill releases on distinct target")
		check((rear.hp<200)==(branch==Codes.Bump),"third-contact lethal still propagates offensive wave only")
		if branch==Codes.Cover:check(f.g.shield_pools[Codes.Guard].amount==5,"third-contact lethal still grants defensive shield")

func withdraw_and_wave()->void:
	var f:=field(Codes.Bump,1)
	var a:=foe(f,330)
	f.b.spawn_cursor=f.m.wave_queue().size()
	shot(f,f.g,a);shot(f,f.g,a)
	check(f.m.route_runtime_view(f.g.id).get("m16_contacts",0)==2,"armed on real paid instance pre-boundary")
	# Another source removes final enemy. Do not let the corgi release or grant an artificial refund.
	f.c.apply_attack(f.c.action(9001,a.id,5000,"longneck","normal"),{})
	f.c.tick()
	check(f.b.wave==1 and f.b.phase in ["prep","reward"],"native finish-wave occurred")
	check(not f.m.route_runtime_view(f.g.id).has("m16_contacts"),"partial combo does not cross waves")
	for i in 4:
		if f.b.phase!="reward" or f.b.get("reward_queue",[]).is_empty():break
		var key:String=f.b.reward_queue[0].source
		if not f.m.decline_balance_reward(key):break
	if f.b.phase!="prep":
		check(false,"real prep for recall: "+f.b.phase);return
	var seat:int=f.g.pad
	var id:int=f.g.id
	var cash:int=f.b.food
	var refund:int=f.m.recall_refund(f.g)
	check(f.m.recall(id) and f.b.food==cash+refund,"withdraw refunds hire only, not evolution")
	check(f.m.place("bigmouth",seat),"new hire reuses freed legal cell")
	var replacement:Dictionary=f.b.guardians.back()
	check(replacement.id!=id and f.m.tier(replacement.id)==0 and f.m.route_for(replacement.id)==Codes.Bump,"replacement has shared free branch, not old upgrade or counter")
	check(f.m.start_wave(),"next wave opens")
	check(not f.m.route_runtime_view(replacement.id).has("m16_contacts"),"no paid charge inherited")

func run():
	var args=OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" or "--test-user" not in args or "--m16r-cadence" not in args or args.size()<3:quit(2);return
	var home=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k or (home!="" and p.get_base_dir()!=home):quit(2);return
		home=p.get_base_dir()
	Engine.set_meta("garden_guard_player",true)
	for branch in [Codes.Bump,Codes.Cover]:
		var baseline:Dictionary=cadence(1,false,branch)
		var fast:Dictionary=cadence(1,true,branch)
		check(fast.attack_ticks.size()>baseline.attack_ticks.size(),"speed buff genuinely produces more third contacts "+branch)
		for n in [2,3]:
			check(cadence(n,false,branch)==baseline,"group x%d identical native contact/HP log "%n+branch)
			check(cadence(n,true,branch)==fast,"group x%d with buff identical native contact/HP log "%n+branch)
		traces.append({"branch":branch,"normal":baseline,"speed_buff":fast})
	lethal_sequence()
	withdraw_and_wave()
	Engine.remove_meta("garden_guard_player")
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	if out==null:quit(3);return
	out.store_string(JSON.stringify({"schema":"m16r.corgi-cadence/1","assertions":assertions,"failures":failures,"traces":traces,"source":"controlled battle 180 actual ticks each; grouping models gameplay, not native frame pacing or human play"},"\t"));out.close()
	print("M16r cadence: ",assertions," assertions, failures=",failures)
	quit(int(not failures.is_empty()))
