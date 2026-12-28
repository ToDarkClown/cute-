extends "res://scripts/garden_guard/m13/generated/core/m32_catalog.gd"
## Generated M13 runtime projection; source of truth: tests/m45_catalog.gd
const M9Rules=preload("res://scripts/garden_guard/m13/generated/core/m9_campaign_rules.gd")
## Frozen Q candidate -> real campaign overlay. Never pretends to be a P sample.
const APPROVED={"Q01":"G105","Q02":"G010","Q03":"G134","Q04":"G051","Q05":"G124","Q06":"G278","Q07":"G201","Q08":"G200"}
const AREAS={"Q01":1,"Q02":2,"Q03":6,"Q04":5,"Q05":2,"Q06":1,"Q07":3,"Q08":4}
const ADAPTERS={"Q04":"m45_q04","Q05":"m45_q05_gate","Q06":"m45_q06","Q07":"m45_q07","Q08":"m45_q08"}
const TITLES={"Q01":"春芽萝卜田","Q02":"盛夏溪谷","Q03":"远古萝卜之森"}
# Shared immutable per-brief declarations. Historical Q01-Q08 remain independent.
static var production_registry:Dictionary={}
static func record(q:String)->Dictionary:
	if production_registry.is_empty():
		var v:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m45_batch3_briefs.json"))
		if v is Dictionary:production_registry=v
	return production_registry.get(q,{})
static func approved(q:String)->bool:return APPROVED.has(q) or not record(q).is_empty()
static func reference_key(q:String)->String:return q if APPROVED.has(q) else str(record(q).get("reference",""))
static func base_id(q:String)->String:return APPROVED.get(reference_key(q),"")
static func zone_for(q:String)->int:
	if AREAS.has(q):return AREAS[q]
	return {"spring":1,"summer":2,"autumn":3,"forest":4,"snow":5,"ancient":6}.get(record(q).get("region",""),0)
var candidate:Dictionary={}
var effective_snap:Dictionary={}

static func integers(v:Variant)->Variant:
	if v is Array:
		var a:Array=[]
		for item in v:a.append(integers(item))
		return a
	if v is Dictionary:
		var d:Dictionary={}
		for k in v:d[k]=integers(v[k])
		return d
	if v is float and is_finite(v) and floorf(v)==v and absf(v)<9.0e15:return int(v)
	return v

func mainline()->bool:return "--m67" in OS.get_cmdline_user_args() and not effective_snap.get("m67",{}).is_empty() and str(candidate.get("id","")).begins_with("G")
func source_id()->String:return str(candidate.id) if mainline() else base_id(str(candidate.get("qid","")))

func fail(message:String)->Dictionary:
	load_error=message;return {}

static func xy(k:int)->Array:return [k%15,floori(k/15.0)]

static func inventory(rows:Array,escort:bool=false,keep_lane:bool=false)->Dictionary:
	var result:Dictionary={}
	for row:Dictionary in rows:
		var v:=row.duplicate(true)
		if not keep_lane:v.erase("lane")
		v.erase("at_tick")
		if escort and v.has("ambush_progress"):v.ambush_progress=null
		var key:=JSON.stringify(v);result[key]=int(result.get(key,0))+1
	return result

