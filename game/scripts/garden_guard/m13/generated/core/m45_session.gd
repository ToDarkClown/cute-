extends "res://scripts/garden_guard/m13/generated/core/m32_session.gd"
## Generated M13 runtime projection; source of truth: tests/m45_session.gd
const EffectiveRules=preload("res://scripts/garden_guard/m13/generated/core/m45_effective.gd")
const QCatalog=preload("res://scripts/garden_guard/m13/generated/core/m45_catalog.gd")
const QCombat=preload("res://scripts/garden_guard/m13/generated/core/m45_combat.gd")
var held_candidate:Dictionary={}
var effective_snap:Dictionary={}
var trial_v4_meta:Dictionary={}
var range_mode:String=EffectiveRules.cli_range_mode()
var original_range:bool=(range_mode=="original")
var trial_boss_speed_scale:float=1.0

func is_q_candidate()->bool:return not held_candidate.is_empty()
func m3_level_id()->String:return QCatalog.base_id(str(held_candidate.get("qid","")))
func m1_create_main_view():return load("res://scripts/garden_guard/m13/generated/core/m45_map_view.gd").new()
func _trial_seal_override()->bool:return is_q_candidate()
func _trial_face_approach()->bool:return is_q_candidate() and not held_candidate.get("goal",{}).get("outpost",{}).is_empty()

func configure_candidate(c:Dictionary,snap:Dictionary={})->bool:
	if not session_configured or active() or m3_sample!="" or "--test-user" not in OS.get_cmdline_user_args():return false
	if not m3_requested_wave_floor or not t10_waves or not t10_growth or not t10_r2_density:return false
	var next:=QCatalog.new()
	next.candidate=c;next.effective_snap=snap;next.sample=str(c.qid);next.band="N";next.free_army=true;next.scenery="B2";next.wave_floor=true
	next.wave_trial=t10_waves;next.pressure=t10_ranged;next.r2_density=t10_r2_density;next.r2_escort_map=t10_r2_escort
	if next.level(next.source_id()).is_empty():last_error=next.load_error;return false
	held_candidate=c;effective_snap=snap;trial_v4_meta=snap.get("trial_v4",{})
	var boss_meta:Variant=trial_v4_meta.get("boss",null)
	trial_boss_speed_scale=float(boss_meta.get("speed_multiplier",1.0)) if boss_meta is Dictionary else 1.0
	m3_sample=str(c.qid);m3_band="N";m32_scenery="B2";m2_enabled=true;_free_roster=true
	var award_id:String=str(snap.get("trial_v5",{}).get("map",{}).get("original_candidate_id",c.candidate_id))
	next.layout.reward_namespace="M45/"+award_id;session_ledger={};campaign=next;campaign.install(self)
	return true

func configure_rework(enabled:bool=true,ledger:Dictionary={},with_treasure:bool=true,carry:bool=false)->bool:
	var ok:=super.configure_rework(enabled,ledger,with_treasure,carry)
	if ok and enabled and is_q_candidate():
		var observer:Callable=combat.spawn_observer
		combat=QCombat.new(self)
		combat.spawn_observer=observer
	return ok

func stats(actor:String)->Dictionary:
	var d:=super.stats(actor)
	if is_q_candidate() and d.has("radius") and actor in EffectiveRules.policy().actors:
		d.radius=EffectiveRules.radius_for(actor,float(d.radius),range_mode)
	return d

func start_wave()->bool:
	if not super.start_wave():return false
	if is_q_candidate():
		var b:Dictionary=state.battle
		var esc:Dictionary=b.get("mechanics",{}).get("escort",{})
		if esc.get("schedule_mode","")=="seven_waves_four_segments" and esc.has("wave_plan") and b.wave<esc.wave_plan.size():
			var plan:Dictionary=esc.wave_plan[b.wave]
			if str(plan.get("mode",""))=="hold":
				b.goal.cart.distance=path_length(int(esc.lane))*float(plan.from_progress)
	return true

var _v5_reward_requested:bool="--m45-v5" in OS.get_cmdline_user_args()

func v5_reward_active()->bool:
	return _v5_reward_requested and is_q_candidate()

func treasure_coin(key:String)->int:
	if not v5_reward_active() or not m1_active() or not m1_layout().get("trial_cache_rewards",false):
		return super.treasure_coin(key)
	var uid:=str(m1_layout().get("reward_namespace",""))+"/"+str(mission)+"/"+key
	return preload("res://scripts/garden_guard/m13/generated/core/m45_treasure_reward.gd").for_uid(uid,true)

# Keep the native claim key, eligibility, transaction and rollback. Only the isolated
# Q successful quote changes; no write to authored stage/outpost spec or live profile.
func _outpost_settlement_award(battle:Dictionary,profile:Dictionary)->int:
	var old:=super._outpost_settlement_award(battle,profile)
	if old<=0 or not v5_reward_active():return old
	if battle.get("phase","")=="defeat":return 0
	return int(preload("res://scripts/garden_guard/m13/generated/core/m45_treasure_reward.gd").policy().outpost.survive_and_win)

