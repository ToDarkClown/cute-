extends "res://tests/rework_t10_tiers_test.gd"
## Signed G125 actual session/combat/armor. Spawn positions, selected branch,
## diagnostic grain and HP/windups are controlled. Never count as a natural win.
const InputM=preload("res://tests/m67_input.gd")
const SessionM=preload("res://tests/m67_session.gd")
const Boundary=preload("res://tests/m45_qualification.gd")
class LaneBench extends SessionM:
	var coordinates:Dictionary={}
	func pad_position(index:int)->Vector2:
		if coordinates.has(index):return coordinates[index]
		return super.pad_position(index)
	func centerline(e:Dictionary)->Vector2:return Vector2(float(e.distance),56.0*int(e.lane))
	func enemy_position(e:Dictionary)->Vector2:return centerline(e)+e.get("m67_side",Vector2.ZERO)
var candidate:Dictionary={}
var report_path:String=""
func workspace_tmp()->String:
	return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp"

func setup_m8(rid:String,stage:int,boss_wave:=false)->Dictionary:
	var m=LaneBench.new()
	if not m.enable_trial_session() or not m.configure_m67(candidate,InputM.effective) or not m.apply_progress() or not m.start_mission(false,"G125"):
		check(false,"real signed M8 case load");return {}
	if not m.m8_enabled:check(false,"signed M8 skills required");return {}
	m.state.settings.tutorial=false
	var b:Dictionary=m.state.battle
	if boss_wave:Boundary.selected_wave_boundary(m,int(candidate.goal.special.boss_wave)-1)
	b.food=100
	var team:Array=teams[rid].duplicate()
	var members:Array=[]
	for actor:String in team:
		for i in m.m1_layout().pad_to_cell.size():
			if not m.placement_error(actor,i).is_empty() or not m.place(actor,i):continue
			var guard:Dictionary=b.guardians.back()
			members.append(guard)
			m.coordinates[i]=Vector2(330+(members.size()-1)*16,8)
			break
	if members.size()!=team.size():check(false,"legal deployment "+rid);return {}
	var g:Dictionary=members[0]
	if stage>=0:m.chosen_routes[g.actor]=rid
	var before:int=b.food
	for x in maxi(0,stage):
		var q:Array=m.quote(g.id)
		check(m.train(q) and not m.train(q),"single-use 4-grain ticket "+rid)
	check(before-b.food==4*maxi(0,stage) and m.tier(g.id)==maxi(0,stage),"real individual E"+str(stage)+" "+rid)
	if not m.start_wave():check(false,"real start "+rid+": "+m.last_error);return {}
	m.combat.rebuild_values()
	return {"m":m,"b":b,"c":m.combat,"g":g,"u":members}

