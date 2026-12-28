extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m45_effective.gd
## Per-session witness against the actual installed Q model. Supports both v3.1 (legacy 90%)
## and Trial v4 (60% non-melee enemy attack radius, Q09-A seals, boss HP/speed, 4-segment escort).
const POLICY_FILE := "res://tests/m45_effective_rules.json"
const V4_POLICY_FILE := "res://tests/m45_trial_v4_rules.json"
static var cached_policy:Dictionary={}
static var cached_v4_policy:Dictionary={}

static func policy()->Dictionary:
	if cached_policy.is_empty():
		var value:Variant=JSON.parse_string(FileAccess.get_file_as_string(POLICY_FILE))
		if value is Dictionary:cached_policy=value
	return cached_policy

static func v4_policy()->Dictionary:
	if cached_v4_policy.is_empty() and FileAccess.file_exists(V4_POLICY_FILE):
		var value:Variant=JSON.parse_string(FileAccess.get_file_as_string(V4_POLICY_FILE))
		if value is Dictionary:cached_v4_policy=value
	return cached_v4_policy

static func radius(base:float)->int:
	var scale:Array=policy().radius_scale
	return roundi(base*float(scale[0])/float(scale[1]))

static func radius_for(actor:String,base:float,range_mode:String="trial_60")->int:
	if range_mode=="original":return roundi(base)
	var r90:int=radius(base)
	if range_mode=="legacy_90":return r90
	var v4:Dictionary=v4_policy()
	var ranged_list:Array=v4.get("ranged_attack_actors",["fog","deepseek","claude","longneck","mushroom"])
	if actor in ranged_list:
		var sc:Array=v4.get("ranged_attack_scale",[6,10])
		return roundi(float(r90)*float(sc[0])/float(sc[1]))
	return r90

static func cli_range_mode()->String:
	var args:=OS.get_cmdline_user_args()
	if "--original-range" in args:return "original"
	if "--legacy-90-range" in args:return "legacy_90"
	return "trial_60"

static func read_snapshot(dir:String,sha:String,c:Dictionary)->Dictionary:
	var path:=dir+"/effective.json"
	if sha.length()!=64 or FileAccess.get_sha256(path)!=sha:return {}
	var snap:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not snap is Dictionary:return {}
	var sc:String=str(snap.get("schema",""))
	var is_v4:bool=(not v4_policy().is_empty() and sc==str(v4_policy().get("schema","")))
	var is_v3:bool=(sc==str(policy().schema))
	var is_v5:bool=(sc=="m45.trial-v5/5.0")
	if is_v5!=("--m45-v5" in OS.get_cmdline_user_args()):return {}
	if not is_v3 and not is_v4 and not is_v5:return {}
	if is_v5:
		var hashes:Dictionary=snap.get("trial_v5",{}).get("source_sha256",{})
		for file:String in ["m45_trial_v5_rules.json","m45_v5_growth_rules.json","m45_v5_reward_rules.json","m45_v5_guard_scale.json"]:
			if not hashes.has(file) or hashes[file]!=FileAccess.get_sha256("res://tests/"+file):return {}
	if snap.get("rules_sha256")!=FileAccess.get_sha256(POLICY_FILE):return {}
	if (is_v4 or is_v5) and snap.get("v4_rules_sha256","")!=FileAccess.get_sha256(V4_POLICY_FILE):return {}
	if snap.get("candidate_id")!=c.get("candidate_id") or snap.get("id")!=c.get("id") or snap.get("qid")!=c.get("qid"):return {}
	if not snap.get("native") is Dictionary:return {}
	var expected_mode:=cli_range_mode()
	if is_v4 or is_v5:
		if str(snap.get("range_mode",""))!=expected_mode:return {}
	else:
		var want_orig:bool=(expected_mode=="original")
		if bool(snap.get("original_range",false))!=want_orig:return {}
		if expected_mode=="trial_60":return {}
	return snap

static func approx_value(a:Variant,b:Variant)->bool:
	if (a is int or a is float) and (b is int or b is float):return absf(float(a)-float(b))<0.0000001
	if typeof(a)!=typeof(b):return false
	if a is Array:
		if a.size()!=b.size():return false
		for i in a.size():
			if not approx_value(a[i],b[i]):return false
		return true
	if a is Dictionary:
		if a.size()!=b.size():return false
		for k in a:
			if not b.has(k) or not approx_value(a[k],b[k]):return false
		return true
	return a==b

