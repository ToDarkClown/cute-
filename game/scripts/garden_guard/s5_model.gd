extends "res://scripts/garden_guard/s4_frozen/s4_model.gd"
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const Companion=preload("res://scripts/garden_guard/s5_companion.gd")
const BossKey=preload("res://scripts/garden_guard/s5_boss_key.gd")
const S5Combat=preload("res://scripts/garden_guard/s5_combat_v2.gd")
const ACTIVE_SKILL_FOOD_COST=2
const ACTIVE_SKILLS={
	"whistle_focus":{"damage":24,"penetration":60,"seconds":6},
	"radish_aid":{"heal":32},
	"bean_bomb":{"damage":36,"radius":120,"max_targets":12},
	"radish_decoy":{"duration_ticks":60,"radius":112,"max_targets":6},
	"grass_hedge":{"duration_ticks":80,"radius":104,"max_targets":6},
}
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const RouteUpgrades=preload("res://scripts/garden_guard/s5_route_upgrades.gd")
const Progress=preload("res://scripts/garden_guard/s5_progress.gd")
const Growth=preload("res://scripts/garden_guard/s7_growth.gd")
const Cosmetics=preload("res://scripts/garden_guard/s5_cosmetics.gd")
const Garden=preload("res://scripts/garden_guard/s5_garden.gd")
const S7_1B_CROPS := {
	"leafy": {"main_food": 1, "fertile_food": 0},
	"daikon": {"main_food": 4, "fertile_food": 1},
	"edamame": {"main_food": 7, "fertile_food": 1},
	"carrot": {"main_food": 1, "fertile_food": 1},
	"tomato": {"main_food": 3, "fertile_food": 2},
	"pumpkin": {"main_food": 6, "fertile_food": 2},
}
var cosmetic_shop = Cosmetics.new()
const Economy = preload("res://scripts/garden_guard/economy/rules.gd")
const Wallet = preload("res://scripts/garden_guard/economy/wallet.gd")
var economy_persist: Callable
var economy_dev: RefCounted
const Campaign=preload("res://scripts/garden_guard/s5_campaign_catalog.gd")
var campaign: RefCounted
var classic_levels: Dictionary={}
var starting_snapshot: Dictionary={}
var s5: Dictionary
var s4_data: Dictionary
var legacy_combat: RefCounted
var geometry_route: Dictionary = {}
var geometry_map: Dictionary = {}
var lane_lengths=[]
var balance_stats_cache={}
var balance_stats_key=""
var balance_stats_ranks: Dictionary = {}
var wave_end_survivors: Variant = null
var finishing_wave := false
var terminal_payment_pending := false
var allow_campaign_defeat_rewards := true
var growth_context: Dictionary = {}
var growth_values: Dictionary = {}

func _init() -> void:
	super()
	old_data=normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/s2_frozen/content.json")))
	s4_data=normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/s4_frozen/content.json")))
	data=normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json")))
	for id in Garden.NEW_CROPS:
		var crop_spec: Dictionary = Garden.NEW_CROPS[id].duplicate()
		crop_spec.id = id
		data.crops.append(crop_spec)
		rules.camp.crop_materials[id] = id
	for crop_spec in data.crops:
		crop_spec.merge(Garden.BATTLE_HARVESTS[crop_spec.id], true)
	s5=normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_rules.json")))
	for actor in Balance.GUARDIAN_DISPLAY_NAMES:
		lookup(data.guardians,actor).name=Balance.GUARDIAN_DISPLAY_NAMES[actor]
	apply_feedback_balance()
	campaign=Campaign.new();campaign.install(self)
	rules.wishes+=s5.wishes_added;rules.forms+=s5.forms_added
	camp_goals=Companion.new(self);legacy_combat=combat;combat=S5Combat.new(self);state=fresh()
func apply_feedback_balance() -> void:
	var bigmouth=lookup(data.guardians,"bigmouth")
	bigmouth.cost=2
	bigmouth.damage=3
	bigmouth.interval_ticks=32
	bigmouth.role="近战迎击"
	lookup(s5.tools,"whistle_focus").name="哨声突击"

func fresh() -> Dictionary:
	var s = super.fresh()
	# The write counter is monotonic for the profile on disk. Replacing the
	# live state must never make the next save look older than the last one.
	s.save_sequence = maxi(int(state.get("save_sequence", 0)), 0)
	migrate_settings(s.settings)
	s.schema_version = 5
	s.content_version = "GG1.3.0-s5"
	Companion.install_s5(s, true)
	Garden.install(s)
	Progress.install(s)
	Growth.install(s.profile)
	Cosmetics.install(s.profile)
	Wallet.initialize(s.profile, true)
	s.profile.campaign_recruits = campaign.progression.initial.duplicate() if campaign != null else ["bigmouth", "healer"]
	return s
func crop(id: String) -> Dictionary:
	if not state.battle.is_empty() and not is_s5() and not Garden.NEW_CROPS.has(id):
		return lookup(active_data().crops, id)
	var spec := super.crop(id)
	if is_s5() and state.battle.get("campaign_snapshot", {}).get("level", {}).get("farm_revision") == Balance.CAMPAIGN_S7_1B and S7_1B_CROPS.has(id):
		spec = spec.duplicate()
		spec.merge(S7_1B_CROPS[id], true)
	return spec
func crop_name(id: String) -> String:
	return Garden.crop_name(id)
func is_s5() -> bool:return state.battle.get("ruleset","")=="S5"
func is_s4() -> bool:return state.battle.get("ruleset","S5") in ["S4","S5"]
func is_s3() -> bool:return state.battle.get("ruleset","S5") in ["S3","S4","S5"]
func active_data() -> Dictionary:return data if is_s5() or state.battle.is_empty() else s4_data if is_s4() else s3_data if is_s3() else old_data
func is_balance_v2() -> bool:return Balance.active(self)
func definition(actor: String, guardian: bool = true) -> Dictionary:
	if state.battle.is_empty() or is_balance_v2():
		var entry := Balance.definition(self,actor,guardian)
		if guardian and state.battle.get("form","") == "route_recruit" and not entry.is_empty():
			entry = entry.duplicate()
			entry.cost = maxi(1, entry.cost - 1)
		return entry
	return lookup(active_data().guardians if guardian else active_data().enemies,actor)
func guardian_ids_by_food() -> Array:
	var costs := {}
	for guardian in data.guardians:
		var current := definition(guardian.id)
		costs[guardian.id] = stats(guardian.id).cost if not current.is_empty() else guardian.cost
	return Balance.guardian_ids_by_food(costs)
func level(id: String = "") -> Dictionary:
	if id.is_empty() and is_balance_v2() and state.battle.has("balance_level"):return state.battle.balance_level
	if not starting_snapshot.is_empty() and (id.is_empty() or id==starting_snapshot.level.id):return starting_snapshot.level
	if id.is_empty() and state.battle.get("campaign_snapshot") is Dictionary and state.battle.campaign_snapshot.get("level") is Dictionary:return state.battle.campaign_snapshot.level
	var target: String = id if not id.is_empty() else state.battle.get("level","L01")
	if campaign!=null and campaign.is_campaign(target):return campaign.level(target)
	if not id.is_empty() and Balance.tuning().classic.has(id):
		if not classic_levels.has(id):
			var revised:=lookup(data.levels,id).duplicate(true)
			Balance.WaveTuning.apply(revised,Balance.tuning())
			classic_levels[id]=revised
		return classic_levels[id]
	return lookup(data.levels if not id.is_empty() else active_data().levels,target)
func lookup(items: Array, id: String) -> Dictionary:
	# The inherited mission setup also looks up S5 maps through data.levels.
	if id.begins_with("G") and campaign!=null and is_same(items,data.levels) and campaign.is_campaign(id):
		return campaign.level(id)
	return super.lookup(items,id)

