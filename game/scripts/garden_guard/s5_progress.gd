extends RefCounted

const Wallet = preload("res://scripts/garden_guard/economy/wallet.gd")
const CLEAR_COINS := 12
const HARVEST_COINS := 3
const ARCADE_COINS := [2, 4, 7]
const Cards = preload("res://scripts/garden_guard/s5_card_collection.gd")
const PROFILE_KEYS := ["coins","last_coin_mission","tree","achievements","achievement_tips","garden_harvests","arcade_completed","card_dex","card_dex_new"]

# Layout runs from the shared root into guardians (left), field (center), and tools (right).
const NODES := {
	"roots": {"name":"扎根", "parent":"", "cost":6, "at":Vector2(345,755), "icon":"sprout_icon", "effect":"所有守卫的作用范围 +8。"},
	"watch": {"name":"守望", "parent":"roots", "cost":12, "at":Vector2(108,651), "icon":"heart_icon", "effect":"大嘴基础普通伤害 +15%，医师每次治疗 +1。"},
	"orbit": {"name":"球场来客", "parent":"watch", "cost":24, "at":Vector2(67,536), "actor":"deepseek", "effect":"解锁篮球鸡的营地伙伴资格。主线招募条件见守卫列表。"},
	"paper": {"name":"萝卜来客", "parent":"watch", "cost":24, "at":Vector2(214,566), "actor":"claude", "effect":"解锁萝卜猫的营地伙伴资格。主线招募条件见守卫列表。"},
	"reach": {"name":"高枝", "parent":"roots", "cost":12, "at":Vector2(346,647), "icon":"crop_edamame", "effect":"长颈、菇灵、篮球鸡和萝卜猫的攻击范围再 +12。"},
	"strike": {"name":"强韧枝芽", "parent":"reach", "cost":20, "at":Vector2(371,544), "icon":"leaf_projectile", "effect":"长颈、菇灵、篮球鸡和萝卜猫的基础普通伤害 +15%。"},
	"nurture": {"name":"厚土", "parent":"strike", "cost":30, "at":Vector2(328,442), "icon":"crop_daikon", "effect":"每次出征的初始粮食 +2。"},
	"commands": {"name":"默契口令", "parent":"roots", "cost":12, "at":Vector2(570,650), "icon":"shield_icon", "effect":"主动技能共享次数上限 +1，出征时补满。"},
	"bomb": {"name":"豆弹配方", "parent":"commands", "cost":20, "at":Vector2(466,552), "tool":"bean_bomb", "icon":"s5_tool_bomb", "effect":"解锁爆豆荚，可在「主动技能」中装备。"},
	"hedge": {"name":"叶篱配方", "parent":"commands", "cost":20, "at":Vector2(620,529), "tool":"grass_hedge", "icon":"s5_tool_hedge", "effect":"解锁临时草篱，可在「主动技能」中装备。"},
	"signal": {"name":"长鸣哨", "parent":"hedge", "cost":30, "at":Vector2(584,437), "icon":"shield_icon", "effect":"哨声突击的直接伤害 +4。"},

	"tide_reach": {"name":"远投", "parent":"orbit", "cost":18, "at":Vector2(106,438), "icon":"leaf_projectile", "effect":"篮球鸡的作用范围 +12。"},
	"paper_reach": {"name":"展纸", "parent":"paper", "cost":18, "at":Vector2(197,462), "icon":"leaf_projectile", "effect":"萝卜猫的攻击与布置结界范围 +12。"},
	"bomb_force": {"name":"饱豆", "parent":"bomb", "cost":18, "at":Vector2(506,458), "icon":"s5_tool_bomb", "effect":"豆弹物理伤害 +3，按目标物抗结算。"},
	"tide_damage": {"name":"跳投", "parent":"tide_reach", "cost":24, "at":Vector2(65,339), "icon":"leaf_projectile", "effect":"篮球鸡的基础普通伤害 +15%。"},
	"paper_guard": {"name":"叠叶", "parent":"paper_reach", "cost":24, "at":Vector2(230,361), "icon":"shield_icon", "effect":"结界每次为受益守卫多提供 1 点护盾，总盾上限10，同名盾取较高值、6秒失效。"},
	"pantry": {"name":"备仓", "parent":"nurture", "cost":24, "at":Vector2(362,347), "icon":"supply_satchel", "effect":"每次出征的初始粮食再 +1。"},
	"bomb_reach": {"name":"广撒", "parent":"bomb_force", "cost":24, "at":Vector2(455,359), "icon":"s5_tool_bomb", "effect":"豆弹爆炸半径 +12。"},
	"whistle_force": {"name":"响哨", "parent":"signal", "cost":24, "at":Vector2(619,332), "icon":"shield_icon", "effect":"哨声突击的直接伤害再 +2。"},
	"tide_health": {"name":"稳脚", "parent":"tide_damage", "cost":28, "at":Vector2(111,244), "icon":"heart_icon", "effect":"篮球鸡的生命上限 +8。"},
	"paper_damage": {"name":"纸刃", "parent":"paper_guard", "cost":28, "at":Vector2(183,260), "icon":"leaf_projectile", "effect":"萝卜猫的基础普通伤害 +15%。"},
	"harvest_yield": {"name":"实穗", "parent":"pantry", "cost":28, "at":Vector2(312,247), "icon":"crop_daikon", "effect":"主战场每次收获额外获得 1 粮。新版主线的叶菜按半粮累计，凑满 1 粮时发放。"},
	"bomb_finish": {"name":"熟豆", "parent":"bomb_reach", "cost":28, "at":Vector2(503,256), "icon":"s5_tool_bomb", "effect":"豆弹物理伤害再 +3，按目标物抗结算。"},
	"whistle_duration": {"name":"余音", "parent":"whistle_force", "cost":28, "at":Vector2(586,230), "icon":"shield_icon", "effect":"哨声突击的集火时间延长 1 秒。"},
	"tide_speed": {"name":"快攻", "parent":"tide_health", "cost":34, "at":Vector2(74,140), "icon":"rapid_icon", "effect":"篮球鸡的普通攻击间隔 ×0.9；叠加后的间隔最低为基础70%。"},
	"paper_health": {"name":"韧纸", "parent":"paper_damage", "cost":34, "at":Vector2(218,158), "icon":"heart_icon", "effect":"萝卜猫的生命上限 +8。"},
	"front_guard": {"name":"壮身", "parent":"harvest_yield", "cost":34, "at":Vector2(363,152), "icon":"heart_icon", "effect":"大嘴守卫的生命上限 +12。"},
	"harvest_shield": {"name":"丰收护阵", "parent":"front_guard", "cost":42, "at":Vector2(319,54), "icon":"shield_icon", "effect":"本场首次在主战场收获时，所有在场且存活的守卫各获 2 点护盾。"},
}

