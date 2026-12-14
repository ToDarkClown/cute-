extends "res://tests/s7_3b_campaign_gate.gd"
## Reproducible legal G100 placements. Everything else uses the official C
## campaign runner (seed, ledger, crop harvest, upgrades and fixed wave queue).
const LAYOUTS := {
	"mixed_gate": {7:"bigmouth",4:"healer",5:"mushroom",6:"longneck",3:"deepseek",1:"fog",2:"claude"},
	"mixed_gate_early": {5:"bigmouth",4:"healer",3:"mushroom",6:"longneck",7:"deepseek",1:"fog",2:"claude"},
	"mixed_dual": {7:"mushroom",6:"longneck",5:"deepseek",3:"claude",4:"fog",1:"longneck",2:"mushroom"},
	"mixed_ice": {7:"longneck",5:"fog",3:"deepseek",4:"mushroom",6:"claude",1:"longneck",2:"claude"},
	"mixed_cross": {7:"longneck",5:"deepseek",3:"longneck",4:"claude",6:"fog",1:"mushroom",2:"claude"},
	"mixed_turn": {7:"longneck",5:"deepseek",3:"claude",4:"mushroom",6:"longneck",1:"fog",2:"claude"},
	"mixed_slow": {7:"deepseek",5:"longneck",3:"fog",4:"longneck",6:"claude",1:"mushroom",2:"claude"},
	"mixed_turn_two": {7:"deepseek",5:"longneck",3:"longneck",4:"mushroom",6:"claude",1:"fog",2:"claude"},
}

func policy_roster(m: RefCounted, id: String, policy: String) -> Array:
	if not LAYOUTS.has(policy): return super.policy_roster(m,id,policy)
	return LAYOUTS[policy].values()

func setup_guards(m: RefCounted, roster: Array, policy: String, history: Array, support: bool) -> void:
	if not LAYOUTS.has(policy):
		super.setup_guards(m,roster,policy,history,support)
		return
	var b: Dictionary = m.state.battle
	for index in LAYOUTS[policy]:
		var actor: String = LAYOUTS[policy][index]
		if b.guardians.any(func(g): return g.pad == index and g.hp > 0): continue
		var before: int = b.food
		if m.place(actor,index):
			log_action(b,history,"place",{"id":b.guardians.back().id, "actor":actor, "pad":index},before)

func observe_tick(m: RefCounted, before: Dictionary) -> void:
	super.observe_tick(m,before)
	var b: Dictionary = m.state.battle
	var boss := Objectives.lived_boss(b)
	if not boss.is_empty():
		boss_measure.last_live_hp = boss.hp
		if not boss_measure.has("positions"): boss_measure.positions = []
		if b.tick % 20 == 0:
			boss_measure.positions.append([b.tick,boss.hp,snappedf(boss.distance,.1),boss.target])

func simulate_policy(id: String, policy: String) -> Dictionary:
	var result := super.simulate_policy(id,policy)
	if id == "G100" and live_model != null:
		var battle: Dictionary = live_model.state.battle
		check(live_model.Balance.regional_boss_block_mode(battle) == "breakthrough","new G100 snapshot")
		if not policy.begins_with("mixed_gate") and LAYOUTS.has(policy):
			check(not result.actions.any(func(row):return row.detail.get("actor")=="bigmouth"),"no blocker "+policy)
	return result