func map_data() -> Dictionary:
	if is_s5() and state.battle.has("route"):
		# Routes are replaced atomically on mission changes. No deep copy in
		# per-enemy movement, targeting, or range previews.
		if not is_same(geometry_route,state.battle.route):
			geometry_route=state.battle.route
			var map_spec := lookup(data.maps, state.battle.map)
			geometry_map = (lookup(data.maps, "M01") if map_spec.is_empty() else map_spec).duplicate(true)
			geometry_map.paths=geometry_route.lanes;geometry_map.pads=geometry_route.pads;geometry_map.facility_path_fraction=[.4,.6]
			lane_lengths=[]
			for path in geometry_map.paths:
				var length=0.0
				for i in range(1,path.size()):length+=Vector2(path[i][0]-path[i-1][0],path[i][1]-path[i-1][1]).length()
				lane_lengths.append(length)
		return geometry_map
	return lookup(active_data().maps,state.battle.get("map","M01"))
func path_length(lane: int) -> float:
	if not is_s5():return super.path_length(lane)
	map_data();return lane_lengths[lane]
func migrate(old: Dictionary) -> Dictionary:
	if old.get("schema_version",0)==5:
		var current: Dictionary=normalize(old.duplicate(true))
		migrate_settings(current.settings)
		Companion.install_affection(current.camp)
		Garden.install(current)
		Progress.install(current)
		if not current.profile.has("growth_ranks"):
			camp_goals.migrate_plot_automation(current.camp)
		Growth.install(current.profile)
		Cosmetics.install(current.profile)
		cosmetic_shop.migrate_fieldwear(current.profile)
		if not current.profile.has("economy_version"):
			var active: Dictionary = current.camp.activity
			if not active.is_empty():
				active.economy_legacy = true
			var balance: int = current.profile.coins
			if balance > Wallet.MAX_BALANCE / int(Economy.config().legacy_multiplier):
				return {}
			Wallet.initialize(current.profile, false)
		var activity: Dictionary = current.camp.activity
		if activity.get("kind") == "play_pea" and activity.get("version", 1) < 4:
			# The old bowl and the orchard use different coordinates and seed types.
			# Carry the session identity, score and used time into the orchard.
			var orchard := Companion.Arcade.new_game("play_pea", int(activity.rng), activity.easy)
			for key in ["id", "actor", "score", "elapsed", "economy_legacy", "economy_ms",
					"economy_credit", "economy_checkpoint", "economy_attempt"]:
				if activity.has(key):
					orchard[key] = activity[key]
			orchard.ready_for = 0.0
			orchard.stage = Companion.Arcade.SeedCatalog.stage_at(orchard.elapsed)
			current.camp.activity = orchard
			activity = orchard
		elif activity.get("kind") in Companion.Arcade.NAMES and activity.kind != "play_pea":
			if activity.get("duration", 0.0) > 0.0 and activity.get("ended", false):
				var expired_bubble: bool = activity.get("end_cause") == "time" and activity.has("bubble")
				var expired_marble: bool = activity.has("marble") and activity.get("hold_result", false) \
					and float(activity.elapsed) >= float(activity.duration) - .00001 \
					and float(activity.progress) < float(activity.marble.length) \
					and not str(activity.get("economy_checkpoint", {}).get("marker", "")).begins_with("retry/")
				if expired_bubble or expired_marble:
					activity.ended = false
					activity.won = false
					activity.end_for = 0.0
					activity.feedback = ""
					activity.feedback_for = 0.0
					activity.erase("end_cause")
					activity.erase("hold_result")
					activity.events = activity.events.filter(func(event): return event.kind != "finish")
			activity.duration = 0
		Companion.Arcade.Slots.migrate_fruit(current.camp)
		activity = current.camp.activity
		preserve_campaign_permissions(current.profile)
		install_campaign_recruits(current.profile)
		# Modal pauses are transient across application restarts.
		if not activity.is_empty():
			activity.paused = false
		return current
	var s=super.migrate(old);Companion.install_s5(s,false);s.schema_version=5;s.content_version="GG1.3.0-s5"
	migrate_settings(s.settings)
	Garden.install(s)
	if not s.battle.is_empty() and not s.battle.has("ruleset"):s.battle.ruleset="S4"
	var previous=state;state=s;grant_s5();Progress.install(s);Cosmetics.install(s.profile);state=previous
	camp_goals.migrate_plot_automation(s.camp)
	Growth.install(s.profile)
	Wallet.initialize(s.profile, false)
	preserve_campaign_permissions(s.profile)
	install_campaign_recruits(s.profile)
	return s
func migrate_settings(settings: Dictionary) -> void:
	# The retired rig stored its own selection. The current picker persists
	# typing_companion_id independently of that migration and the camp actor.
	settings.erase("typing_actor")
	if not settings.has("typing_key_feedback"):
		settings.typing_key_feedback = true
	if settings.get("boss_key") == BossKey.LEGACY_DEFAULT:
		settings.boss_key = BossKey.DEFAULT.duplicate()

func grant_s5() -> void:
	if s5==null:return
	grant_s3()
	if not state.profile.has("coins"):grant_points()
	for t in s5.tools:
		if t.id in ["bean_bomb","grass_hedge"]:continue
		if (t.unlock_after==null or t.unlock_after in state.profile.cleared) and not t.id in state.profile.tools:state.profile.tools.append(t.id)
func report_economy_rejection(reason: String) -> void:
	if economy_dev != null:
		economy_dev.reject(reason)

func commit_economy(before: Dictionary) -> bool:
	if not economy_persist.is_valid() or economy_persist.call():
		if economy_dev != null:
			economy_dev.observe_committed(state, before)
		return true
	if economy_dev != null:
		economy_dev.pending_arcade.clear()
		economy_dev.reject("save_failed")
	rollback_economy(before)
	last_error = "保存失败，交易已撤销"
	return false

## Keep the top-level objects stable for controllers holding the model state,
## then put every field back exactly as it was before the transaction started.
func rollback_economy(before: Dictionary) -> void:
	for key in ["profile", "camp", "battle"]:
		var live: Dictionary = state[key]
		live.assign(before[key])
		before[key] = live
	state.assign(before)

func add_coins(amount: int) -> void:
	var before := state.duplicate(true)
	var count := int(state.profile.economy.totals.get("legacy", {}).get("count", 0))
	var result := Wallet.balance_change(state.profile, amount, "legacy", "legacy/%d" % (count + 1))
	if result.ok:
		commit_economy(before)

## Buy one cosmetic and put it on in a single transaction. The purchase and the
## outfit change share one snapshot, so a failed apply or a failed save leaves
## neither the wallet nor the worn look half-updated.
func buy_and_equip_cosmetic(id: String, target: String, outfit: Dictionary) -> String:
	var before := state.duplicate(true)
	var problem: String = cosmetic_shop.purchase(state.profile, id, state.camp.materials)
	if not problem.is_empty():
		if economy_dev != null and problem != "购买未完成":
			report_economy_rejection("purchase_blocked")
		return problem
	problem = cosmetic_shop.apply_outfit(state.profile, target, outfit)
	if not problem.is_empty():
		rollback_economy(before)
		return problem
	return "" if commit_economy(before) else last_error

func buy_cosmetic(id: String) -> String:
	var before := state.duplicate(true)
	var problem: String = cosmetic_shop.purchase(state.profile, id, state.camp.materials)
	if not problem.is_empty():
		if economy_dev != null and problem != "购买未完成":
			report_economy_rejection("purchase_blocked")
		return problem
	return "" if commit_economy(before) else last_error

func talent_price(id: String) -> int:
	return int(Growth.level(id, 1).get("cost", 0))

func talent_gate(id: String) -> String:
	return Growth.level(id, 1).get("gate", "")

func preserve_campaign_permissions(profile: Dictionary) -> void:
	if profile.has("campaign_recruits"):
		return
	profile.campaign_legacy_systems = {
		"tools": profile.tools.duplicate(),
		"crops": profile.crops.duplicate(),
		"third_plot": profile.third_plot,
	}

