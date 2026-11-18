extends "res://scripts/garden_guard/s3_frozen/model.gd"
## S4 transactions and 20Hz loop. Frozen scenes keep their original rules.
const CampGoals = preload("res://scripts/garden_guard/s4_frozen/camp_goals.gd")
const Combat = preload("res://scripts/garden_guard/s4_frozen/s4_combat.gd")
var rules: Dictionary
var s3_data: Dictionary
var camp_goals: RefCounted
var combat: RefCounted
var last_error = ""

func _init() -> void:
	s3_data=normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/s3_frozen/content.json")))
	data=normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/s4_frozen/content.json")))
	rules=normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/s4_frozen/s4_rules.json")))
	camp_goals=CampGoals.new(self);combat=Combat.new(self);state=fresh()

func fresh() -> Dictionary:
	var s=super.fresh()
	s.schema_version=4;s.content_version="GG1.2.0-s4"
	s.settings.main_speed_index=0;s.settings.tutorial=true;s.settings.seen_enemies=[]
	s.profile.talent_owned=["first_shield","first_harvest","refund"];s.profile.talent_equipped=[]
	s.profile.point_events=[];s.profile.talent_points=0;s.profile.modifier_marks=[];s.profile.presets=[{},{},{}];s.profile.reports=[]
	CampGoals.install(s)
	return s

func is_s4() -> bool:return state.battle.get("ruleset","S4")=="S4"
func is_s3() -> bool:return state.battle.get("ruleset","S4") in ["S3","S4"]
func active_data() -> Dictionary:return data if is_s4() else s3_data if is_s3() else old_data
func level(id: String = "") -> Dictionary:return lookup(data.levels,id) if not id.is_empty() else lookup(active_data().levels,state.battle.get("level","L01"))
func map_data() -> Dictionary:return lookup(active_data().maps,state.battle.get("map","M01"))
func definition(actor: String, guardian: bool = true) -> Dictionary:return lookup(active_data().guardians if guardian else active_data().enemies,actor)

func migrate(old: Dictionary) -> Dictionary:
	var s=super.migrate(old) if old.schema_version<3 else normalize(old.duplicate(true))
	if s.schema_version==3:
		s.schema_version=4;s.content_version="GG1.2.0-s4"
		s.settings.main_speed_index=0;s.settings.tutorial=true;s.settings.seen_enemies=[]
		for k in ["talent_owned","talent_equipped","point_events","talent_points","modifier_marks","presets","reports"]:s.profile[k]=fresh().profile[k]
		CampGoals.install(s)
	var previous=state;state=s;grant_s3();grant_points();state=previous
	return s

func grant_points() -> void:
	for id in rules.talent_system.point_sources:
		var event="talent_point_"+id
		if id in state.profile.cleared and not event in state.profile.point_events:state.profile.point_events.append(event);state.profile.talent_points+=1

func unlock_clear(id: String) -> void:
	super.unlock_clear(id)
	if state.schema_version==4:grant_s3();grant_points()

func unlock_talent(id: String) -> bool:
	var t=lookup(rules.talents,id);var p=state.profile
	if t.is_empty() or id in p.talent_owned or p.talent_points<t.cost or (t.parent!=null and not t.parent in p.talent_owned):return false
	p.talent_points-=t.cost;p.talent_owned.append(id);return true

func respec_talents() -> void:
	var p=state.profile;p.talent_owned=rules.talent_system.starter_ids.duplicate();p.talent_points=p.point_events.size()
	p.talent_equipped=p.talent_equipped.filter(func(id):return id in p.talent_owned)
	if is_s4() and not state.battle.is_empty() and not state.battle.started:state.battle.talents=p.talent_equipped.duplicate()

func equip_talent(id: String) -> bool:
	var p=state.profile
	if not id in p.talent_owned:return false
	if not state.battle.is_empty() and state.battle.get("started",false) and state.battle.phase not in ["victory","defeat"]:last_error="本场装备已锁定，下次出征可重配";return false
	if id in p.talent_equipped:p.talent_equipped.erase(id)
	elif p.talent_equipped.size()<2:p.talent_equipped.append(id)
	else:last_error="最多装备两项，请先卸下一项";return false
	if is_s4() and not state.battle.is_empty() and not state.battle.started:state.battle.talents=p.talent_equipped.duplicate()
	return true

