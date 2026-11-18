extends "res://scripts/garden_guard/s3_frozen/save_store.gd"
const S4Model=preload("res://scripts/garden_guard/s4_frozen/model.gd")
const S3Store=preload("res://scripts/garden_guard/s3_frozen/save_store.gd")

func fail(message: String) -> bool:error=message;return false
func unique_ids(items: Variant, allowed: Array) -> bool:
	if not items is Array:return false
	var seen=[]
	for id in items:
		if not id in allowed or id in seen:return false
		seen.append(id)
	return true
func ids(items: Array) -> Array:return items.map(func(item):return item.id)

func valid(s: Variant) -> bool:
	if not s is Dictionary:return fail("存档不是对象")
	s=S4Model.normalize(s)
	if s.get("schema_version",0)<4:return S3Store.new().valid(s)
	if s.get("schema_version")!=4 or s.get("content_version")!="GG1.2.0-s4":return fail("存档版本不支持")
	for key in ["profile","camp","settings","battle"]:
		if not s.get(key) is Dictionary:return fail("缺少"+key)
	if not s.get("mode") in ["main","desktop"] or not number(s.get("save_sequence"),0,1e12,true) or not number(s.get("mission_counter"),0,1e12,true):return fail("无效计数")
	var model=S4Model.new();model.state=s;var p=s.profile;var c=s.camp;var settings=s.settings;var r=model.rules
	var defaults=model.fresh()
	for section in ["profile","camp","settings"]:
		for key in defaults[section]:
			if not s[section].has(key):return fail("缺少字段"+section+"/"+key)
	for key in ["main_window","desktop_position"]:
		if not settings.has(key):continue
		if key=="main_window":
			if not settings[key] is Dictionary:return fail("窗口设置无效")
			for field in ["size","position"]:
				if not settings[key].get(field) is Array or settings[key][field].size()!=2:return fail("窗口位置无效")
				for value in settings[key][field]:
					if not number(value,300 if field=="size" else -65536,16384 if field=="size" else 65536,true):return fail("窗口位置越界")
		elif not settings[key] is Array or settings[key].size()!=2:return fail("桌边位置无效")
		else:
			for value in settings[key]:
				if not number(value,-65536,65536,true):return fail("桌边位置越界")
	if not number(p.get("supply"),0,3,true):return fail("补给越界")
	for key in ["cleared","settled","unlocked","crops","decor","unlock_events","s3_events","badges","point_events","modifier_marks","talent_owned","talent_equipped","presets","reports"]:
		if not p.get(key) is Array:return fail("无效进度"+key)
	if not unique_ids(p.cleared,ids(model.data.levels)) or not unique_ids(p.unlocked,ids(model.data.guardians)) or not unique_ids(p.crops,ids(model.data.crops)):return fail("未知进度ID")
	if not unique_ids(p.talent_owned,ids(r.talents)) or not unique_ids(p.talent_equipped,p.talent_owned) or p.talent_equipped.size()>2:return fail("天赋无效")
	var point_ids=r.talent_system.point_sources.map(func(id):return "talent_point_"+id)
	if not unique_ids(p.point_events,point_ids) or not number(p.get("talent_points"),0,9,true):return fail("天赋点无效")
	var spent=0
	for t in r.talents:
		if t.cost==0 and not t.id in p.talent_owned:return fail("缺少基础天赋")
		if t.id in p.talent_owned:
			spent+=t.cost
			if t.parent!=null and not t.parent in p.talent_owned:return fail("天赋前置缺失")
	if p.talent_points+spent!=p.point_events.size():return fail("天赋点账不平")
	for event in p.point_events:
		if not event.trim_prefix("talent_point_") in p.cleared:return fail("无首通点来源")
	var marks=[]
	for l in model.data.levels:
		for v in r.modifiers:marks.append(l.id+"_"+v.id)
	if not unique_ids(p.modifier_marks,marks) or not p.get("third_plot") is bool or p.presets.size()!=3 or p.reports.size()>3:return fail("草案或战报无效")
	var decor=[]
	for i in range(1,9):decor.append("camp_decor_%02d" % i)
	for w in r.wishes:
		if w.reward_kind=="hanging":decor.append(w.reward_alias)
	if not unique_ids(p.decor,decor):return fail("未知装饰")
	for preset in p.presets:
		if not preset is Dictionary:return false
		if preset.is_empty():continue
		var map=model.lookup(model.data.maps,preset.get("map_id",""))
		if map.is_empty() or not preset.get("units") is Array or preset.units.size()>map.team_cap or not preset.get("crops") is Array or not unique_ids(preset.get("talents"),ids(r.talents)) or preset.talents.size()>2:return fail("无效草案")
		var pads=[]
		for u in preset.units:
			if not u is Dictionary or not u.get("actor") in ids(model.data.guardians) or not number(u.get("pad"),0,map.pads.size()-1,true) or u.pad in pads:return fail("无效草案守位")
			pads.append(u.pad)
		for crop_id in preset.crops:
			if not crop_id in ids(model.data.crops):return fail("未知种子意向")
	for key in ["camp_mute","reduced_motion","large_text","topmost","compatibility","tutorial"]:
		if not settings.get(key) is bool:return fail("设置无效")
	if not number(settings.get("main_speed_index"),0,3,true) or not number(settings.get("volume"),0,1) or not number(settings.get("desktop_scale"),1,1.5) or not unique_ids(settings.get("seen_enemies"),r.enemy_families_added):return fail("倍率或音量无效")
	for key in ["crop","watered","sleep","auto_care","guide_seen"]:
		if not c.get(key) is bool:return fail("营地开关无效")
	if not c.get("crop_id") in p.crops or not c.get("guardian") in p.unlocked or not c.get("auto_mode") in ["wish","fixed"] or not c.get("auto_seed") in ids(model.data.crops):return fail("营地选择无效")
	for key in ["remaining","raid_in","raid_elapsed","care_in","online","cycle","raid_id","visitor_counter"]:
		if not number(c.get(key),-1 if key=="raid_elapsed" else 0,1e12):return fail("营地时钟无效")
	if c.remaining>model.crop(c.crop_id).desktop_seconds or c.raid_in>120 or c.raid_elapsed>8 or c.care_in>20:return fail("营地时钟越界")
	if not c.get("harvested") is Array or not c.get("materials") is Dictionary or not c.get("wishes") is Dictionary or not c.get("friendship") is Dictionary:return fail("营地数据无效")
	for material in ["leaf","root","bean"]:
		if not number(c.materials.get(material),0,3,true):return fail("材料越界")
	if not unique_ids(c.get("claimed"),ids(r.wishes)) or not unique_ids(c.get("collections"),r.wishes.map(func(w):return w.reward_alias)):return fail("收藏无效")
	if not unique_ids(c.get("visitor_seen"),ids(r.visitors)) or not unique_ids(c.get("visitor_gifted"),c.visitor_seen):return fail("访客记录无效")
	if not c.get("visitor","") in [""]+ids(r.visitors) or not c.get("active_wish","") in [""]+ids(r.wishes):return fail("未知心愿或访客")
	for id in c.wishes:
		var w=model.lookup(r.wishes,id);var progress=c.wishes[id]
		if w.is_empty() or not progress is Dictionary or not progress.get("action") is bool or not progress.get("delivered") is Dictionary:return fail("心愿进度无效")
		for material in ["leaf","root","bean"]:
			if not number(progress.delivered.get(material),0,w.materials.get(material,0),true):return fail("心愿材料无效")
	for w in r.wishes:
		if w.id in c.claimed:
			if not w.reward_alias in c.collections or not c.wishes.has(w.id) or not c.wishes[w.id].action or (w.parent!=null and not w.parent in c.claimed):return fail("心愿奖励事件不匹配")
			for material in w.materials:
				if c.wishes[w.id].delivered[material]!=w.materials[material]:return fail("未完成心愿领取")
	for actor in r.camp.companions:
		if not number(c.friendship.get(actor),0,3,true):return fail("默契越界")
	if c.theme!="" and (not c.theme in c.collections or not c.theme.begins_with("s4_theme_")):return fail("主题未拥有")
	if not c.get("decor_slots") is Dictionary or c.decor_slots.keys().size()!=3:return fail("装饰槽无效")
	var placed=[]
	for slot in ["A","B","C"]:
		var item=c.decor_slots.get(slot)
		if not item is String or (item!="" and (not item in p.decor or item in placed)):return fail("装饰槽无效")
		if item!="":placed.append(item)
	if c.decor!=c.decor_slots.A:return fail("主装饰槽不同步")
	var b=s.battle
	if b.is_empty():return true
	if b.get("ruleset")!="S4":
		var legacy=s.duplicate(true);legacy.schema_version=3;legacy.content_version="GG1.1.0-s3"
		legacy.profile.decor=legacy.profile.decor.filter(func(id):return id.begins_with("camp_decor_"))
		for slot in ["A","B","C"]:
			if not legacy.camp.decor_slots[slot] in legacy.profile.decor:legacy.camp.decor_slots[slot]=""
		legacy.camp.decor=legacy.camp.decor_slots.A
		return S3Store.new().valid(legacy)
	if b.get("balance_revision")!="S4-1" or model.level().is_empty() or b.get("map")!=model.level().map or not b.get("phase") in ["prep","battle","reward","victory","defeat"]:return fail("战斗版本无效")
	if not b.get("id") is String or not number(b.get("seed"),0,1e12,true):return fail("出征标识无效")
	for key in ["food","hp","shield","wave","tick","spawn_cursor","next_id","kills","leaks","commands_left","focus_until"]:
		if not number(b.get(key),0,1e12,true):return fail("战斗计数无效"+key)
	if b.hp>10 or b.shield>1 or b.food>1000 or b.commands_left>3 or b.wave>model.level().waves.size() or b.get("team_cap")!=model.level().team_cap or b.get("hp_multiplier")!=model.level().hp_multiplier:return fail("战斗数值越界")
	if not b.get("started") is bool or not b.get("elite") is bool or not b.get("elite_killed") is bool or not b.get("retry") is bool or not b.get("assist_used") is bool or not b.get("repair_used") is bool:return fail("战斗开关无效")
	if not b.get("form","") in ["","field_rations"]+ids(r.forms) or not b.get("modifier","") in [""]+ids(r.modifiers) or not unique_ids(b.get("talents"),ids(r.talents)) or b.talents.size()>2:return fail("战斗装备无效")
	for key in ["guardians","enemies","plots","plot_crops","facilities","upgrades","candidates","reward_queue","pending","followups","zones","grown_waves","ghosts"]:
		if not b.get(key) is Array:return fail("缺少战斗数组"+key)
	for key in ["objective","talent_used","harvest_history","report"]:
		if not b.get(key) is Dictionary:return fail("缺少战斗对象"+key)
	if b.guardians.size()>model.team_cap() or not b.plots.size() in [2,3] or b.plot_crops.size()!=b.plots.size() or not unique_ids(b.upgrades,ids(model.data.upgrades)):return fail("布阵或升级无效")
	for i in range(b.plots.size()):
		if not b.plot_crops[i] in p.crops or not number(b.plots[i],-1,model.crop(b.plot_crops[i]).main_waves,true):return fail("田格无效")
	var entity_ids=[];var pads=[]
	for g in b.guardians:
		if not g is Dictionary or not g.get("actor") in p.unlocked or not number(g.get("pad"),0,model.map_data().pads.size()-1,true) or g.pad in pads or not number(g.get("hp"),0,model.stats(g.actor).hp) or not number(g.get("shield"),0,6,true) or not number(g.get("counter_until"),0,b.tick+20,true):return fail("守卫无效")
		pads.append(g.pad)
	for e in b.enemies:
		if not e is Dictionary or model.definition(e.get("actor",""),false).is_empty():return fail("来客ID无效")
		var max_hp=int(ceil(model.definition(e.actor,false).hp*b.hp_multiplier*(1.5 if e.get("elite",false) else 1.0)))
		if e.get("max_hp")!=max_hp or not number(e.get("hp"),1,max_hp) or not number(e.get("lane"),0,1,true) or not number(e.get("distance"),0,model.path_length(e.lane)+4) or not e.get("burrow_state") in ["ground","warning","underground","emerging"]:return fail("来客状态无效")
		if e.actor!="burrow_mole" and e.burrow_state!="ground":return fail("错误地下角色")
		for key in ["stage_ticks","heal_in","free_ticks","trap_until"]:
			if not number(e.get(key),0,1e12,true):return fail("来客时钟无效")
	for entity in b.guardians+b.enemies:
		if not number(entity.get("id"),1,b.next_id-1,true) or entity.id in entity_ids or not number(entity.get("cooldown"),0,1000,true) or not number(entity.get("pose_until"),0,1e12,true):return fail("实体时钟无效")
		if not entity.get("pose") in ["idle","move","attack","hurt","heal","curl","curled","aura","celebrate","split","dive","burrow","emerge"]:return fail("实体姿态无效")
		entity_ids.append(entity.id)
	for entity in b.guardians+b.enemies:
		if entity.get("target")!=-1 and not entity.get("target") in entity_ids:return fail("目标悬空")
	if b.focus_id!=-1 and not b.focus_id in b.enemies.map(func(e):return e.id):return fail("集火悬空")
	if b.wave<model.level().waves.size() and b.phase=="battle" and b.spawn_cursor>model.wave_queue().size():return fail("出怪游标越界")
	for child in b.pending:
		if not child is Dictionary or child.get("enemy")!="slimelet" or not number(child.get("lane"),0,1,true) or not number(child.get("at_tick"),b.tick,b.tick+1,true) or not child.get("crossed") is bool:return fail("派生队列无效")
		if not number(child.get("distance"),0,model.path_length(child.lane)):return fail("派生距离无效")
	if b.pending.size()>100 or b.followups.size()>100 or b.zones.size()>model.team_cap()+2 or b.facilities.size()>2:return fail("业务队列越界")
	for f in b.followups:
		if not f is Dictionary or not f.get("kind") in ["rally","counter","chain"] or not number(f.get("at_tick"),b.tick,b.tick+1,true):return fail("延迟事务无效")
		if f.kind in ["counter","chain"] and not number(f.get("source"),1,b.next_id-1,true):return fail("延迟来源无效")
		if f.kind=="counter" and not number(f.get("target"),1,b.next_id-1,true):return fail("反击目标无效")
		if f.kind=="chain" and (not number(f.get("x"),0,960) or not number(f.get("y"),0,540)):return fail("连锁位置无效")
	for z in b.zones:
		if not z is Dictionary or not number(z.get("x"),0,960) or not number(z.get("y"),0,540) or not number(z.get("radius"),1,70) or not number(z.get("slow"),0,.5) or not number(z.get("until"),0,b.tick+40,true) or not z.get("kind") in ["pod","mycelium"]:return fail("地面区域无效")
	var facility_slots=[]
	for f in b.facilities:
		if not f is Dictionary or not number(f.get("slot_id"),0,1,true) or f.slot_id in facility_slots or model.lookup(model.data.facilities,f.get("facility_id","")).is_empty() or not number(f.get("paid"),1,3,true) or not f.get("state") in ["armed","used"] or f.get("wave_id")!=b.wave:return fail("设施状态无效")
		facility_slots.append(f.slot_id)
		if f.get("trigger_event")!=("" if f.state=="armed" else b.id+"_w%d_f%d" % [b.wave,f.slot_id]):return fail("设施事件无效")
	for metric in ["damage","heal","snail_heal","shield_granted","shield_absorbed","buffed_attacks"]:
		if not number(b.report.get(metric),0,1e12,true):return fail("战报统计无效")
	for field in ["buff_coverage","slow_targets","leaks","commands","waves"]:
		if not b.report.get(field) is Array or b.report[field].size()>3000:return fail("战报列表无效")
	if not number(b.objective.get("hp"),0,3,true) or not b.objective.get("active") is bool or not b.objective.get("done") is bool:return fail("任务苗无效")
	if b.phase=="reward" and (b.reward_queue.is_empty() or b.candidates!=b.reward_queue[0].candidates):return fail("领奖队列不同步")
	for reward in b.reward_queue:
		if not reward is Dictionary or not reward.get("source") is String or not reward.get("kind") in ["form","ordinary"] or not unique_ids(reward.get("candidates"),["field_rations"]+ids(r.forms)+ids(model.data.upgrades)) or reward.candidates.is_empty():return fail("奖励候选无效")
	return true

func load_state() -> Variant:
	error="";var path=folder+"/save.json";var s=read_file(path)
	if s is Dictionary and number(s.get("schema_version"),5,1e12,true):blocked=true;error="这是更新版本的存档，已保留原文件。";return null
	if valid(s):error="";return S4Model.new().migrate(s)
	var backup=read_file(folder+"/save.bak.json")
	if valid(backup):error="主存档损坏，已恢复上一份有效备份。";return S4Model.new().migrate(backup)
	if FileAccess.file_exists(path):blocked=true;error="存档和备份无法读取，原文件已保留。"
	else:error=""
	return null

func save(s: Dictionary) -> bool:
	if blocked:return false
	if not valid(s):error="状态校验失败（"+error+"），未覆盖存档。";return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return fail("无法创建存档目录")
	var dest=folder+"/save.json";var old=read_file(dest)
	if old is Dictionary and old.get("schema_version")==3 and valid(old) and not FileAccess.file_exists(folder+"/save.s3-original.json"):
		if DirAccess.copy_absolute(dest,folder+"/save.s3-original.json")!=OK:return fail("S3原档保留失败，原档未覆盖")
	# Parent performs temp write, close, reread validation, checked backup and rename.
	return super.save(s)