func install_campaign_recruits(profile: Dictionary) -> void:
	if not profile.has("campaign_recruits"):
		profile.campaign_recruits = profile.unlocked.duplicate()
	if campaign == null:
		return
	for actor in campaign.progression.recruit_after:
		if campaign.progression.recruit_after[actor] not in profile.cleared:
			continue
		if actor not in profile.campaign_recruits:
			profile.campaign_recruits.append(actor)
		if actor not in profile.unlocked:
			profile.unlocked.append(actor)

func can_recruit(actor: String) -> bool:
	return actor in state.battle.get("campaign_recruits", state.profile.unlocked)

func placement_error(actor: String, pad: int, moving_id: int = -1) -> String:
	if not can_recruit(actor):
		return "守卫尚未解锁 · " + guard_unlock_hint(actor)
	return super.placement_error(actor, pad, moving_id)

func escort_lane() -> int:
	return mini(1, map_data().paths.size() - 1)

func guard_unlock_hint(actor: String) -> String:
	if campaign != null and campaign.is_campaign(state.battle.get("level", "")):
		var gate: String = campaign.progression.recruit_after.get(actor, "")
		return "通关 " + gate + " 解锁" if not gate.is_empty() else "初始开放"
	return companion_unlock_hint(actor)

func companion_unlock_hint(actor: String) -> String:
	if actor in ["deepseek","claude"]:return "天赋树解锁"
	return "通关 "+unlock_requirement(actor)+" 解锁"

func talent_tree_status(id: String) -> String:
	return Growth.offer(state.profile, id).get("reason", "未知天赋")

func buy_tree_talent(id: String) -> bool:
	if Growth.items().get(id, {}).get("kind") != "talents":
		return false
	return buy_growth(id, Growth.rank(state.profile, id) + 1)

func buy_growth(id: String, target: int) -> bool:
	var p: Dictionary = state.profile
	var offer := Growth.offer(p, id)
	last_error = offer.get("reason", "未知成长项目")
	if offer.is_empty() or not offer.ready or target != offer.rank + 1:
		if last_error.is_empty():
			last_error = "请按顺序购买当前等级"
		report_economy_rejection("purchase_blocked")
		return false
	var item: Dictionary = Growth.items()[id]
	var source: String = {"talents": "talent", "partners": "specialization", "garden": "garden_building"}[item.kind]
	var before := state.duplicate(true)
	if not Wallet.spend(p, offer.price, source, "%s/%s/%d" % [source, id, target]).ok:
		last_error = "这一级已经结算"
		return false
	if item.kind == "talents" and target == 1:
		grant_tree_node(id)
	p.growth_ranks[id] = target
	if id == "irrigation":
		camp_goals.apply_irrigation(int(offer.next.effects.seconds))
	elif id == "caretaker" and target == 1:
		camp_goals.start_automation()
	update_achievements()
	return commit_economy(before)

func grant_tree_node(id: String) -> void:
	var node: Dictionary = Growth.items()[id]
	var p: Dictionary = state.profile
	if id not in p.tree:
		p.tree.append(id)
	p.growth_ranks[id] = maxi(1, Growth.rank(p, id))
	if node.legacy and node.has("actor") and not node.actor in p.unlocked:p.unlocked.append(node.actor)
	if node.legacy and node.has("tool") and not node.tool in p.tools:p.tools.append(node.tool)

func growth_bonus(key: String) -> int:
	if not state.battle.has("growth_ranks"):
		return 0
	var snapshot: Dictionary = state.battle.growth_ranks
	if not is_same(snapshot, growth_context):
		growth_context = snapshot
		growth_values = Growth.effects(snapshot)
	return int(growth_values.get(key, 0))

func talent(id: String) -> bool:
	if state.battle.has("tree"):return false
	return super.talent(id)

func achievement_progress() -> Dictionary:
	var p: Dictionary=state.profile
	var best: Dictionary=state.camp.get("arcade_best",{})
	var arcade_kinds := 0
	var arcade_high := 0
	for kind in Companion.Arcade.GOALS:
		var score: int=best.get(kind,0)
		if score>=Companion.Arcade.GOALS[kind][0]:arcade_kinds+=1
		if score>=Companion.Arcade.GOALS[kind][1]:arcade_high+=1
	return {
		"wins":p.settled.size(),
		"campaign":p.cleared.filter(func(id):return campaign.positions.has(id)).size(),
		"harvests":p.garden_harvests,
		"games":p.arcade_completed,
		"talents":p.tree.size(),
		"legacy_talents":p.tree.filter(func(id): return Progress.NODES.has(id)).size(),
		"arcade_kinds":arcade_kinds,
		"arcade_high":arcade_high,
	}

func update_achievements() -> void:
	var p: Dictionary=state.profile
	var progress=achievement_progress()
	for entry in Progress.ACHIEVEMENTS:
		if entry[0] in p.achievements:continue
		if entry[0] == "campaign":
			if not campaign.original_ids.all(func(id): return id in p.cleared):continue
		elif progress[entry[3]] < entry[4]:continue
		p.achievements.append(entry[0])
		p.achievement_tips.append(entry[0])

func unlock_clear(id: String) -> void:
	super.unlock_clear(id)
	if campaign!=null and campaign.is_campaign(id):
		var milestone=campaign.level(id).get("legacy_milestone","")
		if not milestone.is_empty() and not milestone in state.profile.cleared:state.profile.cleared.append(milestone);super.unlock_clear(milestone)
	grant_s5()
	if campaign != null:
		install_campaign_recruits(state.profile)

func start_mission(assist: bool = false, level_id: String = "L01", modifier: String = "", elite: bool = false, retry: bool = false) -> bool:
	if terminal_payment_pending:
		last_error = "请先保存本局结算"
		return false
	var previous=state.battle.duplicate(true)
	starting_snapshot=previous.get("campaign_snapshot",{}) if retry and previous.get("level")==level_id else {}
	if not super.start_mission(assist,level_id,modifier,elite,retry):starting_snapshot={};return false
	var b=state.battle;b.ruleset="S5";b.economy_version=Economy.VERSION;b.balance_revision="S5-1";b.seed=((state.mission_counter*2654435761)^0x53a7b19d)&0xffffffff
	b.armor_revision=1
	if retry and previous.get("ruleset")=="S5" and previous.get("level")==level_id:b.seed=previous.seed
	if retry and previous.get("growth_preview", false):b.growth_preview=true
	var custom=campaign.is_campaign(level_id)
	if custom and not retry:
		install_campaign_recruits(state.profile)
		b.campaign_recruits = state.profile.campaign_recruits.duplicate()
	elif custom and previous.has("campaign_recruits"):
		b.campaign_recruits = previous.campaign_recruits.duplicate()
	var recipe=level().get("recipe",{}) if custom else {}
	var recipe_id=recipe.id if custom else Routes.select(s5,level_id,b.seed,state.profile.route_history,level_id in state.profile.cleared)
	var variant="A"
	if retry and previous.get("ruleset")=="S5" and previous.level==level_id:recipe_id=previous.route.recipe_id;variant=previous.route.variant
	if not custom:recipe=lookup(s5.routes,recipe_id)
	b.route=Routes.resolve(recipe,variant,level().goal=="dual")
	var problem=Routes.validate(b.route)
	if not problem.is_empty():state.battle=previous;last_error=problem;starting_snapshot={};return false
	state.profile.route_history.append(recipe_id);state.profile.route_history=state.profile.route_history.slice(-24)
	b.tree=state.profile.tree.duplicate()
	b.talents=[]
	b.lane_rules="simultaneous_v1"
	b.tools=["whistle_focus","radish_aid"]
	if custom and (not retry or previous.has("campaign_systems")):
		var grandfathered: Dictionary = state.profile.get("campaign_legacy_systems", {})
		b.campaign_systems = previous.campaign_systems.duplicate(true) if retry and previous.has("campaign_systems") else {
			"facilities": not grandfathered.is_empty() or campaign.progression.facilities_after in state.profile.cleared,
			"third_plot": grandfathered.get("third_plot", false) or campaign.progression.third_plot_after in state.profile.cleared,
			"locked_crops": campaign.progression.crops_after.keys().filter(
				func(id): return campaign.progression.crops_after[id] not in state.profile.cleared and id not in grandfathered.get("crops", [])),
			"locked_tools": campaign.progression.tools_after.keys().filter(
				func(id): return campaign.progression.tools_after[id] not in state.profile.cleared and id not in grandfathered.get("tools", [])),
		}
	if not b.get("campaign_systems", {}).get("third_plot", true) and b.plots.size() == 3:
		b.plots.resize(2)
		b.plot_crops.resize(2)
	b.tool_capacity=3 if "commands" in b.tree else 2
	b.commands_left=b.tool_capacity
	b.food+=starting_food_bonus(b.tree)
	b.harvest_count=0;b.goal={"kind":level().goal,"hp":[6,6] if level().goal=="dual" else [],"cart":{"spawned":false,"hp":6,"distance":0.0,"arrived":false},"result":"pending"}
	b.seals=[];b.tool_events=[];b.reward_rng=Routes.stream(b.seed,b.level,"reward");b.report.route=recipe_id;b.report.variant=variant;b.report.tool_hits=0;b.report.push_distance=0.0;b.report.seal_shield=0;b.report.contacts=[];b.report.harvest=0;b.report.basket_damage=[];b.last_basket_used=false
	if custom:
		b.campaign_snapshot={"level":level().duplicate(true)}
		b.team_cap=b.campaign_snapshot.level.team_cap
	Balance.install(self,previous,retry)
	if custom and is_balance_v2():
		if campaign.positions.has(level_id):b.defeat_policy = 1
		var ranks := Growth.battle_ranks(state.profile)
		if not ranks.is_empty():
			b.growth_ranks = ranks
	starting_snapshot={}
	return true

