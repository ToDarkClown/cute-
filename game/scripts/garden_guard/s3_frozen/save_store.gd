extends RefCounted
const Model = preload("res://scripts/garden_guard/s3_frozen/model.gd")
const Legacy2 = preload("res://scripts/garden_guard/s2_frozen/save_store.gd")
const Legacy = preload("res://scripts/garden_guard/save_validation_v1.gd")
var folder = "user://garden_guard"
var error = ""
var blocked = false

func number(value: Variant, low: float, high: float, whole: bool = false) -> bool:
	if not value is int and not value is float: error = "validation line 10"; return false
	return is_finite(value) and value >= low and value <= high and (not whole or value == floor(value))

func valid(s: Variant) -> bool:
	s = Model.normalize(s)
	if s is Dictionary and s.get("schema_version")==1: return Legacy.new().valid(s)
	if s is Dictionary and s.get("schema_version")==2: return Legacy2.new().valid(s)
	if not s is Dictionary or s.get("schema_version") != 3: error = "Unsupported save schema"; return false
	if s.get("content_version")!="GG1.1.0-s3":error="Unknown content version";return false
	for key in ["profile","camp","battle","settings"]:
		if not s.get(key) is Dictionary: error = "validation line 10"; return false
	if not s.get("mode") in ["main","desktop"]: error = "validation line 11"; return false
	if not s.get("save_sequence") is float and not s.get("save_sequence") is int: error = "validation line 12"; return false
	if not number(s.get("save_sequence"),0,1e12,true) or not number(s.get("mission_counter"),0,1e12,true): error = "validation line 22"; return false
	if not number(s.profile.get("supply"),0,3,true): error = "validation line 23"; return false
	if s.profile.get("supply",-1) < 0 or s.profile.supply > 3: error = "validation line 13"; return false
	if not s.profile.get("settled") is Array or not s.profile.get("cleared") is Array: error = "validation line 14"; return false
	var model=Model.new();model.state=s
	for key in ["unlocked","crops","decor","unlock_events"]:
		if not s.profile.get(key) is Array: error = "validation line 28"; return false
	if not s.profile.get("third_plot") is bool: error = "validation line 29"; return false
	for id in s.profile.cleared:
		if model.level(id).is_empty(): error = "validation line 31"; return false
	for id in s.profile.unlocked:
		if model.lookup(model.data.guardians,id).is_empty(): error = "validation line 33"; return false
	for id in s.profile.crops:
		if model.crop(id).is_empty(): error = "validation line 35"; return false
	for id in s.profile.decor:
		if not id in ["camp_decor_01","camp_decor_02","camp_decor_03","camp_decor_04","camp_decor_05","camp_decor_06","camp_decor_07","camp_decor_08"]: error = "validation line 37"; return false
	for key in ["s3_events","badges"]:
		if not s.profile.get(key) is Array: error = "validation line 39"; return false
	var unique_events: Array=[]
	for event in s.profile.s3_events:
		if not event in ["s3_unlock_mushroom","s3_unlock_bell"] or event in unique_events: error = "validation line 42"; return false
		unique_events.append(event)
	var unique_badges: Array=[]
	for badge in s.profile.badges:
		if not badge in ["s3_badge_c01","s3_badge_c02","s3_badge_c03"] or badge in unique_badges: error = "validation line 46"; return false
		unique_badges.append(badge)
	var c = s.camp
	if not c.get("decor_slots") is Dictionary or c.decor_slots.keys().size()!=3: error = "validation line 49"; return false
	var used_decor: Array=[]
	for slot in ["A","B","C"]:
		var item=c.decor_slots.get(slot)
		if not item is String or (not item.is_empty() and (not item in s.profile.decor or item in used_decor)): error = "validation line 53"; return false
		if not item.is_empty(): used_decor.append(item)
	if c.get("decor")!=c.decor_slots.A: error = "validation line 55"; return false
	for k in ["remaining","raid_in","raid_elapsed","care_in","online","cycle","raid_id"]:
		if not c.get(k) is float and not c.get(k) is int: error = "validation line 17"; return false
		if not is_finite(c[k]): error = "validation line 58"; return false
	if not number(c.get("online"),0,1e12) or not number(c.get("cycle"),0,1e12,true) or not number(c.get("raid_id"),0,1e12,true): error = "validation line 59"; return false
	if not c.get("crop_id") in s.profile.crops or not c.get("guardian") in s.profile.unlocked or not (c.get("decor")=="" or c.get("decor") in s.profile.decor): error = "validation line 60"; return false
	if c.remaining < 0 or c.remaining > model.crop(c.crop_id).desktop_seconds or c.raid_in < 0 or c.raid_in > 120 or c.raid_elapsed < -1 or c.raid_elapsed > 8 or c.care_in < 0 or c.care_in > 20: error = "validation line 18"; return false
	if not c.get("harvested") is Array or not c.get("crop") is bool or not c.get("watered") is bool or not c.get("sleep") is bool: error = "validation line 19"; return false
	for key in ["volume","desktop_scale"]:
		if not s.settings.get(key) is float and not s.settings.get(key) is int: error = "validation line 21"; return false
		if not is_finite(s.settings[key]): error = "validation line 65"; return false
	for key in ["camp_mute","reduced_motion","large_text","topmost","compatibility"]:
		if not s.settings.get(key) is bool: error = "validation line 67"; return false
	if s.settings.has("fullscreen") and not s.settings.fullscreen is bool: error = "validation line 68"; return false
	if s.settings.has("main_window"):
		var window = s.settings.main_window
		if not window is Dictionary or not window.get("size") is Array or not window.get("position") is Array: error = "validation line 71"; return false
		if window.size.size() != 2 or window.position.size() != 2: error = "validation line 72"; return false
		for v in window.size:
			if not number(v,300,16384,true): error = "validation line 74"; return false
		for v in window.position:
			if not number(v,-65536,65536,true): error = "validation line 76"; return false
	if s.settings.has("desktop_position"):
		if not s.settings.desktop_position is Array or s.settings.desktop_position.size() != 2: error = "validation line 78"; return false
		for v in s.settings.desktop_position:
			if not number(v,-65536,65536,true): error = "validation line 80"; return false
	if s.settings.volume < 0 or s.settings.volume > 1 or s.settings.desktop_scale < 1 or s.settings.desktop_scale > 1.5: error = "validation line 22"; return false
	var b = s.battle
	if b.is_empty(): return true
	if not b.get("level") is String or model.level(b.level).is_empty(): error = "validation line 84"; return false
	var level=model.level()
	if level.is_empty(): error="Level absent from active ruleset";return false
	if b.get("map")!=level.map or not b.get("phase") in ["prep","battle","reward","victory","defeat"]: error = "validation line 86"; return false
	for k in ["food","hp","shield","wave","tick","spawn_cursor","next_id","kills","leaks"]:
		if not b.get(k) is float and not b.get(k) is int: error = "validation line 27"; return false
		if not number(b[k],0,1e12,true): error = "validation line 89"; return false
	if not b.get("id") is String or not b.get("repair_used") is bool or not b.get("assist_used") is bool: error = "validation line 90"; return false
	if not b.get("ruleset") in ["S1","S2","S3"] or not number(b.get("seed"),0,1e12,true): error = "validation line 91"; return false
	if b.hp < 0 or b.hp > 10 or b.shield < 0 or b.shield > 1 or b.food < 0 or b.food > 1000 or b.wave < 0 or b.wave > level.waves.size() or b.tick < 0: error = "validation line 92"; return false
	if b.phase in ["prep","battle","reward"] and b.wave >= level.waves.size(): error = "validation line 93"; return false
	for key in ["plots","upgrades","candidates","grown_waves","guardians","enemies"]:
		if not b.get(key) is Array: error = "validation line 31"; return false
	if not b.plots.size() in [2,3] or b.guardians.size() > model.team_cap() or not b.get("plot_crops") is Array or b.plot_crops.size()!=b.plots.size(): error = "validation line 96"; return false
	for i in range(b.plots.size()):
		if not b.plot_crops[i] in s.profile.crops or not number(b.plots[i],-1,model.crop(b.plot_crops[i]).main_waves,true): error = "validation line 98"; return false
	for u in b.upgrades+b.candidates:
		if model.lookup(model.data.upgrades if model.is_s3() else model.old_data.upgrades,u).is_empty(): error="Unknown upgrade in active ruleset";return false
	if b.phase=="reward" and (not b.wave in [1,3,5] or b.candidates.size()!=3): error = "validation line 101"; return false
	var unique: Array=[]
	for u in b.upgrades+b.candidates:
		if u in unique: error = "validation line 104"; return false
		unique.append(u)
	if b.ruleset=="S3":
		if b.get("balance_revision")!="S3-1" or b.get("team_cap")!=level.team_cap or b.get("hp_multiplier")!=level.hp_multiplier: error = "validation line 107"; return false
		if not b.get("facilities") is Array or b.facilities.size()>2: error = "validation line 108"; return false
		var slots: Array=[]
		for f in b.facilities:
			if not f is Dictionary or not number(f.get("slot_id"),0,1,true) or f.slot_id in slots: error = "validation line 111"; return false
			slots.append(f.slot_id)
			if model.lookup(model.data.facilities,f.get("facility_id","")).is_empty() or f.get("wave_id")!=b.wave: error = "validation line 113"; return false
			if not f.get("state") in ["armed","used"] or not f.get("trigger_event") is String: error = "validation line 114"; return false
			if f.state=="armed" and f.trigger_event!="": error = "validation line 115"; return false
			if f.state=="used" and f.trigger_event!=b.id+"_w%d_f%d" % [b.wave,f.slot_id]: error = "validation line 116"; return false
			if b.phase=="prep" and f.state!="armed": error = "validation line 117"; return false
		for g in b.guardians:
			if not g is Dictionary or not number(g.get("buff_until"),0,1e12,true) or not number(g.get("buff_multiplier"),.8,1): error = "Invalid guardian buff"; return false
			if g.buff_until>b.tick+60:error="Buff expiry out of range";return false
			if not is_equal_approx(g.buff_multiplier,.8) and not is_equal_approx(g.buff_multiplier,1): error="Invalid guardian multiplier";return false
		for e in b.enemies:
			if not e is Dictionary or not number(e.get("trap_until"),0,1e12,true) or not number(e.get("trap_slow"),0,.35): error = "validation line 121"; return false
			if e.trap_until>b.tick+61:error="Slow expiry out of range";return false
	var ids: Array = []; var pads: Array = []
	for g in b.guardians:
		if not g is Dictionary or not g.get("actor") in s.profile.unlocked: error = "validation line 124"; return false
		if model.definition(g.actor).is_empty(): error="Unknown guardian in active ruleset";return false
		if not number(g.get("pad"),0,model.map_data().pads.size()-1,true) or not number(g.get("hp"),0,model.stats(g.actor).hp): error = "validation line 125"; return false
		if g.pad in pads: error = "validation line 126"; return false
		pads.append(g.pad)
	for e in b.enemies:
		if not e is Dictionary or not e.get("actor") is String or model.definition(e.actor,false).is_empty(): error = "validation line 129"; return false
		if not number(e.get("free_ticks"),0,1e12,true) or not e.get("charged") is bool or not number(e.get("slow"),0,.5): error = "validation line 130"; return false
		if not number(e.get("lane"),0,1,true) or not number(e.get("distance"),0,2000) or not number(e.get("hp"),1,int(ceil(model.definition(e.actor,false).hp*b.get("hp_multiplier",1.0)))): error = "validation line 131"; return false
		if not e.get("lane") in [0,1] or e.get("distance",-1) < 0 or e.distance > model.path_length(e.lane)+3: error = "validation line 47"; return false
		if e.get("hp",0) <= 0 or e.hp > int(ceil(model.definition(e.actor,false).hp*b.get("hp_multiplier",1.0))): error = "validation line 48"; return false
	for e in b.guardians+b.enemies:
		if not e.get("id") is float and not e.get("id") is int: error = "validation line 50"; return false
		if not number(e.id,1,b.next_id-1,true) or not number(e.get("cooldown"),0,1000,true) or not number(e.get("target"),-1,1e12,true) or not number(e.get("pose_until"),0,1e12,true): error = "validation line 136"; return false
		if not e.get("pose") in ["idle","move","attack","hurt","heal","curl","curled","aura","celebrate"]: error = "validation line 137"; return false
		if e.id < 1 or e.id in ids or e.id >= b.next_id: error = "validation line 51"; return false
		if not e.has("target") or not e.has("pose_until") or not e.has("pose"): error = "validation line 139"; return false
		ids.append(e.id)
	for e in b.guardians+b.enemies:
		if e.target != -1 and not e.target in ids: error = "validation line 55"; return false
	if b.wave < level.waves.size() and b.spawn_cursor > level.waves[int(b.wave)].spawns.size(): error = "validation line 143"; return false
	return true

