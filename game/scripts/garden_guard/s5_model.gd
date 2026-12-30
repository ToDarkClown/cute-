extends "res://scripts/garden_guard/s4_frozen/s4_model.gd"
const CounterRaid=preload("res://scripts/garden_guard/s7_counterraid.gd")
const HarvestWater=preload("res://scripts/garden_guard/s7_harvest_water.gd")
const GrainPads=preload("res://scripts/garden_guard/s7_grain_pads.gd")
const Sluice=preload("res://scripts/garden_guard/s7_sluice.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const Companion=preload("res://scripts/garden_guard/s5_companion.gd")
const BossKey=preload("res://scripts/garden_guard/s5_boss_key.gd")
const WaveCheckpoint = preload("res://scripts/garden_guard/s7_wave_checkpoint.gd")
const S5Combat=preload("res://scripts/garden_guard/s5_combat_v2.gd")
const TYPING_TONES := ["off", "keyboard", "paw", "bubble", "feather"]
const TYPING_DESK_THEMES := ["wood", "cloud", "sport"]
const TYPING_FEEDBACK_LEVELS := ["simple", "standard", "rich"]
const CampaignSkills=preload("res://scripts/garden_guard/s5_campaign_skills.gd")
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
const Mechanics=preload("res://scripts/garden_guard/s7_2_mechanics.gd")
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
const TrialSetup=preload("res://scripts/garden_guard/s7_trial_setup.gd")
var campaign: RefCounted
var classic_levels: Dictionary={}
var starting_snapshot: Dictionary={}
var preview_sluice_prototype := false
var s5: Dictionary
var s4_data: Dictionary
var legacy_combat: RefCounted
var geometry_route: Dictionary = {}
var geometry_map: Dictionary = {}
var lane_lengths=[]
# Exact logical positions for the immutable normalized route; not render bezier points.
var logical_lanes: Array[PackedVector2Array] = []
var logical_lengths: Array[PackedFloat64Array] = []
var logical_pads := PackedVector2Array()
var balance_stats_cache={}
var balance_stats_key=""
var balance_stats_ranks: Dictionary = {}
var wave_end_survivors: Variant = null
var finishing_wave := false
var terminal_payment_pending := false
var allow_campaign_defeat_rewards := false # Legacy harness switch; no longer enables a payout.
var growth_context: Dictionary = {}
var growth_values: Dictionary = {}
var preview_growth_after := 0
var trial_level := ""
var trial_block_rules := ""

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
	s5.tools.append_array(CampaignSkills.EXTRA.duplicate(true))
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
	lookup(s5.tools,"whistle_focus").name="哨声集火"
	lookup(s5.tools,"radish_aid").name="萝卜急救"
	lookup(data.facilities,"root_trap").name="藤根陷阱"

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
		if id == "leafy" and half_leafy_bonus(id):
			spec.main_food = 2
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
		# A quote is for the next purchase, not a rewrite of an already-paid guardian.
		if guardian and actor == "mushroom" and not entry.is_empty() and (state.battle.is_empty() or campaign.positions.has(state.battle.get("level",""))):
			if entry.cost != Balance.CAMPAIGN_MUSHROOM_COST:
				entry = entry.duplicate()
				entry.cost = Balance.CAMPAIGN_MUSHROOM_COST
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
	if campaign!=null and is_same(items,data.levels) and campaign.is_campaign(id):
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
			logical_lanes.clear()
			logical_lengths.clear()
			logical_pads.clear()
			for xy in geometry_map.pads:logical_pads.append(Vector2(xy[0],xy[1]))
			for path in geometry_map.paths:
				var length=0.0
				var points:=PackedVector2Array()
				var lengths:=PackedFloat64Array()
				for xy in path:points.append(Vector2(xy[0],xy[1]))
				for i in range(1,path.size()):
					length+=Vector2(path[i][0]-path[i-1][0],path[i][1]-path[i-1][1]).length()
					lengths.append(points[i-1].distance_to(points[i]))
				lane_lengths.append(length)
				logical_lanes.append(points)
				logical_lengths.append(lengths)
		return geometry_map
	return lookup(active_data().maps,state.battle.get("map","M01"))
func enemy_position(e: Dictionary) -> Vector2:
	if not is_s5() or not state.battle.has("route"):return super.enemy_position(e)
	if not is_same(geometry_route,state.battle.route):map_data()
	var lane:=int(e.lane)
	var points:PackedVector2Array=logical_lanes[lane]
	var lengths:PackedFloat64Array=logical_lengths[lane]
	var left:float=e.distance
	# Subtract in the same order as the legacy model; cumulative lengths or a
	# distance-to-fraction approximation could move a target at a corner.
	for i in range(lengths.size()):
		var span:=lengths[i]
		if left<=span:return points[i].lerp(points[i+1],left/span)
		left-=span
	return points[-1]

func pad_position(pad: int) -> Vector2:
	if not is_s5() or not state.battle.has("route"):return super.pad_position(pad)
	if not is_same(geometry_route,state.battle.route):map_data()
	return logical_pads[pad]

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
		Growth.install(current.profile, true)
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
# Only an old, uncustomised pair is promoted. Never reset preferences on a
# later load, even if the user chooses the old factory combination again.
static func install_typing_click_defaults(settings: Dictionary) -> void:
	if not settings.get("typing_click_defaults_applied", false):
		var original_gain := float(settings.get("volume", .65))
		var gain := float(settings.get("typing_volume", original_gain))
		if settings.get("typing_mute", true) and settings.get("typing_tone", "off") == "off" and gain > 0.0 and (is_equal_approx(gain, .65) or is_equal_approx(gain, original_gain)):
			settings.typing_mute = false
			settings.typing_tone = "keyboard"
		settings.typing_click_defaults_applied = true
	if not settings.has("typing_mute"):
		settings.typing_mute = false
	if not settings.has("typing_tone"):
		settings.typing_tone = "keyboard"

func migrate_settings(settings: Dictionary) -> void:
	if not settings.has("s5_tutorials"): settings.s5_tutorials = []
	if not settings.has("s5_enemy_encounters"):settings.s5_enemy_encounters=[]
	for key in ["garden_volume", "pet_volume", "typing_volume"]:
		if not settings.has(key):
			settings[key] = settings.volume
	if not settings.has("pet_mute"):
		settings.pet_mute = settings.camp_mute
	install_typing_click_defaults(settings)
	if not settings.has("global_mute"):
		settings.global_mute = false
	# The retired rig stored its own selection. The current picker persists
	# typing_companion_id independently of that migration and the camp actor.
	settings.erase("typing_actor")
	if not settings.has("typing_key_feedback"):
		settings.typing_key_feedback = true
	if not settings.has("typing_feedback_level"):
		settings.typing_feedback_level = "standard"
	if not settings.has("typing_desk_theme"):
		settings.typing_desk_theme = "wood"
	if settings.get("boss_key") == BossKey.LEGACY_DEFAULT:
		settings.boss_key = BossKey.DEFAULT.duplicate()

func grant_s5() -> void:
	if s5==null:return
	grant_s3()
	if not state.profile.has("coins"):grant_points()
	for t in s5.tools:
		if CampaignSkills.open_now(state.profile.cleared,state.profile.tree,t.id) and not t.id in state.profile.tools:
			state.profile.tools.append(t.id)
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

func buy_and_equip_cosmetic(id: String, target: String, outfit: Dictionary) -> String:
	return buy_and_equip_set([id], target, outfit)

## One persistence boundary for every currency and the resulting outfit.
func buy_and_equip_set(ids: Array, target: String, outfit: Dictionary) -> String:
	if ids.is_empty() or (target in cosmetic_shop.guardians and target not in state.profile.unlocked):
		return "请先选择已解锁的角色和装扮"
	var before := state.duplicate(true)
	for id in ids:
		var item: Dictionary = cosmetic_shop.by_id.get(id, {})
		var problem := "请先选择要换上的装扮"
		if not item.is_empty() and target in item.targets and outfit.get(item.slot) == id:
			problem = cosmetic_shop.purchase(state.profile, id, state.camp.materials)
		if not problem.is_empty():
			rollback_economy(before)
			if economy_dev != null and problem != "购买未完成":
				report_economy_rejection("purchase_blocked")
			return problem
	var error: String = cosmetic_shop.apply_outfit(state.profile, target, outfit)
	if not error.is_empty():
		rollback_economy(before)
		return error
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
	if GrainPads.blocked(state.battle, pad):return "守位封禁 · 花 %d 筹备粮解锁" % GrainPads.COST
	if not can_recruit(actor):
		return "守卫尚未解锁 · " + guard_unlock_hint(actor)
	var fallen := fallen_guard_on_pad(pad) if moving_id < 0 else {}
	# Replacing a fallen guard reuses its roster slot and still costs food.
	var error := super.placement_error(actor, pad, moving_id if fallen.is_empty() else fallen.id)
	if error.begins_with("已满员"):
		return guard_capacity_error()
	if error == "这个守位已有伙伴":
		return "部署位置已占用"
	if error.begins_with("筹备粮不足") or (error.is_empty() and not fallen.is_empty()):
		var shortfall: int = definition(actor).cost - state.battle.food
		return "筹备粮不足，还需 %d 粮" % shortfall if shortfall > 0 else ""
	return error

func mission_geometry_error(route: Dictionary) -> String:
	return Routes.validate(route)

func roster_limit_reached() -> bool:
	return state.battle.guardians.size() >= team_cap()

func guard_capacity_error() -> String:
	return "守卫数量已满 %d/%d" % [state.battle.guardians.size(), team_cap()]

func fallen_guard_on_pad(pad: int) -> Dictionary:
	if is_balance_v2() and state.battle.phase == "prep":
		for guard in state.battle.guardians:
			if guard.pad == pad and guard.hp <= 0:
				return guard
	return {}

func escort_lane() -> int:
	return state.battle.get("mechanics", {}).get("escort", {}).get("lane", mini(1, map_data().paths.size() - 1))

func guard_unlock_hint(actor: String) -> String:
	if campaign != null and campaign.is_campaign(state.battle.get("level", "")):
		var gate: String = campaign.progression.recruit_after.get(actor, "")
		if not can_recruit(actor) and actor in state.profile.get("campaign_recruits", []):
			return "下次出征可用"
		if actor in campaign.progression.initial:
			return "初始开放"
		var index: int = campaign.positions.get(gate, -1)
		return "通关第 %d 关后解锁" % (index + 1) if index >= 0 else "暂未开放"
	return companion_unlock_hint(actor)

func companion_unlock_hint(actor: String) -> String:
	if actor in ["deepseek","claude"]:return "天赋树解锁"
	return "通关 "+unlock_requirement(actor)+" 解锁"

func talent_tree_status(id: String) -> String:
	return growth_offer(id).get("reason", "未知天赋")

func growth_offer(id: String) -> Dictionary:
	var offer := Growth.offer(state.profile, id, preview_growth_after)
	if id == "commands" and uses_grain_skills() and not offer.get("next",{}).is_empty():
		offer.next=offer.next.duplicate(true)
		offer.next.text="每关首次成功施放主动技能只花1粮，之后每次2粮。"
	return offer

func buy_tree_talent(id: String) -> bool:
	if Growth.items().get(id, {}).get("kind") != "talents":
		return false
	return buy_growth(id, Growth.rank(state.profile, id) + 1)

func buy_growth(id: String, target: int) -> bool:
	var p: Dictionary = state.profile
	var offer := growth_offer(id)
	last_error = offer.get("reason", "未知成长项目")
	if offer.is_empty() or not offer.ready or target != offer.rank + 1:
		if last_error.is_empty():
			last_error = "请按顺序逐级升级"
		report_economy_rejection("purchase_blocked")
		return false
	var item: Dictionary = Growth.items()[id]
	var source: String = {"talents": "talent", "partners": "specialization", "garden": "garden_building"}[item.kind]
	var before := state.duplicate(true)
	if not Wallet.spend(p, offer.price, source, "%s/%s/%d" % [source, id, target]).ok:
		last_error = "这一级已经升级过了"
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
	var milestones = preload("res://scripts/garden_guard/s5_arcade_milestones.gd")
	var m := milestones.metrics(state)
	return {
		"wins":p.settled.size(),
		"campaign":p.cleared.filter(func(id):return campaign.positions.has(id)).size(),
		"harvests":p.garden_harvests,
		"games":p.arcade_completed,
		"talents":p.tree.size(),
		"legacy_talents":p.tree.filter(func(id): return Progress.NODES.has(id)).size(),
		"arcade_kinds":arcade_kinds,
		"arcade_high":arcade_high,
		"sky_cleared":int(m.sky_cleared),
		"bubble_cleared":int(m.bubble_cleared),
		"marble_cleared":int(m.marble_cleared),
		"fruit_awards":int(m.fruit_awards),
		"card_dex_cells":int(m.card_dex_cells),
		"milestone_stars":milestones.total_stars(state),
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

func available_level(id: String) -> bool:
	if not trial_level.is_empty() and id == trial_level:
		return not level(id).is_empty()
	return super.available_level(id)

func start_mission(assist: bool = false, level_id: String = "L01", modifier: String = "", elite: bool = false, retry: bool = false) -> bool:
	if terminal_payment_pending:
		last_error = "请先保存本局结算"
		return false
	var close_failed_run := defeat_pending()
	var previous=state.battle.duplicate(true)
	var legacy_balance_retry: bool = retry and previous.get("level") == level_id \
		and previous.get("balance_revision") == Balance.REVISION \
		and not previous.get("balance_snapshot", {}).has("single_block_rules")
	starting_snapshot=previous.get("campaign_snapshot",{}) if retry and previous.get("level")==level_id else {}
	if preview_sluice_prototype:
		preview_sluice_prototype=false
		if not retry and level_id==Sluice.LEVEL:
			var prototype: Dictionary = campaign.base_level(level_id,5)
			if not prototype.is_empty():starting_snapshot={"level":prototype}
	if not super.start_mission(assist,level_id,modifier,elite,retry):starting_snapshot={};return false
	var b=state.battle;b.ruleset="S5";b.economy_version=Economy.VERSION;b.balance_revision="S5-1";b.seed=((state.mission_counter*2654435761)^0x53a7b19d)&0xffffffff
	b.armor_revision=1
	if retry and previous.get("ruleset")=="S5" and previous.get("level")==level_id:b.seed=previous.seed
	if not trial_level.is_empty() or (retry and previous.get("growth_preview", false)):b.growth_preview=true
	if retry and previous.get("editor_preview", false):b.editor_preview=true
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
	var problem=mission_geometry_error(b.route)
	if not problem.is_empty():state.battle=previous;last_error=problem;starting_snapshot={};return false
	state.profile.route_history.append(recipe_id);state.profile.route_history=state.profile.route_history.slice(-24)
	b.tree=previous.tree.duplicate() if legacy_balance_retry else state.profile.tree.duplicate()
	b.talents=[]
	b.lane_rules="simultaneous_v1"
	b.tools=["whistle_focus","radish_aid"]
	# Preserve manual selections for new-profile slots, and explicit edits when restarting a level.
	if retry and previous.get("ruleset")=="S5" and previous.get("level")==level_id:
		b.tools=previous.tools.duplicate()
	elif custom and previous.get("skill_revision",0)==CampaignSkills.REVISION:
		b.tools=previous.tools.duplicate()
	elif custom and "guide1.skill.manual" in state.settings.get("s5_tutorials",[]):
		b.tools=previous.get("tools",["",""]).duplicate() if previous.get("ruleset")=="S5" else ["",""]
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
	GrainPads.install(b, level(), previous, retry, custom and not campaign.overrides.has(level_id) and not b.get("growth_preview",false) and not b.get("editor_preview",false))
	Sluice.install(self, b, previous, retry, custom and not campaign.overrides.has(level_id))
	b.harvest_count=0;b.goal={"kind":level().goal,"hp":[6,6] if level().goal=="dual" else [],"cart":{"spawned":false,"hp":6,"distance":0.0,"arrived":false},"result":"pending"}
	b.seals=[];b.tool_events=[];b.reward_rng=Routes.stream(b.seed,b.level,"reward");b.report.route=recipe_id;b.report.variant=variant;b.report.tool_hits=0;b.report.push_distance=0.0;b.report.seal_shield=0;b.report.contacts=[];b.report.harvest=0;b.report.basket_damage=[];b.last_basket_used=false
	if level().has("mechanics"):
		b.mechanics = level().mechanics.duplicate(true)
		b.report.mechanics = []
		if b.mechanics.has("escort"):
			var hp: int = b.mechanics.escort.hp
			b.goal.cart.merge({"hp": hp, "max_hp": hp, "stop_index": 0, "wait_left": -1, "segment_done": false}, true)
		if b.mechanics.has("orders"):
			b.goal.shipped = {}
		if b.mechanics.has("boss"):
			b.goal.boss_defeated = false
	if custom:
		b.campaign_snapshot={"level":level().duplicate(true)}
		b.team_cap=b.campaign_snapshot.level.team_cap
	Balance.install(self,previous,retry)
	if custom and is_balance_v2():
		S5Combat.Outpost.install(self,previous,retry)
		CounterRaid.install(self,previous,retry)
		if level_id==S5Combat.Clover.LEVEL and b.balance_level.get("content_revision",0)>=3 \
				and not campaign.overrides.has(level_id) and (not retry or previous.get("clover_triage_revision",0)==S5Combat.Clover.REVISION):
			b.clover_triage_revision=S5Combat.Clover.REVISION
		b.skill_revision=CampaignSkills.REVISION
		b.skill_straw={}
		var migrated: Array=b.get("campaign_systems",{}).get("locked_tools",[])
		var grandfathered_tools: Array=state.profile.get("campaign_legacy_systems",{}).get("tools",[])
		b.skill_locks=CampaignSkills.ORDER.filter(func(id):
			return not CampaignSkills.open_now(state.profile.cleared,b.tree,id,grandfathered_tools) or id in migrated)
		grant_s5()
		b.tactics_revision = int(previous.get("tactics_revision", 0)) if retry and previous.get("level") == level_id else 1
		if b.tactics_revision == 1:
			b.report.facility_events = []
		var ranks: Dictionary = previous.get("growth_ranks", {}).duplicate() if legacy_balance_retry else Growth.battle_ranks(state.profile)
		if not ranks.is_empty():
			b.growth_ranks = ranks
	starting_snapshot={}
	if close_failed_run:
		# Archive only once the destination has actually opened. On a refused
		# entry, the previous attempt stays available for review or retry.
		state.battle = previous
		write_battle_report()
		state.battle = b
	_remember_wave_start()
	return true

func start_campaign_sample(id: String) -> bool:
	if id not in campaign.sample_ids() and id not in campaign.s7_2_sample_ids():
		return false
	return start_campaign_preview(id)

func start_campaign_preview(id: String, all_recruits: bool = false, full_tree: bool = false, growth_profile: String = "", trial: Dictionary = {}) -> bool:
	var prototype_requested: bool = trial.get("sluice_prototype",false)==true
	if prototype_requested:
		var arguments := OS.get_cmdline_user_args()
		if id!=Sluice.LEVEL or "--preview" not in arguments or "--test-user" not in arguments:
			last_error="样板只在隔离试炼中开放"
			return false
	if not trial.is_empty():
		last_error = TrialSetup.validate(trial)
		if not last_error.is_empty():
			return false
	var prior_clears: Array
	var future_after := 0
	if campaign.entries.has(id):
		prior_clears = campaign.predecessors(id)
		future_after = prior_clears.size()
	else:
		if id not in campaign.sample_ids() and id not in campaign.s7_2_sample_ids():
			return false
		campaign.enable_samples()
		campaign.install(self)
		var sample: Dictionary = campaign.level(id)
		if not Campaign.validate(sample).is_empty():
			return false
		prior_clears = campaign.ids().slice(0, sample.get("sample_after", 0))
		if Campaign.valid_sample_id(id):
			future_after = int(sample.sample_after)
	if not trial.is_empty():
		trial_level = id
		trial_block_rules = trial.get("block_rules", "")
		if trial.get("progress_after") != null:
			future_after = trial.progress_after
			prior_clears = campaign.ids().slice(0, future_after)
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
		var omit: Array = []
		if trial.get("talent_ranks") != null or trial.get("max_talents", false):
			omit.append("talents")
		if trial.get("partner_ranks") != null or trial.get("partner_stars") != null:
			omit.append("partners")
		preload("res://scripts/garden_guard/s7_growth_profiles.gd").install(self, growth_profile, future_after, omit)
	if not trial.is_empty():
		preview_growth_after = future_after
		TrialSetup.apply_growth(self, trial)
	preview_sluice_prototype=prototype_requested
	var started := start_mission(false, id)
	preview_sluice_prototype=false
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
		if b.has("counterraid_choice") and b.wave==CounterRaid.wave_index(b):return CounterRaid.queue(b)
		if b.has("sluice_lane"):return Sluice.queue(b)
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

# Missing the tutorial's opening is recoverable at the second preparation.
# Do not unlock swaps, new commands, or a reusable between-wave loadout.
func can_fill_intro_skill() -> bool:
	var b: Dictionary = state.battle
	return is_s5() and b.level == "G003" and b.phase == "prep" and b.wave == 1 and b.started \
		and "G003" not in state.profile.cleared and "guide1.skill.manual" in state.settings.get("s5_tutorials",[]) \
		and b.tools == ["",""] and tool_open("whistle_focus") and "whistle_focus" in state.profile.tools

# Compatibility counters are retained for older battle/checkpoint schemas.
# Only the M11 project experiment ignores them. Successful cast records,
# never aim previews, select the first-use price for both slots.
func uses_grain_skills() -> bool:
	return has_method("m11_active") and bool(call("m11_active"))

func active_skill_cast_count() -> int:
	return state.battle.get("tool_events", []).size()

func active_skill_food_cost() -> int:
	if uses_grain_skills() and "commands" in state.battle.get("tree", []) and active_skill_cast_count() == 0:
		return 1
	return ACTIVE_SKILL_FOOD_COST

func active_skill_charges_available() -> bool:
	return uses_grain_skills() or int(state.battle.get("commands_left", 0)) > 0

func active_skill_ready_to_pay() -> bool:
	return active_skill_charges_available() and int(state.battle.get("food", 0)) >= active_skill_food_cost()

func equip_tools(tools: Array) -> bool:
	var b=state.battle
	if not is_s5() or b.phase!="prep" or tools.size()!=2 or (tools[0]!="" and tools[0]==tools[1]):return false
	if b.started and not uses_grain_skills() and (not can_fill_intro_skill() or tools not in [["whistle_focus",""],["","whistle_focus"]]):
		return false
	for id in tools:
		if not id is String or (id!="" and (id not in state.profile.tools or ((uses_grain_skills() or id not in b.tools) and not tool_open(id)))):return false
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

func persistent_facilities() -> bool:
	return state.battle.get("tactics_revision", 0) == 1

func facility_targets(id: String) -> int:
	return 4 if persistent_facilities() else int(lookup(data.facilities, id).get("max_targets", 8))

func new_skill_kit() -> bool:
	return state.battle.get("skill_revision",0)==CampaignSkills.REVISION

func skill_specs() -> Array:
	if not new_skill_kit():return s5.tools.filter(func(t):return not t.id in ["quiet_whistle","store_bolt"])
	return CampaignSkills.ORDER.map(func(id):return tool_spec(id))

func tool_spec(id: String) -> Dictionary:
	var spec: Dictionary=lookup(s5.tools,id).duplicate()
	if new_skill_kit() and CampaignSkills.CARDS.has(id):
		spec.merge(CampaignSkills.CARDS[id],true)
	return spec

func tool_open(id: String) -> bool:
	if new_skill_kit():return CampaignSkills.CARDS.has(id) and id not in state.battle.get("skill_locks",[])
	if id in ["quiet_whistle","store_bolt"]:return false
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
		if not persistent_facilities() or f.installed_wave == b.wave:
			total+=f.paid
		if f.slot_id==slot:existing=f
	if not existing.is_empty() and existing.facility_id==id:last_error="设施数量已达上限 · 本路 1/1";return false
	if existing.is_empty() and id.is_empty():last_error="这条路没有设施可撤下";return false
	if not existing.is_empty():proposed.erase(existing)
	if not id.is_empty():
		if lookup(data.facilities,id).is_empty():last_error="未知设施";return false
		var facility := {"slot_id":slot,"facility_id":id,"wave_id":b.wave,"state":"armed","trigger_event":"","paid":0}
		if persistent_facilities():
			facility.installed_wave = b.wave
		proposed.append(facility)
	proposed.sort_custom(func(a,c):return a.slot_id<c.slot_id)
	var discount=talent("discount") and not b.talent_used.has("discount")
	for f in proposed:
		if persistent_facilities() and f.installed_wave != b.wave:
			continue
		f.paid=maxi(1,facility_cost(f.facility_id)-(1 if discount else 0));discount=false;total-=f.paid
	if total<0:last_error="筹备粮不足，还需 %d 粮" % -total;return false
	b.food=total;b.facilities=proposed;last_error="";return true
func facility_cost(id: String) -> int:
	var cost: int = lookup(data.facilities,id).cost
	if persistent_facilities() and id == "pod_trap":
		cost = 2
	return maxi(1,cost - int(state.battle.get("form","") == "route_facility"))

func facility_quote(slot: int, id: String) -> int:
	var cost := facility_cost(id)
	var b = state.battle
	if not talent("discount") or b.talent_used.has("discount"):
		return cost
	for facility in b.facilities:
		if facility.slot_id < slot and (not persistent_facilities() or facility.installed_wave == b.wave):
			return cost
	return maxi(1, cost - 1)
func stats(actor: String) -> Dictionary:
	if state.battle.is_empty() or is_balance_v2():
		var b=state.battle
		var snapshot: Dictionary = b.get("balance_snapshot", {})
		var revision: String = snapshot.get("stat_revision", snapshot.get("tuning_revision", ""))
		var key=str(b.get("id",""))+"/"+revision+"/"+Balance.block_rules_revision(self)+"/"+str(b.get("tactics_revision",0))+"/"+b.get("form","")+"/"+str(b.get("tree",[]).hash())+"/"+str(b.get("upgrades",[]).hash())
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
	if is_balance_v2():
		var interval: int=Balance.interval(self,g)
		if g.get("drum_until",0)>state.battle.tick and g.get("buff_until",0)<=state.battle.tick:
			return maxi(1,roundi(interval*.78))
		return interval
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
				last_error = "布阵预设包含尚未开放主线招募的守卫"
				return false
	return super.apply_preset(slot, fill)

func place(actor: String, pad: int, moving_id: int = -1) -> bool:
	if is_s5() and moving_id>=0:return false
	var fallen := fallen_guard_on_pad(pad)
	if not super.place(actor,pad,moving_id):return false
	if not fallen.is_empty():
		state.battle.guardians.erase(fallen)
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
	if CounterRaid.awaiting(state.battle):return false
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
	if b.get("mechanics", {}).has("escort"):
		b.goal.cart.spawned = true
		b.goal.cart.segment_done = false
		b.goal.cart.wait_left = -1
	elif b.goal.kind=="escort" and b.wave==1 and not b.goal.cart.spawned:b.goal.cart.spawned=true;b.goal.cart.distance=path_length(escort_lane())*.15
	return true
func is_fertile_plot(index: int) -> bool:
	return is_s5() and "fertile" in level().enabled_terrain and index == state.battle.route.fertile_plot

func crop_terrain_bonus(index: int, crop_id: String) -> int:
	if not is_fertile_plot(index):
		return 0
	return crop(crop_id).get("fertile_food", s5.terrain.fertile.food_per_harvest_add)

func half_leafy_bonus(crop_id: String) -> bool:
	var battle: Dictionary = state.battle
	return crop_id == "leafy" and battle.get("tactics_revision", 0) == 1 \
		and battle.get("campaign_snapshot", {}).get("level", {}).get("farm_revision") == Balance.CAMPAIGN_S7_1B

func recurring_harvest_bonus() -> int:
	return int("harvest_bonus" in state.battle.upgrades) + int(is_s5() and "harvest_yield" in state.battle.get("tree", []))

func plot_harvest_food(index: int) -> int:
	var battle: Dictionary = state.battle
	var crop_id: String = battle.plot_crops[index]
	var amount: int = crop(crop_id).main_food
	var recurring := recurring_harvest_bonus()
	amount += floori((recurring + int(battle.get("leafy_bonus_remainder", 0))) / 2.0) if half_leafy_bonus(crop_id) else recurring
	amount += int(talent("first_harvest") and not battle.get("talent_used", []).has("first_harvest"))
	amount += int(talent("rotation") and battle.get("harvest_history", {}).get(str(index), crop_id) != crop_id)
	amount += crop_terrain_bonus(index, crop_id)
	return amount

func battle_crop_open(id: String) -> bool:
	return id in state.profile.crops and id not in state.battle.get("campaign_systems", {}).get("locked_crops", [])

func farm(index: int, clear: bool = false, crop_id: String = "daikon") -> String:
	if not is_s5():
		if Garden.NEW_CROPS.has(crop_id):return "这种作物会在后续主线关卡开放种植"
		return super.farm(index,clear,crop_id)
	var b=state.battle
	if index<0 or index>=b.plots.size():return "田格不存在"
	var handling=b.phase=="goal";var old_phase=b.phase
	if handling and not mature(index):return "当前阶段只能收获已成熟的作物"
	if handling:b.phase="prep"
	var ripe = mature(index)
	if b.plots[index] == -1 and not clear and not battle_crop_open(crop_id):
		if handling:b.phase = old_phase
		return "这类种子尚未在主线开放"
	var half_bonus := ripe and half_leafy_bonus(b.plot_crops[index])
	var food_before: int = b.food
	var expected := plot_harvest_food(index) if half_bonus else 0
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
		if half_bonus:
			# The base farm handler grants the legacy full bonus. Reconcile against
			# the same preview used by the field button, then carry any half credit.
			b.food = food_before + expected
			b.leafy_bonus_remainder = (int(b.get("leafy_bonus_remainder", 0)) + recurring_harvest_bonus()) % 2
			result = "+%d 筹备粮" % expected
			if b.leafy_bonus_remainder == 1:
				result += " · 已攒下 0.5 粮额外收益"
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

func order_remaining(crop_id: String) -> int:
	var b: Dictionary = state.battle
	var orders: Dictionary = b.get("mechanics", {}).get("orders", {})
	return maxi(0, int(orders.get(crop_id, 0)) - int(b.get("goal", {}).get("shipped", {}).get(crop_id, 0)))

func crop_maturity_error(index: int) -> String:
	var b: Dictionary = state.battle
	var remaining: int = crop(b.plot_crops[index]).main_waves - b.plots[index]
	return "作物未成熟，还需 %d 波" % remaining

func ship_order_error(index: int) -> String:
	var b: Dictionary = state.battle
	if index < 0 or index >= b.plots.size() or b.plots[index] < 0 or order_remaining(b.plot_crops[index]) == 0:
		return "当前订单不需要这种作物"
	if not mature(index):
		return crop_maturity_error(index)
	return "" if b.phase in ["prep", "reward", "goal"] else "本波结束后可以交货"

func can_ship_order(index: int) -> bool:
	return ship_order_error(index).is_empty()

func ship_order(index: int) -> String:
	var error := ship_order_error(index)
	if not error.is_empty():
		return error
	var b: Dictionary = state.battle
	var crop_id: String = b.plot_crops[index]
	b.plots[index] = -1
	b.goal.shipped[crop_id] = b.goal.shipped.get(crop_id, 0) + 1
	Mechanics.record(b, {"kind": "order_shipped", "crop": crop_id, "plot": index})
	complete_goal()
	return "已交货 · " + crop_name(crop_id)

func orders_complete() -> bool:
	var b: Dictionary = state.battle
	return b.mechanics.orders.keys().all(func(id): return b.goal.shipped.get(id, 0) >= b.mechanics.orders[id])

func orders_can_finish() -> bool:
	var b: Dictionary = state.battle
	var available: Dictionary = b.goal.shipped.duplicate()
	for i in range(b.plots.size()):
		if mature(i):
			var crop_id: String = b.plot_crops[i]
			available[crop_id] = available.get(crop_id, 0) + 1
	return b.mechanics.orders.keys().all(func(id): return available.get(id, 0) >= b.mechanics.orders[id])
func repair(basket: int = -1) -> bool:
	if not is_s5() or state.battle.goal.kind!="dual":return super.repair()
	var b=state.battle
	if b.phase!="prep" or not basket in [0,1] or b.goal.hp[basket]>=6 or b.food<2 or b.repair_used:return false
	b.food-=2;b.goal.hp[basket]=mini(6,b.goal.hp[basket]+2);b.repair_used=true;return true
func tool_preview(id: String, p: Vector2, target_id: int = -1) -> Array:
	if is_balance_v2():return combat.tool_preview(id,p,target_id)
	var b=state.battle;var tool=lookup(s5.tools,id);var targets=[]
	if not is_s5() or b.phase!="battle" or not id in b.tools or not tool_open(id) or not active_skill_ready_to_pay():return []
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
	var tool=tool_spec(id)
	if tool.is_empty() or b.phase!="battle" or not active_skill_charges_available():return {}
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
			best={"point":point,"id":entity.id,"lane":entity.get("lane",0),"route_at":entity.get("distance",0.0)};best_score=score
	if new_skill_kit() and id=="whistle_focus" and not best.is_empty():
		return {"point":enemy_position({"lane":best.lane,"distance":maxf(0.0,best.route_at-5.0)}),"id":-1}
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
	var radius: float=tool_spec(id).get("radius",0) if new_skill_kit() else ACTIVE_SKILLS.get(id,{}).get("radius",32)
	return radius+12 if id=="bean_bomb" and "bomb_reach" in state.battle.get("tree",[]) else radius

func tool_effect(id: String) -> String:
	if uses_grain_skills() and id=="radish_decoy":return "点路旁空地放一个临时射手，只守这一路。"
	if new_skill_kit():return tool_spec(id).get("hint","")
	var spec: Dictionary=ACTIVE_SKILLS.get(id,{})
	match id:
		"whistle_focus":
			var armor="，穿透 %d%% 物抗" % spec.penetration if is_balance_v2() else "（受护甲影响）"
			return "对单体造成 %d 点物理伤害%s，并集火 %d 秒（仅限射程内守卫）。" % [whistle_damage(),armor,whistle_seconds()]
		"radish_aid":return "为一名受伤守卫回复 %d 点生命。" % aid_heal()
		"bean_bomb":return "对半径 %d 内最近 %d 名地面来客各造成 %d 点物理伤害。" % [tool_radius(id),spec.max_targets,bomb_damage()]
		"radish_decoy","grass_hedge":
			return "令半径 %d 内最多 %d 名未被阻挡的地面来客停留 %d 秒（精英减半）。" % [tool_radius(id),spec.max_targets,roundi(spec.duration_ticks*STEP)]
	return ""

func record_tool_cast(id: String, targets: Array) -> void:
	var b=state.battle
	var event_id=b.id+"_tool_"+str(b.tool_events.size())
	var paid: int = active_skill_food_cost()
	b.food-=paid
	if not uses_grain_skills():b.commands_left-=1
	b.tool_events.append(event_id)
	b.report.tool_hits+=targets.size()
	var receipt := {"id":id,"event_id":event_id,"targets":targets.map(func(e):return e.id),"wave":b.wave,"tick":b.tick}
	if uses_grain_skills():receipt["grain_paid"]=paid
	b.report.commands.append(receipt)
	events=[]

func apply_tool_aid(target: Dictionary) -> void:
	var amount=mini(aid_heal(),stats(target.actor).hp-target.hp)
	target.hp+=amount
	metric("heal",amount)
	events.append({"kind":"aid","to":target.id,"amount":amount})

func tool_control_ticks(id: String,target: Dictionary) -> int:
	return ACTIVE_SKILLS[id].duration_ticks/(2 if target.get("elite",false) else 1)

# Presentation metadata only; used by both combat rule revisions after a successful cast.
func publish_skill_feedback(id: String, impact: Vector2, targets: Array, previous_hp: Array) -> void:
	var affected: Array[Dictionary] = []
	for i in targets.size():
		var target: Dictionary = targets[i]
		var p: Vector2 = pad_position(target.pad) if id == "radish_aid" else enemy_position(target)
		var change: int = target.hp - previous_hp[i]
		var controlled := 0
		if id in ["radish_decoy", "grass_hedge"]:
			controlled = maxi(0, int(target.control_until) - int(state.battle.tick))
		affected.append({"id": target.id, "point": [p.x, p.y], "hp_change": change, "control_ticks": controlled})
	events.append({"kind":"s5_tool", "tool":id, "position":[impact.x, impact.y],
		"hp_change":affected[0].hp_change if id in ["whistle_focus","radish_aid"] else 0,
		"fx_radius":tool_radius(id), "fx_targets":affected})

func use_tool(id: String, p: Vector2, target_id: int = -1) -> bool:
	if is_balance_v2():return combat.use_tool(id,p,target_id)
	var targets=tool_preview(id,p,target_id)
	if targets.is_empty():return false
	var b=state.battle
	var before: Array = targets.map(func(target): return target.hp)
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
	publish_skill_feedback(id, impact, targets, before)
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
		if u.id=="double_block" and (not Balance.upgrade_allowed(self, u.id) or stats("bigmouth").block>=(3 if is_balance_v2() else 2)):continue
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
	# Versioned level opt-in preserves in-flight old wave and reward snapshots.
	if kind == "form" and b.level in ["G001","G002"] and level().get("intro_course", false):
		return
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
	var reward_entry: Dictionary = b.reward_queue[0] if not b.reward_queue.is_empty() else {}
	if is_balance_v2():
		for g in b.guardians:before[g.id]={"hp":g.hp,"max":stats(g.actor).hp}
	if not super.choose_upgrade(id,source):return false
	if is_s5() and not reward_entry.is_empty():
		if not b.has("reward_history"): b.reward_history = []
		b.reward_history.append({"wave": int(b.wave), "kind": str(reward_entry.get("kind", "ordinary")), "source": str(reward_entry.get("source", "")), "id": id})
	if is_balance_v2():
		for g in b.guardians:
			var old=before[g.id]
			g.hp=mini(stats(g.actor).hp,old.hp+maxi(0,stats(g.actor).hp-old.max)) if old.hp>0 else 0
	if repair_dual:
		var target=0 if b.goal.hp[0]<=b.goal.hp[1] else 1;b.goal.hp[target]=mini(6,b.goal.hp[target]+2)
	if is_s5() and b.phase=="goal":complete_goal()
	return true
func mark_escort_delivered(tick_index: int) -> void:
	var cart: Dictionary = state.battle.goal.cart
	if not cart.arrived and cart.hp > 0:
		cart.arrived = true
		cart.arrival_tick = tick_index
		cart.arrival_wave = state.battle.wave

func finish_wave() -> void:
	if not is_s5():super.finish_wave();return
	var b=state.battle
	if b.phase!="battle" or b.wave in b.grown_waves:return
	var mechanics: Dictionary = b.get("mechanics", {})
	if mechanics.has("escort") and (not b.goal.cart.segment_done or b.goal.cart.hp <= 0):
		return
	var cleared_wave: int=b.wave
	var wounds={}
	if is_balance_v2():
		S5Combat.Ember.clear_wave(b)
	if new_skill_kit():
		b.skill_straw={}
		for g in b.guardians:
			for flag in ["soup_at","soup_left","drum_until"]:g.erase(flag)
	if is_balance_v2():
		for g in b.guardians:wounds[g.id]=g.hp
		wave_end_survivors = b.guardians.filter(func(g): return g.hp > 0)
	if not uses_grain_skills():b.commands_left=mini(b.tool_capacity,b.commands_left+1)
	b.seals=[]
	if b.wave+1==level().waves.size():
		if b.goal.kind == "escort" and not is_balance_v2() and not b.goal.cart.arrived and b.goal.cart.hp > 0:
			# Keep the original S5-1 clear condition for legacy battle snapshots.
			b.goal.cart.distance = path_length(escort_lane())
			mark_escort_delivered(b.tick)
		if b.goal.kind=="harvest" and (not orders_complete() if mechanics.has("orders") else b.harvest_count<2):
			b.goal.result="needs_harvest"
			# Parent must not settle a premature victory; defer the final transition.
			b.goal_deferred=true
		else:b.goal.result="success"
	elif "market_crates" in mechanics.get("rules", []):
		var crops := {}
		for i in range(b.plots.size()):
			if b.plots[i] >= 0:
				crops[b.plot_crops[i]] = true
		if crops.size() >= 2:
			b.food += 2
			Mechanics.record(b, {"kind": "market_crates", "food": 2})
	# The inherited transition temporarily resets each guardian's HP and shield.
	# Do not publish the terminal snapshot until V2 wounds and pools agree.
	var persistent: Array = []
	if persistent_facilities():
		persistent = b.facilities
		# The inherited unused-facility rebate applies only to the purchase wave.
		b.facilities = persistent.filter(func(f): return f.installed_wave == b.wave)
	finishing_wave = true
	super.finish_wave()
	finishing_wave = false
	if persistent_facilities() and b.wave < level().waves.size():
		for facility in persistent:
			facility.wave_id = b.wave
			facility.state = "armed"
			facility.trigger_event = ""
		b.facilities = persistent
	wave_end_survivors = null
	if is_balance_v2():
		for g in b.guardians:g.hp=wounds[g.id];g.shield_pools={};g.shield=0
	if b.wave==cleared_wave+1 and b.has("outpost"):
		S5Combat.Outpost.recover_after_wave(b)
	if b.get("goal_deferred",false):
		b.after_rewards="goal"
		if b.phase=="victory":b.phase="goal"
		if not b.reward_queue.is_empty():b.phase="reward"
		complete_goal()
	elif b.phase=="victory":
		b.goal.result="success"
		settle()
		archive_report()
	else:
		# Auto-growth, rebates, commands, final wound state and reward rolls
		# are complete. No player choice or next-wave deployment has run.
		_remember_wave_start()
# A gate may also exist on a migrated profile that already had the right.
# Only a positive pre-battle snapshot can suppress *new* enqueuing. Old pending IDs stay untouched.
func growth_already_available(id: String, battle: Dictionary) -> bool:
	var legacy: Dictionary = state.profile.get("campaign_legacy_systems", {})
	var systems: Dictionary = battle.get("campaign_systems", {})
	var target := id.get_slice("/", 1)
	match id.get_slice("/", 0):
		"guard":
			return target in battle.get("campaign_recruits", [])
		"talents":
			for key in Growth.items():
				var item: Dictionary = Growth.items()[key]
				if item.kind != "talents":
					continue
				for i in item.levels.size():
					if item.levels[i].gate == target and Growth.rank(state.profile, key) <= i and not Growth.carried(state.profile, key, i + 1):
						return false
			return true
		"specialization":
			var tier := id.get_slice("/", 2).to_int()
			return Growth.rank(state.profile, target) >= tier or Growth.carried(state.profile, target, tier)
		"facilities":
			return not legacy.is_empty() or systems.get("facilities", false)
		"battle_plot":
			return legacy.get("third_plot", false) or systems.get("third_plot", false)
		"tool", "crop":
			var key := "tools" if id.begins_with("tool/") else "crops"
			var locked: Variant = battle.get("skill_locks",systems.get("locked_tools")) if key=="tools" else systems.get("locked_crops")
			return target in legacy.get(key, []) or (locked is Array and target not in locked)
	return false

func _outpost_settlement_award(battle:Dictionary,profile:Dictionary)->int:
	return S5Combat.Outpost.award(battle,profile)

func settle() -> bool:
	if finishing_wave:return false
	if is_s5() and state.battle.get("goal_deferred",false):return false
	var battle: Dictionary = state.battle
	if battle.phase != "victory":return false
	if battle.id in state.profile.settled or battle.has("defeat_reward"):
		if economy_dev != null:economy_dev.reject("duplicate")
		return false
	if battle.get("editor_preview", false) or campaign.sample_entries.has(battle.level) or Campaign.valid_sample_id(battle.level):
		battle.coins_earned = 0
		return false
	var before := state.duplicate(true)
	if not super.settle():return false
	var quote := Economy.battle_quote(battle.level, battle.first_clear, level().get("economy", {}))
	if battle.get("economy_version", 0) != Economy.VERSION:
		quote = {"base": Progress.CLEAR_COINS * int(Economy.config().legacy_multiplier), "chapter": 0, "replay": 0}
	var outpost_award: int = _outpost_settlement_award(battle,state.profile)
	if outpost_award>0:quote.outpost=outpost_award
	var earned := Wallet.credit(state.profile, int(quote.base + quote.chapter + quote.replay) + outpost_award,
		"campaign", battle.id, "campaign", int(state.mission_counter))
	if not earned.ok:
		rollback_economy(before)
		return false
	if outpost_award>0:state.profile[S5Combat.Outpost.claim_key(battle)]=true
	state.profile.last_coin_mission=battle.id
	battle.economy_version = Economy.VERSION
	battle.economy_quote = quote
	battle.coins_earned = earned.applied
	update_achievements()
	if battle.first_clear and campaign.positions.has(battle.level) and not battle.get("growth_preview", false):
		for milestone in Growth.milestones(self):
			if milestone.gate == battle.level and Growth.milestone_open(milestone, state.profile) \
					and milestone.id not in state.profile.growth_seen and milestone.id not in state.profile.growth_notices \
					and not growth_already_available(milestone.id, battle):
				state.profile.growth_notices.append(milestone.id)
	write_battle_report()
	terminal_payment_pending = not commit_economy(before)
	return not terminal_payment_pending

# Query without consuming. A compact reminder has room for exactly one item.
func pending_growth_notices(shown_ids: Array = [], first_only: bool = false) -> Dictionary:
	var p: Dictionary = state.profile
	if p.growth_notices.is_empty() or terminal_payment_pending:
		return {}
	var names: Array[String] = []
	var read: Array[String] = []
	for item in Growth.notification_list(self, p):
		if item.id not in p.growth_notices or item.id in p.growth_seen:
			continue
		if not shown_ids.is_empty() and item.id not in shown_ids:
			continue
		if item.id == "new_boss" or not Growth.milestone_open(item, p):
			continue
		read.append(item.id)
		if item.name not in names:
			names.append(item.name)
		if first_only:
			break
	return {} if read.is_empty() else {"ids":read, "message":"开放 · " + "、".join(names)}

func take_growth_notices(shown_ids: Array = []) -> String:
	var pending := pending_growth_notices(shown_ids)
	if pending.is_empty():
		return ""
	var read: Array = pending.ids
	var p: Dictionary = state.profile
	var before := state.duplicate(true)
	p.growth_seen.append_array(read)
	# Keep unrelated, unknown and future-version items intact, including their order.
	p.growth_notices = p.growth_notices.filter(func(id): return id not in read)
	return pending.message if commit_economy(before) else ""

func _active_campaign(b: Dictionary) -> bool:
	var id: String = b.get("level", "")
	return b.get("ruleset") == "S5" and (campaign.positions.has(id) or id.begins_with("L")) \
			and not b.get("growth_preview", false) and not b.get("editor_preview", false)


func _remember_wave_start() -> void:
	var b: Dictionary = state.battle
	if _active_campaign(b) and b.phase in ["prep", "reward"] and b.wave < level().waves.size():
		WaveCheckpoint.capture(self, b)


func defeat_pending() -> bool:
	var b: Dictionary = state.battle
	return b.get("phase") == "defeat" and _active_campaign(b) and not b.get("report_saved", false) \
			and not b.has("defeat_reward") and not b.has("coins_earned") and b.id not in state.profile.settled


func retry_wave_number() -> int:
	if terminal_payment_pending or not defeat_pending():
		return 0
	var restored := WaveCheckpoint.decode(self, state.battle)
	return int(restored.get("wave", -1)) + 1


func can_retry_wave() -> bool:
	return retry_wave_number() > 0


func retry_wave() -> bool:
	if terminal_payment_pending or not defeat_pending():
		return false
	var restored := WaveCheckpoint.decode(self, state.battle)
	if restored.is_empty():
		last_error = "本波没有可用的准备记录，请重新开始本关"
		return false
	# The G003 exercise records skill setup separately from the first-wave
	# deployment boundary. Keep the chosen slots, not the spent grain/charges.
	if restored.level=="G003" and restored.wave==0 and "guide1.skill.equip" in state.settings.get("s5_tutorials",[]):
		restored.tools=state.battle.tools.duplicate()
	# A second failure must see the same pre-choice boundary, not a fresh roll.
	restored.wave_checkpoint = state.battle.wave_checkpoint.duplicate()
	var original: Dictionary = state
	state = original.duplicate()
	state.battle = restored
	var water_refund := HarvestWater.refund_rolled_back(original.battle, restored)
	if water_refund > 0:
		state.profile = original.profile.duplicate(true)
		state.profile.field_water_stock = HarvestWater.stock(original.profile) + water_refund
	return _commit_campaign_change(original, water_refund > 0)


func finish_defeat() -> bool:
	if terminal_payment_pending or not defeat_pending():
		return false
	var original: Dictionary = state
	state = original.duplicate(true)
	write_battle_report()
	return _commit_campaign_change(original, true)


func restart_campaign() -> bool:
	var b: Dictionary = state.battle
	if b.is_empty() or not b.has("level"):
		return false
	if not _active_campaign(b):
		# Keep the original whole-level retry for legacy, editor and workbench
		# runs. They do not acquire campaign wave retries or paid outcomes.
		return _replace_campaign(b.level, false, b.get("modifier", ""), b.get("elite", false), true)
	# A level restart is the explicit opt-in to revised regional boss rules.
	# Resuming, replaying a wave, and low-level historical retries keep their snapshot.
	var carry_route: bool = not Balance.upgrades_boss_block(b)
	return _replace_campaign(b.level, false, b.get("modifier", ""), b.get("elite", false), carry_route)


func replace_campaign(level_id: String, assist: bool = false, modifier: String = "", elite: bool = false) -> bool:
	return _replace_campaign(level_id, assist, modifier, elite, false)


func _replace_campaign(level_id: String, assist: bool, modifier: String, elite: bool, restart: bool) -> bool:
	if terminal_payment_pending:
		return false
	var original: Dictionary = state
	state = original.duplicate(true)
	if not start_mission(assist, level_id, modifier, elite, restart):
		state = original
		return false
	return _commit_campaign_change(original, true)


func _commit_campaign_change(original: Dictionary, publish_profile: bool) -> bool:
	# Use the application's synchronous, ordered save fence. Do not mutate the
	# old battle object: open result handlers still identify it by reference.
	# The fence can drain an earlier async save even if this write then fails.
	var ok: bool = not economy_persist.is_valid() or economy_persist.call()
	var changed: Dictionary = state
	state = original
	state.save_sequence = maxi(int(original.save_sequence), int(changed.save_sequence))
	if not ok:
		last_error = "保存失败，已保留原来的关卡进度"
		return false
	if publish_profile:
		state.profile.assign(changed.profile)
	state.mission_counter = changed.mission_counter
	state.battle = changed.battle
	events = []
	combat.queue_key = ""
	combat.queue_cache = []
	combat.guardian_values = {}
	balance_stats_key = ""
	wave_end_survivors = null
	last_error = ""
	return true


# Read-only compatibility for old strategy tools. No defeat path writes the
# wallet or consumes the campaign transaction watermark, even on legacy saves.
func defeat_quote(_battle: Dictionary) -> int:
	return 0


func settle_defeat() -> bool:
	return false


func archive_report() -> void:
	if finishing_wave:return
	var b: Dictionary = state.battle
	if b.get("editor_preview", false) or campaign.sample_entries.has(b.get("level", "")) or Campaign.valid_sample_id(b.get("level", "")):return
	if is_s5() and b.get("goal_deferred",false) and b.phase!="defeat":return
	if b.phase == "victory" and b.id not in state.profile.settled:return
	if defeat_pending():
		# Keep a readable loss available across mode changes/relaunch. This is
		# not a permanent report until the player chooses to leave the run.
		b.report.outcome = "defeat"
		b.report.objective = b.objective.duplicate(true)
		b.report.goal = b.goal.duplicate(true)
		return
	write_battle_report()

func write_battle_report() -> void:
	if not is_s4() or not state.battle.get("report") is Dictionary or not state.battle.get("objective") is Dictionary:return
	if is_s5():
		state.battle.erase("wave_checkpoint")
		state.battle.report.goal=state.battle.goal.duplicate(true)
	super.archive_report()
func complete_goal() -> void:
	var b=state.battle
	if b.phase!="goal":return
	if b.get("mechanics", {}).has("orders"):
		if orders_complete():
			b.goal_deferred = false
			b.goal.result = "success"
			b.phase = "victory"
			settle()
			archive_report()
		elif not orders_can_finish():
			b.goal.result = "failed_harvest"
			b.phase = "defeat"
			archive_report()
		return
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
		if not Balance.form_allowed(self, id):return false
		if not b.form.is_empty() or (id!="field_rations" and not RouteUpgrades.CARDS.has(id) and lookup(rules.forms,id).is_empty()):return false
	elif id!="field_rations":
		if id in b.upgrades or lookup(data.upgrades,id).is_empty():return false
		if id=="double_block" and (not Balance.upgrade_allowed(self, id) or stats("bigmouth").block>=3):return false
	var reward_entry: Dictionary = b.reward_queue[0]
	var before={}
	for g in b.guardians:before[g.id]={"hp":g.hp,"max":stats(g.actor).hp}
	if is_form:b.form=id
	elif id!="field_rations":b.upgrades.append(id)
	if not b.has("reward_history"):b.reward_history=[]
	b.reward_history.append({"wave":int(b.wave),"kind":"form" if is_form else "ordinary","source":str(reward_entry.get("source","")),"id":id})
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
		reward.candidates=reward.candidates.filter(func(candidate):return not candidate in b.upgrades and Balance.upgrade_allowed(self, candidate) and not (candidate=="double_block" and stats("bigmouth").block>=3) and not (candidate=="paper_shield" and b.form=="claude_trap") and not (candidate=="tidal_push" and b.form=="deepseek_pool"))
		while reward.candidates.size()<3:reward.candidates.append("field_rations")
	continue_after_balance_reward()
	return true

func decline_balance_reward(source: String) -> bool:
	var battle: Dictionary = state.battle
	if not is_balance_v2() or battle.phase != "reward" or battle.reward_queue.is_empty() \
			or battle.reward_queue[0].source != source:
		return false
	var reward_entry: Dictionary = battle.reward_queue[0]
	if not battle.has("reward_history"): battle.reward_history = []
	battle.reward_history.append({"wave": int(battle.wave), "kind": str(reward_entry.get("kind", "ordinary")), "source": str(reward_entry.get("source", "")), "id": ""})
	battle.reward_queue.pop_front()
	continue_after_balance_reward()
	return true

func continue_after_balance_reward() -> void:
	next_reward()
	if state.battle.phase == "victory":
		settle()
		archive_report()
	elif state.battle.phase == "goal":
		complete_goal()


func recall_refund(g: Dictionary) -> int:
	# S5 saves written before the rebalance recruited bigmouth for 3粮.
	var fallback_cost: int = 3 if is_s5() and g.actor == "bigmouth" else (Balance.definition(self,g.actor).cost if is_balance_v2() else definition(g.actor).cost)
	var fee := 1 if is_balance_v2() and state.battle.started else 0
	return maxi(0, int(g.get("paid", fallback_cost)) - fee)

func swap_guardian(id: int,to_pad: int) -> bool:
	if not is_balance_v2() or state.battle.phase!="prep" or to_pad<0 or to_pad>=map_data().pads.size():return false
	if GrainPads.blocked(state.battle, to_pad):return false
	var source={};var destination={}
	for g in state.battle.guardians:
		if g.id==id:source=g
		if g.pad==to_pad:destination=g
	if source.is_empty() or source.pad==to_pad:return false
	if not destination.is_empty():destination.pad=source.pad
	source.pad=to_pad
	return true
