extends RefCounted
## Optional first-exposure hints selected from live authored facts. No UI,
## economy, RNG, save side effects or change to current pause state.
const Rules=preload("res://scripts/garden_guard/s5_onboarding.gd")
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
const Grain=preload("res://scripts/garden_guard/s7_grain_pads.gd")
const Scout=preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
const Sluice=preload("res://scripts/garden_guard/s7_sluice.gd")
const KEYS:=["mechanic.frontline","mechanic.grain_pads","mechanic.route_turn","mechanic.escort",
	"mechanic.paired_telegraph","mechanic.counterraid","mechanic.auto_sluice"]


const SETTING := "s5_mechanic_tutorials"
const PREFIX := "mechanic1."

static func valid_list(raw: Variant) -> bool:
	if not raw is Array or raw.size()>KEYS.size():return false
	var uniq: Dictionary={}
	for row: Variant in raw:
		if not row is String or not row.begins_with(PREFIX) or not row.trim_prefix(PREFIX) in KEYS or uniq.has(row):return false
		uniq[row]=true
	return true

static func acknowledged(settings: Dictionary,key:String)->bool:
	return PREFIX+key in settings.get(SETTING,[])

static func acknowledge(settings: Dictionary,key:String)->bool:
	if not key in KEYS or acknowledged(settings,key):return false
	if not settings.has(SETTING):settings[SETTING]=[]
	settings[SETTING].append(PREFIX+key)
	return true

static func hint(id:String,target:String,copy:String,index:int=-1)->Dictionary:
	return Rules.hint("mechanic."+id,target,copy,index)

static func can_show(b:Dictionary)->bool:
	return b.get("phase")=="prep" and not b.get("growth_preview",false) and not b.get("editor_preview",false)

static func marked(done:Callable,key:String)->bool:
	return done.is_valid() and bool(done.call("mechanic."+key))

static func select(m:RefCounted,done:Callable)->Dictionary:
	var b:Dictionary=m.state.battle
	if not can_show(b) or not m.is_balance_v2() or not m.campaign.entries.has(b.level) or m.campaign.overrides.has(b.level) or m.campaign.cached_levels.has(b.level):return {}
	# Mandatory route selection is the one thing this wave cannot continue without.
	# A missed hint may be offered at a later authored revisit, not while moving.
	if b.has("counterraid_choice") and Raid.awaiting(b) and not b.has("counterraid_order") and not marked(done,"counterraid"):
		return hint("counterraid","raid_note","只能拆一窝。看看哪一队更克制你的布阵，另一窝照常来。")
	if b.has("sluice_auto") and Sluice.automatic(b) and not marked(done,"auto_sluice"):
		return hint("auto_sluice","sluice_status","闸会自己开。看闸牌和亮起来的水路，再决定守哪边。")
	if b.has("outpost") and int(b.outpost.get("hp",0))>0 and not marked(done,"frontline"):
		var h:=hint("frontline","world_point","前哨能拦怪，波间自己回血，医师治不了它。它倒下也能过关。")
		h.position=Scout.point(m)+Vector2(5,-9)
		return h
	var blocked:=Grain.sealed(b)
	if not blocked.is_empty() and not marked(done,"grain_pads"):
		return hint("grain_pads","pad","暗色守位要双击花2粮解锁。蓝垫不用解锁，直接布阵。",int(blocked[0]))
	var goal:Dictionary=b.get("goal",{})
	if goal.get("kind")=="escort" and not marked(done,"escort"):
		var cart:Dictionary=goal.get("cart",{})
		var authored:bool=b.get("mechanics",{}).has("escort")
		if int(cart.get("hp",0))>0 and not cart.get("arrived",false) and (authored or int(b.wave)==1):
			return hint("escort","forecast","菜车要沿路到终点。先看它的来路，在路旁留一位守卫。")
	var actual:=Rules.lanes(m)
	var snap:Dictionary=b.get("balance_level",{})
	var waves:Array=snap.get("waves",[])
	var wi:int=b.wave
	if not marked(done,"route_turn") and actual.size()==1 and rotating(waves,wi,actual[0]):
		return hint("route_turn","forecast","这波换了入口。看亮起的路线，再把守卫挪过去；合流处也能守两边。")
	if not marked(done,"paired_telegraph"):
		var pairs:=paired(m.wave_queue())
		if not pairs.is_empty():
			return hint("paired_telegraph","forecast","鼹鼠先钻，果壳随后。路后留人等鼹鼠出土，也可打断它下潜。",int(pairs.lane))
	return {}

static func rotating(waves:Array,wi:int,lane:int)->bool:
	if waves.size()<3 or wi<1 or wi>=waves.size():return false
	var prior:=-1;var distinct:={}
	for wave in waves:
		var lanes:={}
		for s in wave.spawns:lanes[int(s.lane)] = true
		if lanes.size()!=1:return false
		var now:int=lanes.keys()[0]
		if prior==now:return false
		prior=now;distinct[now]=true
	return distinct.size()>1 and waves[wi].spawns[0].lane==lane

static func paired(queue:Array)->Dictionary:
	for s in queue:
		if s.enemy!="burrow_mole":continue
		for t in queue:
			if t.lane==s.lane and t.enemy=="shell_thrower" and int(t.at_tick)-int(s.at_tick) in range(20,36):
				return {"lane":int(s.lane),"mole":int(s.at_tick),"thrower":int(t.at_tick)}
	return {}

static func cache_stamp(b:Dictionary)->Array:
	return [b.get("id",""),b.get("wave",-1),b.get("phase",""),b.get("balance_level",{}).get("content_revision",0),
		b.get("outpost",{}).get("hp",-1),b.get("grain_sealed_pads",[]).duplicate(),
		b.get("counterraid_order",""),b.get("counterraid_choice",""),b.get("sluice_auto",0),
		b.get("goal",{}).get("cart",{}).get("arrived",false)]