func talent(id: String) -> bool:return is_s4() and id in state.battle.get("talents",[])

func start_mission(assist: bool = false, level_id: String = "L01", modifier: String = "", elite: bool = false, retry: bool = false) -> bool:
	if not modifier.is_empty() and (not level_id in state.profile.cleared or lookup(rules.modifiers,modifier).is_empty()):return false
	if elite and (not "L03" in state.profile.cleared or level_id in ["L01","L02"]):return false
	var previous=state.battle.duplicate(true)
	if not super.start_mission(assist,level_id):return false
	var b=state.battle;b.ruleset="S4";b.balance_revision="S4-1";b.modifier=modifier;b.elite=elite;b.elite_killed=false;b.retry=retry
	if retry and previous.get("level")==level_id:b.seed=previous.seed
	b.started=false;b.talents=state.profile.talent_equipped.duplicate();b.form="";b.reward_queue=[];b.reward_kind="";b.after_rewards="prep"
	b.commands_left=3 if talent("extra_command") else 2;b.focus_id=-1;b.focus_until=0;b.pending=[];b.followups=[];b.zones=[]
	b.talent_used={};b.harvest_history={};b.ghosts=[];b.preset_slot=-1
	b.objective={"active":level_id in rules.seedling_system.missions,"hp":3,"done":false}
	b.report={"mission":b.id,"level":level_id,"seed":b.seed,"retry":retry,"modifier":modifier,"elite":elite,"damage":0,"heal":0,"snail_heal":0,"shield_granted":0,"shield_absorbed":0,"buffed_attacks":0,"buff_coverage":[],"slow_targets":[],"leaks":[],"commands":[],"waves":[],"actors":{}}
	if modifier=="lean":b.food-=1
	if modifier=="rich":b.food+=2
	return true

func wave_queue() -> Array:
	var b=state.battle
	if b.wave>=level().waves.size():return []
	var queue=level().waves[int(b.wave)].spawns.duplicate(true)
	if not is_s4():return queue
	if b.modifier=="dual":
		var first={}
		for s in queue:
			if not first.has(s.lane):first[s.lane]=s.at_tick
		for s in queue:s.at_tick-=first[s.lane]
	if b.modifier=="rich":
		var end=0
		for s in queue:end=maxi(end,s.at_tick)
		queue.append({"enemy":"slime","lane":0,"at_tick":end+40});queue.append({"enemy":"slime","lane":1,"at_tick":end+80})
	if b.elite and b.wave==1:
		var end=0
		for s in queue:end=maxi(end,s.at_tick)
		queue.append({"enemy":"armadillo","lane":0,"at_tick":end+40,"elite":true})
	for i in range(queue.size()):queue[i].order=i
	queue.sort_custom(func(a,c):return a.at_tick<c.at_tick if a.at_tick!=c.at_tick else a.order<c.order)
	return queue

func stats(actor: String) -> Dictionary:
	if not is_s4():return super.stats(actor)
	var d=definition(actor).duplicate(true);var form=state.battle.get("form","");var multiplier=1.0
	if actor=="bigmouth" and form.begins_with("bigmouth_"):
		d.damage-=1
		if form=="bigmouth_bastion":d.block+=1
	if actor=="mushroom" and form=="mushroom_mycelium":d.damage=3
	if actor=="bell" and form=="bell_resonance":d.interval_multiplier=.7;d.buff_ticks=40;d.max_targets=2
	for id in state.battle.get("upgrades",[]):
		var u=lookup(data.upgrades,id)
		if u.is_empty() or u.target!=actor:continue
		if u.stat=="cooldown_multiplier":multiplier*=u.amount
		else:d[u.stat]=d.get(u.stat,0)+u.amount
	if d.has("interval_ticks"):d.interval_ticks=maxi(1,int(round(d.interval_ticks*multiplier)))
	if d.has("block"):d.block=mini(2,d.block)
	if d.has("slow"):d.slow=minf(.5,d.slow)
	return d

func effective_interval(g: Dictionary) -> int:
	if not is_s4():return super.effective_interval(g)
	return maxi(1,int(round(stats(g.actor).interval_ticks*(g.buff_multiplier if g.buff_until>state.battle.tick else 1.0))))

func place(actor: String, pad: int, moving_id: int = -1) -> bool:
	if not super.place(actor,pad,moving_id):return false
	if is_s4():
		for g in state.battle.guardians:
			if not g.has("shield"):g.shield=0;g.counter_until=0
	return true