func start_campaign_sample(id: String) -> bool:
	if id not in campaign.sample_ids():
		return false
	return start_campaign_preview(id)

func start_campaign_preview(id: String, all_recruits: bool = false, full_tree: bool = false, growth_profile: String = "") -> bool:
	var prior_clears: Array
	if campaign.entries.has(id):
		prior_clears = campaign.predecessors(id)
	else:
		if id not in campaign.sample_ids():
			return false
		campaign.enable_samples()
		campaign.install(self)
		var sample: Dictionary = campaign.level(id)
		if not Campaign.validate(sample).is_empty():
			return false
		prior_clears = campaign.ids().slice(0, sample.get("sample_after", 0))
	state = fresh()
	for cleared_id in prior_clears:
		state.profile.cleared.append(cleared_id)
		unlock_clear(cleared_id)
	if all_recruits:
		grant_campaign_preview_recruits()
	if full_tree:
		for talent_id in Progress.NODES:
			grant_tree_node(talent_id)
	if not growth_profile.is_empty():
		preload("res://scripts/garden_guard/s7_growth_profiles.gd").install(self, growth_profile)
	var started := start_mission(false, id)
	if started:
		state.battle.growth_preview = true
	return started

func grant_campaign_preview_recruits() -> void:
	var profile: Dictionary = state.profile
	profile.campaign_recruits = campaign.progression.initial + campaign.progression.recruit_after.keys()
	for actor in profile.campaign_recruits:
		if actor not in profile.unlocked:
			profile.unlocked.append(actor)

func starting_food_bonus(tree: Array) -> int:
	return (2 if "nurture" in tree else 0)+(1 if "pantry" in tree else 0)

func wave_queue() -> Array:
	if is_balance_v2():
		var b=state.battle
		return b.balance_level.waves[b.wave].spawns.duplicate(true) if b.wave<b.balance_level.waves.size() else []
	var queue=super.wave_queue()
	apply_progressive_armor(queue)
	# Old battles keep their original queue and cursor. Only new missions use
	# simultaneous entrances; never rewrite saved enemy positions or geometry.
	if not is_s5() or state.battle.get("lane_rules","")!="simultaneous_v1" or queue.is_empty():return queue
	if state.battle.has("campaign_snapshot"):return queue
	var first={}
	for s in queue:
		if not first.has(s.lane):first[s.lane]=s.at_tick
	# L01's original first wave has two upper-lane slimes. Split that pair
	# between the entrances without adding enemies or changing their stats.
	if first.size()==1 and queue.size()>=2:
		queue[1].lane=1-int(queue[0].lane)
		first[queue[1].lane]=queue[1].at_tick
	for i in range(queue.size()):
		queue[i].at_tick-=first[queue[i].lane];queue[i].order=i
	queue.sort_custom(func(a,c):return a.at_tick<c.at_tick if a.at_tick!=c.at_tick else a.order<c.order)
	return queue
func armor_percent() -> int:
	var number: int=armor_stage_index()
	if number<3:return 0
	return mini(65,10+(number-3)*2)

func armor_stage_index() -> int:
	var id: String=state.battle.level
	return id.substr(1).to_int()+(9 if id.begins_with("C") else 0)

func apply_progressive_armor(queue: Array) -> void:
	if not is_s5() or state.battle.get("armor_revision",0)!=1 or queue.is_empty():return
	var count: int=ceili(queue.size()*armor_percent()/100.0)
	var number: int=armor_stage_index()
	# Even spacing avoids an armored opening pack and consumes no gameplay RNG.
	for i in range(queue.size()):
		var armored: bool=(i+1)*count/queue.size()>i*count/queue.size()
		queue[i].armor_bonus=(2 if number>=31 and i%3==0 else 1) if armored else 0

func enemy_armor(enemy: Dictionary) -> int:
	if is_balance_v2():return int(definition(enemy.actor,false).physical_resist_pct)+int(enemy.get("throw_armor",0))
	return int(definition(enemy.actor,false).get("armor",0))+int(enemy.get("armor_bonus",0))

func equip_tools(tools: Array) -> bool:
	var b=state.battle
	if not is_s5() or b.started or tools.size()!=2 or tools[0]==tools[1]:return false
	for id in tools:
		if not id in state.profile.tools:return false
	b.tools=tools.duplicate();return true
func facility_position(slot: int) -> Vector2:
	if not is_s5():return super.facility_position(slot)
	var cells: Array=level().get("recipe",{}).get("facility_cells",[])
	if slot < cells.size():
		var point := Routes.point(cells[slot])
		return Vector2(point[0], point[1])
	return enemy_position({"lane":slot,"distance":path_length(slot)*(.4 if slot%2==0 else .6)})
func facilities_open() -> bool:
	return state.battle.get("campaign_systems", {}).get("facilities", true)

func tool_open(id: String) -> bool:
	return id not in state.battle.get("campaign_systems", {}).get("locked_tools", [])

func equip_facility(slot: int,id: String) -> bool:
	if not facilities_open():
		last_error = "首通 " + campaign.progression.facilities_after + " 后开放路线设施"
		return false
	if not is_s5():return super.equip_facility(slot,id)
	var b=state.battle
	if b.phase!="prep":last_error="准备期才能布设设施";return false
	if slot<0 or slot>=b.route.paths.size():last_error="这条路线不存在";return false
	var proposed=b.facilities.duplicate(true);var existing={};var total=b.food
	for f in proposed:
		total+=f.paid
		if f.slot_id==slot:existing=f
	if not existing.is_empty() and existing.facility_id==id:last_error="这条路已经布设该设施";return false
	if existing.is_empty() and id.is_empty():last_error="这条路没有设施可撤下";return false
	if not existing.is_empty():proposed.erase(existing)
	if not id.is_empty():
		if lookup(data.facilities,id).is_empty():last_error="未知设施";return false
		proposed.append({"slot_id":slot,"facility_id":id,"wave_id":b.wave,"state":"armed","trigger_event":"","paid":0})
	proposed.sort_custom(func(a,c):return a.slot_id<c.slot_id)
	var discount=talent("discount") and not b.talent_used.has("discount")
	for f in proposed:f.paid=maxi(1,facility_cost(f.facility_id)-(1 if discount else 0));discount=false;total-=f.paid
	if total<0:last_error="粮不足，设施未改变";return false
	b.food=total;b.facilities=proposed;last_error="";return true
