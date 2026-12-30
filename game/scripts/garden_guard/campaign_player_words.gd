extends RefCounted
## Presentation only. No model references, wallet writes, or changes to stable actor IDs.
# Only formal-player presentation reads these paid-contact rules. The free
# choice is still shared, while each corgi buys its own E1 and E2 for 4+4 food.
const CORGI_ROUTES:Dictionary={
	"bigmouth_bump":{
		"base":"受治疗或拦着咬四口，能撞到紧跟的后队。",
		"up":"每三次打中，第三下换肩撞；还能撞到后面一只。",
		"up2":"第三下变强力冲撞，冲击波沿来路再打最多两只。",
		"pulse":["第三击：肩撞","第三击：沿路冲击波"],
		"pair":"守拐角或合流口，让后队也吃到肩撞。只有一只敌人时照样重击；医师不是必需。"
	},
	"bigmouth_cover":{
		"base":"拦怪时替附近伙伴接住一发果壳。",
		"up":"每三次打中，第三下换盾击；给自己短时加3盾。",
		"up2":"第三下变重盾击，自身短时加5盾并站稳。",
		"pulse":["第三击：盾击护身","第三击：重盾站稳"],
		"pair":"独守也会盾击护身；长颈等后排靠近它，还能有人替自己接住飞来的投掷。"
	}
}

static func install_corgi_routes(book:Dictionary)->void:
	for id:String in CORGI_ROUTES:
		if not book.has(id):continue
		for field:String in ["base","up","up2"]:
			book[id][field]=CORGI_ROUTES[id][field]

static func guardian_copy(value:String)->String:
	if not value.contains("大嘴"):return value
	# The tutorial's first mention uses the same full name as the recruit card.
	return value.replace("先选大嘴，","先选菜叶柯基，").replace("大嘴守卫","菜叶柯基").replace("大嘴","柯基")

static func outpost_rule(reward:int)->String:
	return "守住仓库即可过关；前哨存活并通关可获%d金币谢礼，每关只领一次。"%reward

## Order: compact label, title, first line, second line. Prior awards survive a later loss.
static func outpost_banner(st:Dictionary)->PackedStringArray:
	var hp:=int(st.hp)
	var cap:=int(st.max_hp)
	var reward:=int(st.reward)
	var rest:=int(st.rest_hp)
	var pending:=int(st.get("pending",0))
	var recovery:="每波结束恢复%d点生命；医师不能治疗前哨。"%rest
	if pending>0:
		return ["前哨谢礼 · 待领%d"%pending,"前哨谢礼已记账","还有%d金币待领，钱包有空位后自动补发。"%pending,"重玩不会重复获得同一份谢礼。"]
	if bool(st.get("claimed",false)):
		return ["前哨 %d/%d · 谢礼已领"%[hp,cap],"本关前哨谢礼已领","这份谢礼不会重复发放。",recovery]
	if not st.alive:
		return ["前哨已退场 · 守仓仍可过关","前哨已退场","本局没有前哨谢礼。守住仓库仍可过关。","下次挑战可再保护前哨。"]
	return ["前哨 %d/%d · 谢礼%d金币"%[hp,cap,reward],"保护前哨  %d/%d"%[hp,cap],"前哨存活并通关，可获%d金币谢礼。"%reward,recovery]

## A past award in the profile is not this battle's award. Only use the signed
## transaction in this battle for an actual-credit claim. Failures grant nothing.
static func outpost_result(won:bool,receipt:Dictionary,st:Dictionary)->String:
	if not won:return "本局未通关，没有前哨谢礼。"
	if receipt.is_empty():return "谢礼以本局结算为准。"
	var row:Dictionary=receipt.get("parts",{}).get("outpost",{})
	if not row.is_empty():
		var credited:=int(row.applied)
		var pending:=int(row.pending)
		if pending<=0:return "前哨存活，谢礼到账%d金币。"%credited
		if credited<=0:return "前哨存活，%d金币待领；钱包有空位后自动补发。"%pending
		return "前哨存活，到账%d金币，另有%d金币待领。"%[credited,pending]
	if bool(st.get("claimed",false)) or int(st.get("pending",0))>0:return "本关谢礼已结算，本次不重复发放。"
	if not st.get("alive",false):return "前哨已退场；守住仓库仍可过关。"
	return "本局未产生新的前哨谢礼。"
