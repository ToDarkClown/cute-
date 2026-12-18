extends RefCounted
## Curated presentation itinerary. Never used to price a reward, unlock a skill,
## select a wave, or reinterpret a save's native chapter/revision.
const REGIONS := ["region-01", "region-02", "region-03", "region-04", "region-05", "region-06"]
const BLOCK := 5
const LAST_LEVEL := 300
const ATMOSPHERES := ["spring", "summer", "autumn", "forest", "snow", "ancient"]

static func override_for(id: String) -> String:
	if id.length() != 4 or not id.begins_with("G"):
		return ""
	var n := id.substr(1).to_int()
	if n < 1 or n > LAST_LEVEL or id != "G%03d" % n:
		return ""
	return str(REGIONS[floori(float(n - 1) / BLOCK) % REGIONS.size()])

static func atmosphere_for(id: String) -> String:
	var index := REGIONS.find(override_for(id))
	return str(ATMOSPHERES[index]) if index >= 0 else ""

static func pages(chapters: Array) -> Array:
	var names := {}
	for ch in chapters:
		names[ch.region] = ch.region_name
	var rows := []
	for ch in chapters:
		for entry in ch.levels:
			var region := override_for(str(entry.id))
			var rotated := not region.is_empty()
			if not rotated:
				region = str(ch.region)
			if rows.is_empty() or rows.back().chapter != int(ch.number) or rows.back().region != region:
				rows.append({"id":("visit-" + str(entry.id)) if rotated else str(ch.id),
					"region":region,"region_name":str(names[region]),"chapter":int(ch.number),
					"chapter_index":int(entry.chapter_index),"name":str(ch.name),"number":int(ch.number),
					"early":rotated,"levels":[]})
			rows.back().levels.append(entry)
	return rows

static func title(page: Dictionary) -> String:
	if page.get("early", false):
		return "%s · 第 %d–%d 关" % [page.region_name, str(page.levels.front().id).substr(1).to_int(), str(page.levels.back().id).substr(1).to_int()]
	return "%s · 第 %d 章 · %s" % [page.region_name, page.number, page.name]
