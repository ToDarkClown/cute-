extends SceneTree
## A01: deterministic account fixtures only; no app window, desktop bridge, or real save.
const Model := preload("res://scripts/garden_guard/model.gd")
const Store := preload("res://scripts/garden_guard/save_store.gd")
const Goals := preload("res://scripts/garden_guard/s7_campaign_expectations.gd")
const Growth := preload("res://scripts/garden_guard/s7_growth.gd")

var assertions := 0
var failures: Array[String] = []
var examples := {}
var results := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)

func gates(nodes: Array) -> Array:
	return nodes.map(func(n): return n.gate)

func ids(items: Array) -> Array:
	return items.map(func(i): return i.id)

func progress(m: Object, n: int, real_unlocks := false) -> void:
	m.state = m.fresh()
	for gate in m.campaign.ordered_ids.slice(0, n):
		m.state.profile.cleared.append(gate)
		if real_unlocks:
			m.unlock_clear(gate)

func audit_catalog(m: Object) -> void:
	var expected := {
		0: ["G002", "G003", "G005"], 3: ["G005", "G006", "G007"],
		4: ["G005", "G006", "G007"], 9: ["G010", "G012", "G015"],
		49: ["G050", "G055", "G060"], 185: ["G190", "G195", "G200"],
		299: ["G300"], 300: [],
	}
	var all := Goals.next_nodes(m, 500)
	var counts := {}
	var found := {}
	var data_before := Growth.items().duplicate(true)
	var milestones := Growth.milestones(m)
	var memory: Dictionary = m.campaign.shipped.duplicate(true)
	for node in all:
		check(not found.has(node.gate), "unique gate " + node.gate)
		found[node.gate] = node
		check(node.primary_id == node.items[0].id, "primary " + node.gate)
		var keys := {}
		var previous := -1
		for row in node.items:
			check(not keys.has(row.id) and row.gate == node.gate, "unique at gate " + row.id)
			keys[row.id] = true
			counts[row.kind] = counts.get(row.kind, 0) + 1
			var priority: int = Goals.PRIORITY[row.kind]
			check(priority >= previous, "priority " + row.id)
			previous = priority
			var visible: String = row.title + row.effect + row.timing
			check(not ["规划", "样板", "评审", "S7-", node.gate].any(func(x): return visible.contains(x)),
				"player wording " + row.id)
			check(not row.id.begins_with("region_") and row.id not in ["garden_plots", "new_boss", "talents"],
				"planned or default " + row.id)
			for tier in row.levels:
				var level := Growth.level(tier.id, tier.level)
				check(level.gate == node.gate and level.text == tier.effect, "runtime tier " + tier.id)
	results.counts = counts
	check(counts.get("guard") == 6 and counts.get("partner") == 24 and counts.get("region") == 5, "roster and regions")
	check(counts.get("chapter_reward", 0) + counts.get("chapter", 0) == m.campaign.chapter_rows.size(), "all chapter ends")
	check(ids(found.G002.items) == ["facilities", "tool/whistle_focus", "crop/leafy"], "route facilities, skill, and leafy open together")
	check(ids(found.G003.items) == ["guard/longneck", "tool/radish_aid"], "longneck and second skill")
	check(ids(found.G006.items) == ["battle_plot", "tool/grass_hedge", "talents/G006"] and found.G006.items[2].levels[0].id == "bark", "plot, rake and bark")
	check(ids(found.G010.items) == ["region/region-03", "guard/fog", "chapter/chapter-01", "garden/irrigation", "talents/G010"], "chapter garden talent")
	check(found.G010.items[2].quote.base == 1600 and found.G010.items[2].quote.chapter == 2000, "exact chapter bonus")
	check(ids(found.G050.items) == ["chapter/chapter-05", "talents/G050"] and \
		found.G050.items[1].notice_ids == ["advanced", "talents/G050"] and found.G050.items[1].levels.size() == 5,
		"merge advanced marker into actual tiers")
	check(found.G005.items[0].title == "盛夏溪谷" and found.G005.items[0].first_level == "G006", "real region")
	check(found.G100.items[0].kind == "partner" and found.G100.items[0].target_id == "spec_longneck", "only longneck at G100")
	for gate in ["G150", "G220", "G290"]:
		var tiers: Array = found[gate].items.filter(func(it): return it.kind == "partner")
		check(tiers.size() == 1 and tiers[0].target_id == "spec_bell" and tiers[0].levels.size() == 1,
			"only bell on its own milestone " + gate)
	check(found.G060.items[0].id == "guard/claude" and found.G080.items[0].id == "guard/bell", "late arrivals")
	check(found.G010.items[4].timing == "开放第 1 级培养" and found.G050.items[1].timing == "开放更多等级培养",
		"mixed and same-level offers report the actual tier")
	check(found.G100.items[0].timing == "开放 1 星专精培养", "star preview is eligibility, not acquisition")
	check(found.G180.items.back().timing == "开放更多等级培养", "mixed levels never promise a single tier")
	check(found.G300.items[0].quote.chapter == 9000 and found.G300.items.size() == 1, "terminal authored bonus")
	check(Goals.next_nodes(m, 0).is_empty() and Goals.next_nodes(m, -1).is_empty(), "limit")
	var snapshot := Goals.next_nodes(m)
	snapshot[0].items[0].title = "local"
	check(Goals.next_nodes(m)[0].items[0].title != "local", "presentation values do not alias model")
	var start := Time.get_ticks_usec()
	for n in range(m.campaign.ordered_ids.size() + 1):
		var current := Goals.next_nodes(m)
		var label := "after %d" % n
		check(current.size() <= 3 and (not current.is_empty() or n == 300), label + " horizon")
		var last := n - 1
		for row in current:
			var pos: int = m.campaign.positions[row.gate]
			check(pos > last and row.remaining == pos - n + 1 and row.remaining > 0, label + " distance " + row.gate)
			last = pos
		if expected.has(n):
			examples[str(n)] = current
			check(gates(current) == expected[n], label + " gates " + str(gates(current)))
			var copied: Dictionary = m.state.duplicate(true)
			check(Goals.next_nodes(m) == current and Goals.next_nodes(m, 1) == current.slice(0, 1), label + " repeat, result view")
			check(m.state == copied, label + " read only")
		if n < m.campaign.ordered_ids.size():
			m.state.profile.cleared.append(m.campaign.ordered_ids[n])
	results.scan_ms = (Time.get_ticks_usec() - start) / 1000.0
	check(m.campaign.shipped == memory and m.campaign.cached_levels.is_empty(), "no battle map cache churn")
	check(Growth.items() == data_before and Growth.milestones(m) == milestones, "untouched registry and source milestones")