# The original campaign browser requests maps other than the active packet.
# Compile those on demand with independent layout caches, never switching the live model.
var browsing:=false
var previews:Dictionary={}
func level(id:String)->Dictionary:
	if browsing and mainline() and id!=source_id() and positions.has(id):
		if not previews.has(id):
			var expanded:bool=not effective_snap.get("m9",{}).is_empty()
			var c:Dictionary={}
			if expanded:
				var projection:Dictionary=M9Rules.load_projection(id)
				if projection.is_empty():return {}
				c=integers(projection.candidate)
			else:c=integers(JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_frozen/"+id+".json")))
			if effective_snap.has("m12") and not effective_snap.get("m11",{}).get("m10_waves",false):
				# Preview the identical signed M11 wave overlay used by M12 play.
				var wave_path:="res://tests/m11_waves/"+id+".json"
				var wave_index:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m11_waves/index.json"))
				var projected:Variant=JSON.parse_string(FileAccess.get_file_as_string(wave_path))
				if not wave_index is Dictionary or not projected is Dictionary:return {}
				var stamp:Dictionary=wave_index.get("levels",{}).get(id,{})
				if projected.get("id")!=id or stamp.get("sha256")!=FileAccess.get_sha256(wave_path) or projected.get("source_sha256")!=FileAccess.get_sha256("res://tests/m9_waves/"+id+".json"):return {}
				c.wave=integers(projected.wave)
			var catalog=get_script().new()
			catalog.candidate=c
			catalog.sample=id
			catalog.free_army=true
			catalog.band="N"
			catalog.scenery="B2"
			var special:Dictionary=c.goal.get("special",{})
			var raids:Array=[]
			for marker in special.get("markers",[]):
				if marker.get("type")!="counterraid_nest":continue
				for wave in c.wave.waves:
					for spawn in wave.spawns:
						if spawn.get("counterraid_group")==marker.id:
							raids.append({"id":marker.id,"enemy":spawn.enemy,"lane":marker.lane,"wave":wave.wave})
							break
			catalog.effective_snap={"m67":{"identity":id},"goal":{"special":special},"native":{"counterraid":raids}}
			if effective_snap.has("m12"):catalog.effective_snap["m12"]={"preview":true}
			if expanded:
				catalog.effective_snap["m9"]={"schema":"m9.runtime/1"}
				catalog.effective_snap.native["wave_spawns"]=c.wave.waves.map(func(w):return w.spawns)
			previews[id]=catalog.level(id)
		return previews[id]
	if (not mainline() and not approved(str(candidate.get("qid","")))) or id!=source_id():return super.level(id)
	if not load_error.is_empty():return {}
	if not layout.is_empty():return layout.get("level",{})
	var qid:String=candidate.qid
	var brief:Dictionary=candidate.get("brief",{});var zone:int=int(brief.region_no) if mainline() else zone_for(qid);var origin:=str(brief.get("reference","")) if mainline() else reference_key(qid)
	var r:Dictionary=candidate.get("route",{});var scene:Dictionary=candidate.get("scene",{});var g:Dictionary=candidate.get("goal",{})
	var wv:Dictionary=candidate.get("wave",{})
	if brief.get("source","")!=id or brief.get("region_no",-1)!=zone or not r.has("paths") or not g.has("boxes") or not wv.has("waves"):
		return fail("Q 合同、正式底本或区域不一致")
	var raw:Dictionary=shipped_level(id).duplicate(true)
	if raw.is_empty():return fail("缺真实成长关底本")
	if mainline():
		var issue:String=preload("res://scripts/garden_guard/m13/generated/core/m67_special.gd").template(raw,candidate,effective_snap)
		if not issue.is_empty():return fail(issue)
	elif id in Overlay.IDS:
		raw=Overlay.build(raw,wave_trial,pressure);R2.apply(raw,r2_density,r2_escort_map)
	if raw.waves.size()!=wv.waves.size():return fail("冻结波数与成长底本不符")
	var paths:Array=r.paths;var lengths:Array=[];var road:Dictionary={}
	if paths.is_empty() or paths.size()>(4 if mainline() or origin=="Q05" or qid=="Q21" else 3):return fail("Q 路数不符")
	for path:Array in paths:
		if path.size()<2:return fail("Q 空路")
		var tiles:Array=Maps.Routes.expand(path)
		lengths.append(tiles.size()-1)
		for p:Array in tiles:
			if p.size()!=2 or not Maps.M3.inside(Vector2i(p[0],p[1])):return fail("Q 道路越界")
			road[int(p[1])*15+int(p[0])]=true
	var home:int=g.home_cell;var end:int=g.terminal_cell
	var tiles_s:Array=scene.solid
	var boxes:Array=[];var seals:Array=g.seals.duplicate()
	var tv4:Dictionary=effective_snap.get("trial_v4",{})
	if not effective_snap.is_empty() and effective_snap.get("native",{}).has("seals"):
		seals=effective_snap.native.seals.duplicate()
	for key:String in Maps.KEYS:
		if g.boxes.has(key):boxes.append(int(g.boxes[key]))
		elif not mainline() or id not in ["G001","G002","G003"]:return fail("缺少签名宝物")
	var reserved:Dictionary=road.duplicate();reserved[home]=true
	var special:Dictionary=g.get("special",{}).duplicate(true)
	if not mainline() and ADAPTERS.has(origin) and (special.is_empty() or special!=r.get("special",{})):return fail("Missing signed mechanic projection")
	var esc_meta:Variant=tv4.get("escort",null)
	var esc_v4:bool=(origin=="Q07" and esc_meta is Dictionary and str(esc_meta.get("mode",""))=="seven_waves_four_segments")
	if (mainline() or esc_v4) and effective_snap.get("goal",{}).get("special",{}) is Dictionary:
		special=effective_snap.goal.special.duplicate(true)
	var boss_meta:Variant=tv4.get("boss",null)
	var boss_v4:Dictionary=boss_meta if boss_meta is Dictionary else {}
	if not mainline() and origin=="Q08" and bool(boss_v4.get("trial_active",false)):
		special.boss=special.boss.duplicate(true)
		special.boss.hp=int(boss_v4.effective_hp)
		special.boss.original_hp=int(boss_v4.original_hp)
		special.boss.speed_multiplier=float(boss_v4.speed_multiplier)
	for k in r.get("reserved_cells",[]):reserved[int(k)]=true
	for k in special.get("reserved_cells",[]):reserved[int(k)]=true
	for k in tiles_s:reserved[int(k)]=true
	var free:=120-reserved.size()-boxes.size()-seals.size()
	var fac:Array=[]
	for k in g.facility_cells:fac.append(xy(int(k)))
	var tips:Array=candidate.report.get("advantages",[]);var top:Array=[]
	for v in tips:
		var k:Variant=v.get("cell",-1) if v is Dictionary else v
		if k is int and k>=0 and k<120 and not reserved.has(k):top.append(k)
	var cover:Array=g.get("recommended_cells",[])
	if top.is_empty():top=cover.duplicate()
	if top.is_empty():top=[g.high_cell]
	var stamp:String=str(candidate.get("candidate_id",sample))
	var spec:Dictionary={"sample":sample,"name":str(brief.get("title",TITLES.get(qid,qid))),"src":id,"z":zone,"seed":int(candidate.seeds.atmosphere),"P":paths,"len":lengths,"rs":[xy(home)],"fac":fac,"high":int(g.high_cell),"top":top,"hard":[],"boxes":boxes,"seals":seals,"free":free,"solid":tiles_s,"props":scene.props,"low":scene.low}
	var additions:={"rev":stamp,"groups":scene.get("groups",[]).size(),"accents":scene.get("accents",[]),"edges":scene.get("edges",[])}
	var opt:={"goal_on_road":home==end,"home_spur":r.get("home_spur",false),"junction":xy(int(r.home_junction) if r.get("home_junction")!=null else end)}
	if g.has("box_footprints"):opt.box_footprints=g.box_footprints.duplicate(true)
	if mainline() and id in ["G001","G002","G003"] and boxes.is_empty():opt.no_tutorial_treasure=true
	opt.reserved_cells=r.get("reserved_cells",[]).duplicate()
	for k in special.get("reserved_cells",[]):
		if k not in opt.reserved_cells:opt.reserved_cells.append(k)
	var adapter:Script=null
	if mainline():
		adapter=load("res://scripts/garden_guard/m13/generated/core/m67_special.gd")
		var mainline_error:String=adapter.prepare(raw,spec,opt,special)
		if not mainline_error.is_empty():return fail(mainline_error)
	elif ADAPTERS.has(origin):
		adapter=load("res://tests/"+ADAPTERS[origin]+".gd")
		if adapter==null:return fail("Special adapter unavailable")
		var refused:String=adapter.prepare(raw,spec,opt,special)
		if not refused.is_empty():return fail(refused)
	var err:String=preload("res://scripts/garden_guard/m13/generated/core/m45_q_scene.gd").prepare(scene,sample,opt)
	if not err.is_empty():return fail(err)
	var made:Dictionary=Maps.materialize(raw,sample,true,"B2",spec,additions,opt)
	if not made.get("validation_errors",[]).is_empty():return fail(str(made.validation_errors))
	var stage:Dictionary=made.level
	if mainline():
		stage.name=brief.title
		stage.m67_kind=g.kind
		stage.m67_mouths=r.mouths.size()
		stage.region_id="region-%02d"%zone
		stage.note={"boss":"击败首领并守住仓库","harvest":"完成收获目标","escort":"护送菜车入仓","dual":"两只粮筐都要守住","counterraid":"拆窝削减援军","outpost":"守仓并保护前哨","sluice":"留意自动切闸","multilane":"守住多路来客"}.get(g.kind,"守住仓库")
	stage.m3_free_army=true;stage.m3_lane_labels=made.lane_meta.map(func(a):return a.label)
	if g.get("kind")=="outpost" and mainline() or origin=="Q02":
		var scout:Dictionary=g.get("outpost",{})
		if scout.is_empty() or not stage.has("frontline_outpost"):return fail("缺少真实前哨")
		stage.frontline_outpost.lane=int(scout.lane)
		if scout.get("policy","")=="route-middle-v1":
			# Production validates its original, early map spec exactly as before.
			# The isolated session installs this explicit midpoint before taking a checkpoint.
			var ratio:=float(scout.progress)
			if ratio<0.40 or ratio>0.60 or (not mainline() and float(scout.distance_px)>=1800.0):return fail("Invalid trial midpoint")
			made.trial_outpost_progress=ratio
		else:
			# Old exported candidates remain playable at their originally authored progress.
			stage.frontline_outpost.position_ratio=float(scout.progress)
		if not Scout.authored_valid(stage):return fail("前哨不符合正式血量、近战/位置定义")
	var reference:Dictionary={}
	if not mainline():
		reference=integers(JSON.parse_string(FileAccess.get_file_as_string("res://tests/m45_reference/"+origin+".json")))
		if reference.get("id")!=origin or reference.get("source")!=id or reference.get("waves",[]).size()!=stage.waves.size():return fail("无隔离来源实测波表")

	var wv_meta:Variant=tv4.get("wave_variant",null)
	var exp_waves:bool=(wv_meta is Dictionary and str(wv_meta.get("variant","orig"))=="exp")
	var snap_waves:Array=effective_snap.get("native",{}).get("wave_spawns",[])
	for wi in stage.waves.size():
		var events:Array=snap_waves[wi] if (mainline() or exp_waves or esc_v4) and wi<snap_waves.size() else wv.waves[wi].spawns
		if events.size()<(2 if mainline() and id in ["G001","G002","G003"] else 15):return fail("冻结波低于对应下限")
		if not mainline() and not exp_waves:
			var baseline:Dictionary=reference.waves[wi]
			var inventory_expected:Array=baseline.spawns
			if origin=="Q04" and special.get("policy","")=="entrance-nests-v2":
				inventory_expected=inventory_expected.duplicate(true)
				for tagged:Dictionary in inventory_expected:
					if tagged.get("counterraid_group","")=="south":tagged.enemy="burrow_mole"
			if inventory(events,origin=="Q07",origin=="Q06")!=inventory(inventory_expected,origin=="Q07",origin=="Q06") or int(events[0].at_tick)!=int(baseline.start_tick) or int(events[-1].at_tick)>int(baseline.effective_tail_tick):return fail("冻结怪物、首发或末窗偏离真实来源")
		var last:=-1;var gates:Dictionary={}
		for ev:Dictionary in events:
			var lane:int=ev.lane;var tick:int=ev.at_tick
			if lane<0 or lane>=paths.size() or tick<last or tick<0 or tick>3600:return fail("非法Q出场:"+str([wi,ev]))
			if not ev.has("ambush_progress"):
				var pair:String=str([paths[lane][0],tick])
				if gates.has(pair):return fail("冻结队列同口同帧: "+str([wi,pair]))
				gates[pair]=true
			last=tick
		if not mainline() and not exp_waves and not esc_v4 and last!=int(wv.waves[wi].get("effective_tail_tick",last)):return fail("冻结波末与真实末怪不一致")
		stage.waves[wi].spawns=events.duplicate(true)
		stage.waves[wi].erase("pressure_focus");stage.waves[wi].erase("resolved_threat")
	if adapter!=null:
		var refused:String=adapter.finish(stage,made,special)
		if not refused.is_empty():return fail(refused)
		made.special=special.duplicate(true)
	if mainline() and effective_snap.has("m12"):
		if not load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").apply_stage(stage,candidate):return fail("M12 关名、波次或候选不符")
	layout=made;return stage