static var ACHIEVEMENTS := [
	["first_clear","第一夜","通关任意一场塔防", "wins",1],
	["ten_clears","守夜人","累计通关 10 场塔防","wins",10],
	["campaign","百田巡守","通关首批 100 个主线关卡","campaign",100],
	["first_crop","第一篮收成","在小院收获 1 次","harvests",1],
	["twenty_crops","满篱菜香","在小院累计收获 20 次","harvests",20],
	["first_arcade","小院开场","结算 1 局小游戏","games",1],
	["all_arcade","五项全能","五种小游戏均达到第一档分数","arcade_kinds",5],
	["arcade_master","小院高手","五种小游戏均达到第二档分数","arcade_high",5],
	["first_talent","新枝","解锁 1 项天赋","talents",1],
	["all_talents","枝繁叶茂","解锁 11 项天赋","talents",11],
	["full_tree","满树新芽","解锁全部初版天赋","legacy_talents",NODES.size()],
]

static func install(state: Dictionary) -> void:
	var profile: Dictionary=state.profile
	Cards.install(profile)
	if profile.has("coins"):return
	var camp: Dictionary=state.camp
	Wallet.legacy_balance(profile, profile.settled.size()*CLEAR_COINS+profile.point_events.size()*4)
	profile.last_coin_mission=""
	profile.tree=[]
	profile.achievements=[]
	profile.achievement_tips=[]
	profile.garden_harvests=camp.harvested.size()
	profile.arcade_completed=camp.activity_done.size()