func facility_cost(id: String) -> int:
	var cost: int = lookup(data.facilities,id).cost
	return maxi(1,cost - int(state.battle.get("form","") == "route_facility"))
func stats(actor: String) -> Dictionary:
	if state.battle.is_empty() or is_balance_v2():
		var b=state.battle
		var snapshot: Dictionary = b.get("balance_snapshot", {})
		var revision: String = snapshot.get("stat_revision", snapshot.get("tuning_revision", ""))
		var key=str(b.get("id",""))+"/"+revision+"/"+b.get("form","")+"/"+str(b.get("tree",[]).hash())+"/"+str(b.get("upgrades",[]).hash())
		if key!=balance_stats_key or (b.has("growth_ranks") and not is_same(b.growth_ranks, balance_stats_ranks)) or (not b.has("growth_ranks") and not balance_stats_ranks.is_empty()):
			balance_stats_key=key
			balance_stats_ranks=b.get("growth_ranks", {})
			balance_stats_cache.clear()
		if not balance_stats_cache.has(actor):balance_stats_cache[actor]=Balance.stats(self,actor)
		return balance_stats_cache[actor].duplicate()
	if not is_s5():return super.stats(actor)
	var d=super.stats(actor)
	# S5 feedback balance; the approved content file and all legacy rules stay frozen.
	d.radius+={"bigmouth":32,"healer":-50,"longneck":-60,"fog":-20,"mushroom":-40,"bell":-20,"deepseek":-40,"claude":-40}.get(actor,0)
	if actor in ["longneck","mushroom"]:d.damage+=1
	var tree: Array=state.battle.get("tree",[])
	if "roots" in tree:d.radius+=8
	if "watch" in tree:
		if actor=="bigmouth":d.damage+=1
		if actor=="healer":d.heal+=1
	if actor in ["longneck","mushroom","deepseek","claude"]:
		if "reach" in tree:d.radius+=12
		if "strike" in tree:d.damage+=1
	match actor:
		"deepseek":
			d.push=mini(80,48+(16 if "tidal_push" in state.battle.upgrades else 0))
			if "tide_reach" in tree:d.radius+=12
			if "tide_damage" in tree:d.damage+=1
			if "tide_health" in tree:d.hp+=2
		"claude":
			if "paper_reach" in tree:d.radius+=12
			if "paper_damage" in tree:d.damage+=1
			if "paper_health" in tree:d.hp+=2
		"bigmouth":
			if "front_guard" in tree:d.hp+=2
	return d
func guardian_stats(g: Dictionary) -> Dictionary:
	var d=stats(g.actor)
	if is_s5() and "highground" in level().enabled_terrain and g.pad==state.battle.route.highground_pad and g.actor in ["longneck","mushroom","deepseek","claude"]:d.radius+=32
	return d
func effective_interval(g: Dictionary) -> int:
	if is_balance_v2():return Balance.interval(self,g)
	if not is_s5():return super.effective_interval(g)
	var base=float(definition(g.actor).get("interval_ticks",1));var multiplier=1.0
	if g.actor=="deepseek" and "tide_speed" in state.battle.get("tree",[]):base-=2
	for id in state.battle.upgrades:
		var u=lookup(data.upgrades,id)
		if u.get("target")==g.actor and u.get("stat")=="cooldown_multiplier":multiplier*=u.amount
	if g.buff_until>state.battle.tick:multiplier*=g.buff_multiplier
	if "highground" in level().enabled_terrain and g.pad==state.battle.route.highground_pad and g.actor in ["longneck","mushroom","deepseek","claude"]:multiplier*=1.1
	return maxi(1,int(round(base*multiplier)))
func apply_preset(slot: int, fill: bool = false) -> bool:
	if state.battle.has("campaign_recruits") and slot >= 0 and slot < state.profile.presets.size():
		for unit in state.profile.presets[slot].get("units", []):
			if not can_recruit(unit.actor):
				last_error = "布阵草案包含尚未开放主线招募的守卫"
				return false
	return super.apply_preset(slot, fill)

func place(actor: String, pad: int, moving_id: int = -1) -> bool:
	if is_s5() and moving_id>=0:return false
	if not super.place(actor,pad,moving_id):return false
	if is_s5():
		for g in state.battle.guardians:
			if not g.has("skill_in"):
				g.skill_in=0;g.seal_point=[]
				g.paid=definition(g.actor).cost
				if is_balance_v2():combat.init_guardian(g)
	return true

func recall(id: int) -> bool:
	if not is_s5():return super.recall(id)
	var b=state.battle
	if b.phase!="prep":return false
	for index in range(b.guardians.size()):
		var guard=b.guardians[index]
		if guard.id!=id:continue
		b.food+=recall_refund(guard)
		b.guardians.remove_at(index)
		return true
	return false

func road_nearest(p: Vector2) -> Vector2:
	var nearest=Vector2.INF;var distance=INF
	for path in map_data().paths:
		for i in range(path.size()-1):
			var q=Geometry2D.get_closest_point_to_segment(p,Vector2(path[i][0],path[i][1]),Vector2(path[i+1][0],path[i+1][1]))
			if p.distance_squared_to(q)<distance:distance=p.distance_squared_to(q);nearest=q
	return nearest
func can_start() -> bool:
	if not is_balance_v2():
		return super.can_start()
	return state.battle.guardians.any(func(guard):
		return guard.hp > 0 and stats(guard.actor).get("damage", 0) > 0)

func start_wave() -> bool:
	if not is_s5():return super.start_wave()
	if not super.start_wave():return false
	if not is_balance_v2():
		for g in state.battle.guardians:
			if g.actor=="claude":
				var p=pad_position(g.pad)
				if g.seal_point.is_empty() or p.distance_to(Vector2(g.seal_point[0],g.seal_point[1]))>stats("claude").radius:
					var q=road_nearest(p);g.seal_point=[q.x,q.y]
	var b=state.battle;b.seals=[];b.last_basket_used=false
	for g in b.guardians:
		g.skill_in=0;g.seal_shield_pool=0
		if is_balance_v2():combat.prepare_guardian(g)
	if b.goal.kind=="escort" and b.wave==1 and not b.goal.cart.spawned:b.goal.cart.spawned=true;b.goal.cart.distance=path_length(escort_lane())*.15
	return true
func is_fertile_plot(index: int) -> bool:
	return is_s5() and "fertile" in level().enabled_terrain and index == state.battle.route.fertile_plot

func crop_terrain_bonus(index: int, crop_id: String) -> int:
	if not is_fertile_plot(index):
		return 0
	return crop(crop_id).get("fertile_food", s5.terrain.fertile.food_per_harvest_add)

func plot_harvest_food(index: int) -> int:
	var battle: Dictionary = state.battle
	var crop_id: String = battle.plot_crops[index]
	var amount: int = crop(crop_id).main_food
	amount += int("harvest_bonus" in battle.upgrades)
	amount += int(talent("first_harvest") and not battle.get("talent_used", []).has("first_harvest"))
	amount += int(talent("rotation") and battle.get("harvest_history", {}).get(str(index), crop_id) != crop_id)
	amount += crop_terrain_bonus(index, crop_id)
	amount += int(is_s5() and "harvest_yield" in battle.get("tree", []))
	return amount

func battle_crop_open(id: String) -> bool:
	return id in state.profile.crops and id not in state.battle.get("campaign_systems", {}).get("locked_crops", [])

