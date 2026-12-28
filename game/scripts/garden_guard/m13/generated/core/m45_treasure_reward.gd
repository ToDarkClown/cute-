extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m45_treasure_reward.gd
## Isolated hunt ledger only. Stable prize per logical cache; no consumption of combat RNG.
## Splitting tier and magnitude avoids selecting both from the same modulo.
const V5_RULES := "res://tests/m45_v5_reward_rules.json"
static var _policy:Dictionary={}

static func policy()->Dictionary:
	if _policy.is_empty():
		var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(V5_RULES))
		assert(parsed is Dictionary and parsed.has("outpost") and parsed.has("treasure"))
		_policy=parsed
	return _policy

# Legacy callers (P, M1, Q --v4) intentionally default to the original table.
static func sample(ticket:int,value:int,v5:bool=false)->int:
	if v5:
		var pool:Dictionary=policy().treasure
		assert(ticket>=0 and ticket<int(pool.ticket_count) and value>=0)
		var end:=0
		for tier:Array in pool.tiers:
			end+=int(tier[0])
			if ticket<end:return int(tier[1])+value%(int(tier[2])-int(tier[1])+1)
		assert(false,"invalid V5 ticket table")
		return 0
	if ticket<9500:return 200+value%101
	if ticket<9900:return 301+value%700
	if ticket<9990:return 1001+value%4000
	return 5001+value%4999

static func for_uid(uid:String,v5:bool=false)->int:
	var bits:=("cache-coin-v1|"+uid).sha256_text()
	return sample(bits.substr(0,7).hex_to_int()%10000,bits.substr(7,7).hex_to_int(),v5)
