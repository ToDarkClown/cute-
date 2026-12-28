extends RefCounted
## Candidate presentation only. Stable actor IDs remain the keys for saves, skins,
## receipts, equipment and actions. Never convert arbitrary strings or sprite IDs.
const NAMES := {
	"bigmouth": "菜叶柯基", "healer": "叶帽医师", "longneck": "长颈哨兵",
	"fog": "雾团守护", "mushroom": "蘑菇投手", "bell": "铃铛团子",
	"deepseek": "鸡太美", "claude": "萝卜猫"
}

static func active() -> bool:
	var args := OS.get_cmdline_user_args()
	return Engine.get_meta("garden_guard_m14_campaign",false)==true or ("--test-user" in args and "--m13" in args)

static func enabled_for(model: Variant) -> bool:
	return model is Object and model.has_method("m12_active") and active() and model.m12_active()

static func name_for(actor_id: String, fallback_name: String, candidate: bool) -> String:
	return str(NAMES.get(actor_id, fallback_name)) if candidate else fallback_name

static func shown(model: Variant, actor_id: String, fallback_name: String) -> String:
	return name_for(actor_id, fallback_name, enabled_for(model))

const PERK_NAMES:={"paper_reach":"掷远","paper_guard":"添薪","paper_damage":"烈果","paper_health":"耐火绒","spec_claude":"绵延火垄","spec_fog":"雨势延留"}

static func perk_benefit(id:String,rank:int)->String:
	if rank==0:return "尚未解锁"
	match id:
		"paper_reach":return "火萝卜基础投掷距离 +12；左键查看实战射程。"
		"spec_fog":return "强雨时间 +%.1f 秒；减速只取最强。"%(float(rank)*0.2)
		_:return "同路火区总长 +%d；同类加成合计最多 +16。"%(4*rank)

static func tier_copy(id: String, level: int, old_title: String, old_effect: String, on: bool) -> Dictionary:
	if not on or not PERK_NAMES.has(id): return {"name":old_title,"effect":old_effect}
	var effect := old_effect
	if id in ["paper_guard","paper_reach","spec_claude","spec_fog"]: effect=perk_benefit(id, level)
	return {"name":PERK_NAMES[id],"effect":effect}
