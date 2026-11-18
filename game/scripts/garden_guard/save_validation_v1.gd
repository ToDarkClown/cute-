extends RefCounted
const Model = preload("res://scripts/garden_guard/model.gd")
var folder = "user://garden_guard"
var error = ""
var blocked = false

func number(value: Variant, low: float, high: float, whole: bool = false) -> bool:
	if not value is int and not value is float: return false
	return is_finite(value) and value >= low and value <= high and (not whole or value == floor(value))

func valid(s: Variant) -> bool:
	s = Model.normalize(s)
	if not s is Dictionary or s.get("schema_version") != 1: error = "validation line 8"; return false
	for key in ["profile","camp","battle","settings"]:
		if not s.get(key) is Dictionary: error = "validation line 10"; return false
	if not s.get("mode") in ["main","desktop"]: error = "validation line 11"; return false
	if not s.get("save_sequence") is float and not s.get("save_sequence") is int: error = "validation line 12"; return false
	if not number(s.get("save_sequence"),0,1e12,true) or not number(s.get("mission_counter"),0,1e12,true): return false
	if not number(s.profile.get("supply"),0,3,true): return false
	if s.profile.get("supply",-1) < 0 or s.profile.supply > 3: error = "validation line 13"; return false
	if not s.profile.get("settled") is Array or not s.profile.get("cleared") is Array: error = "validation line 14"; return false
	var c = s.camp
	for k in ["remaining","raid_in","raid_elapsed","care_in","online","cycle","raid_id"]:
		if not c.get(k) is float and not c.get(k) is int: error = "validation line 17"; return false
		if not is_finite(c[k]): return false
	if not number(c.get("online"),0,1e12) or not number(c.get("cycle"),0,1e12,true) or not number(c.get("raid_id"),0,1e12,true): return false
	if c.remaining < 0 or c.remaining > 180 or c.raid_in < 0 or c.raid_in > 120 or c.raid_elapsed < -1 or c.raid_elapsed > 8 or c.care_in < 0 or c.care_in > 20: error = "validation line 18"; return false
	if not c.get("harvested") is Array or not c.get("crop") is bool or not c.get("watered") is bool or not c.get("sleep") is bool: error = "validation line 19"; return false
	for key in ["volume","desktop_scale"]:
		if not s.settings.get(key) is float and not s.settings.get(key) is int: error = "validation line 21"; return false
		if not is_finite(s.settings[key]): return false
	for key in ["camp_mute","reduced_motion","large_text","topmost","compatibility"]:
		if not s.settings.get(key) is bool: return false
	if s.settings.has("fullscreen") and not s.settings.fullscreen is bool: return false
	if s.settings.has("main_window"):
		var window = s.settings.main_window
		if not window is Dictionary or not window.get("size") is Array or not window.get("position") is Array: return false
		if window.size.size() != 2 or window.position.size() != 2: return false
		for v in window.size:
			if not number(v,300,16384,true): return false
		for v in window.position:
			if not number(v,-65536,65536,true): return false
	if s.settings.has("desktop_position"):
		if not s.settings.desktop_position is Array or s.settings.desktop_position.size() != 2: return false
		for v in s.settings.desktop_position:
			if not number(v,-65536,65536,true): return false
	if s.settings.volume < 0 or s.settings.volume > 1 or s.settings.desktop_scale < 1 or s.settings.desktop_scale > 1.5: error = "validation line 22"; return false
	var b = s.battle
	if b.is_empty(): return true
	if b.get("level") != "L01" or b.get("map") != "M01" or not b.get("phase") in ["prep","battle","reward","victory","defeat"]: error = "validation line 25"; return false
	for k in ["food","hp","shield","wave","tick","spawn_cursor","next_id","kills","leaks"]:
		if not b.get(k) is float and not b.get(k) is int: error = "validation line 27"; return false
		if not number(b[k],0,1e12,true): return false
	if not b.get("id") is String or not b.get("repair_used") is bool or not b.get("assist_used") is bool: return false
	if b.hp < 0 or b.hp > 10 or b.shield < 0 or b.shield > 1 or b.food < 0 or b.food > 100 or b.wave < 0 or b.wave > 3 or b.tick < 0: error = "validation line 28"; return false
	if b.phase in ["prep","battle","reward"] and b.wave >= 3: error = "validation line 29"; return false
	for key in ["plots","upgrades","candidates","grown_waves","guardians","enemies"]:
		if not b.get(key) is Array: error = "validation line 31"; return false
	if b.plots.size() != 2 or b.guardians.size() > 4: error = "validation line 32"; return false
	for p in b.plots:
		if not p in [-1,0,1,2]: error = "validation line 34"; return false
	for u in b.upgrades+b.candidates:
		if not u in ["bite","herbs","food_bonus"]: error = "validation line 36"; return false
	if b.phase == "reward" and (b.wave != 1 or b.candidates != ["bite","herbs","food_bonus"] or not b.upgrades.is_empty()): error = "validation line 37"; return false
	var ids: Array = []; var pads: Array = []
	var model = Model.new()
	for g in b.guardians:
		if not g is Dictionary or not g.get("actor") in ["bigmouth","healer"]: error = "validation line 41"; return false
		if not number(g.get("pad"),0,3,true) or not number(g.get("hp"),0,model.definition(g.actor).hp): return false
		if g.get("pad",-1) < 0 or g.pad > 3 or g.pad in pads: error = "validation line 42"; return false
		if g.get("hp",-1) < 0 or g.hp > model.definition(g.actor).hp: error = "validation line 43"; return false
		pads.append(g.pad)
	for e in b.enemies:
		if not e is Dictionary or not e.get("actor") in ["slime","armadillo"]: error = "validation line 46"; return false
		if not number(e.get("lane"),0,1,true) or not number(e.get("distance"),0,2000) or not number(e.get("hp"),1,model.definition(e.actor,false).hp): return false
		if not e.get("lane") in [0,1] or e.get("distance",-1) < 0 or e.distance > model.path_length(e.lane)+3: error = "validation line 47"; return false
		if e.get("hp",0) <= 0 or e.hp > model.definition(e.actor,false).hp: error = "validation line 48"; return false
	for e in b.guardians+b.enemies:
		if not e.get("id") is float and not e.get("id") is int: error = "validation line 50"; return false
		if not number(e.id,1,b.next_id-1,true) or not number(e.get("cooldown"),0,30,true) or not number(e.get("target"),-1,1e12,true) or not number(e.get("pose_until"),0,1e12,true): return false
		if not e.get("pose") in ["idle","move","attack","hurt","heal"]: return false
		if e.id < 1 or e.id in ids or e.id >= b.next_id: error = "validation line 51"; return false
		if e.get("cooldown",-1) < 0 or e.cooldown > 30 or not e.has("target") or not e.has("pose_until") or not e.has("pose"): error = "validation line 52"; return false
		ids.append(e.id)
	for e in b.guardians+b.enemies:
		if e.target != -1 and not e.target in ids: error = "validation line 55"; return false
	if b.wave < 3 and b.spawn_cursor > model.data.levels[0].waves[int(b.wave)].spawns.size(): error = "validation line 56"; return false
	return true