static func mismatch(m,snap:Dictionary)->String:
	var n:Dictionary=snap.native
	var lay:Dictionary=m.m1_layout()
	var b:Dictionary=m.state.battle
	var pads:Array=lay.pad_to_cell.duplicate()
	var free:Array=[];var loot:Array=[];var seals:Array=[]
	for k:int in pads:
		var state:String=m.m1_cell_state(k)
		if state=="free":free.append(k)
		elif state=="sealed":seals.append(k)
		elif state=="treasure":loot.append(k)
	if not approx_value(pads,n.pad_cells):return "pad_cells"
	if not approx_value(free,n.free_cells):return "free_cells"
	if not approx_value(loot,n.treasure_cells):return "treasure_cells"
	if not approx_value(seals,n.seals):return "seals"
	var high:int=b.route.get("highground_pad",-1)
	var plain:int=0 if high!=0 else 1
	for actor:String in policy().actors:
		var ref:Dictionary=n.actors[actor]
		var g:Dictionary={"id":-1,"actor":actor,"hp":1,"pad":plain}
		var r:float=m.guardian_stats(g).radius
		g.pad=high
		var hr:float=m.guardian_stats(g).radius if high>=0 else r
		if r!=float(ref.radius) or hr!=float(ref.high_radius):return "radius:"+actor+" native="+str([r,hr])+" expected="+str([ref.radius,ref.high_radius])
		if bool(ref.unlocked)!=m.can_recruit(actor) or int(ref.cost)!=int(m.definition(actor).cost):return "recruit:"+actor
	var seen:Array=[]
	for mouth:Dictionary in n.entrances:
		for idx:Variant in mouth.lanes:
			var lane:int=int(idx)
			if lane in seen or lane<0 or lane>=lay.lane_meta.size():return "entrance lane"
			seen.append(lane)
			var pos:Vector2i=lay.lane_meta[lane].start_cell
			if pos.x+15*pos.y!=int(mouth.cell):return "entrance cell"
	if seen.size()!=lay.lane_meta.size():return "missing entrance"
	var rows:Array=m.level().waves
	if rows.size()!=n.wave_spawns.size():return "wave count"
	for wi in rows.size():
		if not approx_value(rows[wi].spawns,n.wave_spawns[wi]):return "actual spawns W"+str(wi+1)
	for marker:Dictionary in n.counterraid:
		var target:Dictionary=m.CounterRaid.target(b,str(marker.id))
		if target.get("enemy")!=marker.enemy or int(target.get("lane",-1))!=int(marker.lane) or int(target.get("count",-1))!=int(marker.count):
			return "counterraid "+str(marker.id)
		var matched:=false
		for real:Dictionary in lay.get("q04_nests",[]):
			if real.id==marker.id and int(real.cell)==int(marker.cell) and real.footprint==[int(marker.cell)]:matched=true
		if not matched:return "nest foot"
	if snap.has("presentation"):
		var words:Dictionary=snap.presentation
		if words.get("schema","")!="q-target-words/1":return "unknown target display version"
		var kind:String=str(lay.get("special",{}).get("kind",""))
		if kind=="dual":
			for row:Dictionary in words.targets:
				var lane:=int(row.lane)
				if lane<0 or lane>=lay.goal_cells.size():return "dual display lane"
				var cell:Vector2i=lay.goal_cells[lane]
				if cell.x+cell.y*15!=int(row.cell) or b.mechanics.dual.names[lane]!=row.name:return "dual display name"
			if not approx_value(b.mechanics.dual.pressure,words.pressure):return "dual display pressure"
		elif kind=="counterraid":
			for row:Dictionary in words.targets:
				var actual:Dictionary=m.CounterRaid.target(b,str(row.id))
				if actual.get("name")!=row.name or actual.get("route")!=row.route:return "raid display name"
	# Verify Trial v4 boss HP & speed scale when active
	var tv4:Dictionary=snap.get("trial_v4",{})
	var boss_meta:Variant=tv4.get("boss",null)
	if boss_meta is Dictionary and b.get("mechanics",{}).has("boss"):
		if int(b.mechanics.boss.hp)!=int(boss_meta.effective_hp):return "boss trial hp"
		if not is_equal_approx(float(m.get("trial_boss_speed_scale")),float(boss_meta.speed_multiplier)):return "boss trial speed"
	# Verify escort stops & ambushes
	var esc_meta:Variant=tv4.get("escort",null)
	if esc_meta is Dictionary and str(esc_meta.get("mode",""))=="seven_waves_four_segments":
		var cfg:Dictionary=b.get("mechanics",{}).get("escort",{})
		var expanded:bool=not snap.get("m9",{}).is_empty() and m.has_method("m9_active") and m.m9_active()
		var expected_count:int=m.level().waves.size() if expanded else 7
		if cfg.get("schedule_mode","")!="seven_waves_four_segments" or cfg.get("stops",[]).size()!=4 or cfg.get("wave_plan",[]).size()!=expected_count:
			return "escort v4 4-segment schedule mismatch"
		if expanded and (not cfg.get("m9_extended_escort",false) or not approx_value(cfg.wave_plan,esc_meta.wave_plan)):
			return "M9 escort schedule signature mismatch"
	for a:Dictionary in n.ambushes:
		var found:=false
		for real:Dictionary in lay.get("special",{}).get("ambushes",[]):
			if int(a.wave)==int(real.wave) and int(a.source_index)==int(real.source_index):
				if int(a.cell)!=int(real.cell) or int(a.warning_tick)!=int(real.warning_tick) or not is_equal_approx(float(a.progress),float(real.progress)):return "escort bound event"
				found=true;break
		if not found:return "escort missing event"
	return ""