func unusual(m: Object) -> void:
	progress(m, 0)
	check(Goals.next_guard(m).target_id == "longneck" and Goals.guard_item(m, "longneck").remaining == 3, "nearest guard")
	check(Goals.guard_item(m, "bigmouth").is_empty() and Goals.guard_item(m, "missing").is_empty(), "initial/unknown")
	var p: Dictionary = m.state.profile
	p.campaign_recruits.append("longneck")
	p.campaign_legacy_systems = {"third_plot": true, "tools": ["whistle_focus", "radish_aid"], "crops": ["leafy"]}
	p.growth_ranks.bark = 1
	check(Goals.next_guard(m).target_id == "fog" and Goals.guard_item(m,"longneck").is_empty(), "already owns guard")
	check(Goals.next_nodes(m)[0].gate == "G006" and ids(Goals.next_nodes(m)[0].items)==["tool/grass_hedge"], "grandfathered systems hidden; genuinely new rake still announced")
	p.tree.append("hedge")
	check(Goals.next_nodes(m)[0].gate == "G007", "paid rake recipe not announced twice")
	p.erase("campaign_recruits")
	p.unlocked.append("longneck")
	check(Goals.guard_item(m,"longneck").is_empty(), "missing modern recruit list uses legacy unlocks")
	progress(m, 0)
	p = m.state.profile
	p.cleared = ["G001", "G003", "S7M01", "G003", "L01", "G900"]
	check(Goals.remaining_to(m, "G002") == 1 and Goals.remaining_to(m, "G003") == 0, "foreign IDs and duplicates")
	check(Goals.remaining_to(m, "G004") == -1 and Goals.next_nodes(m)[1].remaining == -1, "discontinuous chain not guessed")
	check(Goals.remaining_to(m, "S7M01") == -1 and Goals.remaining_to(m, "G900") == -1, "not formal")
	p.cleared = []
	var entry: Dictionary = m.campaign.entries.G003
	var original: String = entry.unlock_after
	entry.unlock_after = "G001"
	check(Goals.remaining_to(m, "G003") == 2, "real bypass edge")
	entry.unlock_after = "G003"
	check(Goals.remaining_to(m, "G004") == -1, "cycle")
	entry.unlock_after = "G999"
	check(Goals.remaining_to(m, "G003") == -1, "orphan")
	entry.unlock_after = original
	var first: Dictionary = m.campaign.entries.G006
	first.unlock_after = "G004"
	check(Goals.next_nodes(m, 100).any(func(n): return n.gate == "G004" and n.items[0].kind == "region"), "region uses actual prior")
	first.unlock_after = "G005"
	var chapters: Array = m.campaign.chapter_rows
	m.campaign.chapter_rows = chapters.filter(func(c): return c.number not in [13,14])
	progress(m, 129)
	check(gates(Goals.next_nodes(m)) == ["G130","G140","G145"], "two specialty gates stay ahead of optional chapter replacement")
	m.state.profile.growth_ranks = {"spec_healer":1, "spec_deepseek":1}
	check(gates(Goals.next_nodes(m)) == ["G130","G140","G150"], "three talent-only rows yield to a reachable chapter")
	check(gates(Goals.next_nodes(m, 4)) == ["G130","G140","G145","G150"], "no replacement when asked for all")
	m.campaign.chapter_rows = chapters
	progress(m, 185)
	m.campaign.overrides.G190 = {"id":"G190","economy":{"first":101,"chapter_end":0},"unlock_after":"G189"}
	var override_items: Array = Goals.next_nodes(m)[0].items
	check(override_items[0].kind == "partner" and override_items.any(func(row): return row.kind == "chapter") and not override_items.any(func(row): return row.kind == "chapter_reward"), "new specialty and chapter, no invented bonus")
	m.campaign.overrides.erase("G190")
	for marker in ["editor_preview", "growth_preview"]:
		m.state.battle = {"level":"G186",marker:true}
		check(Goals.next_nodes(m).is_empty(), "isolated " + marker)
	m.state.battle = {"level":"S7M01"}
	check(Goals.next_nodes(m).is_empty(), "isolated sample")
	m.state.battle = {}
	m.trial_level = "G186"
	check(Goals.next_nodes(m).is_empty(), "isolated trial")
	m.trial_level = ""

