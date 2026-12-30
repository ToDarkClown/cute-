extends RefCounted

## Private neutral snapshot. Never holds a reference to a game session, wallet or profile.
const Balance = preload("res://scripts/garden_guard/s5_balance.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")
const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const Pads = preload("res://scripts/garden_guard/s7_grain_pads.gd")
const RangeRules = preload("res://scripts/garden_guard/m14/generated/core/m45_effective.gd")
const Growth = preload("res://scripts/garden_guard/m14/generated/core/m45_v5_growth.gd")
const Routes = preload("res://scripts/garden_guard/m14/generated/core/rework_route_catalog.gd")
const Draft = preload("res://scripts/garden_guard/m14/generated/core/m8_draft_rules.gd")
const Card = preload("res://scripts/garden_guard/m14/generated/core/m9_guard_card_data.gd")
const Rules = preload("res://scripts/garden_guard/m14/generated/core/m9_campaign_rules.gd")
const Forms = preload("res://scripts/garden_guard/m14/generated/core/m8_form_view.gd")
const ROOT = "res://data/m14/runtime/campaign_codex/"
const STAGES = ["原形", "一进", "超级进化"]
var is_m11:=false
var is_m12:=false
var theme_rows:Dictionary={}
var skill_quote:=""
var control_waves:=false
var campaign_index:Dictionary={}
var live_quotes:Dictionary={}
const Badges=preload("res://scripts/garden_guard/m14/generated/core/m10_route_badge.gd")
var art := Art.new()
var state := {"battle":{"tactics_revision":1}}
var index: Dictionary
var notes: Dictionary
var paths: Dictionary
var tabs: Array = [[], [], [], []]
var price: int
var hz: float

func _init() -> void:
	index = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "index.json"))
	notes = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "notes.json"))
	var config := Balance.authored_config(Balance.CAMPAIGN_S7_1B).duplicate(true)
	config.single_block_rules = Balance.single_block_config().duplicate(true)
	state.battle.balance_snapshot = config
	hz = float(config.simulation_hz)
	price = int(Growth.rules().cost_each)
	paths = Routes.all(true).duplicate(true)
	Draft.install(paths)
	for g in config.guardians:
		var ids: Array = []
		for rid in paths:
			if paths[rid].actor == g.id:
				ids.append(rid)
		tabs[0].append({"id":g.id, "name":g.name, "routes":ids})
	for e in config.enemies:
		_add_enemy(e.id)
	for id in Balance.SUPPORT_ENEMIES + [Balance.SHELL_THROWER, Balance.CHESTNUT]:
		_add_enemy(id)
	for gid in index.bosses:
		var map_data := preload("res://scripts/garden_guard/m14/resource_catalog.gd").read_map(gid)
		if map_data.is_empty():
			tabs[2].append({"id":gid, "name":"波表校验失败"})
			continue
		var s: Dictionary = map_data.goal.special
		var boss: Dictionary = s.boss.duplicate()
		if Mechanics.BOSS_TACTICS.has(boss.id):
			boss.tactics_revision = Mechanics.TACTICS_REVISION
		var spec := Mechanics.boss_spec(boss, Balance.regional_boss_block_mode_for_level(gid, boss.id), gid)
		var p: Array = index.bosses[gid]
		var description: String = spec.description
		if "low_fog" not in s.rules:
			description = description.replace("低雾会削弱远程物理攻击。", "")
		tabs[2].append({"id":gid,"name":spec.name,"actor":boss.id,"base":description,
			"hp":spec.get("hp",boss.hp),"wave":s.boss_wave,"lane":int(s.boss_lane)+1,"end":s.cleanup_wave,
			"warn":p[1],"effect":notes.patterns[p[0]]})
	for id in notes.goals:
		var row: Array = notes.goals[id]
		var detail: String = row[1]
		if id == "seal":
			detail = detail % Pads.COST
		if id == "evolution":
			detail = detail % price
		tabs[3].append({"id":id,"name":row[0],"detail":detail,"tip":row[2],"levels":index.levels[id]})

func lookup(rows: Array, id: String) -> Dictionary:
	for row in rows:
		if row.id == id:
			return row
	return {}

