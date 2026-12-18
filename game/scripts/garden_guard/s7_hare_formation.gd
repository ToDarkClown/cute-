extends RefCounted
## G008's authored third-wave demonstration. Combat rules, speed and save fields are unchanged.
const ACTOR := "wind_hare"
const REVISION := 7

static func active(b: Dictionary, e: Dictionary) -> bool:
	return e.actor==ACTOR and b.level=="G008" and b.wave==2 \
		and b.get("campaign_snapshot",{}).get("level",{}).get("content_revision",0)==REVISION

static func describe(event: Dictionary, e: Dictionary, candidates: Array, locked: Array, label: String) -> void:
	var ids := []
	var points := []
	for candidate in candidates:
		if candidate.entity.id not in locked:continue
		ids.append(candidate.entity.id)
		points.append([candidate.point.x,candidate.point.y])
	event.merge({"actor":ACTOR,"source_id":e.id,"target_ids":ids,"targets":points,"cast_label":label},true)