func play(m: Object, gate: String) -> Dictionary:
	var ok: bool = m.start_mission(false, gate)
	check(ok, "start " + gate)
	if not ok:
		return {}
	var battle: Dictionary = m.state.battle
	battle.phase = "victory"
	check(Goals.opened_items(m, battle).is_empty(), "not settled " + gate)
	check(m.settle(), "settle " + gate)
	return battle

func result_cases(m: Object) -> void:
	for gate in ["G002", "G003", "G005", "G006", "G010", "G030", "G040", "G050", "G060", "G080", "G090", "G100", "G125", "G195", "G265", "G290"]:
		progress(m, m.campaign.positions[gate], true)
		var expected: Array = Goals.next_nodes(m, 1)[0].items.filter(func(i): return i.kind not in ["chapter_reward","chapter"])
		var b := play(m, gate)
		var previous: Dictionary = m.state.duplicate(true)
		var opened := Goals.opened_items(m, b)
		results[gate] = ids(opened)
		check(opened == expected, "before/after " + gate + str(ids(opened)))
		check(Goals.opened_items(m, b) == opened and previous == m.state, "query never consumes " + gate)
		if gate in ["G002", "G003", "G006"]:
			var no_evidence := b.duplicate(true)
			no_evidence.erase("campaign_recruits")
			no_evidence.erase("campaign_systems")
			no_evidence.erase("skill_revision")
			no_evidence.erase("skill_locks")
			check(Goals.opened_items(m, no_evidence).all(func(i): return i.kind == "talent"), "legacy proof missing " + gate)
		var other := b.duplicate(true)
		other.growth_preview = true
		check(Goals.opened_items(m, other).is_empty(), "preview hidden " + gate)
		other = b.duplicate(true)
		other.first_clear = false
		check(Goals.opened_items(m, other).is_empty(), "replay hidden " + gate)
		if gate == "G005":
			var next := Goals.next_nodes(m)
			var replay := play(m, "G002")
			check(next[0].gate == "G006" and Goals.next_nodes(m) == next and Goals.opened_items(m, replay).is_empty(),
				"replay earlier level never moves frontier")
	progress(m, 2, true)
	m.state.profile.campaign_legacy_systems = {"tools":["radish_aid"], "crops":["leafy"], "third_plot":true}
	m.state.profile.campaign_recruits.append("longneck")
	m.state.profile.unlocked.append("longneck")
	var legacy := play(m, "G003")
	check(Goals.opened_items(m, legacy).is_empty(), "no false opening for preserved permissions")
	progress(m, 2, true)
	check(m.start_mission(false, "G003"), "save-failure setup")
	m.state.battle.phase = "victory"
	m.economy_persist = func(): return false
	check(not m.settle() and m.terminal_payment_pending and "G003" not in m.state.profile.cleared, "commit rolled back")
	check(Goals.opened_items(m, m.state.battle).is_empty() and Goals.next_nodes(m).is_empty(), "pending never advertises a reward")
	m.economy_persist = Callable()
	m.terminal_payment_pending = false