func read_file(path: String) -> Variant:
	if not FileAccess.file_exists(path): return null
	var parser = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK: return null
	return Model.normalize(parser.data)

func load_state() -> Variant:
	error = ""
	var main_path = folder+"/save.json"
	var s = read_file(main_path)
	if s is Dictionary and number(s.get("schema_version"),4,1e12,true):
		blocked = true; error = "这是更新版本的存档，已保留原文件。请使用相应版本。"; return null
	if valid(s): error = ""; return Model.new().migrate(s)
	var backup = read_file(folder+"/save.bak.json")
	if valid(backup): error = "主存档损坏，已恢复上一份有效备份。"; return Model.new().migrate(backup)
	if FileAccess.file_exists(main_path):
		blocked = true; error = "存档和备份无法读取，已保留原文件。可选择创建独立的新档。"
	else: error = ""
	return null

func save(s: Dictionary) -> bool:
	if blocked: return false
	if not valid(s): error = "状态校验失败（"+error+"），未覆盖存档。"; return false
	if DirAccess.make_dir_recursive_absolute(folder) != OK: error = "无法创建存档目录"; return false
	var copy = s.duplicate(true); copy.save_sequence += 1
	var temp = folder+"/save.tmp.json"; var dest = folder+"/save.json"; var backup = folder+"/save.bak.json"
	var f = FileAccess.open(temp,FileAccess.WRITE)
	if f == null: error = "无法写入存档，请重试"; return false
	f.store_string(JSON.stringify(copy,"\t",true,true)); f.flush(); var write_error = f.get_error(); f.close()
	if write_error != OK or not valid(read_file(temp)): error = "写入验证失败，请重试"; return false
	if valid(read_file(dest)):
		if read_file(dest).get("schema_version")==1 and not FileAccess.file_exists(folder+"/save.s1-original.json"):
			if DirAccess.copy_absolute(dest,folder+"/save.s1-original.json")!=OK: error="S1原档保留失败"; return false
		if read_file(dest).get("schema_version") in [1,2] and not FileAccess.file_exists(folder+"/save.s2-original.json"):
			if DirAccess.copy_absolute(dest,folder+"/save.s2-original.json")!=OK: error="S2原档保留失败"; return false
		if DirAccess.copy_absolute(dest,backup) != OK: error = "备份失败，原档已保留"; return false
	if DirAccess.rename_absolute(temp,dest) != OK: error = "替换存档失败，请重试"; return false
	s.save_sequence = copy.save_sequence; error = ""
	return true