func mature_case(f,stage:int)->void:
	var b:Dictionary=f.b
	var c=f.c
	var first=foe(f,355)
	var crowd:Array=[first,foe(f,345),foe(f,350),foe(f,349)]
	var newcomer=foe(f,480)
	var later=foe(f,500)
	var t:int=b.tick
	shot(f,f.g,first,5)
	if stage<0:
		check(c.zone_for(f.g,"mycelium").is_empty() and seen(f,"echo")==0,"unselected has no mat")
		return
	check(not c.zone_for(f.g,"mycelium").is_empty(),"selected mat installs actual slow footprint")
	b.tick=t+27;c.settle_throws({})
	check(seen(f,"echo")==0,"no early eruption")
	var hp:int=crowd[1].hp
	b.tick+=1;c.settle_throws({})
	if stage==0:
		check(crowd[1].hp==hp and seen(f,"echo")==0,"E0 only footprint, no eruption")
		return
	var hits:Array=f.m.route_events.filter(func(v):return v.kind=="echo")
	check(hits.size()==1 and hits[0].m8_victim_ids.size()==3 and hits[0].amount>0,"ripe t28 real HP on at most 3 without another shot")
	var hit_ids:Array=[] if hits.is_empty() else hits[0].m8_victim_ids
	newcomer.distance=350;later.distance=355
	b.tick=t+39;c.settle_throws({})
	check(seen(f,"echo")==1,"no premature second pulse")
	b.tick=t+40;c.settle_throws({})
	hits=f.m.route_events.filter(func(v):return v.kind=="echo")
	if stage==2:
		check(hits.size()==2 and hits[-1].m8_leg=="aftershock" and hits[-1].m8_victim_ids.size()==2 and hits[-1].m8_victim_ids.has(newcomer.id) and hits[-1].m8_victim_ids.has(later.id),"t40 E2 exactly two NEW victims; not same-standing fourth")
		if hits.size()==2:
			for id in hit_ids:check(id not in hits[1].m8_victim_ids,"unique per mature trap")
	else:check(hits.size()==1 and newcomer.hp==200 and later.hp==200,"E1 no second pulse")
	var count:int=seen(f,"echo")
	b.tick=t+90;shot(f,f.g,first,4)
	b.tick+=28;c.settle_throws({})
	check(seen(f,"echo")==count,"120t refractory after successful first pulse")
	b.tick=t+150;shot(f,f.g,first,4)
	b.tick+=28;c.settle_throws({})
	check(seen(f,"echo")==count+int(f.m.m8_mat_limit==2),"signed 1/2 success limit, independent of shots")
	b.tick=t+310;shot(f,f.g,first,4)
	b.tick+=28;c.settle_throws({})
	var primaries:Array=f.m.route_events.filter(func(v):return v.get("m8_leg")=="mature")
	check(primaries.size()==f.m.m8_mat_limit,"no third armed mat in this wave")

func snipe_case(f,stage:int)->void:
	var c=f.c;var g:Dictionary=f.g
	var ordinary=foe(f,370)
	c.spawn({"lane":0,"enemy":"shell_thrower","throw_damage":4})
	var shell:Dictionary=f.b.enemies.back()
	shell.distance=350;shell.hp=200;shell.max_hp=200
	var other=foe(f,340,"chestnut_slinger")
	other.ember_at=f.b.tick+20;other.ember_mark=g.id
	g.attack_count=0;c.choosing_attack=true
	f.b.focus_id=ordinary.id
	check(c.valid_enemies(g)[0].id==ordinary.id,"manual command precedes paid snipe")
	f.b.focus_id=-1
	if stage>=1:check(c.valid_enemies(g)[0].id==other.id,"next ordinary shot aims at live chestnut windup")
	c.choosing_attack=false
	shot(f,g,other,4,false)
	check((other.ember_at<0)==(stage>=1),"only paid interrupts next non-fourth shot, native chestnut cancel")
	shell.throw_at=f.b.tick+24
	shot(f,g,shell,4,false)
	check((shell.throw_at<0)==(stage==2),"second distinct shell cast E2 only")
	var cnt:int=seen(f,"interrupt")
	shell.throw_at=-2
	f.b.seed_projectiles=[{"from":shell.id,"to":g.id,"damage":4,"origin":[350,0],"land":f.b.tick+12}]
	shot(f,g,shell,4,true)
	check(f.b.seed_projectiles.size()==1 and seen(f,"interrupt")==cnt,"already-launched shot is not rewindable")