func farm(index: int, clear: bool = false, crop_id: String = "daikon") -> String:
	if not is_s4():return super.farm(index,clear,crop_id)
	var b=state.battle
	if b.phase!="prep" or index<0 or index>=b.plots.size():return "先完成这一波守护"
	var was=b.plots[index];var old_crop=b.plot_crops[index];var harvest=mature(index);var food=b.food
	var result=super.farm(index,clear,crop_id)
	if was==-1 and b.plots[index]==0 and talent("early_sprout") and not b.talent_used.has("early_sprout"):b.plots[index]+=1;b.talent_used.early_sprout=true;result+=" · 早醒幼芽 +1成长"
	if harvest and b.plots[index]==-1:
		if talent("first_harvest") and not b.talent_used.has("first_harvest"):b.food+=1;b.talent_used.first_harvest=true
		if talent("rotation") and b.harvest_history.has(str(index)) and b.harvest_history[str(index)]!=old_crop:b.food+=1
		b.harvest_history[str(index)]=old_crop;result="+%d 筹备粮" % (b.food-food)
	return result

func equip_facility(slot: int, id: String) -> bool:
	if not is_s4():return super.equip_facility(slot,id)
	var b=state.battle
	if b.phase!="prep" or not slot in [0,1]:return false
	var proposed=b.facilities.duplicate(true);var existing={};var total=b.food
	for f in proposed:total+=f.paid
	for f in proposed:
		if f.slot_id==slot:existing=f
	if not existing.is_empty() and existing.facility_id==id:return false
	if not existing.is_empty():proposed.erase(existing)
	if not id.is_empty():
		if lookup(data.facilities,id).is_empty():return false
		proposed.append({"slot_id":slot,"facility_id":id,"wave_id":b.wave,"state":"armed","trigger_event":"","paid":0})
	proposed.sort_custom(func(a,c):return a.slot_id<c.slot_id)
	var discount=talent("discount") and not b.talent_used.has("discount")
	for f in proposed:f.paid=maxi(1,lookup(data.facilities,f.facility_id).cost-(1 if discount else 0));discount=false;total-=f.paid
	if total<0:return false
	b.food=total;b.facilities=proposed;return true

func start_wave() -> bool:
	if not super.start_wave():return false
	if not is_s4():return true
	var b=state.battle;b.started=true;b.focus_id=-1;b.focus_until=0;b.talent_used.erase("rally_wave")
	if talent("discount") and not b.facilities.is_empty():b.talent_used.discount=true
	for g in b.guardians:g.shield=0;g.retreated=false;g.counter_until=0
	if talent("first_shield"):
		for g in b.guardians:
			if g.actor=="bigmouth" and g.hp>0:add_shield(g,4);break
	return true

func targetable(e: Dictionary) -> bool:return e.hp>0 and e.get("burrow_state","")!="underground"

func command(id: String, target_id: int) -> bool:
	var b=state.battle
	if not is_s4() or b.phase!="battle" or b.commands_left<=0:return false
	var target={}
	for e in b.enemies if id=="whistle_focus" else b.guardians:
		if e.id==target_id:target=e;break
	if target.is_empty() or target.hp<=0:return false
	if id=="whistle_focus":
		if not targetable(target):return false
		b.focus_id=target_id;b.focus_until=b.tick+60
	elif id=="radish_aid":
		var amount=mini(6,stats(target.actor).hp-target.hp)
		if amount<=0:return false
		target.hp+=amount;metric("heal",amount);events=[{"kind":"aid","to":target_id,"amount":amount}]
	else:return false
	b.commands_left-=1;b.report.commands.append({"id":id,"target":target_id,"wave":b.wave,"tick":b.tick});return true

func reward_candidates() -> Array:
	if not is_s4():return super.reward_candidates()
	var b=state.battle;var pool=[]
	for u in data.upgrades:
		if u.id in b.upgrades or (u.target in ["bigmouth","healer","longneck","fog","mushroom","bell"] and not u.target in state.profile.unlocked):continue
		if u.id=="repair" and b.hp>=10:continue
		if u.get("stat")=="block" and stats("bigmouth").block>=2:continue
		pool.append(u.id)
	var rng=RandomNumberGenerator.new();rng.seed=b.seed+7919*b.wave+101*b.reward_queue.size();var result=[]
	while not pool.is_empty() and result.size()<3:
		var index=rng.randi_range(0,pool.size()-1);result.append(pool[index]);pool.remove_at(index)
	return result if not result.is_empty() else ["field_rations"]

