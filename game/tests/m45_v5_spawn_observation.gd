extends RefCounted
## Passive normal-play witness. Read-only: never installs an alternate resolver,
## rewrites HP, forces a spawn, or counts a split/summon as a direct arrival.
static func observe(m, b: Dictionary, e: Dictionary, bins: Dictionary) -> void:
	var id:=str(e.actor)
	var role: String="boss" if e.has("boss") else ("summon" if e.has("summoned_by") else ("split" if id=="slimelet" else ("elite" if e.get("elite",false) else "ordinary")))
	var wi:=int(b.wave)
	var d: Dictionary=m.definition(id,false)
	var armor:=int(m.enemy_armor(e)) # same live physical resistance used by the native hit resolver
	var category: String=("opening" if wi==0 else "later")+"/"+role+("/armor" if armor>0 else "")
	var expected_base:=int(b.mechanics.boss.hp) if role=="boss" else ceili(float(d.hp)*float(e.get("resolved_factor",1.0)))
	var expected_max:=expected_base
	if role!="boss" and m.v5_ordinary_hp_active():
		expected_max=m.V5Growth.ordinary_hp(expected_base,wi)
	var native_born:int=int(e.get("v5_native_hp",expected_base))
	var passed:=native_born==expected_base and int(e.max_hp)==expected_max
	var bin:Dictionary=bins.get_or_add(category,{"seen":0,"mismatches":0,"first":{}})
	bin.seen+=1
	if not passed: bin.mismatches+=1
	if bin.first.is_empty() or (not passed and not bin.has("first_failure")):
		var proof:={"wave":wi+1,"tick":int(b.tick),"actor":id,"id":int(e.id),"base":expected_base,
			"native_before_scaling":native_born,"expected_max":expected_max,"actual_max":int(e.max_hp),
			"first_seen_hp":int(e.hp),"armor":armor,"origin":role,"passed":passed}
		if bin.first.is_empty(): bin.first=proof
		if not passed: bin.first_failure=proof