func _add_enemy(id: String) -> void:
	var e := Balance.definition(self, id, false).duplicate(true)
	e.skill = Balance.codex_enemy_skill(id, e.skill)
	e.tip = Balance.codex_enemy_counter(id, e.counter)
	e.levels = index.enemies.get(id, [])
	tabs[1].append(e)

func guard(actor: String, rid: String, stage: int) -> Dictionary:
	var d := Balance.definition(self, actor).duplicate(true)
	if is_m11 and actor=="longneck":d.cost=int(live_quotes.get(actor,{}).get("basic_cost",d.cost))
	if actor == "claude":
		d.cost = Rules.CAT_COST
	if actor == "mushroom":
		d.cost = Balance.CAMPAIGN_MUSHROOM_COST
	d.radius = RangeRules.radius_for(actor, d.radius)
	d = Growth.stats_at(d, actor, rid, stage, 0)
	d.output = "术式" if d.damage_type == "arcane" else "物理"
	d.power = str(d.damage)
	d.base = Card.BASE[actor]
	match actor:
		"bell":
			d.output = "铃声"
			d.power = "护盾" if rid == "bell_watch" else "加速"
			# M8Support.bells uses a separate clock, also used by Card.values.
			d.interval_ticks = 80 if rid == "bell_watch" else 60
		"healer":
			d.output = "治疗"
			d.power = str(d.heal)
		"claude":
			d.output = "单枚火萝卜总伤害" if is_m11 else "火伤预算"
			d.base += " 数值包含直击和两跳地火。"
		"fog":
			d.base += " 薄雾减速 %d%%，减速取强。" % roundi(d.slow*100)
	if rid in ["bell_watch","deepseek_pool"]:
		d.base = str(paths[rid].base)
	if actor in ["bigmouth", "healer", "longneck", "mushroom"]:
		d.base += " " + Balance.codex_guardian_skill(actor, d, d)
	if is_m12:
		d.name=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(d.name)
		d.base=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(d.base)
	return d

func clips(actor: String, rid: String = "", stage: int = 0) -> SpriteFrames:
	if stage > 0:
		var key:="%s:%d"%[rid,stage]
		# As in Forms.actual_clips: the M12 replacement must load the new
		# registered art, never silently fall back to the historical form.
		if is_m12 and Forms.m12_replaces(key):
			if bool(Engine.get_meta("garden_guard_player",false)) and rid in ["bigmouth_bump","bigmouth_cover"]:
				return load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").clips(key,true)
			return load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").clips(key)
		return Forms.clips(key)
	return art.battle_frames(actor)