func offer(source: String, kind: String = "ordinary") -> void:
	var b=state.battle;var options=[]
	if kind=="form":
		for actor in ["bigmouth","mushroom","bell"]:
			if actor in state.profile.unlocked:
				var forms=rules.forms.filter(func(f):return f.actor==actor);options.append(forms[(b.seed+b.wave+options.size())%2].id)
		if options.size()==1:options.append("bigmouth_counter" if options[0]=="bigmouth_bastion" else "bigmouth_bastion")
		options.append("field_rations")
	else:options=reward_candidates()
	b.reward_queue.append({"source":source,"kind":kind,"candidates":options})

func next_reward() -> void:
	var b=state.battle
	if b.reward_queue.is_empty():b.candidates=[];b.reward_kind="";b.phase=b.after_rewards
	else:b.phase="reward";b.candidates=b.reward_queue[0].candidates.duplicate();b.reward_kind=b.reward_queue[0].kind

func choose_upgrade(id: String, source: String = "") -> bool:
	if not is_s4():return super.choose_upgrade(id)
	var b=state.battle
	if b.phase!="reward" or not id in b.candidates:return false
	if not source.is_empty() and source!=b.reward_queue[0].source:return false
	if b.reward_kind=="form":
		if not b.form.is_empty():return false
		b.form=id
	elif id!="field_rations":
		if id in b.upgrades:return false
		b.upgrades.append(id)
	if id in ["field_rations","food_bonus"]:b.food+=2
	if id=="repair":b.hp=mini(10,b.hp+2)
	if id=="thick_hide":
		for g in b.guardians:
			if g.actor=="bigmouth":g.hp+=8
	b.reward_queue.pop_front()
	for reward in b.reward_queue:
		if reward.kind=="ordinary":
			reward.candidates=reward.candidates.filter(func(candidate):return not candidate in b.upgrades and not (candidate=="double_block" and stats("bigmouth").block>=2))
			if reward.candidates.is_empty():reward.candidates=["field_rations"]
	next_reward()
	if b.phase=="victory":settle();archive_report()
	return true

func finish_wave() -> void:
	if not is_s4():super.finish_wave();return
	var b=state.battle
	if b.phase!="battle" or b.wave in b.grown_waves:return
	b.grown_waves.append(b.wave)
	for i in range(b.plots.size()):
		if b.plots[i]>=0:b.plots[i]=mini(crop(b.plot_crops[i]).main_waves,b.plots[i]+1)
	if talent("refund"):
		for f in b.facilities:
			if f.state=="armed":b.food+=1
	if talent("stored_grain") and b.food>=4 and b.talent_used.get("stored_grain",0)<2:b.food+=1;b.talent_used.stored_grain=b.talent_used.get("stored_grain",0)+1
	b.facilities=[];b.zones=[];b.followups=[];b.focus_id=-1;b.focus_until=0
	for g in b.guardians:g.hp=stats(g.actor).hp;g.shield=0;g.cooldown=0;g.target=-1;g.pose="idle";g.buff_until=0;g.buff_multiplier=1.0
	b.repair_used=false;b.wave+=1
	var leaks=b.report.leaks.filter(func(e):return e.wave==b.wave-1)
	b.feedback="这一波无人漏菜 · 可调整后排覆盖" if leaks.is_empty() else "%d位来客抵达仓库；可尝试后段拦截或范围守卫" % leaks.size()
	b.report.waves.append({"wave":b.wave,"leaks":leaks.size(),"hp":b.hp,"food":b.food,"feedback":b.feedback})
	b.after_rewards="victory" if b.wave==level().waves.size() else "prep"
	if b.wave==1:offer(b.id+"_form","form")
	elif b.wave in [3,5] and b.after_rewards!="victory":offer(b.id+"_ordinary_%d" % b.wave)
	if b.objective.active and b.wave==3:
		b.objective.done=true
		if b.objective.hp>0:offer(b.id+"_seedling")
	if b.elite and b.wave==2 and b.elite_killed:offer(b.id+"_elite")
	next_reward()
	if b.phase=="victory":settle();archive_report()
	events.append({"kind":"wave_end"})

