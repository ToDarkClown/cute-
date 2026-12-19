extends "res://tests/s7_sluice_phase2_model.gd"
var growth_info:Dictionary={}
var current_source:=""
func stage(id:String, growth:String, scratch:bool):
	var m=Model.new()
	var pred:Array=m.campaign.predecessors(id)
	m.state.profile.cleared.assign(pred)
	m.install_campaign_recruits(m.state.profile)
	if not growth.is_empty():
		var info:Dictionary=Growth.install(m,growth,pred.size(),[])
		if not growth_info.has(id+"/"+growth):
			var totals:={}
			for key in m.Growth.items():
				var item:Dictionary=m.Growth.items()[key]
				var bound:int=item.levels.filter(func(r):return r.gate.is_empty() or r.gate in pred).size()
				if not totals.has(item.kind):totals[item.kind]={"bought":0,"available":0,"minimum_cost":0}
				totals[item.kind].available+=bound
				totals[item.kind].bought+=int(info.ranks.get(key,0))
				for i in bound:totals[item.kind].minimum_cost+=int(item.levels[i].cost)
			info["available_counts"]=totals;growth_info[id+"/"+growth]=info
	if scratch and draft.has(id):m.campaign.overrides[id]=m.normalize(draft[id])
	if not m.start_mission(false,id):ck(false,id+" entry "+m.last_error);return null
	if scratch and draft.has(id):m.state.battle.sluice_auto=2
	return m

func run_match(id:String, style:int, growth:String, scratch:bool, control:bool=false, blind:bool=false)->Dictionary:
	var m=stage(id,growth,scratch)
	if m==null:return {}
	var b:Dictionary=m.state.battle
	var plan:=prepare(m,b,style)
	if blind and Gate.automatic(b):
		var set_on_branch:Array=[]
		var points:=point_samples(m,b,0)
		for wish in plan:
			var r:float=m.stats(wish[0]).get("radius",80)
			if coverage(m.pad_position(wish[1]),points,r)>0.1:set_on_branch.append(wish)
		plan=set_on_branch
	var tool:= "grass_hedge" if style==0 else "bean_bomb"
	var tool_ready:bool=control and m.equip_tools([tool,""])
	var timeline:Array=[]
	var placed:Array=[]
	var peak:=0
	var hp_min:=int(b.hp)
	var ticks:=0
	var casts:=0
	var loss:=0
	var gone:={}
	var damage_taken:=0
	var start_hp:={}
	var prev_w:=int(b.wave)
	var ranged_attempts:=0
	var hit_transport:=0
	for iteration in 12500:
		if b.phase in ["victory","defeat"]:break
		if b.phase=="prep":
			if b.wave>prev_w:
				timeline.append({"wave":prev_w+1,"warehouse":int(b.hp),"lost_guards":loss,"cast":casts,"food":int(b.food)});prev_w=int(b.wave)
			for i in b.plots.size():
				if m.mature(i):m.farm(i)
				if b.plots[i]<0:m.farm(i)
			for p in plan:
				if m.GrainPads.blocked(b,p[1]) and not blind:m.GrainPads.buy(m,p[1])
				if m.place(p[0],p[1]):placed.append([int(b.wave)+1,p[0],p[1]])
			for g in b.guardians:start_hp[g.id]=int(g.hp)
			if not m.start_wave():break
		elif b.phase=="battle":
			if tool_ready and b.tick>130 and int(b.tick)%9==0 and b.food>=2:
				for e in b.enemies:
					if e.actor in ["shell_thrower","chestnut_slinger"] and e.hp>0 and m.targetable(e):
						var pt:Vector2=m.enemy_position(e)
						if m.use_tool(tool,pt,int(e.id)):
							casts+=1;break
			m.tick()
			ticks+=1;peak=maxi(peak,b.enemies.size());hp_min=mini(hp_min,int(b.hp))
			var present:={}
			for g in b.guardians:
				present[g.id]=true
				if g.hp>0 and start_hp.has(g.id):damage_taken+=maxi(0,int(start_hp[g.id])-int(g.hp))
				start_hp[g.id]=int(g.hp)
				if g.hp<=0 and not gone.has(g.id):gone[g.id]=true;loss+=1
			for g_id in start_hp:
				if not present.has(g_id) and not gone.has(g_id):gone[g_id]=true;loss+=1
			for sig in m.events:
				if sig.get("kind") in ["s5_throw_hit","ember_hit","s7_ember_hit"]:ranged_attempts+=1
		elif b.phase=="reward":
			if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
		else:break
	timeline.append({"wave":int(b.wave)+1,"warehouse":int(b.hp),"lost_guards":loss,"cast":casts,"food":int(b.food)})
	return {"growth":growth,"style":style,"control":control,"blind":blind,"phase":b.phase,"warehouse_hp":int(b.hp),"warehouse_min":hp_min,"ticks":ticks,"peak":peak,"guard_losses":loss,"guard_damage":damage_taken,"skill_uses":casts,"ranged_attempts":ranged_attempts,"deployed":placed,"wave":int(b.wave)+1,"timeline":timeline,"growtheffects":b.get("growth_effects",{}),"plan":plan}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size()<3:quit(2);return
	var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var mode:=str(args[2])
	if mode=="search":
		for key in ["baseline","wide-only","wide-escort-groups","wide-double-screen","wide-armor-press"]:
			draft={"G292":raw[key]} if raw.has(key) else {}
			var result:Array=[]
			for config in [["",0],["",1],["D",0],["D",1]]:
				result.append(run_match("G292",config[1],config[0],not draft.is_empty()))
				print(key," ",config," ",[result[-1].phase,result[-1].warehouse_hp,result[-1].guard_losses,result[-1].ticks])
			data[key]=result
	else:
		for key in raw:
			draft={"G292":raw[key]} if key!="baseline" else {}
			var result:Array=[]
			for config in [["C",0,false,false],["C",1,false,false],["E",0,false,false],["E",1,false,false],["E",0,false,true],["E",0,true,false],["E",1,true,false]]:
				result.append(run_match("G292",config[1],config[0],not draft.is_empty(),config[2],config[3]))
				print(key," ",config," ",[result[-1].phase,result[-1].warehouse_hp,result[-1].guard_losses,result[-1].ticks])
			data[key]={"sims":result,"flight":flight("G292",2) if not draft.is_empty() else {}}
		for id in ["G291","G293"]:
			data[id]=[run_match(id,0,"D",false),run_match(id,1,"D",false)]
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"cases":data,"growth":growth_info},"  "));f.close()
	quit(0 if failures.is_empty() else 1)