# Snapshot only numbers and text. The book never keeps a session reference.
func bind_m11(m)->void:
	is_m11=true
	is_m12=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").on(m)
	if is_m12:
		theme_rows=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").levels()
		art=load("res://scripts/garden_guard/m14/generated/core/m12_corgi_library.gd").new()
	skill_quote=preload("res://scripts/garden_guard/m14/generated/core/m11_skill_rules.gd").price_note(m.state.battle)
	control_waves=false
	var fresh:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"m11_index.json"))
	if fresh is Dictionary and fresh.get("schema")=="m11.handbook/1" and preload("res://scripts/garden_guard/m14/resource_catalog.gd").verify_registry() and fresh.get("levels",{}).size()==300:
		var course:Dictionary=preload("res://scripts/garden_guard/m14/resource_catalog.gd").read_map("G003").get("wave",{})
		if course.get("revision")=="m16.double-corgi/2":
			var entry:Dictionary={"waves":[],"by_actor":{},"branch_waves":[]}
			for wave:Dictionary in course.waves:
				var counts:Dictionary={}
				for spawn:Dictionary in wave.spawns:
					counts[spawn.enemy]=counts.get(spawn.enemy,0)+1
				entry.waves.append(counts)
				entry.branch_waves.append({})
				for actor in counts:entry.by_actor.get_or_add(actor,[]).append(entry.waves.size())
			fresh.levels.G003=entry
		campaign_index=fresh
	else:push_error("M11 handbook and wave registry do not match")
	for row:Dictionary in tabs[0]:
		if is_m12:row.name=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(row.name)
		var current:Dictionary=m.stats(row.id)
		live_quotes[row.id]={"basic_cost":int(m.m11_packet.get("economy",{}).get("longneck_cost",current.cost)) if row.id=="longneck" else int(current.cost),"cost":int(current.cost),"hp":int(current.hp),"radius":roundi(float(current.radius))}
	for rid:String in paths:
		var live:Dictionary=m.route_info(rid)
		if not live.is_empty():paths[rid]=live.duplicate(true)
	preload("res://scripts/garden_guard/m14/generated/core/m11_copy.gd").route_copy(paths)
	if bool(Engine.get_meta("garden_guard_player",false)):
		var words=preload("res://scripts/garden_guard/campaign_player_words.gd")
		words.install_corgi_routes(paths)
		for rid:String in words.CORGI_ROUTES:
			notes.pairs[rid]=words.CORGI_ROUTES[rid].pair
	for row:Dictionary in tabs[1]:
		row.levels=index.enemies.get(row.id,[]) if control_waves else campaign_index.get("appearances",{}).get(row.id,[])
		if row.id=="clover_medic":row.skill="能治疗同路来客，也能自救。看到叶帽发亮，可打断备药。"
	for row:Dictionary in tabs[3]:
		if row.id=="hunt":
			row.detail="点击木箱、草堆或宝箱，射程内的空闲远程守卫会集火；有来客时先回防。胜利后结算新找到的奖励。"
			row.tip="远程守卫兼顾来路和宝物。大件宝物击破后能腾出四格。"
		if row.id=="evolution":row.detail="免费选方向后，本局同类共享能力。备战时每只守卫单独花4粮进化，再花4粮超级进化。"
		if row.id=="evolution" and bool(Engine.get_meta("garden_guard_player",false)):
			row.tip="柯基选方向时还不会第三击。花4粮后，打中三下就肩撞或盾击；再花4粮强化同一路。"
		if is_m12:
			if row.id=="dual":row.detail="依两筐实际位置分别标为左筐、右筐或上筐、下筐。任一耗尽即失守；两筐都要保护。"
			if row.id=="escort":row.detail="按本关实际波次计划护送菜车，分段前进或驻守。通关还需守住仓库。"
			if row.id=="outpost":
				var reward:=int(preload("res://scripts/garden_guard/m14/generated/core/m45_treasure_reward.gd").policy().outpost.survive_and_win)
				row.detail=(preload("res://scripts/garden_guard/campaign_player_words.gd").outpost_rule(reward) if m.has_method("m14_pending") else "守住仓库即可通关；保护前哨并通关额外获%d模拟金币，不能重复领取。"%reward)+"前哨波后自行恢复，医师无法治疗。"
			if row.id=="hunt" and m.t10_r2_hunt:
				row.detail="点宝物，让够得到它的空闲守卫帮忙。柯基要贴近，医师和铃铛会优先照顾队友。胜利后结算奖励。"
				row.tip="宝物碎了就能腾出空地；大件占四格。"
			row.detail=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(row.detail)
			row.tip=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(row.tip)
	if is_m12:
		for row:Dictionary in tabs[1]:
			row.skill=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(row.skill)
			row.tip=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(row.tip)
		for rid:String in paths:
			for field:String in ["name","base","up","up2"]:
				if paths[rid].has(field):paths[rid][field]=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(str(paths[rid][field]))
			if notes.pairs.has(rid):notes.pairs[rid]=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").player_copy(str(notes.pairs[rid]))

func level_caption(gid:String)->String:
	var row:Dictionary=theme_rows.get(gid,{})
	return gid if row.is_empty() else gid+" · "+str(row.name)

func level_query(term:String)->String:
	var upper:=term.strip_edges().to_upper()
	if theme_rows.has(upper):return upper
	for gid in theme_rows:
		if term.strip_edges()==str(theme_rows[gid].name):return gid
	return upper

func badge(rid:String)->Texture2D:
	if not Badges.ICONS.has(rid) or Badges.sheet()==null:return null
	var i:int=Badges.ICONS[rid]
	var icon:=AtlasTexture.new()
	icon.atlas=Badges.sheet()
	icon.region=Rect2(i%8*64,(i/8)*64,64,64)
	return icon