func settle() -> bool:
	var result=super.settle()
	if result and is_s4() and not state.battle.modifier.is_empty():
		var mark=state.battle.level+"_"+state.battle.modifier
		if not mark in state.profile.modifier_marks:state.profile.modifier_marks.append(mark)
	return result

func archive_report() -> void:
	var b=state.battle
	if b.get("report_saved",false):return
	b.report_saved=true;b.report.outcome=b.phase;b.report.objective=b.objective.duplicate(true);state.profile.reports.push_front(b.report.duplicate(true))
	if state.profile.reports.size()>3:state.profile.reports.resize(3)

func metric(key: String, amount: int, actor: String = "") -> void:
	var r=state.battle.report;r[key]=r.get(key,0)+amount
	if not actor.is_empty():
		if not r.actors.has(actor):r.actors[actor]={"damage":0,"heal":0,"shield_absorbed":0}
		r.actors[actor][key]=r.actors[actor].get(key,0)+amount

func add_shield(g: Dictionary, amount: int) -> void:
	var gain=mini(6-g.shield,amount);g.shield+=gain;metric("shield_granted",gain)
	if gain>0:events.append({"kind":"shield","to":g.id,"amount":gain})

func save_preset(slot: int) -> bool:
	var b=state.battle
	if not is_s4() or b.phase!="prep" or slot<0 or slot>2:return false
	var units=[]
	for g in b.guardians:units.append({"actor":g.actor,"pad":g.pad})
	state.profile.presets[slot]={"map_id":b.map,"units":units,"crops":b.plot_crops.duplicate(),"talents":b.talents.duplicate()};return true

func apply_preset(slot: int, fill: bool = false) -> bool:
	var b=state.battle
	if not is_s4() or b.phase!="prep" or slot<0 or slot>2:return false
	var p=state.profile.presets[slot]
	if p.is_empty():last_error="这份草案还没有保存";return false
	if p.map_id!=b.map:last_error="草案场地不符";return false
	var pads=[]
	if p.units.size()>team_cap():last_error="草案人数超上限";return false
	for u in p.units:
		if not u.actor in state.profile.unlocked or u.pad<0 or u.pad>=map_data().pads.size() or u.pad in pads:last_error="草案有锁定伙伴、重复或无效守位";return false
		pads.append(u.pad)
	if not fill:
		var ids=[]
		for g in b.guardians:ids.append(g.id)
		for id in ids:recall(id)
		if not b.started:state.profile.talent_equipped=p.talents.filter(func(id):return id in state.profile.talent_owned).slice(0,2);b.talents=state.profile.talent_equipped.duplicate()
	b.ghosts=[];b.preset_slot=slot
	for u in p.units:
		var exists=false
		for g in b.guardians:
			if g.pad==u.pad and g.actor==u.actor:exists=true
		if not exists and not place(u.actor,u.pad):b.ghosts.append(u.duplicate())
	for i in range(mini(b.plots.size(),p.crops.size())):
		if b.plots[i]==-1 and p.crops[i] in state.profile.crops:farm(i,false,p.crops[i])
	last_error="已按实价布阵" if b.ghosts.is_empty() else "缺粮：%d位保留为草案，攒粮后点补齐" % b.ghosts.size();return true

func fill_ghosts() -> bool:
	var b=state.battle
	if not is_s4() or b.phase!="prep":last_error="准备阶段才能补齐";return false
	var remaining=[]
	for unit in b.ghosts:
		if not place(unit.actor,unit.pad):remaining.append(unit)
	b.ghosts=remaining;last_error="草案已补齐" if remaining.is_empty() else "粮不足，剩余%d位草案" % remaining.size();return true

func camp_farm(crop_id: String = "daikon") -> String:return camp_goals.farm(crop_id)
func water() -> bool:return camp_goals.water()
func care(kind: String) -> bool:return camp_goals.care(kind)
func camp_tick(dt: float, visible: bool = true) -> void:camp_goals.tick(dt,visible)
func tick() -> void:
	if not is_s4():super.tick()
	else:combat.tick()

func pose(entity: Dictionary, name: String, ticks: int) -> void:
	if is_s4() and rules!=null:
		var actor=lookup(rules.actors_added,definition(entity.actor,false).get("actor",entity.actor))
		for clip in actor.get("clips",[]):
			if clip.name==name and not clip.loop:ticks=clip.pose_ticks
	super.pose(entity,name,ticks)