func reload_case(m: Object) -> void:
	progress(m, 5, true)
	var battle := play(m, "G006")
	var store := Store.new()
	store.folder = "user://test_s7_expectation_reload"
	var opened := Goals.opened_items(m, battle)
	var after := Goals.next_nodes(m)
	check(not opened.is_empty() and not m.state.profile.growth_notices.is_empty(), "unread first-clear fixture")
	check(store.save(m.state), "save actual victory: " + store.error)
	for consumed in [false, true]:
		progress(m, 0)
		var worker := Thread.new()
		var launched := worker.start(store.load_state)
		check(launched == OK, "load isolated profile on a worker")
		if launched != OK:
			return
		check(Goals.next_nodes(m)[0].gate == "G002", "current profile stays in effect until swap")
		while worker.is_alive():
			await process_frame
		var loaded: Variant = worker.wait_to_finish()
		check(loaded is Dictionary, "load response " + store.error)
		if not loaded is Dictionary:
			return
		m.state = loaded
		var previous: Dictionary = m.state.duplicate(true)
		check(Goals.next_nodes(m) == after and Goals.opened_items(m, m.state.battle) == opened, "live switch and restart")
		check(previous == m.state and m.state.profile.growth_notices.is_empty() == consumed, "read state unchanged")
		if not consumed:
			check(not m.take_growth_notices().is_empty(), "exercise existing separate consumer")
			check(store.save(m.state), "save after existing consumer")
	results.reload = "before and after notification consumption"

func guard_schedule(m: Object) -> void:
	const Result = preload("res://scripts/garden_guard/s7_campaign_result.gd")
	var expected := {"longneck":3, "fog":10, "mushroom":30, "deepseek":40, "claude":60, "bell":80}
	progress(m, 0)
	for i in range(301):
		var roster: Array = m.state.profile.campaign_recruits
		var target := ["bigmouth", "healer"]
		for actor in expected:
			if i >= expected[actor]:
				target.append(actor)
		check(roster == target, "actual roster after %d clears" % i)
		if i == 300:
			break
		var gate: String = m.campaign.ordered_ids[i]
		m.state.profile.cleared.append(gate)
		m.unlock_clear(gate)
	for entry in [["G003","longneck"],["G010","fog"],["G030","mushroom"],["G040","deepseek"],["G060","claude"],["G080","bell"]]:
		progress(m, m.campaign.positions[entry[0]], true)
		var outcome := play(m, entry[0])
		check(not m.can_recruit(entry[1]) and entry[1] in m.state.profile.campaign_recruits, "old roster pinned " + entry[0])
		check(m.start_mission(false, m.campaign.next_id(entry[0])) and m.can_recruit(entry[1]), "subsequent deployment " + entry[0])
		check(entry[1] not in outcome.campaign_recruits, "saved winning snapshot unchanged " + entry[0])
	progress(m, 149, true)
	m.add_coins(150000)
	var hint := {"guardians":[{"actor":"bell"}]}
	for tier in range(1,4):
		var stage: int = [150,220,290][tier - 1]
		var gate := "G%03d" % stage
		check(not m.buy_growth("spec_bell",tier) and not Result._growth_tip(m,hint).contains("合奏余音"), "no early purchase or tip " + gate)
		m.state.profile.cleared.append(gate)
		m.unlock_clear(gate)
		check(Result._growth_tip(m,hint).contains("合奏余音") and m.buy_growth("spec_bell", tier), "actual price and defeat tip " + gate)
		for i in range(stage, [219,289,290][tier - 1]):
			var previous: String = m.campaign.ordered_ids[i]
			m.state.profile.cleared.append(previous)
			m.unlock_clear(previous)
	check(m.growth_offer("spec_bell").maxed and not Result._growth_tip(m,hint).contains("合奏余音"), "no advice to buy a fourth star")
	# Reconstruct the former roster, including two earned stars and an
	# unread recruit notice, before resuming the same saved mission.
	progress(m, 150, true)
	var p: Dictionary = m.state.profile
	if "bell" not in p.unlocked:
		p.unlocked.append("bell")
	p.erase("guardian_gate_carry_v1")
	p.growth_ranks.spec_bell = 2
	p.growth_notices = ["guard/bell"]
	check(m.start_mission(false, "G151") and m.place("bell", 0), "formerly recruited bell may still deploy")
	var before: Dictionary = m.normalize(m.state.battle.duplicate(true))
	var wallet: int = p.coins
	var store := Store.new()
	store.folder = "user://guard_schedule_old_profile"
	check(store.save(m.state), "old roster save " + store.error)
	var loaded: Variant = store.load_state()
	if not loaded is Dictionary:
		check(false, "old roster reload " + store.error)
		return
	m.state = loaded
	check(m.state.battle == before and m.state.profile.coins == wallet and m.can_recruit("bell"), "old run and wallet unchanged")
	check(m.Growth.rank(m.state.profile,"spec_bell") == 2 and m.growth_bonus("bell_ticks") == 8, "old ranks and effects persist")
	check(Goals.next_guard(m).is_empty() and "铃铛" in m.take_growth_notices(), "old permission and unread notice")
	check(m.growth_already_available("specialization/spec_bell/1", before) and m.growth_already_available("specialization/spec_bell/2", before) and not m.growth_already_available("specialization/spec_bell/3", before), "only unowned future stages notified")
	check(m.start_mission(false,"G151","",false,true) and m.can_recruit("bell") and m.growth_bonus("bell_ticks") == 8, "old retry keeps recruit and rank")