func ward_case()->void:
	var f:=setup_m8("longneck_pierce",2,true)
	if f.is_empty():return
	var b:Dictionary=f.b
	var bossq:Array=f.m.wave_queue().filter(func(ev):return ev.get("boss",false))
	if bossq.size()!=1:check(false,"real G125 authorized boss queue");return
	f.c.spawn(bossq[0])
	var boss:Dictionary=b.enemies.back()
	check(boss.has("boss") and boss.hp==boss.max_hp,"unmodified authored boss spawn")
	var rows:Array=[]
	for method:String in ["native","pierce","echo","fire_ground"]:
		var samples:Array=[]
		for n in 3:
			var ward:bool=n==1
			var raw:int=12 if n==2 else 16
			# Control only the defense window; enemy resist+normal resolver remain real.
			boss.boss.ward=b.tick+56 if ward else -1
			var before:int=boss.hp
			var dtype:String=f.c.values(f.g).damage_type
			if method=="native":
				var a:Dictionary=f.c.action(f.g.id,boss.id,raw,f.g.actor,"fixture",dtype)
				f.c.apply_attack(a,{})
			elif method=="fire_ground":
				# Use a genuine M8 cat budget and deliver through the same fire helper as a real tick.
				var cat=setup_m8("claude_fold",1,true)
				if cat.is_empty():return
				cat.c.spawn(bossq[0])
				var target:Dictionary=cat.b.enemies.back()
				target.boss.ward=cat.b.tick+56 if ward else -1
				var old:int=target.hp
				preload("res://tests/m8_fire_field.gd").deliver(cat.c,cat.g,target,{"budget":{}},raw,"fire_ground")
				samples.append(old-target.hp)
				continue
			else:f.c.extra(f.g,boss,raw,{},method)
			samples.append(before-boss.hp)
		rows.append({"attack":method,"raw":16,"off":samples[0],"on":samples[1],"unwarded_raw12":samples[2]})
		check(samples[0]>samples[1] and samples[1]>0 and samples[1]==samples[2],"exact one ward: 16 x .72 rounded to 12 before native armor "+method)
		if method in ["pierce","echo"]:check(samples[0]==rows[0].off and samples[1]==rows[0].on,"same type/resistance: exactly same reduction, not twice "+method)
	traces.append({"G125_actual_boss":boss.boss.id,"wave":b.wave+1,"ward_damage":rows})

func run():
	if DisplayServer.get_name()!="headless" or "--m8" not in OS.get_cmdline_user_args():quit(2);return
	candidate=InputM.read(self,"m8_attack_probe")
	if candidate.get("id")!="G125":quit(2);return
	for rid:String in ["deepseek_rebound","deepseek_pool","longneck_pierce","longneck_snipe","mushroom_burst","mushroom_mat"]:
		for stage in range(-1,3):
			var f:=setup_m8(rid,stage)
			if f.is_empty():continue
			var measure=0
			if rid=="mushroom_mat":mature_case(f,stage)
			elif rid=="longneck_snipe":snipe_case(f,stage)
			elif stage<0:
				# Native normal attack still works, but no automatic chosen-route reaction.
				var e=foe(f,350)
				var loss:int=shot(f,f.g,e,6,true)
				check(loss>0 and f.m.route_events.filter(func(v):return not str(v.route).is_empty()).is_empty(),"unselected baseline no branch "+rid)
			else:
				measure=metric(f,rid)
				if rid=="deepseek_pool":
					var z:Dictionary=f.c.zone_for(f.g,"tide")
					check(measure==[0,64,88][stage] and int(z.until)-int(f.b.tick)>=(24 if stage==2 else 16),"ball-mark real downstream relocation "+str(stage))
				if rid=="longneck_pierce" or rid=="deepseek_rebound" or rid=="mushroom_burst":
					check((measure>0)==(stage>0),"paid-only actual extra target HP "+rid+"/"+str(stage))
			traces.append({"route":rid,"stage":stage,"real_measure":measure,"events":f.m.route_events.duplicate(true),"receipts":f.c.m67_contribution_report()})
	ward_case()
	var sink:=FileAccess.open(report_path,FileAccess.WRITE)
	sink.store_string(JSON.stringify({"complete":true,"map":candidate.id,"effective_id":InputM.effective.effective_id,"mat_limit":InputM.effective.m8.mat_limit,"assertions":assertions,"failures":failures,"traces":traces,"scope":"controlled signed native M8 model; real purchases, damage, interruption and ward; diagnostic funds, target/spacing and timers; not a natural clear or independent QA"},"\t"))
	sink.close();quit(int(not failures.is_empty()))