func farm(index: int, clear: bool = false, crop_id: String = "daikon") -> String:
	if not is_s5():
		if Garden.NEW_CROPS.has(crop_id):return "新作物可在后续塔防主线种植"
		return super.farm(index,clear,crop_id)
	var b=state.battle
	if index<0 or index>=b.plots.size():return "田格不存在"
	var handling=b.phase=="goal";var old_phase=b.phase
	if handling and not mature(index):return "目标处理只允许收获成熟作物"
	if handling:b.phase="prep"
	var ripe = mature(index)
	if b.plots[index] == -1 and not clear and not battle_crop_open(crop_id):
		if handling:b.phase = old_phase
		return "这类种子尚未在主线开放"
	var before=b.plots[index];var result=super.farm(index,clear,crop_id)
	if handling:b.phase=old_phase
	if ripe and before>=0 and b.plots[index]==-1:
		b.harvest_count+=1;b.report.harvest=b.harvest_count
		var terrain_bonus := crop_terrain_bonus(index, b.plot_crops[index])
		if terrain_bonus > 0:
			b.food += terrain_bonus
			result += " · 沃土 +%d粮" % terrain_bonus
		var tree: Array=b.get("tree",[])
		if "harvest_yield" in tree:
			b.food+=1
			result+=" · 实穗 +1粮"
		if b.harvest_count==1 and "harvest_shield" in tree:
			for guard in b.guardians:
				if guard.hp>0:add_shield(guard,2)
			if b.guardians.any(func(guard):return guard.hp>0):result+=" · 丰收护阵"
		var recovery := growth_bonus("harvest_recovery")
		if "harvest_guard" in b.upgrades or recovery > 0:
			for g in b.guardians:
				if g.hp>0:
					if is_balance_v2():g.harvest_recovery=mini(10, maxi(g.get("harvest_recovery", 0), 10 if "harvest_guard" in b.upgrades else recovery))
					else:g.cooldown=maxi(0,g.cooldown-10)
		if handling:complete_goal()
	return result
func repair(basket: int = -1) -> bool:
	if not is_s5() or state.battle.goal.kind!="dual":return super.repair()
	var b=state.battle
	if b.phase!="prep" or not basket in [0,1] or b.goal.hp[basket]>=6 or b.food<2 or b.repair_used:return false
	b.food-=2;b.goal.hp[basket]=mini(6,b.goal.hp[basket]+2);b.repair_used=true;return true
func tool_preview(id: String, p: Vector2, target_id: int = -1) -> Array:
	if is_balance_v2():return combat.tool_preview(id,p,target_id)
	var b=state.battle;var tool=lookup(s5.tools,id);var targets=[]
	if not is_s5() or b.phase!="battle" or not id in b.tools or not tool_open(id) or b.commands_left<=0 or b.food<ACTIVE_SKILL_FOOD_COST:return []
	if tool.is_empty():return []
	if id=="whistle_focus":return b.enemies.filter(func(e):return e.id==target_id and targetable(e))
	if id=="radish_aid":return b.guardians.filter(func(g):return g.id==target_id and g.hp>0 and g.hp<stats(g.actor).hp)
	if not p.is_finite() or p.x<0 or p.x>960 or p.y<0 or p.y>540:return []
	if tool.target=="road" and p.distance_to(road_nearest(p))>28:return []
	var radius: float=tool_radius(id)
	for e in b.enemies:
		if targetable(e) and enemy_position(e).distance_to(p)<=radius and (id=="bean_bomb" or (e.target==-1 and e.control_until<=b.tick)):targets.append(e)
	targets.sort_custom(func(a,c):return enemy_position(a).distance_squared_to(p)<enemy_position(c).distance_squared_to(p) if not is_equal_approx(enemy_position(a).distance_squared_to(p),enemy_position(c).distance_squared_to(p)) else a.id<c.id)
	return targets.slice(0,ACTIVE_SKILLS[id].max_targets)
func quick_tool_target(id: String, cursor: Vector2) -> Dictionary:
	var b=state.battle
	var tool=lookup(s5.tools,id)
	if tool.is_empty() or b.phase!="battle" or b.commands_left<=0:return {}
	var ally=id=="radish_aid"
	var best: Dictionary={}
	var best_score=INF
	for entity in b.guardians if ally else b.enemies:
		if ally:
			if entity.hp<=0 or entity.hp>=stats(entity.actor).hp:continue
		elif not targetable(entity):continue
		var point=pad_position(entity.pad) if ally else enemy_position(entity)
		# Prefer a unit under the cursor. Otherwise heal the weakest ally or
		# strike the enemy closest to its own lane's exit.
		var distance=point.distance_to(cursor)
		var priority=float(entity.hp)/stats(entity.actor).hp if ally else 1.0-entity.distance/path_length(entity.lane)
		var score=distance if distance<=55 else 100.0+priority
		if score<best_score:
			best={"point":point,"id":entity.id};best_score=score
	if best.is_empty() or tool.target in ["enemy","guardian"]:return best
	if cursor.is_finite():
		var aim=road_nearest(cursor) if tool.target=="road" else cursor
		if aim.distance_to(cursor)<=28 and not tool_preview(id,aim).is_empty():return {"point":aim,"id":-1}
	var fallback: Vector2=best.point
	if tool.target=="road":fallback=road_nearest(fallback)
	return {"point":fallback,"id":-1}

func whistle_damage() -> int:
	var tree: Array=state.battle.get("tree",[])
	return ACTIVE_SKILLS.whistle_focus.damage+(4 if "signal" in tree else 0)+(2 if "whistle_force" in tree else 0)+(8 if state.battle.get("form","") == "route_whistle" else 0)+growth_bonus("whistle_damage")

func whistle_seconds() -> int:
	return ACTIVE_SKILLS.whistle_focus.seconds+(1 if "whistle_duration" in state.battle.get("tree",[]) else 0)

func bomb_damage() -> int:
	var tree: Array=state.battle.get("tree",[])
	return ACTIVE_SKILLS.bean_bomb.damage+(3 if "bomb_force" in tree else 0)+(3 if "bomb_finish" in tree else 0)+(10 if state.battle.get("form","") == "route_bomb" else 0)+growth_bonus("bomb_damage")

func aid_heal() -> int:
	return ACTIVE_SKILLS.radish_aid.heal + (10 if state.battle.get("form","") == "route_aid" else 0) + growth_bonus("aid_heal")

func tool_radius(id: String) -> float:
	var radius: float=ACTIVE_SKILLS.get(id,{}).get("radius",32)
	return radius+12 if id=="bean_bomb" and "bomb_reach" in state.battle.get("tree",[]) else radius

func tool_effect(id: String) -> String:
	var spec: Dictionary=ACTIVE_SKILLS.get(id,{})
	match id:
		"whistle_focus":
			var armor="，穿透%d个百分点物抗" % spec.penetration if is_balance_v2() else "（受护甲影响）"
			return "单体%d物理伤害%s；集火%d秒，仍受射程限制。" % [whistle_damage(),armor,whistle_seconds()]
		"radish_aid":return "为一名受伤守卫回复%d生命。" % aid_heal()
		"bean_bomb":return "半径%d内最近%d名地上敌人各受%d物理伤害。" % [tool_radius(id),spec.max_targets,bomb_damage()]
		"radish_decoy","grass_hedge":
			return "半径%d内最多%d名未被阻挡的地上敌人停留%d秒。精英持续时间减半。" % [tool_radius(id),spec.max_targets,roundi(spec.duration_ticks*STEP)]
	return ""

func record_tool_cast(id: String, targets: Array) -> void:
	var b=state.battle
	var event_id=b.id+"_tool_"+str(b.tool_events.size())
	b.food-=ACTIVE_SKILL_FOOD_COST
	b.commands_left-=1
	b.tool_events.append(event_id)
	b.report.tool_hits+=targets.size()
	b.report.commands.append({"id":id,"event_id":event_id,"targets":targets.map(func(e):return e.id),"wave":b.wave,"tick":b.tick})
	events=[]

func apply_tool_aid(target: Dictionary) -> void:
	var amount=mini(aid_heal(),stats(target.actor).hp-target.hp)
	target.hp+=amount
	metric("heal",amount)
	events.append({"kind":"aid","to":target.id,"amount":amount})