func outpost_reward_status()->Dictionary:
	var b:Dictionary=state.battle
	if not b.has("outpost"):return {"has_outpost":false}
	var s:Dictionary=b.outpost
	var key:String=S5Combat.Outpost.claim_key(b)
	return {
		"has_outpost":true,
		"hp":int(s.hp),
		"max_hp":S5Combat.Outpost.hp_limit(s),
		"alive":int(s.hp)>0,
		"reward":int(preload("res://scripts/garden_guard/m13/generated/core/m45_treasure_reward.gd").policy().outpost.survive_and_win) if v5_reward_active() else S5Combat.Outpost.reward(s),
		"claim_key":key,
		"claimed":bool(state.profile.get(key,false)),
		"award_now":_outpost_settlement_award(b,state.profile),
		"settled_award":int(b.get("economy_quote",{}).get("outpost",0)),
		"rest_hp":S5Combat.Outpost.REST_HP,
		"isolated_preview":true,
	}

func wave_queue()->Array:
	if not is_q_candidate() or not m1_active():return super.wave_queue()
	var b:Dictionary=state.battle
	if not b.has("balance_level") or int(b.wave)>=b.balance_level.waves.size():return []
	# Selected order/lane/ticks are the approved actual queue. Never reschedule
	# again with a P timing arm at load, or mutate from currently placed guards.
	if b.has("counterraid_choice") and int(b.wave)==CounterRaid.wave_index(b):return CounterRaid.queue(b)
	return b.balance_level.waves[b.wave].spawns.duplicate(true)

const V5Growth=preload("res://scripts/garden_guard/m13/generated/core/m45_v5_growth.gd")
var _v5_on: bool = "--m45-v5" in OS.get_cmdline_user_args()
# Food-only and food+evolution are test comparisons, not extra player toggles.
var _v5_fullrate_credit: bool = "--v5-fullrate-harvest-credit" in OS.get_cmdline_user_args()
var _v5_use_evolution: bool = "--v5-food-only" not in OS.get_cmdline_user_args()
var _v5_use_enemy_hp: bool = "--v5-food-only" not in OS.get_cmdline_user_args() and "--v5-food-evolution" not in OS.get_cmdline_user_args()

func v5_growth_active() -> bool:
	return _v5_on and is_q_candidate()

func _v5_crop_quote(index: int, base: int, old: Vector2i) -> Dictionary:
	if not v5_growth_active(): return {}
	var b: Dictionary=state.battle
	var result:=V5Growth.harvest(base,int(crop(str(b.plot_crops[index])).main_food),old,
			Vector2i(int(b.get("v5_crop_num",0)),int(b.get("v5_crop_den",1))))
	# Separate, non-default comparator for full-rate levels only. Never apply on
	# the initial full harvest of a reduced-yield level or on a mere preview.
	if _v5_fullrate_credit and not WaveOverlay.PLAN.has(rework_level) and old==Vector2i.ONE and int(b.wave)>0:
		var count_:int=int(b.get("v5_fullrate_count",0))+1
		result.v5_fullrate_count=count_
		result.fullrate_credit=int(count_%2==0)
		result.amount+=int(result.fullrate_credit)
	return result

func v5_evolution_active() -> bool:
	return _v5_use_evolution and v5_growth_active()

func v5_ordinary_hp_active() -> bool:
	return _v5_use_enemy_hp and v5_growth_active()

func v5_stage_stats(g: Dictionary, stage: int) -> Dictionary:
	var d: Dictionary=super.guardian_stats(g)
	var actor: String=str(g.actor)
	if stage<=0:
		if actor=="mushroom" and chosen_routes.get(actor,"")=="mushroom_mat": d.damage=maxi(1,int(d.damage)-2)
		return d
	var high:=32 if actor in ["longneck","mushroom","deepseek","claude"] and is_s5() and "highground" in level().enabled_terrain and g.pad==state.battle.route.highground_pad else 0
	return V5Growth.stats_at(d,actor,str(chosen_routes.get(actor,"")),stage,high)

func guardian_stats(g: Dictionary) -> Dictionary:
	if not v5_evolution_active(): return super.guardian_stats(g)
	# The paid tier belongs to the placed guardian instance, never all guards of its type.
	var rec: Dictionary=trained.get(g.get("id",-1),{})
	return v5_stage_stats(g,0 if rec.is_empty() else int(rec.get("tier",1)))

func v5_evolution_quote_line(g: Dictionary, stage: int) -> String:
	if not v5_evolution_active() or stage>=2: return ""
	var a:=v5_stage_stats(g,stage)
	var b:=v5_stage_stats(g,stage+1)
	var prefix:=""
	if g.actor=="healer": prefix="治疗 %d→%d · "%[a.heal,b.heal]
	elif g.actor!="bell": prefix="攻击 %d→%d · "%[a.damage,b.damage]
	return prefix+("辅助范围" if g.actor in ["healer","bell"] else "范围")+" %d→%d"%[a.radius,b.radius]