func old_gate_carry(m: Object) -> void:
	const Result = preload("res://scripts/garden_guard/s7_campaign_result.gd")
	for n in [4, 8, 25, 100, 150, 250, 270]:
		progress(m, n, true)
		var p: Dictionary = m.state.profile
		# Before this update, the first seven shared G100/G150/G250.
		# Bell joined at G180 and bought at G190/G230/G270.
		p.campaign_recruits = ["bigmouth","healer","fog"]
		for step in [[8,"mushroom"],[12,"longneck"],[25,"deepseek"],[80,"claude"],[180,"bell"]]:
			if n >= step[0]:
				p.campaign_recruits.append(step[1])
		for actor in p.campaign_recruits:
			if actor not in p.unlocked:
				p.unlocked.append(actor)
		var previous: Array = p.campaign_recruits.duplicate()
		m.add_coins(135000)
		var notices := {4:"guard/fog",8:"guard/mushroom",25:"guard/deepseek",100:"specialization",
			150:"specialization_2",250:"specialization_3",270:"specialization/G270"}
		p.growth_notices = [notices[n]]
		if n >= 100:
			p.growth_notices.append_array(["talents/G022", "talents/G047"])
		p.erase("guardian_gate_carry_v1")
		var store := Store.new()
		store.folder = "user://prior_growth_%d" % n
		check(store.save(m.state), "write isolated prior save %d " % n + store.error)
		var old := p.duplicate(true)
		var restored: Variant = store.load_state()
		if not restored is Dictionary:
			check(false, "load prior %d " % n + store.error)
			continue
		m.state = restored
		p = m.state.profile
		check(previous.all(func(actor):return actor in p.campaign_recruits), "retain roster %d" % n)
		for key in ["coins","growth_ranks","tree","economy","cleared","settled","reports","growth_notices","growth_seen"]:
			check(p[key] == old[key], "no fake purchase/clear on migration %d " % n + key)
		check(not m.take_growth_notices().is_empty() and p.growth_notices.is_empty() and m.take_growth_notices().is_empty(), "consume old unread once %d" % n)
		if n == 25:
			check(Growth.carried(p,"spore",1) and Growth.carried(p,"chime",1)
				and Growth.carried(p,"paper_guard",1) and not Growth.carried(p,"paper_damage",1),"only actually cleared talent doors inherited")
		var rights: Array = p.guardian_gate_carry_v1.duplicate()
		check(store.persist_migration(m.state) and store.read_file(store.folder + "/save.json").profile.has("guardian_gate_carry_v1"),"persist converted data %d" % n)
		restored = store.load_state()
		check(restored is Dictionary and restored.profile.guardian_gate_carry_v1 == rights,"one-shot gate migration %d" % n)
		if not restored is Dictionary:
			continue
		m.state = restored
		p = m.state.profile
		var key := "spec_bell" if n == 270 else "spec_healer"
		var eligible := 3 if n >= 250 else 2 if n >= 150 else 1 if n >= 100 else 0
		var hints := {"guardians":[{"actor":"healer"}]}
		if n == 100:
			check("紧急救护" in Result._growth_tip(m,hints), "defeat suggestion retains old first-star eligibility")
			check(Goals.next_nodes(m,500).all(func(node):return not node.items.any(func(it):
				return it.kind == "partner" and it.target_id == "spec_healer" and it.levels[0].level == 1)), "no false future opening")
		for i in eligible:
			if key == "spec_healer":
				check("升到 %d 星" % (i + 1) in Result._growth_tip(m, hints), "defeat suggestion shows target star %d" % (i + 1))
			check(m.buy_growth(key, i + 1), "can still buy old unpurchased star %s/%d at %d" % [key,i+1,n])
		check(not m.buy_growth(key,eligible+1), "no unearned tier %d" % n)
		if n == 100:
			for index in range(100,140):
				var gate: String = m.campaign.ordered_ids[index]
				p.cleared.append(gate)
				m.unlock_clear(gate)
			check(not Growth.carried(p,"spec_healer",2),"migration does not grow with the account")
	progress(m, 100, true)
	var store := Store.new()
	store.folder = "user://fresh_new_curve"
	m.add_coins(30000)
	for i in 2:
		check(store.save(m.state),"new save")
		var restored: Variant = store.load_state()
		check(restored is Dictionary and restored.profile.guardian_gate_carry_v1.is_empty(),"new profile never inherits old eligibility")
		if restored is Dictionary:
			m.state = restored
		check(not m.growth_offer("spec_healer").gate_open and not m.buy_growth("spec_healer",1), "reload never unlocks healer early")
	var invalid: Dictionary = m.state.duplicate(true)
	invalid.profile.guardian_gate_carry_v1 = ["spec_healer/3"]
	check(not store.valid(invalid), "unearned inherited rights rejected")