func tool_control_ticks(id: String,target: Dictionary) -> int:
	return ACTIVE_SKILLS[id].duration_ticks/(2 if target.get("elite",false) else 1)

func use_tool(id: String, p: Vector2, target_id: int = -1) -> bool:
	if is_balance_v2():return combat.use_tool(id,p,target_id)
	var targets=tool_preview(id,p,target_id)
	if targets.is_empty():return false
	var b=state.battle
	var before: int=targets[0].hp
	record_tool_cast(id,targets)
	var impact=p
	for target in targets:
		match id:
			"radish_aid":
				apply_tool_aid(target)
				impact=pad_position(target.pad)
			"whistle_focus","bean_bomb":
				var damage=whistle_damage() if id=="whistle_focus" else bomb_damage()
				var amount=mini(target.hp,maxi(1,damage-enemy_armor(target)))
				target.hp-=amount
				metric("damage",amount)
				if id=="whistle_focus":
					b.focus_id=target.id
					b.focus_until=b.tick+whistle_seconds()*20
					impact=enemy_position(target)
					if target.hp>0:pose(target,"hurt",5)
			_:target.control_until=b.tick+tool_control_ticks(id,target)
	var change: int=targets[0].hp-before if id in ["whistle_focus","radish_aid"] else 0
	events.append({"kind":"s5_tool","tool":id,"position":[impact.x,impact.y],"hp_change":change})
	return true
func command(id: String, target_id: int) -> bool:
	if not is_s5():return super.command(id,target_id)
	return use_tool(id,Vector2.ZERO,target_id)
func reward_candidates() -> Array:
	if not is_s5():
		var current=data;data=active_data();var result=super.reward_candidates();data=current;return result
	var b=state.battle;var pool=[]
	for u in data.upgrades:
		if u.id in b.upgrades:continue
		if u.target in s5.companions and not can_recruit(u.target):continue
		if u.id=="double_block" and stats("bigmouth").block>=(3 if is_balance_v2() else 2):continue
		if u.id=="tidal_push" and b.form=="deepseek_pool":continue
		if u.id=="paper_shield" and b.form=="claude_trap":continue
		if u.id=="repair" and (b.goal.hp.min()>=6 if b.goal.kind=="dual" else b.hp>=10):continue
		var rarity=lookup(s5.rarities,s5.rarity_by_upgrade[u.id])
		if rarity.unlock_after!=null and not rarity.unlock_after in state.profile.cleared:continue
		pool.append({"id":u.id,"rarity":rarity.id,"weight":rarity.weight})
	var rng=[b.reward_rng];var result=[]
	while not pool.is_empty() and result.size()<3:
		var groups=[];var total=0
		for rarity in s5.rarities:
			if not pool.filter(func(item):return item.rarity==rarity.id).is_empty():groups.append(rarity);total+=rarity.weight
		var n=Routes.uniform(rng,total);var index=0
		while n>=groups[index].weight:n-=groups[index].weight;index+=1
		var choices=pool.filter(func(item):return item.rarity==groups[index].id);var selected=choices[Routes.uniform(rng,choices.size())];result.append(selected.id);pool.erase(selected)
	b.reward_rng=rng[0];return result if not result.is_empty() else ["field_rations"]
func offer(source: String, kind: String = "ordinary") -> void:
	if not is_s5():super.offer(source,kind);return
	var b=state.battle;var options=[]
	if kind=="form" and is_balance_v2():
		var rng = [b.reward_rng]
		var survivors: Array = wave_end_survivors if wave_end_survivors != null else b.guardians.filter(func(g): return g.hp > 0)
		options = RouteUpgrades.candidates(self, survivors, rng)
		b.reward_rng = rng[0]
	elif kind=="form":
		var rng=[b.reward_rng];var actors=["bigmouth","mushroom","bell","deepseek","claude"].filter(func(id):return can_recruit(id))
		while not actors.is_empty() and options.size()<3:
			var i=Routes.uniform(rng,actors.size());var actor=actors.pop_at(i);var forms=rules.forms.filter(func(f):return f.actor==actor);options.append(forms[Routes.uniform(rng,forms.size())].id)
		b.reward_rng=rng[0]
	else:options=reward_candidates()
	while options.size()<3:options.append("field_rations")
	b.reward_queue.append({"source":source,"kind":kind,"candidates":options,"rarities":options.map(func(id):return RouteUpgrades.rarity(id) if kind=="form" else s5.rarity_by_upgrade.get(id,"common"))})
func choose_upgrade(id: String, source: String = "") -> bool:
	if is_balance_v2():return choose_balance_upgrade(id,source)
	var b=state.battle;var repair_dual=is_s5() and id=="repair" and b.goal.kind=="dual"
	var before={}
	if is_balance_v2():
		for g in b.guardians:before[g.id]={"hp":g.hp,"max":stats(g.actor).hp}
	if not super.choose_upgrade(id,source):return false
	if is_balance_v2():
		for g in b.guardians:
			var old=before[g.id]
			g.hp=mini(stats(g.actor).hp,old.hp+maxi(0,stats(g.actor).hp-old.max)) if old.hp>0 else 0
	if repair_dual:
		var target=0 if b.goal.hp[0]<=b.goal.hp[1] else 1;b.goal.hp[target]=mini(6,b.goal.hp[target]+2)
	if is_s5() and b.phase=="goal":complete_goal()
	return true
func finish_wave() -> void:
	if not is_s5():super.finish_wave();return
	var b=state.battle
	if b.phase!="battle" or b.wave in b.grown_waves:return
	var wounds={}
	if is_balance_v2():
		for g in b.guardians:wounds[g.id]=g.hp
		wave_end_survivors = b.guardians.filter(func(g): return g.hp > 0)
	b.commands_left=mini(b.tool_capacity,b.commands_left+1);b.seals=[]
	if b.wave+1==level().waves.size():
		if b.goal.kind=="escort" and b.goal.cart.hp>0:b.goal.cart.arrived=true;b.goal.cart.distance=path_length(escort_lane())
		if b.goal.kind=="harvest" and b.harvest_count<2:
			b.goal.result="needs_harvest"
			# Parent must not settle a premature victory; defer the final transition.
			b.goal_deferred=true
		else:b.goal.result="success"
	# The inherited transition temporarily resets each guardian's HP and shield.
	# Do not publish the terminal snapshot until V2 wounds and pools agree.
	finishing_wave = true
	super.finish_wave()
	finishing_wave = false
	wave_end_survivors = null
	if is_balance_v2():
		for g in b.guardians:g.hp=wounds[g.id];g.shield_pools={};g.shield=0
	if b.get("goal_deferred",false):
		b.after_rewards="goal"
		if b.phase=="victory":b.phase="goal"
		if not b.reward_queue.is_empty():b.phase="reward"
		complete_goal()
	elif b.phase=="victory":
		b.goal.result="success"
		settle()
		archive_report()
func settle() -> bool:
	if finishing_wave:return false
	if is_s5() and state.battle.get("goal_deferred",false):return false
	var battle: Dictionary = state.battle
	if battle.phase != "victory":return false
	if battle.id in state.profile.settled or battle.has("defeat_reward"):
		if economy_dev != null:economy_dev.reject("duplicate")
		return false
	if campaign.sample_entries.has(battle.level):
		battle.coins_earned = 0
		return false
	var before := state.duplicate(true)
	if not super.settle():return false
	var quote := Economy.battle_quote(battle.level, battle.first_clear, level().get("economy", {}))
	if battle.get("economy_version", 0) != Economy.VERSION:
		quote = {"base": Progress.CLEAR_COINS * int(Economy.config().legacy_multiplier), "chapter": 0, "replay": 0}
	var earned := Wallet.credit(state.profile, int(quote.base + quote.chapter + quote.replay),
		"campaign", battle.id, "campaign", int(state.mission_counter))
	if not earned.ok:
		rollback_economy(before)
		return false
	state.profile.last_coin_mission=battle.id
	battle.economy_version = Economy.VERSION
	battle.economy_quote = quote
	battle.coins_earned = earned.applied
	update_achievements()
	if battle.first_clear and campaign.positions.has(battle.level) and not battle.get("growth_preview", false):
		for milestone in Growth.milestones(self):
			if milestone.gate == battle.level and Growth.milestone_open(milestone, state.profile) \
					and milestone.id not in state.profile.growth_seen and milestone.id not in state.profile.growth_notices:
				state.profile.growth_notices.append(milestone.id)
	write_battle_report()
	terminal_payment_pending = not commit_economy(before)
	return not terminal_payment_pending

