extends RefCounted
## Authored reinforcements; never mutate the canonical schedule in a battle snapshot.
const SIDES := ["north","south"]
const AUTHORIZED_LEVELS := ["G051", "G064", "G071", "G081", "G086", "G091", "G098", "G104", "G110", "G115", "G120", "G129", "G186", "G192", "G202", "G216", "G232", "G239", "G244", "G255", "G270", "G285", "G127", "G145", "G194"]
const NAMES := {"shell_thrower":"果壳投手","chestnut_slinger":"烤栗鼠","wind_hare":"顺风哨兔","burrow_mole":"掘地小鼹鼠","frost_moth":"霜扇蛾","clover_medic":"三叶药果"}
const PAIRS := [["shell_thrower","wind_hare"],["burrow_mole","frost_moth"],["wind_hare","clover_medic"],["shell_thrower","burrow_mole"]]

static func enemy_label(id:String)->String:
	return NAMES.get(id,"增援")
# Mixed north squad is explicitly authored; no change for archived mono-species nests.
static func squad_text(nest:Dictionary)->String:
	if nest.has("partner"):
		return "1只%s、1只%s"%[enemy_label(nest.enemy),enemy_label(nest.partner)]
	return "%d只%s"%[nest.count,enemy_label(nest.enemy)]

const LEGACY := {"version":1,"wave":2,"look":"spring","onboard":false,"targets":[
	{"id":"north","lane":0,"name":"北窝","route":"北路","enemy":"shell_thrower","threat":"向守卫投掷果壳","count":2},
	{"id":"south","lane":1,"name":"南窝","route":"南路","enemy":"wind_hare","threat":"为同路小怪提速","count":2},
]}

static func spec(b: Dictionary) -> Dictionary:
	var l: Dictionary=b.get("balance_level",{})
	if l.get("id")=="G032" and l.get("content_revision")==4:
		return LEGACY
	var compiled: Variant=l.get("counterraid",{})
	if l.has("trial_counterraid") and ("--test-user" in OS.get_cmdline_user_args() or Engine.get_meta("garden_guard_m14_campaign",false)==true):
		compiled=l.trial_counterraid
	return compiled if compiled is Dictionary else {}

static func wave_index(b: Dictionary) -> int:
	return int(spec(b).get("wave",0))-1

static func target(b: Dictionary, side: String) -> Dictionary:
	for nest in spec(b).get("targets",[]):
		if nest.id==side:return nest
	return {}

static func other(side: String) -> String:
	return "south" if side=="north" else "north"

static func install(m, previous: Dictionary, retry: bool) -> void:
	var b: Dictionary=m.state.battle
	var l: Dictionary=b.get("balance_level",{})
	if m.campaign.overrides.has(b.level) or b.get("growth_preview",false) or b.get("editor_preview",false):
		return
	if retry and not previous.has("counterraid_choice"):
		return
	if not l.has("counterraid"):
		if retry and l.get("id")=="G032" and l.get("content_revision")==4:
			b.counterraid_choice=""
		return
	if b.level not in AUTHORIZED_LEVELS or m.campaign.cached_levels.has(b.level):
		return
	var official:Dictionary=m.campaign.base_level(b.level,int(l.get("content_revision",0)))
	if official.get("counterraid",{})!=l.counterraid:
		return
	if not spec(b).is_empty():b.counterraid_choice=""

static func awaiting(b: Dictionary) -> bool:
	return b.has("counterraid_choice") and b.counterraid_choice=="" and b.get("wave",-1)==wave_index(b) and b.get("phase")=="prep"

static func tutorial_event(b: Dictionary) -> String:
	# Available to the campaign guide after normal wave feedback and rewards,
	# never a persistent action or profile notification. The guide owns dedupe.
	if awaiting(b) and not b.has("counterraid_order") and spec(b).get("onboard",false):
		return "campaign_counterraid_choose"
	return ""

static func choose(m, side: String) -> bool:
	if not awaiting(m.state.battle) or m.state.battle.has("counterraid_order") or target(m.state.battle,side).is_empty():
		return false
	var original: Dictionary=m.state
	m.state=original.duplicate()
	m.state.battle=original.battle.duplicate()
	m.state.battle.counterraid_order=side
	return m._commit_campaign_change(original,false)

static func arrive(m) -> bool:
	if not awaiting(m.state.battle) or target(m.state.battle,str(m.state.battle.get("counterraid_order",""))).is_empty():
		return false
	var original: Dictionary=m.state
	m.state=original.duplicate()
	m.state.battle=original.battle.duplicate()
	m.state.battle.counterraid_choice=original.battle.counterraid_order
	m.state.battle.erase("counterraid_order")
	return m._commit_campaign_change(original,false)

static func removes(row: Dictionary, side: String, nest: Dictionary, legacy: bool) -> bool:
	if legacy:return row.enemy==nest.enemy and int(row.lane)==nest.lane
	return row.get("counterraid_group","")==side