func all_star_doors(m: Object) -> void:
	var schedule := {"mushroom":[90,160,265], "longneck":[100,170,230], "fog":[110,180,240], "bigmouth":[120,190,270],
		"claude":[125,195,250], "deepseek":[130,200,260], "healer":[140,210,280], "bell":[150,220,290]}
	for actor in schedule:
		progress(m, 0)
		m.add_coins(100000)
		var id: String = "spec_" + actor
		for i in 3:
			var threshold: int = schedule[actor][i]
			var gate := "G%03d" % threshold
			for j in range(m.state.profile.cleared.filter(func(v): return v.begins_with("G")).size(),threshold-1):
				var prior: String = m.campaign.ordered_ids[j]
				m.state.profile.cleared.append(prior)
				m.unlock_clear(prior)
			var money: int = m.state.profile.coins
			check(m.growth_offer(id).gate == gate and not m.buy_growth(id,i+1) and m.state.profile.coins == money, "locked before " + gate)
			var node = Goals.next_nodes(m,1)[0]
			var rows = node.items.filter(func(row):return row.kind == "partner")
			check(node.gate == gate and rows.size() == 1 and rows[0].target_id == id and rows[0].levels[0].level == i+1,"one exact partner tier "+gate)
			m.state.profile.cleared.append(gate)
			m.unlock_clear(gate)
			check(m.buy_growth(id,i+1) and money-m.state.profile.coins == [15000,26000,50000][i], "one paid rank at "+gate)
			check(not m.buy_growth(id,i+1), "no double purchase "+gate)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name() != "headless" \
			or not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/s5_s7_campaign_expectations_test_"):
		quit(2)
		return
	var model := Model.new()
	audit_catalog(model)
	unusual(model)
	result_cases(model)
	await reload_case(model)
	guard_schedule(model)
	all_star_doors(model)
	old_gate_carry(model)
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"examples":examples,"results":results}, "\t"))
	f.close()
	print("A01 checks ", assertions, " failures ", failures, " data: ", results)
	quit(0 if failures.is_empty() else 1)