func take_growth_notices() -> String:
	var p: Dictionary = state.profile
	if p.growth_notices.is_empty():
		return ""
	var names: Array[String] = []
	var before := state.duplicate(true)
	for item in Growth.milestones(self):
		if item.id in p.growth_notices and item.id not in p.growth_seen:
			p.growth_seen.append(item.id)
			if not item.name in names:
				names.append(item.name)
	p.growth_notices.clear()
	return "开放 · " + "、".join(names) if commit_economy(before) and not names.is_empty() else ""

func defeat_quote(battle: Dictionary) -> int:
	if battle.kills <= 0:
		return 0
	var stage := level()
	var waves: Array = battle.get("balance_level", stage).waves
	var total := 0
	for wave in waves:
		for spawn in wave.spawns:
			total += 3 if spawn.enemy == "sprout_slime" else 1
	var policy: Dictionary = Growth.config().defeat
	var completed := clampf(float(battle.grown_waves.size()) / maxi(1, waves.size()), 0, 1)
	var contribution := clampf(float(battle.kills) / maxi(1, total), 0, 1)
	var progress := (completed * int(policy.completed_weight) + contribution * int(policy.kills_weight)) / 100.0
	var replay: int = Economy.battle_quote(battle.level, false, stage.get("economy", {})).replay
	return floori(replay * int(policy.payout_cap_pct) / 100.0 * progress)

func settle_defeat() -> bool:
	var b: Dictionary = state.battle
	if b.phase != "defeat" or b.get("growth_preview", false) or b.get("report_saved", false) or b.id in state.profile.settled or b.has("defeat_reward"):
		return false
	if not allow_campaign_defeat_rewards or b.get("defeat_policy", 0) != 1 or not campaign.positions.has(b.level) or not is_balance_v2():
		return false
	var reward := defeat_quote(b)
	if reward <= 0:
		return false
	var before := state.duplicate(true)
	var earned := Wallet.credit(state.profile, reward, "campaign_defeat", b.id, "campaign", int(state.mission_counter))
	if not earned.ok:
		return false
	b.defeat_reward = reward
	b.coins_earned = earned.applied
	b.report.defeat_reward = earned.applied
	write_battle_report()
	terminal_payment_pending = not commit_economy(before)
	return not terminal_payment_pending

func archive_report() -> void:
	if finishing_wave:return
	var b: Dictionary = state.battle
	if campaign.sample_entries.has(b.get("level", "")):return
	if is_s5() and b.get("goal_deferred",false) and b.phase!="defeat":return
	if b.phase == "victory" and b.id not in state.profile.settled:return
	if b.phase == "defeat" and not b.get("report_saved", false):
		last_error = ""
		if settle_defeat() or terminal_payment_pending:
			return
	write_battle_report()

func write_battle_report() -> void:
	if not is_s4() or not state.battle.get("report") is Dictionary or not state.battle.get("objective") is Dictionary:return
	if is_s5():state.battle.report.goal=state.battle.goal.duplicate(true)
	super.archive_report()
func complete_goal() -> void:
	var b=state.battle
	if b.phase!="goal":return
	if b.harvest_count>=2:b.goal_deferred=false;b.goal.result="success";b.phase="victory";settle();archive_report();return
	var mature_count=0
	for i in range(b.plots.size()):
		if mature(i):mature_count+=1
	if b.harvest_count+mature_count<2:b.goal.result="failed_harvest";b.phase="defeat";archive_report()
func tick() -> void:
	if is_s5():combat.tick()
	else:
		var current=data;data=active_data()
		if state.battle.get("ruleset")=="S4":legacy_combat.tick()
		else:super.tick()
		data=current

func pose(entity: Dictionary, name: String, ticks: int) -> void:
	super.pose(entity, name, ticks)
	# An attack declaration may have several hits, or no surviving target
	# by settlement. Publish the actor action once at its original tick.
	if not is_s5() or not entity.has("pad") or entity.hp <= 0 or name not in ["attack", "skill", "aura"]:
		return
	var origin := pad_position(entity.pad)
	events.append({"kind":"s5_guard_action", "action":name, "wave":state.battle.wave, "tick":state.battle.tick,
		"from":entity.id, "to":entity.target, "position":[origin.x, origin.y]})
func add_shield(g: Dictionary, amount: int) -> void:
	if not is_balance_v2():super.add_shield(g,amount);return
	var granted=Balance.shield(g,amount,state.battle.tick,"harvest")
	metric("shield_granted",granted,g.actor)

func choose_balance_upgrade(id: String,source: String) -> bool:
	var b=state.battle
	if b.phase!="reward" or b.reward_queue.is_empty() or not id in b.candidates:return false
	if not source.is_empty() and source!=b.reward_queue[0].source:return false
	var is_form=b.reward_kind=="form"
	if is_form:
		if not b.form.is_empty() or (id!="field_rations" and not RouteUpgrades.CARDS.has(id) and lookup(rules.forms,id).is_empty()):return false
	elif id!="field_rations":
		if id in b.upgrades or lookup(data.upgrades,id).is_empty():return false
		if id=="double_block" and stats("bigmouth").block>=3:return false
	var before={}
	for g in b.guardians:before[g.id]={"hp":g.hp,"max":stats(g.actor).hp}
	if is_form:b.form=id
	elif id!="field_rations":b.upgrades.append(id)
	if id in ["field_rations","food_bonus"]:b.food+=2
	if id=="repair":
		if b.goal.kind=="dual":
			var basket=0 if b.goal.hp[0]<=b.goal.hp[1] else 1;b.goal.hp[basket]=mini(6,b.goal.hp[basket]+2)
		else:b.hp=mini(10,b.hp+2)
	for g in b.guardians:
		var prior=before[g.id]
		g.hp=mini(stats(g.actor).hp,prior.hp+maxi(0,stats(g.actor).hp-prior.max)) if prior.hp>0 else 0
	b.reward_queue.pop_front()
	for reward in b.reward_queue:
		if reward.kind!="ordinary":continue
		reward.candidates=reward.candidates.filter(func(candidate):return not candidate in b.upgrades and not (candidate=="double_block" and stats("bigmouth").block>=3) and not (candidate=="paper_shield" and b.form=="claude_trap") and not (candidate=="tidal_push" and b.form=="deepseek_pool"))
		while reward.candidates.size()<3:reward.candidates.append("field_rations")
	next_reward()
	if b.phase=="victory":settle();archive_report()
	if b.phase=="goal":complete_goal()
	return true


func recall_refund(g: Dictionary) -> int:
	# S5 saves written before the rebalance recruited bigmouth for 3粮.
	var fallback_cost: int = 3 if is_s5() and g.actor == "bigmouth" else (Balance.definition(self,g.actor).cost if is_balance_v2() else definition(g.actor).cost)
	var fee := 1 if is_balance_v2() and state.battle.started else 0
	return maxi(0, int(g.get("paid", fallback_cost)) - fee)

func swap_guardian(id: int,to_pad: int) -> bool:
	if not is_balance_v2() or state.battle.phase!="prep" or to_pad<0 or to_pad>=map_data().pads.size():return false
	var source={};var destination={}
	for g in state.battle.guardians:
		if g.id==id:source=g
		if g.pad==to_pad:destination=g
	if source.is_empty() or source.pad==to_pad:return false
	if not destination.is_empty():destination.pad=source.pad
	source.pad=to_pad
	return true