# The dispatch buttons count the same rows the queue actually removes.
static func impact(b: Dictionary, side: String) -> Dictionary:
	var nest:=target(b,side);var kinds:Dictionary={};var count:=0
	if not nest.is_empty():
		for row in b.balance_level.waves[wave_index(b)].spawns:
			if removes(row,side,nest,not b.balance_level.has("counterraid")):
				kinds[row.enemy]=int(kinds.get(row.enemy,0))+1
				count+=1
	var pieces:Array[String]=[]
	for id in kinds:pieces.append("%s×%d"%[enemy_label(id),kinds[id]])
	return {"count":count,"kinds":kinds,"text":"、".join(pieces)}

static func queue(b: Dictionary) -> Array:
	var raw: Array=b.balance_level.waves[wave_index(b)].spawns
	var side: String=b.get("counterraid_choice","")
	var nest:=target(b,side)
	if nest.is_empty():return raw.duplicate(true)
	var legacy: bool=not b.balance_level.has("counterraid") # Archived G032 r4 had no explicit row tags.
	return raw.filter(func(row):
		return not removes(row,side,nest,legacy)
	).duplicate(true)

static func forecast(b: Dictionary) -> String:
	var a:=target(b,"north");var c:=target(b,"south");var side:String=b.counterraid_choice
	if side in SIDES:
		var picked:=target(b,side);var left:=target(b,other(side))
		return "%s已拆 · %s不再入场；%s仍派%s。"%[picked.name,squad_text(picked),left.name,squad_text(left)]
	return "%s藏着%s，%s藏着%s。守过前一波，拆一窝；另一队照常来。"%[a.name,squad_text(a),c.name,squad_text(c)]

static func check_level(l: Dictionary) -> String:
	var key: Variant=l.get("counterraid",{})
	var waves: Array=l.get("waves",[])
	if not l.has("counterraid"):return ""
	var paths: Array=l.get("recipe",{}).get("variants",[])[0].paths
	if not key is Dictionary or key.get("version")!=1 or not key.get("wave") is int or int(key.wave)<2 or int(key.wave)>waves.size() 			or key.get("look") not in ["spring","winter"] or not key.get("onboard",false) is bool or not key.get("targets") is Array or key.targets.size()!=2:
		return "反攻配置无效"
	var by_id: Dictionary={}
	var lanes: Array=[]
	var counts: Dictionary={"north":{},"south":{}}
	for point in key.targets:
		if not point is Dictionary or point.get("id") not in SIDES or by_id.has(point.id) or not point.get("lane") is int 				or point.lane<0 or point.lane>=paths.size() or point.lane in lanes or point.get("count")!=2:
			return "反攻窝点或车道无效"
		var enemy:Variant=point.get("enemy")
		if not NAMES.has(enemy):return "反攻窝点敌人无效"
		if point.has("partner") and (point.partner!="chestnut_slinger" or enemy!="shell_thrower" or l.get("id")!="G270"):
			return "反攻混编增援无效"
		for k in ["name","route","threat"]:
			if not point.get(k) is String or point[k].strip_edges().is_empty() or point[k].length()>24:return "反攻窝点文案无效"
		by_id[point.id]=point;lanes.append(point.lane)
	var pair: Array=[by_id.north.enemy,by_id.south.enemy]
	if pair not in PAIRS and [pair[1],pair[0]] not in PAIRS:return "反攻增援组合无效"
	for w in waves.size():
		for row in waves[w].spawns:
			if not row.has("counterraid_group"):continue
			var tag:Variant=row.counterraid_group
			if tag not in SIDES or w!=key.wave-1:return "反攻增援标记出现在错误波次"
			var target_spec: Dictionary=by_id[tag]
			if (row.enemy!=target_spec.enemy and row.enemy!=target_spec.get("partner","")) or row.lane!=target_spec.lane:return "反攻增援标签、角色或来路不一致"
			counts[tag][row.enemy]=int(counts[tag].get(row.enemy,0))+1
	for side in SIDES:
		var pt:Dictionary=by_id[side]
		var expected:Dictionary={}
		expected[pt.enemy]=1 if pt.has("partner") else 2
		if pt.has("partner"):expected[pt.partner]=1
		if counts[side]!=expected:return "反攻两窝必须与预告的援军完全一致"
	return ""

static func valid(b: Dictionary) -> bool:
	if not b.has("counterraid_choice"):return not b.has("counterraid_order")
	if not b.get("balance_level") is Dictionary or spec(b).is_empty():return false
	if b.get("level") not in AUTHORIZED_LEVELS and not (b.get("level")=="G032" and b.balance_level.get("content_revision")==4):return false
	if b.has("counterraid_order") and (not awaiting(b) or b.counterraid_order not in SIDES):return false
	var v:Variant=b.counterraid_choice
	if v not in ["","north","south"]:return false
	var wave:=int(b.wave)
	var mark:=wave_index(b)
	if v!="" and wave<mark:return false
	if wave>mark and v=="":return false
	if wave==mark and b.phase in ["battle","defeat"] and v=="":return false
	if wave==mark and b.phase=="battle":
		var waves=b.balance_level.get("waves",[])
		if mark<1 or not waves is Array or waves.size()<=mark or not waves[mark] is Dictionary or not waves[mark].get("spawns") is Array:return false
		return int(b.get("spawn_cursor",0))<=queue(b).size()
	return true
